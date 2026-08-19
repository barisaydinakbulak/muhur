import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/screens/receipt_scan_sheet.dart';
import 'package:muhur/theme/app_theme.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

Future<void> _pumpSheetHost(
  WidgetTester tester,
  ValueNotifier<ReceiptScanChoice?> resultHolder,
) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.light,
      home: Scaffold(
        body: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () async {
              resultHolder.value = await showReceiptScanSheet(context);
            },
            child: const Text('aç'),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('Dört seçenek de gösterilir', (tester) async {
    final resultHolder = ValueNotifier<ReceiptScanChoice?>(null);
    await _pumpSheetHost(tester, resultHolder);

    await tester.tap(find.text('aç'));
    await tester.pumpAndSettle();

    expect(find.text('Fatura tara (kamera)'), findsOneWidget);
    expect(find.text('Galeriden seç'), findsOneWidget);
    expect(find.text('PDF seç'), findsOneWidget);
    expect(find.text('Elle ekle'), findsOneWidget);
  });

  testWidgets('Sayfanın bir başlığı vardır (başlıksız seçenek yığını değil)', (
    tester,
  ) async {
    final resultHolder = ValueNotifier<ReceiptScanChoice?>(null);
    await _pumpSheetHost(tester, resultHolder);

    await tester.tap(find.text('aç'));
    await tester.pumpAndSettle();

    expect(find.text('Nasıl ekleyelim?'), findsOneWidget);
  });

  testWidgets(
    'Amiral seçenek "Fatura tara" görsel olarak öne çıkar: dolu petrol kart '
    '+ ÖNERİLEN rozeti + açıklama satırı (dört seçenek EŞİT ağırlıkta değil)',
    (tester) async {
      final resultHolder = ValueNotifier<ReceiptScanChoice?>(null);
      await _pumpSheetHost(tester, resultHolder);

      await tester.tap(find.text('aç'));
      await tester.pumpAndSettle();

      expect(find.text('ÖNERİLEN'), findsOneWidget);
      expect(
        find.text('Belgeyi çek, alanlar kendiliğinden dolsun'),
        findsOneWidget,
      );

      // Kamera kartının zemini marka petrolü; diğer seçeneklerin kendi
      // zemini yok (sayfa kartının üstünde düz satır).
      final cameraCard = tester.widget<Material>(
        find
            .ancestor(
              of: find.text('Fatura tara (kamera)'),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(cameraCard.color, AppPalette.primary);

      // Amiral seçenek diğerlerinden daha büyük yazılır.
      final cameraStyle = tester
          .widget<Text>(find.text('Fatura tara (kamera)'))
          .style!;
      final manualStyle = tester.widget<Text>(find.text('Elle ekle')).style!;
      expect(cameraStyle.fontSize!, greaterThan(manualStyle.fontSize!));
    },
  );

  testWidgets(
    'Toplu tarama bu sayfada GÖRÜNÜR: galeri ve PDF satırları çoklu seçimi '
    'söyler (ayrı bir "toplu tarama" seçeneği yok, çoklu seçim bu iki '
    'kaynaktan geliyor)',
    (tester) async {
      final resultHolder = ValueNotifier<ReceiptScanChoice?>(null);
      await _pumpSheetHost(tester, resultHolder);

      await tester.tap(find.text('aç'));
      await tester.pumpAndSettle();

      expect(
        find.text('Birden fazla görsel seçebilirsin — toplu tarama'),
        findsOneWidget,
      );
      expect(
        find.text('Birden fazla PDF seçebilirsin — toplu tarama'),
        findsOneWidget,
      );
      expect(find.textContaining('toplu tarama'), findsNWidgets(2));
    },
  );

  testWidgets(
    'Seçenekler kategori ikonlarıyla aynı Phosphor Fill setini kullanır '
    '(düz Material ikon YOK — görsel tutarsızlık geri gelmesin)',
    (tester) async {
      final resultHolder = ValueNotifier<ReceiptScanChoice?>(null);
      await _pumpSheetHost(tester, resultHolder);

      await tester.tap(find.text('aç'));
      await tester.pumpAndSettle();

      expect(find.byIcon(PhosphorIconsFill.camera), findsOneWidget);
      expect(find.byIcon(PhosphorIconsFill.imagesSquare), findsOneWidget);
      expect(find.byIcon(PhosphorIconsFill.filePdf), findsOneWidget);
      expect(find.byIcon(PhosphorIconsFill.notePencil), findsOneWidget);

      // Eski düz Material ikonları geri sızmasın.
      expect(find.byIcon(Icons.photo_camera_outlined), findsNothing);
      expect(find.byIcon(Icons.photo_library_outlined), findsNothing);
      expect(find.byIcon(Icons.picture_as_pdf_outlined), findsNothing);
      expect(find.byIcon(Icons.edit_outlined), findsNothing);
    },
  );

  testWidgets('Kamera seçeneği ReceiptScanChoice.camera döner', (tester) async {
    final resultHolder = ValueNotifier<ReceiptScanChoice?>(null);
    await _pumpSheetHost(tester, resultHolder);

    await tester.tap(find.text('aç'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fatura tara (kamera)'));
    await tester.pumpAndSettle();

    expect(resultHolder.value, ReceiptScanChoice.camera);
  });

  testWidgets('Galeriden seç seçeneği ReceiptScanChoice.gallery döner', (
    tester,
  ) async {
    final resultHolder = ValueNotifier<ReceiptScanChoice?>(null);
    await _pumpSheetHost(tester, resultHolder);

    await tester.tap(find.text('aç'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Galeriden seç'));
    await tester.pumpAndSettle();

    expect(resultHolder.value, ReceiptScanChoice.gallery);
  });

  testWidgets('PDF seç seçeneği ReceiptScanChoice.pdf döner', (tester) async {
    final resultHolder = ValueNotifier<ReceiptScanChoice?>(null);
    await _pumpSheetHost(tester, resultHolder);

    await tester.tap(find.text('aç'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('PDF seç'));
    await tester.pumpAndSettle();

    expect(resultHolder.value, ReceiptScanChoice.pdf);
  });

  testWidgets('Elle ekle seçeneği ReceiptScanChoice.manual döner', (
    tester,
  ) async {
    final resultHolder = ValueNotifier<ReceiptScanChoice?>(null);
    await _pumpSheetHost(tester, resultHolder);

    await tester.tap(find.text('aç'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Elle ekle'));
    await tester.pumpAndSettle();

    expect(resultHolder.value, ReceiptScanChoice.manual);
  });

  testWidgets(
    'Koyu temada ve büyük textScaler ile taşma olmadan render edilir',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final resultHolder = ValueNotifier<ReceiptScanChoice?>(null);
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
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () async {
                    resultHolder.value = await showReceiptScanSheet(context);
                  },
                  child: const Text('aç'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('aç'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Elle ekle'), findsOneWidget);
    },
  );

  testWidgets('Dar ekran + çok büyük textScaler: başlık, rozet ve dört seçenek '
      'taşma çizgisi olmadan render edilir (aydınlık ve koyu)', (tester) async {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final resultHolder = ValueNotifier<ReceiptScanChoice?>(null);
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(2.0),
          ),
          child: MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: theme,
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () async {
                    resultHolder.value = await showReceiptScanSheet(context);
                  },
                  child: const Text('aç'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('aç'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Nasıl ekleyelim?'), findsOneWidget);
      expect(find.text('ÖNERİLEN'), findsOneWidget);
    }
  });
}
