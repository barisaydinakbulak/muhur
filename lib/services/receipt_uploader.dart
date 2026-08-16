import 'dart:io';
import 'dart:math';

import 'package:firebase_storage/firebase_storage.dart';

/// Bir fatura/fiş dosyasını Firebase Storage'a yükleyen kaynağın arayüzü.
/// [FirebaseReceiptUploader] gerçek Storage üzerinden çalışır; testlerde sahte
/// bir uygulama kullanılır.
abstract class ReceiptUploader {
  /// Dosyayı `users/{uid}/receipts/{id}.{extension}` altına yükler ve
  /// storage yolunu döner. [onProgress] 0.0-1.0 arası ilerleme bildirir.
  Future<String> uploadReceipt({
    required String uid,
    required File file,
    required String extension,
    required String mimeType,
    void Function(double progress)? onProgress,
  });

  /// Daha önce [uploadReceipt] ile yüklenmiş bir belgeyi siler — toplu
  /// taramada kullanıcı bir belgeyi "Atla" ile geçtiğinde, kaydedilmeyecek
  /// dosyanın Storage'da öksüz kalmaması için çağrılır. Silme başarısız
  /// olursa (ör. zaten silinmiş) akışı bozmaz, hatayı yutar.
  Future<void> deleteReceipt(String storagePath);
}

/// [mimeType]'a göre dosya uzantısı döner; bilinmeyen tiplerde `bin` kullanır.
String extensionForMimeType(String mimeType) {
  switch (mimeType) {
    case 'image/jpeg':
      return 'jpg';
    case 'image/png':
      return 'png';
    case 'image/webp':
      return 'webp';
    case 'image/gif':
      return 'gif';
    case 'application/pdf':
      return 'pdf';
    default:
      return 'bin';
  }
}

/// [extensionForMimeType]'ın ters yönü: dosya uzantısından MIME tipi çıkarır.
/// "Belge ekle" akışında kullanıcının seçtiği dosyanın tipini belirlemek için
/// kullanılır. Bilinmeyen/eksik uzantıda `application/octet-stream` döner —
/// bu durumda Storage kuralı (yalnız `image/*` veya `application/pdf`) yazmayı
/// zaten reddeder, akış SnackBar hatasıyla nazikçe biter.
String mimeTypeForExtension(String? extension) {
  switch ((extension ?? '').toLowerCase()) {
    case 'jpg':
    case 'jpeg':
      return 'image/jpeg';
    case 'png':
      return 'image/png';
    case 'webp':
      return 'image/webp';
    case 'heic':
      return 'image/heic';
    case 'pdf':
      return 'application/pdf';
    default:
      return 'application/octet-stream';
  }
}

/// Storage nesne adı için çakışma ihtimali düşük bir kimlik üretir.
/// Harici bir `uuid` bağımlılığı eklemek yerine zaman damgası + rastgele ek
/// kullanır (bkz. [Product] id üretimindeki aynı yaklaşım).
String generateReceiptId() {
  final timestamp = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
  final suffix = Random().nextInt(1 << 32).toRadixString(36);
  return '$timestamp$suffix';
}

class FirebaseReceiptUploader implements ReceiptUploader {
  final FirebaseStorage _storage;

  FirebaseReceiptUploader({FirebaseStorage? storage})
    : _storage = storage ?? FirebaseStorage.instance;

  @override
  Future<String> uploadReceipt({
    required String uid,
    required File file,
    required String extension,
    required String mimeType,
    void Function(double progress)? onProgress,
  }) async {
    final path = 'users/$uid/receipts/${generateReceiptId()}.$extension';
    final ref = _storage.ref(path);
    final task = ref.putFile(file, SettableMetadata(contentType: mimeType));

    if (onProgress != null) {
      task.snapshotEvents.listen((snapshot) {
        if (snapshot.totalBytes > 0) {
          onProgress(snapshot.bytesTransferred / snapshot.totalBytes);
        }
      });
    }

    await task;
    return path;
  }

  @override
  Future<void> deleteReceipt(String storagePath) async {
    try {
      await _storage.ref(storagePath).delete();
    } catch (_) {
      // Silme başarısız olsa da (zaten silinmiş, ağ hatası vb.) akışı
      // bozmaya değmez — dosya en kötü ihtimalle Storage'da öksüz kalır.
    }
  }
}
