import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/data/product_repository.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/home_screen.dart';
import 'package:muhur/theme/app_theme.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';

import '../support/fake_auth_service.dart';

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

/// [remainingWarrantyDays] tam olarak [remainingDays] gün çıkacak şekilde bir
/// satın alma tarihi arar — bkz. aynı yardımcının home_screen_content_test.dart
/// içindeki gerekçesi.
Product _product({
  required String id,
  required String name,
  required int remainingDays,
  int warrantyMonths = 12,
  String categoryId = 'electronics',
  String store = 'Test Mağaza',
  String? brand,
  String? model,
}) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  DateTime guess = today.subtract(
    Duration(days: warrantyMonths * 30 - remainingDays),
  );
  for (var i = 0; i < 400; i++) {
    final candidate = Product(
      id: id,
      name: name,
      store: store,
      brand: brand,
      model: model,
      categoryId: categoryId,
      purchaseDate: guess,
      amountValue: 1000,
      warrantyMonths: warrantyMonths,
      createdAt: now,
      updatedAt: now,
    );
    final diff = candidate.remainingWarrantyDays - remainingDays;
    if (diff == 0) return candidate;
    guess = guess.subtract(Duration(days: diff > 0 ? 1 : -1));
  }
  throw StateError('purchaseDate bulunamadı: $name');
}

Future<void> _pump(WidgetTester tester, List<Product> products) async {
  tester.view.physicalSize = const Size(400, 1800);
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(400, 1800);
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: HomeScreen(
        repository: _FakeRepository(products),
        authService: fakeAuthService(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  tearDown(() {});

  group('Kasa arama/filtre paneli', () {
    testWidgets('panel varsayılan kapalı, ikona dokununca açılır/kapanır', (
      tester,
    ) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final products = [
        _product(id: 'p1', name: 'Buzdolabı', remainingDays: 200),
      ];
      await _pump(tester, products);

      expect(find.byKey(const Key('vaultSearchField')), findsNothing);

      await tester.tap(find.byKey(const Key('vaultSearchToggle')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('vaultSearchField')), findsOneWidget);

      await tester.tap(find.byKey(const Key('vaultSearchToggle')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('vaultSearchField')), findsNothing);
    });

    testWidgets('arama metni ürün adı/mağaza/marka/model alanlarında eşleşir', (
      tester,
    ) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final products = [
        _product(id: 'p1', name: 'Akıllı Telefon', remainingDays: 200),
        _product(
          id: 'p2',
          name: 'Çamaşır Makinesi',
          remainingDays: 200,
          store: 'Vestel Mağazası',
        ),
        _product(
          id: 'p3',
          name: 'Laptop',
          remainingDays: 200,
          brand: 'Acer',
          model: 'Nitro 5',
        ),
      ];
      await _pump(tester, products);

      await tester.tap(find.byKey(const Key('vaultSearchToggle')));
      await tester.pumpAndSettle();

      // Ürün adında eşleşme.
      await tester.enterText(
        find.byKey(const Key('vaultSearchField')),
        'telefon',
      );
      await tester.pumpAndSettle();
      expect(find.text('Akıllı Telefon'), findsOneWidget);
      expect(find.text('Çamaşır Makinesi'), findsNothing);
      expect(find.text('Laptop'), findsNothing);

      // Mağaza adında eşleşme.
      await tester.enterText(
        find.byKey(const Key('vaultSearchField')),
        'vestel',
      );
      await tester.pumpAndSettle();
      expect(find.text('Çamaşır Makinesi'), findsOneWidget);
      expect(find.text('Akıllı Telefon'), findsNothing);

      // Marka/model alanında eşleşme.
      await tester.enterText(
        find.byKey(const Key('vaultSearchField')),
        'nitro',
      );
      await tester.pumpAndSettle();
      expect(find.text('Laptop'), findsOneWidget);
      expect(find.text('Çamaşır Makinesi'), findsNothing);
    });

    testWidgets(
      'kategori filtresi doğru ürünleri gösterir, tekrar dokununca temizlenir',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final products = [
          _product(
            id: 'p1',
            name: 'Buzdolabı',
            remainingDays: 200,
            categoryId: 'appliance',
          ),
          _product(
            id: 'p2',
            name: 'Kanepe',
            remainingDays: 200,
            categoryId: 'furniture',
          ),
        ];
        await _pump(tester, products);

        await tester.tap(find.byKey(const Key('vaultSearchToggle')));
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('vaultCategoryFilter_appliance')),
        );
        await tester.tap(
          find.byKey(const Key('vaultCategoryFilter_appliance')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Buzdolabı'), findsOneWidget);
        expect(find.text('Kanepe'), findsNothing);

        // Aynı çipe tekrar dokununca filtre temizlenir.
        await tester.tap(
          find.byKey(const Key('vaultCategoryFilter_appliance')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Buzdolabı'), findsOneWidget);
        expect(find.text('Kanepe'), findsOneWidget);
      },
    );

    testWidgets('garanti durumu filtresi (dolmuş/aktif) doğru çalışır', (
      tester,
    ) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      // NOT: kasıtlı olarak "yaklaşan" (0-30 gün) aralığında ürün YOK —
      // o aralık aynı zamanda her zaman görünen "YAKLAŞAN GARANTİLER"
      // şeridini de tetikler (bkz. _VaultContentState.build tasarım
      // kararı yorumu), bu da aynı ada iki eşleşme (şerit + liste)
      // doğurup metin bazlı bu testi anlamsızlaştırırdı.
      final products = [
        _product(id: 'p1', name: 'Dolmuş Ürün', remainingDays: -5),
        _product(id: 'p2', name: 'Aktif Ürün', remainingDays: 200),
      ];
      await _pump(tester, products);

      await tester.tap(find.byKey(const Key('vaultSearchToggle')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('vaultWarrantyFilter_expired')),
      );
      await tester.tap(find.byKey(const Key('vaultWarrantyFilter_expired')));
      await tester.pumpAndSettle();
      expect(find.text('Dolmuş Ürün'), findsOneWidget);
      expect(find.text('Aktif Ürün'), findsNothing);

      await tester.ensureVisible(
        find.byKey(const Key('vaultWarrantyFilter_active')),
      );
      await tester.tap(find.byKey(const Key('vaultWarrantyFilter_active')));
      await tester.pumpAndSettle();
      expect(find.text('Aktif Ürün'), findsOneWidget);
      expect(find.text('Dolmuş Ürün'), findsNothing);
    });

    testWidgets(
      'garanti durumu "yaklaşan" filtresi seçiliyken sonuç rozeti doğru sayıyı gösterir',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final products = [
          _product(id: 'p1', name: 'Yaklaşan Ürün', remainingDays: 10),
          _product(id: 'p2', name: 'Aktif Ürün', remainingDays: 200),
        ];
        await _pump(tester, products);

        await tester.tap(find.byKey(const Key('vaultSearchToggle')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('vaultWarrantyFilter_upcoming')),
        );
        await tester.tap(find.byKey(const Key('vaultWarrantyFilter_upcoming')));
        await tester.pumpAndSettle();

        // Rozet TÜM ÜRÜNLER etiketinin yanında filtrelenmiş sayıyı (1)
        // gösterir — "Aktif Ürün" listeden elenmiş olmalı, üstteki şeritte
        // görünmese de (200 gün "yaklaşan" değil) ana listede olmamalı.
        expect(find.text('1'), findsOneWidget);
        expect(find.text('Aktif Ürün'), findsNothing);
      },
    );

    testWidgets('arama + kategori filtresi birlikte AND mantığıyla çalışır', (
      tester,
    ) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final products = [
        _product(
          id: 'p1',
          name: 'Akıllı Buzdolabı',
          remainingDays: 200,
          categoryId: 'appliance',
        ),
        _product(
          id: 'p2',
          name: 'Akıllı Telefon',
          remainingDays: 200,
          categoryId: 'electronics',
        ),
        _product(
          id: 'p3',
          name: 'Basit Fırın',
          remainingDays: 200,
          categoryId: 'appliance',
        ),
      ];
      await _pump(tester, products);

      await tester.tap(find.byKey(const Key('vaultSearchToggle')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('vaultSearchField')),
        'akıllı',
      );
      await tester.ensureVisible(
        find.byKey(const Key('vaultCategoryFilter_appliance')),
      );
      await tester.tap(find.byKey(const Key('vaultCategoryFilter_appliance')));
      await tester.pumpAndSettle();

      // Yalnız "akıllı" adında VE "appliance" kategorisinde olan kalmalı.
      expect(find.text('Akıllı Buzdolabı'), findsOneWidget);
      expect(find.text('Akıllı Telefon'), findsNothing);
      expect(find.text('Basit Fırın'), findsNothing);
    });

    testWidgets(
      'sonuç yoksa boş kasa değil ayrı "sonuç bulunamadı" durumu gösterilir',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final products = [
          _product(id: 'p1', name: 'Buzdolabı', remainingDays: 200),
        ];
        await _pump(tester, products);

        await tester.tap(find.byKey(const Key('vaultSearchToggle')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('vaultSearchField')),
          'hiçbirşeyleeşleşmeyenmetin',
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('vaultSearchEmptyState')), findsOneWidget);
        expect(find.text('Sonuç bulunamadı'), findsOneWidget);
        // Genel boş-kasa durumu (ürün yokken gösterilen) burada YANLIŞ mesajla
        // karışmamalı.
        expect(find.text('Kasanız henüz boş'), findsNothing);
      },
    );

    testWidgets(
      'paneli kapatınca arama/filtre sıfırlanır, tüm ürünler geri gelir',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final products = [
          _product(id: 'p1', name: 'Buzdolabı', remainingDays: 200),
          _product(id: 'p2', name: 'Kanepe', remainingDays: 200),
        ];
        await _pump(tester, products);

        await tester.tap(find.byKey(const Key('vaultSearchToggle')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('vaultSearchField')),
          'buzdolabı',
        );
        await tester.pumpAndSettle();
        expect(find.text('Kanepe'), findsNothing);

        await tester.tap(find.byKey(const Key('vaultSearchToggle')));
        await tester.pumpAndSettle();

        expect(find.text('Buzdolabı'), findsOneWidget);
        expect(find.text('Kanepe'), findsOneWidget);
      },
    );

    testWidgets(
      'panel açıkken (arama + iki filtre satırı) 360dp, 1.3x textScaler ve '
      'KOYU temada taşma olmadan render edilir',
      (tester) async {
        tester.view.physicalSize = const Size(360, 2200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final products = [
          _product(
            id: 'p1',
            name: 'Çok Uzun Bir Ürün Adı Burada Taşmayı Zorlamak İçin',
            remainingDays: 200,
            categoryId: 'electronics',
          ),
        ];

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 2200),
              textScaler: TextScaler.linear(1.3),
            ),
            child: MaterialApp(
              locale: const Locale('tr'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              theme: AppTheme.dark,
              home: HomeScreen(
                repository: _FakeRepository(products),
                authService: fakeAuthService(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('vaultSearchToggle')));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('vaultSearchField')), findsOneWidget);
      },
    );
  });
}
