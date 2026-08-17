import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/services/service_links_service.dart';
import 'package:muhur/services/warranty_defaults_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ServiceLinksService — gerçek asset ile', () {
    setUpAll(() async {
      await ServiceLinksService.instance.ensureLoaded();
    });

    test('asset yüklenir', () {
      expect(ServiceLinksService.instance.isLoaded, isTrue);
    });

    test('bilinen marka eşleşir (LG)', () {
      final match = ServiceLinksService.instance.lookup('LG');
      expect(match, isNotNull);
      expect(match!.serviceUrl, startsWith('https://'));
    });

    test('marka büyük/küçük harf ve Türkçe karakterden bağımsız eşleşir', () {
      // Gerçek tabloda "Bosch" var, telefonu dolu — normalize edici
      // WarrantyDefaultsService ile PAYLAŞILIYOR, aynı davranışı burada da
      // doğrula.
      final match = ServiceLinksService.instance.lookup('  bosch ');
      expect(match, isNotNull);
      expect(match!.brand, 'Bosch');
      expect(match.phone, isNotEmpty);
    });

    test('tabloda olmayan marka için null döner (Beko — bilinçli dışarıda)', () {
      // DURUM.md: Beko bot korumasına takıldığı için tabloya EKLENMEDİ —
      // gerçek üründeki "eşleşme yok" durumunu temsil eden iyi bir örnek.
      final match = ServiceLinksService.instance.lookup('Beko');
      expect(match, isNull);
    });

    test('marka null veya boşsa null döner', () {
      expect(ServiceLinksService.instance.lookup(null), isNull);
      expect(ServiceLinksService.instance.lookup('   '), isNull);
    });
  });

  group('service_links.json şema doğrulaması', () {
    late List<dynamic> rows;

    setUpAll(() {
      final file = File('assets/data/service_links.json');
      rows = jsonDecode(file.readAsStringSync()) as List<dynamic>;
    });

    test('dosya boş değil', () {
      expect(rows, isNotEmpty);
    });

    test('her satırda zorunlu alanlar var ve brandNormalized tutarlı', () {
      for (final row in rows) {
        final map = row as Map<String, dynamic>;
        expect(map['brand'], isA<String>());
        expect((map['brand'] as String).isNotEmpty, isTrue, reason: 'brand boş: $map');
        expect(
          map['brandNormalized'],
          WarrantyDefaultsService.normalizeBrand(map['brand'] as String),
          reason: 'brandNormalized, brand ile tutarsız: $map',
        );
        expect(map['serviceUrl'], isA<String>());
        expect(
          (map['serviceUrl'] as String).startsWith('https://'),
          isTrue,
          reason: 'serviceUrl URL değil: $map',
        );
        expect(map['phone'], isA<String>());
        expect(map['verifiedAt'], isA<String>());
        expect(
          RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(map['verifiedAt'] as String),
          isTrue,
          reason: 'verifiedAt tarih formatında değil: $map',
        );
      }
    });

    test('aynı normalize marka birden fazla kez yok', () {
      final seen = <String>{};
      for (final row in rows) {
        final map = row as Map<String, dynamic>;
        final key = map['brandNormalized'] as String;
        expect(seen.contains(key), isFalse, reason: 'yinelenen marka: $key');
        seen.add(key);
      }
    });
  });

  group('ServiceLinksService.loadFromEntries', () {
    test('enjekte edilen kayıtlarla lookup çalışır', () {
      ServiceLinksService.instance.loadFromEntries(const [
        ServiceLinkEntry(
          brand: 'TestMarka',
          brandNormalized: 'testmarka',
          serviceUrl: 'https://example.com/servis',
          phone: '0000',
          verifiedAt: '2026-01-01',
        ),
      ]);

      final match = ServiceLinksService.instance.lookup('TestMarka');
      expect(match, isNotNull);
      expect(match!.serviceUrl, 'https://example.com/servis');
      expect(ServiceLinksService.instance.isLoaded, isTrue);
    });
  });
}
