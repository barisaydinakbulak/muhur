import 'dart:collection';
import 'dart:typed_data';

import 'package:pdfx/pdfx.dart';

/// PDF belgesinin ilk sayfasını satır içi önizleme görseline (JPEG bayt)
/// çevirir. Onay ekranı ve ürün detayı belge kartı, kamera/galeriden gelen
/// görsellerle aynı görsel çerçeveyi PDF'ler için de kullanabilsin diye.
///
/// Arayüz olarak tanımlanır ki gerçek [PdfxFirstPageRenderer] (native
/// platform kanalı — pdfx) widget testlerinde çalışmadan, sahte bir
/// uygulama enjekte edilebilsin.
abstract class PdfFirstPageRenderer {
  /// [pdfBytes] belgesinin ilk sayfasını yaklaşık [targetWidth] piksel
  /// genişliğinde JPEG olarak render eder. Bozuk/şifreli/açılamayan belgede
  /// ya da herhangi bir render hatasında `null` döner — ASLA fırlatmaz.
  Future<Uint8List?> renderFirstPage(Uint8List pdfBytes, {int targetWidth});
}

/// [PdfFirstPageRenderer]'ın pdfx (native Android/iOS render) ile çalışan
/// gerçek uygulaması. Aynı belge (aynı bayt içeriği + hedef genişlik) için
/// tekrar render etmemek amacıyla basit bir bellek içi LRU önbellek tutar.
class PdfxFirstPageRenderer implements PdfFirstPageRenderer {
  PdfxFirstPageRenderer({this._maxCacheEntries = 8});

  /// Uygulama genelinde tek örnek — önbellek ekranlar arasında paylaşılsın
  /// diye (ör. onay ekranı + ürün detayı aynı belgeyi ayrı ayrı isteyebilir).
  static final PdfxFirstPageRenderer instance = PdfxFirstPageRenderer();

  final int _maxCacheEntries;

  /// Anahtar: `"<baytUzunluğu>_<parmakİzi>_<hedefGenişlik>"`. Değer `null`
  /// olabilir — render başarısız olan bir belgeyi de tekrar tekrar denemek
  /// yerine önbellekleriz.
  final LinkedHashMap<String, Uint8List?> _cache =
      LinkedHashMap<String, Uint8List?>();

  @override
  Future<Uint8List?> renderFirstPage(
    Uint8List pdfBytes, {
    int targetWidth = 480,
  }) async {
    final key = _cacheKey(pdfBytes, targetWidth);
    if (_cache.containsKey(key)) {
      // LRU: en son kullanılanı sona taşı.
      final cached = _cache.remove(key);
      _cache[key] = cached;
      return cached;
    }

    final result = await _renderUncached(pdfBytes, targetWidth);
    _store(key, result);
    return result;
  }

  Future<Uint8List?> _renderUncached(
    Uint8List pdfBytes,
    int targetWidth,
  ) async {
    PdfDocument? document;
    PdfPage? page;
    try {
      document = await PdfDocument.openData(pdfBytes);
      if (document.pagesCount < 1) return null;
      page = await document.getPage(1);
      final sourceWidth = page.width;
      final scale = sourceWidth > 0 ? targetWidth / sourceWidth : 1.0;
      final image = await page.render(
        width: page.width * scale,
        height: page.height * scale,
        format: PdfPageImageFormat.jpeg,
        backgroundColor: '#FFFFFF',
      );
      return image?.bytes;
    } catch (_) {
      // Bozuk/şifreli/desteklenmeyen belge — önizleme yerine çağıran taraf
      // fallback ikon gösterir, akış asla kesilmez.
      return null;
    } finally {
      try {
        await page?.close();
      } catch (_) {
        // no-op
      }
      try {
        await document?.close();
      } catch (_) {
        // no-op
      }
    }
  }

  void _store(String key, Uint8List? value) {
    _cache[key] = value;
    if (_cache.length > _maxCacheEntries) {
      _cache.remove(_cache.keys.first);
    }
  }

  String _cacheKey(Uint8List bytes, int targetWidth) =>
      '${bytes.length}_${_fingerprint(bytes)}_$targetWidth';

  /// Ucuz, içerik tabanlı bir parmak izi (32-bit FNV-1a). Kriptografik
  /// güvenlik gerekmiyor — yalnız "aynı belge mi?" sorusuna pratik bir
  /// önbellek anahtarı üretiyor.
  static int _fingerprint(Uint8List bytes) {
    const fnvPrime = 16777619;
    var hash = 2166136261;
    for (final byte in bytes) {
      hash ^= byte;
      hash = (hash * fnvPrime) & 0xFFFFFFFF;
    }
    return hash;
  }
}
