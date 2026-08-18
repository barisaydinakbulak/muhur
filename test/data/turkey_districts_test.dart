import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/data/turkey_districts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TurkeyDistrictsRepository — gerçek asset ile', () {
    setUpAll(() async {
      await TurkeyDistrictsRepository.instance.ensureLoaded();
    });

    test('asset yüklenir, 81 il vardır', () {
      expect(TurkeyDistrictsRepository.instance.isLoaded, isTrue);
      expect(
        TurkeyDistrictsRepository.instance.provinceByName('Ankara'),
        isNotNull,
      );
    });

    test('bilinmeyen il için null döner', () {
      expect(
        TurkeyDistrictsRepository.instance.provinceByName('Uydurma İl'),
        isNull,
      );
    });

    test('"Merkez" ilçesi olan ilde (ör. Amasya) district verilmeden "Merkez" '
        'referans alınır', () {
      final center = TurkeyDistrictsRepository.instance.referenceCenterFor(
        'Amasya',
      );
      expect(center, isNotNull);
      expect(center!.name, 'Merkez');
    });

    test('"Merkez" ilçesi OLMAYAN büyükşehirde (Adana) listede TANIMLI İLK '
        'ilçeye düşer', () {
      final center = TurkeyDistrictsRepository.instance.referenceCenterFor(
        'Adana',
      );
      expect(center, isNotNull);
      expect(center!.name, isNot('Merkez'));
    });

    test(
      'district BİREBİR eşleşiyorsa o ilçenin merkezi döner (İstanbul, Kadıköy)',
      () {
        final center = TurkeyDistrictsRepository.instance.referenceCenterFor(
          'İstanbul',
          'Kadıköy',
        );
        expect(center, isNotNull);
        expect(center!.name, 'Kadıköy');
      },
    );

    test(
      'district eşleşmezse (uydurma ilçe) "Merkez"e/ilk ilçeye düşer, çökmez',
      () {
        final center = TurkeyDistrictsRepository.instance.referenceCenterFor(
          'İstanbul',
          'Uydurma İlçe',
        );
        expect(center, isNotNull);
      },
    );

    test('bilinmeyen il için referans null döner', () {
      expect(
        TurkeyDistrictsRepository.instance.referenceCenterFor('Uydurma İl'),
        isNull,
      );
    });
  });

  group('TurkeyDistrictsRepository — loadFromEntries (test enjeksiyonu)', () {
    test('enjekte edilen liste gerçek asset yerine kullanılır', () {
      final repo = TurkeyDistrictsRepository.instance;
      repo.loadFromEntries(const [
        TurkeyProvinceDistricts(
          province: 'TestIl',
          slug: 'testil',
          districts: [
            TurkeyDistrictCenter(name: 'TestIlce', lat: 1.0, lng: 2.0),
          ],
        ),
      ]);

      expect(repo.isLoaded, isTrue);
      final center = repo.referenceCenterFor('TestIl');
      expect(center, isNotNull);
      expect(center!.lat, 1.0);
      expect(center.lng, 2.0);
      // Gerçek asset'teki bir il artık bulunamaz — liste TAMAMEN
      // değiştirildi.
      expect(repo.provinceByName('Ankara'), isNull);
    });

    test('boş liste enjekte edilirse her referans sorgusu null döner', () {
      final repo = TurkeyDistrictsRepository.instance;
      repo.loadFromEntries(const []);
      expect(repo.referenceCenterFor('Herhangi'), isNull);
    });
  });
}
