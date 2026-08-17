/**
 * Periyodik bakım bildirimi zamanlama mantığı — saf fonksiyonlar (Firestore/FCM
 * çağrısı içermez). notifications.ts'teki garanti bildirimi deseniyle AYNI
 * şekle sahiptir ama AYRI bir modüldür: garanti bildirim kodunun (notifications.ts,
 * dateMath.ts'teki warrantyEndDate) tek satırına bile dokunmadan eklendi.
 *
 * Kombi bakımı, araç muayenesi gibi TEKRARLAYAN hatırlatmalar için; ürünün
 * warrantyMonths/warrantyEndDate alanlarından tamamen bağımsızdır.
 */
import { addMonthsClamped } from "./dateMath";

/** Bakım tarihine kaç gün kala bildirim planlanacağı: 7 gün önce + tarihinde. */
export const MAINTENANCE_NOTIFICATION_DAYS = [7, 0] as const;
export type MaintenanceNotificationDay = (typeof MAINTENANCE_NOTIFICATION_DAYS)[number];
export type MaintenanceNotificationType = `maintenance_${MaintenanceNotificationDay}`;

export interface PlannedMaintenanceNotification {
  type: MaintenanceNotificationType;
  days: MaintenanceNotificationDay;
  scheduledFor: Date;
}

/**
 * Bir ürünün periyodik bakım bildirimi alıp almayacağını belirler — yalnız
 * `maintenanceIntervalMonths` pozitif bir sayıysa bakım AÇIK kabul edilir.
 * `null`/`undefined`/geçersiz (0 veya negatif) değerlerde bakım KAPALI —
 * hiçbir bildirim planlanmaz. `onProductWritten` trigger'ındaki fiili karar
 * noktası budur (bkz. productNotifications.ts) — burada saf fonksiyon olarak
 * ayrıştırıldı ki emülatörsüz test edilebilsin.
 */
export function isMaintenanceEnabled(
  maintenanceIntervalMonths: unknown
): maintenanceIntervalMonths is number {
  return (
    typeof maintenanceIntervalMonths === "number" &&
    Number.isFinite(maintenanceIntervalMonths) &&
    maintenanceIntervalMonths > 0
  );
}

/**
 * Bir sonraki periyodik bakım tarihini hesaplar. Taban tarih: son bakım
 * yapıldıysa [lastMaintenanceAt]'ten, hiç yapılmadıysa [purchaseDate]'ten
 * başlar — Dart tarafındaki `Product.nextMaintenanceDate`
 * (lib/models/product.dart) ile birebir aynı kural.
 */
export function nextMaintenanceDate(
  purchaseDate: Date,
  maintenanceIntervalMonths: number,
  lastMaintenanceAt: Date | null
): Date {
  return addMonthsClamped(lastMaintenanceAt ?? purchaseDate, maintenanceIntervalMonths);
}

/**
 * [dueDate]'e göre 7 gün kala ve bakım tarihinde (0 gün kala) bildirim
 * tarihlerini hesaplar.
 * - Yalnız gelecekteki (`now`dan sonraki) tarihler döner — garanti
 *   bildirimindeki ("computeScheduledNotifications") aynı kural: `now`da veya
 *   geçmişte kalan eşikler elenir.
 * - Bu filtre aynı zamanda TEKRARI önler: `onProductWritten` her ürün
 *   yazımında "scheduled" durumundaki bildirimleri silip yeniden hesaplar;
 *   bakım tarihi geçmişte kaldıysa (7/0 gün eşiklerinin ikisi de artık
 *   geçmişte) burada hiçbir şey üretilmez, yani daha önce gönderilmiş
 *   ("sent" durumuna geçmiş) bir bildirim ASLA yeniden planlanmaz.
 */
export function computeScheduledMaintenanceNotifications(
  dueDate: Date,
  now: Date
): PlannedMaintenanceNotification[] {
  const oneDayMs = 24 * 60 * 60 * 1000;

  return MAINTENANCE_NOTIFICATION_DAYS.map((days) => ({
    type: `maintenance_${days}` as MaintenanceNotificationType,
    days,
    scheduledFor: new Date(dueDate.getTime() - days * oneDayMs),
  })).filter((n) => n.scheduledFor.getTime() > now.getTime());
}
