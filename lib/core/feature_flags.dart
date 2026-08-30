import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, visibleForTesting;

/// Uygulama genelinde tek yerden okunan özellik bayrakları.
class FeatureFlags {
  const FeatureFlags._();

  /// "Apple ile devam et / bağlan" düğmeleri (karşılama ekranı, profil).
  ///
  /// PLATFORM KURALI (App Store Guideline 4.8, 2026-08-27): üçüncü taraf
  /// giriş (Google) sunan iOS uygulaması Apple girişini de SUNMAK ZORUNDA —
  /// yoksa mağaza reddi. Bu yüzden bayrak iOS/macOS'ta AÇIK. Android'de
  /// KAPALI kalır (bilinçli): orada 4.8 şartı yok ve `signInWithProvider`
  /// akışı Android'de sahada hiç test edilmedi.
  ///
  /// `flutter test` ortamında `defaultTargetPlatform` her zaman `android`
  /// döner (FLUTTER_TEST) — testlerde varsayılan davranış KAPALI'dır; açık
  /// durumu sınayan testler [debugAppleSignInOverride] ya da
  /// `debugDefaultTargetPlatformOverride` kullanır.
  static bool get appleSignInEnabled =>
      debugAppleSignInOverride ??
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  /// YALNIZ TESTLER İÇİN: [appleSignInEnabled]'ı `null` olmayan bir değere
  /// zorlar (`null` = normal platform kuralı). Bir testin `tearDown`'ı bunu
  /// MUTLAKA `null`'a geri almalı — aksi hâlde sonraki testler yanlış
  /// bayrak durumuyla çalışır.
  @visibleForTesting
  static bool? debugAppleSignInOverride;

  /// Pro ödeme notunda hangi mağazadan bahsedileceği (App Store vs Google
  /// Play).
  ///
  /// MAĞAZA RET SEBEBİ: Apple, iOS'ta çalışırken rakip bir ödeme mağazasına
  /// ("Google Play üzerinden") atıf yapan metni reddediyor. Android'de
  /// gerçek tahsilat kanalı Google Play olduğundan o metin DEĞİŞMEDİ; iOS/
  /// macOS için ayrı bir metin (`...Ios` anahtarı) kullanılır.
  ///
  /// `flutter test` ortamında `defaultTargetPlatform` her zaman `android`
  /// döner (FLUTTER_TEST) — iOS yolunu sınayan testler
  /// [debugApplePlatformOverride] ya da `debugDefaultTargetPlatformOverride`
  /// kullanır.
  static bool get isApplePlatform =>
      debugApplePlatformOverride ??
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  /// YALNIZ TESTLER İÇİN — bkz. [debugAppleSignInOverride] deseni.
  @visibleForTesting
  static bool? debugApplePlatformOverride;
}
