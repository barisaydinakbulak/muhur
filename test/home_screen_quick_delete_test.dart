import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/data/product_repository.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/home_screen.dart';
import 'package:muhur/services/analytics_service.dart';
import 'package:muhur/theme/app_theme.dart';

import 'support/fake_auth_service.dart';

/// Kasa listesindeki ürün satırına basılı tutunca açılan hızlı silme paneli
/// içindir (saha isteği, 2026-08-21): kullanıcı detay ekranına girmeden
/// ürünü silebilmeli, ama YIKICI eylem yine de mevcut onay dialog'undan
/// (`deleteProductTitle`/`deleteProductBody`) geçmeli.
class _FakeRepository implements ProductRepository {
  final List<Product> products;
  final List<String> deleted = [];
  Object? failWith;

  _FakeRepository(this.products);

  @override
  Stream<List<Product>> watchProducts() => Stream.value(products);

  @override
  Future<void> addProduct(Product product) async {}

  @override
  Future<void> deleteProduct(String id) async {
    if (failWith != null) throw failWith!;
    deleted.add(id);
  }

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

Product _product({String id = 'p1', String name = 'Buzdolabı'}) {
  final now = DateTime.now();
  return Product(
    id: id,
    name: name,
    store: 'Test Mağaza',
    categoryId: 'electronics',
    purchaseDate: now.subtract(const Duration(days: 30)),
    amountValue: 1000,
    warrantyMonths: 24,
    createdAt: now,
    updatedAt: now,
  );
}

Future<void> _pumpHome(
  WidgetTester tester,
  ProductRepository repository, {
  AnalyticsService? analyticsService,
}) async {
  tester.view.physicalSize = const Size(400, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.light,
      home: HomeScreen(
        repository: repository,
        authService: fakeAuthService(),
        analyticsService: analyticsService,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Ürün satırına basılı tutunca hızlı eylem paneli açılır (Sil seçeneği)',
    (tester) async {
      final repository = _FakeRepository([_product()]);
      await _pumpHome(tester, repository);

      expect(find.byKey(const Key('productQuickDeleteAction')), findsNothing);

      await tester.longPress(find.text('Buzdolabı'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('productQuickDeleteAction')), findsOneWidget);
      // Panelin kendisi silmiyor — onay dialog'u henüz açılmadı.
      expect(repository.deleted, isEmpty);
    },
  );

  testWidgets(
    'Panelde Sil, ardından onay dialogunda Sil seçilince deleteProduct çağrılır',
    (tester) async {
      final repository = _FakeRepository([_product(id: 'p7')]);
      await _pumpHome(tester, repository);

      await tester.longPress(find.text('Buzdolabı'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('productQuickDeleteAction')));
      await tester.pumpAndSettle();

      // Detay ekranındakiyle AYNI onay dialog'u.
      expect(find.text('Ürünü sil'), findsOneWidget);
      expect(repository.deleted, isEmpty);

      await tester.tap(find.text('Sil').last);
      await tester.pumpAndSettle();

      expect(repository.deleted, ['p7']);
    },
  );

  testWidgets(
    'Hızlı silme onaylanınca detay ekranındakiyle AYNI analitik olayı '
    '(product_deleted) tetiklenir (denetci bulgusu, 2026-08-21)',
    (tester) async {
      final repository = _FakeRepository([_product(id: 'p9')]);
      final loggedEvents = <String>[];
      final analytics = AnalyticsService(
        logEvent: (name, parameters) async {
          loggedEvents.add(name);
        },
      );
      await _pumpHome(tester, repository, analyticsService: analytics);

      await tester.longPress(find.text('Buzdolabı'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('productQuickDeleteAction')));
      await tester.pumpAndSettle();

      expect(loggedEvents, isEmpty);

      await tester.tap(find.text('Sil').last);
      await tester.pumpAndSettle();

      expect(repository.deleted, ['p9']);
      expect(loggedEvents, contains('product_deleted'));
    },
  );

  testWidgets('Onay dialogunda Vazgeç seçilirse silme çağrılmaz', (
    tester,
  ) async {
    final repository = _FakeRepository([_product()]);
    await _pumpHome(tester, repository);

    await tester.longPress(find.text('Buzdolabı'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('productQuickDeleteAction')));
    await tester.pumpAndSettle();

    expect(find.text('Ürünü sil'), findsOneWidget);

    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();

    expect(repository.deleted, isEmpty);
    // Dialog kapandı, ürün hâlâ listede.
    expect(find.text('Buzdolabı'), findsOneWidget);
  });

  testWidgets('Silme başarısız olursa deleteFailed mesajı gösterilir', (
    tester,
  ) async {
    final repository = _FakeRepository([_product()])
      ..failWith = Exception('ağ hatası');
    await _pumpHome(tester, repository);

    await tester.longPress(find.text('Buzdolabı'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('productQuickDeleteAction')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sil').last);
    await tester.pumpAndSettle();

    expect(repository.deleted, isEmpty);
    expect(find.textContaining('Silinemedi'), findsOneWidget);
  });
}
