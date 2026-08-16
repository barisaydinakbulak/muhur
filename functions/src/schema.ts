/**
 * parseReceipt için paylaşılan tipler, JSON şeması ve sistem prompt'u.
 *
 * Bu dosya hem Cloud Function tarafından (Claude'a gönderilecek şema) hem de
 * testler tarafından (isLowConfidence doğrulaması) kullanılır.
 */

export const PARSE_RECEIPT_SYSTEM_PROMPT = `Sen bir fatura/fiş ayrıştırma motorusun. Sana verilen görüntü veya PDF'ten satın alma bilgilerini çıkar.
Kurallar:
- Yalnızca belgede GÖRDÜĞÜN bilgiyi çıkar; tahmin etme, uydurma.
- Bir alan belgede yoksa null döndür ve o alanın güvenini 0 ver.
- Birden çok ürün satırı varsa en yüksek tutarlı DAYANIKLI ürünü ana ürün olarak seç (sarf malzemesi/aksesuar değil); diğerlerini other_items'a yaz. Belgede HİÇ dayanıklı ürün yoksa (yalnız gıda/temizlik/sarf malzemesi gibi kalemler varsa): product alanlarını (name/brand/model/serial_number) ve warranty_months'u null bırak, category'yi "other" yap, confidence.product_name=0 ver — sarf malzemesini ürünmüş gibi DÖNDÜRME.
- Tarihleri ISO 8601 (YYYY-MM-DD) formatına çevir. Türk belgelerinde tarih GG.AA.YYYY düzenindedir — AA.GG.YYYY VARSAYMA. Örn. 01.03.2025 = 1 Mart 2025 = 2025-03-01.
- Tutar: belgedeki genel toplam (KDV dahil). Türkçe belgelerde binlik ayracı nokta, ondalık virgüldür (1.249,90 → 1249.90).
- currency: Belgenin GERÇEK para birimini koru; her zaman ISO 4217 koduyla yaz: TL/₺→TRY, $→USD, €→EUR, £→GBP. Belge dolarsa TRY'ye çevirme — yalnız kodu standartlaştır.
- warranty_months: belgede açıkça yazıyorsa onu kullan; yazmıyorsa null bırak. Uydurma.
- document_type: belge fatura/fiş değilse "not_a_receipt" döndür.
- Her alan için 0-1 arası confidence ver; okunaksız alanlarda düşür.`;

export const DOCUMENT_TYPES = [
  "invoice",
  "receipt",
  "e_invoice",
  "not_a_receipt",
] as const;
export type DocumentType = (typeof DOCUMENT_TYPES)[number];

export const PRODUCT_CATEGORIES = [
  "electronics",
  "appliance",
  "furniture",
  "clothing",
  "jewelry",
  "sports",
  "auto",
  "garden",
  "tools",
  "toys",
  "other",
] as const;
export type ProductCategory = (typeof PRODUCT_CATEGORIES)[number];

export interface ParseReceiptProduct {
  name: string | null;
  brand: string | null;
  model: string | null;
  serial_number: string | null;
}

export interface ParseReceiptOtherItem {
  name: string;
  amount: number;
}

export interface ParseReceiptConfidence {
  store: number;
  product_name: number;
  purchase_date: number;
  total_amount: number;
}

export interface ParseReceiptResult {
  document_type: DocumentType;
  store: string | null;
  product: ParseReceiptProduct;
  purchase_date: string | null;
  total_amount: number | null;
  currency: string | null;
  warranty_months: number | null;
  category: ProductCategory;
  other_items: ParseReceiptOtherItem[];
  confidence: ParseReceiptConfidence;
}

/** parseReceipt'in Flutter'a döndüğü sonuç — hangi modelin kullanıldığı eklenir. */
export interface ParseReceiptResponse extends ParseReceiptResult {
  model: string;
}

const nullableString = { anyOf: [{ type: "string" }, { type: "null" }] };
const nullableNumber = { anyOf: [{ type: "number" }, { type: "null" }] };
const nullableInteger = { anyOf: [{ type: "integer" }, { type: "null" }] };

/**
 * Claude'un `output_config.format` (structured output) ile döneceği JSON şeması.
 * Görev talimatındaki alan listesiyle birebir eşleşir.
 */
export const parseReceiptJsonSchema = {
  type: "object",
  additionalProperties: false,
  required: [
    "document_type",
    "store",
    "product",
    "purchase_date",
    "total_amount",
    "currency",
    "warranty_months",
    "category",
    "other_items",
    "confidence",
  ],
  properties: {
    document_type: { type: "string", enum: [...DOCUMENT_TYPES] },
    store: nullableString,
    product: {
      type: "object",
      additionalProperties: false,
      required: ["name", "brand", "model", "serial_number"],
      properties: {
        name: nullableString,
        brand: nullableString,
        model: nullableString,
        serial_number: nullableString,
      },
    },
    purchase_date: nullableString,
    total_amount: nullableNumber,
    currency: nullableString,
    warranty_months: nullableInteger,
    category: { type: "string", enum: [...PRODUCT_CATEGORIES] },
    other_items: {
      type: "array",
      items: {
        type: "object",
        additionalProperties: false,
        required: ["name", "amount"],
        properties: {
          name: { type: "string" },
          amount: { type: "number" },
        },
      },
    },
    confidence: {
      type: "object",
      additionalProperties: false,
      required: ["store", "product_name", "purchase_date", "total_amount"],
      properties: {
        store: { type: "number" },
        product_name: { type: "number" },
        purchase_date: { type: "number" },
        total_amount: { type: "number" },
      },
    },
  },
} as const;

/** Confidence eşiği — bu değerin altındaki herhangi bir alan Sonnet'e yeniden sorulur. */
export const CONFIDENCE_THRESHOLD = 0.7;

/**
 * store/product_name/purchase_date/total_amount alanlarından herhangi biri
 * eşiğin altındaysa true döner — bu durumda daha güçlü modelle tekrar denenir.
 */
export function isLowConfidence(confidence: ParseReceiptConfidence): boolean {
  return (
    confidence.store < CONFIDENCE_THRESHOLD ||
    confidence.product_name < CONFIDENCE_THRESHOLD ||
    confidence.purchase_date < CONFIDENCE_THRESHOLD ||
    confidence.total_amount < CONFIDENCE_THRESHOLD
  );
}

export const HAIKU_MODEL = "claude-haiku-4-5";
export const SONNET_MODEL = "claude-sonnet-5";
