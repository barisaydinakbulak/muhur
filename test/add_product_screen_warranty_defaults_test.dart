import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/data/product_repository.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/models/parsed_receipt.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/add_product_screen.dart';
import 'package:muhur/services/warranty_defaults_service.dart';
import 'package:muhur/theme/app_theme.dart';

/// Marka+kategori garanti tablosunun onay/manuel ekleme ekranına
/// entegrasyonunu test eder. Gerçek `assets/data/warranty_defaults.json`
/// içeriğine bağımlı olmamak için sahte kayıtlar enjekte edilir
/// (`loadFromEntries`) — tablo verisi değişse de bu testler bozulmaz.
class _FakeRepository implements ProductRepository {
  final List<Product> added = [];

  @override
  Stream<List<Product>> watchProducts() => Stream.value(const []);

  @override
  Future<void> addProduct(Product product) async {
    added.add(product);
  }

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

const _fakeEntries = [
  WarrantyDefaultEntry(
    brand: 'TestMarka',
    brandNormalized: 'testmarka',
    category: 'electronics',
    months: 30,
    source: 'https://example.com/testmarka-garanti',
    note: 'Test amaçlı sahte kayıt.',
    verifiedAt: '2026-01-01',
  ),
];

/// "Detaylar (opsiyonel)" bölümü (marka alanının bulunduğu yer) varsayılan
/// test viewport'unda sliver dışına düşüyor — ekranı uzatarak görünür kılar.
Future<void> _pumpAddProductScreen(
  WidgetTester tester, {
  required Widget home,
  ThemeData? theme,
  Size size = const Size(400, 1400),
  TextScaler textScaler = TextScaler.noScaling,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(size: size, textScaler: textScaler),
      child: MaterialApp(
        theme: theme ?? AppTheme.light,
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    ),
  );
  await tester.pump();
}

Future<void> _expandDetailsAndEnterBrand(
  WidgetTester tester,
  String brand,
) async {
  await tester.tap(find.text('Detaylar (opsiyonel)'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextFormField).at(4), brand);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    WarrantyDefaultsService.instance.loadFromEntries(_fakeEntries);
  });

  testWidgets(
    'Marka tablo ile eşleşince garanti alanı otomatik dolar ve bilgi notu gösterilir',
    (tester) async {
      await _pumpAddProductScreen(
        tester,
        home: AddProductScreen(repository: _FakeRepository()),
      );

      // Varsayılan kategori Elektronik — tablo eşleşmesi bekleniyor.
      await _expandDetailsAndEnterBrand(tester, 'TestMarka');

      expect(find.text('30'), findsOneWidget);
      expect(find.text('TestMarka standart garantisi: 30 ay'), findsOneWidget);
    },
  );

  testWidgets(
    'Marka tabloda yoksa kategori varsayılanı kullanılır, not gösterilmez',
    (tester) async {
      await _pumpAddProductScreen(
        tester,
        home: AddProductScreen(repository: _FakeRepository()),
      );

      await _expandDetailsAndEnterBrand(tester, 'Bilinmeyen Marka');

      expect(find.text('24'), findsOneWidget); // Elektronik varsayılanı
      expect(find.textContaining('standart garantisi'), findsNothing);
    },
  );

  testWidgets(
    'Kategori değişip tablo eşleşmesi kaybolunca not kaybolur ve alan yeni kategori varsayılanına döner',
    (tester) async {
      await _pumpAddProductScreen(
        tester,
        home: AddProductScreen(repository: _FakeRepository()),
      );

      await _expandDetailsAndEnterBrand(tester, 'TestMarka');
      expect(find.text('30'), findsOneWidget);

      // Mobilya kategorisinde TestMarka için tablo kaydı yok.
      await tester.tap(find.text('Mobilya'));
      await tester.pumpAndSettle();

      expect(find.text('12'), findsOneWidget); // Mobilya varsayılanı
      expect(find.textContaining('standart garantisi'), findsNothing);
    },
  );

  testWidgets(
    'Kullanıcı garanti alanını elle değiştirince bilgi notu kaybolur',
    (tester) async {
      await _pumpAddProductScreen(
        tester,
        home: AddProductScreen(repository: _FakeRepository()),
      );

      await _expandDetailsAndEnterBrand(tester, 'TestMarka');
      expect(find.text('TestMarka standart garantisi: 30 ay'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).at(3), '18');
      await tester.pumpAndSettle();

      expect(find.textContaining('standart garantisi'), findsNothing);
    },
  );

  testWidgets(
    'Belgeden okunan warranty_months her zaman öncelikli — tablo eşleşse bile üzerine yazmaz',
    (tester) async {
      final aiResult = ParsedReceipt(
        documentType: ReceiptDocumentType.receipt,
        store: 'Test Mağaza',
        product: const ParsedReceiptProduct(name: 'Ürün', brand: 'TestMarka'),
        purchaseDate: DateTime(2026, 1, 5),
        totalAmount: 100,
        currency: 'TRY',
        warrantyMonths: 99,
        category: 'electronics',
        otherItems: const [],
        confidence: const ParsedReceiptConfidence(
          store: 0.9,
          productName: 0.9,
          purchaseDate: 0.9,
          totalAmount: 0.9,
        ),
        model: 'claude-haiku-4-5',
      );

      await _pumpAddProductScreen(
        tester,
        home: AddProductScreen(
          repository: _FakeRepository(),
          aiResult: aiResult,
        ),
      );
      await tester.pumpAndSettle();

      // Belge 99 ay dedi — marka tabloda 30 ay olsa da 99 geçerli kalmalı.
      expect(find.text('99'), findsOneWidget);
      expect(find.textContaining('standart garantisi'), findsNothing);
    },
  );

  testWidgets(
    '360dp genişlikte, 1.3x textScaler ve koyu temada bilgi notuyla taşma olmadan render edilir',
    (tester) async {
      await _pumpAddProductScreen(
        tester,
        home: AddProductScreen(repository: _FakeRepository()),
        theme: AppTheme.dark,
        size: const Size(360, 1400),
        textScaler: const TextScaler.linear(1.3),
      );
      await tester.pump(const Duration(milliseconds: 50));

      await _expandDetailsAndEnterBrand(tester, 'TestMarka');
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(find.text('TestMarka standart garantisi: 30 ay'), findsOneWidget);
    },
  );
}
