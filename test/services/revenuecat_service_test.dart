import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/services/revenuecat_service.dart';

/// RevenueCat Android key'i şimdilik boş (bkz. `revenuecat_service.dart`
/// dosya başı yorumu) — bu testler yalnız "key boşken uygulama bugünkü gibi
/// davranmaya devam eder" garantisini kilitler. Key doldurulunca (gerçek
/// `Purchases.configure`/`getCustomerInfo` çağrılmaya başlayınca) platform
/// kanalı gerektiren senaryolar ayrı, entegrasyon seviyesinde ele alınmalı.
void main() {
  group('RevenueCatService (key boş)', () {
    test('configure() hata fırlatmadan tamamlanır', () async {
      await expectLater(const RevenueCatService().configure(), completes);
    });

    test('checkIsPro() her zaman false döner', () async {
      final result = await const RevenueCatService().checkIsPro();
      expect(result, isFalse);
    });

    test('checkIsPro() farklı entitlementId ile de false döner', () async {
      final result = await const RevenueCatService().checkIsPro(
        entitlementId: 'premium',
      );
      expect(result, isFalse);
    });

    test(
      'configure() sonra checkIsPro() hâlâ false (SDK hiç dokunulmadı)',
      () async {
        final service = const RevenueCatService();
        await service.configure();
        final result = await service.checkIsPro();
        expect(result, isFalse);
      },
    );
  });
}
