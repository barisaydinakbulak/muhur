import 'package:intl/intl.dart';

/// Ürün tutarını KENDİ para biriminde biçimlendirir.
///
/// Motor, faturadaki para birimini bilinçli olarak KORUYOR (kullanıcı kararı:
/// "dolar ise dolar girilsin, euroysa euro") ve `Product.amountCurrency`
/// alanında ISO kodu olarak saklanıyor. Buna karşılık arayüz uzun süre her
/// tutarı sabit `₺` ile bastı — yani 500 dolarlık bir fatura ekranda "₺500"
/// görünüyordu. Bu hem yanlış hem de ikinci el satış kartında karşı tarafı
/// yanıltıcı. Bu yardımcı tek doğruluk kaynağıdır; yeni bir yerde tutar
/// gösterirken ELLE sembol yazma, burayı kullan.
///
/// Bilinmeyen bir ISO kodu gelirse sembol uydurulmaz, kodun kendisi yazılır
/// ("1.250 SEK") — yanlış sembol basmaktansa kodu göstermek dürüst olanı.
String formatProductAmount(double value, String currency) {
  final kod = currency.trim().toUpperCase();
  const semboller = {
    'TRY': '₺',
    'USD': '\$',
    'EUR': '€',
    'GBP': '£',
    'JPY': '¥',
    'CHF': 'CHF ',
    'RUB': '₽',
    'AED': 'AED ',
  };
  final sembol = semboller[kod];
  if (sembol == null) {
    final sayi = NumberFormat.decimalPattern('tr_TR').format(value);
    return '$sayi $kod';
  }
  return NumberFormat.currency(
    locale: 'tr_TR',
    symbol: sembol,
    decimalDigits: 0,
  ).format(value);
}
