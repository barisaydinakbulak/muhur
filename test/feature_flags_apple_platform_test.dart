import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/core/feature_flags.dart';

/// Apple ile Giriş bayrağının PLATFORM kuralını kilitler (App Store
/// Guideline 4.8, 2026-08-27): Google girişi sunan iOS uygulaması Apple
/// girişini de sunmak ZORUNDA → iOS/macOS'ta AÇIK; Android'de tarayıcı
/// akışı test edilmediği için KAPALI. Bu test kırılırsa ya mağaza reddi
/// riski (iOS'ta kapanmış) ya da test edilmemiş akışın Android'e sızması
/// (Android'de açılmış) var demektir.
void main() {
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    FeatureFlags.debugAppleSignInOverride = null;
  });

  test('iOS ve macOS: Apple girişi AÇIK (Guideline 4.8)', () {
    for (final p in [TargetPlatform.iOS, TargetPlatform.macOS]) {
      debugDefaultTargetPlatformOverride = p;
      expect(FeatureFlags.appleSignInEnabled, isTrue, reason: '$p');
    }
  });

  test('Android (ve diğerleri): Apple girişi KAPALI', () {
    for (final p in [
      TargetPlatform.android,
      TargetPlatform.windows,
      TargetPlatform.linux,
      TargetPlatform.fuchsia,
    ]) {
      debugDefaultTargetPlatformOverride = p;
      expect(FeatureFlags.appleSignInEnabled, isFalse, reason: '$p');
    }
  });

  test(
    'test override platform kuralını ezer (mevcut testler buna güvenir)',
    () {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      FeatureFlags.debugAppleSignInOverride = false;
      expect(FeatureFlags.appleSignInEnabled, isFalse);

      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      FeatureFlags.debugAppleSignInOverride = true;
      expect(FeatureFlags.appleSignInEnabled, isTrue);
    },
  );
}
