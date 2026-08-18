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

/** Ürün belgesinden okunmuş, doğrulanmış tek bir bakım hatırlatıcısı. */
export interface MaintenanceReminderData {
  id: string;
  /** Boş string = eski tek-aralıklı kayıttan taşınan adsız hatırlatıcı —
   * bildirim metni genel ("Periyodik bakım...") kalır, davranış korunur. */
  name: string;
  intervalMonths: number;
  lastDoneAt: Date | null;
}

/**
 * Bir üründen işlenecek hatırlatıcı sayısı üst sınırı — istemci arayüzü de
 * aynı sınırı uygular (lib/models/product.dart, maxMaintenanceReminders) ama
 * bu SUNUCU sınırı ona güvenmez: kurcalanmış bir istemci ürün belgesine
 * binlerce eleman yazsa bile trigger en fazla bu kadarını işler, bildirim
 * belgesi üretimi (ve batch boyutu/maliyet) sınırlı kalır.
 */
export const MAX_MAINTENANCE_REMINDERS = 10;

/** Aralık üst sınırı (ay) — 50 yıl. Üstü anlamsız/kurcalanmış veridir. */
const MAX_INTERVAL_MONTHS = 600;

/** Bildirim belgesine yazılacak ad uzunluğu sınırı (FCM yükü makul kalsın). */
const MAX_REMINDER_NAME_LENGTH = 80;

function parseDateOrNull(raw: unknown): Date | null {
  if (typeof raw !== "string") return null;
  const parsed = new Date(raw);
  return Number.isNaN(parsed.getTime()) ? null : parsed;
}

/**
 * Ürün belgesinden bakım hatırlatıcılarını çıkarır — GERİYE DÖNÜK UYUMLU,
 * Dart tarafındaki `Product._parseMaintenanceReminders` ile aynı öncelik:
 * 1. `maintenanceReminders` bir diziyse (boş olsa bile) tek doğruluk kaynağı
 *    ODUR; eski alanlar yok sayılır. Geçersiz elemanlar (aralık pozitif sayı
 *    değil / MAX_INTERVAL_MONTHS üstü) tek tek elenir.
 * 2. Dizi hiç yoksa ESKİ şemaya düşülür: `maintenanceIntervalMonths`
 *    geçerliyse adsız TEK hatırlatıcı (id "legacy") döner — bu path mevcut
 *    üretim davranışının birebir aynısıdır.
 */
export function extractMaintenanceReminders(data: {
  maintenanceReminders?: unknown;
  maintenanceIntervalMonths?: unknown;
  lastMaintenanceAt?: unknown;
}): MaintenanceReminderData[] {
  const raw = data.maintenanceReminders;
  if (Array.isArray(raw)) {
    const reminders: MaintenanceReminderData[] = [];
    for (const entry of raw) {
      if (reminders.length >= MAX_MAINTENANCE_REMINDERS) break;
      if (typeof entry !== "object" || entry === null) continue;
      const e = entry as Record<string, unknown>;
      const intervalMonths = e.intervalMonths;
      if (!isMaintenanceEnabled(intervalMonths)) continue;
      if (!Number.isInteger(intervalMonths) || intervalMonths > MAX_INTERVAL_MONTHS) {
        continue;
      }
      reminders.push({
        id: typeof e.id === "string" ? e.id.slice(0, 64) : "",
        name:
          typeof e.name === "string"
            ? e.name.trim().slice(0, MAX_REMINDER_NAME_LENGTH)
            : "",
        intervalMonths,
        lastDoneAt: parseDateOrNull(e.lastDoneAt),
      });
    }
    return reminders;
  }

  // Eski tek-aralıklı şema.
  const legacyInterval = data.maintenanceIntervalMonths;
  if (
    isMaintenanceEnabled(legacyInterval) &&
    Number.isInteger(legacyInterval) &&
    legacyInterval <= MAX_INTERVAL_MONTHS
  ) {
    return [
      {
        id: "legacy",
        name: "",
        intervalMonths: legacyInterval,
        lastDoneAt: parseDateOrNull(data.lastMaintenanceAt),
      },
    ];
  }
  return [];
}
