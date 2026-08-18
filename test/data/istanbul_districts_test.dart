import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/data/istanbul_districts.dart';

void main() {
  group('istanbulDistricts', () {
    test('İstanbul\'un tam 39 ilçesini içerir, tekrarsız', () {
      expect(istanbulDistricts.length, 39);
      final names = istanbulDistricts.map((d) => d.name).toSet();
      expect(names.length, 39, reason: 'Tekrar eden ilçe adı olmamalı');
    });

    test('bilinen Anadolu yakası ilçeleri doğru işaretli (Adalar dahil)', () {
      const expectedAnadolu = {
        'Adalar',
        'Ataşehir',
        'Beykoz',
        'Çekmeköy',
        'Kadıköy',
        'Kartal',
        'Maltepe',
        'Pendik',
        'Sancaktepe',
        'Sultanbeyli',
        'Şile',
        'Tuzla',
        'Ümraniye',
        'Üsküdar',
      };

      final actualAnadolu = istanbulDistricts
          .where((d) => d.side == IstanbulSide.anadolu)
          .map((d) => d.name)
          .toSet();

      expect(actualAnadolu, expectedAnadolu);
    });

    test('bilinen Avrupa yakası ilçeleri doğru işaretli (Bayrampaşa/Sultangazi '
        'dahil)', () {
      const expectedAvrupa = {
        'Arnavutköy',
        'Avcılar',
        'Bağcılar',
        'Bahçelievler',
        'Bakırköy',
        'Başakşehir',
        'Bayrampaşa',
        'Beşiktaş',
        'Beylikdüzü',
        'Beyoğlu',
        'Büyükçekmece',
        'Çatalca',
        'Esenler',
        'Esenyurt',
        'Eyüpsultan',
        'Fatih',
        'Gaziosmanpaşa',
        'Güngören',
        'Kağıthane',
        'Küçükçekmece',
        'Sarıyer',
        'Silivri',
        'Sultangazi',
        'Şişli',
        'Zeytinburnu',
      };

      final actualAvrupa = istanbulDistricts
          .where((d) => d.side == IstanbulSide.avrupa)
          .map((d) => d.name)
          .toSet();

      expect(actualAvrupa, expectedAvrupa);
    });

    test(
      'her ilçe tam olarak bir yakaya ait (Anadolu + Avrupa = tüm liste)',
      () {
        final anadolu = istanbulDistricts.where(
          (d) => d.side == IstanbulSide.anadolu,
        );
        final avrupa = istanbulDistricts.where(
          (d) => d.side == IstanbulSide.avrupa,
        );
        expect(anadolu.length + avrupa.length, istanbulDistricts.length);
      },
    );
  });
}
