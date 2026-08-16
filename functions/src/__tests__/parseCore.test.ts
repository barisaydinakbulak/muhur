import { describe, expect, it, vi } from "vitest";
import Anthropic from "@anthropic-ai/sdk";

import { ParseCoreError, parseReceiptWithModel } from "../parseCore";
import { HAIKU_MODEL, SONNET_MODEL } from "../schema";

function highConfidenceResult() {
  return {
    document_type: "receipt",
    store: "Teknosa",
    product: { name: "Laptop", brand: null, model: null, serial_number: null },
    purchase_date: "2026-01-01",
    total_amount: 1000,
    currency: "TRY",
    warranty_months: 24,
    category: "electronics",
    other_items: [],
    confidence: {
      store: 0.95,
      product_name: 0.95,
      purchase_date: 0.95,
      total_amount: 0.95,
    },
  };
}

function lowConfidenceResult() {
  const result = highConfidenceResult();
  return { ...result, confidence: { ...result.confidence, store: 0.4 } };
}

function fakeMessage(json: unknown) {
  return { content: [{ type: "text", text: JSON.stringify(json) }] };
}

function fakeClient(createImpl: (...args: unknown[]) => unknown) {
  return {
    messages: { create: vi.fn(createImpl) },
  } as unknown as Anthropic;
}

const CONTENT_BLOCK = {
  type: "image" as const,
  source: { type: "base64" as const, media_type: "image/jpeg" as const, data: "AAAA" },
};

describe("parseReceiptWithModel", () => {
  it("Haiku ilk denemede yüksek confidence dönerse Sonnet'e düşmez", async () => {
    const client = fakeClient(() => fakeMessage(highConfidenceResult()));

    const result = await parseReceiptWithModel(client, CONTENT_BLOCK);

    expect(result.model).toBe(HAIKU_MODEL);
    expect((client.messages.create as unknown as { mock: { calls: unknown[] } }).mock.calls).toHaveLength(1);
  });

  it("Haiku düşük confidence dönerse Sonnet ile tekrar dener ve onun sonucunu döner", async () => {
    let call = 0;
    const client = fakeClient(() => {
      call += 1;
      return call === 1
        ? fakeMessage(lowConfidenceResult())
        : fakeMessage(highConfidenceResult());
    });

    const result = await parseReceiptWithModel(client, CONTENT_BLOCK);

    expect(result.model).toBe(SONNET_MODEL);
    expect(call).toBe(2);
  });

  it("model yanıtında text bloğu yoksa 'empty_response' fırlatır", async () => {
    const client = fakeClient(() => ({ content: [{ type: "image" }] }));

    await expect(parseReceiptWithModel(client, CONTENT_BLOCK)).rejects.toMatchObject({
      kind: "empty_response",
    });
  });

  it("model yanıtı geçersiz JSON ise 'unparseable' fırlatır", async () => {
    const client = fakeClient(() => ({
      content: [{ type: "text", text: "not json{" }],
    }));

    await expect(parseReceiptWithModel(client, CONTENT_BLOCK)).rejects.toMatchObject({
      kind: "unparseable",
    });
  });

  it("Anthropic 401 hatasını 'auth' olarak haritalar", async () => {
    const client = fakeClient(() => {
      throw new Anthropic.APIError(401, undefined, "unauthorized", undefined);
    });

    await expect(parseReceiptWithModel(client, CONTENT_BLOCK)).rejects.toMatchObject({
      kind: "auth",
    });
  });

  it("Anthropic 400 + 'credit' mesajını 'credit' olarak haritalar", async () => {
    const client = fakeClient(() => {
      throw new Anthropic.APIError(
        400,
        undefined,
        "Your credit balance is too low",
        undefined
      );
    });

    await expect(parseReceiptWithModel(client, CONTENT_BLOCK)).rejects.toMatchObject({
      kind: "credit",
    });
  });

  it("Anthropic 429 hatasını 'rate_limit' olarak haritalar", async () => {
    const client = fakeClient(() => {
      throw new Anthropic.APIError(429, undefined, "rate limited", undefined);
    });

    await expect(parseReceiptWithModel(client, CONTENT_BLOCK)).rejects.toMatchObject({
      kind: "rate_limit",
    });
  });

  it("diğer Anthropic hata durumlarını 'api' olarak haritalar", async () => {
    const client = fakeClient(() => {
      throw new Anthropic.APIError(500, undefined, "internal", undefined);
    });

    await expect(parseReceiptWithModel(client, CONTENT_BLOCK)).rejects.toMatchObject({
      kind: "api",
    });
  });

  it("beklenmeyen hataları 'unknown' olarak haritalar", async () => {
    const client = fakeClient(() => {
      throw new Error("boom");
    });

    await expect(parseReceiptWithModel(client, CONTENT_BLOCK)).rejects.toBeInstanceOf(
      ParseCoreError
    );
    await expect(parseReceiptWithModel(client, CONTENT_BLOCK)).rejects.toMatchObject({
      kind: "unknown",
    });
  });
});
