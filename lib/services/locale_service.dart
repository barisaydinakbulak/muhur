import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _localePrefKey = 'muhur_locale';

/// Kullanıcının profil ekranından seçtiği dil tercihini (Cihaz dili /
/// Türkçe / English) cihazda kalıcı saklar ve uygulama genelinde canlı
/// uygular.
///
/// [ThemeService] ile BİREBİR aynı desen: gerçek SharedPreferences çağrıları
/// enjekte edilebilir fonksiyonların arkasına sarılmıştır — testler platform
/// kanalına dokunmadan mantığı doğrulayabilir.
///
/// [localeNotifier] değeri `null` ise "cihaz dili" demektir: [MuhurApp]
/// `MaterialApp.locale`'i `null` bırakır ve karar
/// `localeListResolutionCallback` -> `resolveAppLocale` (bkz.
/// `utils/locale_resolver.dart`) tarafından cihaz dil listesine göre verilir.
/// Notifier'ın [ThemeService.modeNotifier] gibi statik olmasının gerekçesi de
/// aynı: profildeki seçim, aradaki widget ağacına (HomeScreen, tab geçişleri)
/// hiçbir callback/parametre taşımadan [MuhurApp]'e ulaşsın diye. Testler
/// arası sızıntıyı önlemek için her testin `setUp`'ında
/// `LocaleService.localeNotifier.value = null` ile sıfırlanması beklenir
/// (bkz. test/services/locale_service_test.dart).
class LocaleService {
  /// Uygulamanın elle seçilebilen dilleri. `supportedLocales` ile aynı küme
  /// olmalı; kayıtta bunun dışında bir kod bulunursa (ör. eski sürümden kalma)
  /// cihaz diline düşülür.
  static const Set<String> supportedLanguageCodes = {'tr', 'en'};

  static final ValueNotifier<Locale?> localeNotifier = ValueNotifier(null);

  final Future<String?> Function() _loadLanguageCode;
  final Future<void> Function(String? languageCode) _persistLanguageCode;

  LocaleService({
    Future<String?> Function()? loadLanguageCode,
    Future<void> Function(String? languageCode)? persistLanguageCode,
  }) : _loadLanguageCode = loadLanguageCode ?? _defaultLoadLanguageCode,
       _persistLanguageCode =
           persistLanguageCode ?? _defaultPersistLanguageCode;

  static Future<String?> _defaultLoadLanguageCode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_localePrefKey);
  }

  /// `null` (cihaz dili) seçildiğinde anahtar SİLİNİR — boş string yazmak,
  /// sonraki okumada "geçersiz kod" ile aynı yere düşse de niyeti
  /// gizlerdi; kaydın yokluğu "tercih belirtilmedi"nin doğru karşılığı.
  static Future<void> _defaultPersistLanguageCode(String? languageCode) async {
    final prefs = await SharedPreferences.getInstance();
    if (languageCode == null) {
      await prefs.remove(_localePrefKey);
    } else {
      await prefs.setString(_localePrefKey, languageCode);
    }
  }

  static Locale? _decode(String? raw) {
    if (raw == null || !supportedLanguageCodes.contains(raw)) return null;
    return Locale(raw);
  }

  /// Açılışta bir kez çağrılır (bkz. `_AppBootstrap` main.dart): kayıtlı
  /// tercihi okur ve [localeNotifier]'a yazar. Kayıt yoksa (ilk açılış) ya da
  /// kayıt desteklenmeyen bir dil kodu içeriyorsa `null`'da (cihaz dili)
  /// kalır.
  Future<void> loadAndApply() async {
    localeNotifier.value = _decode(await _loadLanguageCode());
  }

  /// Kullanıcının profil ekranından yaptığı seçim: hem [localeNotifier]
  /// üzerinden anında uygular hem cihaza kaydeder. `null` = cihaz dili.
  Future<void> setLocale(Locale? locale) async {
    localeNotifier.value = locale;
    await _persistLanguageCode(locale?.languageCode);
  }
}
