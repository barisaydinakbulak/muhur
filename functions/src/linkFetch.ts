/**
 * E-posta gövdesindeki bağlantılardan fatura PDF'i bulma:
 * URL çıkarma/önceliklendirme (saf, test edilebilir) + SSRF'e karşı
 * korumalı https GET (dns doğrulaması + redirect zinciri + boyut/timeout
 * sınırı — ağ çağrısı içerir, `fetchPdfFromCandidateUrls` testte mock'lanır).
 *
 * SSRF önlemi: hedef host DNS ile çözülür, çözülen HER adres private/
 * link-local/loopback/rezerve aralıkta mı kontrol edilir — biri bile
 * yasaklıysa host tümden reddedilir (DNS rebinding'e karşı "ilk adres
 * güvenliyse devam et" YAKLAŞIMI KULLANILMAZ). Bağlantı, `https.request`'e
 * doğrulanan IP'yi `host` olarak, orijinal adı `servername`/`Host` header'ı
 * olarak vererek kurulur — TOCTOU'yu (doğrulama ile bağlantı arasında DNS'in
 * değişmesi) engeller.
 */
import { lookup as dnsLookup } from "dns/promises";
import * as https from "https";
import { URL } from "url";

import { PDF_MIME_TYPE } from "./receiptHelpers";

/** En fazla bu kadar aday URL denenir. */
export const MAX_CANDIDATE_URLS = 3;

/** En fazla bu kadar redirect izlenir. */
export const MAX_REDIRECTS = 3;

/** Tek bir istek için toplam zaman aşımı (ms). */
export const FETCH_TIMEOUT_MS = 10_000;

/** İndirilecek yanıt gövdesi için üst sınır (byte) — aşılırsa akış kesilir. */
export const MAX_RESPONSE_BYTES = 10 * 1024 * 1024;

const HREF_PATTERN = /href\s*=\s*["']([^"']+)["']/gi;
const PLAIN_URL_PATTERN = /https?:\/\/[^\s"'<>()]+/gi;

/** Bir URL'nin fatura olma olasılığını artıran anahtar kelimeler/alan adı parçaları. */
const INVOICE_HINT_PATTERN =
  /fatura|invoice|earsiv|e-arsiv|efatura|e-fatura|receipt|pdf|dekont/i;

function dedupe(urls: string[]): string[] {
  const seen = new Set<string>();
  const result: string[] = [];
  for (const url of urls) {
    if (!seen.has(url)) {
      seen.add(url);
      result.push(url);
    }
  }
  return result;
}

function isHttpUrl(candidate: string): boolean {
  try {
    const parsed = new URL(candidate);
    return parsed.protocol === "http:" || parsed.protocol === "https:";
  } catch {
    return false;
  }
}

/**
 * `body-html` (href="...") ve `body-plain` (çıplak URL) alanlarından
 * bağlantıları çıkarır, fatura olasılığı yüksek olanları öne alır, tekrarları
 * eler ve en fazla [MAX_CANDIDATE_URLS] tanesini döner. Sıra: (1) fatura
 * ipucu taşıyanlar bulundukları sırayla, (2) geri kalanlar bulundukları
 * sırayla.
 */
export function extractInvoiceCandidateUrls(
  bodyHtml: string | undefined | null,
  bodyPlain: string | undefined | null
): string[] {
  const found: string[] = [];

  if (typeof bodyHtml === "string" && bodyHtml.length > 0) {
    for (const match of bodyHtml.matchAll(HREF_PATTERN)) {
      found.push(match[1]);
    }
  }
  if (typeof bodyPlain === "string" && bodyPlain.length > 0) {
    for (const match of bodyPlain.matchAll(PLAIN_URL_PATTERN)) {
      found.push(match[0]);
    }
  }

  const validUrls = dedupe(found).filter(isHttpUrl);
  const prioritized = validUrls.filter((u) => INVOICE_HINT_PATTERN.test(u));
  const rest = validUrls.filter((u) => !INVOICE_HINT_PATTERN.test(u));

  return [...prioritized, ...rest].slice(0, MAX_CANDIDATE_URLS);
}

/**
 * IPv4 nokta-ondalık adresini 32 bitlik tamsayıya çevirir; geçersizse
 * `null`.
 */
function ipv4ToInt(address: string): number | null {
  const parts = address.split(".");
  if (parts.length !== 4) return null;
  let value = 0;
  for (const part of parts) {
    if (!/^\d{1,3}$/.test(part)) return null;
    const n = Number(part);
    if (n < 0 || n > 255) return null;
    value = (value << 8) | n;
  }
  return value >>> 0;
}

function ipv4InCidr(address: string, base: string, prefix: number): boolean {
  const addr = ipv4ToInt(address);
  const baseInt = ipv4ToInt(base);
  if (addr === null || baseInt === null) return false;
  const mask = prefix === 0 ? 0 : (0xffffffff << (32 - prefix)) >>> 0;
  return (addr & mask) === (baseInt & mask);
}

/** RFC 1918/5735/6598 vb. — genel internete yönlendirilmeyen IPv4 blokları. */
const IPV4_DISALLOWED_CIDRS: Array<[string, number]> = [
  ["0.0.0.0", 8], // "bu ağ"
  ["10.0.0.0", 8], // özel
  ["100.64.0.0", 10], // CGNAT
  ["127.0.0.0", 8], // loopback
  ["169.254.0.0", 16], // link-local
  ["172.16.0.0", 12], // özel
  ["192.0.0.0", 24], // IETF ayrılmış
  ["192.0.2.0", 24], // TEST-NET-1
  ["192.168.0.0", 16], // özel
  ["198.18.0.0", 15], // benchmark
  ["198.51.100.0", 24], // TEST-NET-2
  ["203.0.113.0", 24], // TEST-NET-3
  ["224.0.0.0", 4], // multicast
  ["240.0.0.0", 4], // rezerve
  ["255.255.255.255", 32], // broadcast
];

function isDisallowedIpv4(address: string): boolean {
  return IPV4_DISALLOWED_CIDRS.some(([base, prefix]) =>
    ipv4InCidr(address, base, prefix)
  );
}

function isDisallowedIpv6(address: string): boolean {
  const normalized = address.toLowerCase();
  if (normalized === "::1" || normalized === "::") return true; // loopback / belirsiz
  if (normalized.startsWith("fe8") || normalized.startsWith("fe9") ||
      normalized.startsWith("fea") || normalized.startsWith("feb")) {
    return true; // fe80::/10 link-local
  }
  if (/^f[cd][0-9a-f]{2}:/.test(normalized)) return true; // fc00::/7 unique local
  // IPv4-mapped (::ffff:a.b.c.d) — gömülü IPv4 adresini kontrol et.
  const mapped = normalized.match(/^::ffff:(\d+\.\d+\.\d+\.\d+)$/);
  if (mapped) return isDisallowedIpv4(mapped[1]);
  return false;
}

/**
 * IP adresi private/link-local/loopback/rezerve bir aralıktaysa true —
 * SSRF önleminin çekirdeği. IPv4 ve IPv6'yı ayrı kontrol eder.
 */
export function isDisallowedIp(address: string): boolean {
  if (address.includes(":")) return isDisallowedIpv6(address);
  return isDisallowedIpv4(address);
}

export class SsrfBlockedError extends Error {
  constructor(hostname: string) {
    super(`Güvenli olmayan hedef reddedildi: ${hostname}`);
    this.name = "SsrfBlockedError";
  }
}

/**
 * [hostname]'i DNS ile çözer; çözülen adreslerden HERHANGİ BİRİ
 * private/link-local/loopback/rezerve ise [SsrfBlockedError] fırlatır.
 * Aksi halde bağlantı için kullanılacak (ilk) IP adresini döner.
 * `dns/promises` bir bütün olarak mock'landığı için testte kolayca
 * enjekte edilebilir.
 */
export async function resolvePublicAddress(hostname: string): Promise<string> {
  const addresses = await dnsLookup(hostname, { all: true, verbatim: true });
  if (addresses.length === 0) {
    throw new SsrfBlockedError(hostname);
  }
  for (const { address } of addresses) {
    if (isDisallowedIp(address)) {
      throw new SsrfBlockedError(hostname);
    }
  }
  return addresses[0].address;
}

/** %PDF- imzasıyla başlıyorsa true (dosya uzantısına/Content-Type'a güvenmeden doğrulama). */
export function looksLikePdfMagicBytes(buffer: Buffer): boolean {
  return buffer.length >= 5 && buffer.subarray(0, 5).toString("ascii") === "%PDF-";
}

interface FetchAttemptResult {
  buffer: Buffer;
  contentType: string | undefined;
}

/** Doğrulanmış IP'ye tek bir GET isteği yapar; body'yi [MAX_RESPONSE_BYTES]'ta keser. */
function requestOnce(
  target: URL,
  safeIp: string
): Promise<{ statusCode: number; location?: string; body: FetchAttemptResult }> {
  return new Promise((resolve, reject) => {
    const req = https.request(
      {
        host: safeIp,
        servername: target.hostname,
        headers: { Host: target.hostname, "User-Agent": "MuhurInboundEmailBot/1.0" },
        path: target.pathname + target.search,
        method: "GET",
        port: target.port ? Number(target.port) : 443,
        timeout: FETCH_TIMEOUT_MS,
      },
      (res) => {
        const chunks: Buffer[] = [];
        let received = 0;
        let truncated = false;
        res.on("data", (chunk: Buffer) => {
          if (truncated) return;
          received += chunk.length;
          if (received > MAX_RESPONSE_BYTES) {
            truncated = true;
            res.destroy();
            return;
          }
          chunks.push(chunk);
        });
        res.on("end", () => {
          resolve({
            statusCode: res.statusCode ?? 0,
            location: res.headers.location,
            body: {
              buffer: Buffer.concat(chunks),
              contentType: res.headers["content-type"],
            },
          });
        });
        res.on("error", reject);
      }
    );
    req.on("timeout", () => req.destroy(new Error("timeout")));
    req.on("error", reject);
    req.end();
  });
}

/**
 * Tek bir aday URL'i SSRF-güvenli biçimde indirir; yanıt PDF ise (Content-Type
 * `application/pdf` VEYA magic bytes `%PDF-`) buffer'ı döner, değilse `null`.
 * Redirect'ler en fazla [MAX_REDIRECTS] kez, HER adımda aynı DNS
 * doğrulamasıyla izlenir. Yalnız https kabul edilir.
 */
export async function fetchPdfIfLinked(rawUrl: string): Promise<Buffer | null> {
  let current: URL;
  try {
    current = new URL(rawUrl);
  } catch {
    return null;
  }

  for (let redirects = 0; redirects <= MAX_REDIRECTS; redirects++) {
    if (current.protocol !== "https:") return null;

    let safeIp: string;
    try {
      safeIp = await resolvePublicAddress(current.hostname);
    } catch (error) {
      if (error instanceof SsrfBlockedError) return null;
      throw error;
    }

    const { statusCode, location, body } = await requestOnce(current, safeIp);

    if (statusCode >= 300 && statusCode < 400 && location) {
      current = new URL(location, current);
      continue;
    }

    if (statusCode < 200 || statusCode >= 300) return null;

    const contentType = (body.contentType ?? "").split(";")[0].trim();
    if (contentType === PDF_MIME_TYPE || looksLikePdfMagicBytes(body.buffer)) {
      return body.buffer;
    }
    return null;
  }

  return null;
}

/**
 * [candidateUrls]'i sırayla dener, ilk PDF döneni buffer olarak verir.
 * Hiçbiri PDF değilse `null`.
 */
export async function fetchPdfFromCandidateUrls(
  candidateUrls: readonly string[]
): Promise<Buffer | null> {
  for (const url of candidateUrls) {
    const buffer = await fetchPdfIfLinked(url);
    if (buffer) return buffer;
  }
  return null;
}
