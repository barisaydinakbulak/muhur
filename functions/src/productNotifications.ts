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
  extractMaintenanceReminders,
  nextMaintenanceDate,
} from "./maintenanceNotifications";

const REGION = "europe-west1";

interface ProductDocData {
  purchaseDate?: unknown;
  warrantyMonths?: unknown;
  name?: unknown;
  notificationPrefs?: unknown;
  // Periyodik bakım (opsiyonel) — garanti alanlarının hiçbirini değiştirmez.
  // YENİ şema: `maintenanceReminders` (adlandırılmış hatırlatıcı dizisi).
  // ESKİ şema: tek `maintenanceIntervalMonths` + `lastMaintenanceAt` — geriye
  // dönük uyum extractMaintenanceReminders içinde (maintenanceNotifications.ts).
  maintenanceReminders?: unknown;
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

      // Periyodik bakım bildirimleri — yukarıdaki garanti bloğuna hiç
      // dokunmadan, tamamen bağımsız ikinci bir blok. HER adlandırılmış
      // hatırlatıcı için AYRI 7-gün-kala + gününde bildirimi planlanır;
      // hatırlatıcı yoksa (yeni dizi boş / eski alanlar kapalı) hiçbir şey
      // üretilmez. Sayı ve alan doğrulaması extractMaintenanceReminders
      // içinde sunucu tarafında yapılır — istemciye güvenilmez.
      const maintenanceReminders = extractMaintenanceReminders(data);
      if (typeof purchaseDateRaw === "string" && maintenanceReminders.length > 0) {
        const purchaseDateForMaintenance = new Date(purchaseDateRaw);
        if (!Number.isNaN(purchaseDateForMaintenance.getTime())) {
          for (const reminder of maintenanceReminders) {
            const dueDate = nextMaintenanceDate(
              purchaseDateForMaintenance,
              reminder.intervalMonths,
              reminder.lastDoneAt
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
                // Hatırlatıcı bilgisi: gönderim anında bildirim metnini
                // adlandırmak için (sendDueNotifications.ts). Boş ad = eski
                // adsız kayıt → genel bakım metni (davranış korunur).
                reminderId: reminder.id,
                reminderName: reminder.name,
                createdAt: Timestamp.now(),
              });
            }
          }
        }
      }
    }

    await batch.commit();
  }
);
