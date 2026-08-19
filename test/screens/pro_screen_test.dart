import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/screens/pro_screen.dart';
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
  int purchaseCallCount = 0;
  int restoreCallCount = 0;

  _FakeRevenueCatService({
    this.offerings = const ProOfferings(),
    this.purchaseResult = false,
    this.purchaseError,
    this.restoreResult = false,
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
  Future<bool> purchasePackage(Package package) async {
    purchaseCallCount++;
    final error = purchaseError;
    if (error != null) throw error;
    return purchaseResult;
  }

  @override
  Future<bool> restorePurchases() async {
    restoreCallCount++;
    return restoreResult;
  }
}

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
  tearDown(() => PlanService.cachedIsPro = null);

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
    expect(find.text('Sınırsız ürün (ücretsizde 15)'), findsOneWidget);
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

  testWidgets(
    'trigger "limit" iken "Şimdilik devam et" görünür, dokununca true ile kapanır',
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

      expect(find.text('Şimdilik devam et'), findsOneWidget);

      await tester.tap(find.byKey(const Key('proContinueForNow')));
      await tester.pumpAndSettle();

      expect(find.text('Mühür Pro'), findsNothing);
      expect(popped, isTrue);
    },
  );

  testWidgets('trigger "hero" iken "Şimdilik devam et" görünmez', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: const ProScreen(uid: 'u1', trigger: 'hero'),
      ),
    );
    await tester.pump();

    expect(find.text('Şimdilik devam et'), findsNothing);
  });

  testWidgets('trigger "profile" iken "Şimdilik devam et" görünmez', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: const ProScreen(uid: 'u1', trigger: 'profile'),
      ),
    );
    await tester.pump();

    expect(find.text('Şimdilik devam et'), findsNothing);
  });

  // Regresyon: denetci bulgusu — dışa aktarma ve harcama raporu Pro
  // duvarları "Şimdilik devam et" butonu olmadan açılıyordu; satın alma
  // yolu (RevenueCat) bağlı olmadığından bu iki özellik fiilen HİÇBİR
  // kullanıcı tarafından açılamıyordu. `export`/`report`/`batch_limit`
  // tetikleyicilerinin de `limit` ile aynı GEÇİCİ kaçışa sahip olması
  // gerekir (bkz. `_kBypassableTriggers`, pro_screen.dart).
  for (final trigger in ['export', 'report', 'batch_limit']) {
    testWidgets(
      'trigger "$trigger" iken "Şimdilik devam et" görünür, dokununca true '
      'ile kapanır',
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
                        trigger: trigger,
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

        expect(find.text('Şimdilik devam et'), findsOneWidget);

        await tester.tap(find.byKey(const Key('proContinueForNow')));
        await tester.pumpAndSettle();

        expect(find.text('Mühür Pro'), findsNothing);
        expect(popped, isTrue);
      },
    );
  }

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

  testWidgets('trigger "limit", 360dp genişlikte, 1.3x textScaler, koyu temada '
      '"Şimdilik devam et" dahil taşma olmadan render edilir', (tester) async {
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
          home: const ProScreen(uid: 'u1', trigger: 'limit'),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(tester.takeException(), isNull);
    expect(find.text('Şimdilik devam et'), findsOneWidget);
  });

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
      'başarılı satın alma: başarı SnackBar\'ı gösterir, cachedIsPro=true '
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

        await tester.tap(find.text("Pro'ya geç"));
        await tester.pump();

        expect(find.text('Mühür Pro etkinleştirildi'), findsOneWidget);
        expect(PlanService.cachedIsPro, isTrue);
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
            home: ProScreen(uid: 'u1', revenueCatService: fake),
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
        expect(PlanService.cachedIsPro, isNull);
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
            home: ProScreen(uid: 'u1', revenueCatService: fake),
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
        expect(PlanService.cachedIsPro, isNull);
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
        expect(PlanService.cachedIsPro, isTrue);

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
        expect(PlanService.cachedIsPro, isFalse);
      },
    );
  });
}
