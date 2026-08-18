import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/models/category.dart';
import 'package:muhur/models/product.dart';

Product _buildProduct({DateTime? purchaseDate, int warrantyMonths = 24}) {
  final now = DateTime(2026, 1, 1, 10, 30);
  return Product(
    id: 'p1',
    name: 'Test Ürünü',
    store: 'Test Mağaza',
    categoryId: 'electronics',
    purchaseDate: purchaseDate ?? DateTime(2026, 1, 15),
    amountValue: 1999.90,
    warrantyMonths: warrantyMonths,
    warrantySource: WarrantySource.ai,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  group('Category', () {
    test('öntanımlı liste 11 kategori içerir', () {
      expect(defaultCategories.length, 11);
    });

    test('elektronik, beyaz eşya ve el aletleri varsayılanı 24 ay '
        '(TR\'de elektrikli el aletlerinde yasal garanti 2 yıl)', () {
      expect(categoryByKey('electronics').defaultWarrantyMonths, 24);
      expect(categoryByKey('appliance').defaultWarrantyMonths, 24);
      expect(categoryByKey('tools').defaultWarrantyMonths, 24);
    });

    test('diğer kategoriler varsayılanı 12 ay', () {
      for (final key in [
        'furniture',
        'clothing',
        'jewelry',
        'sports',
        'auto',
        'garden',
        'toys',
        'other',
      ]) {
        expect(categoryByKey(key).defaultWarrantyMonths, 12, reason: key);
      }
    });

    test('bilinmeyen anahtar other kategorisine düşer', () {
      expect(categoryByKey('bilinmeyen').key, 'other');
    });
  });

  group('Product.warrantyEndDate', () {
    test('ay ekleyerek doğru tarihi hesaplar', () {
      final product = _buildProduct(
        purchaseDate: DateTime(2026, 1, 15),
        warrantyMonths: 24,
      );
      expect(product.warrantyEndDate, DateTime(2028, 1, 15));
    });

    test('yıl sınırını aşan ay sayısını doğru taşır', () {
      final product = _buildProduct(
        purchaseDate: DateTime(2026, 11, 10),
        warrantyMonths: 3,
      );
      expect(product.warrantyEndDate, DateTime(2027, 2, 10));
    });

    test('hedef ayda gün sayısı azsa ayın son gününe sabitler', () {
      // 31 Ocak + 1 ay -> Şubat 2026'da 28 gün var.
      final product = _buildProduct(
        purchaseDate: DateTime(2026, 1, 31),
        warrantyMonths: 1,
      );
      expect(product.warrantyEndDate, DateTime(2026, 2, 28));
    });
  });

  group('Product.remainingWarrantyDays / isUnderWarranty', () {
    test('gelecekteki bitiş tarihi için pozitif gün sayısı döner', () {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final product = _buildProduct(purchaseDate: today, warrantyMonths: 1);
      expect(product.remainingWarrantyDays, greaterThan(0));
      expect(product.isUnderWarranty, isTrue);
    });

    test('geçmişteki bitiş tarihi için negatif gün sayısı döner', () {
      final product = _buildProduct(
        purchaseDate: DateTime(2020, 1, 1),
        warrantyMonths: 12,
      );
      expect(product.remainingWarrantyDays, lessThan(0));
      expect(product.isUnderWarranty, isFalse);
    });
  });

  group('Product toMap/fromMap', () {
    test('gidiş-dönüşte tüm alanlar korunur', () {
      final original = _buildProduct().copyWith(
        brand: 'MarkaX',
        model: 'ModelY',
        serialNumber: 'SN123',
        receiptStoragePath: '/receipts/p1.jpg',
        receiptMimeType: 'image/jpeg',
        status: ProductStatus.archived,
      );

      final map = original.toMap();
      final restored = Product.fromMap(map);

      expect(restored.id, original.id);
      expect(restored.name, original.name);
      expect(restored.brand, original.brand);
      expect(restored.model, original.model);
      expect(restored.serialNumber, original.serialNumber);
      expect(restored.store, original.store);
      expect(restored.categoryId, original.categoryId);
      expect(restored.purchaseDate, original.purchaseDate);
      expect(restored.amountValue, original.amountValue);
      expect(restored.amountCurrency, original.amountCurrency);
      expect(restored.warrantyMonths, original.warrantyMonths);
      expect(restored.warrantySource, original.warrantySource);
      expect(restored.receiptStoragePath, original.receiptStoragePath);
      expect(restored.receiptMimeType, original.receiptMimeType);
      expect(restored.status, original.status);
      expect(restored.createdAt, original.createdAt);
      expect(restored.updatedAt, original.updatedAt);
      expect(restored.warrantyEndDate, original.warrantyEndDate);
    });

    test('opsiyonel alanlar null iken de çalışır', () {
      final original = _buildProduct();
      final restored = Product.fromMap(original.toMap());

      expect(restored.brand, isNull);
      expect(restored.model, isNull);
      expect(restored.serialNumber, isNull);
      expect(restored.receiptStoragePath, isNull);
      expect(restored.receiptMimeType, isNull);
      expect(restored.amountCurrency, 'TRY');
      expect(restored.status, ProductStatus.active);
      expect(restored.notificationPrefs, const NotificationPrefs());
    });
  });

  group('NotificationPrefs', () {
    test('varsayılan olarak üçü de açık', () {
      const prefs = NotificationPrefs();
      expect(prefs.notify60, isTrue);
      expect(prefs.notify30, isTrue);
      expect(prefs.notify7, isTrue);
    });

    test('toMap/fromMap gidiş-dönüşte değerleri korur', () {
      const prefs = NotificationPrefs(
        notify60: false,
        notify30: true,
        notify7: false,
      );
      final restored = NotificationPrefs.fromMap(prefs.toMap());
      expect(restored, prefs);
    });

    test('fromMap(null) varsayılana düşer', () {
      expect(NotificationPrefs.fromMap(null), const NotificationPrefs());
    });

    test('eksik anahtarlar varsayılan olarak açık kabul edilir', () {
      final restored = NotificationPrefs.fromMap({'d30': false});
      expect(restored.notify60, isTrue);
      expect(restored.notify30, isFalse);
      expect(restored.notify7, isTrue);
    });

    test('copyWith yalnız verilen alanı değiştirir', () {
      const prefs = NotificationPrefs();
      final updated = prefs.copyWith(notify7: false);
      expect(updated.notify60, isTrue);
      expect(updated.notify30, isTrue);
      expect(updated.notify7, isFalse);
    });

    test('Product.toMap notificationPrefs alanını içerir', () {
      final product = _buildProduct().copyWith(
        notificationPrefs: const NotificationPrefs(notify60: false),
      );
      final restored = Product.fromMap(product.toMap());
      expect(restored.notificationPrefs.notify60, isFalse);
      expect(restored.notificationPrefs.notify30, isTrue);
    });
  });

  group('MaintenanceReminder.nextDate', () {
    MaintenanceReminder reminder({int intervalMonths = 6, DateTime? lastDoneAt}) {
      return MaintenanceReminder(
        id: 'r1',
        name: 'Muayene',
        intervalMonths: intervalMonths,
        lastDoneAt: lastDoneAt,
      );
    }

    test('lastDoneAt hiç yapılmadıysa (null) taban purchaseDate olur', () {
      expect(
        reminder().nextDate(DateTime(2026, 1, 15)),
        DateTime(2026, 7, 15),
      );
    });

    test('lastDoneAt varsa taban ondan hesaplanır (purchaseDate DEĞİL)', () {
      expect(
        reminder(lastDoneAt: DateTime(2026, 3, 1)).nextDate(DateTime(2020, 1, 1)),
        DateTime(2026, 9, 1),
      );
    });

    test('ay sonu taşmasında son güne kırpar (31 Ocak + 1 ay -> Şubat sonu) — '
        'warrantyEndDate ile AYNI kural', () {
      expect(
        reminder(intervalMonths: 1).nextDate(DateTime(2026, 1, 31)),
        DateTime(2026, 2, 28),
      );
    });

    test('ay sonu kırpması lastDoneAt tabanına da uygulanır', () {
      expect(
        reminder(intervalMonths: 1, lastDoneAt: DateTime(2026, 1, 31))
            .nextDate(DateTime(2026, 1, 1)),
        DateTime(2026, 2, 28),
      );
    });

    test('artık yıl sınırı: 29 Şubat tabanı + 12 ay -> 28 Şubat', () {
      expect(
        reminder(intervalMonths: 12, lastDoneAt: DateTime(2024, 2, 29))
            .nextDate(DateTime(2024, 1, 1)),
        DateTime(2025, 2, 28),
      );
    });

    test('12 aylık aralık bir yıl sonrasını, 24 aylık iki yıl sonrasını verir', () {
      expect(
        reminder(intervalMonths: 12).nextDate(DateTime(2026, 5, 20)),
        DateTime(2027, 5, 20),
      );
      expect(
        reminder(intervalMonths: 24).nextDate(DateTime(2026, 11, 10)),
        DateTime(2028, 11, 10),
      );
    });
  });

  group('Product bakım hatırlatıcıları — toMap/fromMap ve GERİYE UYUM', () {
    test('çoklu adlandırılmış hatırlatıcı gidiş-dönüşte korunur', () {
      final original = _buildProduct().copyWith(
        maintenanceReminders: [
          const MaintenanceReminder(
            id: 'tpl_car_inspection',
            name: 'Araç muayenesi',
            intervalMonths: 24,
          ),
          MaintenanceReminder(
            id: 'r_kasko',
            name: 'Kasko',
            intervalMonths: 12,
            lastDoneAt: DateTime(2026, 2, 1),
          ),
        ],
      );

      final restored = Product.fromMap(original.toMap());

      expect(restored.maintenanceReminders, hasLength(2));
      expect(restored.maintenanceReminders[0].name, 'Araç muayenesi');
      expect(restored.maintenanceReminders[0].intervalMonths, 24);
      expect(restored.maintenanceReminders[0].lastDoneAt, isNull);
      expect(restored.maintenanceReminders[1].id, 'r_kasko');
      expect(restored.maintenanceReminders[1].lastDoneAt, DateTime(2026, 2, 1));
    });

    test('ESKİ kayıt (alanlar hiç yok) hatasız okunur ve hatırlatıcı listesi '
        'boş kalır — kullanıcının kasasındaki en eski ürünler bu şekilde saklı', () {
      final legacyMap = _buildProduct().toMap()
        ..remove('maintenanceReminders')
        ..remove('maintenanceIntervalMonths')
        ..remove('lastMaintenanceAt');

      final restored = Product.fromMap(legacyMap);

      expect(restored.maintenanceReminders, isEmpty);
      expect(restored.name, 'Test Ürünü');
      expect(restored.warrantyMonths, 24);
    });

    test('ESKİ tek-aralıklı kayıt okuma anında adsız TEK hatırlatıcıya '
        'MIGRATE edilir (id legacy, son bakım tarihi taşınır)', () {
      final legacyMap = _buildProduct(purchaseDate: DateTime(2026, 1, 15)).toMap()
        ..remove('maintenanceReminders')
        ..['maintenanceIntervalMonths'] = 12
        ..['lastMaintenanceAt'] = DateTime(2026, 3, 5).toIso8601String();

      final restored = Product.fromMap(legacyMap);

      expect(restored.maintenanceReminders, hasLength(1));
      final migrated = restored.maintenanceReminders.single;
      expect(migrated.id, 'legacy');
      expect(migrated.name, isEmpty);
      expect(migrated.intervalMonths, 12);
      expect(migrated.lastDoneAt, DateTime(2026, 3, 5));
      expect(migrated.nextDate(restored.purchaseDate), DateTime(2027, 3, 5));
    });

    test('yeni dizi anahtarı VARSA eski alanlar tamamen yok sayılır '
        '(boş dizi + dolu eski alan = hatırlatıcı yok)', () {
      final map = _buildProduct().toMap()
        ..['maintenanceReminders'] = <Map<String, dynamic>>[]
        ..['maintenanceIntervalMonths'] = 12;

      expect(Product.fromMap(map).maintenanceReminders, isEmpty);
    });

    test('bozuk dizi elemanları tek tek elenir, ürün okunmaya devam eder', () {
      final map = _buildProduct().toMap()
        ..['maintenanceReminders'] = [
          {'id': 'ok', 'name': 'Kombi bakımı', 'intervalMonths': 12},
          {'id': 'bad1', 'name': 'aralık yok'},
          {'id': 'bad2', 'name': 'negatif', 'intervalMonths': -6},
          {'id': 'bad3', 'name': 'bozuk tarih', 'intervalMonths': 6, 'lastDoneAt': 'xx'},
          'dizi elemanı map değil',
        ];

      final restored = Product.fromMap(map);
      expect(restored.maintenanceReminders, hasLength(1));
      expect(restored.maintenanceReminders.single.id, 'ok');
    });

    test('üst sınırın (maxMaintenanceReminders) üstündeki elemanlar okunmaz', () {
      final map = _buildProduct().toMap()
        ..['maintenanceReminders'] = [
          for (var i = 0; i < Product.maxMaintenanceReminders + 5; i++)
            {'id': 'r$i', 'name': 'R $i', 'intervalMonths': 6},
        ];

      expect(
        Product.fromMap(map).maintenanceReminders,
        hasLength(Product.maxMaintenanceReminders),
      );
    });

    test('toMap eski alanları null tombstone olarak yazar — ilk tam yazımda '
        'belge yeni şemaya göçer, eski değer artık dirilmez', () {
      final map = _buildProduct().toMap();
      expect(map['maintenanceReminders'], isA<List<dynamic>>());
      expect(map.containsKey('maintenanceIntervalMonths'), isTrue);
      expect(map['maintenanceIntervalMonths'], isNull);
      expect(map.containsKey('lastMaintenanceAt'), isTrue);
      expect(map['lastMaintenanceAt'], isNull);
    });
  });
}
