import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/services/revenuecat_service.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

/// RevenueCat panel tarafı bağlı (19 Ağu 2026), ama bu testler **birim test
/// ortamında** (platform kanalı yok, `purchases_flutter`'ın native tarafı
/// çalışmıyor) çalışır. İki grup:
///
/// 1. Kanal hiç mock'lanmadığında (`MissingPluginException`) — hiçbir
///    çağrının uygulamayı çökertmediğini, Pro durumunun güvenli tarafa
///    (`false`/boş) düştüğünü kilitler.
/// 2. `purchasePackage` için kanal mock'lanarak iptal/hata yollarının
///    doğru ayrıştığını doğrular (iptal → sessiz `false`, diğer hatalar →
///    fırlatılır — ekran katmanı bunu yakalayıp hata SnackBar'ı gösterir).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('purchases_flutter');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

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

    test('entitlementId sabiti "Mühür Pro"', () {
      expect(RevenueCatService.entitlementId, 'Mühür Pro');
    });

    test('getOfferings() platform kanalı yokken boş döner, çökertmez', () async {
      final offerings = await const RevenueCatService().getOfferings();
      expect(offerings.isEmpty, isTrue);
      expect(offerings.monthly, isNull);
      expect(offerings.annual, isNull);
    });

    test(
      'restorePurchases() platform kanalı yokken false döner, çökertmez',
      () async {
        final result = await const RevenueCatService().restorePurchases();
        expect(result, isFalse);
      },
    );

    test(
      'purchasePackage() platform kanalı yokken false döner, çökertmez',
      () async {
        final result = await const RevenueCatService().purchasePackage(
          _fakePackage(),
        );
        expect(result, isFalse);
      },
    );
  });

  group('RevenueCatService.purchasePackage (mock kanal)', () {
    test(
      'purchaseCancelledError (kod 1) sessizce false döner, fırlatmaz',
      () async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              throw PlatformException(code: '1', message: 'cancelled');
            });

        final result = await const RevenueCatService().purchasePackage(
          _fakePackage(),
        );
        expect(result, isFalse);
      },
    );

    test(
      'diğer PlatformException (ör. storeProblemError) fırlatılır — ekran '
      'katmanı yakalayıp hata SnackBar\'ı gösterebilsin diye',
      () async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              throw PlatformException(code: '2', message: 'store problem');
            });

        await expectLater(
          const RevenueCatService().purchasePackage(_fakePackage()),
          throwsA(isA<PlatformException>()),
        );
      },
    );

    test('başarılı satın almada aktif entitlement true döner', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method != 'purchasePackage') return null;
            return {
              'customerInfo': _customerInfoJson(proActive: true),
              'transaction': _storeTransactionJson(),
            };
          });

      final result = await const RevenueCatService().purchasePackage(
        _fakePackage(),
      );
      expect(result, isTrue);
    });

    test(
      'satın alma sonrası entitlement aktif DEĞİLSE false döner',
      () async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              if (call.method != 'purchasePackage') return null;
              return {
                'customerInfo': _customerInfoJson(proActive: false),
                'transaction': _storeTransactionJson(),
              };
            });

        final result = await const RevenueCatService().purchasePackage(
          _fakePackage(),
        );
        expect(result, isFalse);
      },
    );
  });
}

Package _fakePackage() {
  const offeringContext = PresentedOfferingContext('default', null, null);
  const storeProduct = StoreProduct(
    'muhur_pro:monthly',
    'Mühür Pro aylık',
    'Mühür Pro',
    19.99,
    '₺19,99',
    'TRY',
    presentedOfferingContext: offeringContext,
  );
  return const Package(
    r'$rc_monthly',
    PackageType.monthly,
    storeProduct,
    offeringContext,
  );
}

Map<String, dynamic> _customerInfoJson({required bool proActive}) {
  final Map<String, dynamic> entitlement = {
    'identifier': 'Mühür Pro',
    'isActive': true,
    'willRenew': true,
    'periodType': 'NORMAL',
    'latestPurchaseDate': '2026-08-19T00:00:00Z',
    'originalPurchaseDate': '2026-08-19T00:00:00Z',
    'expirationDate': null,
    'store': 'PLAY_STORE',
    'productIdentifier': 'muhur_pro:monthly',
    'productPlanIdentifier': null,
    'isSandbox': false,
    'unsubscribeDetectedAt': null,
    'billingIssueDetectedAt': null,
    'ownershipType': 'PURCHASED',
    'verification': 'NOT_REQUESTED',
  };
  final Map<String, dynamic> all = proActive
      ? {'Mühür Pro': entitlement}
      : <String, dynamic>{};
  return {
    'entitlements': {
      'all': all,
      // `active`, RevenueCat sunucusunun aktif saydığı entitlement'lar —
      // [RevenueCatService.purchasePackage] tam olarak burayı okur.
      'active': all,
      'verification': 'NOT_REQUESTED',
    },
    'activeSubscriptions': <String>[],
    'allPurchasedProductIdentifiers': <String>[],
    'nonSubscriptionTransactions': <dynamic>[],
    'latestExpirationDate': null,
    'requestDate': '2026-08-19T00:00:00Z',
    'firstSeen': '2026-08-19T00:00:00Z',
    'originalAppUserId': 'u1',
    'originalApplicationVersion': null,
    'originalPurchaseDate': null,
    'managementURL': null,
    'allExpirationDates': <String, dynamic>{},
    'allPurchaseDates': <String, dynamic>{},
  };
}

Map<String, dynamic> _storeTransactionJson() => {
  'transactionIdentifier': 't1',
  'productIdentifier': 'muhur_pro:monthly',
  'purchaseDate': '2026-08-19T00:00:00Z',
};
