import Anthropic from "@anthropic-ai/sdk";
import {
  DocumentSnapshot,
  FieldValue,
  Timestamp,
  getFirestore,
} from "firebase-admin/firestore";
import { logger } from "firebase-functions/v2";
import { HttpsError, onCall } from "firebase-functions/v2/https";

import { ParseCoreError } from "./parseCore";
import { anthropicApiKey } from "./parseReceipt";
import {
  DAILY_THH_PETITION_LIMIT,
  RawThhPetitionProductDoc,
  THH_FAULT_DESCRIPTION_MAX_LENGTH,
  isUnderDailyPetitionLimit,
  ThhPetitionResponse,
  ThhRemedy,
  generateThhPetitionDraft,
  isThhRemedy,
  isValidFaultDescription,
  validateThhPetitionProduct,
} from "./thhPetitionCore";

const REGION = "europe-west1";

interface ThhPetitionRequestData {
  productId: string;
  faultDescription: string;
  remedy: ThhRemedy;
}

/**
 * [ParseCoreError]'ı callable'ın döneceği [HttpsError]'a çevirir —
 * parseReceipt.ts'teki `toHttpsError` ile BİREBİR aynı harita (401/diğer AI
 * hataları -> "internal" yapılandırma hatası, kredi/429 -> "resource-exhausted").
 * parseReceipt.ts'in kendi private fonksiyonunu import edip paylaşmak yerine
 * burada yeniden tanımlanması BİLİNÇLİ: her callable kendi hata haritasını
 * tutar (mevcut kod tabanının deseni, bkz. parseCore.ts dosya başı yorumu).
 */
function toHttpsError(error: ParseCoreError): HttpsError {
  switch (error.kind) {
    case "credit":
    case "rate_limit":
      return new HttpsError("resource-exhausted", error.message);
    case "auth":
    case "api":
    case "empty_response":
    case "unparseable":
    case "unknown":
    default:
      return new HttpsError("internal", error.message);
  }
}

/**
 * Callable Cloud Function: kullanıcının kayıtlı bir ürünü için Tüketici
 * Hakem Heyeti (THH) başvuru dilekçesi TASLAĞI üretir.
 *
 * GÜVENLİK/GİZLİLİK (İHLAL EDİLEMEZ):
 * - Ürün verisi istemciden PARAMETRE olarak ALINMAZ — yalnızca
 *   `users/{request.auth.uid}/products/{productId}` yolundan SUNUCUDA
 *   okunur. Böylece kimlik doğrulamalı herhangi bir kullanıcı başka birinin
 *   productId'sini vererek onun ürün/fatura bilgisiyle dilekçe ÜRETEMEZ
 *   (deleteAccount.ts'teki "uid yalnız request.auth'tan" ilkesiyle aynı).
 * - Başvuru sahibinin kimliği (ad, TCKN, adres, telefon) bu fonksiyonun
 *   giriş şemasında (ThhPetitionRequestData) hiç YOK ve thhPetitionCore.ts
 *   hiçbir yerde bu alanları üretmez — bkz. thhPetitionCore.ts dosya başı
 *   yorumu.
 */
export const thhPetition = onCall(
  {
    region: REGION,
    secrets: [anthropicApiKey],
    memory: "512MiB",
    timeoutSeconds: 60,
    // Diğer callable'larla (parseReceipt, deleteAccount) TUTARLI: App Check
    // yaptırımı Firebase konsolunda henüz açık değil.
    enforceAppCheck: false,
  },
  async (request): Promise<ThhPetitionResponse> => {
    if (!request.auth) {
      throw new HttpsError(
        "unauthenticated",
        "Bu işlev yalnızca kimlik doğrulamalı çağrılarla kullanılabilir."
      );
    }

    const data = (request.data ?? {}) as Partial<ThhPetitionRequestData>;
    const { productId, faultDescription, remedy } = data;

    if (typeof productId !== "string" || productId.length === 0) {
      throw new HttpsError("invalid-argument", "productId alanı zorunludur.");
    }
    if (!isValidFaultDescription(faultDescription)) {
      throw new HttpsError(
        "invalid-argument",
        `faultDescription alanı boş olamaz ve en fazla ${THH_FAULT_DESCRIPTION_MAX_LENGTH} karakter olabilir.`
      );
    }
    if (!isThhRemedy(remedy)) {
      throw new HttpsError(
        "invalid-argument",
        "remedy alanı 'onarim' | 'degisim' | 'indirim' | 'iade' değerlerinden biri olmalıdır."
      );
    }

    const uid = request.auth.uid;
    const db = getFirestore();

    let productSnap: DocumentSnapshot;
    try {
      productSnap = await db.doc(`users/${uid}/products/${productId}`).get();
    } catch (error) {
      logger.error("thhPetition: ürün okunamadı", {
        uid,
        productId,
        message: (error as Error)?.message,
      });
      throw new HttpsError("internal", "Ürün kaydı okunamadı.");
    }

    const rawProduct = productSnap.exists ? productSnap.data() : undefined;
    if (!rawProduct) {
      throw new HttpsError("not-found", "Ürün bulunamadı.");
    }

    const validation = validateThhPetitionProduct(
      rawProduct as RawThhPetitionProductDoc
    );
    if (!validation.ok || !validation.product) {
      logger.error("thhPetition: ürün kaydı eksik/bozuk", {
        uid,
        productId,
        missingFields: validation.missingFields,
      });
      throw new HttpsError(
        "failed-precondition",
        `Ürün kaydı dilekçe için eksik: ${validation.missingFields.join(", ")}`
      );
    }

    // Günlük kota (users/{uid}/thhPetitionCounters/{YYYY-MM-DD}). Kontrol ve
    // artırma TEK transaction'da: aksi halde eşzamanlı gönderilen istekler
    // sayaç güncellenmeden okuma yapıp limiti hep birlikte aşabilirdi. Sayaç
    // AI çağrısından ÖNCE artırılır — maliyet tarafında fail-closed davranıyoruz;
    // başarısız bir üretim bir hakkı yakar ama sınırsız harcamaya kapı açmaz.
    const counterRef = db
      .collection("users")
      .doc(uid)
      .collection("thhPetitionCounters")
      .doc(new Date().toISOString().slice(0, 10));
    try {
      await db.runTransaction(async (tx) => {
        const snap = await tx.get(counterRef);
        const current = (snap.data()?.count as number | undefined) ?? 0;
        if (!isUnderDailyPetitionLimit(current)) {
          throw new HttpsError(
            "resource-exhausted",
            `Günde en fazla ${DAILY_THH_PETITION_LIMIT} dilekçe taslağı oluşturabilirsin. Yarın tekrar deneyebilirsin.`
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
      logger.error("thhPetition: kota kontrolü başarısız", {
        uid,
        message: (error as Error)?.message,
      });
      throw new HttpsError("internal", "Dilekçe taslağı oluşturulamadı.");
    }

    // Yapıştırmadan gelebilecek satır sonu/boşluklara karşı koruma (parseReceipt.ts'teki gibi).
    const client = new Anthropic({ apiKey: anthropicApiKey.value().trim() });

    try {
      return await generateThhPetitionDraft(
        client,
        { product: validation.product, faultDescription, remedy },
        { uid, productId }
      );
    } catch (error) {
      if (error instanceof ParseCoreError) throw toHttpsError(error);
      logger.error("thhPetition: beklenmeyen hata", {
        uid,
        productId,
        name: (error as Error)?.name,
        message: (error as Error)?.message,
      });
      throw new HttpsError("internal", "Dilekçe taslağı oluşturulamadı.");
    }
  }
);
