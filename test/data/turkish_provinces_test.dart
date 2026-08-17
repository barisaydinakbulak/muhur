import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/data/turkish_provinces.dart';

/// Elle yazılmış 81 il listesinde yazım hatası/eksik-fazla il KOLAY olur —
/// bu test yalnız SAYIM ve tekrarsızlık doğrular (il isimlerinin tek tek
/// doğruluğu bu testin kapsamı DIŞINDA).
void main() {
  test('tam olarak 81 il var', () {
    expect(turkishProvinces.length, 81);
  });

  test('yinelenen il yok', () {
    expect(turkishProvinces.toSet().length, turkishProvinces.length);
  });

  test('büyükşehirler listede', () {
    expect(turkishProvinces, contains('İstanbul'));
    expect(turkishProvinces, contains('Ankara'));
    expect(turkishProvinces, contains('İzmir'));
  });

  test('hiçbir il adı boş değil', () {
    for (final province in turkishProvinces) {
      expect(province.trim(), isNotEmpty);
    }
  });
}
