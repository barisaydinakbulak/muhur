/**
 * Callable Cloud Function: kullanıcının markasına ve şehrine göre Google
 * Places Text Search (New) ile "yakındaki yetkili servisler" arar.
 *
 * NEDEN SUNUCUDA (bkz. docs/yetkili-servis-veri-arastirmasi.md §3 ve
 * nearbyServicesCore.ts dosya başı yorumu): Places API anahtarı istemciye
 * GÖMÜLEMEZ — APK'dan çıkarılıp başkası tarafından kullanılırsa oluşan
 * fatura anahtarın SAHİBİNE yazılır. Anahtar yalnızca Secret Manager'dan
 * (`GOOGLE_PLACES_API_KEY`) bu sunucu tarafında okunur.
 *
 * KOTA + ÖNBELLEK:
 * - Günlük kullanıcı başı arama sınırı `users/{uid}/placesCounters/{YYYY-MM-DD}`
 *   altında tutulur; kontrol+artırma TEK transaction'da — thhPetition.ts'teki
 *   `thhPetitionCounters` deseniyle BİREBİR aynı (bkz. o dosyadaki yorum).
 * - (brand, city[, konum ızgarası]) başına 30 günlük sonuç önbelleği
 *   `serviceSearchCache/{brand}_{city}[_g{lat}_{lng}]` altında tutulur; istemciye
 *   tamamen KAPALI (bkz. firestore.rules). Konum verildiyse anahtara ~1.1km'lik
 *   ızgaraya yuvarlanmış hâliyle eklenir — konum-yanlı (locationBias'lı) sonuç
 *   listesi bir kullanıcıdan BAŞKA (uzak) bir kullanıcıya SIZMASIN diye (bkz.
 *   nearbyServicesCore.ts `buildServiceSearchCacheKey` yorumu). Önbellek
 *   isabetinde kota HİÇ tüketilmez (bkz. nearbyServicesCore.ts `resolveNearbyServices`).
 *
 * KONUM (opsiyonel): `lat`/`lng` geçerliyse (bkz. `normalizeNearbyServicesLocation`)
 * Places aramasına `locationBias` eklenir ve sonuçlar kullanıcıya mesafeye göre
 * ARTAN sırada döner (`distanceMeters`); geçersiz/eksikse hata verilmez, arama
 * konumsuz (eski davranış) devam eder.
 */
import { FieldValue, Timestamp, getFirestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions/v2";
import { defineSecret } from "firebase-functions/params";
import { HttpsError, onCall } from "firebase-functions/v2/https";

import {
  DAILY_PLACES_SEARCH_LIMIT,
  NEARBY_SERVICES_TEXT_MAX_LENGTH,
  NearbyServiceResult,
  NearbyServicesCacheEntry,
  NearbyServicesCoreError,
  NearbyServicesDeps,
  NearbyServicesResponse,
  buildServiceSearchCacheKey,
  isUnderDailyPlacesSearchLimit,
  isValidNearbyServicesText,
  normalizeNearbyServicesLocation,
  resolveNearbyServices,
} from "./nearbyServicesCore";

const REGION = "europe-west1";

export const googlePlacesApiKey = defineSecret("GOOGLE_PLACES_API_KEY");

interface NearbyServicesRequestData {
  brand: string;
  city: string;
  /** Opsiyonel — doğrulama [normalizeNearbyServicesLocation]'da, geçersizse konumsuz devam edilir. */
  lat?: number;
  lng?: number;
}

/** Firestore'dan `.data()` ile okunan, henüz doğrulanmamış ham önbellek alanları. */
interface RawServiceSearchCacheDoc {
  results?: unknown;
  cachedAt?: unknown;
}

/**
 * [NearbyServicesCoreError]'ı callable'ın döneceği [HttpsError]'a çevirir —
 * parseReceipt.ts/thhPetition.ts'teki `toHttpsError` ile AYNI mantık: anahtar
 * yok/401 -> internal "yapılandırma hatası", kota/429 -> resource-exhausted.
 * Her callable kendi hata haritasını tutar (bkz. parseCore.ts dosya başı yorumu).
 */
function toHttpsError(error: NearbyServicesCoreError): HttpsError {
  switch (error.kind) {
    case "quota":
      return new HttpsError("resource-exhausted", error.message);
    case "auth":
    case "api":
    case "unknown":
    default:
      return new HttpsError("internal", error.message);
  }
}

export const nearbyServices = onCall(
  {
    region: REGION,
    secrets: [googlePlacesApiKey],
    // parseReceipt/thhPetition'daki AI çağrısı yok — hafif bir HTTP isteği;
    // 512MiB'a gerek yok.
    memory: "256MiB",
    timeoutSeconds: 30,
    // Diğer callable'larla (parseReceipt, thhPetition, deleteAccount) TUTARLI:
    // App Check yaptırımı Firebase konsolunda henüz açık değil.
    enforceAppCheck: false,
  },
  async (request): Promise<NearbyServicesResponse> => {
    if (!request.auth) {
      throw new HttpsError(
        "unauthenticated",
        "Bu işlev yalnızca kimlik doğrulamalı çağrılarla kullanılabilir."
      );
    }

    const data = (request.data ?? {}) as Partial<NearbyServicesRequestData>;
    const { brand, city } = data;

    if (!isValidNearbyServicesText(brand)) {
      throw new HttpsError(
        "invalid-argument",
        `brand alanı boş olamaz ve en fazla ${NEARBY_SERVICES_TEXT_MAX_LENGTH} karakter olabilir.`
      );
    }
    if (!isValidNearbyServicesText(city)) {
      throw new HttpsError(
        "invalid-argument",
        `city alanı boş olamaz ve en fazla ${NEARBY_SERVICES_TEXT_MAX_LENGTH} karakter olabilir.`
      );
    }
    // lat/lng geçersizse (sayı değil/sonsuz-NaN/aralık dışı) HATA VERİLMEZ —
    // konumsuz aramaya devam edilir (bkz. normalizeNearbyServicesLocation).
    const location = normalizeNearbyServicesLocation(data.lat, data.lng);

    const uid = request.auth.uid;
    const db = getFirestore();
    const cacheKey = buildServiceSearchCacheKey(brand, city, location);
    // Önbellek: KÖK koleksiyon, istemciye tamamen kapalı (bkz. firestore.rules).
    const cacheRef = db.collection("serviceSearchCache").doc(cacheKey);
    // Günlük kota: users/{uid}/placesCounters/{YYYY-MM-DD} — thhPetition.ts'teki
    // thhPetitionCounters ile BİREBİR aynı yol/desen.
    const counterRef = db
      .collection("users")
      .doc(uid)
      .collection("placesCounters")
      .doc(new Date().toISOString().slice(0, 10));

    const deps: NearbyServicesDeps = {
      apiKey: googlePlacesApiKey.value().trim(),
      // globalThis'e bind edilir: bazı ortamlarda `fetch` referansı global
      // this'ten koparılırsa "Illegal invocation" riski taşır.
      fetchImpl: globalThis.fetch.bind(globalThis),

      readCache: async (key): Promise<NearbyServicesCacheEntry | null> => {
        try {
          const snap = await cacheRef.get();
          if (!snap.exists) return null;
          const raw = snap.data() as RawServiceSearchCacheDoc | undefined;
          if (
            !raw ||
            !Array.isArray(raw.results) ||
            !(raw.cachedAt instanceof Timestamp)
          ) {
            return null;
          }
          return {
            results: raw.results as NearbyServiceResult[],
            cachedAtMs: raw.cachedAt.toMillis(),
          };
        } catch (error) {
          // Önbellek okunamazsa Places'e düşülür (fail-open) — bir Firestore
          // okuma hatası kullanıcının aramasını engellemez.
          // NOT: uid buraya BİLEREK eklenmez — cacheKey konum verildiyse
          // yuvarlanmış GPS içerir (~1.1km ızgara, bkz. dosya başı yorumu);
          // uid + konum-içerikli cacheKey AYNI log satırında olursa Cloud
          // Logging'de kimlik<->yaklaşık konum eşleşmesi oluşur — gizlilik
          // politikasıyla ("konum hesabınızla ilişkilendirilip saklanmaz")
          // çelişir. cacheKey kullanıcıya özgü DEĞİL (bölgedeki herkes aynı
          // cache'i paylaşır) — yalnız o teşhis için loglanır.
          logger.error("nearbyServices: önbellek okunamadı", {
            cacheKey: key,
            message: (error as Error)?.message,
          });
          return null;
        }
      },

      writeCache: async (key, entry) => {
        try {
          await cacheRef.set({
            results: entry.results,
            cachedAt: Timestamp.fromMillis(entry.cachedAtMs),
            brand,
            city,
          });
        } catch (error) {
          // Yazma hatası kullanıcıya yansımaz — sonuç zaten üretildi; yalnız
          // bir sonraki çağrı önbellekten değil tekrar Places'ten dönecek.
          // NOT: uid burada da BİLEREK yok — yukarıdaki readCache hata
          // yorumuna bkz. (uid + konum-içerikli cacheKey birlikte loglanmaz).
          logger.error("nearbyServices: önbellek yazılamadı", {
            cacheKey: key,
            message: (error as Error)?.message,
          });
        }
      },

      // Kontrol+artırma TEK transaction'da (thhPetition.ts ile BİREBİR aynı
      // desen): aksi halde eşzamanlı istekler sayaç güncellenmeden okuyup
      // limiti hep birlikte aşabilirdi.
      consumeQuota: async () => {
        try {
          await db.runTransaction(async (tx) => {
            const snap = await tx.get(counterRef);
            const current = (snap.data()?.count as number | undefined) ?? 0;
            if (!isUnderDailyPlacesSearchLimit(current)) {
              throw new HttpsError(
                "resource-exhausted",
                `Günde en fazla ${DAILY_PLACES_SEARCH_LIMIT} yakındaki servis araması yapabilirsin. Yarın tekrar deneyebilirsin.`
              );
            }
            tx.set(
              counterRef,
              { count: FieldValue.increment(1), updatedAt: Timestamp.now() },
              { merge: true }
            );
          });
        } catch (error) {
          if (error instanceof HttpsError) throw error;
          logger.error("nearbyServices: kota kontrolü başarısız", {
            uid,
            message: (error as Error)?.message,
          });
          throw new HttpsError("internal", "Yakındaki servisler aranamadı.");
        }
      },
    };

    try {
      return await resolveNearbyServices({ brand, city, location }, deps, { uid });
    } catch (error) {
      if (error instanceof HttpsError) throw error;
      if (error instanceof NearbyServicesCoreError) throw toHttpsError(error);
      logger.error("nearbyServices: beklenmeyen hata", {
        uid,
        name: (error as Error)?.name,
        message: (error as Error)?.message,
      });
      throw new HttpsError("internal", "Yakındaki servisler aranamadı.");
    }
  }
);
