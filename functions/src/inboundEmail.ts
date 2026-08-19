/**
 * HTTP webhook: Mailgun inbound e-postasını (multipart/form-data) alır,
 * ingest token'ından kullanıcıyı bulur, ilk uygun eki `parseCore` ile
 * ayrıştırır ve `users/{uid}/inbox/{id}` dokümanına yazar.
 *
 * SAĞLAYICI HENÜZ BAĞLI DEĞİL: `MAILGUN_SIGNING_KEY` ortam değişkeni tanımlı
 * olmadığı sürece bu fonksiyon 503 döner ve hiçbir işlem yapmaz ("uyku
 * modu"). Kasıtlı olarak `secrets: [...]`'e eklenmedi — Secret Manager'da
 * henüz var olmayan bir secret'a bağımlılık `firebase deploy`'u
 * BAŞARISIZ kılar. Sağlayıcı bağlanınca:
 *   1. `firebase functions:secrets:set MAILGUN_SIGNING_KEY`
 *   2. Aşağıdaki onRequest config'ine `secrets: [mailgunSigningKeySecret]` ekle
 *   3. `INGEST_DOMAIN` parametresini gerçek domainle deploy et
 *      (`--set-params INGEST_DOMAIN=...` ya da `.env`)
 */
import Anthropic from "@anthropic-ai/sdk";
import busboy from "busboy";
import { FieldValue, Timestamp, getFirestore } from "firebase-admin/firestore";
import { getMessaging } from "firebase-admin/messaging";
import { getStorage } from "firebase-admin/storage";
import { logger } from "firebase-functions/v2";
import { defineSecret } from "firebase-functions/params";
import { Request, onRequest } from "firebase-functions/v2/https";

import { PDF_MIME_TYPE, buildContentBlock } from "./receiptHelpers";
import { anthropicApiKey } from "./parseReceipt";
import {
  ParseCoreError,
  parseReceiptTextWithModel,
  parseReceiptWithModel,
} from "./parseCore";
import { ParseReceiptResponse } from "./schema";
import {
  DAILY_EMAIL_LIMIT,
  canIngestNewProduct,
  extractIngestToken,
  isUnderDailyLimit,
  pickSupportedAttachment,
  verifyMailgunSignature,
} from "./inboundEmailCore";
import { extractEmailBodyText } from "./emailBodyText";
import { extractInvoiceCandidateUrls, fetchPdfFromCandidateUrls } from "./linkFetch";

const REGION = "europe-west1";
const MAILGUN_SIGNING_KEY_ENV = "MAILGUN_SIGNING_KEY";

/**
 * Şimdilik hiçbir fonksiyonun `secrets` dizisine EKLENMİYOR (yukarıdaki not).
 * Sağlayıcı bağlanınca inboundEmail'e bağlanacak.
 */
export const mailgunSigningKeySecret = defineSecret(MAILGUN_SIGNING_KEY_ENV);

interface ParsedAttachment {
  filename: string;
  contentType: string;
  buffer: Buffer;
}

interface ParsedMultipart {
  fields: Record<string, string>;
  attachments: ParsedAttachment[];
}

function parseMultipart(req: Request): Promise<ParsedMultipart> {
  return new Promise((resolve, reject) => {
    const fields: Record<string, string> = {};
    const attachments: ParsedAttachment[] = [];

    const bb = busboy({ headers: req.headers });

    bb.on("field", (name, value) => {
      fields[name] = value;
    });

    bb.on("file", (_name, file, info) => {
      const chunks: Buffer[] = [];
      file.on("data", (chunk: Buffer) => chunks.push(chunk));
      file.on("end", () => {
        attachments.push({
          filename: info.filename,
          contentType: info.mimeType,
          buffer: Buffer.concat(chunks),
        });
      });
    });

    bb.on("error", (error) => reject(error));
    bb.on("close", () => resolve({ fields, attachments }));

    bb.end(req.rawBody);
  });
}

/**
 * Ek yoksa denenen A adımı: gövdedeki bağlantılardan güvenli biçimde
 * (SSRF korumalı) PDF indirmeyi dener. Bulunamazsa/hata olursa `null` —
 * çağıran B adımına (gövdeden ayrıştırma) geçer.
 */
async function tryFindLinkedPdf(
  bodyHtml: string | undefined,
  bodyPlain: string | undefined,
  uid: string
): Promise<Buffer | null> {
  const candidates = extractInvoiceCandidateUrls(bodyHtml, bodyPlain);
  if (candidates.length === 0) return null;
  try {
    const buffer = await fetchPdfFromCandidateUrls(candidates);
    if (buffer) {
      logger.info(`inboundEmail: baglantidan PDF bulundu uid=${uid} aday_sayisi=${candidates.length}`);
    }
    return buffer;
  } catch (error) {
    logger.error("inboundEmail: bağlantı takibi hatası", {
      uid,
      message: (error as Error)?.message,
    });
    return null;
  }
}

/**
 * Ek de bağlantı da yoksa denenen B adımı: e-posta gövde metninden satın
 * alma bilgisi çıkarmayı dener. Model `not_a_receipt` döndürürse ya da
 * anlamlı bir alan (ürün adı/tutar) yoksa `null` — çağıran mevcut
 * "failed_no_attachment" davranışına düşer.
 */
async function tryParseBodyAsDraft(
  client: Anthropic,
  bodyText: string,
  uid: string
): Promise<ParseReceiptResponse | null> {
  try {
    const result = await parseReceiptTextWithModel(client, bodyText, {
      uid,
      source: "email_body",
    });
    const hasName = Boolean(result.product?.name && result.product.name.trim().length > 0);
    const hasAmount = result.total_amount != null;
    if (result.document_type === "not_a_receipt" || (!hasName && !hasAmount)) {
      return null;
    }
    return result;
  } catch (error) {
    logger.error("inboundEmail: gövde ayrıştırma hatası", {
      uid,
      kind: error instanceof ParseCoreError ? error.kind : "unknown",
      message: (error as Error)?.message,
    });
    return null;
  }
}

export const inboundEmail = onRequest(
  {
    region: REGION,
    secrets: [anthropicApiKey, mailgunSigningKeySecret],
    memory: "512MiB",
    timeoutSeconds: 120,
  },
  async (req, res) => {
    const signingKey = process.env[MAILGUN_SIGNING_KEY_ENV];
    if (!signingKey) {
      res.status(503).json({ error: "not configured" });
      return;
    }

    if (req.method !== "POST") {
      res.status(405).send("Method Not Allowed");
      return;
    }

    let parsed: ParsedMultipart;
    try {
      parsed = await parseMultipart(req);
    } catch (error) {
      logger.error("inboundEmail: multipart ayrıştırma hatası", {
        message: (error as Error)?.message,
      });
      res.status(400).json({ error: "invalid multipart body" });
      return;
    }

    const { fields, attachments } = parsed;
    const signatureValid = verifyMailgunSignature({
      timestamp: fields.timestamp,
      token: fields.token,
      signature: fields.signature,
      signingKey,
    });
    if (!signatureValid) {
      logger.warn("inboundEmail: geçersiz imza — reddedildi");
      res.status(401).json({ error: "invalid signature" });
      return;
    }

    logger.info(`inboundEmail: kabul edildi recipient=${fields.recipient ?? "?"} ek_sayisi=${attachments.length}`);
    // Gönderen adresine ASLA güvenilmez — kullanıcı yalnız `recipient`teki
    // token ile bulunur.
    const token = extractIngestToken(fields.recipient);
    if (!token) {
      logger.warn("inboundEmail: recipient'tan token çıkarılamadı", {
        recipient: fields.recipient,
      });
      // 200: Mailgun'a "aldım" de, tekrar denemesin — eşleşmeyen adrese
      // yeniden deneme faydasız.
      res.status(200).json({ status: "ignored" });
      return;
    }

    const db = getFirestore();
    const usersQuery = await db
      .collection("users")
      .where("emailIngest.token", "==", token)
      .limit(1)
      .get();

    if (usersQuery.empty) {
      logger.warn("inboundEmail: token eşleşen kullanıcı yok");
      res.status(200).json({ status: "ignored" });
      return;
    }

    const userDoc = usersQuery.docs[0];
    const uid = userDoc.id;
    logger.info(`inboundEmail: kullanici eslesti uid=${uid} token=${token}`);

    // Günlük kullanıcı başına basit sayaç dokümanı (users/{uid}/emailIngestCounters/{YYYY-MM-DD}).
    const today = new Date().toISOString().slice(0, 10);
    const counterRef = db
      .collection("users")
      .doc(uid)
      .collection("emailIngestCounters")
      .doc(today);
    const counterSnap = await counterRef.get();
    const currentCount = (counterSnap.data()?.count as number | undefined) ?? 0;
    if (!isUnderDailyLimit(currentCount, DAILY_EMAIL_LIMIT)) {
      logger.warn("inboundEmail: günlük limit aşıldı", { uid });
      res.status(200).json({ status: "limit_exceeded" });
      return;
    }
    await counterRef.set(
      { count: FieldValue.increment(1), updatedAt: Timestamp.now() },
      { merge: true }
    );

    // Ücretsiz katman ürün limiti — istemcideki tarama kapısının sunucu eşi
    // (TEK ortak havuz: tarama + e-posta aynı aktif ürün sayısına sayılır).
    // `isProActive` yalnız `revenueCatWebhook` (Admin SDK) yazar; istemci
    // yazamaz (firestore.rules). Kapı, günlük sayaç artımından SONRA durur —
    // önce dursaydı limiti dolu kullanıcıya spam gönderen biri günlük 20
    // tavanını aşıp sınırsız inbox kaydı + push ürettirebilirdi.
    const isProActive = userDoc.data()?.isProActive === true;
    if (!isProActive) {
      const activeCountSnap = await db
        .collection("users")
        .doc(uid)
        .collection("products")
        .where("status", "==", "active")
        .count()
        .get();
      const activeProductCount = activeCountSnap.data().count;
      if (!canIngestNewProduct(false, activeProductCount)) {
        logger.warn("inboundEmail: ücretsiz ürün limiti dolu — işlenmedi", {
          uid,
          activeProductCount,
        });
        // Sessizce kaybolmasın: inbox'a görünür kayıt + bilgi push'u.
        // (İstemcinin "işlenemeyenler" sorgusuna `failed_limit_reached`
        // eklenmeli — lib/ bu oturumun kapsamı dışında, rapora not edildi.)
        const limitInboxRef = db
          .collection("users")
          .doc(uid)
          .collection("inbox")
          .doc();
        await limitInboxRef.set({
          status: "failed_limit_reached",
          receivedAt: Timestamp.now(),
        });
        const limitTokens =
          (userDoc.data()?.fcmTokens as string[] | undefined) ?? [];
        if (limitTokens.length > 0) {
          const messaging = getMessaging();
          await Promise.allSettled(
            limitTokens.map((fcmToken) =>
              messaging.send({
                token: fcmToken,
                notification: {
                  title: "Mühür",
                  body: "Kasan ücretsiz sınırına ulaştı — e-postayla gelen fatura eklenmedi. Sınırsız kasa için Mühür Pro'ya geçebilirsin.",
                },
              })
            )
          );
        }
        res.status(200).json({ status: "limit_reached" });
        return;
      }
    }

    const inboxRef = db.collection("users").doc(uid).collection("inbox").doc();
    let attachment = pickSupportedAttachment(attachments);
    logger.info(`inboundEmail: secilen ek=${attachment ? attachment.filename + " (" + attachment.contentType + ")" : "YOK"}`);

    const client = new Anthropic({ apiKey: anthropicApiKey.value().trim() });

    if (!attachment) {
      // A) Ek yok — gövdedeki bağlantılardan PDF bulmayı dene (SSRF korumalı).
      const linkedPdf = await tryFindLinkedPdf(
        fields["body-html"],
        fields["body-plain"],
        uid
      );
      if (linkedPdf) {
        attachment = {
          filename: `email-link-${inboxRef.id}.pdf`,
          contentType: PDF_MIME_TYPE,
          buffer: linkedPdf,
        };
        // Aşağıdaki normal ek akışına (Storage + parseCore) düşer.
      }
    }

    if (!attachment) {
      // B) Bağlantıdan da PDF çıkmadı — gövde metninden ayrıştırmayı dene.
      const bodyText = extractEmailBodyText(
        fields["body-html"],
        fields["body-plain"]
      );
      const draft = bodyText
        ? await tryParseBodyAsDraft(client, bodyText, uid)
        : null;

      if (draft) {
        await inboxRef.set({
          parsed: draft,
          documentMissing: true,
          status: "pending_review",
          receivedAt: Timestamp.now(),
        });
        const draftTokens =
          (userDoc.data()?.fcmTokens as string[] | undefined) ?? [];
        if (draftTokens.length > 0) {
          const messaging = getMessaging();
          await Promise.allSettled(
            draftTokens.map((fcmToken) =>
              messaging.send({
                token: fcmToken,
                notification: {
                  title: "Mühür",
                  body: "Faturan e-postadan çıkarıldı — onayla (belgeyi sonra ekleyebilirsin)",
                },
                data: { inboxId: inboxRef.id },
              })
            )
          );
        }
        logger.info(`inboundEmail: govdeden taslak cikarildi inbox=${inboxRef.id} uid=${uid}`);
        res.status(200).json({ status: "ok_no_document" });
        return;
      }

      // C) Hiçbiri işe yaramadı — mevcut davranış: kayıt düş + push.
      await inboxRef.set({
        status: "failed_no_attachment",
        receivedAt: Timestamp.now(),
      });
      const noAttachTokens =
        (userDoc.data()?.fcmTokens as string[] | undefined) ?? [];
      if (noAttachTokens.length > 0) {
        const messaging = getMessaging();
        await Promise.allSettled(
          noAttachTokens.map((fcmToken) =>
            messaging.send({
              token: fcmToken,
              notification: {
                title: "Mühür",
                body: "E-postan geldi ama içinde fatura bulamadık — PDF'i ek olarak gönderir misin?",
              },
            })
          )
        );
      }
      res.status(200).json({ status: "no_attachment" });
      return;
    }

    const storagePath = `users/${uid}/receipts/email-${inboxRef.id}`;

    try {
      const bucket = getStorage().bucket();
      await bucket
        .file(storagePath)
        .save(attachment.buffer, { contentType: attachment.contentType });

      const contentBlock = buildContentBlock(
        attachment.contentType,
        attachment.buffer.toString("base64")
      );
      const result = await parseReceiptWithModel(client, contentBlock, {
        uid,
        source: "email",
      });

      await inboxRef.set({
        parsed: result,
        receiptStoragePath: storagePath,
        mimeType: attachment.contentType,
        status: "pending_review",
        receivedAt: Timestamp.now(),
      });

      const tokens = (userDoc.data()?.fcmTokens as string[] | undefined) ?? [];
      if (tokens.length > 0) {
        const messaging = getMessaging();
        const results = await Promise.allSettled(
          tokens.map((fcmToken) =>
            messaging.send({
              token: fcmToken,
              notification: {
                title: "Mühür",
                body: "Faturan e-postayla geldi — onaylamayı unutma",
              },
              data: { inboxId: inboxRef.id },
            })
          )
        );
        results.forEach((r) => {
          if (r.status === "rejected") {
            logger.error("inboundEmail: FCM gönderim hatası", {
              uid,
              message: (r.reason as Error)?.message,
            });
          }
        });
      }

      logger.info(`inboundEmail: TAMAM inbox=${inboxRef.id} uid=${uid} fcm_token_sayisi=${tokens.length}`);
      res.status(200).json({ status: "ok" });
    } catch (error) {
      logger.error("inboundEmail: ayrıştırma/kayıt hatası", {
        uid,
        kind: error instanceof ParseCoreError ? error.kind : "unknown",
        message: (error as Error)?.message,
      });
      await inboxRef.set({
        status: "failed_parse",
        receiptStoragePath: storagePath,
        mimeType: attachment.contentType,
        receivedAt: Timestamp.now(),
      });
      // 200: içerik alındı, kullanıcı tarafında "okunamadı" olarak görünür —
      // Mailgun'ın aynı e-postayı tekrar tekrar denemesine gerek yok.
      res.status(200).json({ status: "failed_parse" });
    }
  }
);
