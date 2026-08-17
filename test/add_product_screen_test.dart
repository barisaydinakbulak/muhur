import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/data/product_repository.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/add_product_screen.dart';
import 'package:muhur/services/notification_service.dart';
import 'package:muhur/theme/app_theme.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';

class _FakeRepository implements ProductRepository {
  final List<Product> added = [];
  Object? errorToThrow;

  @override
  Stream<List<Product>> watchProducts() => Stream.value(const []);

  @override
  Future<void> addProduct(Product product) async {
    if (errorToThrow != null) throw errorToThrow!;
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

Future<void> _pump(WidgetTester tester, ProductRepository repository) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.light,
      home: AddProductScreen(repository: repository),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('Boş formda kaydet basınca zorunlu alan hataları gösterilir', (
    tester,
  ) async {
    final repository = _FakeRepository();
    await _pump(tester, repository);

    await tester.tap(find.text('Kasaya ekle'));
    await tester.pump();

    expect(find.text('Ürün adı gerekli'), findsOneWidget);
    expect(find.text('Mağaza gerekli'), findsOneWidget);
    expect(find.text('Geçerli bir tutar girin'), findsOneWidget);
    expect(repository.added, isEmpty);
  });

  testWidgets(
    'Kategori seçilince garanti süresi alanı varsayılana güncellenir',
    (tester) async {
      final repository = _FakeRepository();
      await _pump(tester, repository);

      // Başlangıçta ilk kategori (Elektronik) seçili -> 24 ay.
      expect(find.text('24'), findsOneWidget);

      await tester.tap(find.text('Mobilya'));
      await tester.pump();

      // Mobilya varsayılanı 12 ay.
      expect(find.text('12'), findsOneWidget);
    },
  );

  testWidgets('Geçerli form Firestore\'a yazar ve true ile geri döner', (
    tester,
  ) async {
    final repository = _FakeRepository();
    await _pump(tester, repository);

    await tester.enterText(find.byType(TextFormField).at(0), 'MacBook Air M3');
    await tester.enterText(find.byType(TextFormField).at(1), 'Apple');
    await tester.enterText(find.byType(TextFormField).at(2), '54999');

    await tester.tap(find.text('Kasaya ekle'));
    await tester.pumpAndSettle();

    expect(repository.added, hasLength(1));
    expect(repository.added.single.name, 'MacBook Air M3');
    expect(repository.added.single.store, 'Apple');
    expect(repository.added.single.amountValue, 54999);
    expect(repository.added.single.categoryId, 'electronics');
    expect(repository.added.single.warrantyMonths, 24);
  });

  testWidgets(
    'Kaydedince mühür damgası overlay\'i kısaca görünür sonra kaybolur, '
    'ekran ondan SONRA kapanır',
    (tester) async {
      final repository = _FakeRepository();
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: Navigator(
            onGenerateRoute: (settings) => MaterialPageRoute(
              builder: (_) => AddProductScreen(repository: repository),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.enterText(find.byType(TextFormField).at(0), 'Ürün');
      await tester.enterText(find.byType(TextFormField).at(1), 'Mağaza');
      await tester.enterText(find.byType(TextFormField).at(2), '100');

      await tester.tap(find.text('Kasaya ekle'));
      await tester.pump(); // repository.addProduct tamamlanır.
      await tester.pump(); // overlay eklenir.

      expect(find.byKey(const Key('sealStampOverlaySvg')), findsOneWidget);
      // Ekran overlay bitmeden kapanmamış olmalı.
      expect(find.byType(AddProductScreen), findsOneWidget);

      await tester.pumpAndSettle();

      expect(find.byKey(const Key('sealStampOverlaySvg')), findsNothing);
      expect(repository.added, hasLength(1));
    },
  );

  testWidgets('Toplu akış içindeyken (showSkipButton) kaydetme kendi damgasını '
      'göstermez — akış sonunda tek seferlik gösterim home_screen\'de', (
    tester,
  ) async {
    final repository = _FakeRepository();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: AddProductScreen(repository: repository, showSkipButton: true),
      ),
    );
    await tester.pump();

    await tester.enterText(find.byType(TextFormField).at(0), 'Ürün');
    await tester.enterText(find.byType(TextFormField).at(1), 'Mağaza');
    await tester.enterText(find.byType(TextFormField).at(2), '100');

    await tester.tap(find.text('Kasaya ekle'));
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key('sealStampOverlaySvg')), findsNothing);
  });

  testWidgets('Repository hata atarsa form açık kalır ve hata gösterilir', (
    tester,
  ) async {
    final repository = _FakeRepository()..errorToThrow = Exception('ağ hatası');
    await _pump(tester, repository);

    await tester.enterText(find.byType(TextFormField).at(0), 'Ürün');
    await tester.enterText(find.byType(TextFormField).at(1), 'Mağaza');
    await tester.enterText(find.byType(TextFormField).at(2), '100');

    await tester.tap(find.text('Kasaya ekle'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Kaydedilemedi'), findsOneWidget);
    expect(find.byType(AddProductScreen), findsOneWidget);
  });

  testWidgets(
    '360dp genişlikte, 1.3x textScaler ve koyu temada taşma olmadan render edilir',
    (tester) async {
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
            home: AddProductScreen(repository: _FakeRepository()),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(find.text('Ürün Ekle'), findsOneWidget);
    },
  );

  testWidgets(
    'uid verilince ilk ürün kaydından sonra bildirim izni dialoğu gösterilir',
    (tester) async {
      final repository = _FakeRepository();
      final notificationService = NotificationService(
        hasSavedFirstProduct: () async => false,
        markFirstProductSaved: () async {},
        hasAskedBefore: () async => false,
        markAsked: () async {},
        requestPermission: () async => AuthorizationStatus.authorized,
        getToken: () async => 'token',
        registerToken: (uid, token) async {},
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: AddProductScreen(
            repository: repository,
            uid: 'u1',
            notificationService: notificationService,
          ),
        ),
      );
      await tester.pump();

      await tester.enterText(find.byType(TextFormField).at(0), 'Ürün');
      await tester.enterText(find.byType(TextFormField).at(1), 'Mağaza');
      await tester.enterText(find.byType(TextFormField).at(2), '100');

      await tester.tap(find.text('Kasaya ekle'));
      await tester.pump();

      expect(repository.added, hasLength(1));
      expect(find.text('Garantin bitmeden haber verelim mi?'), findsOneWidget);

      await tester.tap(find.text('Şimdi değil'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets('uid verilmeyince bildirim dialoğu hiç gösterilmez', (
    tester,
  ) async {
    final repository = _FakeRepository();
    await _pump(tester, repository);

    await tester.enterText(find.byType(TextFormField).at(0), 'Ürün');
    await tester.enterText(find.byType(TextFormField).at(1), 'Mağaza');
    await tester.enterText(find.byType(TextFormField).at(2), '100');

    await tester.tap(find.text('Kasaya ekle'));
    await tester.pumpAndSettle();

    expect(repository.added, hasLength(1));
    expect(find.text('Garantin bitmeden haber verelim mi?'), findsNothing);
  });
}
