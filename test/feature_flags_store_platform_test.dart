import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/core/feature_flags.dart';

/// `FeatureFlags.isApplePlatform` PLATFORM kuralını kilitler: Pro ödeme
/// notu ve "Yönet" butonu iOS'ta Google Play'e atıf YAPMAMALI/Play
/// adresini AÇMAMALI — Apple, kendi platformunda rakip bir ödeme
/// mağazasına atıf yapan/yönlendiren uygulamayı reddedebilir. Bu test
/// kırılırsa ya iOS'ta yine Play metni/adresi kullanılır (mağaza reddi
/// riski) ya da Android'de yanlışlıkla App Store'a geçilir (gerçek
/// tahsilat kanalı hâlâ Play).
void main() {
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    FeatureFlags.debugApplePlatformOverride = null;
  });

  test('iOS ve macOS: Apple mağaza metni/adresi AÇIK', () {
    for (final p in [TargetPlatform.iOS, TargetPlatform.macOS]) {
      debugDefaultTargetPlatformOverride = p;
      expect(FeatureFlags.isApplePlatform, isTrue, reason: '$p');
    }
  });

  test(
    'Android (ve diğerleri): Apple mağaza metni/adresi KAPALI (Play kalır)',
    () {
      for (final p in [
        TargetPlatform.android,
        TargetPlatform.windows,
        TargetPlatform.linux,
        TargetPlatform.fuchsia,
      ]) {
        debugDefaultTargetPlatformOverride = p;
        expect(FeatureFlags.isApplePlatform, isFalse, reason: '$p');
      }
    },
  );

  test('test override platform kuralını ezer', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    FeatureFlags.debugApplePlatformOverride = false;
    expect(FeatureFlags.isApplePlatform, isFalse);

    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    FeatureFlags.debugApplePlatformOverride = true;
    expect(FeatureFlags.isApplePlatform, isTrue);
  });
}
