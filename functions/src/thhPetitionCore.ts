/**
 * `thhPetition` Cloud Function'ının ağ/servis çağrısını içeren fakat
 * `onCall`/`HttpsError`/`firebase-admin` İÇERMEYEN çekirdek modülü — gerçek
 * Firebase ortamı olmadan test edilebilir (bkz. parseCore.ts, receiptHelpers.ts).
 *
 * GİZLİLİK TASARIMI (pazarlık konusu değil — bkz. DURUM.md 17 Ağu gece programı):
 * Başvuru sahibinin kimlik verileri (ad-soyad, T.C. kimlik numarası, adres,
 * telefon) bu modülün HİÇBİR fonksiyonuna parametre olarak GİRMEZ ve HİÇBİR
 * çıktısında ÜRETİLMEZ. [ThhPetitionProductData] ve [ThhPetitionCoreInput]
 * tiplerinde bu alanlar hiç TANIMLI DEĞİL — yani yanlışlıkla eklenip
 * Claude'a gönderilmeleri bir çalışma zamanı hatası değil, bir TİP
 * DERLEME HATASI olurdu (bkz. __tests__/thhPetitionCore.test.ts — Firestore
 * kaydında beklenmeyen fazladan alan olsa bile `validateThhPetitionProduct`
 * yalnız izin verilen alanları seçtiği için sızmaz). Kimlik alanlarının
 * yerine [buildDilekceMetni] sabit `{{AD_SOYAD}}` / `{{TCKN}}` / `{{ADRES}}`
 * / `{{TELEFON}}` yer tutucu dizeleri bırakır; uygulama bunları cihazda,
 * kullanıcının kendi profilinden/girdiğinden doldurur.
 *
 * Not: Ürünün `warrantyMonths` alanı BİLİNÇLİ OLARAK Claude'a gönderilmez —
 * bu alan üreticinin ticari garanti süresidir, TKHK md.12'deki 2 yıllık
 * yasal ayıp zamanaşımından FARKLI bir kavramdır. İkisini modele karıştırma
 * riski almaktansa (ör. "garantiniz bitmiş, hakkınız yok" gibi YANLIŞ bir
 * çıkarım) hiç göndermemek tercih edildi.
 */
import Anthropic from "@anthropic-ai/sdk";
import { logger } from "firebase-functions/v2";

import { ParseCoreError } from "./parseCore";
import { SONNET_MODEL } from "./schema";

const MAX_TOKENS = 2048;

/**
 * THH yetki sınırı (2026): bu tutarIN ALTI THH, bu tutar VE ÜSTÜ Tüketici
 * Mahkemesi yetkisindedir (6502 sayılı TKHK md.68, THH Yönetmeliği md.6 —
 * bkz. docs/thh-mevzuat-ozeti.md §1, Resmî Gazete 23.12.2025/33116).
 * HER YIL yeniden değerleme oranıyla güncellenir — kod içinde başka yerde
 * bu sayı SABİT yazılmamalı, hep bu isimlendirilmiş sabit kullanılmalı.
 */
export const THH_PARASAL_SINIR_2026 = 186_000;

/**
 * Kullanıcı başına GÜNLÜK dilekçe taslağı limiti. Dilekçe üretimi HER ZAMAN
 * Sonnet'e gider (parseReceipt'in Haiku'suna göre kat kat pahalı), buna karşılık
 * gerçek kullanımda kimsenin günde birkaç taslaktan fazlasına ihtiyacı olmaz.
 * Limitsiz bırakmak, döngüye giren ya da kötü niyetli bir istemcinin Anthropic
 * kredisini tüketmesine yol açardı (inboundEmail.ts'teki DAILY_EMAIL_LIMIT ile
 * aynı gerekçe).
 */
export const DAILY_THH_PETITION_LIMIT = 5;

/** [currentCount], günlük dilekçe limitinin altındaysa true. */
export function isUnderDailyPetitionLimit(
  currentCount: number,
  limit: number = DAILY_THH_PETITION_LIMIT
): boolean {
  return currentCount < limit;
}

// Kimlik yer tutucuları — uygulama cihazda find/replace ile doldurur.
export const THH_PLACEHOLDER_AD_SOYAD = "{{AD_SOYAD}}";
export const THH_PLACEHOLDER_TCKN = "{{TCKN}}";
export const THH_PLACEHOLDER_ADRES = "{{ADRES}}";
export const THH_PLACEHOLDER_TELEFON = "{{TELEFON}}";

/** docs/thh-mevzuat-ozeti.md "Dikkat! Hukuki Tavsiye Değildir" uyarı metniyle BİREBİR. */
export const THH_FERAGATNAME =
  "Bu dilekçe taslağı bilgi amaçlıdır ve hukuki tavsiye oluşturmaz. Belirtilen mevzuat hükümleri 2026 yılında geçerli olmakla birlikte, parasal sınırlar her yıl yeniden değerlenmeye tabidir. Son güncel tutarlar için Ticaret Bakanlığı sitesini kontrol ediniz.";

/** docs/thh-mevzuat-ozeti.md §5 (Başvuru Kanalları ve Yerleri). */
export const THH_BASVURU_KANALLARI = [
  "TÜBİS (e-Devlet üzerinden Tüketici Bilgi Sistemi) — elektronik başvuru, elektronik imza zorunlu değildir",
  "İlgili Tüketici Hakem Heyeti'ne elden başvuru",
  "İlgili Tüketici Hakem Heyeti'ne posta ile başvuru",
] as const;

/** TKHK md.11 seçimlik hakları — kullanıcının talep ekranında seçtiği değer. */
export type ThhRemedy = "onarim" | "degisim" | "indirim" | "iade";

export const THH_REMEDY_LABELS: Record<ThhRemedy, string> = {
  onarim: "ücretsiz onarım",
  degisim: "ayıpsız misli ile değiştirme",
  indirim: "bedel indirimi",
  iade: "sözleşmeden dönme (bedel iadesi)",
};

export function isThhRemedy(value: unknown): value is ThhRemedy {
  return (
    value === "onarim" ||
    value === "degisim" ||
    value === "indirim" ||
    value === "iade"
  );
}

export const THH_FAULT_DESCRIPTION_MAX_LENGTH = 2000;

/** faultDescription girişi için: boş olmayan, makul uzunlukta bir metin mi? */
export function isValidFaultDescription(value: unknown): value is string {
  return (
    typeof value === "string" &&
    value.trim().length > 0 &&
    value.length <= THH_FAULT_DESCRIPTION_MAX_LENGTH
  );
}

/**
 * Claude'a gönderilecek ürün alanları — KASITLI OLARAK dar bir izin listesi.
 * Kimlik alanı (ad/TCKN/adres/telefon) burada YOK ve gerçek ürün şemasında
 * (lib/models/product.dart) da hiç bulunmuyor; bu tip yalnızca AI'a hangi
 * ürün/satış alanlarının gideceğini netleştirir.
 */
export interface ThhPetitionProductData {
  name: string;
  brand: string | null;
  model: string | null;
  store: string;
  /** ISO 8601 (bkz. Product.toMap() — Firestore'da hep string olarak saklanır). */
  purchaseDate: string;
  amountValue: number;
  amountCurrency: string;
}

/** Firestore'dan `.data()` ile okunan, henüz doğrulanmamış ham ürün alanları. */
export interface RawThhPetitionProductDoc {
  name?: unknown;
  brand?: unknown;
  model?: unknown;
  store?: unknown;
  purchaseDate?: unknown;
  amountValue?: unknown;
  amountCurrency?: unknown;
}

export interface ThhPetitionProductValidation {
  ok: boolean;
  missingFields: string[];
  product: ThhPetitionProductData | null;
}

/**
 * Ham Firestore verisini [ThhPetitionProductData]'ya ALLOWLIST mantığıyla
 * dönüştürür — `raw`'daki BİLİNMEYEN/fazladan alanlar (teorik olarak kayıtta
 * yanlışlıkla bulunan kimlik benzeri bir alan dahil) asla sonuca KOPYALANMAZ,
 * yalnızca burada tek tek okunan bilinen alanlar geçer. Zorunlu alanlardan
 * (name/store/purchaseDate/amountValue) biri eksik/bozuksa `ok: false` ve
 * `missingFields` doldurulur — çağıran (thhPetition.ts) bunu `failed-precondition`
 * olarak müşteriye bildirir. brand/model gerçek şemada nullable olduğu için
 * eksik olmaları hata SAYILMAZ; amountCurrency eksikse Product modeliyle
 * tutarlı biçimde "TRY" varsayılır (bkz. product.dart `amountCurrency = 'TRY'`).
 */
export function validateThhPetitionProduct(
  raw: RawThhPetitionProductDoc
): ThhPetitionProductValidation {
  const missingFields: string[] = [];

  const name =
    typeof raw.name === "string" && raw.name.trim().length > 0
      ? raw.name
      : null;
  if (name === null) missingFields.push("name");

  const store =
    typeof raw.store === "string" && raw.store.trim().length > 0
      ? raw.store
      : null;
  if (store === null) missingFields.push("store");

  const purchaseDate =
    typeof raw.purchaseDate === "string" && raw.purchaseDate.length > 0
      ? raw.purchaseDate
      : null;
  if (purchaseDate === null) missingFields.push("purchaseDate");

  const amountValue =
    typeof raw.amountValue === "number" && Number.isFinite(raw.amountValue)
      ? raw.amountValue
      : null;
  if (amountValue === null) missingFields.push("amountValue");

  if (missingFields.length > 0 || !name || !store || !purchaseDate || amountValue === null) {
    return { ok: false, missingFields, product: null };
  }

  const brand =
    typeof raw.brand === "string" && raw.brand.trim().length > 0
      ? raw.brand
      : null;
  const model =
    typeof raw.model === "string" && raw.model.trim().length > 0
      ? raw.model
      : null;
  const amountCurrency =
    typeof raw.amountCurrency === "string" && raw.amountCurrency.length > 0
      ? raw.amountCurrency
      : "TRY";

  return {
    ok: true,
    missingFields: [],
    product: { name, brand, model, store, purchaseDate, amountValue, amountCurrency },
  };
}

export interface ThhPetitionCoreInput {
  product: ThhPetitionProductData;
  faultDescription: string;
  remedy: ThhRemedy;
}

/** Claude'un structured output ile döndürdüğü ham alanlar. */
export interface ThhPetitionAiResult {
  konu: string;
  olayAnlatimi: string;
  talep: string;
  hukukiDayanak: string;
}

/** `thhPetition` callable'ının Flutter'a döndüğü tam yanıt. */
export interface ThhPetitionResponse extends ThhPetitionAiResult {
  parasalSinirUyarisi: string;
  feragatname: string;
  basvuruKanallari: readonly string[];
  /** Uyuşmazlık tutarı THH sınırına eşit/üstündeyse true — uygulama uyarı gösterir. */
  mahkemeUyarisi: boolean;
  /** Sunucuda derlenmiş, kimlik yer tutucularını içeren tam dilekçe taslağı metni. */
  dilekceMetni: string;
}

const thhPetitionJsonSchema = {
  type: "object",
  additionalProperties: false,
  required: ["konu", "olayAnlatimi", "talep", "hukukiDayanak"],
  properties: {
    konu: { type: "string" },
    olayAnlatimi: { type: "string" },
    talep: { type: "string" },
    hukukiDayanak: { type: "string" },
  },
} as const;

const THH_PETITION_SYSTEM_PROMPT = `Sen Tüketici Hakem Heyeti (THH) başvurusu için dilekçe TASLAĞI hazırlayan bir yazım motorusun; avukat değilsin, bağlayıcı hukuki görüş bildirmezsin.
Kurallar:
- Yalnızca sana verilen ürün kaydı (mağaza, ürün, satın alma tarihi, tutar) ve kullanıcının yazdığı arıza/şikayet açıklamasıyla sınırlı kal. OLGU UYDURMA — belirtilmeyen hiçbir tarih, tutar, konuşma veya olayı ekleme.
- Başvuru sahibinin kimliği (ad, soyad, T.C. kimlik no, adres, telefon) SANA VERİLMEDİ. Metni HER ZAMAN birinci şahıs ağzıyla yaz ("tarafımca satın alınan üründe...", "...talep ediyorum" gibi); asla bir isim/kimlik bilgisi uydurma veya varsayma.
- Sakin, sade, resmî Türkçe kullan; tehditkâr, abartılı veya duygusal manipülatif ifadelerden kaçın.
- "Kesinlikle kazanırsınız/haklısınız" gibi kesin hukuki sonuç GARANTİSİ verme — nötr, mevzuata dayalı bir talep metni yaz.
- Tutar ve tarihleri yalnızca sana verilen ürün kaydından al; asla uydurma veya yuvarlama.

Referans mevzuat özeti (yalnızca kendi bilgin içindir — bu bloğu dilekçede AYNEN tekrar ETME):
- 6502 sayılı Tüketicinin Korunması Hakkında Kanun (TKHK) md.11: Mal ayıplı ise tüketici şu 4 haktan birini seçebilir: (1) ücretsiz onarım, (2) ayıpsız misli ile değiştirme, (3) bedel indirimi, (4) sözleşmeden dönme. Satıcı, üretici ve ithalatçı bu haklara karşı müteselsilen sorumludur.
- TKHK md.12: Taşınır mallarda ayıba karşı sorumluluk zamanaşımı, malın teslim tarihinden itibaren 2 yıldır (ikinci el malda satıcı sorumluluğu en az 1 yıl). Ayıp ağır kusur veya hile ile gizlenmişse zamanaşımı süresi işlemez.

Şu alanları üret:
- konu: uyuşmazlığı özetleyen TEK cümle.
- olayAnlatimi: 3-6 cümle, sade ve resmî; ne satın alındığı ve ne arıza/sorun yaşandığı anlatılır.
- talep: kullanıcının seçtiği seçimlik hakla uyumlu TEK paragraf.
- hukukiDayanak: yalnızca TKHK md.11 ve/veya md.12'ye kısaca atıf yap; başka kanun uydurma.`;

/** ICU/yerel ayarlara bağımlı olmayan basit binlik ayraçlı biçimlendirme (TR: nokta bin, virgül ondalık). */
function formatThousands(value: number): string {
  const [whole, fraction] = value.toFixed(2).split(".");
  const withDots = whole.replace(/\B(?=(\d{3})+(?!\d))/g, ".");
  return fraction === "00" ? withDots : `${withDots},${fraction}`;
}

function formatAmount(value: number, currency: string): string {
  // Resmî bir dilekçeye "24.999 TRY" değil "24.999 TL" yazılır; ISO kodu yalnız
  // yabancı para birimlerinde anlamlı (üretim denemesinde bu fark görüldü).
  const birim = currency.toUpperCase() === "TRY" ? "TL" : currency;
  return `${formatThousands(value)} ${birim}`;
}

/**
 * Ürün kaydındaki tarih ISO 8601 dizesidir (`product.dart` →
 * `purchaseDate.toIso8601String()`). Dilekçede ham haliyle
 * "2026-02-10T00:00:00.000" görünmemeli — Türkçe resmî yazışma biçimi GG.AA.YYYY.
 * Beklenmeyen bir biçim gelirse dizeyi olduğu gibi bırakırız (bilgi kaybetmemek için).
 */
export function formatPetitionDate(isoDate: string): string {
  const match = isoDate.match(/^(\d{4})-(\d{2})-(\d{2})/);
  if (!match) return isoDate;
  const [, yil, ay, gun] = match;
  return `${gun}.${ay}.${yil}`;
}

function productSummaryLine(product: ThhPetitionProductData): string {
  return [product.name, product.brand, product.model].filter(Boolean).join(" / ");
}

/**
 * Claude'a gönderilecek KULLANICI mesajını üretir — yalnızca ürün/uyuşmazlık
 * alanlarını ve kullanıcının arıza açıklamasını içerir (bkz. dosya başı
 * gizlilik notu: kimlik alanı [ThhPetitionCoreInput] tipinde zaten YOK).
 */
export function buildThhPetitionUserContent(input: ThhPetitionCoreInput): string {
  const { product, faultDescription, remedy } = input;
  return [
    "Aşağıdaki ürün kaydı ve kullanıcı açıklamasına göre THH başvuru dilekçesi taslağı için konu/olayAnlatimi/talep/hukukiDayanak alanlarını üret.",
    "",
    `Ürün: ${productSummaryLine(product)}`,
    `Satıcı: ${product.store}`,
    `Satın alma tarihi: ${formatPetitionDate(product.purchaseDate)}`,
    `Tutar: ${formatAmount(product.amountValue, product.amountCurrency)}`,
    `Seçilen seçimlik hak: ${THH_REMEDY_LABELS[remedy]}`,
    "",
    "Kullanıcının arıza/şikayet açıklaması:",
    faultDescription,
  ].join("\n");
}

/**
 * Claude'u çağırır ve yanıtı [ThhPetitionAiResult]'a ayrıştırır. Hata
 * sınıflandırması parseCore.ts'teki `runWithModelUpgrade` ile AYNI mantığı
 * izler (401 -> auth, kredi mesajlı 400 -> credit, 429 -> rate_limit, diğer
 * -> api) ve aynı [ParseCoreError] tipini fırlatır — böylece çağıran
 * (thhPetition.ts) parseReceipt.ts'teki `toHttpsError` ile BİREBİR aynı
 * haritalamayı yeniden kullanabilir. Burada Haiku->Sonnet yükseltmesi YOK:
 * bu üretici (generative) bir metin görevi, parseReceipt'teki gibi alan
 * bazlı bir confidence sinyali üretmiyor; dilekçe hukuki içerikli olduğu
 * için tek çağrı doğrudan SONNET_MODEL ile yapılır (üründeki "amiral
 * özellik: hatasız" ilkesiyle tutarlı, bkz. CLAUDE.md).
 */
async function callClaudeForPetition(
  client: Anthropic,
  userContent: string,
  logContext: Record<string, unknown>
): Promise<ThhPetitionAiResult> {
  try {
    const message = await client.messages.create({
      model: SONNET_MODEL,
      max_tokens: MAX_TOKENS,
      system: THH_PETITION_SYSTEM_PROMPT,
      output_config: {
        format: { type: "json_schema", schema: thhPetitionJsonSchema },
      },
      messages: [{ role: "user", content: [{ type: "text", text: userContent }] }],
    });

    const textBlock = message.content.find(
      (block): block is Anthropic.Messages.TextBlock => block.type === "text"
    );
    if (!textBlock) {
      throw new ParseCoreError("empty_response", "Model yanıtı boş döndü.");
    }

    try {
      return JSON.parse(textBlock.text) as ThhPetitionAiResult;
    } catch {
      throw new ParseCoreError("unparseable", "Model yanıtı ayrıştırılamadı.");
    }
  } catch (error) {
    if (error instanceof ParseCoreError) throw error;

    if (error instanceof Anthropic.APIError) {
      logger.error("thhPetitionCore: Anthropic API hatası", {
        ...logContext,
        status: error.status,
        message: error.message,
      });
      if (error.status === 401) {
        throw new ParseCoreError(
          "auth",
          "AI servisi yapılandırma hatası (anahtar).",
          error.status
        );
      }
      if (error.status === 400 && /credit/i.test(error.message)) {
        throw new ParseCoreError(
          "credit",
          "AI servisi kredisi yetersiz.",
          error.status
        );
      }
      if (error.status === 429) {
        throw new ParseCoreError(
          "rate_limit",
          "AI servisi yoğun, birazdan tekrar deneyin.",
          error.status
        );
      }
      throw new ParseCoreError(
        "api",
        `AI servisi hatası (${error.status}).`,
        error.status
      );
    }

    logger.error("thhPetitionCore: beklenmeyen hata", {
      ...logContext,
      name: (error as Error)?.name,
      message: (error as Error)?.message,
    });
    throw new ParseCoreError("unknown", "Dilekçe taslağı oluşturulamadı.");
  }
}

/**
 * Uyuşmazlık tutarı THH yetki sınırına eşit ya da üstündeyse true döner.
 * SINIRIN KENDİSİ THH'NİN DIŞINDA kalır (bkz. THH_PARASAL_SINIR_2026 yorumu:
 * "bu tutar VE ÜSTÜ Tüketici Mahkemesi yetkisinde") — bu yüzden `>=` kullanılır.
 */
export function isOverThhLimit(amountValue: number): boolean {
  return amountValue >= THH_PARASAL_SINIR_2026;
}

/**
 * Sunucuda derlenen tam dilekçe taslağı metni — AI'nin ürettiği 4 bölümü,
 * ürün/satıcı bilgisini ve kimlik yer tutucularını TEK bir okunabilir
 * belgede birleştirir. Kimlik alanları burada da ASLA gerçek veri DEĞİL,
 * yalnızca THH_PLACEHOLDER_* sabitleridir — uygulama cihazda bunları
 * find/replace ile doldurur.
 */
function buildDilekceMetni(
  ai: ThhPetitionAiResult,
  product: ThhPetitionProductData
): string {
  return [
    "TÜKETİCİ HAKEM HEYETİ BAŞVURU DİLEKÇESİ (TASLAK)",
    "",
    "BAŞVURU SAHİBİ",
    `Ad Soyad: ${THH_PLACEHOLDER_AD_SOYAD}`,
    `T.C. Kimlik No: ${THH_PLACEHOLDER_TCKN}`,
    `Adres: ${THH_PLACEHOLDER_ADRES}`,
    `Telefon: ${THH_PLACEHOLDER_TELEFON}`,
    "",
    "ŞİKAYET EDİLEN (SATICI)",
    product.store,
    "",
    "KONU",
    ai.konu,
    "",
    "ÜRÜN VE UYUŞMAZLIK TUTARI",
    `Ürün: ${productSummaryLine(product)}`,
    `Satın alma tarihi: ${formatPetitionDate(product.purchaseDate)}`,
    `Uyuşmazlık tutarı: ${formatAmount(product.amountValue, product.amountCurrency)}`,
    "",
    "OLAY ANLATIMI",
    ai.olayAnlatimi,
    "",
    "TALEP",
    ai.talep,
    "",
    "HUKUKİ DAYANAK",
    ai.hukukiDayanak,
    "",
    "EKLER",
    "Fatura/fiş (kayıtlı belge)",
    "",
    "Tarih: __ / __ / ______",
    `İmza: ${THH_PLACEHOLDER_AD_SOYAD}`,
  ].join("\n");
}

/** AI çıktısına sunucu sabitlerini ekleyen SAF (ağ çağrısı içermeyen) fonksiyon — bkz. testler. */
export function assembleThhPetitionResponse(
  ai: ThhPetitionAiResult,
  product: ThhPetitionProductData
): ThhPetitionResponse {
  return {
    ...ai,
    parasalSinirUyarisi: `Uyuşmazlık tutarınız ${formatThousands(THH_PARASAL_SINIR_2026)} TL'yi geçerse, Tüketici Mahkemesine başvuru yapmanız gerekebilir. THH başvurusu geçersiz sayılabilir.`,
    feragatname: THH_FERAGATNAME,
    basvuruKanallari: THH_BASVURU_KANALLARI,
    mahkemeUyarisi: isOverThhLimit(product.amountValue),
    dilekceMetni: buildDilekceMetni(ai, product),
  };
}

/**
 * [logContext] hata loglarına eklenir (ör. `{ uid, productId }`).
 * Uçtan uca: Claude'u çağırır (yalnız ürün+arıza verisiyle) ve sunucu
 * sabitleriyle birleştirilmiş tam yanıtı döner.
 */
export async function generateThhPetitionDraft(
  client: Anthropic,
  input: ThhPetitionCoreInput,
  logContext: Record<string, unknown> = {}
): Promise<ThhPetitionResponse> {
  const userContent = buildThhPetitionUserContent(input);
  const ai = await callClaudeForPetition(client, userContent, logContext);
  return assembleThhPetitionResponse(ai, input.product);
}
