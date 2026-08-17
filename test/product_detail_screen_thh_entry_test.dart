import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/data/product_repository.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/product_detail_screen.dart';
import 'package:muhur/screens/thh_petition_screen.dart';
import 'package:muhur/theme/app_theme.dart';

/// Ürün detayındaki "THH dilekçe taslağı oluştur" düğmesinin
/// [ThhPetitionScreen]'i açtığını doğrular — ekranın kendi davranışı
/// `test/screens/thh_petition_screen_test.dart`da ayrıca test edilir.
class _FakeRepository implements ProductRepository {
  @override
  Stream<List<Product>> watchProducts() => Stream.value(const []);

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

Product _product() {
  final now = DateTime.now();
  return Product(
    id: 'p1',
    name: 'Buzdolabı',
    brand: 'LG',
    store: 'Vatan',
    categoryId: 'appliance',
    purchaseDate: now,
    amountValue: 25000,
    warrantyMonths: 24,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  testWidgets(
    '"THH dilekçe taslağı oluştur" dokununca ThhPetitionScreen aynı ürünle açılır',
    (tester) async {
      tester.view.physicalSize = const Size(400, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: ProductDetailScreen(
            product: _product(),
            repository: _FakeRepository(),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('THH dilekçe taslağı oluştur'), findsOneWidget);
      await tester.tap(find.text('THH dilekçe taslağı oluştur'));
      await tester.pumpAndSettle();

      expect(find.byType(ThhPetitionScreen), findsOneWidget);
      final screen = tester.widget<ThhPetitionScreen>(
        find.byType(ThhPetitionScreen),
      );
      expect(screen.product.id, 'p1');
      expect(find.text('THH Dilekçe Taslağı'), findsOneWidget);
    },
  );
}
