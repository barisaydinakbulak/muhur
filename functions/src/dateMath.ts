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
