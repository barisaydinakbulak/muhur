import { describe, expect, it, vi } from "vitest";
import Anthropic from "@anthropic-ai/sdk";

import {
  DAILY_PARSE_LIMIT,
  isUnderDailyParseLimit,
  ParseCoreError,
  parseReceiptTextWithModel,
  parseReceiptWithModel,
} from "../parseCore";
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

describe("parseReceiptTextWithModel", () => {
  it("düz metin gövdesiyle çağırır ve modeli mesaj içeriğine yalnız metin bloğu olarak gönderir", async () => {
    const client = fakeClient(() => fakeMessage(highConfidenceResult()));

    const result = await parseReceiptTextWithModel(
      client,
      "Teknosa'dan laptop aldım, 1000 TL"
    );

    expect(result.model).toBe(HAIKU_MODEL);
    const call = (
      client.messages.create as unknown as {
        mock: { calls: Array<[{ messages: Array<{ content: unknown }> }]> };
      }
    ).mock.calls[0][0];
    const content = call.messages[0].content as Array<{ type: string; text: string }>;
    expect(content).toHaveLength(1);
    expect(content[0].type).toBe("text");
    expect(content[0].text).toContain("Teknosa'dan laptop aldım, 1000 TL");
  });

  it("Haiku düşük confidence dönerse Sonnet'e yükseltir (görsel yoluyla aynı davranış)", async () => {
    let call = 0;
    const client = fakeClient(() => {
      call += 1;
      return call === 1
        ? fakeMessage(lowConfidenceResult())
        : fakeMessage(highConfidenceResult());
    });

    const result = await parseReceiptTextWithModel(client, "e-posta gövdesi");

    expect(result.model).toBe(SONNET_MODEL);
    expect(call).toBe(2);
  });

  it("not_a_receipt dönebilir — çağıran (inboundEmail) bu durumu yorumlar", async () => {
    const notAReceipt = {
      ...highConfidenceResult(),
      document_type: "not_a_receipt",
    };
    const client = fakeClient(() => fakeMessage(notAReceipt));

    const result = await parseReceiptTextWithModel(client, "haftalık bülten");

    expect(result.document_type).toBe("not_a_receipt");
  });

  it("Anthropic hatalarını aynı [ParseCoreError] haritasıyla ele alır", async () => {
    const client = fakeClient(() => {
      throw new Anthropic.APIError(401, undefined, "unauthorized", undefined);
    });

    await expect(
      parseReceiptTextWithModel(client, "gövde metni")
    ).rejects.toMatchObject({ kind: "auth" });
  });
});

describe("isUnderDailyParseLimit", () => {
  it("limitin altında true, limitte ve üstünde false döner", () => {
    expect(isUnderDailyParseLimit(0)).toBe(true);
    expect(isUnderDailyParseLimit(DAILY_PARSE_LIMIT - 1)).toBe(true);
    expect(isUnderDailyParseLimit(DAILY_PARSE_LIMIT)).toBe(false);
    expect(isUnderDailyParseLimit(DAILY_PARSE_LIMIT + 100)).toBe(false);
  });

  it("limit gerçek kullanımın üstünde ama sınırsız değil", () => {
    // Ücretsiz katmanda kasa 15 ürün; toplu tarama seansı tipik olarak 10-20
    // belge. Limit bunun rahat üstünde olmalı ama kötüye kullanımı da kessin.
    expect(DAILY_PARSE_LIMIT).toBeGreaterThanOrEqual(30);
    expect(DAILY_PARSE_LIMIT).toBeLessThanOrEqual(200);
  });
});
