import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import 'package:muhur/data/product_repository.dart';
import 'package:muhur/data/sample_products.dart';
import 'package:muhur/models/category.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/home_screen.dart';
import 'package:muhur/screens/product_detail_screen.dart';
import 'package:muhur/theme/app_theme.dart';
import 'package:muhur/utils/category_icon.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';

import 'support/fake_auth_service.dart';

/// Üst bardaki mühür markasının tam olarak tek bir kopyası ve temaya uygun
/// asset ile render edildiğini doğrular: açık temada petrol, koyu temada
/// krem varyant (petrol mühür koyu zeminde görünmüyordu).
void _expectSealMark(WidgetTester tester, {bool dark = false}) {
  final svgFinder = find.byKey(const Key('brandSeal'));
  expect(svgFinder, findsOneWidget);
  final svg = tester.widget<SvgPicture>(svgFinder);
  final loader = svg.bytesLoader;
  expect(loader, isA<SvgAssetLoader>());
  expect(
    (loader as SvgAssetLoader).assetName,
    dark ? 'assets/brand/seal_cream.svg' : 'assets/brand/seal_petrol.svg',
  );
}

class _FakeRepository implements ProductRepository {
  final List<Product> products;
  final List<Product> added = [];
  final List<String> deleted = [];

  _FakeRepository(this.products);

  @override
  Stream<List<Product>> watchProducts() => Stream.value(products);

  @override
  Future<void> addProduct(Product product) async {
    added.add(product);
  }

  @override
  Future<void> deleteProduct(String id) async {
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
  Future<void> updateMaintenance(
    String id, {
    required int? maintenanceIntervalMonths,
    required DateTime? lastMaintenanceAt,
  }) async {}

  @override
  Future<void> updateProduct(Product product) async {}
}

/// [remainingWarrantyDays] tam olarak [remainingDays] gün çıkacak şekilde bir
/// satın alma tarihi arar (ay bazlı garanti hesabı gün kırpması yaptığından,
/// basit bir çıkarma güvenilir değil — küçük bir arama ile tam eşleşme
/// garanti edilir).
Product _product({
  required String id,
  required String name,
  required int remainingDays,
  required int warrantyMonths,
  String categoryId = 'electronics',
  double amountValue = 1000,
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
      store: 'Test Mağaza',
      categoryId: categoryId,
      purchaseDate: guess,
      amountValue: amountValue,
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

void main() {
  testWidgets('Uyarı şeridi 30 gün içindeki ürün sayısını gösterir', (
    tester,
  ) async {
    // Hero kart eklenince sayfa uzadı — 3 ürünün tamamı varsayılan test
    // viewport'unda (cache extent dışı) hiç build edilmeyebilir; ListView
    // Sliver tabanlı olduğundan görünmeyen çocuklar gerçek cihazda olduğu
    // gibi test'te de örneklenmez. Uzun bir viewport ile gerçek kaydırmaya
    // gerek kalmadan tüm satırların build edilmesini garantiliyoruz.
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final products = [
      _product(id: 'p1', name: 'A', remainingDays: 10, warrantyMonths: 12),
      _product(id: 'p2', name: 'B', remainingDays: 25, warrantyMonths: 12),
      _product(id: 'p3', name: 'C', remainingDays: 200, warrantyMonths: 12),
    ];

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: HomeScreen(
          repository: _FakeRepository(products),
          authService: fakeAuthService(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('2 ürünün garantisi 30 gün içinde bitiyor'),
      findsOneWidget,
    );
    expect(find.text('TÜM ÜRÜNLER'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('10 gün'), findsOneWidget);
    expect(find.text('25 gün'), findsOneWidget);
    expect(find.text('200 gün'), findsOneWidget);
    // Hero kart en yakın bitişi halkada '10g' olarak gösterir (rakam+sonek).
    expect(
      find.text('10g', findRichText: true),
      findsNWidgets(2),
    ); // hero + yaklaşan kartı
  });

  testWidgets(
    '30 gün içinde biten ürün yoksa uyarı şeridi yerine güven kartı gösterilir',
    (tester) async {
      final products = [
        _product(id: 'p1', name: 'A', remainingDays: 200, warrantyMonths: 12),
      ];

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: HomeScreen(
            repository: _FakeRepository(products),
            authService: fakeAuthService(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('bitiyor'), findsNothing);
      expect(find.text('YAKLAŞAN GARANTİLER'), findsNothing);
      expect(find.text('Tüm garantilerin güvende'), findsOneWidget);
      expect(find.textContaining('En yakın bitiş:'), findsOneWidget);
    },
  );

  testWidgets('Hiç ürün yoksa güven kartı da gösterilmez', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: HomeScreen(
          repository: _FakeRepository(const []),
          authService: fakeAuthService(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Tüm garantilerin güvende'), findsNothing);
  });

  testWidgets('Fiyat TR formatında gösterilir (₺32.499)', (tester) async {
    final products = [
      _product(
        id: 'p1',
        name: 'Pahalı Ürün',
        remainingDays: 200,
        warrantyMonths: 12,
        amountValue: 32499,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: HomeScreen(
          repository: _FakeRepository(products),
          authService: fakeAuthService(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // ₺32.499 hem ürün satırında hem de hero kartın toplam değerinde
    // (tek ürün olduğu için ikisi eşit) görünür — ikisi de TR formatlı.
    expect(find.text('Test Mağaza · ₺32.499'), findsOneWidget);
    // Hero kartta değer 'Kasandaki değer' başlığı altında yalın gösterilir.
    expect(find.text('Kasandaki değer'), findsOneWidget);
    expect(find.text('₺32.499'), findsOneWidget);
  });

  testWidgets('Koleksiyon boşsa boş-durum kartı gösterilir', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: HomeScreen(
          repository: _FakeRepository(const []),
          authService: fakeAuthService(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('TÜM ÜRÜNLER'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    expect(find.text('Kasanız henüz boş'), findsOneWidget);
    _expectSealMark(tester);
  });

  testWidgets(
    'Ürün satırına dokununca detay ekranı kendi Scaffold\'uyla açılır',
    (tester) async {
      final products = [
        _product(
          id: 'p1',
          name: 'Test Ürün',
          remainingDays: 200,
          warrantyMonths: 12,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: HomeScreen(
            repository: _FakeRepository(products),
            authService: fakeAuthService(),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Test Ürün'));
      await tester.pumpAndSettle();

      expect(find.byType(ProductDetailScreen), findsOneWidget);
      expect(find.byType(Scaffold), findsWidgets);
    },
  );

  testWidgets(
    'Yaklaşan garanti kartına dokununca ilgili ürünün detay ekranı açılır',
    (tester) async {
      final products = [
        _product(
          id: 'p1',
          name: 'Yaklaşan Ürün',
          remainingDays: 10,
          warrantyMonths: 12,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: HomeScreen(
            repository: _FakeRepository(products),
            uid: 'u1',
            authService: fakeAuthService(),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byKey(const Key('warrantyRingCard_p1')));
      await tester.pumpAndSettle();

      expect(find.byType(ProductDetailScreen), findsOneWidget);
      final detail = tester.widget<ProductDetailScreen>(
        find.byType(ProductDetailScreen),
      );
      expect(detail.product.id, 'p1');
      expect(detail.uid, 'u1');
    },
  );

  testWidgets('Örnek veri deposu 360dp genişlikte, 1.3x textScaler ve koyu '
      'temada taşma olmadan render edilir', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 800),
          textScaler: TextScaler.linear(1.3),
        ),
        child: MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.dark,
          home: HomeScreen(
            repository: const SampleProductRepository(),
            authService: fakeAuthService(),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Mühür'), findsOneWidget);
    expect(find.textContaining('TÜM ÜRÜNLER'), findsOneWidget);
    _expectSealMark(tester, dark: true);
  });

  testWidgets(
    'disableAnimations açıkken kademeli liste girişi atlanır — ürün satırı '
    'ilk karede tam opak görünür (gecikme/animasyon yok)',
    (tester) async {
      final products = [
        _product(
          id: 'p1',
          name: 'Test Ürün',
          remainingDays: 200,
          warrantyMonths: 12,
        ),
      ];

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.light,
            home: HomeScreen(
              repository: _FakeRepository(products),
              authService: fakeAuthService(),
            ),
          ),
        ),
      );
      // Tek pump — disableAnimations açıkken gecikme/animasyon olmadığı için
      // satır ilk karede tam görünür olmalı.
      await tester.pump();

      final opacity = tester.widget<Opacity>(
        find
            .ancestor(
              of: find.text('Test Ürün'),
              matching: find.byType(Opacity),
            )
            .first,
      );
      expect(opacity.opacity, 1.0);
    },
  );

  group('Kategori ikonları (Phosphor Fill) — liste satırı', () {
    /// Her tanımlı kategori için bir ürün + uzun marka adı/tutarla taşma
    /// riskini büyütmek üzere bir uç durum ürünü.
    List<Product> productsForAllCategories() {
      final products = <Product>[
        for (final category in defaultCategories)
          _product(
            id: 'p-${category.key}',
            name: 'Ürün ${category.nameTr}',
            remainingDays: 200,
            warrantyMonths: 12,
            categoryId: category.key,
          ),
      ];
      // Bilinen "taşma" hata sınıfı: uzun marka adı + büyük tutar.
      products.add(
        _product(
          id: 'p-overflow',
          name:
              'Çok Uzun Bir Ürün Adı Burada Taşmayı Zorlamak İçin Devam Ediyor',
          remainingDays: 5,
          warrantyMonths: 12,
          categoryId: 'electronics',
          amountValue: 1234567,
        ),
      );
      return products;
    }

    // Ana liste Sliver'a tembel render edildiği için (bkz. perf notu,
    // DURUM.md) ekran dışındaki satırlar element ağacına hiç girmez.
    // 11 kategori + uç durum ürününü tek pump'ta (kaydırmadan) görebilmek
    // için görünüm yüksekliği bilerek çok büyük tutuluyor — genişlik (360dp)
    // gerçek cihazı temsil eder, taşma kontrolü zaten genişlik/metin
    // kaynaklıdır.
    Future<void> pumpList(
      WidgetTester tester, {
      required ThemeData theme,
    }) async {
      tester.view.physicalSize = const Size(360, 6000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 6000),
            textScaler: TextScaler.linear(1.3),
          ),
          child: MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: theme,
            home: HomeScreen(
              repository: _FakeRepository(productsForAllCategories()),
              authService: fakeAuthService(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pumpAndSettle();
    }

    testWidgets('Tüm kategoriler + uzun ad/büyük tutar, AÇIK temada, 1.3x '
        'textScaler\'da taşmadan render edilir', (tester) async {
      await pumpList(tester, theme: AppTheme.light);

      expect(tester.takeException(), isNull);
      for (final category in defaultCategories) {
        expect(
          find.byIcon(categoryIcon(category.key)),
          findsWidgets,
          reason: '${category.key} ikonu bulunamadı',
        );
      }
      expect(find.byIcon(PhosphorIconsFill.diamond), findsOneWidget);
      expect(find.byIcon(PhosphorIconsFill.package), findsOneWidget);
    });

    testWidgets('Tüm kategoriler + uzun ad/büyük tutar, KOYU temada, 1.3x '
        'textScaler\'da taşmadan render edilir', (tester) async {
      await pumpList(tester, theme: AppTheme.dark);

      expect(tester.takeException(), isNull);
      for (final category in defaultCategories) {
        expect(
          find.byIcon(categoryIcon(category.key)),
          findsWidgets,
          reason: '${category.key} ikonu bulunamadı',
        );
      }
    });
  });
}
