import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/services/thh_petition_service.dart';

void main() {
  group('buildThhPetitionRequestPayload', () {
    test('YALNIZ productId/faultDescription/remedy içerir — başka alan yok', () {
      final payload = buildThhPetitionRequestPayload(
        productId: 'p1',
        faultDescription: 'Ekran açılmıyor',
        remedy: ThhRemedy.onarim,
      );

      // Gizlilik garantisinin tam kanıtı: istek gövdesinin anahtar kümesi
      // tam olarak bu 3 alan — kimlik alanı için buradaki fonksiyonun
      // İMZASINDA parametre bile yok, o yüzden burada "sızma" ihtimali
      // yalnızca yeni bir alan yanlışlıkla eklenirse doğar; bu test o
      // anahtar kümesini SABİTLER.
      expect(payload.keys.toSet(), {'productId', 'faultDescription', 'remedy'});
      expect(payload['productId'], 'p1');
      expect(payload['faultDescription'], 'Ekran açılmıyor');
      expect(payload['remedy'], 'onarim');
    });

    test('remedy enum değerleri sunucunun beklediği string ile birebir eşleşir', () {
      const expected = {
        ThhRemedy.onarim: 'onarim',
        ThhRemedy.degisim: 'degisim',
        ThhRemedy.indirim: 'indirim',
        ThhRemedy.iade: 'iade',
      };
      for (final entry in expected.entries) {
        final payload = buildThhPetitionRequestPayload(
          productId: 'p1',
          faultDescription: 'x',
          remedy: entry.key,
        );
        expect(payload['remedy'], entry.value);
      }
    });
  });

  group('fillThhPetitionPlaceholders', () {
    const template =
        'Ad Soyad: {{AD_SOYAD}}\n'
        'T.C. Kimlik No: {{TCKN}}\n'
        'Adres: {{ADRES}}\n'
        'Telefon: {{TELEFON}}\n'
        '...\n'
        'İmza: {{AD_SOYAD}}';

    test('AD_SOYAD şablonda İKİ kez geçer, ikisi de doldurulur', () {
      final filled = fillThhPetitionPlaceholders(
        template,
        adSoyad: 'Ayşe Yılmaz',
        tckn: '12345678901',
        adres: 'Test Mah. No:5',
        telefon: '05551234567',
      );

      expect('Ayşe Yılmaz'.allMatches(filled).length, 2);
      expect(filled, contains('Ad Soyad: Ayşe Yılmaz'));
      expect(filled, contains('İmza: Ayşe Yılmaz'));
      expect(filled, contains('T.C. Kimlik No: 12345678901'));
      expect(filled, contains('Adres: Test Mah. No:5'));
      expect(filled, contains('Telefon: 05551234567'));
      // Hiçbir yer tutucu kalmamalı.
      expect(filled, isNot(contains('{{')));
    });

    test('boş kimlik alanları da (boş dize olarak) doldurulur, yer tutucu kalmaz', () {
      final filled = fillThhPetitionPlaceholders(
        template,
        adSoyad: '',
        tckn: '',
        adres: '',
        telefon: '',
      );
      expect(filled, isNot(contains('{{')));
    });
  });

  group('ThhPetitionResult.fromMap', () {
    test('sunucu yanıtındaki tüm alanları doğru ayrıştırır', () {
      final result = ThhPetitionResult.fromMap({
        'konu': 'Konu metni',
        'olayAnlatimi': 'Olay metni',
        'talep': 'Talep metni',
        'hukukiDayanak': 'TKHK md.11',
        'parasalSinirUyarisi': 'Uyarı metni',
        'feragatname': 'Feragatname metni',
        'basvuruKanallari': ['TÜBİS', 'Elden başvuru'],
        'mahkemeUyarisi': true,
        'dilekceMetni': 'Tam taslak metni',
      });

      expect(result.konu, 'Konu metni');
      expect(result.basvuruKanallari, ['TÜBİS', 'Elden başvuru']);
      expect(result.mahkemeUyarisi, isTrue);
      expect(result.dilekceMetni, 'Tam taslak metni');
    });

    test('mahkemeUyarisi eksikse false varsayılır', () {
      final result = ThhPetitionResult.fromMap({
        'konu': 'x',
        'olayAnlatimi': 'x',
        'talep': 'x',
        'hukukiDayanak': 'x',
        'parasalSinirUyarisi': 'x',
        'feragatname': 'x',
        'basvuruKanallari': <String>[],
        'dilekceMetni': 'x',
      });
      expect(result.mahkemeUyarisi, isFalse);
    });
  });
}
