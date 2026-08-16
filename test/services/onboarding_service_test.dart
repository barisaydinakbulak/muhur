import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/services/onboarding_service.dart';

void main() {
  group('OnboardingService', () {
    test('varsayılan olarak (hiç işaretlenmemiş) görülmemiş sayılır', () async {
      final service = OnboardingService(
        hasSeenOnboarding: () async => false,
        markSeen: () async {},
      );

      expect(await service.hasSeenOnboarding(), isFalse);
    });

    test('markSeen çağrıldıktan sonra bir daha görülmemiş sayılmaz', () async {
      var seen = false;
      final service = OnboardingService(
        hasSeenOnboarding: () async => seen,
        markSeen: () async => seen = true,
      );

      expect(await service.hasSeenOnboarding(), isFalse);
      await service.markSeen();
      expect(await service.hasSeenOnboarding(), isTrue);
    });
  });
}
