// [ReviewService] sarmalayıcı testleri (mimar kararı, 2026-08-24).
// KRİTİK: bu testler gerçek `in_app_review` platform kanalını MOCKLAMAZ —
// `flutter test` ortamında kanal kayıtlı olmadığından InAppReview çağrıları
// MissingPluginException fırlatır. Amaç tam olarak bu: [ReviewService]'in
// her yolda SESSİZCE (çökmeden) devam ettiğini kanıtlamak.

import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/data/review_prompt_prefs.dart';
import 'package:muhur/services/review_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('değer-anı damgalayıcılar', () {
    test('recordMaintenanceDone değer-anı damgasını basar', () async {
      expect(await ReviewPromptPrefs.getValueMoment(), isFalse);
      await ReviewService.recordMaintenanceDone();
      expect(await ReviewPromptPrefs.getValueMoment(), isTrue);
    });

    test('recordPetitionGenerated değer-anı damgasını basar', () async {
      await ReviewService.recordPetitionGenerated();
      expect(await ReviewPromptPrefs.getValueMoment(), isTrue);
    });

    test('recordCardShared değer-anı damgasını basar', () async {
      await ReviewService.recordCardShared();
      expect(await ReviewPromptPrefs.getValueMoment(), isTrue);
    });
  });

  group('recordProductsSaved — sayaç→damga geçişi', () {
    test('2. üründe damga YOK', () async {
      await ReviewService.recordProductsSaved(1);
      await ReviewService.recordProductsSaved(1);
      expect(await ReviewPromptPrefs.getProductSaveCount(), 2);
      expect(await ReviewPromptPrefs.getValueMoment(), isFalse);
    });

    test('3. üründe damga VAR', () async {
      await ReviewService.recordProductsSaved(1);
      await ReviewService.recordProductsSaved(1);
      await ReviewService.recordProductsSaved(1);
      expect(await ReviewPromptPrefs.getProductSaveCount(), 3);
      expect(await ReviewPromptPrefs.getValueMoment(), isTrue);
    });

    test(
      'toplu tarama +savedCount ile tek çağrıda 3\'e ulaşınca damga VAR',
      () async {
        await ReviewService.recordProductsSaved(3);
        expect(await ReviewPromptPrefs.getProductSaveCount(), 3);
        expect(await ReviewPromptPrefs.getValueMoment(), isTrue);
      },
    );

    test('0 veya negatif sayı no-op', () async {
      await ReviewService.recordProductsSaved(0);
      expect(await ReviewPromptPrefs.getProductSaveCount(), 0);
    });
  });

  group('platform hatalarına dayanıklılık (çökme YOK)', () {
    test(
      'maybeRequestReview uygunken bile platform kanalı yokken '
      'çökmez ve lastAsked yine de yazılır (hata döngüsü koruması)',
      () async {
        await ReviewPromptPrefs.markValueMoment();
        for (var i = 0; i < 4; i++) {
          await ReviewPromptPrefs.incrementLaunchCount();
        }
        expect(await ReviewPromptPrefs.getLastAsked(), isNull);

        await expectLater(
          ReviewService.maybeRequestReview(now: DateTime(2026, 8, 24)),
          completes,
        );

        // Play kotayı sessizce bastırsa/kanal yoksa bile 90 gün susmalıyız.
        expect(await ReviewPromptPrefs.getLastAsked(), DateTime(2026, 8, 24));
      },
    );

    test(
      'maybeRequestReview uygunsuzken hiçbir şey yazmadan sessizce döner',
      () async {
        // launchCount=0, valueMoment=false → uygun değil.
        await expectLater(ReviewService.maybeRequestReview(), completes);
        expect(await ReviewPromptPrefs.getLastAsked(), isNull);
      },
    );

    test('openStoreListing platform kanalı yokken çökmez', () async {
      await expectLater(ReviewService.openStoreListing(), completes);
    });

    test(
      'recordLaunch, recordMaintenanceDone, recordPetitionGenerated, '
      'recordCardShared, recordProductsSaved sırayla çökmeden tamamlanır',
      () async {
        await expectLater(ReviewService.recordLaunch(), completes);
        await expectLater(ReviewService.recordMaintenanceDone(), completes);
        await expectLater(ReviewService.recordPetitionGenerated(), completes);
        await expectLater(ReviewService.recordCardShared(), completes);
        await expectLater(ReviewService.recordProductsSaved(1), completes);
      },
    );
  });
}
