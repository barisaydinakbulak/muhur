import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/models/parsed_receipt.dart';
import 'package:muhur/services/receipt_intake_controller.dart';
import 'package:muhur/services/receipt_parser.dart';
import 'package:muhur/services/receipt_uploader.dart';

class _FakeUploader implements ReceiptUploader {
  final String returnPath;
  File? capturedFile;
  String? capturedExtension;
  String? capturedMimeType;

  _FakeUploader(this.returnPath);

  @override
  Future<String> uploadReceipt({
    required String uid,
    required File file,
    required String extension,
    required String mimeType,
    void Function(double progress)? onProgress,
  }) async {
    capturedFile = file;
    capturedExtension = extension;
    capturedMimeType = mimeType;
    onProgress?.call(1.0);
    return returnPath;
  }

  String? deletedPath;

  @override
  Future<void> deleteReceipt(String storagePath) async {
    deletedPath = storagePath;
  }
}

class _FakeParser implements ReceiptParser {
  final ParsedReceipt result;
  String? capturedStoragePath;
  String? capturedMimeType;

  _FakeParser(this.result);

  @override
  Future<ParsedReceipt> parseReceipt({
    required String storagePath,
    required String mimeType,
  }) async {
    capturedStoragePath = storagePath;
    capturedMimeType = mimeType;
    return result;
  }
}

ParsedReceipt _sampleResult() => const ParsedReceipt(
  documentType: ReceiptDocumentType.receipt,
  store: 'Apple',
  product: ParsedReceiptProduct(name: 'MacBook Air M3'),
  category: 'electronics',
  otherItems: [],
  confidence: ParsedReceiptConfidence(
    store: 0.9,
    productName: 0.9,
    purchaseDate: 0.9,
    totalAmount: 0.9,
  ),
  model: 'claude-haiku-4-5',
);

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('receipt_intake_test');
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  test(
    'görüntü için compressImage çağrılır, sıkıştırılmış dosya yüklenir ve '
    'parser storagePath ile çağrılır (gerçek ağ/servis çağrısı YOK)',
    () async {
      final inputFile = File('${tempDir.path}/receipt.jpg')
        ..writeAsBytesSync([1, 2, 3]);
      final compressedFile = File('${tempDir.path}/receipt_compressed.jpg')
        ..writeAsBytesSync([4, 5, 6]);
      File? compressCalledWith;

      final uploader = _FakeUploader('users/u1/receipts/abc.jpg');
      final parser = _FakeParser(_sampleResult());

      final controller = ReceiptIntakeController(
        uploader: uploader,
        parser: parser,
        compressImage: (file) async {
          compressCalledWith = file;
          return compressedFile;
        },
      );

      final progressValues = <double>[];
      final intake = await controller.processAndUpload(
        uid: 'u1',
        file: inputFile,
        mimeType: 'image/jpeg',
        onUploadProgress: progressValues.add,
      );

      expect(compressCalledWith?.path, inputFile.path);
      expect(uploader.capturedFile?.path, compressedFile.path);
      expect(uploader.capturedExtension, 'jpg');
      expect(uploader.capturedMimeType, 'image/jpeg');
      expect(progressValues, [1.0]);
      expect(parser.capturedStoragePath, 'users/u1/receipts/abc.jpg');
      expect(parser.capturedMimeType, 'image/jpeg');
      expect(intake.storagePath, 'users/u1/receipts/abc.jpg');
      expect(intake.result.product.name, 'MacBook Air M3');
    },
  );

  test('PDF için compressImage çağrılmaz, orijinal dosya yüklenir', () async {
    final inputFile = File('${tempDir.path}/receipt.pdf')
      ..writeAsBytesSync([1, 2, 3]);
    var compressCalled = false;

    final uploader = _FakeUploader('users/u1/receipts/abc.pdf');
    final parser = _FakeParser(_sampleResult());

    final controller = ReceiptIntakeController(
      uploader: uploader,
      parser: parser,
      compressImage: (file) async {
        compressCalled = true;
        return file;
      },
    );

    final intake = await controller.processAndUpload(
      uid: 'u1',
      file: inputFile,
      mimeType: 'application/pdf',
    );

    expect(compressCalled, isFalse);
    expect(uploader.capturedFile?.path, inputFile.path);
    expect(uploader.capturedExtension, 'pdf');
    expect(intake.storagePath, 'users/u1/receipts/abc.pdf');
  });

  test('extensionForMimeType bilinen tipleri doğru eşler', () {
    expect(extensionForMimeType('image/jpeg'), 'jpg');
    expect(extensionForMimeType('image/png'), 'png');
    expect(extensionForMimeType('application/pdf'), 'pdf');
    expect(extensionForMimeType('text/plain'), 'bin');
  });

  test('generateReceiptId ardışık çağrılarda farklı değerler üretir', () {
    final id1 = generateReceiptId();
    final id2 = generateReceiptId();
    expect(id1, isNotEmpty);
    expect(id1, isNot(equals(id2)));
  });
}
