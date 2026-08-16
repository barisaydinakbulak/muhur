import { describe, expect, it } from "vitest";

import {
  CONFIDENCE_THRESHOLD,
  DOCUMENT_TYPES,
  PARSE_RECEIPT_SYSTEM_PROMPT,
  PRODUCT_CATEGORIES,
  isLowConfidence,
  parseReceiptJsonSchema,
} from "../schema";

function confidence(overrides: Partial<Record<string, number>> = {}) {
  return {
    store: 0.9,
    product_name: 0.9,
    purchase_date: 0.9,
    total_amount: 0.9,
    ...overrides,
  };
}

describe("isLowConfidence", () => {
  it("tüm alanlar eşiğin üzerindeyse false döner", () => {
    expect(isLowConfidence(confidence())).toBe(false);
  });

  it("store eşiğin altındaysa true döner", () => {
    expect(isLowConfidence(confidence({ store: 0.5 }))).toBe(true);
  });

  it("product_name eşiğin altındaysa true döner", () => {
    expect(isLowConfidence(confidence({ product_name: 0.69 }))).toBe(true);
  });

  it("purchase_date eşiğin altındaysa true döner", () => {
    expect(isLowConfidence(confidence({ purchase_date: 0 }))).toBe(true);
  });

  it("total_amount eşiğin altındaysa true döner", () => {
    expect(isLowConfidence(confidence({ total_amount: 0.699 }))).toBe(true);
  });

  it("eşiğin tam üzerindeki değer düşük confidence sayılmaz", () => {
    expect(
      isLowConfidence(confidence({ store: CONFIDENCE_THRESHOLD }))
    ).toBe(false);
  });

  it("birden çok alan düşükse yine true döner", () => {
    expect(
      isLowConfidence(confidence({ store: 0.1, total_amount: 0.2 }))
    ).toBe(true);
  });
});

describe("parseReceiptJsonSchema", () => {
  it("tüm üst düzey alanları required listeler", () => {
    const props = Object.keys(parseReceiptJsonSchema.properties);
    expect(parseReceiptJsonSchema.required).toEqual(props);
  });

  it("additionalProperties false'tur (üst düzey ve product/confidence)", () => {
    expect(parseReceiptJsonSchema.additionalProperties).toBe(false);
    expect(parseReceiptJsonSchema.properties.product.additionalProperties).toBe(
      false
    );
    expect(
      parseReceiptJsonSchema.properties.confidence.additionalProperties
    ).toBe(false);
  });

  it("document_type enum'u DOCUMENT_TYPES ile eşleşir", () => {
    expect(parseReceiptJsonSchema.properties.document_type.enum).toEqual([
      ...DOCUMENT_TYPES,
    ]);
  });

  it("category enum'u PRODUCT_CATEGORIES ile eşleşir", () => {
    expect(parseReceiptJsonSchema.properties.category.enum).toEqual([
      ...PRODUCT_CATEGORIES,
    ]);
  });

  it("confidence alt alanları store/product_name/purchase_date/total_amount'tır", () => {
    expect(
      Object.keys(parseReceiptJsonSchema.properties.confidence.properties)
    ).toEqual(["store", "product_name", "purchase_date", "total_amount"]);
  });

  it("product alt alanları name/brand/model/serial_number'dır", () => {
    expect(
      Object.keys(parseReceiptJsonSchema.properties.product.properties)
    ).toEqual(["name", "brand", "model", "serial_number"]);
  });

  it("PRODUCT_CATEGORIES 'tools' (el aletleri) içerir", () => {
    expect(PRODUCT_CATEGORIES).toContain("tools");
  });
});

describe("PARSE_RECEIPT_SYSTEM_PROMPT kalibrasyon kuralları", () => {
  it("para birimini ISO 4217 koduna standartlaştırmayı ve belgenin gerçek "
    + "para birimini korumayı (TRY'ye çevirmemeyi) talep eder", () => {
    expect(PARSE_RECEIPT_SYSTEM_PROMPT).toMatch(/ISO 4217/);
    expect(PARSE_RECEIPT_SYSTEM_PROMPT).toMatch(/TRY'ye çevirme/);
  });

  it("Türk tarih formatının GG.AA.YYYY olduğunu ve AA.GG.YYYY "
    + "varsayılmamasını açıkça belirtir", () => {
    expect(PARSE_RECEIPT_SYSTEM_PROMPT).toMatch(/GG\.AA\.YYYY/);
    expect(PARSE_RECEIPT_SYSTEM_PROMPT).toMatch(/AA\.GG\.YYYY VARSAYMA/);
  });

  it("yalnız sarf malzemesi/gıda/temizlik içeren belgede ürün alanlarının "
    + "null bırakılmasını ve category=other istenmesini talep eder", () => {
    expect(PARSE_RECEIPT_SYSTEM_PROMPT).toMatch(/sarf malzemesini ürünmüş gibi DÖNDÜRME/);
    expect(PARSE_RECEIPT_SYSTEM_PROMPT).toMatch(/category'yi "other" yap/);
  });
});
