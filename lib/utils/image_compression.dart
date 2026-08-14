import 'dart:io';

import 'package:image/image.dart' as img;

/// Faturayı yüklemeden önce sıkıştırır: uzun kenar en fazla [maxLongEdge]
/// piksel, JPEG %[quality] kalite. Görüntü çözülemezse orijinal dosyayı
/// olduğu gibi döner.
Future<File> compressReceiptImage(
  File input, {
  int maxLongEdge = 1568,
  int quality = 80,
}) async {
  final bytes = await input.readAsBytes();
  img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } catch (_) {
    // Bozuk/tanınmayan format sniffer'ı istisna fırlatabilir — orijinali kullan.
    decoded = null;
  }
  if (decoded == null) return input;

  final longEdge = decoded.width > decoded.height
      ? decoded.width
      : decoded.height;
  final resized = longEdge > maxLongEdge
      ? (decoded.width >= decoded.height
            ? img.copyResize(decoded, width: maxLongEdge)
            : img.copyResize(decoded, height: maxLongEdge))
      : decoded;

  final jpegBytes = img.encodeJpg(resized, quality: quality);
  final outputPath = '${input.path}_compressed.jpg';
  final outputFile = File(outputPath);
  await outputFile.writeAsBytes(jpegBytes);
  return outputFile;
}
