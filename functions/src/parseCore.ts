/**
 * parseReceipt'in ortak ayrıştırma çekirdeği: Claude çağrısı + Haiku→Sonnet
 * model yükseltme mantığı. Hem `parseReceipt` callable'ı (kamera/galeri/PDF
 * yükleme akışı) hem de `inboundEmail` webhook'u (e-posta ile gelen fatura
 * akışı) bu modülü kullanır — davranış TEK bir yerde tanımlanır.
 *
 * Bu dosya kasıtlı olarak `HttpsError` fırlatmaz (o callable'a özgüdür) —
 * bunun yerine [ParseCoreError] fırlatır; her çağıran kendi hata haritasını
 * yapar (parseReceipt.ts -> HttpsError, inboundEmail.ts -> inbox
 * "failed_parse" durumu).
 */
import Anthropic from "@anthropic-ai/sdk";
import { logger } from "firebase-functions/v2";

import {
  HAIKU_MODEL,
  PARSE_RECEIPT_SYSTEM_PROMPT,
  ParseReceiptResponse,
  ParseReceiptResult,
  SONNET_MODEL,
  isLowConfidence,
  parseReceiptJsonSchema,
} from "./schema";

const MAX_TOKENS = 2048;

export type ParseCoreErrorKind =
  | "empty_response"
  | "unparseable"
  | "auth"
  | "credit"
  | "rate_limit"
  | "api"
  | "unknown";

/** parseCore'un tüm hataları için tek tip — çağıran, `kind`e göre haritalar. */
export class ParseCoreError extends Error {
  readonly kind: ParseCoreErrorKind;
  readonly status?: number;

  constructor(kind: ParseCoreErrorKind, message: string, status?: number) {
    super(message);
    this.name = "ParseCoreError";
    this.kind = kind;
    this.status = status;
  }
}

async function callClaude(
  client: Anthropic,
  model: string,
  content: Anthropic.Messages.MessageParam["content"]
): Promise<ParseReceiptResult> {
  const message = await client.messages.create({
    model,
    max_tokens: MAX_TOKENS,
    system: PARSE_RECEIPT_SYSTEM_PROMPT,
    output_config: {
      format: { type: "json_schema", schema: parseReceiptJsonSchema },
    },
    messages: [{ role: "user", content }],
  });

  const textBlock = message.content.find(
    (block): block is Anthropic.Messages.TextBlock => block.type === "text"
  );
  if (!textBlock) {
    throw new ParseCoreError("empty_response", "Model yanıtı boş döndü.");
  }

  try {
    return JSON.parse(textBlock.text) as ParseReceiptResult;
  } catch {
    throw new ParseCoreError("unparseable", "Model yanıtı ayrıştırılamadı.");
  }
}

/**
 * Haiku ile dener → herhangi bir kritik alanın confidence'ı eşiğin altındaysa
 * Sonnet ile tekrar dener → hangi modelin kullanıldığını yanıta ekler.
 * Anthropic API hatalarını [ParseCoreError]'a çevirir (401 -> "auth", kredi
 * yetersiz -> "credit", 429 -> "rate_limit", diğer -> "api").
 *
 * Hem [parseReceiptWithModel] (görsel/PDF) hem [parseReceiptTextWithModel]
 * (e-posta gövdesi düz metni) bu paylaşımlı yükseltme+hata haritalama
 * mantığını kullanır — davranış TEK yerde tanımlı kalır.
 */
async function runWithModelUpgrade(
  client: Anthropic,
  content: Anthropic.Messages.MessageParam["content"],
  logContext: Record<string, unknown>
): Promise<ParseReceiptResponse> {
  try {
    let model: string = HAIKU_MODEL;
    let result = await callClaude(client, model, content);

    if (isLowConfidence(result.confidence)) {
      model = SONNET_MODEL;
      result = await callClaude(client, model, content);
    }

    return { ...result, model };
  } catch (error) {
    if (error instanceof ParseCoreError) throw error;

    if (error instanceof Anthropic.APIError) {
      logger.error("parseCore: Anthropic API hatası", {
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

    logger.error("parseCore: beklenmeyen hata", {
      ...logContext,
      name: (error as Error)?.name,
      message: (error as Error)?.message,
    });
    throw new ParseCoreError("unknown", "Fatura ayrıştırılamadı.");
  }
}

/**
 * [logContext] hata loglarına eklenir (ör. `{ uid }` ya da `{ uid, source:
 * "email" }`) — çağıranı ayırt etmek için.
 */
export async function parseReceiptWithModel(
  client: Anthropic,
  contentBlock: Anthropic.Messages.ImageBlockParam | Anthropic.Messages.DocumentBlockParam,
  logContext: Record<string, unknown> = {}
): Promise<ParseReceiptResponse> {
  return runWithModelUpgrade(
    client,
    [contentBlock, { type: "text", text: "Bu fatura/fiş belgesini ayrıştır." }],
    logContext
  );
}

/**
 * Ek çıkmayan (link'ten de PDF bulunamayan) bir e-postanın gövde metninden
 * satın alma bilgisi çıkarmayı dener — şema/sistem prompt AYNI kalır, yalnız
 * modele "bu bir e-posta gövdesi" bağlamını veren ek bir yönerge eklenir.
 * Gövdede satın alma bilgisi yoksa model zaten şemadaki
 * `document_type: "not_a_receipt"` ile döner — bu fonksiyon o durumu ayrıca
 * ele almaz, çağıran (`inboundEmail.ts`) sonucu yorumlar.
 */
export async function parseReceiptTextWithModel(
  client: Anthropic,
  bodyText: string,
  logContext: Record<string, unknown> = {}
): Promise<ParseReceiptResponse> {
  const instruction =
    "Bu bir belge EKİ değil, bir e-postanın gövde metnidir (aşağıda). " +
    "Aşağıdaki e-posta gövdesinden satın alma bilgisi çıkar. Yalnızca metinde " +
    "gördüğün bilgiyi kullan; e-posta bir fatura/fiş/sipariş onayı değilse " +
    "(ör. reklam, bülten, bildirim) document_type alanını \"not_a_receipt\" " +
    "döndür.";
  return runWithModelUpgrade(
    client,
    [{ type: "text", text: `${instruction}\n\n---\n${bodyText}\n---` }],
    logContext
  );
}

/**
 * Kullanıcı başına GÜNLÜK belge tarama limiti.
 *
 * `parseReceipt` uygulamanın EN PAHALI ve en sık çağrılan işlevi (her belge
 * Haiku'ya, düşük güvende ayrıca Sonnet'e gider) ve bugüne kadar HİÇBİR kotası
 * yoktu — kimlik doğrulamalı bir istemci bunu döngüye sokup Anthropic
 * kredisini tüketebilirdi. Anonim hesap açmak serbest olduğu için kimlik
 * doğrulaması tek başına yeterli bir koruma değil.
 *
 * Sınır gerçek kullanımın epey üstünde tutuldu: ücretsiz katmanda kasa 15
 * ürünle sınırlı, toplu tarama seansı bile tipik olarak 10-20 belge. 50, normal
 * kullanıcıyı hiç rahatsız etmezken kötüye kullanımı sınırlar.
 * (Aynı gerekçe: inboundEmail DAILY_EMAIL_LIMIT, thhPetition
 * DAILY_THH_PETITION_LIMIT, nearbyServices DAILY_PLACES_SEARCH_LIMIT.)
 */
export const DAILY_PARSE_LIMIT = 50;

/** [currentCount], günlük tarama limitinin altındaysa true. */
export function isUnderDailyParseLimit(
  currentCount: number,
  limit: number = DAILY_PARSE_LIMIT
): boolean {
  return currentCount < limit;
}
