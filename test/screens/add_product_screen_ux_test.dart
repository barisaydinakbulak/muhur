import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/data/product_repository.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/add_product_screen.dart';
import 'package:muhur/theme/app_theme.dart';
import 'package:muhur/utils/category_icon.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// 2026-08-20 saha (kullanılabilirlik) denetiminin ürün ekleme formundaki
/// bulgularının regresyon testleri: tutar biçimi, kaydediliyor durumu,
/// kategori çipi kontrastı, sabit düğmenin altında kalan alan.
class _FakeRepository implements ProductRepository {
  final List<Product> added = [];

  /// Doluysa `addProduct` bu tamamlayıcı bitene kadar ASILI kalır —
  /// "kaydediliyor" ara durumunu ekranda yakalayabilmek için.
  Completer<void>? gate;

  @override
  Stream<List<Product>> watchProducts() => Stream.value(const []);

  @override
  Future<void> addProduct(Product product) async {
    if (gate != null) await gate!.future;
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
  Future<void> updateMaintenanceReminders(
    String id,
    List<MaintenanceReminder> reminders,
  ) async {}

  @override
  Future<void> updateProduct(Product product) async {}
}

Future<void> _pump(
  WidgetTester tester,
  ProductRepository repository, {
  ThemeData? theme,
  double textScale = 1.0,
  Size size = const Size(400, 800),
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
        home: AddProductScreen(repository: repository),
      ),
    ),
  );
  await tester.pump();
}

/// Tutar alanı — form sırasında üçüncü [TextFormField].
Finder get _amountField => find.byType(TextFormField).at(2);

void main() {
  group('Tutar alanı', () {
    testWidgets('"0" ile ÖN DOLU gelmez, ipucu olarak da "0" göstermez', (
      tester,
    ) async {
      await _pump(tester, _FakeRepository());

      final field = tester.widget<TextField>(
        find.descendant(of: _amountField, matching: find.byType(TextField)),
      );
      expect(field.controller!.text, isEmpty);
      expect(field.decoration!.hintText, isNull);
      // Ekranda hiçbir yerde "yalnız 0" yazan bir metin kalmamalı.
      expect(find.text('0'), findsNothing);
    });

    testWidgets('Yazarken binlik ayracıyla biçimlenir (18499 -> 18.499)', (
      tester,
    ) async {
      await _pump(tester, _FakeRepository());

      await tester.enterText(_amountField, '18499');
      await tester.pump();

      expect(find.text('18.499'), findsOneWidget);
      expect(find.text('18499'), findsNothing);
    });

    testWidgets('Biçimli tutar kaydedilirken doğru sayıya çözülür', (
      tester,
    ) async {
      final repository = _FakeRepository();
      await _pump(tester, repository);

      await tester.enterText(find.byType(TextFormField).at(0), 'Bulaşık mak.');
      await tester.enterText(find.byType(TextFormField).at(1), 'MediaMarkt');
      await tester.enterText(_amountField, '18499');
      await tester.tap(find.text('Kasaya ekle'));
      await tester.pumpAndSettle();

      expect(repository.added.single.amountValue, 18499);
    });
  });

  group('Kaydediliyor durumu', () {
    testWidgets(
      'Düğme DÜZ GRİ bloğa dönmez: marka rengi korunur ve görünür bir '
      'spinner + "Kaydediliyor…" metni gösterilir',
      (tester) async {
        final repository = _FakeRepository()..gate = Completer<void>();
        await _pump(tester, repository);

        await tester.enterText(find.byType(TextFormField).at(0), 'Ürün');
        await tester.enterText(find.byType(TextFormField).at(1), 'Mağaza');
        await tester.enterText(_amountField, '100');
        await tester.tap(find.text('Kasaya ekle'));
        await tester.pump();

        expect(find.byKey(const Key('addProductSavingIndicator')), findsOne);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.text('Kaydediliyor…'), findsOneWidget);

        final button = tester.widget<ElevatedButton>(
          find.byType(ElevatedButton),
        );
        const disabled = <WidgetState>{WidgetState.disabled};
        final background = button.style!.backgroundColor!.resolve(disabled)!;
        // Devre dışı zemin hâlâ marka petrolü (gri değil) ve spinner beyaz.
        expect(background.a, greaterThan(0.6));
        expect(background.r, closeTo(AppPalette.primary.r, 0.02));
        expect(background.g, closeTo(AppPalette.primary.g, 0.02));
        expect(background.b, closeTo(AppPalette.primary.b, 0.02));

        final spinner = tester.widget<CircularProgressIndicator>(
          find.byType(CircularProgressIndicator),
        );
        expect(spinner.color, Colors.white);
        expect(spinner.strokeWidth, greaterThanOrEqualTo(2.4));

        repository.gate!.complete();
        await tester.pumpAndSettle();
      },
    );
  });

  group('Kategori çipleri', () {
    testWidgets(
      'Seçilmemiş çip etiketi soluk gri DEĞİL, gövde mürekkebiyle yazılır '
      '(aydınlık ve koyu temada)',
      (tester) async {
        for (final theme in [AppTheme.light, AppTheme.dark]) {
          await _pump(tester, _FakeRepository(), theme: theme);
          // MaterialApp temayı `AnimatedTheme` ile geçiriyor — ikinci temanın
          // renkleri yerleşene kadar beklenmeli.
          await tester.pumpAndSettle();
          final colors = MuhurColors(theme.brightness == Brightness.dark);

          // "Mobilya" seçili değil (varsayılan Elektronik).
          final label = tester.widget<Text>(find.text('Mobilya'));
          expect(label.style!.color, theme.colorScheme.onSurface);
          expect(
            label.style!.color,
            isNot(colors.sectionLabel),
            reason: 'Eski soluk gri geri gelmiş',
          );
        }
      },
    );

    testWidgets(
      'Beyaz Eşya çipi artık "yasak işareti" gibi okunan çamaşır makinesi '
      'glifini kullanmıyor',
      (tester) async {
        await _pump(tester, _FakeRepository());

        expect(find.byIcon(PhosphorIconsFill.washingMachine), findsNothing);
        expect(
          find.byIcon(categoryIcon('appliance')),
          findsOneWidget,
          reason: 'Beyaz Eşya çipinin ikonu hiç çizilmemiş',
        );
      },
    );
  });

  group('Sabit "Kasaya ekle" çubuğu', () {
    testWidgets(
      'Formun kaydırılabilir alanı düğmenin altına girmez: sonuna kadar '
      'kaydırınca garanti süresi alanı düğmenin ÜSTÜNDE tam görünür',
      (tester) async {
        await _pump(tester, _FakeRepository(), size: const Size(400, 700));

        await tester.drag(find.byType(ListView), const Offset(0, -2000));
        await tester.pumpAndSettle();

        final warrantyLabel = tester.getRect(find.text('Garanti süresi (ay)'));
        final buttonTop = tester.getRect(find.byType(ElevatedButton)).top;
        expect(
          warrantyLabel.bottom,
          lessThan(buttonTop),
          reason: 'Garanti alanı sabit düğmenin altında kalıyor',
        );

        // Kaydırma sonunda listenin altında nefes payı var (alan düğmeye
        // yapışık bitmiyor).
        final listView = tester.widget<ListView>(find.byType(ListView));
        expect(
          (listView.padding as EdgeInsets).bottom,
          greaterThanOrEqualTo(52),
        );
      },
    );

    testWidgets('Büyük textScaler + koyu tema: taşma olmadan render edilir', (
      tester,
    ) async {
      await _pump(
        tester,
        _FakeRepository(),
        theme: AppTheme.dark,
        textScale: 1.8,
        size: const Size(320, 640),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Kasaya ekle'), findsOneWidget);
    });
  });

  group('Opsiyonel detaylar', () {
    testWidgets('Alanlar sıkıştırılmış (isDense) — aşırı boşluk bırakmıyor', (
      tester,
    ) async {
      await _pump(tester, _FakeRepository(), size: const Size(400, 900));

      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Detaylar (opsiyonel)'));
      await tester.pumpAndSettle();

      final brandField = tester.widget<TextField>(
        find.descendant(
          of: find.byType(TextFormField).at(4),
          matching: find.byType(TextField),
        ),
      );
      expect(brandField.decoration!.isDense, isTrue);

      // Marka alanının toplam yüksekliği zorunlu alanlarınkinden düşük.
      final brandHeight = tester
          .getRect(find.byType(TextFormField).at(4))
          .height;
      final nameHeight = tester
          .getRect(find.byType(TextFormField).at(0))
          .height;
      expect(brandHeight, lessThan(nameHeight));
    });
  });
}
