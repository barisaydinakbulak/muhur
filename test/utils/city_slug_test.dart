import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/data/turkish_provinces.dart';
import 'package:muhur/utils/city_slug.dart';

/// [citySlug] markaların resmî "şehre göre yetkili servis" sayfalarındaki
/// `{sehir}` yer tutucusu için kullanılır — bkz. `service_directory_screen.dart`.
/// Aksan tablosu `WarrantyDefaultsService.normalizeBrand` ile PAYLAŞILIR
/// (bkz. o dosyanın dokümanı); burada yalnız sonucun ASCII + boşluksuz
/// olduğu ve bilinen özel durumların (özellikle Türkçe "İ"/"I" ayrımı)
/// doğru çözüldüğü sınanır.
void main() {
  test(
    '81 ilin HEPSİ için slug ASCII-dışı karakter İÇERMEZ ve boşluk BARINDIRMAZ',
    () {
      expect(turkishProvinces, hasLength(81));
      for (final province in turkishProvinces) {
        final slug = citySlug(province);
        final isAscii = slug.codeUnits.every((c) => c < 128);
        expect(
          isAscii,
          isTrue,
          reason: '"$province" -> "$slug" ASCII dışı karakter içeriyor',
        );
        expect(
          slug.contains(' '),
          isFalse,
          reason: '"$province" -> "$slug" boşluk içeriyor',
        );
        expect(slug, isNotEmpty, reason: '"$province" boş slug üretti');
      }
    },
  );

  test('KRİTİK: "İstanbul" (noktalı büyük I) doğru şekilde "istanbul" olur, '
      '"ıstanbul" (noktasız ı) DEĞİL', () {
    expect(citySlug('İstanbul'), 'istanbul');
  });

  test('"Iğdır" (noktasız büyük I) doğru şekilde "igdir" olur', () {
    expect(citySlug('Iğdır'), 'igdir');
  });

  test('"Şanlıurfa" aksanları sadeleştirilir', () {
    expect(citySlug('Şanlıurfa'), 'sanliurfa');
  });

  test('"Kahramanmaraş" aksanları sadeleştirilir', () {
    expect(citySlug('Kahramanmaraş'), 'kahramanmaras');
  });

  test('"Çanakkale" aksanları sadeleştirilir', () {
    expect(citySlug('Çanakkale'), 'canakkale');
  });

  test('"Afyonkarahisar" zaten ASCII, değişmeden kalır', () {
    expect(citySlug('Afyonkarahisar'), 'afyonkarahisar');
  });
}
