import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// Bir ilçenin merkez koordinatı — `assets/data/turkey_districts.json`'daki
/// `ilceler` girdisiyle birebir eşleşir.
class TurkeyDistrictCenter {
  final String name;
  final double lat;
  final double lng;

  const TurkeyDistrictCenter({
    required this.name,
    required this.lat,
    required this.lng,
  });

  factory TurkeyDistrictCenter.fromMap(Map<String, dynamic> map) {
    return TurkeyDistrictCenter(
      name: map['ad'] as String,
      lat: (map['lat'] as num).toDouble(),
      lng: (map['lng'] as num).toDouble(),
    );
  }
}

/// Bir ilin ilçe listesi — `turkey_districts.json`'daki tek bir kayıt.
class TurkeyProvinceDistricts {
  final String province;
  final String slug;
  final List<TurkeyDistrictCenter> districts;

  const TurkeyProvinceDistricts({
    required this.province,
    required this.slug,
    required this.districts,
  });

  factory TurkeyProvinceDistricts.fromMap(Map<String, dynamic> map) {
    final rawDistricts = map['ilceler'] as List<dynamic>? ?? const [];
    return TurkeyProvinceDistricts(
      province: map['il'] as String,
      slug: map['ilSlug'] as String,
      districts: rawDistricts
          .map((d) => TurkeyDistrictCenter.fromMap(d as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// `assets/data/turkey_districts.json` — 81 il, ilçe bazında lat/lng —
/// yükleyicisi. YALNIZ [ServiceDirectoryScreen]'deki "Konumuma göre sırala"
/// düğmesinde GPS izni verilmediğinde/istenmediğinde bir REFERANS koordinat
/// bulmak için kullanılır: kullanıcı GPS vermese bile mesafe/sıralama
/// çalışmaya devam eder, yalnız hassasiyet il/ilçe merkezi düzeyinde kalır.
///
/// Yükleme deseni [ServiceLinksService] ile AYNI: tekil [instance],
/// [ensureLoaded] tembel + paylaşımlı + tek seferlik, asset okunamazsa
/// (ör. test ortamı) sessizce boş listeye düşer — çağıran taraf `null`
/// referans koordinatla karşılaşır ve konum sıralamasını sessizce KAPALI
/// bırakır (bkz. ServiceDirectoryScreen._applyFallbackLocation).
class TurkeyDistrictsRepository {
  TurkeyDistrictsRepository._();

  static final TurkeyDistrictsRepository instance =
      TurkeyDistrictsRepository._();

  static const String _assetPath = 'assets/data/turkey_districts.json';

  List<TurkeyProvinceDistricts> _provinces = const [];
  Future<void>? _loadFuture;
  bool _loaded = false;

  bool get isLoaded => _loaded;

  /// Testler için doğrudan liste enjekte etmek üzere — gerçek 81 illik
  /// asset'e bağımlı olmadan referans koordinat mantığını doğrulamak için.
  void loadFromEntries(List<TurkeyProvinceDistricts> provinces) {
    _provinces = provinces;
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
      _provinces = decoded
          .map(
            (e) => TurkeyProvinceDistricts.fromMap(e as Map<String, dynamic>),
          )
          .toList();
    } catch (_) {
      // Asset okunamazsa (ör. test ortamı asset'i paketlemediyse) sessizce
      // boş listeyle devam edilir — referenceCenterFor null döner.
      _provinces = const [];
    }
    _loaded = true;
  }

  TurkeyProvinceDistricts? provinceByName(String province) {
    for (final p in _provinces) {
      if (p.province == province) return p;
    }
    return null;
  }

  /// [province] (+ varsa [district]) için bir referans koordinat döner:
  /// 1. [district] verilip [province] içinde adı BİREBİR eşleşen bir ilçe
  ///    varsa onun merkezi.
  /// 2. Aksi halde ilin `"Merkez"` adlı ilçesi (81 ilin çoğunda var).
  /// 3. O da yoksa (bazı büyükşehirlerde "Merkez" adlı ilçe YOK — ör. Adana
  ///    -> Seyhan, İstanbul, Ankara) listede TANIMLI İLK ilçe.
  /// İl bulunamazsa ya da ilçe listesi boşsa `null` — [ServiceDirectoryScreen]
  /// bu durumda konum sıralamasını sessizce açmaz.
  ///
  /// Hepsi "gerçek il merkezi" değil ama GPS verilmediğinde mesafeye göre
  /// sıralama için yeterince makul bir referans — asıl doğruluk zaten GPS
  /// izniyle sağlanıyor, bu yalnız bir yedek.
  TurkeyDistrictCenter? referenceCenterFor(
    String province, [
    String? district,
  ]) {
    final p = provinceByName(province);
    if (p == null || p.districts.isEmpty) return null;
    if (district != null) {
      for (final d in p.districts) {
        if (d.name == district) return d;
      }
    }
    for (final d in p.districts) {
      if (d.name == 'Merkez') return d;
    }
    return p.districts.first;
  }
}
