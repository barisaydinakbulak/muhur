import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import 'package:muhur/data/product_repository.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/pro_screen.dart';
import 'package:muhur/screens/profile_screen.dart';
import 'package:muhur/services/auth_service.dart';
import 'package:muhur/services/ingest_alias_service.dart';
import 'package:muhur/services/plan_service.dart';
import 'package:muhur/services/revenuecat_service.dart';
import 'package:muhur/theme/app_theme.dart';
import 'package:purchases_flutter/purchases_flutter.dart' show Package;

/// Regresyon paketi: Pro sekmesi/rozeti — bkz. `pro_screen.dart` görev
/// notları (18/19 Ağu). Önceki davranış: profildeki "Mühür Pro" satırı
/// `isPro` durumunu HİÇ kontrol etmiyordu, Pro'ya geçmiş bir kullanıcı bile
/// tekrar paywall'a düşüyordu ve hiçbir yerde Pro rozeti yoktu.
class _FakePlanService extends PlanService {
  final bool isPro;

  _FakePlanService({required super.repository, required this.isPro});

  @override
  Stream<PlanStatus> watchStatus() =>
      Stream.value(PlanStatus(isPro: isPro, activeProductCount: 0));
}

class _FakeRevenueCatService implements RevenueCatService {
  final ProEntitlementStatus? entitlement;

  const _FakeRevenueCatService({this.entitlement});

  @override
  Future<void> configure() async {}

  @override
  Future<bool> checkIsPro({
    String entitlementId = RevenueCatService.entitlementId,
  }) async => entitlement != null;

  @override
  Future<ProOfferings> getOfferings() async => const ProOfferings();

  @override
  Future<ProEntitlementStatus?> getProEntitlement({
    String entitlementId = RevenueCatService.entitlementId,
  }) async => entitlement;

  @override
  Future<ActiveProPlan?> getActiveProPlan({
    String entitlementId = RevenueCatService.entitlementId,
  }) async => null;

  @override
  Future<bool> purchasePackage(Package package) async => false;

  @override
  Future<bool> purchasePlanChange(
    Package package, {
    required String oldProductId,
  }) async => false;

  @override
  Future<bool> restorePurchases() async => false;

  @override
  Future<bool> syncIdentity({required String? linkedUid}) async => false;
}

class _FakeIngestAliasService implements IngestAliasService {
  @override
  Future<IngestAliasResult> getAlias() async => const IngestAliasResult(
    alias: 'kasa@beklemede.muhur.example',
    active: false,
  );
}

class _FakeRepository implements ProductRepository {
  final List<Product> products;

  _FakeRepository(this.products);

  @override
  Stream<List<Product>> watchProducts() => Stream.value(products);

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

AuthService _authService() => AuthService(
  getCurrentUser: () => const AuthUserInfo(uid: 'u1', isAnonymous: false),
  watchAuthState: () =>
      Stream.value(const AuthUserInfo(uid: 'u1', isAnonymous: false)),
);

Future<void> _pumpProfile(
  WidgetTester tester, {
  required bool isPro,
  RevenueCatService? revenueCatService,
  Future<bool> Function(Uri uri)? openExternalLink,
}) async {
  final repository = _FakeRepository(const []);
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.light,
      home: ProfileScreen(
        authService: _authService(),
        repository: repository,
        ingestAliasService: _FakeIngestAliasService(),
        planService: _FakePlanService(repository: repository, isPro: isPro),
        revenueCatService: revenueCatService ?? const _FakeRevenueCatService(),
        openExternalLink: openExternalLink,
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets(
    'isPro=false: "Mühür Pro" satırı paywall\'a gider, "Pro aktif" satırı '
    'yok, rozet yok',
    (tester) async {
      await _pumpProfile(tester, isPro: false);

      expect(find.text('Mühür Pro'), findsOneWidget);
      expect(find.byKey(const Key('proActiveRow')), findsNothing);
      expect(find.byKey(const Key('proBadge')), findsNothing);

      await tester.tap(find.text('Mühür Pro'));
      await tester.pumpAndSettle();

      expect(find.byType(ProScreen), findsOneWidget);
    },
  );

  testWidgets(
    'isPro=true: paywall satırı YERİNE "Pro aktif" satırı gösterilir, '
    'dokununca plan durumu ekranı (ProScreen) AÇILIR — Pro aktifken bu ekran '
    'artık satın alma arayüzü değil, plan durumu + yıllığa geçiş sunar '
    '(19 Ağu: satır tıklanamazdı, "Yıllığa geç" ekranına ulaşılamıyordu)',
    (tester) async {
      await _pumpProfile(tester, isPro: true);

      expect(find.byKey(const Key('proActiveRow')), findsOneWidget);
      expect(find.text('Pro aktif'), findsOneWidget);
      // Hem başlıktaki ProBadge hem de bu satır crown ikonu kullanır.
      expect(find.byIcon(PhosphorIconsFill.crown), findsNWidgets(2));

      await tester.tap(find.byKey(const Key('proActiveRow')));
      await tester.pumpAndSettle();

      expect(find.byType(ProScreen), findsOneWidget);
    },
  );

  testWidgets('isPro=true: başlığın yanında Pro rozeti görünür', (
    tester,
  ) async {
    await _pumpProfile(tester, isPro: true);

    expect(find.byKey(const Key('proBadge')), findsOneWidget);
    expect(find.text('PRO'), findsOneWidget);
  });

  testWidgets(
    'isPro=true + bitiş tarihi RevenueCat\'ten okunabiliyorsa gösterilir',
    (tester) async {
      await _pumpProfile(
        tester,
        isPro: true,
        revenueCatService: _FakeRevenueCatService(
          entitlement: ProEntitlementStatus(
            expirationDate: DateTime(2026, 9, 19),
            willRenew: true,
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Yenileme: 19.09.2026'), findsOneWidget);
    },
  );

  testWidgets(
    'isPro=true + bitiş tarihi okunamıyorsa (null) nötr metne düşer, hata '
    'fırlatmaz',
    (tester) async {
      await _pumpProfile(tester, isPro: true);
      await tester.pump();

      expect(find.text('Aboneliğin aktif'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    '"Yönet" düğmesi Play Abonelikleri sayfasını açar (enjekte edilen '
    'davranışla)',
    (tester) async {
      Uri? openedUri;
      await _pumpProfile(
        tester,
        isPro: true,
        openExternalLink: (uri) async {
          openedUri = uri;
          return true;
        },
      );

      await tester.tap(find.byKey(const Key('proManageSubscription')));
      await tester.pump();

      expect(openedUri, isNotNull);
      expect(openedUri!.host, 'play.google.com');
      expect(openedUri!.path, '/store/account/subscriptions');
    },
  );

  testWidgets(
    'karanlık temada da hata fırlatmadan render edilir (isPro=true)',
    (tester) async {
      final repository = _FakeRepository(const []);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.dark,
          home: ProfileScreen(
            authService: _authService(),
            repository: repository,
            ingestAliasService: _FakeIngestAliasService(),
            planService: _FakePlanService(repository: repository, isPro: true),
            revenueCatService: const _FakeRevenueCatService(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('proActiveRow')), findsOneWidget);
      expect(find.byKey(const Key('proBadge')), findsOneWidget);
    },
  );

  testWidgets(
    '360dp genişlikte, 1.3x textScaler ile uzun kullanıcı adında taşma '
    'olmadan render edilir (isPro=true, rozet dahil)',
    (tester) async {
      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repository = _FakeRepository(const []);
      final service = AuthService(
        getCurrentUser: () => const AuthUserInfo(
          uid: 'u1',
          isAnonymous: false,
          displayName: 'Çok Uzun Bir Kullanıcı Adı Soyadı Buraya',
          email: 'cok.uzun.bir.eposta.adresi@ornek-domain.com',
        ),
        watchAuthState: () => Stream.value(
          const AuthUserInfo(
            uid: 'u1',
            isAnonymous: false,
            displayName: 'Çok Uzun Bir Kullanıcı Adı Soyadı Buraya',
            email: 'cok.uzun.bir.eposta.adresi@ornek-domain.com',
          ),
        ),
      );

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 900),
            textScaler: TextScaler.linear(1.3),
          ),
          child: MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.light,
            home: ProfileScreen(
              authService: service,
              repository: repository,
              ingestAliasService: _FakeIngestAliasService(),
              planService: _FakePlanService(
                repository: repository,
                isPro: true,
              ),
              revenueCatService: const _FakeRevenueCatService(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('proBadge')), findsOneWidget);
    },
  );
}
