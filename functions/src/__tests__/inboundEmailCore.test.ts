import { createHmac } from "crypto";
import { describe, expect, it } from "vitest";

import {
  DAILY_EMAIL_LIMIT,
  FREE_PRODUCT_LIMIT,
  canIngestNewProduct,
  extractIngestToken,
  isUnderDailyLimit,
  pickSupportedAttachment,
  verifyMailgunSignature,
} from "../inboundEmailCore";

describe("extractIngestToken", () => {
  it("geçerli kasa-{token}@domain adresinden token'ı çıkarır", () => {
    expect(extractIngestToken("kasa-abc123XYZ9@muhur.example")).toBe(
      "abc123XYZ9"
    );
  });

  it("baştaki/sondaki boşluğu tolere eder, 'kasa-' önekini büyük/küçük harften bağımsız eşler, token'ın harf büyüklüğünü KORUR", () => {
    expect(extractIngestToken("  KASA-abc123XYZ9@Muhur.Example  ")).toBe(
      "abc123XYZ9"
    );
  });

  it("kasa- öneki yoksa null döner", () => {
    expect(extractIngestToken("abc123XYZ9@muhur.example")).toBeNull();
  });

  it("token 10 karakterden farklıysa null döner", () => {
    expect(extractIngestToken("kasa-short@muhur.example")).toBeNull();
  });

  it("recipient tanımsızsa null döner", () => {
    expect(extractIngestToken(undefined)).toBeNull();
    expect(extractIngestToken(null)).toBeNull();
  });
});

describe("verifyMailgunSignature", () => {
  const signingKey = "test-signing-key";
  const timestamp = "1700000000";
  const token = "mailgun-token-abc";

  function sign(ts: string, tok: string, key: string): string {
    return createHmac("sha256", key).update(ts + tok).digest("hex");
  }

  it("doğru imzayı kabul eder", () => {
    const signature = sign(timestamp, token, signingKey);
    expect(
      verifyMailgunSignature({ timestamp, token, signature, signingKey })
    ).toBe(true);
  });

  it("sahte (yanlış) imzayı reddeder", () => {
    const fakeSignature = sign(timestamp, token, "wrong-key");
    expect(
      verifyMailgunSignature({
        timestamp,
        token,
        signature: fakeSignature,
        signingKey,
      })
    ).toBe(false);
  });

  it("farklı uzunlukta bir imzayı reddeder (timingSafeEqual patlamadan)", () => {
    expect(
      verifyMailgunSignature({
        timestamp,
        token,
        signature: "kisa",
        signingKey,
      })
    ).toBe(false);
  });

  it("eksik alanlarda false döner", () => {
    expect(
      verifyMailgunSignature({
        timestamp: undefined,
        token,
        signature: "x",
        signingKey,
      })
    ).toBe(false);
  });
});

describe("isUnderDailyLimit", () => {
  it("sayaç limitin altındaysa true döner", () => {
    expect(isUnderDailyLimit(0)).toBe(true);
    expect(isUnderDailyLimit(DAILY_EMAIL_LIMIT - 1)).toBe(true);
  });

  it("sayaç limite ulaştıysa/aştıysa false döner", () => {
    expect(isUnderDailyLimit(DAILY_EMAIL_LIMIT)).toBe(false);
    expect(isUnderDailyLimit(DAILY_EMAIL_LIMIT + 1)).toBe(false);
  });

  it("özel bir limit verilebilir", () => {
    expect(isUnderDailyLimit(5, 5)).toBe(false);
    expect(isUnderDailyLimit(4, 5)).toBe(true);
  });
});

describe("canIngestNewProduct — tarama + e-posta TEK ortak havuz", () => {
  it("ücretsiz kullanıcı limitin altındaysa işlenir (1 tarama yaptıysa 1 e-posta hakkı kalır)", () => {
    expect(canIngestNewProduct(false, 0)).toBe(true);
    expect(canIngestNewProduct(false, FREE_PRODUCT_LIMIT - 1)).toBe(true);
  });

  it("ücretsiz kullanıcı limitteyse/aştıysa e-postayla gelen ürün İŞLENMEZ", () => {
    expect(canIngestNewProduct(false, FREE_PRODUCT_LIMIT)).toBe(false);
    expect(canIngestNewProduct(false, FREE_PRODUCT_LIMIT + 5)).toBe(false);
  });

  it("Pro kullanıcı hiç sınırlanmaz", () => {
    expect(canIngestNewProduct(true, 0)).toBe(true);
    expect(canIngestNewProduct(true, FREE_PRODUCT_LIMIT)).toBe(true);
    expect(canIngestNewProduct(true, 1000)).toBe(true);
  });

  it("limit istemcideki PlanService.freeProductLimit ile eş (2)", () => {
    expect(FREE_PRODUCT_LIMIT).toBe(2);
  });

  it("özel bir limit verilebilir", () => {
    expect(canIngestNewProduct(false, 14, 15)).toBe(true);
    expect(canIngestNewProduct(false, 15, 15)).toBe(false);
  });
});

describe("pickSupportedAttachment", () => {
  it("desteklenen bir görseli seçer", () => {
    const result = pickSupportedAttachment([
      { filename: "a.txt", contentType: "text/plain" },
      { filename: "b.jpg", contentType: "image/jpeg" },
    ]);
    expect(result?.filename).toBe("b.jpg");
  });

  it("PDF'i seçer", () => {
    const result = pickSupportedAttachment([
      { filename: "fatura.pdf", contentType: "application/pdf" },
    ]);
    expect(result?.filename).toBe("fatura.pdf");
  });

  it("birden fazla uygun ek varsa İLKİNİ seçer", () => {
    const result = pickSupportedAttachment([
      { filename: "first.png", contentType: "image/png" },
      { filename: "second.pdf", contentType: "application/pdf" },
    ]);
    expect(result?.filename).toBe("first.png");
  });

  it("uygun ek yoksa null döner", () => {
    const result = pickSupportedAttachment([
      { filename: "a.txt", contentType: "text/plain" },
      { filename: "a.docx", contentType: "application/msword" },
    ]);
    expect(result).toBeNull();
  });

  it("ek listesi boşsa null döner", () => {
    expect(pickSupportedAttachment([])).toBeNull();
  });
});
