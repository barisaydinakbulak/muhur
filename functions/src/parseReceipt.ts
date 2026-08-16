import Anthropic from "@anthropic-ai/sdk";
import { getStorage } from "firebase-admin/storage";
import { logger } from "firebase-functions/v2";
import { defineSecret } from "firebase-functions/params";
import { HttpsError, onCall } from "firebase-functions/v2/https";

import {
  PDF_MIME_TYPE,
  SUPPORTED_IMAGE_MIME_TYPES,
  buildContentBlock,
  isPathOwnedByUser,
} from "./receiptHelpers";
import {
  HAIKU_MODEL,
  PARSE_RECEIPT_SYSTEM_PROMPT,
  ParseReceiptResponse,
  ParseReceiptResult,
  SONNET_MODEL,
  isLowConfidence,
  parseReceiptJsonSchema,
} from "./schema";

export const anthropicApiKey = defineSecret("ANTHROPIC_API_KEY");

const REGION = "europe-west1";
const MAX_TOKENS = 2048;

interface ParseReceiptRequestData {
  storagePath: string;
  mimeType: string;
}

async function callClaude(
  client: Anthropic,
  model: string,
  contentBlock: Anthropic.Messages.ImageBlockParam | Anthropic.Messages.DocumentBlockParam
): Promise<ParseReceiptResult> {
  const message = await client.messages.create({
    model,
    max_tokens: MAX_TOKENS,
    system: PARSE_RECEIPT_SYSTEM_PROMPT,
    output_config: {
      format: { type: "json_schema", schema: parseReceiptJsonSchema },
    },
    messages: [
      {
        role: "user",
        content: [
          contentBlock,
          { type: "text", text: "Bu fatura/fiş belgesini ayrıştır." },
        ],
      },
    ],
  });

  const textBlock = message.content.find(
    (block): block is Anthropic.Messages.TextBlock => block.type === "text"
  );
  if (!textBlock) {
    throw new HttpsError("internal", "Model yanıtı boş döndü.");
  }

  try {
    return JSON.parse(textBlock.text) as ParseReceiptResult;
  } catch {
    throw new HttpsError("internal", "Model yanıtı ayrıştırılamadı.");
  }
}

/**
 * Callable Cloud Function: `users/{uid}/` altındaki bir fatura/fiş görselini
 * veya PDF'ini Claude ile yapılandırılmış JSON'a ayrıştırır.
 *
 * Akış: Haiku ile dene → herhangi bir kritik alanın confidence'ı < 0.7 ise
 * Sonnet ile tekrar dene → hangi modelin kullanıldığını yanıta ekle.
 */
export const parseReceipt = onCall(
  {
    region: REGION,
    secrets: [anthropicApiKey],
    memory: "512MiB",
    timeoutSeconds: 120,
    // App Check SDK entegre edildi ama yaptırım KAPALI — istemci tarafı henüz
    // olgunlaşmadı (debug token akışı, sağlayıcı doğrulaması). Yayın öncesi
    // App Check konsolda enforce edilmeye hazır olunca `true` yapılacak.
    enforceAppCheck: false,
  },
  async (request): Promise<ParseReceiptResponse> => {
    if (!request.auth) {
      throw new HttpsError(
        "unauthenticated",
        "Bu işlev yalnızca kimlik doğrulamalı çağrılarla kullanılabilir."
      );
    }

    const data = (request.data ?? {}) as Partial<ParseReceiptRequestData>;
    const { storagePath, mimeType } = data;

    if (typeof storagePath !== "string" || typeof mimeType !== "string") {
      throw new HttpsError(
        "invalid-argument",
        "storagePath ve mimeType alanları zorunludur."
      );
    }

    if (!isPathOwnedByUser(storagePath, request.auth.uid)) {
      throw new HttpsError(
        "invalid-argument",
        "storagePath yalnızca çağıranın kendi users/{uid}/ dizini altında olabilir."
      );
    }

    // Erken doğrulama: desteklenmeyen mimeType için Storage'a inmeden önce hata ver.
    const isSupportedMime =
      (SUPPORTED_IMAGE_MIME_TYPES as readonly string[]).includes(mimeType) ||
      mimeType === PDF_MIME_TYPE;
    if (!isSupportedMime) {
      throw new HttpsError(
        "invalid-argument",
        `Desteklenmeyen dosya türü: ${mimeType}`
      );
    }

    let buffer: Buffer;
    try {
      const bucket = getStorage().bucket();
      const file = bucket.file(storagePath);
      const [exists] = await file.exists();
      if (!exists) {
        throw new HttpsError("invalid-argument", "Belge Storage'da bulunamadı.");
      }
      [buffer] = await file.download();
    } catch (error) {
      if (error instanceof HttpsError) throw error;
      throw new HttpsError("internal", "Belge Storage'dan indirilemedi.");
    }

    const contentBlock = buildContentBlock(mimeType, buffer.toString("base64"));
    // Yapıştırmadan gelebilecek satır sonu/boşluklara karşı koruma.
    const client = new Anthropic({ apiKey: anthropicApiKey.value().trim() });

    try {
      let model: string = HAIKU_MODEL;
      let result = await callClaude(client, model, contentBlock);

      if (isLowConfidence(result.confidence)) {
        model = SONNET_MODEL;
        result = await callClaude(client, model, contentBlock);
      }

      return { ...result, model };
    } catch (error) {
      if (error instanceof HttpsError) throw error;
      // Gerçek nedeni logla — istemciye anahtar/iç detay sızdırmadan ayır.
      if (error instanceof Anthropic.APIError) {
        logger.error("parseReceipt: Anthropic API hatası", {
          status: error.status,
          message: error.message,
        });
        if (error.status === 401) {
          throw new HttpsError("internal", "AI servisi yapılandırma hatası (anahtar).");
        }
        if (error.status === 400 && /credit/i.test(error.message)) {
          throw new HttpsError("resource-exhausted", "AI servisi kredisi yetersiz.");
        }
        if (error.status === 429) {
          throw new HttpsError("resource-exhausted", "AI servisi yoğun, birazdan tekrar deneyin.");
        }
        throw new HttpsError("internal", `AI servisi hatası (${error.status}).`);
      }
      logger.error("parseReceipt: beklenmeyen hata", {
        name: (error as Error)?.name,
        message: (error as Error)?.message,
      });
      throw new HttpsError("internal", "Fatura ayrıştırılamadı.");
    }
  }
);
