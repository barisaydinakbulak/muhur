import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/data/product_repository.dart';
import 'package:muhur/data/sample_products.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/home_screen.dart';
import 'package:muhur/screens/product_detail_screen.dart';
import 'package:muhur/theme/app_theme.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';

import 'support/fake_auth_service.dart';

/// Üst bardaki mühür markasının (bkz. assets/brand/seal_petrol.svg) tam
/// olarak tek bir kopyası ve doğru asset yolu ile render edildiğini
/// doğrular — marka(uygulama-içi): "Mühür" başlığının soluna eklenen işaret.
void _expectSealMark(WidgetTester tester) {
  final svgFinder = find.byType(SvgPicture);
  expect(svgFinder, findsOneWidget);
  final svg = tester.widget<SvgPicture>(svgFinder);
  final loader = svg.bytesLoader;
  expect(loader, isA<SvgAssetLoader>());
  expect((loader as SvgAssetLoader).assetName, 'assets/brand/seal_petrol.svg');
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
    await tester.pump();

    expect(
      find.text('2 ürünün garantisi 30 gün içinde bitiyor'),
      findsOneWidget,
    );
    expect(find.text('TÜM ÜRÜNLER · 3'), findsOneWidget);
    expect(find.text('10 gün'), findsOneWidget);
    expect(find.text('25 gün'), findsOneWidget);
    expect(find.text('200 gün'), findsOneWidget);
  });

  testWidgets('30 gün içinde biten ürün yoksa uyarı şeridi gizlenir', (
    tester,
  ) async {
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
    await tester.pump();

    expect(find.textContaining('bitiyor'), findsNothing);
    expect(find.text('YAKLAŞAN GARANTİLER'), findsNothing);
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
    await tester.pump();

    expect(find.textContaining('₺32.499'), findsOneWidget);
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

    expect(find.text('TÜM ÜRÜNLER · 0'), findsOneWidget);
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
    await tester.pump(const Duration(milliseconds: 50));

    expect(tester.takeException(), isNull);
    expect(find.text('Mühür'), findsOneWidget);
    expect(find.textContaining('TÜM ÜRÜNLER ·'), findsOneWidget);
    _expectSealMark(tester);
  });
}
