import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/data/product_repository.dart';
import 'package:muhur/data/sample_products.dart';
import 'package:muhur/main.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/add_product_screen.dart';
import 'package:muhur/screens/home_screen.dart';
import 'package:muhur/theme/app_theme.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';

import 'support/fake_auth_service.dart';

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
    products.add(product);
  }

  @override
  Future<void> deleteProduct(String id) async {
    deleted.add(id);
    products.removeWhere((p) => p.id == id);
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

void main() {
  testWidgets('Kasa ekranı örnek ürünleri ve gezinmeyi gösterir', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MuhurApp(
        locale: const Locale('tr'),
        home: HomeScreen(
          repository: const SampleProductRepository(),
          authService: fakeAuthService(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Mühür'), findsOneWidget);
    expect(find.textContaining('TÜM ÜRÜNLER'), findsOneWidget);
    expect(find.text('Kasa'), findsOneWidget);
    expect(find.text('Profil'), findsOneWidget);
  });

  testWidgets('FAB, kaynak seçim sayfasını açar', (WidgetTester tester) async {
    final repository = _FakeRepository([]);
    await tester.pumpWidget(
      MuhurApp(
        locale: const Locale('tr'),
        home: HomeScreen(
          repository: repository,
          authService: fakeAuthService(),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.byIcon(Icons.add).first);
    await tester.pumpAndSettle();

    expect(find.text('Fatura tara (kamera)'), findsOneWidget);
    expect(find.text('Galeriden seç'), findsOneWidget);
    expect(find.text('PDF seç'), findsOneWidget);
    expect(find.text('Elle ekle'), findsOneWidget);
  });

  testWidgets(
    'FAB -> Elle ekle, Ürün Ekle ekranını kendi Scaffold\'uyla açar',
    (WidgetTester tester) async {
      final repository = _FakeRepository([]);
      await tester.pumpWidget(
        MuhurApp(
          locale: const Locale('tr'),
          home: HomeScreen(
            repository: repository,
            authService: fakeAuthService(),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byIcon(Icons.add).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Elle ekle'));
      await tester.pumpAndSettle();

      expect(find.byType(AddProductScreen), findsOneWidget);
      expect(find.text('Ürün Ekle'), findsOneWidget);
      expect(find.text('Kasaya ekle'), findsOneWidget);
      // Pushed screen'in kendi Scaffold'u olmalı (Material atası eksikse
      // tema/stil gelmez).
      expect(find.byType(Scaffold), findsWidgets);
    },
  );

  testWidgets(
    'FAB -> Kamera, uid yoksa Storage/Functions\'a dokunmadan hata gösterir',
    (WidgetTester tester) async {
      final repository = _FakeRepository([]);
      await tester.pumpWidget(
        MuhurApp(
          locale: const Locale('tr'),
          home: HomeScreen(
            repository: repository,
            authService: fakeAuthService(),
          ), // uid: null
        ),
      );
      await tester.pump();

      await tester.tap(find.byIcon(Icons.add).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fatura tara (kamera)'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Oturum bulunamadı'), findsOneWidget);
    },
  );

  testWidgets('Profil sekmesine geçilebiliyor', (WidgetTester tester) async {
    await tester.pumpWidget(
      MuhurApp(
        locale: const Locale('tr'),
        home: HomeScreen(
          repository: const SampleProductRepository(),
          authService: fakeAuthService(),
        ),
      ),
    );

    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();

    expect(find.text('Misafir kullanıcı'), findsOneWidget);
    // "Kasayı dışa aktar"/"Harcama raporu" satırları eklenince "Google ile
    // bağlan"/"Çıkış yap" listenin görünür alan + önbellek payı DIŞINA
    // düşüyor — bulmadan önce kaydırmak gerekiyor (bkz.
    // profile_screen_test.dart'taki aynı gerekçe).
    await tester.scrollUntilVisible(find.text('Google ile bağlan'), 300);
    expect(find.text('Google ile bağlan'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Çıkış yap'), 300);
    expect(find.text('Çıkış yap'), findsOneWidget);
  });

  testWidgets('Koyu temada taşma olmadan render edilir', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.dark,
        home: HomeScreen(authService: fakeAuthService()),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Mühür'), findsOneWidget);
  });

  testWidgets('Büyük textScaler ile taşma olmadan render edilir', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
        child: MuhurApp(
          locale: const Locale('tr'),
          home: HomeScreen(
            repository: const SampleProductRepository(),
            authService: fakeAuthService(),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Mühür'), findsOneWidget);

    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
