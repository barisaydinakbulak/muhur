import { beforeEach, describe, expect, it, vi } from "vitest";

import {
  extractInvoiceCandidateUrls,
  isDisallowedIp,
  looksLikePdfMagicBytes,
  resolvePublicAddress,
  SsrfBlockedError,
} from "../linkFetch";

describe("extractInvoiceCandidateUrls", () => {
  it("body-html'deki href'leri çıkarır", () => {
    const html = '<a href="https://example.com/a">link</a> <a href="https://example.com/b">b</a>';
    expect(extractInvoiceCandidateUrls(html, undefined)).toEqual([
      "https://example.com/a",
      "https://example.com/b",
    ]);
  });

  it("body-plain'deki çıplak URL'leri çıkarır", () => {
    const plain = "Merhaba, faturan burada: https://mailgun.example/x.pdf teşekkürler";
    expect(extractInvoiceCandidateUrls(undefined, plain)).toEqual([
      "https://mailgun.example/x.pdf",
    ]);
  });

  it("fatura ipucu taşıyan URL'leri öne alır", () => {
    const html =
      '<a href="https://example.com/promo">kampanya</a> ' +
      '<a href="https://entegrator.example/e-arsiv/12345">faturanı gör</a>';
    expect(extractInvoiceCandidateUrls(html, undefined)).toEqual([
      "https://entegrator.example/e-arsiv/12345",
      "https://example.com/promo",
    ]);
  });

  it("en fazla 3 aday döner", () => {
    const html = Array.from(
      { length: 6 },
      (_, i) => `<a href="https://example.com/invoice-${i}">x</a>`
    ).join(" ");
    expect(extractInvoiceCandidateUrls(html, undefined)).toHaveLength(3);
  });

  it("tekrarları eler", () => {
    const html =
      '<a href="https://example.com/a">x</a><a href="https://example.com/a">x</a>';
    expect(extractInvoiceCandidateUrls(html, undefined)).toEqual([
      "https://example.com/a",
    ]);
  });

  it("http olmayan/parse edilemeyen değerleri eler", () => {
    const html = '<a href="mailto:x@example.com">mail</a><a href="javascript:void(0)">x</a>';
    expect(extractInvoiceCandidateUrls(html, undefined)).toEqual([]);
  });

  it("her iki alan da boşsa boş dizi döner", () => {
    expect(extractInvoiceCandidateUrls(undefined, undefined)).toEqual([]);
    expect(extractInvoiceCandidateUrls("", "")).toEqual([]);
  });
});

describe("isDisallowedIp", () => {
  it("private IPv4 aralıklarını reddeder", () => {
    expect(isDisallowedIp("10.0.0.5")).toBe(true);
    expect(isDisallowedIp("172.16.0.1")).toBe(true);
    expect(isDisallowedIp("172.31.255.255")).toBe(true);
    expect(isDisallowedIp("192.168.1.1")).toBe(true);
  });

  it("loopback ve link-local IPv4'ü reddeder", () => {
    expect(isDisallowedIp("127.0.0.1")).toBe(true);
    expect(isDisallowedIp("169.254.1.1")).toBe(true);
  });

  it("CGNAT (100.64.0.0/10) aralığını reddeder", () => {
    expect(isDisallowedIp("100.64.0.1")).toBe(true);
  });

  it("genel (public) IPv4 adresini kabul eder", () => {
    expect(isDisallowedIp("8.8.8.8")).toBe(false);
    expect(isDisallowedIp("93.184.216.34")).toBe(false);
  });

  it("IPv6 loopback ve link-local/unique-local'ı reddeder", () => {
    expect(isDisallowedIp("::1")).toBe(true);
    expect(isDisallowedIp("fe80::1")).toBe(true);
    expect(isDisallowedIp("fc00::1")).toBe(true);
    expect(isDisallowedIp("fd12:3456:789a::1")).toBe(true);
  });

  it("IPv4-mapped IPv6 içindeki private adresi reddeder", () => {
    expect(isDisallowedIp("::ffff:127.0.0.1")).toBe(true);
    expect(isDisallowedIp("::ffff:10.0.0.1")).toBe(true);
  });

  it("genel IPv6 adresini kabul eder", () => {
    expect(isDisallowedIp("2001:4860:4860::8888")).toBe(false);
  });
});

describe("looksLikePdfMagicBytes", () => {
  it("%PDF- ile başlayan buffer'ı PDF olarak tanır", () => {
    expect(looksLikePdfMagicBytes(Buffer.from("%PDF-1.7\n..."))).toBe(true);
  });

  it("başka baytlarla başlayan buffer'ı reddeder", () => {
    expect(looksLikePdfMagicBytes(Buffer.from("<html><body>"))).toBe(false);
  });

  it("çok kısa buffer'ı reddeder", () => {
    expect(looksLikePdfMagicBytes(Buffer.from("%PD"))).toBe(false);
  });
});

vi.mock("dns/promises", () => ({
  lookup: vi.fn(),
}));

describe("resolvePublicAddress (dns mock)", () => {
  beforeEach(() => {
    vi.resetAllMocks();
  });

  it("genel bir IP'ye çözülürse adresi döner", async () => {
    const dns = await import("dns/promises");
    vi.mocked(dns.lookup).mockResolvedValue([
      { address: "93.184.216.34", family: 4 },
    ] as never);

    await expect(resolvePublicAddress("example.com")).resolves.toBe(
      "93.184.216.34"
    );
  });

  it("private bir IP'ye çözülürse SsrfBlockedError fırlatır", async () => {
    const dns = await import("dns/promises");
    vi.mocked(dns.lookup).mockResolvedValue([
      { address: "127.0.0.1", family: 4 },
    ] as never);

    await expect(resolvePublicAddress("evil.example")).rejects.toBeInstanceOf(
      SsrfBlockedError
    );
  });

  it("adreslerden BİRİ bile private ise tüm host reddedilir (DNS rebinding'e karşı)", async () => {
    const dns = await import("dns/promises");
    vi.mocked(dns.lookup).mockResolvedValue([
      { address: "93.184.216.34", family: 4 },
      { address: "10.0.0.1", family: 4 },
    ] as never);

    await expect(resolvePublicAddress("mixed.example")).rejects.toBeInstanceOf(
      SsrfBlockedError
    );
  });

  it("hiç adres dönmezse SsrfBlockedError fırlatır", async () => {
    const dns = await import("dns/promises");
    vi.mocked(dns.lookup).mockResolvedValue([] as never);

    await expect(resolvePublicAddress("nowhere.example")).rejects.toBeInstanceOf(
      SsrfBlockedError
    );
  });
});
