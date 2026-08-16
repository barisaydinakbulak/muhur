import 'dart:io';

import 'package:file_picker/file_picker.dart';

import 'receipt_uploader.dart' show mimeTypeForExtension;

/// Kullanıcının cihazdan seçtiği tek bir belge (PDF/görsel) — ürün detayında
/// "Belge ekle" akışının sonucu.
class PickedDocument {
  final File file;
  final String mimeType;

  const PickedDocument({required this.file, required this.mimeType});
}

/// "Belge ekle" akışı için tekli dosya seçiciyi soyutlar. Testlerde sahte bir
/// uygulama enjekte edilir; gerçek uygulama [FileSystemDocumentPicker] cihaz
/// dosya seçiciyi (file_picker) açar.
abstract class DocumentPicker {
  /// Kullanıcı bir dosya seçerse [PickedDocument] döner; vazgeçerse `null`.
  Future<PickedDocument?> pickDocument();
}

class FileSystemDocumentPicker implements DocumentPicker {
  @override
  Future<PickedDocument?> pickDocument() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png', 'webp', 'heic'],
    );
    final path = picked?.path;
    if (path == null) return null;
    final name = picked!.name;
    final dotIndex = name.lastIndexOf('.');
    final extension = dotIndex == -1 ? null : name.substring(dotIndex + 1);
    return PickedDocument(
      file: File(path),
      mimeType: mimeTypeForExtension(extension),
    );
  }
}
