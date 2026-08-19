import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/data/product_repository.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/services/plan_service.dart';
import 'package:muhur/services/revenuecat_service.dart';
import 'package:purchases_flutter/purchases_flutter.dart' show Package;

/// `checkIsPro()` sonucunu sabitlemek için — gerçek [RevenueCatService] key
/// boşken zaten hep `false` döner, bu sahte sınıf "key dolduğunda `isPro`
/// gerçekten akışa yansır mı" mimarisini test etmek için var.
class _FakeRevenueCatService implements RevenueCatService {
  final bool isPro;

  const _FakeRevenueCatService({required this.isPro});

  @override
  Future<void> configure() async {}

  @override
  Future<bool> checkIsPro({String entitlementId = 'pro'}) async => isPro;

  @override
  Future<ProOfferings> getOfferings() async => const ProOfferings();

  @override
  Future<ProEntitlementStatus?> getProEntitlement({
    String entitlementId = RevenueCatService.entitlementId,
  }) async => null;

  @override
  Future<ActiveProPlan?> getActiveProPlan({
    String entitlementId = RevenueCatService.entitlementId,
  }) async => null;

  @override
  Future<bool> purchasePackage(Package package) async => false;

  @override
  Future<bool> purchasePlanChange(
    Package package, {
    required String oldProductId,
  }) async => false;

  @override
  Future<bool> restorePurchases() async => false;

  @override
  Future<bool> syncIdentity({required String? linkedUid}) async => false;
}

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
  Future<void> updateMaintenanceReminders(
    String id,
    List<MaintenanceReminder> reminders,
  ) async {}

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
  // `cachedEntitlementActive` ve test override'ı `static` — testler arası
  // sızmasın diye her testten sonra sıfırlanır (bkz. `plan_service.dart`
  // yorumu: tüm ekranlar aynı gerçek kaynağı paylaşsın diye örnek değil
  // sınıf alanı).
  tearDown(() {
    PlanService.cachedEntitlementActive = null;
    PlanService.debugIsAccountLinkedOverride = null;
  });

  test('sabitler: ücretsiz limit 2, yaklaşma eşiği 13', () {
    expect(PlanService.freeProductLimit, 2);
    expect(PlanService.nearLimitWarningThreshold, 13);
  });

  test('1 ürün: limitte değil, ekleyebilir', () async {
    final repository = _FakeRepository(
      List.generate(1, (i) => _product('p$i')),
    );
    final service = PlanService(repository: repository);

    final status = await service.watchStatus().first;

    expect(status.activeProductCount, 1);
    expect(status.isPro, isFalse);
    expect(status.isAtLimit, isFalse);
  });

  test('2 ürün: limitte, paywall gerekir', () async {
    final repository = _FakeRepository(
      List.generate(2, (i) => _product('p$i')),
    );
    final service = PlanService(repository: repository);

    final status = await service.watchStatus().first;

    expect(status.activeProductCount, 2);
    expect(status.isAtLimit, isTrue);
  });

  test('3 ürün (limit üstü, eski kullanıcı): hâlâ limitte sayılır', () async {
    final repository = _FakeRepository(
      List.generate(3, (i) => _product('p$i')),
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

    controller.emit(List.generate(1, (i) => _product('a$i')));
    controller.emit(List.generate(2, (i) => _product('b$i')));
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();

    expect(statuses.length, 2);
    expect(statuses[0].activeProductCount, 1);
    expect(statuses[0].isAtLimit, isFalse);
    expect(statuses[1].activeProductCount, 2);
    expect(statuses[1].isAtLimit, isTrue);
  });

  test(
    'watchStatus() isPro her zaman false döner (RevenueCat sorgusu bilinçli olarak '
    'akışa gömülmedi — bkz. plan_service.dart watchStatus() yorumu)',
    () async {
      final service = PlanService(
        repository: _FakeRepository([_product('p0')]),
        revenueCatService: const _FakeRevenueCatService(isPro: true),
      );

      final status = await service.watchStatus().first;

      expect(status.isPro, isFalse);
    },
  );

  test(
    'varsayılan RevenueCatService key boşken checkIsPro() false döner (davranış bugünkü gibi)',
    () async {
      final service = PlanService(
        repository: _FakeRepository([_product('p0')]),
      );

      expect(await service.checkIsPro(), isFalse);
    },
  );

  test(
    'RevenueCatService enjekte edilip checkIsPro() true dönebilir (mimari testi)',
    () async {
      final service = PlanService(
        repository: _FakeRepository([_product('p0')]),
        revenueCatService: const _FakeRevenueCatService(isPro: true),
      );

      expect(await service.checkIsPro(), isTrue);
    },
  );

  group(
    'cachedEntitlementActive (static ham önbellek) + isPro (merkezî karar)',
    () {
      test('başlangıçta null — watchStatus() bunu false sayar', () async {
        expect(PlanService.cachedEntitlementActive, isNull);

        final service = PlanService(
          repository: _FakeRepository([_product('p0')]),
        );
        final status = await service.watchStatus().first;

        expect(status.isPro, isFalse);
      });

      test('entitlement aktif + hesap Google\'a bağlı iken watchStatus() '
          'isPro:true döner — YENİ bir PlanService örneği bile aynı önbelleği '
          'okur (home/profile ekranları kendi örneğini kurar, static olması bu '
          'yüzden şart)', () async {
        PlanService.cachedEntitlementActive = true;
        PlanService.debugIsAccountLinkedOverride = () => true;

        final service = PlanService(
          repository: _FakeRepository([_product('p0')]),
        );
        final status = await service.watchStatus().first;

        expect(status.isPro, isTrue);
        expect(status.isAtLimit, isFalse);
      });

      test(
        'İŞ KURALI (2026-08-19): entitlement aktif ama kullanıcı misafir '
        '(anonim) — isPro HER ZAMAN false; watchStatus() da false akıtır',
        () async {
          PlanService.cachedEntitlementActive = true;
          PlanService.debugIsAccountLinkedOverride = () => false;

          expect(PlanService.isPro, isFalse);

          final service = PlanService(
            repository: _FakeRepository([_product('p0')]),
          );
          final status = await service.watchStatus().first;
          expect(status.isPro, isFalse);
        },
      );

      test(
        'misafirken Google\'a bağlanma anı: aynı önbellekle isPro false→true '
        'döner (getter auth durumunu her okumada canlı değerlendirir)',
        () {
          PlanService.cachedEntitlementActive = true;
          var linked = false;
          PlanService.debugIsAccountLinkedOverride = () => linked;

          expect(PlanService.isPro, isFalse);
          linked = true;
          expect(PlanService.isPro, isTrue);
        },
      );

      test('entitlement yokken hesap bağlı olsa da isPro false', () {
        PlanService.cachedEntitlementActive = false;
        PlanService.debugIsAccountLinkedOverride = () => true;

        expect(PlanService.isPro, isFalse);
      });

      test(
        'Firebase başlatılmamış test ortamında (override yok) güvenli taraf: '
        'entitlement aktif olsa bile isPro false',
        () {
          PlanService.cachedEntitlementActive = true;

          expect(PlanService.isPro, isFalse);
        },
      );

      test(
        'refreshCachedIsPro() enjekte edilen RevenueCatService sonucunu yazar',
        () async {
          await PlanService.refreshCachedIsPro(
            revenueCatService: const _FakeRevenueCatService(isPro: true),
          );

          expect(PlanService.cachedEntitlementActive, isTrue);
        },
      );

      test('refreshCachedIsPro() varsayılan RevenueCatService ile false yazar '
          '(platform kanalı yok)', () async {
        await PlanService.refreshCachedIsPro();

        expect(PlanService.cachedEntitlementActive, isFalse);
      });
    },
  );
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
  Future<void> updateMaintenanceReminders(
    String id,
    List<MaintenanceReminder> reminders,
  ) async {}

  @override
  Future<void> updateProduct(Product product) async {}
}
