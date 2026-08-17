import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// Marka+kategori bazlı, kaynağı doğrulanmış bir garanti süresi kaydı.
///
/// Şema, ileride Firestore'a taşınabilecek şekilde tasarlanmıştır — alan
/// adları `assets/data/warranty_defaults.json` ile birebir eşleşir.
class WarrantyDefaultEntry {
  final String brand;
  final String brandNormalized;
  final String category;
  final int months;
  final String source;
  final String note;
  final String verifiedAt;

  const WarrantyDefaultEntry({
    required this.brand,
    required this.brandNormalized,
    required this.category,
    required this.months,
    required this.source,
    required this.note,
    required this.verifiedAt,
  });

  factory WarrantyDefaultEntry.fromMap(Map<String, dynamic> map) {
    return WarrantyDefaultEntry(
      brand: map['brand'] as String,
      brandNormalized: map['brandNormalized'] as String,
      category: map['category'] as String,
      months: (map['months'] as num).toInt(),
      source: map['source'] as String,
      note: map['note'] as String,
      verifiedAt: map['verifiedAt'] as String,
    );
  }
}

/// `assets/data/warranty_defaults.json` içindeki marka+kategori bazlı garanti
/// süresi tablosunu yükler ve (marka, kategori) -> ay eşlemesi sağlar.
///
/// Veri şimdilik uygulama içi paketlenmiş bir JSON asset — çevrimdışı çalışır,
/// okuma maliyeti sıfırdır. Aynı şema ileride Firestore'a taşınabilir.
///
/// Tekil örnek [instance] üzerinden kullanılır; [ensureLoaded] birden çok kez
/// çağrılsa da asset yalnız bir kez okunur. Yükleme tamamlanmadan yapılan
/// [lookup] çağrıları `null` döner (istisna atmaz) — çağıran taraf isterse
/// [ensureLoaded] sonrası tekrar dener.
class WarrantyDefaultsService {
  WarrantyDefaultsService._();

  static final WarrantyDefaultsService instance = WarrantyDefaultsService._();

  static const String _assetPath = 'assets/data/warranty_defaults.json';

  List<WarrantyDefaultEntry> _entries = const [];
  Future<void>? _loadFuture;
  bool _loaded = false;

  bool get isLoaded => _loaded;

  /// Testlerde/önyüklemede doğrudan liste enjekte etmek için.
  void loadFromEntries(List<WarrantyDefaultEntry> entries) {
    _entries = entries;
    _loaded = true;
    _loadFuture = Future<void>.value();
  }

  /// Asset'i bir kez yükler; sonraki çağrılar aynı Future'ı paylaşır.
  Future<void> ensureLoaded() {
    return _loadFuture ??= _load();
  }

  Future<void> _load() async {
    try {
      final raw = await rootBundle.loadString(_assetPath);
      final decoded = jsonDecode(raw) as List<dynamic>;
      _entries = decoded
          .map((e) => WarrantyDefaultEntry.fromMap(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      // Asset okunamazsa (ör. test ortamı asset'i paketlemediyse) sessizce
      // boş listeyle devam edilir — lookup null döner, kategori varsayılanı
      // devreye girer.
      _entries = const [];
    }
    _loaded = true;
  }

  /// Marka adını küçük harfe çevirir, aksanlı harfleri sadeleştirir ve fazla
  /// boşlukları temizler. "Arçelik" ve "Arcelik" aynı anahtara düşer.
  ///
  /// Türkçe harflerin YANINDA yaygın Latin aksanları da sadeleşir: faturada
  /// marka çoğu zaman aksansız/büyük harfle basılıyor ("KARCHER"), oysa
  /// tablodaki ad aksanlı olabiliyor ("Kärcher") — ikisi aynı anahtara
  /// düşmezse o marka için servis/garanti bilgisi HİÇ eşleşmez. Bu liste
  /// genişletildiğinde `assets/data/*.json` içindeki `brandNormalized`
  /// alanları da yeniden üretilmelidir (tutarlılık testi bunu yakalar).
  static String normalizeBrand(String brand) {
    var result = brand.trim().toLowerCase();
    const replacements = {
      'ç': 'c',
      'ğ': 'g',
      'ı': 'i',
      'ö': 'o',
      'ş': 's',
      'ü': 'u',
      'İ': 'i',
      'ä': 'a',
      'à': 'a',
      'á': 'a',
      'â': 'a',
      'å': 'a',
      'è': 'e',
      'é': 'e',
      'ê': 'e',
      'ë': 'e',
      'ì': 'i',
      'í': 'i',
      'î': 'i',
      'ï': 'i',
      'ò': 'o',
      'ó': 'o',
      'ô': 'o',
      'õ': 'o',
      'ø': 'o',
      'ù': 'u',
      'ú': 'u',
      'û': 'u',
      'ñ': 'n',
      'ß': 'ss',
    };
    for (final entry in replacements.entries) {
      result = result.replaceAll(entry.key, entry.value);
    }
    result = result.replaceAll(RegExp(r'\s+'), ' ').trim();
    return result;
  }

  /// (marka, kategori) için tabloda eşleşen kaydı döner; eşleşme yoksa veya
  /// asset henüz yüklenmediyse `null`.
  WarrantyDefaultEntry? lookup({
    required String? brand,
    required String category,
  }) {
    if (brand == null || brand.trim().isEmpty) return null;
    final normalized = normalizeBrand(brand);
    for (final entry in _entries) {
      if (entry.brandNormalized == normalized && entry.category == category) {
        return entry;
      }
    }
    return null;
  }
}
