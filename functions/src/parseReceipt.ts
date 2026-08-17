import Anthropic from "@anthropic-ai/sdk";
import {
  FieldValue,
  Timestamp,
  getFirestore,
} from "firebase-admin/firestore";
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
  DAILY_PARSE_LIMIT,
  ParseCoreError,
  isUnderDailyParseLimit,
  parseReceiptWithModel,
} from "./parseCore";
import { ParseReceiptResponse } from "./schema";

export const anthropicApiKey = defineSecret("ANTHROPIC_API_KEY");

const REGION = "europe-west1";

interface ParseReceiptRequestData {
  storagePath: string;
  mimeType: string;
}

/** [ParseCoreError]'ı callable'ın döneceği [HttpsError]'a çevirir. */
function toHttpsError(error: ParseCoreError): HttpsError {
  switch (error.kind) {
    case "credit":
    case "rate_limit":
      return new HttpsError("resource-exhausted", error.message);
    case "auth":
    case "api":
    case "empty_response":
    case "unparseable":
    case "unknown":
    default:
      return new HttpsError("internal", error.message);
  }
}

/**
 * Callable Cloud Function: `users/{uid}/` altındaki bir fatura/fiş görselini
 * veya PDF'ini Claude ile yapılandırılmış JSON'a ayrıştırır.
 *
 * Ayrıştırma mantığı (Haiku→Sonnet yükseltme) `parseCore.ts`'te — bu dosya
 * yalnız callable'a özgü giriş doğrulaması, Storage indirme ve hata
 * haritalamasından sorumlu.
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

    // Günlük kota (users/{uid}/parseCounters/{YYYY-MM-DD}). Kontrol ve artırma
    // TEK transaction'da — eşzamanlı gönderilen istekler sayaç güncellenmeden
    // okuma yapıp limiti birlikte aşamasın. Sayaç AI çağrısından ÖNCE artar:
    // maliyet tarafında fail-closed davranıyoruz. Storage indirmesinden de önce
    // gelir ki kotası dolmuş bir istemci boşuna bant genişliği harcamasın.
    // (thhPetition.ts / nearbyServices.ts ile AYNI desen.)
    const counterRef = getFirestore()
      .collection("users")
      .doc(request.auth.uid)
      .collection("parseCounters")
      .doc(new Date().toISOString().slice(0, 10));
    try {
      await getFirestore().runTransaction(async (tx) => {
        const snap = await tx.get(counterRef);
        const current = (snap.data()?.count as number | undefined) ?? 0;
        if (!isUnderDailyParseLimit(current)) {
          throw new HttpsError(
            "resource-exhausted",
            `Günde en fazla ${DAILY_PARSE_LIMIT} belge tarayabilirsin. Yarın tekrar deneyebilirsin.`
          );
        }
        tx.set(
          counterRef,
          { count: FieldValue.increment(1), updatedAt: Timestamp.now() },
          { merge: true }
        );
      });
    } catch (error) {
      if (error instanceof HttpsError) throw error;
      logger.error("parseReceipt: kota kontrolü başarısız", {
        uid: request.auth.uid,
        message: (error as Error)?.message,
      });
      throw new HttpsError("internal", "Belge işlenemedi.");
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
      return await parseReceiptWithModel(client, contentBlock, {
        uid: request.auth.uid,
      });
    } catch (error) {
      if (error instanceof ParseCoreError) throw toHttpsError(error);
      // Gerçek nedeni logla — istemciye anahtar/iç detay sızdırmadan ayır.
      logger.error("parseReceipt: beklenmeyen hata", {
        name: (error as Error)?.name,
        message: (error as Error)?.message,
      });
      throw new HttpsError("internal", "Fatura ayrıştırılamadı.");
    }
  }
);
