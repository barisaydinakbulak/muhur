// UYGULAMA İÇİ DEĞERLENDİRME uygunluk kararı — SAF fonksiyon testi
// (mimar kararı, 2026-08-24). "Doğru an": değer anı + N açılış + 90 gün
// aralık. Sayaç/damga depo testleri de burada (SharedPreferences mock).

import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/data/review_prompt_prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final now = DateTime(2026, 8, 24);

  group('shouldRequestReview', () {
    test('değer anı yoksa ASLA', () {
      expect(
        shouldRequestReview(
          launchCount: 99,
          valueMoment: false,
          lastAsked: null,
          now: now,
        ),
        isFalse,
      );
    });

    test('minLaunches tam altında (3) ASLA', () {
      expect(
        shouldRequestReview(
          launchCount: 3,
          valueMoment: true,
          lastAsked: null,
          now: now,
        ),
        isFalse,
      );
    });

    test(
      'minLaunches tam sınırında (4) + değer anı + hiç sorulmamış → uygun',
      () {
        expect(
          shouldRequestReview(
            launchCount: 4,
            valueMoment: true,
            lastAsked: null,
            now: now,
          ),
          isTrue,
        );
      },
    );

    test(
      'lastAsked null iken (hiç sorulmamış) yalnız açılış+değer anı yeter',
      () {
        expect(
          shouldRequestReview(
            launchCount: 10,
            valueMoment: true,
            lastAsked: null,
            now: now,
          ),
          isTrue,
        );
      },
    );

    test('tam 90. gün sınırında (dahil) tekrar uygun', () {
      expect(
        shouldRequestReview(
          launchCount: 50,
          valueMoment: true,
          lastAsked: now.subtract(const Duration(days: 90)),
          now: now,
        ),
        isTrue,
      );
    });

    test('89. günde (90 dolmadan) tekrar ASLA', () {
      expect(
        shouldRequestReview(
          launchCount: 50,
          valueMoment: true,
          lastAsked: now.subtract(const Duration(days: 89)),
          now: now,
        ),
        isFalse,
      );
    });

    test('91. günde tekrar uygun', () {
      expect(
        shouldRequestReview(
          launchCount: 50,
          valueMoment: true,
          lastAsked: now.subtract(const Duration(days: 91)),
          now: now,
        ),
        isTrue,
      );
    });
  });

  group('ReviewPromptPrefs', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('açılış sayacı sıfırdan başlar ve her çağrıda bir artar', () async {
      expect(await ReviewPromptPrefs.getLaunchCount(), 0);
      await ReviewPromptPrefs.incrementLaunchCount();
      await ReviewPromptPrefs.incrementLaunchCount();
      expect(await ReviewPromptPrefs.getLaunchCount(), 2);
    });

    test('değer-anı damgası varsayılan false, markValueMoment sonrası true '
        've kalıcı (idempotent)', () async {
      expect(await ReviewPromptPrefs.getValueMoment(), isFalse);
      await ReviewPromptPrefs.markValueMoment();
      expect(await ReviewPromptPrefs.getValueMoment(), isTrue);
      await ReviewPromptPrefs.markValueMoment();
      expect(await ReviewPromptPrefs.getValueMoment(), isTrue);
    });

    test('ürün sayacı 2. üründe damga YOK, 3. üründe damga VAR', () async {
      final afterFirst = await ReviewPromptPrefs.incrementProductSaveCount(1);
      expect(afterFirst, 1);
      expect(afterFirst >= 3, isFalse);

      final afterSecond = await ReviewPromptPrefs.incrementProductSaveCount(1);
      expect(afterSecond, 2);
      expect(afterSecond >= 3, isFalse);

      final afterThird = await ReviewPromptPrefs.incrementProductSaveCount(1);
      expect(afterThird, 3);
      expect(afterThird >= 3, isTrue);
    });

    test('lastAsked yazılıp okunabilir (milisaniye hassasiyeti)', () async {
      expect(await ReviewPromptPrefs.getLastAsked(), isNull);
      await ReviewPromptPrefs.markAsked(now);
      expect(await ReviewPromptPrefs.getLastAsked(), now);
    });
  });
}
