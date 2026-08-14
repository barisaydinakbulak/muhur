import { describe, expect, it } from "vitest";

import { buildContentBlock, isPathOwnedByUser } from "../receiptHelpers";

describe("isPathOwnedByUser", () => {
  it("çağıranın kendi users/{uid}/ dizinini kabul eder", () => {
    expect(isPathOwnedByUser("users/abc123/receipts/x.jpg", "abc123")).toBe(
      true
    );
  });

  it("başka bir kullanıcının dizinini reddeder", () => {
    expect(isPathOwnedByUser("users/other/receipts/x.jpg", "abc123")).toBe(
      false
    );
  });

  it("users/ ile başlamayan yolu reddeder", () => {
    expect(isPathOwnedByUser("receipts/x.jpg", "abc123")).toBe(false);
  });

  it("uid'i prefix olarak taşıyan ama farklı bir kullanıcıya ait yolu reddeder", () => {
    // 'users/abc1234/...' uid='abc123' ile başlamaz (trailing slash şart)
    expect(isPathOwnedByUser("users/abc1234/receipts/x.jpg", "abc123")).toBe(
      false
    );
  });

  it("boş uid'i reddeder", () => {
    expect(isPathOwnedByUser("users//receipts/x.jpg", "")).toBe(false);
  });
});

describe("buildContentBlock", () => {
  it("image/jpeg için image bloğu üretir", () => {
    const block = buildContentBlock("image/jpeg", "BASE64DATA");
    expect(block).toEqual({
      type: "image",
      source: { type: "base64", media_type: "image/jpeg", data: "BASE64DATA" },
    });
  });

  it("image/png için image bloğu üretir", () => {
    const block = buildContentBlock("image/png", "BASE64DATA");
    expect(block.type).toBe("image");
  });

  it("application/pdf için document bloğu üretir", () => {
    const block = buildContentBlock("application/pdf", "BASE64DATA");
    expect(block).toEqual({
      type: "document",
      source: {
        type: "base64",
        media_type: "application/pdf",
        data: "BASE64DATA",
      },
    });
  });

  it("desteklenmeyen bir MIME tipinde invalid-argument fırlatır", () => {
    expect(() => buildContentBlock("text/plain", "BASE64DATA")).toThrowError(
      /Desteklenmeyen dosya türü/
    );
  });
});
