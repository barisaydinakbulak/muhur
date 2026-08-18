import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/services/revenuecat_service.dart';

/// RevenueCat Android public key'i 19 Ağu 2026'da bağlandı, ama Play service
/// account + abonelik ürünleri henüz tamamlanmadı. Bu testler, SDK gerçek
/// key'le başlatılsa bile **birim test ortamında** (platform kanalı yok)
/// hiçbir çağrının uygulamayı çökertmediğini ve Pro durumunun güvenli tarafa
/// — `false`'a — düştüğünü kilitler.
///
/// Gerçek satın alma/entitlement senaryoları platform kanalı gerektirir;
/// onlar ayrı, cihaz üstü entegrasyon testi olarak ele alınmalı.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('RevenueCatService (platform kanalı yok)', () {
    test('configure() hata fırlatmadan tamamlanır', () async {
      await expectLater(const RevenueCatService().configure(), completes);
    });

    test('checkIsPro() güvenli tarafa düşer (false)', () async {
      final result = await const RevenueCatService().checkIsPro();
      expect(result, isFalse);
    });

    test('checkIsPro() farklı entitlementId ile de false döner', () async {
      final result = await const RevenueCatService().checkIsPro(
        entitlementId: 'premium',
      );
      expect(result, isFalse);
    });

    test('configure() sonra checkIsPro() hâlâ false', () async {
      const service = RevenueCatService();
      await service.configure();
      final result = await service.checkIsPro();
      expect(result, isFalse);
    });
  });
}
