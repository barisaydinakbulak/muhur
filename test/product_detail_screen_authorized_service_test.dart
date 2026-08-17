import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/data/product_repository.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/product_detail_screen.dart';
import 'package:muhur/services/service_links_service.dart';
import 'package:muhur/theme/app_theme.dart';

/// "Yetkili servis" satırının ürün detayına kablolanmasını doğrular —
/// [ServiceLinksService] kendi başına `test/services/service_links_service
/// _test.dart`da test edilir; burada yalnız "marka -> satır" bağlantısı ve
/// eşleşen/eşleşmeyen/markasız durumlar doğrulanır.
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
}

Product _product({String? brand = 'LG'}) {
  final now = DateTime.now();
  return Product(
    id: 'p1',
    name: 'Buzdolabı',
    brand: brand,
    store: 'Vatan',
    categoryId: 'appliance',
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
  Future<bool> Function(Uri uri)? openExternalLink,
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
      theme: AppTheme.light,
      home: ProductDetailScreen(
        product: product,
        repository: _FakeRepository(),
        openExternalLink: openExternalLink,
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

  testWidgets('Eşleşen marka (telefonsuz): satır gerçek servis URL\'ini açar', (
    tester,
  ) async {
    Uri? opened;
    await _pumpScreen(
      tester,
      product: _product(brand: 'LG'),
      openExternalLink: (uri) async {
        opened = uri;
        return true;
      },
    );
    await tester.pump();

    expect(find.text('YETKİLİ SERVİS'), findsOneWidget);
    expect(find.text('LG yetkili servis sayfası'), findsOneWidget);
    // Telefon yok -> ikinci (arama) satırı gösterilmemeli.
    expect(find.byIcon(Icons.call_outlined), findsNothing);

    await tester.tap(find.text('LG yetkili servis sayfası'));
    await tester.pumpAndSettle();

    expect(opened, Uri.parse('https://www.lg.com/tr/destek/garanti/'));
  });

  testWidgets(
    'Eşleşen marka (telefonlu): arama satırı da gösterilir ve tel: açar',
    (tester) async {
      Uri? opened;
      await _pumpScreen(
        tester,
        product: _product(brand: 'Bosch'),
        openExternalLink: (uri) async {
          opened = uri;
          return true;
        },
      );
      await tester.pump();

      expect(find.text('Bosch yetkili servis sayfası'), findsOneWidget);
      expect(find.text('Ara: 444 2474'), findsOneWidget);

      await tester.tap(find.text('Ara: 444 2474'));
      await tester.pumpAndSettle();

      expect(opened, Uri(scheme: 'tel', path: '444 2474'));
    },
  );

  testWidgets(
    'Eşleşmeyen marka: satır kaybolmaz, Google aramasına düşer, metin farklıdır',
    (tester) async {
      Uri? opened;
      await _pumpScreen(
        tester,
        product: _product(brand: 'Beko'),
        openExternalLink: (uri) async {
          opened = uri;
          return true;
        },
      );
      await tester.pump();

      expect(find.text('YETKİLİ SERVİS'), findsOneWidget);
      expect(find.text('Beko yetkili servisini ara'), findsOneWidget);
      // Eşleşen durumun metniyle KARIŞMAMALI.
      expect(find.text('Beko yetkili servis sayfası'), findsNothing);

      await tester.tap(find.text('Beko yetkili servisini ara'));
      await tester.pumpAndSettle();

      expect(
        opened,
        Uri.parse('https://www.google.com/search?q=Beko+yetkili+servis'),
      );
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

  testWidgets('Açma başarısız dönerse (openUrl false) SnackBar gösterilir', (
    tester,
  ) async {
    await _pumpScreen(
      tester,
      product: _product(brand: 'LG'),
      openExternalLink: (uri) async => false,
    );
    await tester.pump();

    await tester.tap(find.text('LG yetkili servis sayfası'));
    await tester.pumpAndSettle();

    expect(find.text('Açılamadı'), findsOneWidget);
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
}
