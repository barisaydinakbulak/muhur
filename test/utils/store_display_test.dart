import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/utils/store_display.dart';

void main() {
  test('" / " içeren satıcı adının yalnız İLK parçası gösterilir', () {
    expect(
      displayStoreName(
        'Hepsiburada / D-MARKET ELEKTRONİK SANAYİ VE TİCARET A.Ş.',
      ),
      'Hepsiburada',
    );
  });

  test('" / " içermeyen satıcı adı olduğu gibi döner', () {
    expect(displayStoreName('Apple'), 'Apple');
    expect(displayStoreName('Test Mağaza'), 'Test Mağaza');
  });

  test('İlk parça boşsa (ör. " / X") orijinal metin korunur', () {
    expect(displayStoreName(' / X'), ' / X');
  });

  test('Baştaki/sondaki boşluklar kırpılır', () {
    expect(displayStoreName('Trendyol   / Bir Şirket A.Ş.'), 'Trendyol');
  });
}
