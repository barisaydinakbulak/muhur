/**
 * Zamanlanmış görev: her gün 09:00 (Europe/Istanbul) vadesi gelen garanti
 * bildirimlerini FCM ile gönderir.
 */
import { onSchedule } from "firebase-functions/v2/scheduler";
import { getFirestore, Timestamp, FieldValue } from "firebase-admin/firestore";
import { getMessaging } from "firebase-admin/messaging";
import { logger } from "firebase-functions/v2";

import { daysFromNotificationType, notificationContentFor } from "./notificationContent";

const REGION = "europe-west1";
const UID_FROM_PATH = /^users\/([^/]+)\/notifications\//;

export const sendDueNotifications = onSchedule(
  {
    schedule: "0 9 * * *",
    timeZone: "Europe/Istanbul",
    region: REGION,
  },
  async () => {
    const db = getFirestore();
    const messaging = getMessaging();
    const now = Timestamp.now();

    const due = await db
      .collectionGroup("notifications")
      .where("status", "==", "scheduled")
      .where("scheduledFor", "<=", now)
      .get();

    if (due.empty) return;

    // Kullanıcı başına fcmTokens'ı önbelleğe al — aynı kullanıcının aynı
    // günde birden çok vadesi gelen bildirimi olabilir.
    const tokenCache = new Map<string, string[]>();

    for (const doc of due.docs) {
      const uid = doc.ref.path.match(UID_FROM_PATH)?.[1];
      if (!uid) {
        logger.warn("sendDueNotifications: uid çözülemedi", { path: doc.ref.path });
        continue;
      }

      const data = doc.data() as {
        productName?: string;
        type?: string;
        productId?: string;
      };

      let tokens = tokenCache.get(uid);
      if (tokens === undefined) {
        const userSnap = await db.collection("users").doc(uid).get();
        tokens = (userSnap.data()?.fcmTokens as string[] | undefined) ?? [];
        tokenCache.set(uid, tokens);
      }

      if (tokens.length === 0) {
        await doc.ref.update({ status: "skipped_no_token" });
        continue;
      }

      const days = daysFromNotificationType(data.type) ?? 0;
      const { title, body } = notificationContentFor(data.productName ?? "", days);

      const results = await Promise.allSettled(
        tokens.map((token) =>
          messaging.send({
            token,
            notification: { title, body },
            data: { productId: data.productId ?? "" },
          })
        )
      );

      const staleTokens: string[] = [];
      results.forEach((result, i) => {
        if (result.status === "rejected") {
          const code = (result.reason as { code?: string } | undefined)?.code;
          if (code === "messaging/registration-token-not-registered") {
            staleTokens.push(tokens![i]);
          } else {
            logger.error("sendDueNotifications: FCM gönderim hatası", {
              uid,
              code,
              message: (result.reason as Error)?.message,
            });
          }
        }
      });

      if (staleTokens.length > 0) {
        await db.collection("users").doc(uid).update({
          fcmTokens: FieldValue.arrayRemove(...staleTokens),
        });
        tokenCache.set(
          uid,
          tokens.filter((t) => !staleTokens.includes(t))
        );
      }

      await doc.ref.update({ status: "sent", sentAt: Timestamp.now() });
    }
  }
);
