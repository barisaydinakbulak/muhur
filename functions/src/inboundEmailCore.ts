/**
 * `inboundEmail` webhook'unun ağ/servis çağrısı içermeyen saf yardımcı
 * fonksiyonları — gerçek Firebase/Mailgun ortamı olmadan test edilebilir
 * (bkz. receiptHelpers.ts, ingestAliasCore.ts).
 */
import { createHmac, timingSafeEqual } from "crypto";

import { PDF_MIME_TYPE, SUPPORTED_IMAGE_MIME_TYPES } from "./receiptHelpers";

/**
 * `kasa-{10 karakter}@...` biçimini eşler; token grup 1'de. `i` bayrağı
 * yalnızca sabit "kasa-" önekini büyük/küçük harften bağımsız eşler — token
 * büyük/küçük harf DUYARLIDIR (alfabesi karışık, lowercase'lemek iki farklı
 * token'ı çakıştırabilir), bu yüzden girdi küçük harfe çevrilmez.
 */
export const INGEST_TOKEN_PATTERN = /^kasa-([A-Za-z0-9]{10})@/i;

/**
 * Mailgun'un `recipient` alanından ingest token'ını çıkarır.
 * Biçime uymuyorsa (yanlış alias, bozuk adres) `null` döner — GÖNDEREN
 * adresine ASLA güvenilmez, eşleşme yalnızca bu token iledir.
 */
export function extractIngestToken(
  recipient: string | undefined | null
): string | null {
  if (typeof recipient !== "string") return null;
  const match = recipient.trim().match(INGEST_TOKEN_PATTERN);
  return match ? match[1] : null;
}

export interface MailgunSignatureParams {
  timestamp: string | undefined;
  token: string | undefined;
  signature: string | undefined;
  signingKey: string;
}

/**
 * Mailgun inbound webhook imzasını doğrular:
 * `hex(HMAC-SHA256(signingKey, timestamp + token)) === signature`.
 * https://documentation.mailgun.com/en/latest/user_manual.html#webhooks
 */
export function verifyMailgunSignature(params: MailgunSignatureParams): boolean {
  const { timestamp, token, signature, signingKey } = params;
  if (!timestamp || !token || !signature || !signingKey) return false;

  const expectedHex = createHmac("sha256", signingKey)
    .update(timestamp + token)
    .digest("hex");

  const expectedBuf = Buffer.from(expectedHex, "utf8");
  const actualBuf = Buffer.from(signature, "utf8");
  // Uzunluk farklıysa timingSafeEqual fırlatır — önce eleriz (uzunluk zaten
  // gizli değil, kısayol bir zamanlama sızıntısı YARATMAZ).
  if (expectedBuf.length !== actualBuf.length) return false;
  return timingSafeEqual(expectedBuf, actualBuf);
}

/** Kullanıcı başına günlük e-posta işleme limiti. */
export const DAILY_EMAIL_LIMIT = 20;

/** [currentCount], [limit]'in altındaysa true — yeni e-posta işlenebilir. */
export function isUnderDailyLimit(
  currentCount: number,
  limit: number = DAILY_EMAIL_LIMIT
): boolean {
  return currentCount < limit;
}

/**
 * Ücretsiz katmanda izin verilen aktif ürün sayısı —
 * `lib/services/plan_service.dart` → `PlanService.freeProductLimit` ile EŞ
 * TUTULMALI (istemcideki tarama kapısı ile bu sunucu kapısı TEK ortak
 * havuzdur: PDF taraması da e-posta da aynı aktif ürün sayısına sayılır).
 */
export const FREE_PRODUCT_LIMIT = 2;

/**
 * E-postayla gelen yeni ürün adayı işlensin mi? Pro kullanıcı hiç
 * sınırlanmaz; ücretsiz kullanıcıda mevcut AKTİF ürün sayısı limitin
 * altındaysa izin verilir. Limit doluysa çağıran inbox'a
 * `failed_limit_reached` yazar — e-posta sessizce kaybolmaz.
 */
export function canIngestNewProduct(
  isProActive: boolean,
  activeProductCount: number,
  limit: number = FREE_PRODUCT_LIMIT
): boolean {
  if (isProActive) return true;
  return activeProductCount < limit;
}

export interface InboundAttachmentInfo {
  filename: string;
  contentType: string;
}

/**
 * Eklerden işlenebilecek İLKİNİ seçer (desteklenen görsel ya da PDF);
 * hiçbiri uygun değilse `null` — çağıran bu durumda inbox'a
 * `failed_no_attachment` yazar.
 */
export function pickSupportedAttachment<T extends InboundAttachmentInfo>(
  attachments: readonly T[]
): T | null {
  return (
    attachments.find(
      (a) =>
        (SUPPORTED_IMAGE_MIME_TYPES as readonly string[]).includes(
          a.contentType
        ) || a.contentType === PDF_MIME_TYPE
    ) ?? null
  );
}
