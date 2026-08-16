/**
 * `getIngestAlias`in ağ/servis çağrısı içermeyen saf yardımcı fonksiyonları
 * — gerçek Firebase ortamı olmadan test edilebilir (bkz. receiptHelpers.ts).
 */
import { randomBytes } from "crypto";

/** 0/O, 1/l/I gibi karışabilecek karakterler kasıtlı olarak çıkarıldı. */
const TOKEN_ALPHABET =
  "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789";

export const INGEST_TOKEN_LENGTH = 10;

/** Sağlayıcı bağlanana kadar kullanılan yer tutucu domain. */
export const DEFAULT_INGEST_DOMAIN = "beklemede.muhur.example";

/** Kriptografik olarak rastgele, [INGEST_TOKEN_LENGTH] karakterlik token üretir. */
export function generateIngestToken(): string {
  const bytes = randomBytes(INGEST_TOKEN_LENGTH);
  let token = "";
  for (let i = 0; i < INGEST_TOKEN_LENGTH; i++) {
    token += TOKEN_ALPHABET[bytes[i] % TOKEN_ALPHABET.length];
  }
  return token;
}

/** `kasa-{token}@{domain}` biçiminde e-posta alias'ı üretir. */
export function buildIngestAlias(token: string, domain: string): string {
  return `kasa-${token}@${domain}`;
}
