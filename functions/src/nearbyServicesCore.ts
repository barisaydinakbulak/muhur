/**
 * `nearbyServices` Cloud Function'ının ağ çağrısı (Google Places Text Search)
 * ve yanıt dönüşümünü içeren fakat `onCall`/`HttpsError`/`firebase-admin`
 * İÇERMEYEN çekirdek modülü — gerçek Firebase ortamı olmadan test edilebilir
 * (bkz. parseCore.ts, thhPetitionCore.ts dosya başı yorumları).
 *
 * NEDEN SUNUCUDA (bkz. docs/yetkili-servis-veri-arastirmasi.md §3): Google
 * Places API anahtarı istemciye GÖMÜLEMEZ — APK'dan çıkarılıp başkası
 * tarafından kullanılırsa oluşan fatura anahtarın SAHİBİNE yazılır. Anahtar
 * yalnızca sunucu tarafında, Secret Manager'dan (`GOOGLE_PLACES_API_KEY`,
 * bkz. nearbyServices.ts) okunur ve bu modüle parametre olarak geçirilir.
 *
 * FIRESTORE'A DOKUNMAZ (kasıtlı — parseCore.ts ile aynı gerekçe): önbellek
 * okuma/yazma ve günlük kota tüketimi [NearbyServicesDeps] ile ENJEKTE
 * edilir; gerçek Firestore implementasyonları nearbyServices.ts'te (Admin
 * SDK ile) kurulur. Böylece "önbellek isabetinde Places'e ikinci kez
 * gidilmiyor" ve "kota yalnız gerçek aramada tüketiliyor" davranışları
 * gerçek Firebase ortamı/emulator olmadan test edilebilir (bkz. __tests__).
 */
import { logger } from "firebase-functions/v2";

// ---------------------------------------------------------------------------
// Girdi doğrulama
// ---------------------------------------------------------------------------

/** brand/city alanları için üst uzunluk sınırı — "makul uzunluk" doğrulaması. */
export const NEARBY_SERVICES_TEXT_MAX_LENGTH = 80;

// Kontrol karakterleri: 0x00-0x1F (NUL..US) ve 0x7F (DEL).
// eslint-disable-next-line no-control-regex -- kontrol karakteri taraması kasıtlı
const CONTROL_CHAR_PATTERN = /[\x00-\x1F\x7F]/;

/**
 * brand/city girişleri için ortak doğrulama: string, boş değil (trim sonrası),
 * [NEARBY_SERVICES_TEXT_MAX_LENGTH] karakteri aşmıyor ve kontrol karakteri
 * içermiyor mu?
 */
export function isValidNearbyServicesText(value: unknown): value is string {
  if (typeof value !== "string") return false;
  if (value.length === 0 || value.length > NEARBY_SERVICES_TEXT_MAX_LENGTH) {
    return false;
  }
  if (value.trim().length === 0) return false;
  if (CONTROL_CHAR_PATTERN.test(value)) return false;
  return true;
}

export interface NearbyServicesInput {
  brand: string;
  city: string;
}

// ---------------------------------------------------------------------------
// Önbellek (serviceSearchCache/{brand}_{city}, 30 gün) — bkz. nearbyServices.ts
// ---------------------------------------------------------------------------

export const NEARBY_SERVICES_CACHE_TTL_DAYS = 30;

const MS_PER_DAY = 24 * 60 * 60 * 1000;

/**
 * Firestore doküman ID'si `/` içeremez; marka/şehir metinleri normalde
 * içermez ama savunmacı olarak değiştirilir. trim+lowercase, aynı
 * (brand, city) çiftinin büyük/küçük harf ya da baştaki/sondaki boşluk
 * farklılıklarında da AYNI önbellek anahtarına düşmesi için — cache-hit
 * oranını artırır, doğruluğu etkilemez (yalnızca bir anahtar, kullanıcıya
 * gösterilmez).
 */
function normalizeForCacheKey(value: string): string {
  return value.trim().toLowerCase().replace(/\//g, "-");
}

/** `serviceSearchCache/{brand}_{city}` dokümanının ID'si. */
export function buildServiceSearchCacheKey(brand: string, city: string): string {
  return `${normalizeForCacheKey(brand)}_${normalizeForCacheKey(city)}`;
}

/** [cachedAtMs], [nowMs]'e göre hâlâ TTL içindeyse true. */
export function isCacheEntryFresh(
  cachedAtMs: number,
  nowMs: number,
  ttlDays: number = NEARBY_SERVICES_CACHE_TTL_DAYS
): boolean {
  return nowMs - cachedAtMs < ttlDays * MS_PER_DAY;
}

// ---------------------------------------------------------------------------
// Günlük kota (users/{uid}/placesCounters/{YYYY-MM-DD}) — eşik burada, kontrol+
// artırma transaction'ı thhPetition.ts'teki desenle BİREBİR nearbyServices.ts'te.
// ---------------------------------------------------------------------------

/** Kullanıcı başına GÜNLÜK "yakındaki servis" arama limiti (Places çağrısı paralı). */
export const DAILY_PLACES_SEARCH_LIMIT = 30;

/** [currentCount], günlük arama limitinin altındaysa true. */
export function isUnderDailyPlacesSearchLimit(
  currentCount: number,
  limit: number = DAILY_PLACES_SEARCH_LIMIT
): boolean {
  return currentCount < limit;
}

// ---------------------------------------------------------------------------
// Google Places Text Search (New)
// ---------------------------------------------------------------------------

const PLACES_SEARCH_TEXT_URL = "https://places.googleapis.com/v1/places:searchText";
const PLACES_REGION_CODE = "TR";
const PLACES_LANGUAGE_CODE = "tr";

/**
 * Yalnız ihtiyacımız olan alanlar — FieldMask'e YENİ bir alan eklerken bunun
 * maliyeti artırdığını unutma (bkz. dosya başı yorumu ve araştırma dokümanı §3).
 */
const PLACES_FIELD_MASK =
  "places.displayName,places.formattedAddress,places.nationalPhoneNumber,places.googleMapsUri";

/** Lisans şartı (bkz. araştırma dokümanı §3.3): sonuçlar gösterilirken sabit metin. */
export const PLACES_ATTRIBUTION = "Powered by Google";

export function buildPlacesSearchQuery(input: NearbyServicesInput): string {
  return `${input.brand.trim()} yetkili servis ${input.city.trim()}`;
}

export interface NearbyServiceResult {
  name: string;
  address: string;
  phone: string | null;
  mapsUrl: string;
}

export interface NearbyServicesResponse {
  results: NearbyServiceResult[];
  attribution: string;
}

interface PlacesRawDisplayName {
  text?: string;
  languageCode?: string;
}

interface PlacesRawPlace {
  displayName?: PlacesRawDisplayName;
  formattedAddress?: string;
  nationalPhoneNumber?: string;
  googleMapsUri?: string;
}

/** `places:searchText`'in başarılı (200) yanıtı — yalnız istediğimiz alanlar. */
export interface PlacesSearchTextRawResponse {
  places?: PlacesRawPlace[];
}

interface PlacesErrorBody {
  error?: {
    code?: number;
    message?: string;
    status?: string;
  };
}

export type NearbyServicesErrorKind = "auth" | "quota" | "api" | "unknown";

/** nearbyServicesCore'un tüm hataları için tek tip — çağıran `kind`e göre haritalar. */
export class NearbyServicesCoreError extends Error {
  readonly kind: NearbyServicesErrorKind;
  readonly status?: number;

  constructor(kind: NearbyServicesErrorKind, message: string, status?: number) {
    super(message);
    this.name = "NearbyServicesCoreError";
    this.kind = kind;
    this.status = status;
  }
}

/**
 * Places Text Search'e HTTP POST atar. `fetchImpl` enjekte edilir (thhPetitionCore.ts'in
 * `Anthropic` client'ı almasıyla aynı gerekçe: gerçek ağ çağrısı olmadan test
 * edilebilir). Hata haritalama parseReceipt.ts'teki gibi: anahtar yok/401 ->
 * "auth" (çağıran internal'a çevirir), kota/429 -> "quota" (resource-exhausted),
 * diğerleri -> "api" (internal).
 */
export async function callPlacesTextSearch(
  fetchImpl: typeof fetch,
  query: string,
  apiKey: string,
  logContext: Record<string, unknown> = {}
): Promise<PlacesSearchTextRawResponse> {
  let response: Response;
  try {
    response = await fetchImpl(PLACES_SEARCH_TEXT_URL, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "X-Goog-Api-Key": apiKey,
        "X-Goog-FieldMask": PLACES_FIELD_MASK,
      },
      body: JSON.stringify({
        textQuery: query,
        regionCode: PLACES_REGION_CODE,
        languageCode: PLACES_LANGUAGE_CODE,
      }),
    });
  } catch (error) {
    logger.error("nearbyServicesCore: Places isteği gönderilemedi", {
      ...logContext,
      message: (error as Error)?.message,
    });
    throw new NearbyServicesCoreError(
      "unknown",
      "Servis arama isteği gönderilemedi."
    );
  }

  let body: unknown;
  try {
    body = await response.json();
  } catch {
    body = undefined;
  }

  if (!response.ok) {
    const status = response.status;
    const googleStatus = (body as PlacesErrorBody | undefined)?.error?.status;
    // Google'ın açıklama metni de loglanır: `status`/`googleStatus` ikilisi
    // "INVALID_ARGUMENT" demekten öteye gitmiyor, hangi alanın reddedildiğini
    // yalnız bu metin söylüyor. Anahtar ya da kullanıcı verisi İÇERMEZ —
    // yalnız API'nin şema hatası açıklamasıdır.
    const googleMessage = (body as PlacesErrorBody | undefined)?.error?.message;
    logger.error("nearbyServicesCore: Places API hatası", {
      ...logContext,
      status,
      googleStatus,
      googleMessage,
    });

    // RESOURCE_EXHAUSTED/429 ÖNCE kontrol edilir: Google bazen kota aşımını
    // 403 (PERMISSION_DENIED HTTP durumu ama RESOURCE_EXHAUSTED gövde
    // statüsü) ile döner — gövdedeki makine-okunur `status` alanı çıplak HTTP
    // koduna göre daha güvenilir, bu yüzden 401/403 auth kontrolünden ÖNCE
    // gelir (aksi halde bir kota hatası yanlışlıkla "yapılandırma hatası"
    // olarak internal'a düşerdi).
    if (status === 429 || googleStatus === "RESOURCE_EXHAUSTED") {
      throw new NearbyServicesCoreError(
        "quota",
        "Servis arama isteği şu anda yoğun, birazdan tekrar deneyin.",
        status
      );
    }
    if (status === 401 || status === 403) {
      throw new NearbyServicesCoreError(
        "auth",
        "Servis arama yapılandırma hatası (anahtar).",
        status
      );
    }
    throw new NearbyServicesCoreError(
      "api",
      `Servis arama hatası (${status}).`,
      status
    );
  }

  return (body ?? {}) as PlacesSearchTextRawResponse;
}

/**
 * Places yanıtını çıktı şemasına çevirir (SAF — ağ çağrısı yok). `displayName`
 * (dolayısıyla `name`) olmayan sonuçlar ATLANIR — isimsiz bir servis kaydı
 * kullanıcıya faydasız. `phone` alanı Places yanıtında yoksa `null` döner
 * (asla boş string değil — istemci `phone == null` ile "ara" düğmesini gizler).
 */
export function mapPlacesResponseToResults(
  raw: PlacesSearchTextRawResponse
): NearbyServiceResult[] {
  const places = Array.isArray(raw?.places) ? raw.places : [];
  const results: NearbyServiceResult[] = [];

  for (const place of places) {
    const name = place.displayName?.text?.trim();
    if (!name) continue;

    results.push({
      name,
      address: place.formattedAddress?.trim() || "",
      phone: place.nationalPhoneNumber?.trim() || null,
      mapsUrl: place.googleMapsUri?.trim() || "",
    });
  }

  return results;
}

/** Sorgu kurma + Places çağrısı + yanıt dönüşümünü zincirler. */
export async function fetchNearbyServicesFromPlaces(
  fetchImpl: typeof fetch,
  input: NearbyServicesInput,
  apiKey: string,
  logContext: Record<string, unknown> = {}
): Promise<NearbyServiceResult[]> {
  const query = buildPlacesSearchQuery(input);
  const raw = await callPlacesTextSearch(fetchImpl, query, apiKey, logContext);
  return mapPlacesResponseToResults(raw);
}

// ---------------------------------------------------------------------------
// Orkestrasyon: önbellek -> (isabetsizse) kota -> Places -> önbelleğe yaz
// ---------------------------------------------------------------------------

export interface NearbyServicesCacheEntry {
  results: NearbyServiceResult[];
  cachedAtMs: number;
}

/**
 * Firestore'a dokunan üç bağımlılık ENJEKTE edilir (bkz. dosya başı yorumu).
 * nearbyServices.ts gerçek Admin SDK implementasyonlarını kurar; testler
 * sahte (in-memory) implementasyonlar verir.
 */
export interface NearbyServicesDeps {
  fetchImpl: typeof fetch;
  apiKey: string;
  readCache: (cacheKey: string) => Promise<NearbyServicesCacheEntry | null>;
  writeCache: (cacheKey: string, entry: NearbyServicesCacheEntry) => Promise<void>;
  /** Kota kontrol+artırma — limit aşılmışsa reddetmeli (thhPetition.ts deseni). */
  consumeQuota: () => Promise<void>;
  /** Test edilebilirlik için enjekte edilir; üretimde belirtilmezse `Date.now()`. */
  nowMs?: number;
}

/**
 * `nearbyServices` callable'ının uçtan uca akışı: ÖNCE önbellek kontrol edilir
 * (isabetse Places'e HİÇ gidilmez, kota HİÇ tüketilmez — "aynı sorguyu her
 * açılışta tekrarlamak anlamsız"); yalnız isabetsizse (yok/süresi geçmiş) kota
 * tüketilir (Places çağrısından ÖNCE — thhPetition.ts'teki "fail-closed"
 * gerekçeyle aynı: başarısız bir arama bir hakkı yakar ama sınırsız harcamaya
 * kapı açmaz), Places çağrılır ve sonuç önbelleğe yazılır.
 */
export async function resolveNearbyServices(
  input: NearbyServicesInput,
  deps: NearbyServicesDeps,
  logContext: Record<string, unknown> = {}
): Promise<NearbyServicesResponse> {
  const cacheKey = buildServiceSearchCacheKey(input.brand, input.city);
  const nowMs = deps.nowMs ?? Date.now();

  const cached = await deps.readCache(cacheKey);
  if (cached && isCacheEntryFresh(cached.cachedAtMs, nowMs)) {
    return { results: cached.results, attribution: PLACES_ATTRIBUTION };
  }

  await deps.consumeQuota();

  const results = await fetchNearbyServicesFromPlaces(
    deps.fetchImpl,
    input,
    deps.apiKey,
    logContext
  );
  await deps.writeCache(cacheKey, { results, cachedAtMs: nowMs });

  return { results, attribution: PLACES_ATTRIBUTION };
}
