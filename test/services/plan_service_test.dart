import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/data/product_repository.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/services/plan_service.dart';

class _FakeRepository implements ProductRepository {
  final List<Product> products;

  _FakeRepository(this.products);

  @override
  Stream<List<Product>> watchProducts() => Stream.value(products);

  @override
  Future<void> addProduct(Product product) async {}

  @override
  Future<void> deleteProduct(String id) async {}

  @override
  Future<void> updateNotificationPrefs(
    String id,
    NotificationPrefs prefs,
  ) async {}

  @override
  Future<void> updateReceiptDocument(
    String id, {
    required String storagePath,
    required String mimeType,
  }) async {}

  @override
  Future<void> updateMaintenance(
    String id, {
    required int? maintenanceIntervalMonths,
    required DateTime? lastMaintenanceAt,
  }) async {}

  @override
  Future<void> updateProduct(Product product) async {}
}

Product _product(String id) => Product(
  id: id,
  name: 'Ürün $id',
  store: 'Mağaza',
  categoryId: 'electronics',
  purchaseDate: DateTime(2026, 1, 1),
  amountValue: 100,
  warrantyMonths: 12,
  createdAt: DateTime(2026, 1, 1),
  updatedAt: DateTime(2026, 1, 1),
);

void main() {
  test('sabitler: ücretsiz limit 15, yaklaşma eşiği 13', () {
    expect(PlanService.freeProductLimit, 15);
    expect(PlanService.nearLimitWarningThreshold, 13);
  });

  test('14 ürün: limitte değil, ekleyebilir', () async {
    final repository = _FakeRepository(
      List.generate(14, (i) => _product('p$i')),
    );
    final service = PlanService(repository: repository);

    final status = await service.watchStatus().first;

    expect(status.activeProductCount, 14);
    expect(status.isPro, isFalse);
    expect(status.isAtLimit, isFalse);
  });

  test('15 ürün: limitte, paywall gerekir', () async {
    final repository = _FakeRepository(
      List.generate(15, (i) => _product('p$i')),
    );
    final service = PlanService(repository: repository);

    final status = await service.watchStatus().first;

    expect(status.activeProductCount, 15);
    expect(status.isAtLimit, isTrue);
  });

  test('16 ürün (limit üstü, eski kullanıcı): hâlâ limitte sayılır', () async {
    final repository = _FakeRepository(
      List.generate(16, (i) => _product('p$i')),
    );
    final service = PlanService(repository: repository);

    final status = await service.watchStatus().first;

    expect(status.isAtLimit, isTrue);
  });

  test('0 ürün: limitte değil', () async {
    final service = PlanService(repository: _FakeRepository(const []));

    final status = await service.watchStatus().first;

    expect(status.activeProductCount, 0);
    expect(status.isAtLimit, isFalse);
  });

  test('watchStatus, repository akışındaki her değişikliği yansıtır', () async {
    final controller = _StreamRepository();
    final service = PlanService(repository: controller);

    final statuses = <PlanStatus>[];
    final sub = service.watchStatus().listen(statuses.add);

    controller.emit(List.generate(5, (i) => _product('a$i')));
    controller.emit(List.generate(15, (i) => _product('b$i')));
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();

    expect(statuses.length, 2);
    expect(statuses[0].activeProductCount, 5);
    expect(statuses[0].isAtLimit, isFalse);
    expect(statuses[1].activeProductCount, 15);
    expect(statuses[1].isAtLimit, isTrue);
  });
}

class _StreamRepository implements ProductRepository {
  final _controller = StreamController<List<Product>>.broadcast();

  void emit(List<Product> products) => _controller.add(products);

  @override
  Stream<List<Product>> watchProducts() => _controller.stream;

  @override
  Future<void> addProduct(Product product) async {}

  @override
  Future<void> deleteProduct(String id) async {}

  @override
  Future<void> updateNotificationPrefs(
    String id,
    NotificationPrefs prefs,
  ) async {}

  @override
  Future<void> updateReceiptDocument(
    String id, {
    required String storagePath,
    required String mimeType,
  }) async {}

  @override
  Future<void> updateMaintenance(
    String id, {
    required int? maintenanceIntervalMonths,
    required DateTime? lastMaintenanceAt,
  }) async {}

  @override
  Future<void> updateProduct(Product product) async {}
}
