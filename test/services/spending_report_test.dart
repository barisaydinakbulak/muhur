import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/models/product.dart';
import 'package:muhur/services/spending_report.dart';

Product _product({
  required String id,
  required String categoryId,
  required double amountValue,
  String amountCurrency = 'TRY',
  DateTime? purchaseDate,
}) {
  final date = purchaseDate ?? DateTime(2026, 3, 1);
  return Product(
    id: id,
    name: 'Ürün $id',
    store: 'Mağaza',
    categoryId: categoryId,
    purchaseDate: date,
    amountValue: amountValue,
    amountCurrency: amountCurrency,
    warrantyMonths: 12,
    createdAt: date,
    updatedAt: date,
  );
}

void main() {
  group('computeSpendingByCategory', () {
    test('aynı kategorideki ürünleri toplar ve sayar', () {
      final products = [
        _product(id: 'p1', categoryId: 'electronics', amountValue: 1000),
        _product(id: 'p2', categoryId: 'electronics', amountValue: 500),
        _product(id: 'p3', categoryId: 'appliance', amountValue: 2000),
      ];

      final result = computeSpendingByCategory(products);

      expect(result, hasLength(1)); // tek para birimi: TRY
      final tryBlock = result.single;
      expect(tryBlock.currency, 'TRY');
      expect(tryBlock.total, 3500);
      expect(tryBlock.itemCount, 3);

      final electronics = tryBlock.categories.firstWhere(
        (c) => c.categoryId == 'electronics',
      );
      expect(electronics.total, 1500);
      expect(electronics.itemCount, 2);

      final appliance = tryBlock.categories.firstWhere(
        (c) => c.categoryId == 'appliance',
      );
      expect(appliance.total, 2000);
      expect(appliance.itemCount, 1);
    });

    test('kategorileri toplama göre azalan sırada döner', () {
      final products = [
        _product(id: 'p1', categoryId: 'toys', amountValue: 100),
        _product(id: 'p2', categoryId: 'electronics', amountValue: 5000),
        _product(id: 'p3', categoryId: 'furniture', amountValue: 1000),
      ];

      final result = computeSpendingByCategory(products);
      final order = result.single.categories.map((c) => c.categoryId).toList();

      expect(order, ['electronics', 'furniture', 'toys']);
    });

    test('FARKLI PARA BİRİMLERİNİ ASLA KARIŞTIRMAZ — ayrı bloklarda kalır', () {
      final products = [
        _product(
          id: 'p1',
          categoryId: 'electronics',
          amountValue: 1000,
          amountCurrency: 'TRY',
        ),
        _product(
          id: 'p2',
          categoryId: 'electronics',
          amountValue: 500,
          amountCurrency: 'USD',
        ),
        _product(
          id: 'p3',
          categoryId: 'jewelry',
          amountValue: 200,
          amountCurrency: 'EUR',
        ),
      ];

      final result = computeSpendingByCategory(products);

      expect(result, hasLength(3));
      final try_ = result.firstWhere((b) => b.currency == 'TRY');
      final usd = result.firstWhere((b) => b.currency == 'USD');
      final eur = result.firstWhere((b) => b.currency == 'EUR');

      expect(try_.total, 1000);
      expect(usd.total, 500);
      expect(eur.total, 200);
      // Hiçbir blok toplamı diğer para birimlerinin tutarını içermemeli.
      expect(try_.total, isNot(1700));
    });

    test('TRY blok listesinde her zaman ilk sırada olur', () {
      final products = [
        _product(
          id: 'p1',
          categoryId: 'electronics',
          amountValue: 1,
          amountCurrency: 'USD',
        ),
        _product(
          id: 'p2',
          categoryId: 'electronics',
          amountValue: 1,
          amountCurrency: 'EUR',
        ),
        _product(
          id: 'p3',
          categoryId: 'electronics',
          amountValue: 1,
          amountCurrency: 'TRY',
        ),
      ];

      final result = computeSpendingByCategory(products);
      expect(result.first.currency, 'TRY');
    });

    test('year filtresi yalnız o yılın ürünlerini dahil eder', () {
      final products = [
        _product(
          id: 'p1',
          categoryId: 'electronics',
          amountValue: 1000,
          purchaseDate: DateTime(2025, 6, 1),
        ),
        _product(
          id: 'p2',
          categoryId: 'electronics',
          amountValue: 2000,
          purchaseDate: DateTime(2026, 1, 1),
        ),
      ];

      final result2025 = computeSpendingByCategory(products, year: 2025);
      expect(result2025.single.total, 1000);
      expect(result2025.single.itemCount, 1);

      final result2026 = computeSpendingByCategory(products, year: 2026);
      expect(result2026.single.total, 2000);

      final resultAll = computeSpendingByCategory(products);
      expect(resultAll.single.total, 3000);
    });

    test('boş liste için boş sonuç döner', () {
      expect(computeSpendingByCategory(const []), isEmpty);
    });

    test('bir yılda hiç ürün yoksa boş sonuç döner', () {
      final products = [
        _product(
          id: 'p1',
          categoryId: 'electronics',
          amountValue: 1000,
          purchaseDate: DateTime(2025, 1, 1),
        ),
      ];
      expect(computeSpendingByCategory(products, year: 1999), isEmpty);
    });
  });

  group('distinctPurchaseYears', () {
    test('yılları tekil ve en yeni önce sıralar', () {
      final products = [
        _product(
          id: 'p1',
          categoryId: 'electronics',
          amountValue: 1,
          purchaseDate: DateTime(2024, 5, 1),
        ),
        _product(
          id: 'p2',
          categoryId: 'electronics',
          amountValue: 1,
          purchaseDate: DateTime(2026, 1, 1),
        ),
        _product(
          id: 'p3',
          categoryId: 'electronics',
          amountValue: 1,
          purchaseDate: DateTime(2024, 11, 1),
        ),
      ];

      expect(distinctPurchaseYears(products), [2026, 2024]);
    });

    test('boş liste için boş liste döner', () {
      expect(distinctPurchaseYears(const []), isEmpty);
    });
  });
}
