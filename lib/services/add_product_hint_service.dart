import 'package:shared_preferences/shared_preferences.dart';

const _addProductHintSeenPrefKey = 'add_product_hint_seen';

/// Ana ekrana ilk gelişte ürün ekleme (FAB) noktasını tanıtan "spotlight"
/// ipucunun daha önce gösterilip gösterilmediğini takip eder — uygulama
/// ömrü boyunca yalnız bir kez, ilk açılışta gösterilir.
///
/// [OnboardingService]'teki desenle aynı: gerçek SharedPreferences çağrıları
/// enjekte edilebilir fonksiyonların arkasına saklanır — testler platform
/// kanalına dokunmadan bayrak mantığını doğrulayabilir.
///
/// Varsayılan (enjekte edilmemiş) uygulama SharedPreferences çağrısı test
/// ortamında (platform kanalı kayıtlı değilken) hata fırlatırsa GÖRÜLMÜŞ
/// sayılır — spotlight beklenmedik yerde ekranı çökertmez; bu widget'ı
/// enjekte etmeyen mevcut `home_screen_*_test.dart` dosyaları etkilenmez
/// ([HomeWidgetSyncService] ile aynı savunmacı desen: "hatasını kendi
/// içinde yutar").
class AddProductHintService {
  final Future<bool> Function() _hasSeenHint;
  final Future<void> Function() _markSeen;

  AddProductHintService({
    Future<bool> Function()? hasSeenHint,
    Future<void> Function()? markSeen,
  }) : _hasSeenHint = hasSeenHint ?? _defaultHasSeenHint,
       _markSeen = markSeen ?? _defaultMarkSeen;

  static Future<bool> _defaultHasSeenHint() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_addProductHintSeenPrefKey) ?? false;
    } catch (_) {
      return true;
    }
  }

  static Future<void> _defaultMarkSeen() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_addProductHintSeenPrefKey, true);
    } catch (_) {
      // Yutulur — bkz. sınıf dokümantasyonu.
    }
  }

  Future<bool> hasSeenAddProductHint() => _hasSeenHint();

  Future<void> markSeen() => _markSeen();
}
