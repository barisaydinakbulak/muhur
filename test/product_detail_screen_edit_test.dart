import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/data/product_repository.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/edit_product_screen.dart';
import 'package:muhur/screens/product_detail_screen.dart';
import 'package:muhur/theme/app_theme.dart';

/// AppBar'daki "Düzenle" kalem ikonunun [EditProductScreen]'i doğru ürünle
/// açtığını, kaydedince detay ekranının yerel [Product] kopyasını
/// güncellediğini ve iptalde HİÇBİR ŞEYİN değişmediğini doğrular. Ekranın
/// KENDİ alan/doğrulama davranışı `test/screens/edit_product_screen_test.dart`da.
class _FakeRepository implements ProductRepository {
  final List<Product> updated = [];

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
  Future<void> updateProduct(Product product) async {
    updated.add(product);
  }
}

Product _product() {
  final now = DateTime(2024, 3, 10);
  return Product(
    id: 'p1',
    name: 'iPhone 15',
    brand: 'Apple',
    store: 'Apple Store',
    categoryId: 'electronics',
    purchaseDate: now,
    amountValue: 46999,
    warrantyMonths: 12,
    createdAt: now,
    updatedAt: now,
  );
}

Future<void> _pumpScreen(
  WidgetTester tester, {
  required Product product,
  required ProductRepository repository,
}) {
  return tester.pumpWidget(
    MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.light,
      home: ProductDetailScreen(product: product, repository: repository),
    ),
  );
}

void main() {
  testWidgets(
    'AppBar\'da düzenle ikonu var, dokununca EditProductScreen doğru ürünle açılır',
    (tester) async {
      final repository = _FakeRepository();
      await _pumpScreen(tester, product: _product(), repository: repository);
      await tester.pump();

      await tester.tap(find.byIcon(Icons.edit_outlined));
      await tester.pumpAndSettle();

      expect(find.byType(EditProductScreen), findsOneWidget);
      final screen = tester.widget<EditProductScreen>(
        find.byType(EditProductScreen),
      );
      expect(screen.product.id, 'p1');
      // Push edilen ekranın kendi Scaffold'u/AppBar'ı var (bilinen hata
      // sınıfı: Material atası eksikse tema gelmez).
      expect(find.text('Ürün Düzenle'), findsOneWidget);
    },
  );

  testWidgets(
    'Düzenleyip kaydedince detay ekranı güncel veriyi (isim + tutar) gösterir',
    (tester) async {
      final repository = _FakeRepository();
      await _pumpScreen(tester, product: _product(), repository: repository);
      await tester.pump();

      await tester.tap(find.byIcon(Icons.edit_outlined));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextFormField).at(0),
        'iPhone 15 Pro Max',
      );
      await tester.enterText(find.byType(TextFormField).at(2), '59999');
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();

      // Detay ekranına geri dönülmeli, EditProductScreen kapanmalı.
      expect(find.byType(EditProductScreen), findsNothing);
      expect(find.text('iPhone 15 Pro Max'), findsWidgets);
      expect(find.textContaining('₺59.999'), findsOneWidget);
      expect(repository.updated, hasLength(1));
    },
  );

  testWidgets(
    'Geri tuşuyla iptal edilirse detay ekranı DEĞİŞMEDEN kalır, repository çağrılmaz',
    (tester) async {
      final repository = _FakeRepository();
      await _pumpScreen(tester, product: _product(), repository: repository);
      await tester.pump();

      await tester.tap(find.byIcon(Icons.edit_outlined));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextFormField).at(0),
        'Yazılan ama kaydedilmeyecek isim',
      );
      // `tester.pageBack()` İngilizce "Back" tooltip'ine güvenir; locale
      // 'tr' olduğundan yerelleştirilmiş metin farklıdır ("Geri") — platform/
      // dilden bağımsız `BackButtonIcon` hedef alınır (bkz.
      // edit_product_screen_test.dart'taki aynı gerekçe).
      await tester.tap(find.byType(BackButtonIcon));
      await tester.pumpAndSettle();

      expect(find.byType(EditProductScreen), findsNothing);
      expect(find.text('iPhone 15'), findsWidgets);
      expect(find.text('Yazılan ama kaydedilmeyecek isim'), findsNothing);
      expect(repository.updated, isEmpty);
    },
  );
}
