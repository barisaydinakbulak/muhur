import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/data/product_repository.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/product_detail_screen.dart';
import 'package:muhur/theme/app_theme.dart';

/// 2026-08-20 saha kullanılabilirlik denetiminin ürün detayına düşen
/// bulgularını sabitler:
/// 1. Bildirim izni diyaloğu yanlış yer tarif ediyordu (Profil'de böyle bir
///    anahtar yok) ve "Şimdi değil" sonrası üç anahtar AÇIK görünüyordu.
/// 2. Silme onayında "Sil" ile "Vazgeç" aynı petrol yeşiliydi.
/// 3. "THH" kısaltması hiçbir yerde açılmıyordu.
class _FakeRepository implements ProductRepository {
  final List<NotificationPrefs> prefsUpdates = [];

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
  ) async {
    prefsUpdates.add(prefs);
  }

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

Product _product() {
  final now = DateTime.now();
  return Product(
    id: 'p1',
    name: 'iPhone 15',
    brand: 'Apple',
    store: 'Media Markt',
    categoryId: 'electronics',
    purchaseDate: now,
    amountValue: 54999,
    warrantyMonths: 24,
    createdAt: now,
    updatedAt: now,
  );
}

Future<void> _pumpScreen(
  WidgetTester tester, {
  required ProductRepository repository,
  ThemeData? theme,
  Future<bool> Function()? readPermission,
  Future<bool> Function()? requestPermission,
  double textScale = 1.0,
  Size size = const Size(400, 1600),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: size,
        textScaler: TextScaler.linear(textScale),
      ),
      child: MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: theme ?? AppTheme.light,
        home: ProductDetailScreen(
          product: _product(),
          repository: repository,
          readNotificationPermission: readPermission,
          requestNotificationPermission: requestPermission,
        ),
      ),
    ),
  );
  await tester.pump();
}

Finder _switchNear(String label) {
  final row = find
      .ancestor(of: find.text(label), matching: find.byType(Row))
      .first;
  return find.descendant(of: row, matching: find.byType(Switch));
}

void main() {
  group('Bildirim izni durumu kartta doğru yansır', () {
    testWidgets(
      'İzin YOKKEN uyarı gösterilir; üç anahtar KAPALI ve devre dışı',
      (tester) async {
        await _pumpScreen(
          tester,
          repository: _FakeRepository(),
          readPermission: () async => false,
        );
        await tester.pump();

        expect(
          find.textContaining('Bildirim izni verilmedi'),
          findsOneWidget,
          reason: 'İzin yokken kart sessiz kalmamalı',
        );
        for (final label in ['60 gün kala', '30 gün kala', '7 gün kala']) {
          final s = tester.widget<Switch>(_switchNear(label));
          expect(s.value, isFalse, reason: '$label açık görünmemeli');
          expect(s.onChanged, isNull, reason: '$label devre dışı olmalı');
        }
      },
    );

    testWidgets('İzin VARKEN uyarı yok, anahtarlar kayıtlı değerinde', (
      tester,
    ) async {
      await _pumpScreen(
        tester,
        repository: _FakeRepository(),
        readPermission: () async => true,
      );
      await tester.pump();

      expect(find.textContaining('Bildirim izni verilmedi'), findsNothing);
      for (final label in ['60 gün kala', '30 gün kala', '7 gün kala']) {
        final s = tester.widget<Switch>(_switchNear(label));
        expect(s.value, isTrue);
        expect(s.onChanged, isNotNull);
      }
    });

    testWidgets(
      '"İzin ver" izni alırsa uyarı kalkar, anahtarlar tekrar açılır',
      (tester) async {
        var requested = false;
        await _pumpScreen(
          tester,
          repository: _FakeRepository(),
          readPermission: () async => false,
          requestPermission: () async {
            requested = true;
            return true;
          },
        );
        await tester.pump();

        await tester.tap(find.widgetWithText(TextButton, 'İzin ver'));
        await tester.pumpAndSettle();

        expect(requested, isTrue);
        expect(find.textContaining('Bildirim izni verilmedi'), findsNothing);
        expect(tester.widget<Switch>(_switchNear('60 gün kala')).value, isTrue);
      },
    );

    testWidgets('"İzin ver" reddedilirse uyarı yerinde kalır', (tester) async {
      await _pumpScreen(
        tester,
        repository: _FakeRepository(),
        readPermission: () async => false,
        requestPermission: () async => false,
      );
      await tester.pump();

      await tester.tap(find.widgetWithText(TextButton, 'İzin ver'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Bildirim izni verilmedi'), findsOneWidget);
      expect(tester.widget<Switch>(_switchNear('7 gün kala')).value, isFalse);
    });

    testWidgets('İzin uyarısı 360dp / 1.6x textScaler / koyu temada taşmaz', (
      tester,
    ) async {
      await _pumpScreen(
        tester,
        repository: _FakeRepository(),
        theme: AppTheme.dark,
        readPermission: () async => false,
        textScale: 1.6,
        size: const Size(360, 2000),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.textContaining('Bildirim izni verilmedi'), findsOneWidget);
    });
  });

  group('Silme onayı', () {
    for (final (themeName, theme) in [
      ('aydınlık', AppTheme.light),
      ('koyu', AppTheme.dark),
    ]) {
      testWidgets('"Sil" tehlike renginde, "Vazgeç"ten ayrışır ($themeName)', (
        tester,
      ) async {
        await _pumpScreen(
          tester,
          repository: _FakeRepository(),
          theme: theme,
          readPermission: () async => true,
        );

        await tester.tap(find.text('Sil'));
        await tester.pumpAndSettle();

        const enabled = <WidgetState>{};
        final confirm = tester.widget<TextButton>(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.widgetWithText(TextButton, 'Sil'),
          ),
        );
        final cancel = tester.widget<TextButton>(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.widgetWithText(TextButton, 'Vazgeç'),
          ),
        );

        final confirmColor = confirm.style?.foregroundColor?.resolve(enabled);
        expect(confirmColor, AppPalette.danger);
        expect(
          confirmColor,
          isNot(cancel.style?.foregroundColor?.resolve(enabled)),
          reason: 'Yıkıcı eylem "Vazgeç" ile aynı renkte olmamalı',
        );
      });
    }
  });

  testWidgets('"THH" kısaltması geçtiği yerde açıklanır', (tester) async {
    await _pumpScreen(
      tester,
      repository: _FakeRepository(),
      readPermission: () async => true,
    );

    expect(find.text('THH dilekçe taslağı oluştur'), findsOneWidget);
    expect(find.text('THH — Tüketici Hakem Heyeti'), findsOneWidget);
  });
}
