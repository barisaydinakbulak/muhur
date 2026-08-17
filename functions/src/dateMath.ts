/**
 * Tarih hesaplama yardımcıları — Flutter tarafındaki `Product.warrantyEndDate`
 * (lib/models/product.dart) ile BİREBİR aynı mantığı TypeScript'te uygular.
 * Ağ/servis çağrısı içermez; saf fonksiyonlardır.
 */

/**
 * Satın alma tarihine [warrantyMonths] ay ekleyerek garanti bitiş tarihini
 * hesaplar. Ay taşması ve ay sonu gün kırpması (örn. 31 Ocak + 1 ay ->
 * 28/29 Şubat) Dart tarafındakiyle aynı şekilde ele alınır.
 */
export function warrantyEndDate(purchaseDate: Date, warrantyMonths: number): Date {
  const startYear = purchaseDate.getFullYear();
  const startMonth = purchaseDate.getMonth(); // 0-indeksli (Dart'taki month-1 ile aynı)

  const totalMonths = startMonth + warrantyMonths;
  const endYear = startYear + Math.floor(totalMonths / 12);
  const endMonth = ((totalMonths % 12) + 12) % 12; // negatif olmasın diye

  const lastDayOfEndMonth = new Date(endYear, endMonth + 1, 0).getDate();
  const endDay = purchaseDate.getDate() > lastDayOfEndMonth
    ? lastDayOfEndMonth
    : purchaseDate.getDate();

  return new Date(
    endYear,
    endMonth,
    endDay,
    purchaseDate.getHours(),
    purchaseDate.getMinutes(),
    purchaseDate.getSeconds(),
    purchaseDate.getMilliseconds()
  );
}

/**
 * [date]'e [months] ay ekler; hedef ayda böyle bir gün yoksa (örn. 31 Ocak +
 * 1 ay) o ayın son gününe kırpar — [warrantyEndDate] ile AYNI ay-sonu kuralı.
 * Periyodik bakım tarihi hesabı (maintenanceNotifications.ts) için eklendi.
 * `warrantyEndDate`'in kendi gövdesi bilinçli olarak DEĞİŞTİRİLMEDİ (canlıdaki
 * garanti bildirimi akışına sıfır risk) — bu ayrı/yeni bir yardımcıdır.
 */
export function addMonthsClamped(date: Date, months: number): Date {
  const startYear = date.getFullYear();
  const startMonth = date.getMonth();

  const totalMonths = startMonth + months;
  const endYear = startYear + Math.floor(totalMonths / 12);
  const endMonth = ((totalMonths % 12) + 12) % 12;

  const lastDayOfEndMonth = new Date(endYear, endMonth + 1, 0).getDate();
  const endDay = date.getDate() > lastDayOfEndMonth ? lastDayOfEndMonth : date.getDate();

  return new Date(
    endYear,
    endMonth,
    endDay,
    date.getHours(),
    date.getMinutes(),
    date.getSeconds(),
    date.getMilliseconds()
  );
}
