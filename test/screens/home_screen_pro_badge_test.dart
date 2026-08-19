import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/screens/home_screen.dart';
import 'package:muhur/services/plan_service.dart';
import 'package:muhur/theme/app_theme.dart';

import '../support/fake_auth_service.dart';

/// Ana ekran üst çubuğundaki Pro rozeti — bkz. görev notu (19 Ağu, madde 3
/// ve 8): Pro aktifken logo/başlık yanında görünmeli, değilken HİÇ
/// görünmemeli. `PlanService.isPro` (merkezî karar) `_TopBar`'ın okuduğu tek
/// kaynak: entitlement aktif OLSA BİLE hesap Google'a bağlı değilse
/// (misafir/anonim) rozet görünmez — iş kuralı, 2026-08-19.
void main() {
  tearDown(() {
    PlanService.cachedEntitlementActive = null;
    PlanService.debugIsAccountLinkedOverride = null;
  });

  /// Entitlement aktif + hesap Google'a bağlı — Pro görünmesi GEREKEN durum.
  void makeLinkedPro() {
    PlanService.cachedEntitlementActive = true;
    PlanService.debugIsAccountLinkedOverride = () => true;
  }

  Future<void> pumpHome(WidgetTester tester, {required ThemeData theme}) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: theme,
        home: HomeScreen(authService: fakeAuthService()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('isPro=false (varsayılan/null): rozet görünmez', (tester) async {
    await pumpHome(tester, theme: AppTheme.light);

    expect(find.byKey(const Key('proBadge')), findsNothing);
  });

  testWidgets('isPro=true: başlığın yanında rozet görünür', (tester) async {
    makeLinkedPro();
    await pumpHome(tester, theme: AppTheme.light);

    expect(find.byKey(const Key('proBadge')), findsOneWidget);
    expect(find.text('PRO'), findsOneWidget);
  });

  testWidgets('İŞ KURALI: entitlement aktif ama kullanıcı misafir (anonim) — '
      'rozet ASLA görünmez', (tester) async {
    PlanService.cachedEntitlementActive = true;
    PlanService.debugIsAccountLinkedOverride = () => false;
    await pumpHome(tester, theme: AppTheme.light);

    expect(find.byKey(const Key('proBadge')), findsNothing);
  });

  testWidgets('isPro=true, karanlık temada da hata fırlatmadan render edilir', (
    tester,
  ) async {
    makeLinkedPro();
    await pumpHome(tester, theme: AppTheme.dark);

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('proBadge')), findsOneWidget);
  });

  testWidgets(
    'isPro=true, 340dp genişlikte 1.3x textScaler ile taşma olmadan render '
    'edilir (marka adı + rozet + avatar aynı satırda)',
    (tester) async {
      tester.view.physicalSize = const Size(340, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      makeLinkedPro();

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(340, 900),
            textScaler: TextScaler.linear(1.3),
          ),
          child: MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.light,
            home: HomeScreen(authService: fakeAuthService()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('proBadge')), findsOneWidget);
    },
  );
}
