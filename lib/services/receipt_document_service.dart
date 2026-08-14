import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';

/// Detay ekranındaki belge kartının Storage erişimi için arayüz.
/// [FirebaseReceiptDocumentService] gerçek Storage üzerinden çalışır;
/// testlerde sahte bir uygulama kullanılır.
abstract class ReceiptDocumentService {
  /// Görüntü belgesi için satır içi önizleme baytlarını döner.
  Future<Uint8List?> loadPreviewBytes(String storagePath);

  /// Belgeyi cihazın geçici dizinine indirir ve yerel dosyayı döner —
  /// "Aç" (PDF) ve "Paylaş" akışları bu dosya üzerinden çalışır.
  Future<File> downloadToLocalFile(String storagePath, String fileName);
}

/// Storage indirmeleri için tek satırlık boyut sınırı (15MB — yükleme
/// sınırıyla tutarlı).
const int kMaxReceiptDownloadBytes = 15 * 1024 * 1024;

class FirebaseReceiptDocumentService implements ReceiptDocumentService {
  final FirebaseStorage _storage;

  FirebaseReceiptDocumentService({FirebaseStorage? storage})
    : _storage = storage ?? FirebaseStorage.instance;

  @override
  Future<Uint8List?> loadPreviewBytes(String storagePath) {
    return _storage.ref(storagePath).getData(kMaxReceiptDownloadBytes);
  }

  @override
  Future<File> downloadToLocalFile(String storagePath, String fileName) async {
    final bytes = await _storage
        .ref(storagePath)
        .getData(kMaxReceiptDownloadBytes);
    if (bytes == null) {
      throw StateError('Belge indirilemedi: $storagePath');
    }
    final file = File('${Directory.systemTemp.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }
}
