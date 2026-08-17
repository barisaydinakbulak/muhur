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
  /** Doğrulanmış (bkz. [normalizeNearbyServicesLocation]) kullanıcı konumu — opsiyonel. */
  location?: NearbyServicesLocation | null;
}

// ---------------------------------------------------------------------------
// Konum (opsiyonel) — sonuçları mesafeye göre sıralamak ve Places aramasını
// kullanıcıya yakın sonuçlara yöneltmek (locationBias) için kullanılır.
// ---------------------------------------------------------------------------

export interface NearbyServicesLocation {
  lat: number;
  lng: number;
}

/**
 * lat/lng girdisini doğrular ve normalize eder: sayı, sonlu (NaN/Infinity
 * değil), lat [-90,90], lng [-180,180] aralığında mı? Geçersizse (ya da
 * biri eksikse) `null` döner — ÇAĞIRAN bunu hata SAYMAZ, aramaya konumsuz
 * devam eder (bkz. nearbyServices.ts): konum izni verilmemiş olması ya da
 * istemciden bozuk veri gelmesi aramayı ENGELLEMEMELİ.
 */
export function normalizeNearbyServicesLocation(
  lat: unknown,
  lng: unknown
): NearbyServicesLocation | null {
  if (typeof lat !== "number" || typeof lng !== "number") return null;
  if (!Number.isFinite(lat) || !Number.isFinite(lng)) return null;
  if (lat < -90 || lat > 90) return null;
  if (lng < -180 || lng > 180) return null;
  return { lat, lng };
}

/**
 * İki koordinat arasındaki büyük çember mesafesi (METRE), haversine formülü.
 * SAF fonksiyon — ağ/Firestore çağrısı yok, ayrı test edilir.
 */
export function haversineDistanceMeters(
  lat1: number,
  lng1: number,
  lat2: number,
  lng2: number
): number {
  const EARTH_RADIUS_METERS = 6371000;
  const toRadians = (deg: number) => (deg * Math.PI) / 180;
  const dLat = toRadians(lat2 - lat1);
  const dLng = toRadians(lng2 - lng1);
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(toRadians(lat1)) * Math.cos(toRadians(lat2)) * Math.sin(dLng / 2) ** 2;
  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  return EARTH_RADIUS_METERS * c;
}

// ---------------------------------------------------------------------------
// Önbellek (serviceSearchCache/{brand}_{city}[_g{lat}_{lng}], 30 gün) — bkz.
// nearbyServices.ts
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

/**
 * Önbellek anahtarına eklenen konum ızgara hassasiyeti: 2 ondalık basamak ≈
 * 1.1 km'lik bir hücre. NEDEN 2 ONDALIK (ÖNBELLEK TUZAĞI kararı): Places
 * çağrısına konum eklendiğinde (`locationBias`) dönen sonuç LİSTESİ o
 * kullanıcıya özel hâle gelir — anahtar konumu içermezse bir kullanıcının
 * konumuna göre gelen liste BAŞKA (uzak) bir kullanıcıya servis edilir
 * (bkz. nearbyServices.ts dosya başı yorumu). Tam hassasiyet (ör. 6 ondalık
 * ~11cm) her isteği ayrı anahtara düşürüp önbelleği işlevsiz kılardı; 2
 * ondalık hem "yakın konumdaki kullanıcılar önbelleği paylaşır" faydasını
 * korur hem sonuç listesinin kullanıcının gerçek yakınına ait olmasını
 * yeterince garanti eder. Konumsuz çağrılar (lat/lng yok/geçersiz) ESKİ
 * (`brand_city`) anahtarla çalışmaya devam eder — geriye dönük uyumlu.
 */
const CACHE_KEY_LOCATION_DECIMALS = 2;

function roundForCacheKey(value: number): string {
  return value.toFixed(CACHE_KEY_LOCATION_DECIMALS);
}

/**
 * `serviceSearchCache/{brand}_{city}[_g{lat}_{lng}]` dokümanının ID'si.
 * `location` verildiyse ızgaraya yuvarlanmış hâliyle anahtara eklenir (bkz.
 * [CACHE_KEY_LOCATION_DECIMALS] yorumu); verilmediyse eski (konumsuz)
 * anahtar biçimi korunur.
 */
export function buildServiceSearchCacheKey(
  brand: string,
  city: string,
  location?: NearbyServicesLocation | null
): string {
  const base = `${normalizeForCacheKey(brand)}_${normalizeForCacheKey(city)}`;
  if (!location) return base;
  return `${base}_g${roundForCacheKey(location.lat)}_${roundForCacheKey(location.lng)}`;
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
 * `places.location`: sonuçları kullanıcı konumuna göre sıralamak (haversine)
 * için gerekli — konum verilmese de eklenmesi (ihmal edilebilir ek maliyet)
 * tek FieldMask'i hem konumlu hem konumsuz çağrı için kullanmaya izin verir.
 */
const PLACES_FIELD_MASK =
  "places.displayName,places.formattedAddress,places.nationalPhoneNumber,places.googleMapsUri,places.location";

/**
 * `locationBias` dairesinin yarıçapı (metre). Places Text Search'te
 * `locationBias` sonuçları KISITLAMAZ, yalnız ÖNCELİKLENDİRİR (regionCode
 * zaten ülkeyi, sorgudaki şehir adı zaten şehri sınırlıyor) — bu yalnız o
 * şehir içinde kullanıcının konumuna yakınlığı öne çıkarır. 30 km: bir
 * şehrin çoğu ilçesini kapsayan, "yakındaki" için makul bir yarıçap; çok
 * küçük olsaydı şehrin diğer ucundaki tek yetkili servis geride kalabilirdi.
 */
const PLACES_LOCATION_BIAS_RADIUS_METERS = 30000;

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
  /** Places'ten dönen koordinat — yoksa `null`. */
  lat: number | null;
  lng: number | null;
  /**
   * Kullanıcı konumuna göre haversine mesafesi (METRE) — yalnız arama
   * konumla yapıldıysa VE bu sonucun `lat`/`lng`'i varsa doldurulur; aksi
   * halde `null` (bkz. [sortResultsByDistance]).
   */
  distanceMeters: number | null;
}

export interface NearbyServicesResponse {
  results: NearbyServiceResult[];
  attribution: string;
}

interface PlacesRawDisplayName {
  text?: string;
  languageCode?: string;
}

interface PlacesRawLocation {
  latitude?: number;
  longitude?: number;
}

interface PlacesRawPlace {
  displayName?: PlacesRawDisplayName;
  formattedAddress?: string;
  nationalPhoneNumber?: string;
  googleMapsUri?: string;
  location?: PlacesRawLocation;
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
 *
 * `location` verildiyse istek gövdesine `locationBias` dairesi eklenir (bkz.
 * [PLACES_LOCATION_BIAS_RADIUS_METERS]); verilmediyse gövdede `locationBias`
 * HİÇ yer almaz (eski davranışla birebir aynı istek).
 */
export async function callPlacesTextSearch(
  fetchImpl: typeof fetch,
  query: string,
  apiKey: string,
  location?: NearbyServicesLocation | null,
  logContext: Record<string, unknown> = {}
): Promise<PlacesSearchTextRawResponse> {
  const requestBody: Record<string, unknown> = {
    textQuery: query,
    regionCode: PLACES_REGION_CODE,
    languageCode: PLACES_LANGUAGE_CODE,
  };
  if (location) {
    requestBody.locationBias = {
      circle: {
        center: { latitude: location.lat, longitude: location.lng },
        radius: PLACES_LOCATION_BIAS_RADIUS_METERS,
      },
    };
  }

  let response: Response;
  try {
    response = await fetchImpl(PLACES_SEARCH_TEXT_URL, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "X-Goog-Api-Key": apiKey,
        "X-Goog-FieldMask": PLACES_FIELD_MASK,
      },
      body: JSON.stringify(requestBody),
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

/** [value] sonlu bir sayıysa döner, aksi halde `null` (Places bazen alanı hiç göndermez). */
function finiteNumberOrNull(value: number | undefined): number | null {
  return typeof value === "number" && Number.isFinite(value) ? value : null;
}

/**
 * Places yanıtını çıktı şemasına çevirir (SAF — ağ çağrısı yok). `displayName`
 * (dolayısıyla `name`) olmayan sonuçlar ATLANIR — isimsiz bir servis kaydı
 * kullanıcıya faydasız. `phone` alanı Places yanıtında yoksa `null` döner
 * (asla boş string değil — istemci `phone == null` ile "ara" düğmesini gizler).
 * `lat`/`lng` Places'te yoksa `null`; `distanceMeters` burada HER ZAMAN
 * `null`'dur — kullanıcı konumuna göre hesaplama [sortResultsByDistance]'ın işi.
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
      lat: finiteNumberOrNull(place.location?.latitude),
      lng: finiteNumberOrNull(place.location?.longitude),
      distanceMeters: null,
    });
  }

  return results;
}

/**
 * `location` verildiyse her sonucun `distanceMeters`'ını (haversine, bkz.
 * [haversineDistanceMeters]) doldurur ve sonuçları ARTAN mesafeye göre
 * sıralar; koordinatı olmayan sonuçlar sona düşer. `location` verilmediyse
 * sonuçlar DOKUNULMADAN (Places'ten geldiği sırayla) döner.
 */
export function sortResultsByDistance(
  results: NearbyServiceResult[],
  location?: NearbyServicesLocation | null
): NearbyServiceResult[] {
  if (!location) return results;

  return results
    .map((result) => ({
      ...result,
      distanceMeters:
        result.lat != null && result.lng != null
          ? haversineDistanceMeters(location.lat, location.lng, result.lat, result.lng)
          : null,
    }))
    .sort((a, b) => {
      if (a.distanceMeters == null && b.distanceMeters == null) return 0;
      if (a.distanceMeters == null) return 1;
      if (b.distanceMeters == null) return -1;
      return a.distanceMeters - b.distanceMeters;
    });
}

/** Sorgu kurma + Places çağrısı + yanıt dönüşümü + mesafe/sıralamayı zincirler. */
export async function fetchNearbyServicesFromPlaces(
  fetchImpl: typeof fetch,
  input: NearbyServicesInput,
  apiKey: string,
  logContext: Record<string, unknown> = {}
): Promise<NearbyServiceResult[]> {
  const query = buildPlacesSearchQuery(input);
  const raw = await callPlacesTextSearch(fetchImpl, query, apiKey, input.location, logContext);
  const results = mapPlacesResponseToResults(raw);
  return sortResultsByDistance(results, input.location);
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
  const cacheKey = buildServiceSearchCacheKey(input.brand, input.city, input.location);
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
