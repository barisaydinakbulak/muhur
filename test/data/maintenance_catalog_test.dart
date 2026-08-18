import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/data/maintenance_catalog.dart';

void main() {
  group('normalizeForCatalogMatch', () {
    test('Türkçe büyük harfleri ve aksanları sadeleştirir', () {
      expect(normalizeForCatalogMatch('KOMBİ'), 'kombi');
      expect(normalizeForCatalogMatch('Çamaşır Makinesi'), 'camasir makinesi');
      expect(normalizeForCatalogMatch('YANGIN SÖNDÜRÜCÜ'), 'yangin sondurucu');
      expect(normalizeForCatalogMatch('Su Arıtma Cihazı'), 'su aritma cihazi');
    });
  });

  group('suggestMaintenanceTemplates — anahtar kelime eşleşmesi', () {
    test('adı "kombi" içeren ürün kategori fark etmeksizin kombi bakımı '
        'önerisi alır (AI yanlış kategori seçse bile)', () {
      for (final category in ['appliance', 'other', 'electronics']) {
        final suggestions = suggestMaintenanceTemplates(
          categoryId: category,
          productName: 'Vaillant Kombi 24kW',
        );
        expect(suggestions.map((t) => t.id), contains('boiler'));
      }
    });

    test('klima, su arıtma, davlumbaz, yangın tüpü adları doğru şablona '
        'düşer ve aralıklar karar kaydındaki gibidir', () {
      final cases = {
        'Mitsubishi Klima': ('ac', 12),
        'Su Arıtma Cihazı 5 Aşamalı': ('water_filter', 6),
        'Silverline Davlumbaz': ('hood_filter', 6),
        'Yangın Tüpü 6kg': ('fire_extinguisher', 12),
        'Yangın Söndürücü': ('fire_extinguisher', 12),
      };
      cases.forEach((name, expected) {
        final suggestions = suggestMaintenanceTemplates(
          categoryId: 'other',
          productName: name,
        );
        expect(
          suggestions.map((t) => t.id),
          contains(expected.$1),
          reason: name,
        );
        expect(
          suggestions.firstWhere((t) => t.id == expected.$1).intervalMonths,
          expected.$2,
          reason: name,
        );
      });
    });

    test('çamaşır/bulaşık MAKİNESİ kireç temizliği önerir; yalın "çamaşır" '
        '(çamaşır suyu gibi sarf ürünleri) ÖNERMEZ', () {
      expect(
        suggestMaintenanceTemplates(
          categoryId: 'appliance',
          productName: 'Bosch Çamaşır Makinesi',
        ).map((t) => t.id),
        contains('descale'),
      );
      expect(
        suggestMaintenanceTemplates(
          categoryId: 'appliance',
          productName: 'Arçelik Bulaşık Makinesi',
        ).map((t) => t.id),
        contains('descale'),
      );
      expect(
        suggestMaintenanceTemplates(
          categoryId: 'other',
          productName: 'Domestos Çamaşır Suyu',
        ),
        isEmpty,
      );
    });

    test('eşleşme olmayan üründe öneri listesi boş', () {
      expect(
        suggestMaintenanceTemplates(
          categoryId: 'electronics',
          productName: 'iPhone 15 Pro',
        ),
        isEmpty,
      );
    });
  });

  group('suggestMaintenanceTemplates — kategori eşleşmesi', () {
    test('auto kategorisindeki her ürüne araç muayenesi (24 ay) önerilir — '
        'ad eşleşmesi gerekmez', () {
      final suggestions = suggestMaintenanceTemplates(
        categoryId: 'auto',
        productName: 'Fiat Egea',
      );
      expect(suggestions, hasLength(1));
      expect(suggestions.single.id, 'car_inspection');
      expect(suggestions.single.intervalMonths, 24);
    });

    test('auto dışındaki kategoriye araç muayenesi önerilmez', () {
      expect(
        suggestMaintenanceTemplates(
          categoryId: 'electronics',
          productName: 'Televizyon',
        ),
        isEmpty,
      );
    });
  });

  group('suggestMaintenanceTemplates — mevcut hatırlatıcı eleme', () {
    test('ürüne zaten eklenmiş şablon (aynı tpl_* id) tekrar önerilmez', () {
      final suggestions = suggestMaintenanceTemplates(
        categoryId: 'appliance',
        productName: 'Vaillant Kombi',
        existingReminderIds: {'tpl_boiler'},
      );
      expect(suggestions, isEmpty);
    });
  });

  group('MaintenanceTemplate', () {
    test('toReminder cihaz diline göre ad seçer ve sabit tpl_* id üretir', () {
      final template = maintenanceCatalog.firstWhere((t) => t.id == 'boiler');
      final tr = template.toReminder(languageCode: 'tr');
      final en = template.toReminder(languageCode: 'en');
      expect(tr.id, 'tpl_boiler');
      expect(tr.name, 'Kombi bakımı');
      expect(en.name, 'Boiler service');
      expect(tr.intervalMonths, 12);
      expect(tr.lastDoneAt, isNull);
    });

    test('toReminder intervalMonthsOverride verilirse şablonun sabit '
        'intervalMonths yerine onu kullanır', () {
      final template = maintenanceCatalog.firstWhere((t) => t.id == 'boiler');
      final overridden = template.toReminder(
        languageCode: 'tr',
        intervalMonthsOverride: 6,
      );
      expect(overridden.intervalMonths, 6);
      expect(overridden.id, 'tpl_boiler');

      final untouched = template.toReminder(languageCode: 'tr');
      expect(untouched.intervalMonths, 12);
    });

    test(
      'her katalog şablonu için effectiveIntervalOptions karar kaydındaki '
      'seçenek kümesiyle eşleşir ve intervalMonths ilk/varsayılan değerdir',
      () {
        final expected = <String, List<int>>{
          'boiler': [6, 12],
          'ac': [6, 12],
          'water_filter': [3, 6, 12],
          'hood_filter': [3, 6, 12],
          'descale': [6, 12],
          'fire_extinguisher': [12, 24],
          'car_inspection': [12, 24],
        };
        for (final template in maintenanceCatalog) {
          expect(
            template.effectiveIntervalOptions,
            expected[template.id],
            reason: template.id,
          );
          expect(
            template.effectiveIntervalOptions,
            contains(template.intervalMonths),
            reason: '${template.id}: varsayılan seçenekler içinde olmalı',
          );
        }
      },
    );

    test('intervalOptions verilmeyen şablonda effectiveIntervalOptions tek '
        'elemanlı [intervalMonths] listesine düşer', () {
      const template = MaintenanceTemplate(
        id: 'test_only',
        nameTr: 'Test',
        nameEn: 'Test',
        intervalMonths: 9,
      );
      expect(template.effectiveIntervalOptions, [9]);
    });
  });
}
