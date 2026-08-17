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

  group('Product.nextMaintenanceDate', () {
    test('maintenanceIntervalMonths null iken (bakım kapalı) null döner', () {
      final product = _buildProduct();
      expect(product.maintenanceIntervalMonths, isNull);
      expect(product.nextMaintenanceDate, isNull);
    });

    test(
      'lastMaintenanceAt hiç yapılmadıysa (null) taban purchaseDate olur',
      () {
        final product = _buildProduct(
          purchaseDate: DateTime(2026, 1, 15),
        ).copyWith(maintenanceIntervalMonths: 6);
        expect(product.lastMaintenanceAt, isNull);
        expect(product.nextMaintenanceDate, DateTime(2026, 7, 15));
      },
    );

    test(
      'lastMaintenanceAt varsa taban ondan hesaplanır (purchaseDate DEĞİL)',
      () {
        final product = _buildProduct(purchaseDate: DateTime(2020, 1, 1))
            .copyWith(
              maintenanceIntervalMonths: 6,
              lastMaintenanceAt: DateTime(2026, 3, 1),
            );
        expect(product.nextMaintenanceDate, DateTime(2026, 9, 1));
      },
    );

    test('ay sonu taşmasında son güne kırpar (31 Ocak + 1 ay -> Şubat sonu) — '
        'warrantyEndDate ile AYNI kural', () {
      final product = _buildProduct(
        purchaseDate: DateTime(2026, 1, 31),
      ).copyWith(maintenanceIntervalMonths: 1);
      expect(product.nextMaintenanceDate, DateTime(2026, 2, 28));
    });

    test('ay sonu kırpması lastMaintenanceAt tabanına da uygulanır', () {
      final product = _buildProduct(purchaseDate: DateTime(2026, 1, 1))
          .copyWith(
            maintenanceIntervalMonths: 1,
            lastMaintenanceAt: DateTime(2026, 1, 31),
          );
      expect(product.nextMaintenanceDate, DateTime(2026, 2, 28));
    });

    test('12 aylık aralık seçimi bir yıl sonrasını doğru hesaplar', () {
      final product = _buildProduct(
        purchaseDate: DateTime(2026, 5, 20),
      ).copyWith(maintenanceIntervalMonths: 12);
      expect(product.nextMaintenanceDate, DateTime(2027, 5, 20));
    });

    test('24 aylık aralık yıl taşmasını doğru hesaplar', () {
      final product = _buildProduct(
        purchaseDate: DateTime(2026, 11, 10),
      ).copyWith(maintenanceIntervalMonths: 24);
      expect(product.nextMaintenanceDate, DateTime(2028, 11, 10));
    });
  });

  group('Product toMap/fromMap — periyodik bakım alanları', () {
    test('gidiş-dönüşte aralık ve son bakım tarihi korunur', () {
      final original = _buildProduct().copyWith(
        maintenanceIntervalMonths: 12,
        lastMaintenanceAt: DateTime(2026, 2, 1),
      );
      final restored = Product.fromMap(original.toMap());

      expect(restored.maintenanceIntervalMonths, 12);
      expect(restored.lastMaintenanceAt, DateTime(2026, 2, 1));
      expect(restored.nextMaintenanceDate, DateTime(2027, 2, 1));
    });

    test('ESKİ kayıt (alan hiç yok) hatasız okunur ve bakım kapalı davranır — '
        'kullanıcının kasasındaki mevcut ürünler bu şekilde saklı', () {
      final legacyMap = _buildProduct().toMap()
        ..remove('maintenanceIntervalMonths')
        ..remove('lastMaintenanceAt');

      final restored = Product.fromMap(legacyMap);

      expect(restored.maintenanceIntervalMonths, isNull);
      expect(restored.lastMaintenanceAt, isNull);
      expect(restored.nextMaintenanceDate, isNull);
      // Geri kalan alanlar da normal şekilde okunmaya devam eder —
      // bakım alanlarının eksikliği başka hiçbir şeyi etkilemez.
      expect(restored.name, 'Test Ürünü');
      expect(restored.warrantyMonths, 24);
    });

    test('toMap açık alanları eksiksiz null olarak yazar (Firestore\'da alan '
        'var ama değeri null) — fromMap bunu da eskisi gibi null'
        ' okur', () {
      final map = _buildProduct().toMap();
      expect(map.containsKey('maintenanceIntervalMonths'), isTrue);
      expect(map['maintenanceIntervalMonths'], isNull);
      expect(map.containsKey('lastMaintenanceAt'), isTrue);
      expect(map['lastMaintenanceAt'], isNull);
    });
  });
}
