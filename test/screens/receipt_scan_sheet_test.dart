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
}
