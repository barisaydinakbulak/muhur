import 'package:shared_preferences/shared_preferences.dart';

const _onboardingSeenPrefKey = 'onboarding_seen';

/// Onboarding'in (3 sayfalık tanıtım) daha önce gösterilip gösterilmediğini
/// takip eder — uygulama ömrü boyunca yalnız bir kez, ilk açılışta gösterilir.
///
/// [NotificationService]'teki desenle aynı: gerçek SharedPreferences çağrıları
/// enjekte edilebilir fonksiyonların arkasına saklanır — testler platform
/// kanalına dokunmadan bayrak mantığını doğrulayabilir.
class OnboardingService {
  final Future<bool> Function() _hasSeenOnboarding;
  final Future<void> Function() _markSeen;

  OnboardingService({
    Future<bool> Function()? hasSeenOnboarding,
    Future<void> Function()? markSeen,
  }) : _hasSeenOnboarding = hasSeenOnboarding ?? _defaultHasSeenOnboarding,
       _markSeen = markSeen ?? _defaultMarkSeen;

  static Future<bool> _defaultHasSeenOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_onboardingSeenPrefKey) ?? false;
  }

  static Future<void> _defaultMarkSeen() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_onboardingSeenPrefKey, true);
  }

  Future<bool> hasSeenOnboarding() => _hasSeenOnboarding();

  Future<void> markSeen() => _markSeen();
}
