import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/utils/amount_input_formatter.dart';

/// Kullanıcının alana `input` yazmasını taklit eder (imleç sonda).
TextEditingValue _type(String previous, String input) {
  const formatter = AmountInputFormatter();
  return formatter.formatEditUpdate(
    TextEditingValue(
      text: previous,
      selection: TextSelection.collapsed(offset: previous.length),
    ),
    TextEditingValue(
      text: input,
      selection: TextSelection.collapsed(offset: input.length),
    ),
  );
}

void main() {
  group('groupAmountDigits', () {
    test('binlik ayracı Türkçe kalıptadır (nokta)', () {
      expect(groupAmountDigits('18499'), '18.499');
      expect(groupAmountDigits('999'), '999');
      expect(groupAmountDigits('1000'), '1.000');
      expect(groupAmountDigits('1234567'), '1.234.567');
    });

    test('boş girdi boş kalır — alan "0" ile ÖN DOLU gelmemeli', () {
      expect(groupAmountDigits(''), '');
      expect(groupAmountDigits('abc'), '');
    });

    test('baştaki sıfırlar temizlenir ama tek sıfır korunur', () {
      expect(groupAmountDigits('007'), '7');
      expect(groupAmountDigits('0'), '0');
    });
  });

  group('formatAmountForField / parseAmount gidiş-dönüşü', () {
    test('AI tutarı binlik ayraçlı, iki ondalıklı yazılır', () {
      expect(formatAmountForField(18499), '18.499,00');
      expect(formatAmountForField(18499.9), '18.499,90');
      expect(formatAmountForField(54999.5), '54.999,50');
    });

    test('biçimlenmiş metin aynı sayıya geri çözülür', () {
      for (final amount in [0.5, 99.99, 18499.9, 1234567.25]) {
        expect(
          parseAmount(formatAmountForField(amount)),
          closeTo(amount, 0.001),
        );
      }
    });

    test('boş/geçersiz metin null döner', () {
      expect(parseAmount(''), isNull);
      expect(parseAmount('   '), isNull);
      expect(parseAmount('abc'), isNull);
    });
  });

  group('AmountInputFormatter', () {
    test('yazarken binlik ayracı eklenir', () {
      expect(_type('1849', '18499').text, '18.499');
      expect(_type('18.499', '18.4990').text, '184.990');
    });

    test('virgül ondalık ayracıdır, en fazla 2 hane tutulur', () {
      expect(_type('18.499', '18.499,').text, '18.499,');
      expect(_type('18.499,9', '18.499,90').text, '18.499,90');
      expect(_type('18.499,90', '18.499,905').text, '18.499,90');
    });

    test('ikinci virgül yok sayılır', () {
      expect(_type('18.499,90', '18.499,90,').text, '18.499,90');
    });

    test('nokta tuşuna basmak ondalık ayracına çevrilir — eskiden nokta '
        'sessizce siliniyor ve 18499.90 -> 1849990 (100 kat) oluyordu', () {
      expect(_type('18499', '18499.').text, '18.499,');
      expect(_type('18.499,', '18.499,9').text, '18.499,9');
    });

    test('alan boşaltılınca boş kalır (0 yazılmaz)', () {
      expect(_type('18.499', '').text, '');
    });

    test('harf/simge girdisi süzülür', () {
      expect(_type('', 'a1b2c3').text, '123');
      expect(_type('', '₺500').text, '500');
    });

    test('imleç metnin dışına taşmaz', () {
      final result = _type('1849', '18499');
      expect(
        result.selection.baseOffset,
        lessThanOrEqualTo(result.text.length),
      );
      expect(result.selection.baseOffset, greaterThanOrEqualTo(0));
    });

    test('çok uzun girdi taşma yaratmaz (int.parse patlamaz)', () {
      final long = '9' * 40;
      expect(() => _type('', long), returnsNormally);
      expect(_type('', long).text.replaceAll('.', '').length, 15);
    });
  });
}
