import 'dart:io';

import '../models/parsed_receipt.dart';
import '../utils/image_compression.dart';
import 'receipt_parser.dart';
import 'receipt_uploader.dart';

/// FAB'dan "kamera/galeri/PDF" seçimi sonrası akışı yürütür: görüntüyse
/// sıkıştır → Storage'a yükle → `parseReceipt`'i çağır. [uploader]/[parser]
/// enjekte edildiği için testte sahte uygulamalarla, gerçek ağ/servis çağrısı
/// OLMADAN doğrulanabilir.
class ReceiptIntakeController {
  final ReceiptUploader uploader;
  final ReceiptParser parser;
  final Future<File> Function(File input) compressImage;

  ReceiptIntakeController({
    required this.uploader,
    required this.parser,
    Future<File> Function(File input)? compressImage,
  }) : compressImage = compressImage ?? compressReceiptImage;

  Future<({String storagePath, ParsedReceipt result})> processAndUpload({
    required String uid,
    required File file,
    required String mimeType,
    void Function(double progress)? onUploadProgress,
  }) async {
    final uploadFile = mimeType.startsWith('image/')
        ? await compressImage(file)
        : file;

    final storagePath = await uploader.uploadReceipt(
      uid: uid,
      file: uploadFile,
      extension: extensionForMimeType(mimeType),
      mimeType: mimeType,
      onProgress: onUploadProgress,
    );

    final result = await parser.parseReceipt(
      storagePath: storagePath,
      mimeType: mimeType,
    );
    return (storagePath: storagePath, result: result);
  }
}
