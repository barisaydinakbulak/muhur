import 'package:shared_preferences/shared_preferences.dart';

/// UYGULAMA İÇİ DEĞERLENDİRME uygunluk kararı — SAF fonksiyon (mimar kararı,
/// 2026-08-24). "Doğru an" kritik: yanlış an kullanıcıyı kızdırır.
///
/// KURALLAR (bilinçli — hepsi tek yerde, testle kilitli):
///  - **Değer anı ŞART.** Bakım "yaptırdım" işareti, THH dilekçesi üretimi,
///    Doğrulama Kartı paylaşımı ya da 3. ürünün kasaya girmesi — bunlardan
///    biri gerçekleşmeden değerlendirme istemek anlamsız.
///  - **İlk açılışta ASLA.** En az [minLaunches] kez açılış gerekir.
///  - **Üst üste ASLA.** Bir kez sorulduysa [minInterval] (90+ gün) geçmeden
///    tekrar sorulmaz. Play kendi kotasını da uygular; bu bizim ek disiplinimiz.
bool shouldRequestReview({
  required int launchCount,
  required bool valueMoment,
  required DateTime? lastAsked,
  required DateTime now,
  int minLaunches = 4,
  Duration minInterval = const Duration(days: 90),
}) {
  if (!valueMoment) return false;
  if (launchCount < minLaunches) return false;
  if (lastAsked != null && now.difference(lastAsked) < minInterval) {
    return false;
  }
  return true;
}

/// Uygunluk sayaç/damgalarının cihazda-kalıcı deposu. `onboarding_service.dart`
/// deseniyle aynı: SharedPreferences'a doğrudan, kendi anahtarlarıyla yazar.
/// GİZLİLİK: yalnız yerel sayaç/zaman damgası — hiçbir yere gönderilmez.
class ReviewPromptPrefs {
  ReviewPromptPrefs._();

  static const String launchCountKey = 'review_launch_count';
  static const String valueMomentKey = 'review_value_moment';
  static const String lastAskedKey = 'review_last_asked_ms';
  static const String productSaveCountKey = 'review_product_save_count';

  /// Uygulama açılışında bir kez artırılır (bkz. `main.dart`).
  static Future<void> incrementLaunchCount() async {
    final prefs = await SharedPreferences.getInstance();
    final current = prefs.getInt(launchCountKey) ?? 0;
    await prefs.setInt(launchCountKey, current + 1);
  }

  static Future<int> getLaunchCount() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(launchCountKey) ?? 0;
  }

  /// Dört değer anından biri gerçekleşince kalıcı damga. İdempotent — bir
  /// daha yazmaya gerek yok, tekrar çağrılması zararsız.
  static Future<void> markValueMoment() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(valueMomentKey, true);
  }

  static Future<bool> getValueMoment() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(valueMomentKey) ?? false;
  }

  static Future<void> markAsked(DateTime now) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(lastAskedKey, now.millisecondsSinceEpoch);
  }

  static Future<DateTime?> getLastAsked() async {
    final prefs = await SharedPreferences.getInstance();
    final ms = prefs.getInt(lastAskedKey);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  /// Kasaya kaydedilen ürün sayısını [by] kadar artırır ve yeni toplamı
  /// döndürür (tekil kayıtta 1, toplu taramada kaydedilen adet kadar).
  static Future<int> incrementProductSaveCount(int by) async {
    final prefs = await SharedPreferences.getInstance();
    final total = (prefs.getInt(productSaveCountKey) ?? 0) + by;
    await prefs.setInt(productSaveCountKey, total);
    return total;
  }

  static Future<int> getProductSaveCount() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(productSaveCountKey) ?? 0;
  }
}
