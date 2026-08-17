import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'warranty_defaults_service.dart';

/// Doğrulanmış bir markanın yetkili servis iletişim bilgisi.
///
/// Şema `assets/data/service_links.json` ile birebir eşleşir (yalnız
/// [whatsapp]/[whatsappVerified] İSTEĞE BAĞLI — dosyada bazı satırlarda
/// `whatsapp` var ama `whatsappVerified` şu an HİÇBİR satırda yok; bu
/// bilinçli — doğrulanmamış numara [ServiceDirectoryScreen]'de WhatsApp
/// düğmesini göstermemeli, bkz. o dosyanın başındaki gerekçe).
class ServiceLinkEntry {
  final String brand;
  final String brandNormalized;
  final String serviceUrl;
  final String phone;
  final String verifiedAt;

  /// Uluslararası formatta WhatsApp numarası (ör. `905309186543`) — kayıtta
  /// yoksa `null`.
  final String? whatsapp;

  /// `true` YALNIZ sunucu tarafında numaranın markaya ait olduğu elle
  /// doğrulanmışsa. Alan kayıtta yoksa (bugünkü asset'in tamamında bu
  /// durum geçerli) `false`'a düşer — [whatsapp] dolu olsa bile WhatsApp
  /// düğmesi GÖSTERİLMEZ (yanlış numaraya yönlendirme riski).
  final bool whatsappVerified;

  /// Markanın resmî "şehre göre yetkili servis" sorgulama sayfası — `{sehir}`
  /// yer tutucusu barındırır (ör. `https://www.arcelik.com.tr/{sehir}-yetkili-servis`).
  /// Kayıtta yoksa `null` — bugün yalnız kalıbı doğrulanmış 7 markada dolu
  /// (bkz. `assets/data/service_links.json`), diğerlerinde
  /// [ServiceDirectoryScreen] genel [serviceUrl] bağlantısına düşer.
  final String? serviceFinderTemplate;

  /// [serviceFinderTemplate]'teki `{sehir}` yer tutucusunun beklediği biçim.
  /// Bugün doğrulanmış tüm kayıtlarda `"slug"` (aksansız, boşluksuz, küçük
  /// harf) — ileride farklı bir biçim eklenirse ayırt etmek için tutulur.
  final String? sehirBicimi;

  const ServiceLinkEntry({
    required this.brand,
    required this.brandNormalized,
    required this.serviceUrl,
    required this.phone,
    required this.verifiedAt,
    this.whatsapp,
    this.whatsappVerified = false,
    this.serviceFinderTemplate,
    this.sehirBicimi,
  });

  factory ServiceLinkEntry.fromMap(Map<String, dynamic> map) {
    return ServiceLinkEntry(
      brand: map['brand'] as String,
      brandNormalized: map['brandNormalized'] as String,
      serviceUrl: map['serviceUrl'] as String,
      phone: map['phone'] as String? ?? '',
      verifiedAt: map['verifiedAt'] as String,
      whatsapp: map['whatsapp'] as String?,
      whatsappVerified: map['whatsappVerified'] as bool? ?? false,
      serviceFinderTemplate: map['serviceFinderTemplate'] as String?,
      sehirBicimi: map['sehirBicimi'] as String?,
    );
  }
}

/// `assets/data/service_links.json` içindeki, kaynağı doğrulanmış marka ->
/// yetkili servis sayfası/telefon eşlemesini yükler.
///
/// Marka normalizasyonu için [WarrantyDefaultsService.normalizeBrand]
/// YENİDEN KULLANILIR (yeni bir normalizasyon kuralı yazılmadı) — iki
/// tabloda da "Arçelik"/"Arcelik" aynı anahtara düşmesi gerekir, ayrı bir
/// kural iki yerde farklılaşma riski taşırdı.
///
/// Yükleme deseni [WarrantyDefaultsService] ile AYNI: tekil [instance],
/// [ensureLoaded] tembel + paylaşımlı, asset okunamazsa (ör. test ortamı
/// paketlemediyse) sessizce boş listeye düşer.
class ServiceLinksService {
  ServiceLinksService._();

  static final ServiceLinksService instance = ServiceLinksService._();

  static const String _assetPath = 'assets/data/service_links.json';

  List<ServiceLinkEntry> _entries = const [];
  Future<void>? _loadFuture;
  bool _loaded = false;

  bool get isLoaded => _loaded;

  /// Testler için doğrudan liste enjekte etmek üzere.
  void loadFromEntries(List<ServiceLinkEntry> entries) {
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
          .map((e) => ServiceLinkEntry.fromMap(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      // Asset okunamazsa (ör. test ortamı asset'i paketlemediyse) sessizce
      // boş listeyle devam edilir — lookup null döner, çağıran taraf arama
      // linkine düşer.
      _entries = const [];
    }
    _loaded = true;
  }

  /// [brand] için tabloda eşleşen kaydı döner; marka boşsa, eşleşme yoksa
  /// veya asset henüz yüklenmediyse `null`.
  ServiceLinkEntry? lookup(String? brand) {
    if (brand == null || brand.trim().isEmpty) return null;
    final normalized = WarrantyDefaultsService.normalizeBrand(brand);
    for (final entry in _entries) {
      if (entry.brandNormalized == normalized) return entry;
    }
    return null;
  }
}
