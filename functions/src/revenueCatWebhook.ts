/**
 * HTTP webhook: RevenueCat abonelik eventlerini alır ve `users/{uid}`
 * dokümanına `isProActive` yazar — sunucu tarafının Pro'yu bilmesinin TEK
 * kaynağı. `inboundEmail` ücretsiz ürün limitini bu alana bakarak uygular.
 *
 * Güvenlik modeli:
 * - İstek, RevenueCat panelinde girilen "Authorization header value" ile
 *   doğrulanır (zamanlama-sızdırmaz karşılaştırma). Doğrulanmamış istek
 *   `isProActive`'e ASLA dokunamaz (401).
 * - `isProActive` ve eşlik eden alanlar firestore.rules'ta istemciye
 *   KAPALIDIR — yalnız bu fonksiyon (Admin SDK) yazar.
 * - uid yalnız RevenueCat kimliğinden türetilir; RC anonim kimlikleri
 *   (`$RCAnonymousID:...`) yok sayılır — `Purchases.logIn(firebaseUid)`
 *   yalnız Google'a bağlı kullanıcıda çağrıldığı için buraya düşen kimlik
 *   Firebase uid'idir (bkz. lib/services/revenuecat_service.dart).
 * - Eventler sırasız gelebilir: `event_timestamp_ms` saklanır, eski event
 *   yenisini ezemez (transaction içinde karşılaştırılır).
 *
 * Kurulum (dış hesap adımı — RevenueCat paneli):
 *   Projects → Mühür → Integrations → Webhooks → Add webhook:
 *   URL: https://europe-west1-muhur-kasa.cloudfunctions.net/revenueCatWebhook
 *   Authorization header value: REVENUECAT_WEBHOOK_SECRET secret'ının değeri
 *   (~/anahtarlar/muhur-revenuecat-webhook-secret.txt).
 */
import { Timestamp, getFirestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions/v2";
import { defineSecret } from "firebase-functions/params";
import { onRequest } from "firebase-functions/v2/https";

import {
  decideProStatus,
  resolveFirebaseUid,
  shouldApplyEvent,
  verifyRevenueCatAuthHeader,
} from "./revenueCatWebhookCore";

const REGION = "europe-west1";
const SECRET_ENV = "REVENUECAT_WEBHOOK_SECRET";

export const revenueCatWebhookSecret = defineSecret(SECRET_ENV);

export const revenueCatWebhook = onRequest(
  {
    region: REGION,
    secrets: [revenueCatWebhookSecret],
    memory: "256MiB",
    timeoutSeconds: 30,
  },
  async (req, res) => {
    const secret = process.env[SECRET_ENV];
    if (!secret) {
      // Uyku modu — secret tanımlı değilse hiçbir işlem yapılmaz.
      res.status(503).json({ error: "not configured" });
      return;
    }

    if (req.method !== "POST") {
      res.status(405).send("Method Not Allowed");
      return;
    }

    if (!verifyRevenueCatAuthHeader(req.headers.authorization, secret)) {
      logger.warn("revenueCatWebhook: geçersiz Authorization — reddedildi");
      res.status(401).json({ error: "unauthorized" });
      return;
    }

    // onRequest, application/json gövdesini req.body'ye ayrıştırır.
    const body = req.body as { event?: unknown } | undefined;
    const event = body?.event as
      | {
          type?: unknown;
          app_user_id?: unknown;
          original_app_user_id?: unknown;
          aliases?: unknown;
          entitlement_ids?: unknown;
          event_timestamp_ms?: unknown;
          expiration_at_ms?: unknown;
        }
      | undefined;
    if (!event || typeof event !== "object") {
      res.status(400).json({ error: "invalid payload" });
      return;
    }

    const eventType = typeof event.type === "string" ? event.type : undefined;
    const decision = decideProStatus({
      eventType,
      entitlementIds: Array.isArray(event.entitlement_ids)
        ? (event.entitlement_ids as string[])
        : null,
      expirationAtMs:
        typeof event.expiration_at_ms === "number"
          ? event.expiration_at_ms
          : null,
      nowMs: Date.now(),
    });
    if (decision === null) {
      logger.info(`revenueCatWebhook: nötr event, değişiklik yok tip=${eventType ?? "?"}`);
      res.status(200).json({ status: "ignored" });
      return;
    }

    const aliasList = Array.isArray(event.aliases)
      ? (event.aliases as (string | null | undefined)[])
      : [];
    const uid = resolveFirebaseUid([
      typeof event.app_user_id === "string" ? event.app_user_id : null,
      typeof event.original_app_user_id === "string"
        ? event.original_app_user_id
        : null,
      ...aliasList,
    ]);
    if (!uid) {
      // Yalnız RC anonim kimliği var — Google'a bağlanmamış kullanıcı.
      // İstemci iş kuralı da misafiri Pro saymaz; event güvenle yok sayılır.
      logger.warn(`revenueCatWebhook: firebase uid çözülemedi tip=${eventType}`);
      res.status(200).json({ status: "ignored" });
      return;
    }

    const eventTs =
      typeof event.event_timestamp_ms === "number"
        ? event.event_timestamp_ms
        : 0;

    const db = getFirestore();
    const userRef = db.collection("users").doc(uid);
    const applied = await db.runTransaction(async (tx) => {
      const snap = await tx.get(userRef);
      const lastApplied = snap.data()?.proStatusUpdatedAtMs as
        | number
        | undefined;
      if (!shouldApplyEvent(eventTs, lastApplied)) return false;
      tx.set(
        userRef,
        {
          isProActive: decision,
          proStatusUpdatedAtMs: eventTs,
          proStatusSource: "revenuecat_webhook",
          proStatusWrittenAt: Timestamp.now(),
        },
        { merge: true }
      );
      return true;
    });

    logger.info(
      `revenueCatWebhook: uid=${uid} tip=${eventType} isProActive=${decision} uygulandi=${applied}`
    );
    res.status(200).json({ status: applied ? "ok" : "stale_event_ignored" });
  }
);
