import { describe, expect, it, vi } from "vitest";
import Anthropic from "@anthropic-ai/sdk";

import {
  DAILY_THH_PETITION_LIMIT,
  RawThhPetitionProductDoc,
  THH_BASVURU_KANALLARI,
  THH_FAULT_DESCRIPTION_MAX_LENGTH,
  THH_FERAGATNAME,
  THH_PARASAL_SINIR_2026,
  THH_PLACEHOLDER_AD_SOYAD,
  THH_PLACEHOLDER_ADRES,
  THH_PLACEHOLDER_TCKN,
  THH_PLACEHOLDER_TELEFON,
  THH_REMEDY_LABELS,
  ThhPetitionAiResult,
  ThhPetitionProductData,
  ThhRemedy,
  assembleThhPetitionResponse,
  buildThhPetitionUserContent,
  generateThhPetitionDraft,
  isOverThhLimit,
  isThhRemedy,
  formatPetitionDate,
  isUnderDailyPetitionLimit,
  isValidFaultDescription,
  validateThhPetitionProduct,
} from "../thhPetitionCore";
import { HAIKU_MODEL, SONNET_MODEL } from "../schema";

const SAMPLE_PRODUCT: ThhPetitionProductData = {
  name: "MacBook Air M3",
  brand: "Apple",
  model: "MacBook Air",
  store: "Teknosa",
  purchaseDate: "2026-01-15",
  amountValue: 45000,
  amountCurrency: "TRY",
};

function sampleAiResult(
  overrides: Partial<ThhPetitionAiResult> = {}
): ThhPetitionAiResult {
  return {
    konu: "Laptop teslimattan kısa süre sonra arızalandı.",
    olayAnlatimi:
      "Tarafımca satın alınan üründe arıza tespit edilmiştir. Ürün kılavuzuna uygun kullanılmıştır. Arıza kısa süre içinde ortaya çıkmıştır.",
    talep: "Ürünün ücretsiz onarımını talep ediyorum.",
    hukukiDayanak: "6502 sayılı TKHK md.11 uyarınca seçimlik hakkımı kullanıyorum.",
    ...overrides,
  };
}

function fakeMessage(json: unknown) {
  return { content: [{ type: "text", text: JSON.stringify(json) }] };
}

function fakeClient(createImpl: (...args: unknown[]) => unknown) {
  return {
    messages: { create: vi.fn(createImpl) },
  } as unknown as Anthropic;
}

function lastCallArgs(client: Anthropic) {
  return (
    client.messages.create as unknown as {
      mock: { calls: Array<[Record<string, unknown>]> };
    }
  ).mock.calls[0][0];
}

describe("validateThhPetitionProduct — eksik ürün alanlarında davranış", () => {
  it("tüm zorunlu alanlar doluysa ok:true ve product dolu döner", () => {
    const raw: RawThhPetitionProductDoc = {
      name: "MacBook Air M3",
      brand: "Apple",
      model: "MacBook Air",
      store: "Teknosa",
      purchaseDate: "2026-01-15",
      amountValue: 45000,
      amountCurrency: "TRY",
    };
    const result = validateThhPetitionProduct(raw);
    expect(result.ok).toBe(true);
    expect(result.missingFields).toEqual([]);
    const { product } = result;
    if (!product) throw new Error("product null olmamalı");
    expect(product.name).toBe("MacBook Air M3");
    expect(product.amountValue).toBe(45000);
  });

  it("name eksikse missingFields'e 'name' ekler ve ok:false döner", () => {
    const result = validateThhPetitionProduct({
      store: "Teknosa",
      purchaseDate: "2026-01-15",
      amountValue: 45000,
    });
    expect(result.ok).toBe(false);
    expect(result.missingFields).toContain("name");
    expect(result.product).toBeNull();
  });

  it("store boş string ise eksik sayılır", () => {
    const result = validateThhPetitionProduct({
      name: "Laptop",
      store: "   ",
      purchaseDate: "2026-01-15",
      amountValue: 45000,
    });
    expect(result.ok).toBe(false);
    expect(result.missingFields).toContain("store");
  });

  it("purchaseDate eksikse missingFields'e eklenir", () => {
    const result = validateThhPetitionProduct({
      name: "Laptop",
      store: "Teknosa",
      amountValue: 45000,
    });
    expect(result.ok).toBe(false);
    expect(result.missingFields).toContain("purchaseDate");
  });

  it("amountValue sayı değilse (ör. string) eksik sayılır", () => {
    const result = validateThhPetitionProduct({
      name: "Laptop",
      store: "Teknosa",
      purchaseDate: "2026-01-15",
      amountValue: "45000",
    });
    expect(result.ok).toBe(false);
    expect(result.missingFields).toContain("amountValue");
  });

  it("amountValue NaN/Infinity ise eksik sayılır", () => {
    const result = validateThhPetitionProduct({
      name: "Laptop",
      store: "Teknosa",
      purchaseDate: "2026-01-15",
      amountValue: Number.NaN,
    });
    expect(result.ok).toBe(false);
    expect(result.missingFields).toContain("amountValue");
  });

  it("birden fazla alan eksikse hepsini missingFields'te toplar", () => {
    const result = validateThhPetitionProduct({});
    expect(result.ok).toBe(false);
    expect(result.missingFields.sort()).toEqual(
      ["amountValue", "name", "purchaseDate", "store"].sort()
    );
  });

  it("brand/model eksikse null'a düşer ama ok:true kalır (gerçek şemada nullable)", () => {
    const result = validateThhPetitionProduct({
      name: "Laptop",
      store: "Teknosa",
      purchaseDate: "2026-01-15",
      amountValue: 45000,
    });
    expect(result.ok).toBe(true);
    const { product } = result;
    if (!product) throw new Error("product null olmamalı");
    expect(product.brand).toBeNull();
    expect(product.model).toBeNull();
  });

  it("amountCurrency eksikse Product.dart ile tutarlı biçimde 'TRY' varsayılanına düşer", () => {
    const result = validateThhPetitionProduct({
      name: "Laptop",
      store: "Teknosa",
      purchaseDate: "2026-01-15",
      amountValue: 45000,
    });
    const { product } = result;
    if (!product) throw new Error("product null olmamalı");
    expect(product.amountCurrency).toBe("TRY");
  });

  it("Firestore kaydında fazladan/beklenmeyen (kimlik benzeri) alan olsa bile sonuca sızmaz — allowlist", () => {
    const raw = {
      name: "Laptop",
      store: "Teknosa",
      purchaseDate: "2026-01-15",
      amountValue: 45000,
      // Gerçek şemada OLMAYAN, teorik olarak yanlışlıkla kaydedilmiş kimlik benzeri alanlar:
      ownerName: "Ahmet Yılmaz",
      ownerTckn: "12345678901",
      adres: "Örnek Mahallesi No:1",
    } as unknown as RawThhPetitionProductDoc;

    const result = validateThhPetitionProduct(raw);
    expect(result.ok).toBe(true);
    const { product } = result;
    if (!product) throw new Error("product null olmamalı");
    expect(Object.keys(product).sort()).toEqual(
      ["amountCurrency", "amountValue", "brand", "model", "name", "purchaseDate", "store"].sort()
    );
    expect(product).not.toHaveProperty("ownerName");
    expect(product).not.toHaveProperty("ownerTckn");
    expect(product).not.toHaveProperty("adres");
  });
});

describe("isOverThhLimit — parasal sınır eşiği", () => {
  it("sınırın altındaki tutar için false döner", () => {
    expect(isOverThhLimit(THH_PARASAL_SINIR_2026 - 1)).toBe(false);
  });

  it("sınıra TAM EŞİT tutar için true döner (186.000 TL VE ÜSTÜ mahkeme yetkisinde)", () => {
    expect(isOverThhLimit(THH_PARASAL_SINIR_2026)).toBe(true);
  });

  it("sınırın üstündeki tutar için true döner", () => {
    expect(isOverThhLimit(THH_PARASAL_SINIR_2026 + 50_000)).toBe(true);
  });

  it("küçük bir tutar için açıkça false döner", () => {
    expect(isOverThhLimit(1000)).toBe(false);
  });
});

describe("isThhRemedy / THH_REMEDY_LABELS — seçimlik hak eşlemesi", () => {
  it.each([
    ["onarim", "ücretsiz onarım"],
    ["degisim", "ayıpsız misli ile değiştirme"],
    ["indirim", "bedel indirimi"],
    ["iade", "sözleşmeden dönme (bedel iadesi)"],
  ] as const)("%s geçerli bir seçimlik hak ve etiketi '%s'tir", (remedy, label) => {
    expect(isThhRemedy(remedy)).toBe(true);
    expect(THH_REMEDY_LABELS[remedy]).toBe(label);
  });

  it("geçersiz/rastgele değerleri reddeder", () => {
    expect(isThhRemedy("baska")).toBe(false);
    expect(isThhRemedy(undefined)).toBe(false);
    expect(isThhRemedy(null)).toBe(false);
    expect(isThhRemedy(123)).toBe(false);
    expect(isThhRemedy("")).toBe(false);
  });
});

describe("isValidFaultDescription", () => {
  it("normal bir açıklamayı kabul eder", () => {
    expect(isValidFaultDescription("Ürün açılmıyor, ekran kararıyor.")).toBe(true);
  });

  it("boş string'i reddeder", () => {
    expect(isValidFaultDescription("")).toBe(false);
  });

  it("yalnızca boşluktan oluşan string'i reddeder", () => {
    expect(isValidFaultDescription("     ")).toBe(false);
  });

  it("string olmayan değerleri reddeder", () => {
    expect(isValidFaultDescription(undefined)).toBe(false);
    expect(isValidFaultDescription(123)).toBe(false);
    expect(isValidFaultDescription(null)).toBe(false);
  });

  it("izin verilen maksimum uzunluğu kabul eder", () => {
    const text = "a".repeat(THH_FAULT_DESCRIPTION_MAX_LENGTH);
    expect(isValidFaultDescription(text)).toBe(true);
  });

  it("maksimum uzunluğu aşan metni reddeder", () => {
    const text = "a".repeat(THH_FAULT_DESCRIPTION_MAX_LENGTH + 1);
    expect(isValidFaultDescription(text)).toBe(false);
  });
});

describe("buildThhPetitionUserContent — Claude'a giden içerik", () => {
  it("ürün, satıcı, tutar ve seçilen hak etiketini içerir", () => {
    const content = buildThhPetitionUserContent({
      product: SAMPLE_PRODUCT,
      faultDescription: "Ekran açılışta kararıyor.",
      remedy: "onarim",
    });
    expect(content).toContain("Teknosa");
    expect(content).toContain("MacBook Air M3");
    // TRY yerine "TL", ISO damgası yerine GG.AA.YYYY — hem dilekçe metni hem de
    // modele giden içerik resmî yazışma biçiminde (üretim denemesinde düzeltildi).
    expect(content).toContain("45.000 TL");
    expect(content).toContain("15.01.2026");
    expect(content).not.toContain("2026-01-15");
    expect(content).toContain("ücretsiz onarım");
    expect(content).toContain("Ekran açılışta kararıyor.");
  });

  it.each(["onarim", "degisim", "indirim", "iade"] as ThhRemedy[])(
    "%s seçimlik hakkının doğru Türkçe etiketini yazar",
    (remedy) => {
      const content = buildThhPetitionUserContent({
        product: SAMPLE_PRODUCT,
        faultDescription: "arıza var",
        remedy,
      });
      expect(content).toContain(THH_REMEDY_LABELS[remedy]);
    }
  );

  it("brand/model null iken yalnızca ürün adını yazar, 'null' string'i sızdırmaz", () => {
    const product: ThhPetitionProductData = {
      ...SAMPLE_PRODUCT,
      brand: null,
      model: null,
    };
    const content = buildThhPetitionUserContent({
      product,
      faultDescription: "arıza var",
      remedy: "iade",
    });
    expect(content).toContain("Ürün: MacBook Air M3");
    expect(content).not.toContain("null");
  });
});

describe("assembleThhPetitionResponse — sunucu sabitleri + yer tutucu koruması", () => {
  it("AI alanlarını olduğu gibi taşır", () => {
    const ai = sampleAiResult();
    const response = assembleThhPetitionResponse(ai, SAMPLE_PRODUCT);
    expect(response.konu).toBe(ai.konu);
    expect(response.olayAnlatimi).toBe(ai.olayAnlatimi);
    expect(response.talep).toBe(ai.talep);
    expect(response.hukukiDayanak).toBe(ai.hukukiDayanak);
  });

  it("feragatname ve basvuruKanallari sunucu sabitleriyle BİREBİR eşleşir", () => {
    const response = assembleThhPetitionResponse(sampleAiResult(), SAMPLE_PRODUCT);
    expect(response.feragatname).toBe(THH_FERAGATNAME);
    expect(response.basvuruKanallari).toBe(THH_BASVURU_KANALLARI);
    expect(response.basvuruKanallari).toHaveLength(3);
  });

  it("parasalSinirUyarisi 2026 eşiğini biçimlendirilmiş olarak içerir", () => {
    const response = assembleThhPetitionResponse(sampleAiResult(), SAMPLE_PRODUCT);
    expect(response.parasalSinirUyarisi).toContain("186.000 TL");
  });

  it("mahkemeUyarisi ürün tutarı sınırın altındaysa false döner", () => {
    const product: ThhPetitionProductData = { ...SAMPLE_PRODUCT, amountValue: 10_000 };
    const response = assembleThhPetitionResponse(sampleAiResult(), product);
    expect(response.mahkemeUyarisi).toBe(false);
  });

  it("mahkemeUyarisi ürün tutarı sınırı geçtiyse true döner", () => {
    const product: ThhPetitionProductData = { ...SAMPLE_PRODUCT, amountValue: 250_000 };
    const response = assembleThhPetitionResponse(sampleAiResult(), product);
    expect(response.mahkemeUyarisi).toBe(true);
  });

  it("dilekceMetni 4 kimlik yer tutucusunu da içerir — ad soyad başlıkta VE imzada, diğerleri birer kez", () => {
    const response = assembleThhPetitionResponse(sampleAiResult(), SAMPLE_PRODUCT);
    const { dilekceMetni } = response;

    const adSoyadCount = dilekceMetni.split(THH_PLACEHOLDER_AD_SOYAD).length - 1;
    expect(adSoyadCount).toBe(2);
    expect(dilekceMetni).toContain(THH_PLACEHOLDER_TCKN);
    expect(dilekceMetni).toContain(THH_PLACEHOLDER_ADRES);
    expect(dilekceMetni).toContain(THH_PLACEHOLDER_TELEFON);
  });

  it("dilekceMetni satıcı bilgisini ve AI'nin ürettiği 4 bölümü içerir", () => {
    const ai = sampleAiResult({ konu: "TEST_KONU_TEKİL", talep: "TEST_TALEP_TEKİL" });
    const response = assembleThhPetitionResponse(ai, SAMPLE_PRODUCT);
    expect(response.dilekceMetni).toContain(SAMPLE_PRODUCT.store);
    expect(response.dilekceMetni).toContain("TEST_KONU_TEKİL");
    expect(response.dilekceMetni).toContain(ai.olayAnlatimi);
    expect(response.dilekceMetni).toContain("TEST_TALEP_TEKİL");
    expect(response.dilekceMetni).toContain(ai.hukukiDayanak);
  });

  it("dilekceMetni HİÇBİR gerçek kimlik verisi içermez — yalnızca yer tutucu tokenları geçer", () => {
    // Gerçekçi bir senaryo: assembleThhPetitionResponse'a girebilecek TEK kimlikle
    // ilişkili metin THH_PLACEHOLDER_* sabitleridir; product/ai tiplerinde ad/TCKN/
    // adres/telefon alanı hiç YOK (derleme zamanı garanti). Burada yalnızca çıktının
    // beklenen yer tutucu formatına uyduğunu doğruluyoruz.
    const response = assembleThhPetitionResponse(sampleAiResult(), SAMPLE_PRODUCT);
    expect(response.dilekceMetni).toMatch(/\{\{AD_SOYAD\}\}/);
    expect(response.dilekceMetni).toMatch(/\{\{TCKN\}\}/);
    expect(response.dilekceMetni).toMatch(/\{\{ADRES\}\}/);
    expect(response.dilekceMetni).toMatch(/\{\{TELEFON\}\}/);
  });
});

describe("generateThhPetitionDraft — uçtan uca (Anthropic sahtelendi)", () => {
  it("başarılı çağrıda SONNET_MODEL ile tek seferde çağırır ve tam yanıtı döner", async () => {
    const ai = sampleAiResult();
    const client = fakeClient(() => fakeMessage(ai));

    const response = await generateThhPetitionDraft(client, {
      product: SAMPLE_PRODUCT,
      faultDescription: "Ekran kararıyor.",
      remedy: "onarim",
    });

    expect(response.konu).toBe(ai.konu);
    expect(response.mahkemeUyarisi).toBe(false);
    expect(response.dilekceMetni).toContain(THH_PLACEHOLDER_AD_SOYAD);
    expect(
      (client.messages.create as unknown as { mock: { calls: unknown[] } }).mock.calls
    ).toHaveLength(1);
  });

  it("Haiku'ya YÜKSELTME yapmaz — parseReceipt'ten farklı olarak her zaman SONNET_MODEL kullanır", async () => {
    const client = fakeClient(() => fakeMessage(sampleAiResult()));
    await generateThhPetitionDraft(client, {
      product: SAMPLE_PRODUCT,
      faultDescription: "arıza var",
      remedy: "onarim",
    });
    const args = lastCallArgs(client);
    expect(args.model).toBe(SONNET_MODEL);
    expect(args.model).not.toBe(HAIKU_MODEL);
  });

  it("Claude'a yalnız TEK metin bloğu gönderir (görsel/PDF yok)", async () => {
    const client = fakeClient(() => fakeMessage(sampleAiResult()));
    await generateThhPetitionDraft(client, {
      product: SAMPLE_PRODUCT,
      faultDescription: "arıza var",
      remedy: "onarim",
    });
    const args = lastCallArgs(client);
    const messages = args.messages as Array<{ content: Array<{ type: string; text: string }> }>;
    expect(messages[0].content).toHaveLength(1);
    expect(messages[0].content[0].type).toBe("text");
    expect(messages[0].content[0].text).toContain("Teknosa");
  });

  it("model yanıtında text bloğu yoksa 'empty_response' fırlatır", async () => {
    const client = fakeClient(() => ({ content: [{ type: "image" }] }));
    await expect(
      generateThhPetitionDraft(client, {
        product: SAMPLE_PRODUCT,
        faultDescription: "arıza var",
        remedy: "onarim",
      })
    ).rejects.toMatchObject({ kind: "empty_response" });
  });

  it("model yanıtı geçersiz JSON ise 'unparseable' fırlatır", async () => {
    const client = fakeClient(() => ({ content: [{ type: "text", text: "not json{" }] }));
    await expect(
      generateThhPetitionDraft(client, {
        product: SAMPLE_PRODUCT,
        faultDescription: "arıza var",
        remedy: "onarim",
      })
    ).rejects.toMatchObject({ kind: "unparseable" });
  });

  it("Anthropic 401 hatasını 'auth' olarak haritalar", async () => {
    const client = fakeClient(() => {
      throw new Anthropic.APIError(401, undefined, "unauthorized", undefined);
    });
    await expect(
      generateThhPetitionDraft(client, {
        product: SAMPLE_PRODUCT,
        faultDescription: "arıza var",
        remedy: "onarim",
      })
    ).rejects.toMatchObject({ kind: "auth" });
  });

  it("Anthropic 400 + 'credit' mesajını 'credit' olarak haritalar", async () => {
    const client = fakeClient(() => {
      throw new Anthropic.APIError(400, undefined, "Your credit balance is too low", undefined);
    });
    await expect(
      generateThhPetitionDraft(client, {
        product: SAMPLE_PRODUCT,
        faultDescription: "arıza var",
        remedy: "onarim",
      })
    ).rejects.toMatchObject({ kind: "credit" });
  });

  it("Anthropic 429 hatasını 'rate_limit' olarak haritalar", async () => {
    const client = fakeClient(() => {
      throw new Anthropic.APIError(429, undefined, "rate limited", undefined);
    });
    await expect(
      generateThhPetitionDraft(client, {
        product: SAMPLE_PRODUCT,
        faultDescription: "arıza var",
        remedy: "onarim",
      })
    ).rejects.toMatchObject({ kind: "rate_limit" });
  });

  it("diğer Anthropic hata durumlarını 'api' olarak haritalar", async () => {
    const client = fakeClient(() => {
      throw new Anthropic.APIError(500, undefined, "internal", undefined);
    });
    await expect(
      generateThhPetitionDraft(client, {
        product: SAMPLE_PRODUCT,
        faultDescription: "arıza var",
        remedy: "onarim",
      })
    ).rejects.toMatchObject({ kind: "api" });
  });

  it("beklenmeyen hataları 'unknown' olarak haritalar", async () => {
    const client = fakeClient(() => {
      throw new Error("boom");
    });
    await expect(
      generateThhPetitionDraft(client, {
        product: SAMPLE_PRODUCT,
        faultDescription: "arıza var",
        remedy: "onarim",
      })
    ).rejects.toMatchObject({ kind: "unknown" });
  });
});

describe("isUnderDailyPetitionLimit", () => {
  it("limitin altında true, limitte ve üstünde false döner", () => {
    expect(isUnderDailyPetitionLimit(0)).toBe(true);
    expect(isUnderDailyPetitionLimit(DAILY_THH_PETITION_LIMIT - 1)).toBe(true);
    expect(isUnderDailyPetitionLimit(DAILY_THH_PETITION_LIMIT)).toBe(false);
    expect(isUnderDailyPetitionLimit(DAILY_THH_PETITION_LIMIT + 10)).toBe(false);
  });

  it("limit makul bir üst sınırda kalır — her taslak Sonnet'e gidiyor", () => {
    expect(DAILY_THH_PETITION_LIMIT).toBeGreaterThan(0);
    expect(DAILY_THH_PETITION_LIMIT).toBeLessThanOrEqual(10);
  });
});

describe("formatPetitionDate — resmî yazışma tarih biçimi", () => {
  it("ISO 8601 damgasını GG.AA.YYYY'ye çevirir", () => {
    expect(formatPetitionDate("2026-02-10T00:00:00.000")).toBe("10.02.2026");
    expect(formatPetitionDate("2026-12-31T23:59:59.999Z")).toBe("31.12.2026");
  });

  it("yalnız tarih içeren dizeyi de çevirir", () => {
    expect(formatPetitionDate("2026-01-05")).toBe("05.01.2026");
  });

  it("beklenmeyen biçimde bilgi kaybetmez, dizeyi olduğu gibi bırakır", () => {
    expect(formatPetitionDate("10 Şubat 2026")).toBe("10 Şubat 2026");
    expect(formatPetitionDate("")).toBe("");
  });
});
