/**
 * Garanti bildirimi zamanlama mantığı — saf fonksiyonlar (Firestore/FCM
 * çağrısı içermez), böylece emülatörsüz test edilebilir.
 */

/** Garanti bitimine kaç gün kala bildirim planlanacağı. */
export const WARRANTY_NOTIFICATION_DAYS = [60, 30, 7] as const;
export type WarrantyNotificationDay = (typeof WARRANTY_NOTIFICATION_DAYS)[number];
export type WarrantyNotificationType = `warranty_${WarrantyNotificationDay}`;

/** Ürün dokümanındaki `notificationPrefs` alanının şekli. Eksik anahtar = açık. */
export interface NotificationPrefs {
  d60?: boolean;
  d30?: boolean;
  d7?: boolean;
}

export interface PlannedNotification {
  type: WarrantyNotificationType;
  days: WarrantyNotificationDay;
  scheduledFor: Date;
}

function isEnabled(prefs: NotificationPrefs | undefined, days: WarrantyNotificationDay): boolean {
  if (!prefs) return true;
  const key = `d${days}` as keyof NotificationPrefs;
  return prefs[key] !== false;
}

/**
 * [warrantyEndDate]'e göre 60/30/7 gün kala bildirim tarihlerini hesaplar.
 * - `notificationPrefs` ile kapatılmış tipler listeye girmez.
 * - `now`da veya geçmişte kalan (GELECEKTE olmayan) tarihler elenir — sunucu
 *   trigger'ı yalnız gelecekteki bildirimleri planlamalı.
 */
export function computeScheduledNotifications(
  warrantyEndDate: Date,
  now: Date,
  prefs?: NotificationPrefs
): PlannedNotification[] {
  const oneDayMs = 24 * 60 * 60 * 1000;

  return WARRANTY_NOTIFICATION_DAYS.filter((days) => isEnabled(prefs, days))
    .map((days) => ({
      type: `warranty_${days}` as WarrantyNotificationType,
      days,
      scheduledFor: new Date(warrantyEndDate.getTime() - days * oneDayMs),
    }))
    .filter((n) => n.scheduledFor.getTime() > now.getTime());
}
