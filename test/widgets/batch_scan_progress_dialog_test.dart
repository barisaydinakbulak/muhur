import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/models/parsed_receipt.dart';
import 'package:muhur/services/batch_scan_queue_controller.dart';
import 'package:muhur/services/receipt_intake_controller.dart';
import 'package:muhur/services/receipt_parser.dart';
import 'package:muhur/services/receipt_uploader.dart';
import 'package:muhur/theme/app_theme.dart';
import 'package:muhur/widgets/batch_scan_progress_dialog.dart';

class _DelayedUploader implements ReceiptUploader {
  final Duration delay;
  _DelayedUploader(this.delay);

  @override
  Future<String> uploadReceipt({
    required String uid,
    required File file,
    required String extension,
    required String mimeType,
    void Function(double progress)? onProgress,
  }) async {
    await Future<void>.delayed(delay);
    return 'users/$uid/receipts/${file.uri.pathSegments.last}';
  }

  @override
  Future<void> deleteReceipt(String storagePath) async {}
}

class _FixedParser implements ReceiptParser {
  @override
  Future<ParsedReceipt> parseReceipt({
    required String storagePath,
    required String mimeType,
  }) async {
    return const ParsedReceipt(
      documentType: ReceiptDocumentType.receipt,
      store: 'Arçelik',
      product: ParsedReceiptProduct(name: 'Buzdolabı'),
      category: 'appliances',
      otherItems: [],
      confidence: ParsedReceiptConfidence(
        store: 0.9,
        productName: 0.9,
        purchaseDate: 0.9,
        totalAmount: 0.9,
      ),
      model: 'claude-haiku-4-5',
    );
  }
}

Future<void> _pump(WidgetTester tester, BatchScanQueueController controller) {
  return tester.pumpWidget(
    MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.light,
      home: Scaffold(
        body: Center(child: BatchScanProgressDialog(controller: controller)),
      ),
    ),
  );
}

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('batch_progress_dialog_test');
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  List<BatchScanInput> makeInputs(int count) => [
    for (var i = 0; i < count; i++)
      BatchScanInput(
        file: File('${tempDir.path}/belge$i.pdf')..writeAsBytesSync([i]),
        mimeType: 'application/pdf',
      ),
  ];

  testWidgets(
    'işlenirken başlık ve satır durumlarını gösterir, tamamlanınca iptal '
    'butonu kaybolur',
    (tester) async {
      final intake = ReceiptIntakeController(
        uploader: _DelayedUploader(const Duration(milliseconds: 10)),
        parser: _FixedParser(),
        compressImage: (f) async => f,
      );
      final controller = BatchScanQueueController(
        inputs: makeInputs(2),
        intakeController: intake,
        uid: 'u1',
        allowance: 2,
      );

      await _pump(tester, controller);
      unawaited(controller.run());
      await tester.pump();

      // 1/2 işleniyor — ilk öğe "İşleniyor…", ikincisi "Sırada".
      expect(find.textContaining('1/2'), findsOneWidget);
      expect(find.text('İşleniyor…'), findsOneWidget);
      expect(find.text('Sırada'), findsOneWidget);
      expect(find.text('İptal'), findsOneWidget);

      // Her iki dosya da işlensin.
      await tester.pump(const Duration(milliseconds: 10));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 10));
      await tester.pump();

      expect(find.textContaining('2/2'), findsOneWidget);
      expect(find.textContaining('Arçelik faturası okundu'), findsNWidgets(2));
      // Bitince iptal butonu gizlenir.
      expect(find.text('İptal'), findsNothing);
    },
  );

  testWidgets('iptal butonu tıklanınca kalan işlenmemiş dosyalar durur', (
    tester,
  ) async {
    final intake = ReceiptIntakeController(
      uploader: _DelayedUploader(const Duration(milliseconds: 10)),
      parser: _FixedParser(),
      compressImage: (f) async => f,
    );
    final controller = BatchScanQueueController(
      inputs: makeInputs(3),
      intakeController: intake,
      uid: 'u1',
      allowance: 3,
    );

    await _pump(tester, controller);
    unawaited(controller.run());
    await tester.pump();

    await tester.tap(find.text('İptal'));
    await tester.pump();
    expect(find.text('İptal ediliyor…'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 15));
    await tester.pump();

    expect(controller.items[0].status, BatchScanItemStatus.success);
    expect(controller.items[1].status, BatchScanItemStatus.cancelled);
    expect(controller.items[2].status, BatchScanItemStatus.cancelled);
    expect(find.text('İptal edildi'), findsNWidgets(2));
  });

  testWidgets(
    '360dp genişlikte, 1.3x textScaler ve koyu temada uzun dosya adlarıyla '
    'taşma olmadan render edilir',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final longNameFile =
          File('${tempDir.path}/cok-uzun-bir-fatura-dosyasi-adi-ornegi.pdf')
            ..writeAsBytesSync([1]);
      final intake = ReceiptIntakeController(
        uploader: _DelayedUploader(Duration.zero),
        parser: _FixedParser(),
        compressImage: (f) async => f,
      );
      final controller = BatchScanQueueController(
        inputs: [
          BatchScanInput(file: longNameFile, mimeType: 'application/pdf'),
          ...makeInputs(4),
        ],
        intakeController: intake,
        uid: 'u1',
        allowance: 2,
      );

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
              body: Center(
                child: BatchScanProgressDialog(controller: controller),
              ),
            ),
          ),
        ),
      );
      unawaited(controller.run());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 5));
      await tester.pump();

      expect(tester.takeException(), isNull);
    },
  );
}
