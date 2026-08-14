/**
 * parseReceipt'in ağ/servis çağrısı içermeyen saf yardımcı fonksiyonları.
 * Bu dosya kasıtlı olarak `firebase-admin` veya `onCall` import ETMEZ — böylece
 * gerçek Firebase ortamı olmadan test edilebilir.
 */
import { HttpsError } from "firebase-functions/v2/https";
import type Anthropic from "@anthropic-ai/sdk";

/** İzin verilen görüntü MIME tipleri (Claude Vision'ın desteklediği tam küme). */
export const SUPPORTED_IMAGE_MIME_TYPES = [
  "image/jpeg",
  "image/png",
  "image/gif",
  "image/webp",
] as const;
export type SupportedImageMimeType = (typeof SUPPORTED_IMAGE_MIME_TYPES)[number];

export const PDF_MIME_TYPE = "application/pdf";

/**
 * storagePath çağıranın kendi `users/{uid}/` dizini altında mı?
 * Örn. isPathOwnedByUser('users/abc/receipts/x.jpg', 'abc') -> true
 */
export function isPathOwnedByUser(storagePath: string, uid: string): boolean {
  if (typeof storagePath !== "string" || typeof uid !== "string" || uid.length === 0) {
    return false;
  }
  return storagePath.startsWith(`users/${uid}/`);
}

/**
 * Görüntü veya PDF için Claude'a gönderilecek içerik bloğunu üretir.
 * Desteklenmeyen bir MIME tipi verilirse `invalid-argument` HttpsError fırlatır.
 */
export function buildContentBlock(
  mimeType: string,
  base64Data: string
): Anthropic.Messages.ImageBlockParam | Anthropic.Messages.DocumentBlockParam {
  if ((SUPPORTED_IMAGE_MIME_TYPES as readonly string[]).includes(mimeType)) {
    return {
      type: "image",
      source: {
        type: "base64",
        media_type: mimeType as SupportedImageMimeType,
        data: base64Data,
      },
    };
  }
  if (mimeType === PDF_MIME_TYPE) {
    return {
      type: "document",
      source: { type: "base64", media_type: PDF_MIME_TYPE, data: base64Data },
    };
  }
  throw new HttpsError(
    "invalid-argument",
    `Desteklenmeyen dosya türü: ${mimeType}`
  );
}
