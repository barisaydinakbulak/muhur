import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart' as url_launcher;

import '../data/istanbul_districts.dart';
import '../data/turkish_provinces.dart';
import '../l10n/generated/app_localizations.dart';
import '../services/nearby_services_service.dart';
import '../services/service_links_service.dart';
import '../theme/app_theme.dart';
import '../utils/city_slug.dart';

const String _lastCityPrefKey = 'muhur_service_directory_last_city';

/// Ürün detayındaki "Yetkili servis" satırından açılır. Kendi [Scaffold]'u
/// vardır — push edilen ekranlarda Material atası eksikse tema gelmez.
///
/// Bilgi hiyerarşisi BİLİNÇLİ olarak dürüsttür (bkz. kullanıcı şikâyeti:
/// arama sonuçlarının "yetkili" sanılması yetkisiz serviste onarım ->
/// garanti kaybı riski taşır):
/// 1. BİRİNCİL, en üstte, HER ZAMAN açık — markanın resmî kanalları: destek
///    hattı (ARA), şartlı WHATSAPP ve markanın resmî yetkili servis
///    sorgulama sayfasına bağlantı. Bu tek bölümün ("MARKANIN RESMİ DESTEK
///    KANALLARI") kendisi doğrulanmış kaynaktır, "yetkili" ima etmesi doğru.
///    Kayıtta `serviceFinderTemplate` VARSA (bugün 7 marka: Arçelik, Beko,
///    Grundig, Vestel, Regal, Siemens, Profilo) bölümün EN ÖNE ÇIKAN eylemi
///    olarak "`<Marka>` yetkili servisleri — `<Şehir>`" düğmesi eklenir — Google
///    araması yetkili olup olmadığını bilmez, markanın kendi şehir bazlı
///    sorgu sayfası tek güvenilir kaynak. Şehir seçilmemişse düğme yerine
///    "Şehir seç" yönlendirmesi gösterilir (bkz. [_ServiceFinderAction]).
/// 2. İKİNCİL, başlığında "yetkili" GEÇMEYEN "YAKINDAKİ SERVİSLER (ARAMA
///    SONUCU)" bölümü — Google Places sorgusu (KONUM İZNİ YOK, kullanıcı
///    şehri elle seçer) tamircilerin kendini "yetkili" diye tanıtmasından
///    ETKİLENEBİLİR, bu yüzden varsayılan KAPALI gelir; kullanıcı bilerek
///    açar, açılınca güçlü uyarı şeridiyle karşılaşır.
class ServiceDirectoryScreen extends StatefulWidget {
  final String brand;

  /// Harici bağlantı (tel:/wa.me/https) açma davranışı — varsayılan
  /// `url_launcher`'ın `launchUrl`'ü. Testte sahte enjekte edilebilir; gerçek
  /// platform kanalı widget testinde kayıtlı DEĞİLDİR.
  final Future<bool> Function(Uri uri)? openExternalLink;

  /// "Yakındaki servisler" sorgusu. Testler için enjekte edilebilir;
  /// verilmezse gerçek Firebase Functions üzerinden çalışan
  /// [CloudFunctionsNearbyServicesService] tembel oluşturulur.
  final NearbyServicesService? nearbyServicesService;

  /// Son seçilen şehri okur. Testler için enjekte edilebilir; verilmezse
  /// gerçek SharedPreferences kullanılır.
  final Future<String?> Function()? loadLastCity;

  /// Seçilen şehri kaydeder. Testler için enjekte edilebilir; verilmezse
  /// gerçek SharedPreferences kullanılır.
  final Future<void> Function(String city)? saveLastCity;

  const ServiceDirectoryScreen({
    super.key,
    required this.brand,
    this.openExternalLink,
    this.nearbyServicesService,
    this.loadLastCity,
    this.saveLastCity,
  });

  @override
  State<ServiceDirectoryScreen> createState() => _ServiceDirectoryScreenState();
}

class _ServiceDirectoryScreenState extends State<ServiceDirectoryScreen> {
  late final NearbyServicesService _service =
      widget.nearbyServicesService ?? CloudFunctionsNearbyServicesService();

  late final Future<String?> Function() _loadLastCity =
      widget.loadLastCity ?? _defaultLoadLastCity;

  late final Future<void> Function(String city) _saveLastCity =
      widget.saveLastCity ?? _defaultSaveLastCity;

  late final Future<bool> Function(Uri uri) _openExternalLink =
      widget.openExternalLink ?? _defaultOpenExternalLink;

  static Future<String?> _defaultLoadLastCity() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_lastCityPrefKey);
  }

  static Future<void> _defaultSaveLastCity(String city) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastCityPrefKey, city);
  }

  static Future<bool> _defaultOpenExternalLink(Uri uri) {
    return url_launcher.launchUrl(
      uri,
      mode: url_launcher.LaunchMode.externalApplication,
    );
  }

  String? _selectedCity;

  /// Yalnız [_selectedCity] `'İstanbul'` ise ve kullanıcı ilçe belirttiyse
  /// dolu — [_ServiceFinderAction]/[_serviceFinderUri] BUNU KULLANMAZ (marka
  /// sayfaları ilçe bazlı değil, `citySlug` yalnız il bekler), yalnız
  /// yakındaki servis aramasını ([_search]) ve şehir alanının GÖSTERİMİNİ
  /// ([_displayCity]) daha isabetli hale getirir.
  String? _selectedDistrict;
  bool _searching = false;
  NearbyServicesResponse? _result;
  String? _searchError;

  // "Yakındaki servisler" bölümü VARSAYILAN KAPALI gelir — arama sonuçları
  // yetkisiz dükkânları da içerebilir, kullanıcı bilerek açmalı (bkz. sınıf
  // dokümanındaki gerekçe). Son şehir hatırlanıp otomatik arama başlarsa
  // (aşağıda initState'te) anlamlı içerik zaten var demektir, o durumda
  // bölüm otomatik açılır.
  bool _nearbyExpanded = false;

  // Yarışan sorguları eler: kullanıcı bir arama sürerken şehir değiştirirse,
  // eski (yavaş) yanıt geldiğinde ekranı GÜNCELLEMEMELİ — yalnız EN SON
  // başlatılan sorgunun sonucu yazılır.
  int _searchGeneration = 0;

  @override
  void initState() {
    super.initState();
    // Asset yükleme tamamlandığında (ilk açılışta henüz bitmemiş olabilir)
    // marka destek kartı yeniden değerlendirsin diye (bkz.
    // product_detail_screen.dart'taki ServiceLinksService ile aynı desen).
    ServiceLinksService.instance.ensureLoaded().then((_) {
      if (!mounted) return;
      setState(() {});
    });
    _loadLastCity()
        .then((city) {
          if (!mounted || city == null || city.trim().isEmpty) return;
          setState(() {
            _selectedCity = city;
            // Hatırlanan şehirle otomatik arama başlıyor — bölüm zaten
            // anlamlı içerik göstereceğinden kapalı BAŞLAMAMALI.
            _nearbyExpanded = true;
          });
          _search();
        })
        .catchError((Object _) {
          // Depo okunamazsa (ör. test ortamı) sessizce "her seferinde sor"
          // durumuna düşülür — YENİ bir hata yolu eklemez.
        });
  }

  /// [_selectedCity] + (varsa) [_selectedDistrict] birleşimi — hem şehir
  /// alanının gösterimi hem yakındaki servis aramasının gönderdiği serbest
  /// metin BUNU kullanır (ör. "İstanbul, Kadıköy" arama Google/AI tarafında
  /// il adından daha isabetli sonuç verir). [_ServiceFinderAction] ve
  /// [_serviceFinderUri] bunu KULLANMAZ — bkz. [_selectedDistrict] dokümanı.
  String? get _displayCity {
    final city = _selectedCity;
    if (city == null) return null;
    final district = _selectedDistrict;
    return district == null ? city : '$city, $district';
  }

  Future<void> _search() async {
    final searchCity = _displayCity;
    if (searchCity == null) return; // Şehir seçilmeden sorgu YAPILMAZ.

    final generation = ++_searchGeneration;
    setState(() {
      _searching = true;
      _searchError = null;
    });
    try {
      final result = await _service.search(
        brand: widget.brand,
        city: searchCity,
      );
      if (!mounted || generation != _searchGeneration) return;
      setState(() {
        _result = result;
        _searching = false;
      });
    } on FirebaseFunctionsException catch (e) {
      if (!mounted || generation != _searchGeneration) return;
      setState(() {
        _searching = false;
        _searchError = _mapError(AppLocalizations.of(context), e);
      });
    } catch (_) {
      if (!mounted || generation != _searchGeneration) return;
      setState(() {
        _searching = false;
        _searchError = AppLocalizations.of(
          context,
        ).serviceDirectoryNetworkError;
      });
    }
  }

  /// Sunucudan (ya da fonksiyon henüz deploy edilmediyse SDK'nın kendisinden)
  /// gelen hata kodunu anlaşılır Türkçe metne çevirir. Adlandırılmamış TÜM
  /// kodlar (`not-found` dahil — deploy edilmemiş fonksiyon durumu) genel ağ
  /// hatası mesajına düşer; ekran her durumda "tekrar dene" sunar.
  String _mapError(AppLocalizations l10n, FirebaseFunctionsException e) {
    switch (e.code) {
      case 'resource-exhausted':
        return l10n.serviceDirectoryQuotaExceeded;
      case 'internal':
        return l10n.serviceDirectoryConfigError;
      default:
        return l10n.serviceDirectoryNetworkError;
    }
  }

  Future<void> _pickCity() async {
    final selected = await showModalBottomSheet<_PickedCity>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _CityPickerSheet(),
    );
    if (selected == null || !mounted) return;
    setState(() {
      _selectedCity = selected.province;
      _selectedDistrict = selected.district;
    });
    // Kaydetme başarısız olsa bile (ör. test ortamı/depo hatası) arama akışı
    // KESİLMEMELİ — yalnız "hatırlama" bir sonraki açılışta çalışmaz. Yalnız
    // il kaydedilir (ilçe kalıcı hatırlanmaz) — bir sonraki açılışta
    // [_selectedDistrict] `null` başlar, kullanıcı isterse yeniden seçer.
    _saveLastCity(selected.province).catchError((Object _) {});
    _search();
  }

  /// `serviceFinderTemplate`'teki `{sehir}` yer tutucusunu [city]'nin
  /// slug'ıyla değiştirip tam URL üretir (ör. `Arçelik` + `İstanbul` ->
  /// `https://www.arcelik.com.tr/istanbul-yetkili-servis`).
  Uri _serviceFinderUri(String template, String city) {
    return Uri.parse(template.replaceAll('{sehir}', citySlug(city)));
  }

  Future<void> _launch(Uri uri) async {
    bool success;
    try {
      success = await _openExternalLink(uri);
    } catch (_) {
      success = false;
    }
    if (success || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).authorizedServiceOpenFailed),
      ),
    );
  }

  TextStyle _sectionLabelStyle(MuhurColors colors) => TextStyle(
    color: colors.sectionLabel,
    fontSize: 11,
    fontWeight: FontWeight.bold,
    letterSpacing: 0.8,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = MuhurColors.of(context);
    final match = ServiceLinksService.instance.lookup(widget.brand);
    final officialUri = match != null
        ? Uri.parse(match.serviceUrl)
        : Uri.parse(
            'https://www.google.com/search?q='
            '${Uri.encodeQueryComponent('${widget.brand} yetkili servis')}',
          );
    final officialLabel = match != null
        ? l10n.authorizedServicePageLabel(match.brand)
        : l10n.authorizedServiceSearchLabel(widget.brand);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.serviceDirectoryTitle(widget.brand))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          children: [
            // Bölüm 1 (BİRİNCİL, her zaman açık) — markanın DOĞRULANMIŞ
            // resmî kanalları: destek hattı + WhatsApp + resmî yetkili
            // servis sayfası bağlantısı BİR ARADA.
            Text(
              l10n.serviceDirectoryOfficialSupportLabel,
              style: _sectionLabelStyle(colors),
            ),
            const SizedBox(height: 10),
            _OfficialSupportCard(
              colors: colors,
              brand: widget.brand,
              match: match,
              onLaunch: _launch,
            ),
            // Kalıbı olan markalarda (bkz. sınıf dokümanı) bölümün EN ÖNE
            // ÇIKAN eylemi: şehre göre resmî yetkili servis sorgusu. Kalıp
            // YOKSA hiçbir şey eklenmez — davranış değişmez, aşağıdaki genel
            // serviceUrl bağlantısı (bkz. _OfficialLinkRow) olduğu gibi kalır.
            if (match?.serviceFinderTemplate != null) ...[
              const SizedBox(height: 12),
              _ServiceFinderAction(
                colors: colors,
                brand: match!.brand,
                city: _selectedCity,
                onOpenFinder: () => _launch(
                  _serviceFinderUri(
                    match.serviceFinderTemplate!,
                    _selectedCity!,
                  ),
                ),
                onPickCity: _pickCity,
              ),
            ],
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.verified_outlined, size: 15, color: colors.brandInk),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l10n.serviceDirectoryVerifyHereLabel,
                    style: TextStyle(
                      color: colors.brandInk,
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _OfficialLinkRow(
              colors: colors,
              label: officialLabel,
              onTap: () => _launch(officialUri),
            ),
            const SizedBox(height: 20),
            // Bölüm 2 (İKİNCİL, varsayılan KAPALI) — arama motoru sonucu.
            // Başlıkta "yetkili" GEÇMEZ; kullanıcı bilerek açar (bkz. sınıf
            // dokümanındaki gerekçe).
            InkWell(
              key: const Key('serviceDirectoryNearbyToggle'),
              onTap: () => setState(() => _nearbyExpanded = !_nearbyExpanded),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.serviceDirectoryNearbyLabel,
                        style: _sectionLabelStyle(colors),
                      ),
                    ),
                    Icon(
                      _nearbyExpanded ? Icons.expand_less : Icons.expand_more,
                      color: colors.sectionLabel,
                    ),
                  ],
                ),
              ),
            ),
            if (!_nearbyExpanded)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  l10n.serviceDirectoryNearbyExpandHint,
                  style: TextStyle(color: colors.sectionLabel, fontSize: 12.5),
                ),
              )
            else ...[
              const SizedBox(height: 10),
              _CityPickerField(
                colors: colors,
                city: _displayCity,
                onTap: _pickCity,
              ),
              const SizedBox(height: 12),
              // ZORUNLU uyarı şeridi — bölüm açılınca sonuç listesinin/boş
              // durumun HER ZAMAN üstünde, koşulsuz.
              _WarningBanner(
                colors: colors,
                text: l10n.serviceDirectoryDisclaimerBanner,
              ),
              const SizedBox(height: 12),
              if (_selectedCity == null)
                Text(
                  l10n.serviceDirectoryEmptyCityPrompt,
                  style: TextStyle(color: colors.sectionLabel),
                )
              else if (_searching)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_searchError != null)
                _ErrorCard(
                  colors: colors,
                  message: _searchError!,
                  onRetry: _search,
                )
              else if (_result != null) ...[
                if (_result!.results.isEmpty)
                  Text(
                    l10n.serviceDirectoryNoResults,
                    style: TextStyle(color: colors.sectionLabel),
                  )
                else
                  for (final r in _result!.results)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _ResultCard(
                        colors: colors,
                        result: r,
                        onLaunch: _launch,
                      ),
                    ),
                if (_result!.attribution.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    _result!.attribution,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: colors.sectionLabel,
                    ),
                  ),
                ],
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// Bölüm 1 — markanın resmî destek hattı kartı. Telefon yoksa (eşleşme yok
/// ya da eşleşme var ama telefon boş) nötr bir bilgi metni gösterir.
class _OfficialSupportCard extends StatelessWidget {
  final MuhurColors colors;
  final String brand;
  final ServiceLinkEntry? match;
  final void Function(Uri uri) onLaunch;

  const _OfficialSupportCard({
    required this.colors,
    required this.brand,
    required this.match,
    required this.onLaunch,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final entry = match;
    final phone = entry?.phone ?? '';
    final hasWhatsapp =
        entry != null &&
        (entry.whatsapp ?? '').trim().isNotEmpty &&
        entry.whatsappVerified;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors.cardGradient,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.cardBorder),
        boxShadow: colors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.storefront_outlined, color: colors.sectionLabel),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  brand,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if (phone.trim().isEmpty) ...[
            const SizedBox(height: 8),
            Text(
              l10n.serviceDirectoryNoSupportLine,
              style: TextStyle(color: colors.sectionLabel),
            ),
          ] else ...[
            const SizedBox(height: 4),
            Text(phone, style: TextStyle(color: colors.sectionLabel)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('serviceDirectoryOfficialCallButton'),
                    onPressed: () => onLaunch(
                      Uri(
                        scheme: 'tel',
                        path: phone.replaceAll(RegExp(r'\s+'), ''),
                      ),
                    ),
                    icon: const Icon(Icons.call_outlined, size: 16),
                    label: Text(
                      l10n.serviceDirectoryCallButton,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                ),
                if (hasWhatsapp) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('serviceDirectoryOfficialWhatsappButton'),
                      onPressed: () => onLaunch(
                        Uri.parse(
                          'https://wa.me/'
                          '${entry.whatsapp!.replaceAll(RegExp(r'\s+'), '')}',
                        ),
                      ),
                      icon: const Icon(Icons.chat_bubble_outline, size: 16),
                      label: Text(
                        l10n.serviceDirectoryWhatsappButton,
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Bölüm 1'in EN ÖNE ÇIKAN eylemi — yalnız kayıtta `serviceFinderTemplate`
/// varsa gösterilir (bkz. sınıf dokümanındaki gerekçe: Google araması bir
/// dükkânın yetkili olup olmadığını bilmez, markanın kendi şehir bazlı
/// sorgu sayfası tek güvenilir kaynak).
///
/// [city] seçiliyse dolu (FilledButton — sayfadaki en vurgulu buton stili)
/// "`<Marka>` yetkili servisleri — `<Şehir>`" düğmesi [onOpenFinder]'ı tetikler.
/// [city] `null`sa yerine "Şehir seç" yönlendirmesi gösterilir ve
/// [onPickCity] MEVCUT şehir seçici alt sayfayı açar (bkz.
/// [_ServiceDirectoryScreenState._pickCity]) — burada seçilen şehir Bölüm
/// 2'nin "yakındaki servisler" aramasıyla da PAYLAŞILIR.
class _ServiceFinderAction extends StatelessWidget {
  final MuhurColors colors;
  final String brand;
  final String? city;
  final VoidCallback onOpenFinder;
  final VoidCallback onPickCity;

  const _ServiceFinderAction({
    required this.colors,
    required this.brand,
    required this.city,
    required this.onOpenFinder,
    required this.onPickCity,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final selectedCity = city;
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        key: Key(
          selectedCity == null
              ? 'serviceDirectoryFinderPickCityButton'
              : 'serviceDirectoryFinderButton',
        ),
        onPressed: selectedCity == null ? onPickCity : onOpenFinder,
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
          alignment: Alignment.center,
        ),
        icon: Icon(
          selectedCity == null ? Icons.location_city_outlined : Icons.verified,
          size: 18,
        ),
        label: Text(
          selectedCity == null
              ? l10n.serviceDirectoryFinderPickCityLabel
              : l10n.serviceDirectoryFinderActionLabel(brand, selectedCity),
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

/// Bölüm 2'nin başındaki şehir seçici alan — dokununca [_CityPickerSheet]
/// açılır. GPS/konum izni İSTEMEZ.
class _CityPickerField extends StatelessWidget {
  final MuhurColors colors;
  final String? city;
  final VoidCallback onTap;

  const _CityPickerField({
    required this.colors,
    required this.city,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return InkWell(
      key: const Key('serviceDirectoryCityField'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.cardBorder),
        ),
        child: Row(
          children: [
            Icon(Icons.location_city_outlined, color: colors.sectionLabel),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                city ?? l10n.serviceDirectoryCityFieldPlaceholder,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: city == null ? colors.sectionLabel : null,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Icon(Icons.expand_more, color: colors.sectionLabel),
          ],
        ),
      ),
    );
  }
}

/// [_CityPickerSheet]'in döndürdüğü seçim: il her zaman dolu, ilçe yalnız
/// İstanbul'da (ve kullanıcı bir ilçe seçtiyse) dolu.
class _PickedCity {
  final String province;
  final String? district;

  const _PickedCity(this.province, [this.district]);
}

/// 81 ili arama kutusuyla filtreleyen alt sayfa. İstanbul seçilince aynı
/// sayfa ikinci bir aşamaya geçer: 39 ilçe [istanbulDistricts]'teki yaka
/// bilgisine göre "Anadolu Yakası"/"Avrupa Yakası" başlıkları altında
/// gruplanır (bkz. kullanıcı şikâyeti: 81 illik düz listede İstanbul'un
/// büyüklüğü/ilçe çeşitliliği hiç yansımıyordu). Diğer 80 il için davranış
/// DEĞİŞMEDİ — seçilince doğrudan kapanır. İlçe belirtmeden yalnız
/// "İstanbul" ile devam etmek isteyenler için listenin başında bir seçenek
/// var — ilçe seçimi ZORUNLU değil.
class _CityPickerSheet extends StatefulWidget {
  const _CityPickerSheet();

  @override
  State<_CityPickerSheet> createState() => _CityPickerSheetState();
}

class _CityPickerSheetState extends State<_CityPickerSheet> {
  final _controller = TextEditingController();
  String _query = '';

  /// `null`: il listesi gösteriliyor. Doluysa (bugün yalnız `'İstanbul'`
  /// olabilir, bkz. [_selectProvince]) ilçe listesine geçilmiş demektir.
  String? _drilldownProvince;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// İl listesinden bir satıra dokunulunca çağrılır. İlçe verisi olan tek il
  /// bugün İstanbul — ileride başka bir il eklenirse burada
  /// `istanbulDistricts` yerine ile göre bir kaynak seçilmesi gerekir.
  void _selectProvince(String province) {
    if (province == 'İstanbul') {
      setState(() {
        _drilldownProvince = province;
        _controller.clear();
        _query = '';
      });
      return;
    }
    Navigator.of(context).pop(_PickedCity(province));
  }

  void _backToProvinces() {
    setState(() {
      _drilldownProvince = null;
      _controller.clear();
      _query = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = MuhurColors.of(context);
    final query = _query.trim().toLowerCase();
    final drilldown = _drilldownProvince;

    final filteredProvinces = query.isEmpty
        ? turkishProvinces
        : turkishProvinces
              .where((p) => p.toLowerCase().contains(query))
              .toList();

    final filteredDistricts = drilldown == null
        ? const <IstanbulDistrict>[]
        : (query.isEmpty
              ? istanbulDistricts
              : istanbulDistricts
                    .where((d) => d.name.toLowerCase().contains(query))
                    .toList());

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.75,
          // Material (Container'ın renkli BoxDecoration'ı DEĞİL) — ListTile
          // ripple'ı en yakın Material üzerine boyar; araya opak renkli bir
          // DecoratedBox girerse ripple görünmez olur (Flutter framework bu
          // deseni debug modda ASSERT ile yakalar).
          child: Material(
            color: colors.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: colors.cardBorder,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  if (drilldown == null)
                    Text(
                      l10n.serviceDirectoryCityPickerTitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    )
                  else
                    Row(
                      children: [
                        IconButton(
                          key: const Key('districtPickerBackButton'),
                          onPressed: _backToProvinces,
                          icon: const Icon(Icons.arrow_back),
                          tooltip: l10n.serviceDirectoryBackToCitiesTooltip,
                        ),
                        Expanded(
                          child: Text(
                            l10n.serviceDirectoryDistrictPickerTitle(drilldown),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        // Geri düğmesiyle simetrik boşluk — başlık gerçekten
                        // ortalı görünsün diye.
                        const SizedBox(width: 48),
                      ],
                    ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _controller,
                    decoration: InputDecoration(
                      hintText: drilldown == null
                          ? l10n.serviceDirectorySearchCityHint
                          : l10n.serviceDirectorySearchDistrictHint,
                      prefixIcon: const Icon(Icons.search_outlined),
                    ),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: drilldown == null
                        ? ListView.builder(
                            itemCount: filteredProvinces.length,
                            itemBuilder: (context, index) {
                              final city = filteredProvinces[index];
                              return ListTile(
                                key: Key('cityOption_$city'),
                                title: Text(city),
                                onTap: () => _selectProvince(city),
                              );
                            },
                          )
                        : _DistrictList(
                            province: drilldown,
                            districts: filteredDistricts,
                            l10n: l10n,
                            colors: colors,
                            onWholeCity: () => Navigator.of(
                              context,
                            ).pop(_PickedCity(drilldown)),
                            onDistrict: (name) => Navigator.of(
                              context,
                            ).pop(_PickedCity(drilldown, name)),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// İlçe listesi — üstte "ilçe belirtmeden devam et" seçeneği, ardından
/// [istanbulDistricts]'teki yakaya göre iki grup başlığı.
class _DistrictList extends StatelessWidget {
  final String province;
  final List<IstanbulDistrict> districts;
  final AppLocalizations l10n;
  final MuhurColors colors;
  final VoidCallback onWholeCity;
  final ValueChanged<String> onDistrict;

  const _DistrictList({
    required this.province,
    required this.districts,
    required this.l10n,
    required this.colors,
    required this.onWholeCity,
    required this.onDistrict,
  });

  @override
  Widget build(BuildContext context) {
    final anadolu = districts
        .where((d) => d.side == IstanbulSide.anadolu)
        .toList();
    final avrupa = districts
        .where((d) => d.side == IstanbulSide.avrupa)
        .toList();

    return ListView(
      children: [
        ListTile(
          key: const Key('districtOption_wholeCity'),
          leading: const Icon(Icons.location_city_outlined),
          title: Text(l10n.serviceDirectoryWholeCityOption(province)),
          onTap: onWholeCity,
        ),
        if (anadolu.isNotEmpty) ...[
          _DistrictSideHeader(
            label: l10n.serviceDirectorySideAnadolu,
            colors: colors,
          ),
          for (final d in anadolu)
            ListTile(
              key: Key('districtOption_${d.name}'),
              title: Text(d.name),
              onTap: () => onDistrict(d.name),
            ),
        ],
        if (avrupa.isNotEmpty) ...[
          _DistrictSideHeader(
            label: l10n.serviceDirectorySideAvrupa,
            colors: colors,
          ),
          for (final d in avrupa)
            ListTile(
              key: Key('districtOption_${d.name}'),
              title: Text(d.name),
              onTap: () => onDistrict(d.name),
            ),
        ],
        if (anadolu.isEmpty && avrupa.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              l10n.serviceDirectoryNoDistrictResults,
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.sectionLabel),
            ),
          ),
      ],
    );
  }
}

/// [_DistrictList]'teki "Anadolu Yakası"/"Avrupa Yakası" grup başlığı —
/// diğer bölüm etiketleriyle (ör. `_MaintenanceCard`'daki
/// `PERİYODİK BAKIM`) aynı görsel dil.
class _DistrictSideHeader extends StatelessWidget {
  final String label;
  final MuhurColors colors;

  const _DistrictSideHeader({required this.label, required this.colors});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Text(
        label,
        style: TextStyle(
          color: colors.sectionLabel,
          fontSize: 11,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

/// Sonuç listesinin/boş durumun HER ZAMAN üstünde duran zorunlu uyarı
/// şeridi — bu sonuçların Mühür tarafından doğrulanmadığını, yetkisiz
/// serviste onarımın garantiyi düşürebileceğini belirtir. Göz ardı
/// EDİLEMESİN diye ikon + kalın metin + iki kat kalın çerçeveyle vurgulanır
/// (bkz. kullanıcı şikâyeti: arama sonuçlarının "yetkili" sanılması).
class _WarningBanner extends StatelessWidget {
  final MuhurColors colors;
  final String text;

  const _WarningBanner({required this.colors, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('serviceDirectoryWarningBanner'),
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.warningBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.warningBorder, width: 1.5),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.warning_amber_rounded,
            size: 20,
            color: colors.warningText,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: colors.warningText,
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  final MuhurColors colors;
  final String message;
  final VoidCallback onRetry;

  const _ErrorCard({
    required this.colors,
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.warningBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.warningBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            message,
            style: TextStyle(
              color: colors.warningText,
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(onPressed: onRetry, child: Text(l10n.retryLabel)),
          ),
        ],
      ),
    );
  }
}

/// Bölüm 2'deki tek bir "yakındaki servis" sonucu.
class _ResultCard extends StatelessWidget {
  final MuhurColors colors;
  final NearbyServiceResult result;
  final void Function(Uri uri) onLaunch;

  const _ResultCard({
    required this.colors,
    required this.result,
    required this.onLaunch,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final phone = result.phone;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors.cardGradient,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.cardBorder),
        boxShadow: colors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            result.name,
            style: const TextStyle(fontWeight: FontWeight.bold),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            result.address,
            style: TextStyle(color: colors.sectionLabel, fontSize: 12.5),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              if (phone != null && phone.trim().isNotEmpty) ...[
                Expanded(
                  child: OutlinedButton.icon(
                    key: Key('resultCallButton_${result.name}'),
                    onPressed: () => onLaunch(
                      Uri(
                        scheme: 'tel',
                        path: phone.replaceAll(RegExp(r'\s+'), ''),
                      ),
                    ),
                    icon: const Icon(Icons.call_outlined, size: 16),
                    label: Text(
                      l10n.serviceDirectoryCallButton,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: OutlinedButton.icon(
                  key: Key('resultMapsButton_${result.name}'),
                  onPressed: () => onLaunch(Uri.parse(result.mapsUrl)),
                  icon: const Icon(Icons.map_outlined, size: 16),
                  label: Text(
                    l10n.serviceDirectoryOpenMapsButton,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Bölüm 3 — markanın resmî yetkili servis sayfasına (eşleşme yoksa Google
/// aramasına) bağlantı satırı.
class _OfficialLinkRow extends StatelessWidget {
  final MuhurColors colors;
  final String label;
  final VoidCallback onTap;

  const _OfficialLinkRow({
    required this.colors,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors.cardGradient,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.cardBorder),
        boxShadow: colors.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const Key('serviceDirectoryOfficialLinkRow'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(Icons.verified_outlined, color: colors.sectionLabel),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(Icons.open_in_new, size: 16, color: colors.sectionLabel),
            ],
          ),
        ),
      ),
    );
  }
}
