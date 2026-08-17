/**
 * Firestore trigger: bir ürün oluşturulunca/güncellenince/silinince garanti
 * bildirimlerini (60/30/7 gün) yeniden planlar.
 *
 * Not: Görev tanımı "warranty.endDate" alanından bahsediyordu; gerçek ürün
 * şemasında (lib/models/product.dart) böyle iç içe bir alan yok — bitiş tarihi
 * `purchaseDate` + `warrantyMonths`ten türetiliyor (bkz. Product.warrantyEndDate).
 * Bu trigger aynı türetmeyi kullanır (dateMath.ts, Dart mantığıyla birebir).
 */
import { onDocumentWritten } from "firebase-functions/v2/firestore";
import { getFirestore, Timestamp } from "firebase-admin/firestore";
import { logger } from "firebase-functions/v2";

import { warrantyEndDate } from "./dateMath";
import {
  NotificationPrefs,
  computeScheduledNotifications,
} from "./notifications";
import {
  computeScheduledMaintenanceNotifications,
  isMaintenanceEnabled,
  nextMaintenanceDate,
} from "./maintenanceNotifications";

const REGION = "europe-west1";

interface ProductDocData {
  purchaseDate?: unknown;
  warrantyMonths?: unknown;
  name?: unknown;
  notificationPrefs?: unknown;
  // Periyodik bakım (opsiyonel) — YENİ alanlar, garanti alanlarının hiçbirini
  // değiştirmez. Eski ürün kayıtlarında bu iki alan hiç yoktur (`undefined`).
  maintenanceIntervalMonths?: unknown;
  lastMaintenanceAt?: unknown;
}

export const onProductWritten = onDocumentWritten(
  { document: "users/{uid}/products/{productId}", region: REGION },
  async (event) => {
    const { uid, productId } = event.params;
    const db = getFirestore();
    const notificationsRef = db.collection(`users/${uid}/notifications`);

    // Bu ürüne ait, henüz gönderilmemiş bildirimleri sil — gönderilmişler
    // (status "sent"/"skipped_no_token") çöp birikmesin diye DEĞİL, geçmiş
    // kaydı olarak kalır.
    const existingScheduled = await notificationsRef
      .where("productId", "==", productId)
      .where("status", "==", "scheduled")
      .get();

    const batch = db.batch();
    existingScheduled.forEach((doc) => batch.delete(doc.ref));

    const after = event.data?.after;
    if (after?.exists) {
      const data = after.data() as ProductDocData;
      const purchaseDateRaw = data.purchaseDate;
      const warrantyMonths = data.warrantyMonths;
      const productName = typeof data.name === "string" ? data.name : "";
      const prefs = data.notificationPrefs as NotificationPrefs | undefined;

      if (typeof purchaseDateRaw === "string" && typeof warrantyMonths === "number") {
        const purchaseDate = new Date(purchaseDateRaw);
        if (!Number.isNaN(purchaseDate.getTime())) {
          const endDate = warrantyEndDate(purchaseDate, warrantyMonths);
          const planned = computeScheduledNotifications(endDate, new Date(), prefs);

          for (const notification of planned) {
            const ref = notificationsRef.doc();
            batch.set(ref, {
              productId,
              type: notification.type,
              scheduledFor: Timestamp.fromDate(notification.scheduledFor),
              status: "scheduled",
              productName,
              createdAt: Timestamp.now(),
            });
          }
        } else {
          logger.warn("onProductWritten: geçersiz purchaseDate, bildirim planlanmadı", {
            uid,
            productId,
          });
        }
      }

      // YENİ: periyodik bakım bildirimleri — yukarıdaki garanti bloğuna hiç
      // dokunmadan, tamamen bağımsız ikinci bir if. Bakım kapalıysa
      // (isMaintenanceEnabled false) hiçbir şey üretilmez.
      const maintenanceIntervalMonths = data.maintenanceIntervalMonths;
      if (
        typeof purchaseDateRaw === "string" &&
        isMaintenanceEnabled(maintenanceIntervalMonths)
      ) {
        const purchaseDateForMaintenance = new Date(purchaseDateRaw);
        if (!Number.isNaN(purchaseDateForMaintenance.getTime())) {
          const lastMaintenanceAtRaw = data.lastMaintenanceAt;
          const lastMaintenanceAtParsed =
            typeof lastMaintenanceAtRaw === "string" ? new Date(lastMaintenanceAtRaw) : null;
          const lastMaintenanceAt =
            lastMaintenanceAtParsed && !Number.isNaN(lastMaintenanceAtParsed.getTime())
              ? lastMaintenanceAtParsed
              : null;

          const dueDate = nextMaintenanceDate(
            purchaseDateForMaintenance,
            maintenanceIntervalMonths,
            lastMaintenanceAt
          );
          const plannedMaintenance = computeScheduledMaintenanceNotifications(
            dueDate,
            new Date()
          );

          for (const notification of plannedMaintenance) {
            const ref = notificationsRef.doc();
            batch.set(ref, {
              productId,
              type: notification.type,
              scheduledFor: Timestamp.fromDate(notification.scheduledFor),
              status: "scheduled",
              productName,
              createdAt: Timestamp.now(),
            });
          }
        }
      }
    }

    await batch.commit();
  }
);
