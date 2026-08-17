import '../services/warranty_defaults_service.dart';

/// Bir il adını, markaların resmî "şehre göre yetkili servis" sorgulama
/// sayfalarındaki `{sehir}` yer tutucusu için URL-dostu bir "slug"a çevirir
/// (ör. `İstanbul` -> `istanbul`, `Kahramanmaraş` -> `kahramanmaras`).
///
/// Aksan/Türkçe karakter sadeleştirmesi için
/// [WarrantyDefaultsService.normalizeBrand] İLE AYNI mantık YENİDEN
/// KULLANILIR (yeni bir aksan tablosu YAZILMADI — bkz. o metodun dokümanı,
/// tablo orada tek kaynak) — buradaki TEK fark boşlukların da silinmesi:
/// `normalizeBrand` marka adları için kelimeler arası TEK boşluğu korur,
/// ama şehir slug'ında hedef sayfalar boşluksuz tek kelime bekliyor.
///
/// `İ` (noktalı büyük I) ile `I` (noktasız büyük I) ayrımı ["İstanbul"
/// -> "istanbul", "Iğdır" -> "igdir"] doğrudan [String.toLowerCase]
/// tarafından doğru çözülüyor (Dart VM'in Unicode büyük/küçük harf
/// tablosu bu ayrımı locale'den bağımsız doğru yapıyor) — bkz. testteki
/// açık doğrulama.
String citySlug(String city) {
  final normalized = WarrantyDefaultsService.normalizeBrand(city);
  return normalized.replaceAll(' ', '');
}
