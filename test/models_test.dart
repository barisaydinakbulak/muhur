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
    test('öntanımlı liste 10 kategori içerir', () {
      expect(defaultCategories.length, 10);
    });

    test('elektronik ve beyaz eşya varsayılanı 24 ay', () {
      expect(categoryByKey('electronics').defaultWarrantyMonths, 24);
      expect(categoryByKey('appliance').defaultWarrantyMonths, 24);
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
    });
  });
}
