/**
 * `revenueCatWebhook`'un ağ/servis çağrısı içermeyen saf yardımcıları —
 * gerçek Firebase/RevenueCat ortamı olmadan test edilebilir
 * (bkz. inboundEmailCore.ts deseni).
 */
import { timingSafeEqual } from "crypto";

/**
 * Pro entitlement kimliği — RevenueCat panelinde tanımlı; istemcideki tek
 * kaynakla (`lib/services/revenuecat_service.dart` → `entitlementId`) EŞ
 * TUTULMALI. Boşluklu ve Türkçe karakterli, aynen böyle kullanılır.
 */
export const PRO_ENTITLEMENT_ID = "Mühür Pro";

/**
 * RevenueCat, panelde girilen "Authorization header value" değerini gelen
 * isteğin `Authorization` başlığında AYNEN gönderir. Panelde `Bearer xxx`
 * biçiminde girilmiş olabilir diye baştaki "Bearer " öneki tolere edilir;
 * karşılaştırma zamanlama-sızdırmaz (timingSafeEqual). Header ya da secret
 * boşsa her zaman false — doğrulanmamış istek `isProActive`'e ASLA dokunamaz.
 */
export function verifyRevenueCatAuthHeader(
  header: string | undefined | null,
  expectedSecret: string | undefined | null
): boolean {
  if (!header || !expectedSecret) return false;
  const normalized = header.startsWith("Bearer ")
    ? header.slice("Bearer ".length)
    : header;
  const actual = Buffer.from(normalized, "utf8");
  const expected = Buffer.from(expectedSecret, "utf8");
  // Uzunluk farklıysa timingSafeEqual fırlatır — önce eleriz (uzunluk gizli
  // değil, kısayol zamanlama sızıntısı yaratmaz; bkz. verifyMailgunSignature).
  if (actual.length !== expected.length) return false;
  return timingSafeEqual(actual, expected);
}

/**
 * RevenueCat'in kendi anonim kimlik öneki — `Purchases.logIn(firebaseUid)`
 * çağrılmadan önce oluşan kimlikler böyle başlar. Bunlar Firebase uid
 * DEĞİLDİR ve `users/{uid}` yoluna asla yazılmamalıdır.
 */
export const RC_ANONYMOUS_PREFIX = "$RCAnonymousID:";

/**
 * Aday kimlik listesinden (app_user_id, original_app_user_id, aliases)
 * Firebase uid olarak kullanılabilecek İLKİNİ seçer:
 * - RC anonim kimlikleri elenir (yukarıdaki önek),
 * - boş/beyaz-boşluk elenir,
 * - `/` içerenler elenir (Firestore doküman yolu enjeksiyonuna karşı).
 * Uygun aday yoksa `null` — çağıran eventi yok sayar (misafirde satın alma
 * zaten istemci iş kuralıyla da Pro sayılmaz, bkz. PlanService.isPro).
 */
export function resolveFirebaseUid(
  candidates: readonly (string | undefined | null)[]
): string | null {
  for (const candidate of candidates) {
    if (typeof candidate !== "string") continue;
    const trimmed = candidate.trim();
    if (trimmed.length === 0) continue;
    if (trimmed.startsWith(RC_ANONYMOUS_PREFIX)) continue;
    if (trimmed.includes("/")) continue;
    return trimmed;
  }
  return null;
}

/**
 * `isProActive = true` yazdıran event tipleri. DİKKAT: `CANCELLATION` burada
 * da [DEACTIVATING_EVENT_TYPES]'ta da YOK — RevenueCat'te CANCELLATION
 * "yenileme kapatıldı" demektir, entitlement dönem sonuna kadar aktif kalır;
 * düşüş anında ayrıca EXPIRATION gelir. CANCELLATION'da false yazmak ödeyen
 * kullanıcıyı haksız kilitlerdi. BILLING_ISSUE de değişiklik yapmaz (ödeme
 * yeniden denenir, düşerse EXPIRATION gelir).
 */
const ACTIVATING_EVENT_TYPES: ReadonlySet<string> = new Set([
  "INITIAL_PURCHASE",
  "RENEWAL",
  "UNCANCELLATION",
  "NON_RENEWING_PURCHASE",
  "SUBSCRIPTION_EXTENDED",
  "PRODUCT_CHANGE",
]);

/** `isProActive = false` yazdıran event tipleri. */
const DEACTIVATING_EVENT_TYPES: ReadonlySet<string> = new Set(["EXPIRATION"]);

export interface ProStatusDecisionInput {
  /** RevenueCat event `type` alanı (ör. "INITIAL_PURCHASE"). */
  eventType: string | undefined;
  /**
   * Event'in `entitlement_ids` alanı. Dolu bir dizi geldiyse ve
   * [PRO_ENTITLEMENT_ID] içinde yoksa event yok sayılır (başka bir
   * entitlement Pro durumunu değiştirmemeli). Alan hiç yoksa/boşsa tip
   * haritasına göre devam edilir (tek entitlement'lı üründe güvenli).
   */
  entitlementIds?: readonly string[] | null;
  /**
   * Event'in `expiration_at_ms` alanı. Aktive edici bir event GECİKMİŞ
   * teslim edildiyse ve bitiş zamanı çoktan geçmişse `false` yazılır —
   * bayat "satın alındı" eventi süresi dolmuş aboneliği diriltemez.
   */
  expirationAtMs?: number | null;
  /** Karar anı (testlerde sabitlenebilsin diye parametre). */
  nowMs: number;
}

/**
 * Event'ten `isProActive` kararı: `true`/`false` = yaz, `null` = DEĞİŞİKLİK
 * YOK (bilinmeyen/nötr event — TEST, CANCELLATION, BILLING_ISSUE, TRANSFER
 * vb.). TRANSFER bilinçli olarak nötr: hem kaynak hem hedef kullanıcıyı
 * güncellemek gerekir, tek yönlü yazmak yanlış durum bırakır (backlog).
 */
export function decideProStatus(input: ProStatusDecisionInput): boolean | null {
  const { eventType, entitlementIds, expirationAtMs, nowMs } = input;
  if (!eventType) return null;
  if (
    Array.isArray(entitlementIds) &&
    entitlementIds.length > 0 &&
    !entitlementIds.includes(PRO_ENTITLEMENT_ID)
  ) {
    return null;
  }
  if (DEACTIVATING_EVENT_TYPES.has(eventType)) return false;
  if (!ACTIVATING_EVENT_TYPES.has(eventType)) return null;
  if (typeof expirationAtMs === "number" && expirationAtMs <= nowMs) {
    return false;
  }
  return true;
}

/**
 * RevenueCat eventleri sırasız teslim edilebilir; her yazımda event'in
 * `event_timestamp_ms`'i `proStatusUpdatedAtMs` olarak saklanır ve daha
 * ESKİ damgalı bir event sonrakini ezemez. Eşit damga uygulanır (aynı
 * event'in yeniden teslimi idempotenttir). Damgasız event 0 sayılır —
 * yalnız hiç kayıt yokken uygulanabilir.
 */
export function shouldApplyEvent(
  eventTimestampMs: number | undefined | null,
  lastAppliedMs: number | undefined | null
): boolean {
  const eventTs = typeof eventTimestampMs === "number" ? eventTimestampMs : 0;
  if (typeof lastAppliedMs !== "number") return true;
  return eventTs >= lastAppliedMs;
}
