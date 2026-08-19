import 'package:firebase_auth/firebase_auth.dart' show AuthCredential;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/data/product_repository.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/pro_screen.dart';
import 'package:muhur/screens/profile_screen.dart' show playSubscriptionsUri;
import 'package:muhur/services/auth_service.dart';
import 'package:muhur/services/plan_service.dart';
import 'package:muhur/services/revenuecat_service.dart';
import 'package:muhur/theme/app_theme.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

/// Gerçek RevenueCat platform kanalı olmadan satın alma/geri yükleme
/// akışlarını sınamak için — [RevenueCatService] kapalı (final) bir sınıf
/// DEĞİL, aynı desen `plan_service_test.dart`daki `_FakeRevenueCatService`
/// ile.
class _FakeRevenueCatService implements RevenueCatService {
  final ProOfferings offerings;
  final bool purchaseResult;
  final Object? purchaseError;
  final bool restoreResult;
  final ActiveProPlan? activePlan;
  final bool planChangeResult;
  final Object? planChangeError;
  int purchaseCallCount = 0;
  int restoreCallCount = 0;
  int planChangeCallCount = 0;
  String? lastPlanChangeOldProductId;
  Package? lastPlanChangePackage;

  _FakeRevenueCatService({
    this.offerings = const ProOfferings(),
    this.purchaseResult = false,
    this.purchaseError,
    this.restoreResult = false,
    this.activePlan,
    this.planChangeResult = false,
    this.planChangeError,
  });

  @override
  Future<void> configure() async {}

  @override
  Future<bool> checkIsPro({
    String entitlementId = RevenueCatService.entitlementId,
  }) async => false;

  @override
  Future<ProOfferings> getOfferings() async => offerings;

  @override
  Future<ProEntitlementStatus?> getProEntitlement({
    String entitlementId = RevenueCatService.entitlementId,
  }) async => null;

  @override
  Future<ActiveProPlan?> getActiveProPlan({
    String entitlementId = RevenueCatService.entitlementId,
  }) async => activePlan;

  @override
  Future<bool> purchasePackage(Package package) async {
    purchaseCallCount++;
    final error = purchaseError;
    if (error != null) throw error;
    return purchaseResult;
  }

  @override
  Future<bool> purchasePlanChange(
    Package package, {
    required String oldProductId,
  }) async {
    planChangeCallCount++;
    lastPlanChangeOldProductId = oldProductId;
    lastPlanChangePackage = package;
    final error = planChangeError;
    if (error != null) throw error;
    return planChangeResult;
  }

  @override
  Future<bool> restorePurchases() async {
    restoreCallCount++;
    return restoreResult;
  }

  @override
  Future<bool> syncIdentity({required String? linkedUid}) async {
    syncIdentityCallCount++;
    lastSyncedUid = linkedUid;
    return false;
  }

  int syncIdentityCallCount = 0;
  String? lastSyncedUid;
}

class _CredentialFake extends AuthCredential {
  const _CredentialFake()
    : super(providerId: 'google.com', signInMethod: 'google.com');
}

/// Misafir kapısındaki [connectGoogleAccount]'ın hesap-çakışması diyaloğu
/// için gereken minimal kaynak — bu testlerde o dala hiç girilmez.
class _EmptyRepository implements ProductRepository {
  const _EmptyRepository();

  @override
  Stream<List<Product>> watchProducts() => Stream.value(const []);

  @override
  Future<void> addProduct(Product product) async {}

  @override
  Future<void> deleteProduct(String id) async {}

  @override
  Future<void> updateNotificationPrefs(
    String id,
    NotificationPrefs prefs,
  ) async {}

  @override
  Future<void> updateReceiptDocument(
    String id, {
    required String storagePath,
    required String mimeType,
  }) async {}

  @override
  Future<void> updateMaintenanceReminders(
    String id,
    List<MaintenanceReminder> reminders,
  ) async {}

  @override
  Future<void> updateProduct(Product product) async {}
}

/// Google'a bağlı (anonim OLMAYAN) kullanıcı — satın alma kapısından
/// giriş istemeden geçmeli.
AuthService _linkedAuthService() => AuthService(
  getCurrentUser: () => const AuthUserInfo(
    uid: 'u1',
    isAnonymous: false,
    email: 'baris@example.com',
  ),
);

Package _fakePackage(String rcId, {String priceString = '₺19,99'}) {
  const offeringContext = PresentedOfferingContext('default', null, null);
  final storeProduct = StoreProduct(
    'muhur_pro:x',
    'Mühür Pro',
    'Mühür Pro',
    19.99,
    priceString,
    'TRY',
    presentedOfferingContext: offeringContext,
  );
  return Package(
    rcId,
    rcId == r'$rc_monthly' ? PackageType.monthly : PackageType.annual,
    storeProduct,
    offeringContext,
  );
}

void main() {
  tearDown(() => PlanService.cachedEntitlementActive = null);

  testWidgets('aydınlık temada tüm içerik render edilir', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: const ProScreen(uid: 'u1'),
      ),
    );
    await tester.pump();

    expect(find.text('Mühür Pro'), findsOneWidget);
    expect(
      find.text('Kasanın sınırını kaldır, her şeyini güvenceye al'),
      findsOneWidget,
    );
    expect(find.text('Sınırsız ürün (ücretsizde 2)'), findsOneWidget);
    // Regresyon: paywall metninde kodda OLMAYAN bir özellik ("aile
    // paylaşımı") vaat ediliyordu — l10n'den tamamen kaldırıldı (bkz.
    // `app_tr.arb`), burada string sabit olarak arandığı için anahtar
    // silinse de bu regresyon testi yaşıyor.
    expect(find.text('Aile paylaşımı — yakında'), findsNothing);
    expect(
      find.text('Sınırsız toplu tarama (ücretsizde tek seferde 5 belge)'),
      findsOneWidget,
    );
    expect(find.text('Filigransız Doğrulama Kartı'), findsOneWidget);
    expect(find.text('Kasayı dışa aktar (PDF/CSV)'), findsOneWidget);
    expect(find.text('Kategori/tarih bazlı harcama raporu'), findsOneWidget);
    expect(find.text('Aylık'), findsOneWidget);
    expect(find.text('₺19,99'), findsOneWidget);
    expect(find.text('Yıllık'), findsOneWidget);
    expect(find.text('₺119,99'), findsOneWidget);
    expect(find.text('%50 avantaj'), findsOneWidget);
    expect(find.text('₺10/ay'), findsOneWidget);
    expect(find.text("Pro'ya geç"), findsOneWidget);
    expect(
      find.text('İstediğin an iptal · Google Play üzerinden'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.close), findsOneWidget);
  });

  testWidgets('karanlık temada da render edilir, hata fırlatmaz', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.dark,
        home: const ProScreen(uid: 'u1'),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Mühür Pro'), findsOneWidget);
  });

  testWidgets(
    "'Pro'ya geç' dokununca SnackBar gösterir ve niyet kaydı çağrılır",
    (tester) async {
      String? recordedUid;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: ProScreen(
            uid: 'u1',
            recordInterest: (uid) async {
              recordedUid = uid;
            },
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text("Pro'ya geç"));
      await tester.pump();

      expect(
        find.text('Çok yakında — Pro satışa açıldığında haber vereceğiz'),
        findsOneWidget,
      );
      expect(recordedUid, 'u1');
    },
  );

  testWidgets('uid yokken de "Pro\'ya geç" çalışır, kayıt çağrılmaz', (
    tester,
  ) async {
    var recordCalled = false;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: ProScreen(
          recordInterest: (uid) async {
            recordCalled = true;
          },
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text("Pro'ya geç"));
    await tester.pump();

    expect(
      find.text('Çok yakında — Pro satışa açıldığında haber vereceğiz'),
      findsOneWidget,
    );
    expect(recordCalled, isFalse);
  });

  testWidgets('aylık kart seçilebilir, hata fırlatmaz', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: const ProScreen(uid: 'u1'),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Aylık'));
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  // Regresyon: RevenueCat canlıya alınana kadar tüm geçici Pro duvarlarında
  // ("limit"/"batch_limit"/"export"/"report") satın almadan geçmeyi sağlayan
  // GEÇİCİ "Şimdilik devam et" butonu vardı (bkz. eski `_kBypassableTriggers`,
  // 18 Ağu kararı) — RevenueCat/Play canlıya alınıp satın alma uçtan uca
  // doğrulanınca kullanıcı kararıyla KALDIRILDI (19 Ağu). Artık hiçbir
  // trigger'da ücretsiz-geçiş butonu görünmemeli; tek çıkış yolları kapatma
  // (X), gerçek satın alma veya geri yükleme.
  for (final trigger in [
    'limit',
    'batch_limit',
    'export',
    'report',
    'hero',
    'profile',
  ]) {
    testWidgets(
      'trigger "$trigger" iken "Şimdilik devam et" butonu hiç görünmez',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.light,
            home: ProScreen(uid: 'u1', trigger: trigger),
          ),
        );
        await tester.pump();

        expect(find.text('Şimdilik devam et'), findsNothing);
        expect(find.byKey(const Key('proContinueForNow')), findsNothing);
      },
    );
  }

  testWidgets(
    'trigger "limit" iken kapatma (X) dışında çıkış yolu yok, false ile '
    'kapanır',
    (tester) async {
      bool? popped;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    popped = await showProScreen(
                      context,
                      uid: 'u1',
                      trigger: 'limit',
                    );
                  },
                  child: const Text('Aç'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Aç'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('proContinueForNow')), findsNothing);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      expect(find.text('Mühür Pro'), findsNothing);
      expect(popped, isFalse);
    },
  );

  testWidgets('kapat butonu (X) false ile döner, "devam et" ile karışmaz', (
    tester,
  ) async {
    bool? popped;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  popped = await showProScreen(
                    context,
                    uid: 'u1',
                    trigger: 'limit',
                  );
                },
                child: const Text('Aç'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Aç'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    expect(popped, isFalse);
  });

  testWidgets('kapat butonu ekranı geri kapatır', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showProScreen(context, uid: 'u1'),
                child: const Text('Aç'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Aç'));
    await tester.pumpAndSettle();
    expect(find.text('Mühür Pro'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.text('Mühür Pro'), findsNothing);
  });

  testWidgets(
    '360dp genişlikte, 1.3x textScaler ile taşma olmadan render edilir',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 800),
            textScaler: TextScaler.linear(1.3),
          ),
          child: MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.dark,
            home: const ProScreen(uid: 'u1'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(find.text('Mühür Pro'), findsOneWidget);
    },
  );

  testWidgets(
    '360dp genişlikte, 1.3x textScaler, koyu temada infoMessage şeridi '
    'dahil taşma olmadan render edilir, "Şimdilik devam et" hiç görünmez',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 800),
            textScaler: TextScaler.linear(1.3),
          ),
          child: MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.dark,
            home: const ProScreen(
              uid: 'u1',
              trigger: 'limit',
              infoMessage: '3 belge işlendi, 4 tanesi için limit doldu',
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('proInfoMessage')), findsOneWidget);
      expect(find.text('Şimdilik devam et'), findsNothing);
      expect(find.byKey(const Key('proContinueForNow')), findsNothing);
    },
  );

  group('Gerçek satın alma akışı (sahte RevenueCatService)', () {
    testWidgets(
      'fiyat etiketleri offering yüklenince SDK\'dan gelen priceString ile '
      'güncellenir',
      (tester) async {
        final fake = _FakeRevenueCatService(
          offerings: ProOfferings(
            monthly: _fakePackage(r'$rc_monthly', priceString: '₺25,00'),
            annual: _fakePackage(r'$rc_annual', priceString: '₺150,00'),
          ),
        );
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.light,
            home: ProScreen(uid: 'u1', revenueCatService: fake),
          ),
        );
        await tester.pump();
        await tester.pump();

        expect(find.text('₺25,00'), findsOneWidget);
        expect(find.text('₺150,00'), findsOneWidget);
        expect(find.text('₺19,99'), findsNothing);
      },
    );

    testWidgets('offering yüklenemezse (boş) sabit ₺ fiyatlarına düşülür', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: ProScreen(
            uid: 'u1',
            revenueCatService: _FakeRevenueCatService(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.text('₺19,99'), findsOneWidget);
      expect(find.text('₺119,99'), findsOneWidget);
    });

    testWidgets(
      'başarılı satın alma: başarı SnackBar\'ı gösterir, cachedEntitlementActive=true '
      'yapar, ekran true ile kapanır',
      (tester) async {
        final fake = _FakeRevenueCatService(
          offerings: ProOfferings(
            monthly: _fakePackage(r'$rc_monthly'),
            annual: _fakePackage(r'$rc_annual'),
          ),
          purchaseResult: true,
        );
        bool? popped;
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.light,
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      popped = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(
                          builder: (_) => ProScreen(
                            uid: 'u1',
                            revenueCatService: fake,
                            authService: _linkedAuthService(),
                            repository: const _EmptyRepository(),
                          ),
                        ),
                      );
                    },
                    child: const Text('Aç'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Aç'));
        await tester.pumpAndSettle();

        await tester.tap(find.text("Pro'ya geç"));
        await tester.pump();
        // Kapı: bağlı kullanıcıda kimlik eşitleme (`syncIdentity`) + satın
        // alma aynı dokunuşta koşar — ek mikro-görevleri işlet.
        await tester.pump();

        expect(find.text('Mühür Pro etkinleştirildi'), findsOneWidget);
        expect(PlanService.cachedEntitlementActive, isTrue);
        expect(fake.purchaseCallCount, 1);

        // 700ms bekleme sonrası "neler kazandın" özeti (ProUnlockedScreen)
        // push edilir — ProScreen kullanıcı bunu KAPATANA kadar kendi
        // `pop(true)`'sunu ÇAĞIRMAZ (bkz. `pro_screen.dart`).
        await tester.pumpAndSettle(const Duration(milliseconds: 800));

        expect(find.text('Mühür Pro etkin!'), findsOneWidget);
        expect(popped, isNull);

        await tester.tap(find.byKey(const Key('proUnlockedContinue')));
        await tester.pumpAndSettle();

        expect(find.text('Mühür Pro'), findsNothing);
        expect(popped, isTrue);
      },
    );

    testWidgets(
      'kullanıcı satın almayı iptal ederse (false, hata yok) sessiz kalır, '
      'ekran açık kalır',
      (tester) async {
        final fake = _FakeRevenueCatService(
          offerings: ProOfferings(
            monthly: _fakePackage(r'$rc_monthly'),
            annual: _fakePackage(r'$rc_annual'),
          ),
          purchaseResult: false,
        );
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.light,
            home: ProScreen(
              uid: 'u1',
              revenueCatService: fake,
              authService: _linkedAuthService(),
              repository: const _EmptyRepository(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        await tester.tap(find.text("Pro'ya geç"));
        await tester.pumpAndSettle();

        expect(find.text('Mühür Pro'), findsOneWidget);
        expect(find.text('Mühür Pro etkinleştirildi'), findsNothing);
        expect(
          find.text('Satın alma tamamlanamadı, tekrar dene'),
          findsNothing,
        );
        expect(
          find.text('Çok yakında — Pro satışa açıldığında haber vereceğiz'),
          findsNothing,
        );
        expect(PlanService.cachedEntitlementActive, isNull);
      },
    );

    testWidgets(
      'satın almada gerçek hata fırlarsa hata SnackBar\'ı gösterir, ekran '
      'açık kalır',
      (tester) async {
        final fake = _FakeRevenueCatService(
          offerings: ProOfferings(
            monthly: _fakePackage(r'$rc_monthly'),
            annual: _fakePackage(r'$rc_annual'),
          ),
          purchaseError: Exception('store problemi'),
        );
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.light,
            home: ProScreen(
              uid: 'u1',
              revenueCatService: fake,
              authService: _linkedAuthService(),
              repository: const _EmptyRepository(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        await tester.tap(find.text("Pro'ya geç"));
        await tester.pumpAndSettle();

        expect(
          find.text('Satın alma tamamlanamadı, tekrar dene'),
          findsOneWidget,
        );
        expect(find.text('Mühür Pro'), findsOneWidget);
        expect(PlanService.cachedEntitlementActive, isNull);
      },
    );

    testWidgets(
      'offering hiç yüklenmediyse "Pro\'ya geç" yedek "yakında" SnackBar\'ını '
      'gösterir, satın alma çağrılmaz',
      (tester) async {
        final fake = _FakeRevenueCatService();
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.light,
            home: ProScreen(uid: 'u1', revenueCatService: fake),
          ),
        );
        await tester.pump();
        await tester.pump();

        await tester.tap(find.text("Pro'ya geç"));
        await tester.pump();

        expect(
          find.text('Çok yakında — Pro satışa açıldığında haber vereceğiz'),
          findsOneWidget,
        );
        expect(fake.purchaseCallCount, 0);
      },
    );

    testWidgets(
      'satın alımları geri yükle: bulunursa başarı SnackBar\'ı + true ile '
      'kapanır',
      (tester) async {
        final fake = _FakeRevenueCatService(restoreResult: true);
        bool? popped;
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.light,
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      popped = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(
                          builder: (_) =>
                              ProScreen(uid: 'u1', revenueCatService: fake),
                        ),
                      );
                    },
                    child: const Text('Aç'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Aç'));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('proRestorePurchases')));
        await tester.pump();

        expect(find.text('Satın alımların geri yüklendi'), findsOneWidget);
        expect(PlanService.cachedEntitlementActive, isTrue);

        await tester.pumpAndSettle(const Duration(milliseconds: 800));
        expect(find.text('Mühür Pro'), findsNothing);
        expect(popped, isTrue);
      },
    );

    testWidgets(
      'satın alımları geri yükle: bulunamazsa bilgi SnackBar\'ı gösterir, '
      'ekran açık kalır',
      (tester) async {
        final fake = _FakeRevenueCatService(restoreResult: false);
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.light,
            home: ProScreen(uid: 'u1', revenueCatService: fake),
          ),
        );
        await tester.pump();

        await tester.tap(find.byKey(const Key('proRestorePurchases')));
        await tester.pumpAndSettle();

        expect(
          find.text('Geri yüklenecek bir satın alma bulunamadı'),
          findsOneWidget,
        );
        expect(find.text('Mühür Pro'), findsOneWidget);
        expect(PlanService.cachedEntitlementActive, isFalse);
      },
    );
  });

  group('Misafir satın alma kapısı (satın alma öncesi Google girişi)', () {
    ProOfferings realOfferings() => ProOfferings(
      monthly: _fakePackage(r'$rc_monthly'),
      annual: _fakePackage(r'$rc_annual'),
    );

    testWidgets(
      'misafir: "Pro\'ya geç" önce Google girişini başlatır; giriş İPTAL '
      'edilirse satın alma HİÇ başlamaz ve net SnackBar gösterilir',
      (tester) async {
        final fake = _FakeRevenueCatService(
          offerings: realOfferings(),
          purchaseResult: true,
        );
        var googleFlowStarted = 0;
        final auth = AuthService(
          getCurrentUser: () =>
              const AuthUserInfo(uid: 'anon-1', isAnonymous: true),
          obtainGoogleCredential: () async {
            googleFlowStarted++;
            throw GoogleSignInCancelledException();
          },
        );
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.light,
            home: ProScreen(
              uid: 'anon-1',
              revenueCatService: fake,
              authService: auth,
              repository: const _EmptyRepository(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        await tester.tap(find.text("Pro'ya geç"));
        await tester.pumpAndSettle();

        expect(googleFlowStarted, 1);
        expect(fake.purchaseCallCount, 0);
        expect(
          find.text('Giriş yapılmadı — satın alma başlatılmadı'),
          findsOneWidget,
        );
        expect(PlanService.cachedEntitlementActive, isNull);
        expect(find.text('Mühür Pro'), findsOneWidget); // ekran açık kalır
      },
    );

    testWidgets(
      'misafir: Google girişi BAŞARILI olursa aynı dokunuşta satın alma '
      'kesintisiz devam eder (ikinci dokunuş gerekmez) ve kimlik satın alma '
      'öncesi eşitlenir',
      (tester) async {
        final fake = _FakeRevenueCatService(
          offerings: realOfferings(),
          purchaseResult: true,
        );
        AuthUserInfo current = const AuthUserInfo(
          uid: 'anon-1',
          isAnonymous: true,
        );
        final auth = AuthService(
          getCurrentUser: () => current,
          obtainGoogleCredential: () async => const _CredentialFake(),
          linkOrSignIn: (credential) async {
            // Anonim hesap Google'a bağlandı — uid aynı kalır (link),
            // isAnonymous düşer.
            current = const AuthUserInfo(
              uid: 'anon-1',
              isAnonymous: false,
              email: 'baris@example.com',
            );
            return current;
          },
        );
        bool? popped;
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.light,
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      popped = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(
                          builder: (_) => ProScreen(
                            uid: 'anon-1',
                            revenueCatService: fake,
                            authService: auth,
                            repository: const _EmptyRepository(),
                          ),
                        ),
                      );
                    },
                    child: const Text('Aç'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Aç'));
        await tester.pumpAndSettle();

        await tester.tap(find.text("Pro'ya geç"));
        await tester.pump(); // giriş akışı + kimlik eşitleme
        await tester.pump(); // satın alma mikro-görevleri
        await tester.pump();

        expect(fake.purchaseCallCount, 1);
        // Satın almadan ÖNCE RevenueCat kimliği giriş yapan uid'e eşitlendi.
        expect(fake.lastSyncedUid, 'anon-1');
        expect(fake.syncIdentityCallCount, greaterThanOrEqualTo(1));

        // 700ms sonra "neler kazandın" özeti (ProUnlockedScreen) açılır —
        // satın alma akışının başarıyla tamamlandığının ekrandaki kanıtı
        // (başarı SnackBar'ı misafir bilgilendirme SnackBar'ının arkasında
        // KUYRUKTA olabileceği için burada metni değil ekranı doğruluyoruz).
        await tester.pumpAndSettle(const Duration(milliseconds: 800));
        expect(find.text('Mühür Pro etkin!'), findsOneWidget);
        expect(PlanService.cachedEntitlementActive, isTrue);

        await tester.tap(find.byKey(const Key('proUnlockedContinue')));
        await tester.pumpAndSettle();
        expect(popped, isTrue);
      },
    );

    testWidgets(
      'Google\'a bağlı kullanıcı: giriş İSTENMEZ, satın alma doğrudan başlar',
      (tester) async {
        final fake = _FakeRevenueCatService(
          offerings: realOfferings(),
          purchaseResult: true,
        );
        var googleFlowStarted = 0;
        final auth = AuthService(
          getCurrentUser: () => const AuthUserInfo(
            uid: 'u1',
            isAnonymous: false,
            email: 'baris@example.com',
          ),
          obtainGoogleCredential: () async {
            googleFlowStarted++;
            throw GoogleSignInCancelledException();
          },
        );
        bool? popped;
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.light,
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      popped = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(
                          builder: (_) => ProScreen(
                            uid: 'u1',
                            revenueCatService: fake,
                            authService: auth,
                            repository: const _EmptyRepository(),
                          ),
                        ),
                      );
                    },
                    child: const Text('Aç'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Aç'));
        await tester.pumpAndSettle();

        await tester.tap(find.text("Pro'ya geç"));
        await tester.pump(); // kimlik eşitleme
        await tester.pump(); // satın alma mikro-görevleri
        await tester.pump();

        expect(googleFlowStarted, 0);
        expect(fake.purchaseCallCount, 1);
        expect(fake.lastSyncedUid, 'u1');
        expect(
          find.text('Giriş yapılmadı — satın alma başlatılmadı'),
          findsNothing,
        );
        expect(find.text('Mühür Pro etkinleştirildi'), findsOneWidget);

        // Başarı akışının sonuna kadar götür — bekleyen zamanlayıcı/rota
        // kalmasın (aynı desen: yukarıdaki başarı testi).
        await tester.pumpAndSettle(const Duration(milliseconds: 800));
        await tester.tap(find.byKey(const Key('proUnlockedContinue')));
        await tester.pumpAndSettle();
        expect(popped, isTrue);
      },
    );

    testWidgets('oturum kaynağı verilmemişse (authService null) satın alma '
        'BAŞLATILMAZ — fail-closed', (tester) async {
      final fake = _FakeRevenueCatService(
        offerings: realOfferings(),
        purchaseResult: true,
      );
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: ProScreen(uid: 'u1', revenueCatService: fake),
        ),
      );
      await tester.pump();
      await tester.pump();

      await tester.tap(find.text("Pro'ya geç"));
      await tester.pumpAndSettle();

      expect(fake.purchaseCallCount, 0);
      expect(
        find.text('Giriş yapılmadı — satın alma başlatılmadı'),
        findsOneWidget,
      );
      expect(PlanService.cachedEntitlementActive, isNull);
    });
  });

  group('Pro ZATEN aktifken paywall (tekrar satın alma kapalı)', () {
    // Pro kararı merkezî: entitlement aktif + hesap Google'a bağlı
    // (bkz. `PlanService.isPro`). Widget testinde Firebase yok —
    // bağlılık override ile sabitlenir.
    setUp(() {
      PlanService.cachedEntitlementActive = true;
      PlanService.debugIsAccountLinkedOverride = () => true;
    });
    tearDown(() {
      PlanService.debugIsAccountLinkedOverride = null;
    });

    ProOfferings bothOfferings() => ProOfferings(
      monthly: _fakePackage(r'$rc_monthly'),
      annual: _fakePackage(r'$rc_annual'),
    );

    Widget app(
      _FakeRevenueCatService fake, {
      Future<bool> Function(Uri uri)? openExternalLink,
    }) => MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.light,
      home: ProScreen(
        uid: 'u1',
        revenueCatService: fake,
        authService: _linkedAuthService(),
        repository: const _EmptyRepository(),
        openExternalLink: openExternalLink,
      ),
    );

    testWidgets('AYLIK aktif: satın alma kartları ve "Pro\'ya geç" YOK, yalnız '
        '"Yıllığa geç" görünür; geri yükleme butonu durur', (tester) async {
      final fake = _FakeRevenueCatService(
        offerings: bothOfferings(),
        activePlan: const ActiveProPlan(
          planType: ProPlanType.monthly,
          oldProductId: 'muhur_pro',
        ),
      );
      await tester.pumpWidget(app(fake));
      await tester.pump();
      await tester.pump();

      expect(find.byKey(const Key('proActivePlanCard')), findsOneWidget);
      expect(find.text('Pro aktif — Aylık plan'), findsOneWidget);
      expect(find.byKey(const Key('proSwitchToYearly')), findsOneWidget);
      expect(find.text('Yıllığa geç'), findsOneWidget);
      // Normal satın alma arayüzünden HİÇBİR iz yok:
      expect(find.text("Pro'ya geç"), findsNothing);
      expect(find.text('₺19,99'), findsNothing);
      expect(find.text('₺119,99'), findsNothing);
      expect(find.text('%50 avantaj'), findsNothing);
      expect(
        find.byKey(const Key('proManageSubscriptionPaywall')),
        findsNothing,
      );
      // Geri yükleme akışına dokunulmadı — butonu hâlâ yerinde.
      expect(find.byKey(const Key('proRestorePurchases')), findsOneWidget);
    });

    testWidgets(
      'AYLIK aktif: "Yıllığa geç" plan DEĞİŞİKLİĞİ akışını (purchasePlanChange) '
      'yıllık paket + base plansız oldProductId ile çağırır; normal '
      'purchasePackage HİÇ çağrılmaz (çifte abonelik yok); başarıda true ile '
      'kapanır',
      (tester) async {
        final fake = _FakeRevenueCatService(
          offerings: bothOfferings(),
          activePlan: const ActiveProPlan(
            planType: ProPlanType.monthly,
            oldProductId: 'muhur_pro',
          ),
          planChangeResult: true,
        );
        bool? popped;
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.light,
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      popped = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(
                          builder: (_) => ProScreen(
                            uid: 'u1',
                            revenueCatService: fake,
                            authService: _linkedAuthService(),
                            repository: const _EmptyRepository(),
                          ),
                        ),
                      );
                    },
                    child: const Text('Aç'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Aç'));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('proSwitchToYearly')));
        await tester.pump();
        await tester.pump();

        expect(fake.planChangeCallCount, 1);
        expect(fake.purchaseCallCount, 0);
        expect(fake.lastPlanChangeOldProductId, 'muhur_pro');
        expect(fake.lastPlanChangePackage?.identifier, r'$rc_annual');
        expect(find.text('Yıllık plana geçildi'), findsOneWidget);
        expect(PlanService.cachedEntitlementActive, isTrue);

        await tester.pumpAndSettle(const Duration(milliseconds: 800));
        expect(find.text('Mühür Pro'), findsNothing);
        expect(popped, isTrue);
      },
    );

    testWidgets(
      'AYLIK aktif: geçişte gerçek hata fırlarsa hata SnackBar\'ı, ekran '
      'açık kalır',
      (tester) async {
        final fake = _FakeRevenueCatService(
          offerings: bothOfferings(),
          activePlan: const ActiveProPlan(
            planType: ProPlanType.monthly,
            oldProductId: 'muhur_pro',
          ),
          planChangeError: Exception('store problemi'),
        );
        await tester.pumpWidget(app(fake));
        await tester.pump();
        await tester.pump();

        await tester.tap(find.byKey(const Key('proSwitchToYearly')));
        await tester.pumpAndSettle();

        expect(
          find.text('Satın alma tamamlanamadı, tekrar dene'),
          findsOneWidget,
        );
        expect(find.text('Mühür Pro'), findsOneWidget);
      },
    );

    testWidgets(
      'YILLIK aktif: hiçbir satın alma/geçiş butonu YOK; yalnız "Yönet" var '
      've profildekiyle AYNI Play Abonelikleri adresini açar',
      (tester) async {
        final fake = _FakeRevenueCatService(
          offerings: bothOfferings(),
          activePlan: const ActiveProPlan(
            planType: ProPlanType.yearly,
            oldProductId: 'muhur_pro',
          ),
        );
        Uri? openedUri;
        await tester.pumpWidget(
          app(
            fake,
            openExternalLink: (uri) async {
              openedUri = uri;
              return true;
            },
          ),
        );
        await tester.pump();
        await tester.pump();

        expect(find.text('Pro aktif — Yıllık plan'), findsOneWidget);
        expect(find.text("Pro'ya geç"), findsNothing);
        expect(find.text('Yıllığa geç'), findsNothing);
        expect(find.byKey(const Key('proSwitchToYearly')), findsNothing);
        expect(find.text('₺19,99'), findsNothing);
        expect(find.text('₺119,99'), findsNothing);
        expect(
          find.byKey(const Key('proManageSubscriptionPaywall')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('proRestorePurchases')), findsOneWidget);

        await tester.tap(find.byKey(const Key('proManageSubscriptionPaywall')));
        await tester.pump();

        expect(openedUri, playSubscriptionsUri);
        expect(fake.purchaseCallCount, 0);
        expect(fake.planChangeCallCount, 0);
      },
    );

    testWidgets(
      'plan türü AYIRT EDİLEMİYORSA (bilinmeyen base plan) fail-closed: '
      'hiçbir satın alma/geçiş butonu yok, yalnız "Yönet"',
      (tester) async {
        final fake = _FakeRevenueCatService(
          offerings: bothOfferings(),
          activePlan: const ActiveProPlan(
            planType: null,
            oldProductId: 'muhur_pro',
          ),
        );
        await tester.pumpWidget(app(fake));
        await tester.pump();
        await tester.pump();

        expect(find.text('Pro aktif'), findsOneWidget);
        expect(find.text("Pro'ya geç"), findsNothing);
        expect(find.byKey(const Key('proSwitchToYearly')), findsNothing);
        expect(
          find.byKey(const Key('proManageSubscriptionPaywall')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'entitlement aktif ama hesap Google\'a BAĞLI DEĞİLSE (misafir kuralı: '
      'Pro sayılmaz) normal satın alma arayüzü aynen gösterilir',
      (tester) async {
        PlanService.debugIsAccountLinkedOverride = () => false;
        final fake = _FakeRevenueCatService(offerings: bothOfferings());
        await tester.pumpWidget(app(fake));
        await tester.pump();
        await tester.pump();

        expect(find.text("Pro'ya geç"), findsOneWidget);
        expect(find.byKey(const Key('proActivePlanCard')), findsNothing);
        expect(find.byKey(const Key('proSwitchToYearly')), findsNothing);
      },
    );
  });
}
