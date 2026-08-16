import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/services/warranty_defaults_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WarrantyDefaultsService.normalizeBrand', () {
    test('küçük harfe çevirir ve boşlukları kırpar', () {
      expect(WarrantyDefaultsService.normalizeBrand('  Samsung  '), 'samsung');
    });

    test(
      'Türkçe karakterleri sadeleştirir — Arçelik/Arcelik aynı anahtara düşer',
      () {
        expect(
          WarrantyDefaultsService.normalizeBrand('Arçelik'),
          WarrantyDefaultsService.normalizeBrand('Arcelik'),
        );
        expect(WarrantyDefaultsService.normalizeBrand('Arçelik'), 'arcelik');
      },
    );

    test('birden fazla boşluğu tek boşluğa indirger', () {
      expect(
        WarrantyDefaultsService.normalizeBrand('LG   Electronics'),
        'lg electronics',
      );
    });
  });

  group('WarrantyDefaultsService — gerçek asset ile', () {
    setUpAll(() async {
      await WarrantyDefaultsService.instance.ensureLoaded();
    });

    test('asset yüklenir', () {
      expect(WarrantyDefaultsService.instance.isLoaded, isTrue);
    });

    test('bilinen marka+kategori eşleşmesi döner (LG + appliance)', () {
      final match = WarrantyDefaultsService.instance.lookup(
        brand: 'LG',
        category: 'appliance',
      );
      expect(match, isNotNull);
      expect(match!.months, 36);
      expect(match.source, startsWith('https://'));
    });

    test('marka büyük/küçük harf ve boşluktan bağımsız eşleşir', () {
      final match = WarrantyDefaultsService.instance.lookup(
        brand: '  samsung ',
        category: 'electronics',
      );
      expect(match, isNotNull);
      expect(match!.months, 24);
    });

    test('marka doğru ama kategori yanlışsa eşleşme yok', () {
      final match = WarrantyDefaultsService.instance.lookup(
        brand: 'LG',
        category: 'electronics',
      );
      expect(match, isNull);
    });

    test('tabloda olmayan marka için null döner', () {
      final match = WarrantyDefaultsService.instance.lookup(
        brand: 'Bilinmeyen Marka A.Ş.',
        category: 'electronics',
      );
      expect(match, isNull);
    });

    test('marka null veya boşsa null döner', () {
      expect(
        WarrantyDefaultsService.instance.lookup(
          brand: null,
          category: 'electronics',
        ),
        isNull,
      );
      expect(
        WarrantyDefaultsService.instance.lookup(
          brand: '   ',
          category: 'electronics',
        ),
        isNull,
      );
    });
  });

  group('warranty_defaults.json şema doğrulaması', () {
    late List<dynamic> rows;

    setUpAll(() {
      final file = File('assets/data/warranty_defaults.json');
      rows = jsonDecode(file.readAsStringSync()) as List<dynamic>;
    });

    test('dosya boş değil', () {
      expect(rows, isNotEmpty);
    });

    test('her satırda zorunlu alanlar ve kaynak URL var', () {
      for (final row in rows) {
        final map = row as Map<String, dynamic>;
        expect(map['brand'], isA<String>());
        expect(
          (map['brand'] as String).isNotEmpty,
          isTrue,
          reason: 'brand boş: $map',
        );
        expect(map['brandNormalized'], isA<String>());
        expect(
          map['brandNormalized'],
          WarrantyDefaultsService.normalizeBrand(map['brand'] as String),
          reason: 'brandNormalized, brand ile tutarsız: $map',
        );
        expect(map['category'], isA<String>());
        expect(
          (map['category'] as String).isNotEmpty,
          isTrue,
          reason: 'category boş: $map',
        );
        expect(map['months'], isA<num>());
        expect(
          (map['months'] as num) > 0,
          isTrue,
          reason: 'months pozitif olmalı: $map',
        );
        expect(map['source'], isA<String>());
        expect(
          (map['source'] as String).startsWith('https://'),
          isTrue,
          reason: 'source URL değil: $map',
        );
        expect(map['note'], isA<String>());
        expect(
          (map['note'] as String).isNotEmpty,
          isTrue,
          reason: 'note boş: $map',
        );
        expect(map['verifiedAt'], isA<String>());
        expect(
          RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(map['verifiedAt'] as String),
          isTrue,
          reason: 'verifiedAt tarih formatında değil: $map',
        );
      }
    });

    test('aynı marka+kategori kombinasyonu birden fazla kez yok', () {
      final seen = <String>{};
      for (final row in rows) {
        final map = row as Map<String, dynamic>;
        final key = '${map['brandNormalized']}|${map['category']}';
        expect(
          seen.contains(key),
          isFalse,
          reason: 'yinelenen marka+kategori: $key',
        );
        seen.add(key);
      }
    });
  });

  group('WarrantyDefaultsService.loadFromEntries', () {
    test('enjekte edilen kayıtlarla lookup çalışır', () {
      WarrantyDefaultsService.instance.loadFromEntries(const [
        WarrantyDefaultEntry(
          brand: 'TestMarka',
          brandNormalized: 'testmarka',
          category: 'electronics',
          months: 30,
          source: 'https://example.com/kaynak',
          note: 'Test amaçlı sahte kayıt.',
          verifiedAt: '2026-01-01',
        ),
      ]);

      final match = WarrantyDefaultsService.instance.lookup(
        brand: 'TestMarka',
        category: 'electronics',
      );
      expect(match, isNotNull);
      expect(match!.months, 30);
      expect(WarrantyDefaultsService.instance.isLoaded, isTrue);
    });
  });
}
