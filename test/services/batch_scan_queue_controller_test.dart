import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/models/parsed_receipt.dart';
import 'package:muhur/services/batch_scan_queue_controller.dart';
import 'package:muhur/services/receipt_intake_controller.dart';
import 'package:muhur/services/receipt_parser.dart';
import 'package:muhur/services/receipt_uploader.dart';

/// Yükleme sırasını gözlemlemek için başlama/bitme olaylarını loglar —
/// kuyruğun PARALEL değil SIRALI çalıştığını doğrulamak için kullanılır: eğer
/// paralel olsaydı ikinci öğenin "start"ı, birincinin "end"inden ÖNCE
/// loglanırdı.
class _LoggingUploader implements ReceiptUploader {
  final List<String> log;
  final Duration delay;

  _LoggingUploader(this.log, {this.delay = const Duration(milliseconds: 5)});

  @override
  Future<String> uploadReceipt({
    required String uid,
    required File file,
    required String extension,
    required String mimeType,
    void Function(double progress)? onProgress,
  }) async {
    final name = file.uri.pathSegments.last;
    log.add('start:$name');
    await Future<void>.delayed(delay);
    log.add('end:$name');
    return 'users/$uid/receipts/$name';
  }

  @override
  Future<void> deleteReceipt(String storagePath) async {}
}

ParsedReceipt _receiptFor(String storagePath) => ParsedReceipt(
  documentType: ReceiptDocumentType.receipt,
  store: 'Mağaza $storagePath',
  product: const ParsedReceiptProduct(name: 'Ürün'),
  category: 'electronics',
  otherItems: const [],
  confidence: const ParsedReceiptConfidence(
    store: 0.9,
    productName: 0.9,
    purchaseDate: 0.9,
    totalAmount: 0.9,
  ),
  model: 'claude-haiku-4-5',
);

class _FixedParser implements ReceiptParser {
  /// Bu alt dizeyi içeren storagePath'lerde hata fırlatır — hata dayanıklılığı
  /// senaryosu için.
  final String? failOnContains;

  _FixedParser({this.failOnContains});

  @override
  Future<ParsedReceipt> parseReceipt({
    required String storagePath,
    required String mimeType,
  }) async {
    if (failOnContains != null && storagePath.contains(failOnContains!)) {
      throw StateError('ayrıştırma başarısız: $storagePath');
    }
    return _receiptFor(storagePath);
  }
}

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('batch_scan_queue_test');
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

  test('kuyruk dosyaları SIRAYLA işler — paralel çalışmaz', () async {
    final log = <String>[];
    final intake = ReceiptIntakeController(
      uploader: _LoggingUploader(log),
      parser: _FixedParser(),
      compressImage: (f) async => f,
    );
    final controller = BatchScanQueueController(
      inputs: makeInputs(3),
      intakeController: intake,
      uid: 'u1',
      allowance: 3,
    );

    await controller.run();

    expect(log, [
      'start:belge0.pdf',
      'end:belge0.pdf',
      'start:belge1.pdf',
      'end:belge1.pdf',
      'start:belge2.pdf',
      'end:belge2.pdf',
    ]);
    expect(controller.successCount, 3);
    expect(controller.isDone, isTrue);
    expect(
      controller.successfulItems.map((i) => i.input.file.path.split('/').last),
      ['belge0.pdf', 'belge1.pdf', 'belge2.pdf'],
    );
  });

  test(
    'kalan hak (allowance) toplam dosyadan azsa yalnız ilk N işlenir, kalanlar '
    'hiç ağa gönderilmeden limitSkipped olur',
    () async {
      final log = <String>[];
      final intake = ReceiptIntakeController(
        uploader: _LoggingUploader(log, delay: Duration.zero),
        parser: _FixedParser(),
        compressImage: (f) async => f,
      );
      final controller = BatchScanQueueController(
        inputs: makeInputs(5),
        intakeController: intake,
        uid: 'u1',
        allowance: 2,
      );

      await controller.run();

      expect(controller.successCount, 2);
      expect(controller.limitSkippedCount, 3);
      expect(log, ['start:belge0.pdf', 'end:belge0.pdf', 'start:belge1.pdf', 'end:belge1.pdf']);
      expect(
        controller.items
            .skip(2)
            .every((i) => i.status == BatchScanItemStatus.limitSkipped),
        isTrue,
      );
    },
  );

  test(
    'iptal edilince henüz sırası gelmemiş dosyalar durur, bitmiş olan '
    'kuyrukta (başarılı) kalır',
    () async {
      final log = <String>[];
      final intake = ReceiptIntakeController(
        uploader: _LoggingUploader(log, delay: const Duration(milliseconds: 10)),
        parser: _FixedParser(),
        compressImage: (f) async => f,
      );
      final controller = BatchScanQueueController(
        inputs: makeInputs(4),
        intakeController: intake,
        uid: 'u1',
        allowance: 4,
      );

      final future = controller.run();
      // İlk öğe işlenirken iptal iste.
      await Future<void>.delayed(const Duration(milliseconds: 2));
      controller.cancel();
      await future;

      expect(controller.items[0].status, BatchScanItemStatus.success);
      expect(controller.items[1].status, BatchScanItemStatus.cancelled);
      expect(controller.items[2].status, BatchScanItemStatus.cancelled);
      expect(controller.items[3].status, BatchScanItemStatus.cancelled);
      expect(controller.successfulItems, hasLength(1));
    },
  );

  test(
    'bir dosyanın ayrıştırma hatası kuyruğu durdurmaz — diğerleri işlenmeye '
    'devam eder, hatalı öğe error olarak işaretlenir',
    () async {
      final log = <String>[];
      final intake = ReceiptIntakeController(
        uploader: _LoggingUploader(log, delay: Duration.zero),
        parser: _FixedParser(failOnContains: 'belge1'),
        compressImage: (f) async => f,
      );
      final controller = BatchScanQueueController(
        inputs: makeInputs(3),
        intakeController: intake,
        uid: 'u1',
        allowance: 3,
      );

      await controller.run();

      expect(controller.items[0].status, BatchScanItemStatus.success);
      expect(controller.items[1].status, BatchScanItemStatus.error);
      expect(controller.items[1].error, isA<StateError>());
      expect(controller.items[2].status, BatchScanItemStatus.success);
      expect(controller.successCount, 2);
      expect(controller.errorCount, 1);
    },
  );

  test('boş girdi listesiyle run() hemen tamamlanır', () async {
    final intake = ReceiptIntakeController(
      uploader: _LoggingUploader([]),
      parser: _FixedParser(),
      compressImage: (f) async => f,
    );
    final controller = BatchScanQueueController(
      inputs: const [],
      intakeController: intake,
      uid: 'u1',
      allowance: 15,
    );

    await controller.run();

    expect(controller.isDone, isTrue);
    expect(controller.total, 0);
    expect(controller.successCount, 0);
  });

  test('run() sırasında dinleyicilere bildirim yapılır', () async {
    final intake = ReceiptIntakeController(
      uploader: _LoggingUploader([], delay: Duration.zero),
      parser: _FixedParser(),
      compressImage: (f) async => f,
    );
    final controller = BatchScanQueueController(
      inputs: makeInputs(2),
      intakeController: intake,
      uid: 'u1',
      allowance: 2,
    );

    var notifyCount = 0;
    controller.addListener(() => notifyCount++);

    await controller.run();

    expect(notifyCount, greaterThan(0));
  });
}
