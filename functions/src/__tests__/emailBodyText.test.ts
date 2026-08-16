import { describe, expect, it } from "vitest";

import {
  MAX_BODY_TEXT_LENGTH,
  extractEmailBodyText,
  htmlToPlainText,
} from "../emailBodyText";

describe("htmlToPlainText", () => {
  it("etiketleri kaldırıp metni bırakır", () => {
    expect(htmlToPlainText("<p>Merhaba <b>dünya</b></p>")).toBe(
      "Merhaba dünya"
    );
  });

  it("script/style içeriğini tamamen atar", () => {
    const html =
      "<html><head><style>.x{color:red}</style></head>" +
      "<body><script>alert(1)</script><p>Fatura tutarı: 100 TL</p></body></html>";
    expect(htmlToPlainText(html)).toBe("Fatura tutarı: 100 TL");
  });

  it("HTML entity'lerini çözer", () => {
    expect(htmlToPlainText("Tutar &gt; 100 &amp; KDV d&#xe2;hil")).toBe(
      "Tutar > 100 & KDV dâhil"
    );
  });

  it("br/p kapanışlarını satır sonuna çevirir", () => {
    const html = "<p>Satır 1</p><p>Satır 2<br>Satır 3</p>";
    expect(htmlToPlainText(html)).toBe("Satır 1\nSatır 2\nSatır 3");
  });
});

describe("extractEmailBodyText", () => {
  it("body-plain doluysa onu tercih eder (strip uygulanmaz)", () => {
    expect(extractEmailBodyText("<p>html</p>", "düz metin burada")).toBe(
      "düz metin burada"
    );
  });

  it("body-plain boşsa/yoksa body-html'i düz metne indirger", () => {
    expect(extractEmailBodyText("<p>Fatura: 250 TL</p>", "")).toBe(
      "Fatura: 250 TL"
    );
    expect(extractEmailBodyText("<p>Fatura: 250 TL</p>", undefined)).toBe(
      "Fatura: 250 TL"
    );
  });

  it("ikisi de boşsa/yoksa null döner", () => {
    expect(extractEmailBodyText(undefined, undefined)).toBeNull();
    expect(extractEmailBodyText("   ", "")).toBeNull();
    expect(extractEmailBodyText("<script>x</script>", "")).toBeNull();
  });

  it("MAX_BODY_TEXT_LENGTH karakterle sınırlar", () => {
    const longPlain = "a".repeat(MAX_BODY_TEXT_LENGTH + 500);
    const result = extractEmailBodyText(undefined, longPlain);
    expect(result).toHaveLength(MAX_BODY_TEXT_LENGTH);
  });
});
