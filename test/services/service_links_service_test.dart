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

    test('tabloda olmayan marka için null döner', () {
      // Bilerek UYDURMA bir marka adı kullanılıyor. Önceden burada "Beko"
      // vardı (o gün tabloda yoktu) ve tabloya Beko eklenince test kırıldı —
      // yani test, veri dosyasının içeriğine bağımlı hale gelmişti. Gerçekte
      // asla eklenmeyecek bir ad, "eşleşme yok" davranışını marka listesi
      // büyüdükçe kırılmadan sınar.
      final match = ServiceLinksService.instance.lookup('Zzz Olmayan Marka');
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
        expect(
          (map['brand'] as String).isNotEmpty,
          isTrue,
          reason: 'brand boş: $map',
        );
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

  group('serviceFinderTemplate / sehirBicimi (opsiyonel alanlar)', () {
    test(
      'kalıbı OLAN gerçek kayıtlarda alanlar doğru okunur (ör. Arçelik)',
      () {
        final match = ServiceLinksService.instance.lookup('Arçelik');
        expect(match, isNotNull);
        expect(
          match!.serviceFinderTemplate,
          'https://www.arcelik.com.tr/{sehir}-yetkili-servis',
        );
        expect(match.sehirBicimi, 'slug');
      },
    );

    test(
      'kalıbı OLMAYAN kayıtlarda her iki alan da null döner (ör. Samsung)',
      () {
        final match = ServiceLinksService.instance.lookup('Samsung');
        expect(match, isNotNull);
        expect(match!.serviceFinderTemplate, isNull);
        expect(match.sehirBicimi, isNull);
      },
    );

    test('ServiceLinkEntry.fromMap alanlar eksikken null\'a düşer', () {
      final entry = ServiceLinkEntry.fromMap(const {
        'brand': 'TestMarka',
        'brandNormalized': 'testmarka',
        'serviceUrl': 'https://example.com/servis',
        'phone': '0000',
        'verifiedAt': '2026-01-01',
      });
      expect(entry.serviceFinderTemplate, isNull);
      expect(entry.sehirBicimi, isNull);
    });

    test('ServiceLinkEntry.fromMap alanlar doluyken doğru ayrıştırır', () {
      final entry = ServiceLinkEntry.fromMap(const {
        'brand': 'TestMarka',
        'brandNormalized': 'testmarka',
        'serviceUrl': 'https://example.com/servis',
        'phone': '0000',
        'verifiedAt': '2026-01-01',
        'serviceFinderTemplate': 'https://example.com/{sehir}-servis',
        'sehirBicimi': 'slug',
      });
      expect(entry.serviceFinderTemplate, 'https://example.com/{sehir}-servis');
      expect(entry.sehirBicimi, 'slug');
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
