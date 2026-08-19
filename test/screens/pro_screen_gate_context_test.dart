import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/screens/pro_screen.dart';
import 'package:muhur/services/plan_service.dart';
import 'package:muhur/theme/app_theme.dart';

/// Paywall'ın telefon denetiminden çıkan iki bulgusu:
/// 1. Ekran kilitli bir özellikten açıldığında HANGİ özellik için açıldığını
///    söylemiyordu (bağlamsız paywall),
/// 2. plan kartlarıyla satın al butonu arasında ~300px ölü alan vardı ve
///    aylık karttaki karşılaştırma tutarı ("₺239,88/yıl") üstü çizili
///    olmadığı için ikinci bir gerçek fiyat sanılıyordu.
Future<void> _pumpPro(
  WidgetTester tester, {
  required String trigger,
  ThemeData? theme,
  double textScale = 1.0,
  Size viewSize = const Size(1080, 2340),
}) async {
  tester.view.physicalSize = viewSize;
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: theme ?? AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: ProScreen(uid: 'u1', trigger: trigger),
    ),
  );
  await tester.pump();
}

void main() {
  tearDown(() => PlanService.cachedEntitlementActive = null);

  testWidgets('trigger "export" ile açılınca dışa aktarma bağlamı gösterilir', (
    tester,
  ) async {
    await _pumpPro(tester, trigger: 'export');

    expect(find.byKey(const Key('proTriggerGateBanner')), findsOneWidget);
    expect(find.text("Dışa aktarma Pro'da"), findsOneWidget);
    expect(
      find.text('Kasanın tamamını PDF ya da CSV olarak indir'),
      findsOneWidget,
    );
    // Yanlış bağlam sızmasın.
    expect(find.text("Harcama raporu Pro'da"), findsNothing);
  });

  testWidgets(
    'trigger "report" ile açılınca harcama raporu bağlamı gösterilir',
    (tester) async {
      await _pumpPro(tester, trigger: 'report');

      expect(find.byKey(const Key('proTriggerGateBanner')), findsOneWidget);
      expect(find.text("Harcama raporu Pro'da"), findsOneWidget);
      expect(find.text("Dışa aktarma Pro'da"), findsNothing);
    },
  );

  testWidgets('bağlamsız girişlerde (profil) şerit hiç gösterilmez', (
    tester,
  ) async {
    await _pumpPro(tester, trigger: 'profile');

    expect(find.byKey(const Key('proTriggerGateBanner')), findsNothing);
    // Ekranın kendisi yine tam çalışır.
    expect(find.text('Mühür Pro'), findsOneWidget);
    expect(find.text("Pro'ya geç"), findsOneWidget);
  });

  testWidgets('aylık karttaki karşılaştırma tutarı üstü çizili, yıllık değil', (
    tester,
  ) async {
    await _pumpPro(tester, trigger: 'profile');

    final monthlyEquivalent = tester.widget<Text>(find.text('₺239,88/yıl'));
    expect(
      monthlyEquivalent.style?.decoration,
      TextDecoration.lineThrough,
      reason:
          'Karşılaştırma tutarı üstü çizili değil — ikinci bir gerçek fiyat '
          'gibi okunuyor',
    );

    final yearlyPerMonth = tester.widget<Text>(find.text('₺10/ay'));
    expect(yearlyPerMonth.style?.decoration, isNot(TextDecoration.lineThrough));
  });

  testWidgets('plan kartlarıyla satın al butonu arasında ölü alan kalmaz', (
    tester,
  ) async {
    await _pumpPro(tester, trigger: 'profile');

    final cardsBottom = tester.getRect(find.byType(IntrinsicHeight)).bottom;
    final buttonTop = tester
        .getRect(find.widgetWithText(ElevatedButton, "Pro'ya geç"))
        .top;
    final gap = buttonTop - cardsBottom;

    expect(gap, greaterThanOrEqualTo(0));
    expect(
      gap,
      // Ölçülen: ~40px (kaydırma dolgusu + buton payı). Bulgu anındaki
      // değer ~300px'ti — eşik ikisinin arasında, yazı tipi/metrik
      // oynamalarına yer bırakacak kadar geniş.
      lessThan(120),
      reason: 'Kartlarla buton arasında hâlâ ölü alan var: ${gap}px',
    );
  });

  testWidgets('koyu temada ve büyük yazı ölçeğinde taşma/hata olmaz', (
    tester,
  ) async {
    await _pumpPro(
      tester,
      trigger: 'export',
      theme: AppTheme.dark,
      textScale: 1.8,
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('proTriggerGateBanner')), findsOneWidget);
  });
}
