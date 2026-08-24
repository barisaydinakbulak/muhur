import 'package:flutter/foundation.dart';
import 'package:in_app_review/in_app_review.dart';

import '../data/review_prompt_prefs.dart';

/// UYGULAMA İÇİ DEĞERLENDİRME sarmalayıcısı (Play in-app review API).
///
/// GİZLİLİK: bu API hiçbir kişisel veri TOPLAMAZ — yalnız Play'in kendi
/// değerlendirme diyaloğunu tetikler; puanı/yorumu Play tarafı yönetir.
/// Cihazda-veri ilkesi bozulmaz. Koşul sağlanmazsa (Play yok, kota dolu,
/// desteklenmeyen platform, SharedPreferences hatası) SESSİZCE no-op olur —
/// çökme YOK.
///
/// KARAR mantığı [shouldRequestReview]'da (saf, testli); bu sınıf yalnız
/// prefs okur/yazar, kararı uygular ve platform çağrısını sarar. DÖRT değer
/// anı (bakım tamamlandı / THH dilekçesi üretildi / kart paylaşıldı / 3.
/// ürün kasaya girdi) TEK bir kalıcı damgayı besler — hiçbiri diyaloğu
/// doğrudan tetiklemez, yalnız [maybeRequestReview] tetikler ve o da yalnız
/// Kasa ekranının soğuk açılışından çağrılır (bkz. çağıranlar).
class ReviewService {
  ReviewService._();

  static InAppReview get _api => InAppReview.instance;

  /// Uygulama açılışında bir kez — "ilk açılışta asla" kuralının sayacı.
  static Future<void> recordLaunch() async {
    try {
      await ReviewPromptPrefs.incrementLaunchCount();
    } catch (e) {
      debugPrint('review: açılış sayacı yazılamadı: $e');
    }
  }

  /// Bakım "yaptırdım" işareti başarıyla kaydedilince — değer-anı damgası.
  static Future<void> recordMaintenanceDone() =>
      _stampValueMoment('bakım tamamlandı');

  /// THH dilekçesi başarıyla üretilince — değer-anı damgası. DİKKAT: bu
  /// çağrı [maybeRequestReview]'ı TETİKLEMEZ; kullanıcı arızalı ürün
  /// stresindeyken diyalog açılmaz, yalnız damga bırakılır.
  static Future<void> recordPetitionGenerated() =>
      _stampValueMoment('THH dilekçesi üretildi');

  /// Doğrulama Kartı paylaşımı başarıyla tamamlanınca — değer-anı damgası.
  static Future<void> recordCardShared() =>
      _stampValueMoment('doğrulama kartı paylaşıldı');

  static Future<void> _stampValueMoment(String source) async {
    try {
      await ReviewPromptPrefs.markValueMoment();
    } catch (e) {
      debugPrint('review: değer-anı damgası yazılamadı ($source): $e');
    }
  }

  /// [count] kadar ürün kasaya eklendi (tekil kayıtta 1, toplu taramada
  /// kaydedilen adet). Toplam sayaç 3'e ulaşınca değer-anı damgası basılır;
  /// bir kez basıldıktan sonra tekrar kontrol edilmez, damga kalıcıdır.
  static Future<void> recordProductsSaved(int count) async {
    if (count <= 0) return;
    try {
      final total = await ReviewPromptPrefs.incrementProductSaveCount(count);
      if (total >= 3) {
        await ReviewPromptPrefs.markValueMoment();
      }
    } catch (e) {
      debugPrint('review: ürün sayacı/damgası yazılamadı: $e');
    }
  }

  /// Uygun ANDA değerlendirme diyaloğunu iste. Uygunluk sağlanmıyorsa
  /// hiçbir platform çağrısı YAPILMAZ (test/CI'da da sessiz). `now` testte
  /// enjekte edilebilsin diye parametreli.
  static Future<void> maybeRequestReview({DateTime? now}) async {
    final at = now ?? DateTime.now();
    try {
      final eligible = shouldRequestReview(
        launchCount: await ReviewPromptPrefs.getLaunchCount(),
        valueMoment: await ReviewPromptPrefs.getValueMoment(),
        lastAsked: await ReviewPromptPrefs.getLastAsked(),
        now: at,
      );
      if (!eligible) return;
      // Kotayı BİZ de sayalım: Play diyaloğu bastırsa bile 90 gün susalım.
      await ReviewPromptPrefs.markAsked(at);
      if (!await _api.isAvailable()) return;
      await _api.requestReview();
    } catch (e) {
      debugPrint('review: istek başarısız (yok sayıldı): $e');
    }
  }

  /// Ayarlar'daki MANUEL "uygulamayı değerlendir" — her zaman Play mağaza
  /// sayfasını açar (uygunluk şartı yok).
  ///
  /// DİKKAT (iOS/macOS): `in_app_review` bu platformlarda `appStoreId`
  /// parametresini ZORUNLU kılar — verilmezse ArgumentError fırlatır (aşağıda
  /// yutulur, sonuç sessiz no-op). Mühür şu an yalnız Android'de yayında;
  /// iOS henüz Apple Developer onayı bekliyor, App Store'da hiç
  /// listelenmedi — gerçek bir ID yok, uydurulamaz. Bu yüzden çağıran taraf
  /// (`profile_screen.dart`, "Uygulamayı değerlendir" satırı) bu fonksiyonu
  /// yalnız Android'de gösteriyor. iOS App Store ID atanınca (submission
  /// sonrası `ios/Runner.xcodeproj`'dan/App Store Connect'ten) burası
  /// `openStoreListing(appStoreId: '...')` olarak güncellenmeli ve
  /// profile_screen.dart'taki platform şartı kaldırılmalı.
  static Future<void> openStoreListing() async {
    try {
      await _api.openStoreListing();
    } catch (e) {
      debugPrint('review: mağaza sayfası açılamadı: $e');
    }
  }
}
