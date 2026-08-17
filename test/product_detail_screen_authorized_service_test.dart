import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/data/product_repository.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/product_detail_screen.dart';
import 'package:muhur/screens/service_directory_screen.dart';
import 'package:muhur/services/service_links_service.dart';
import 'package:muhur/theme/app_theme.dart';

/// "Yetkili servis" satırının ürün detayına kablolanmasını doğrular —
/// satır artık siteyi/telefonu DOĞRUDAN AÇMAZ, dokununca [ServiceDirectoryScreen]'i
/// açar (marka desteği + WhatsApp + yakındaki servisler + resmî sayfa oradan
/// sunulur). [ServiceDirectoryScreen]'in KENDİ davranışı
/// `test/screens/service_directory_screen_test.dart`da ayrıca test edilir;
/// burada yalnız "satır -> doğru markayla ekranı açar" bağlantısı ve
/// eşleşen/eşleşmeyen/markasız durumlardaki etiket/görünürlük doğrulanır.
///
/// [ServiceLinksService.instance] paylaşılan bir singleton — bu dosya KENDİ
/// izolesinde çalıştığından (flutter test her dosyayı ayrı isolate'te
/// çalıştırır) [loadFromEntries] ile enjekte edilen sahte veri başka test
/// dosyalarını ETKİLEMEZ.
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

Product _product({
  String? brand = 'LG',
  String categoryId = 'appliance',
  String name = 'Buzdolabı',
}) {
  final now = DateTime.now();
  return Product(
    id: 'p1',
    name: name,
    brand: brand,
    store: 'Vatan',
    categoryId: categoryId,
    purchaseDate: now,
    amountValue: 25000,
    warrantyMonths: 24,
    createdAt: now,
    updatedAt: now,
  );
}

Future<void> _pumpScreen(
  WidgetTester tester, {
  required Product product,
  ThemeData? theme,
}) {
  tester.view.physicalSize = const Size(400, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  return tester.pumpWidget(
    MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: theme ?? AppTheme.light,
      home: ProductDetailScreen(
        product: product,
        repository: _FakeRepository(),
      ),
    ),
  );
}

void main() {
  setUp(() {
    // Her testte KONTROLLÜ, sabit bir tablo — gerçek asset'in içeriğine
    // (ör. hangi markalar var) bağımlı olmadan deterministik davranır.
    ServiceLinksService.instance.loadFromEntries(const [
      ServiceLinkEntry(
        brand: 'LG',
        brandNormalized: 'lg',
        serviceUrl: 'https://www.lg.com/tr/destek/garanti/',
        phone: '',
        verifiedAt: '2026-08-17',
      ),
      ServiceLinkEntry(
        brand: 'Bosch',
        brandNormalized: 'bosch',
        serviceUrl: 'https://www.bosch-homecomfort.com/tr/servis/',
        phone: '444 2474',
        verifiedAt: '2026-08-17',
      ),
    ]);
  });

  testWidgets(
    'Eşleşen marka: satıra dokununca ServiceDirectoryScreen doğru markayla açılır',
    (tester) async {
      await _pumpScreen(tester, product: _product(brand: 'LG'));
      await tester.pump();

      expect(find.text('YETKİLİ SERVİS'), findsOneWidget);
      expect(find.text('LG yetkili servis sayfası'), findsOneWidget);

      await tester.tap(find.text('LG yetkili servis sayfası'));
      await tester.pumpAndSettle();

      expect(find.byType(ServiceDirectoryScreen), findsOneWidget);
      final screen = tester.widget<ServiceDirectoryScreen>(
        find.byType(ServiceDirectoryScreen),
      );
      expect(screen.brand, 'LG');
      // Push edilen ekranın kendi Scaffold'u/AppBar'ı var — Material atası
      // eksik değil (bilinen hata sınıfı: siyah sayfa + tema gelmemesi).
      expect(find.text('LG Yetkili Servis'), findsOneWidget);
    },
  );

  testWidgets(
    'Eşleşmeyen marka: satır kaybolmaz, metin farklıdır, yine ServiceDirectoryScreen açar',
    (tester) async {
      await _pumpScreen(tester, product: _product(brand: 'Beko'));
      await tester.pump();

      expect(find.text('YETKİLİ SERVİS'), findsOneWidget);
      expect(find.text('Beko yetkili servisini ara'), findsOneWidget);
      // Eşleşen durumun metniyle KARIŞMAMALI.
      expect(find.text('Beko yetkili servis sayfası'), findsNothing);

      await tester.tap(find.text('Beko yetkili servisini ara'));
      await tester.pumpAndSettle();

      expect(find.byType(ServiceDirectoryScreen), findsOneWidget);
      final screen = tester.widget<ServiceDirectoryScreen>(
        find.byType(ServiceDirectoryScreen),
      );
      expect(screen.brand, 'Beko');
    },
  );

  testWidgets('Markasız üründe satır (ve başlığı) hiç gösterilmez', (
    tester,
  ) async {
    await _pumpScreen(tester, product: _product(brand: null));
    await tester.pump();

    expect(find.text('YETKİLİ SERVİS'), findsNothing);
    expect(find.textContaining('yetkili servis'), findsNothing);
  });

  testWidgets('Boş marka (yalnız boşluk) satırsız kabul edilir', (
    tester,
  ) async {
    await _pumpScreen(tester, product: _product(brand: '   '));
    await tester.pump();

    expect(find.text('YETKİLİ SERVİS'), findsNothing);
  });

  testWidgets(
    '360dp genişlikte, 1.3x textScaler ve koyu temada servis satırı taşma olmadan render edilir',
    (tester) async {
      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 900),
            textScaler: TextScaler.linear(1.3),
          ),
          child: MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.dark,
            home: ProductDetailScreen(
              product: _product(brand: 'Bosch'),
              repository: _FakeRepository(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(find.text('Bosch yetkili servis sayfası'), findsOneWidget);
    },
  );

  group('Kategori süzgeci — servis satırı yalnız dayanıklı malda görünür', () {
    testWidgets(
      'KRİTİK: "other" kategorili sarf malzemesinde (ör. Domestos Çamaşır '
      'Suyu) marka dolu olsa bile servis satırı GÖRÜNMEZ',
      (tester) async {
        await _pumpScreen(
          tester,
          product: _product(
            brand: 'Domestos',
            categoryId: 'other',
            name: 'Domestos Çamaşır Suyu',
          ),
        );
        await tester.pump();

        expect(find.text('YETKİLİ SERVİS'), findsNothing);
        expect(find.textContaining('yetkili servis'), findsNothing);
      },
    );

    testWidgets('"clothing" kategorili üründe de servis satırı GÖRÜNMEZ', (
      tester,
    ) async {
      await _pumpScreen(
        tester,
        product: _product(brand: 'Nike', categoryId: 'clothing'),
      );
      await tester.pump();

      expect(find.text('YETKİLİ SERVİS'), findsNothing);
    });

    testWidgets(
      '"electronics" kategorili dayanıklı malda servis satırı GÖRÜNÜR',
      (tester) async {
        await _pumpScreen(
          tester,
          product: _product(brand: 'LG', categoryId: 'electronics'),
        );
        await tester.pump();

        expect(find.text('YETKİLİ SERVİS'), findsOneWidget);
        expect(find.text('LG yetkili servis sayfası'), findsOneWidget);
      },
    );
  });
}
