import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _themeModePrefKey = 'muhur_theme_mode';

/// Kullanıcının profil ekranından seçtiği tema tercihini (Sistem/Açık/Koyu)
/// cihazda kalıcı saklar ve uygulama genelinde canlı uygular.
///
/// [NotificationService]/[OnboardingService] ile aynı desen: gerçek
/// SharedPreferences çağrıları enjekte edilebilir fonksiyonların arkasına
/// sarılmıştır — testler platform kanalına dokunmadan mantığı doğrulayabilir.
///
/// [modeNotifier] BİLEREK statik: [MuhurApp] (main.dart) açılışta bunu
/// dinleyip `MaterialApp.themeMode`'u buna bağlar, [ProfileScreen]'deki
/// seçim aynı notifier'ı günceller — böylece aradaki widget ağacı
/// (HomeScreen, tab geçişleri) bir callback/parametre taşımak ZORUNDA
/// kalmaz. Testler arası sızıntıyı önlemek için her testin kendi
/// `setUp`'ında `ThemeService.modeNotifier.value = ThemeMode.system` ile
/// sıfırlanması beklenir (bkz. test/services/theme_service_test.dart).
class ThemeService {
  static final ValueNotifier<ThemeMode> modeNotifier = ValueNotifier(
    ThemeMode.system,
  );

  final Future<ThemeMode?> Function() _loadThemeMode;
  final Future<void> Function(ThemeMode mode) _persistThemeMode;

  ThemeService({
    Future<ThemeMode?> Function()? loadThemeMode,
    Future<void> Function(ThemeMode mode)? persistThemeMode,
  }) : _loadThemeMode = loadThemeMode ?? _defaultLoadThemeMode,
       _persistThemeMode = persistThemeMode ?? _defaultPersistThemeMode;

  static Future<ThemeMode?> _defaultLoadThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    return _decode(prefs.getString(_themeModePrefKey));
  }

  static Future<void> _defaultPersistThemeMode(ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themeModePrefKey, mode.name);
  }

  static ThemeMode? _decode(String? raw) {
    for (final mode in ThemeMode.values) {
      if (mode.name == raw) return mode;
    }
    return null;
  }

  /// Açılışta bir kez çağrılır (bkz. `_AppBootstrap` main.dart): kayıtlı
  /// tercihi okur ve [modeNotifier]'a yazar. Kayıt yoksa (ilk açılış)
  /// [ThemeMode.system]'de kalır.
  Future<void> loadAndApply() async {
    final saved = await _loadThemeMode();
    modeNotifier.value = saved ?? ThemeMode.system;
  }

  /// Kullanıcının profil ekranından yaptığı seçim: hem [modeNotifier]
  /// üzerinden anında uygular hem cihaza kaydeder.
  Future<void> setThemeMode(ThemeMode mode) async {
    modeNotifier.value = mode;
    await _persistThemeMode(mode);
  }
}
