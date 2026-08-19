import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/screens/pro_unlocked_screen.dart';
import 'package:muhur/theme/app_theme.dart';

/// Satın alma sonrası "neler kazandın" özeti — bkz. görev notu (19 Ağu,
/// madde 2). Listelenen özellikler `pro_screen.dart` `_FeatureList` ile
/// birebir aynı kaynaktan (l10n) gelir — kodda GERÇEKTEN Pro'ya kilitli
/// özellikler dışında bir şey EKLENMEMELİ (bkz. dosya başı yorumu).
void main() {
  testWidgets('aydınlık temada tüm özellikler + devam butonu render edilir', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: const ProUnlockedScreen(),
      ),
    );
    await tester.pump();

    expect(find.text('Mühür Pro etkin!'), findsOneWidget);
    expect(find.text("Sınırsız ürün (ücretsizde 15)"), findsOneWidget);
    expect(
      find.text('Sınırsız toplu tarama (ücretsizde tek seferde 5 belge)'),
      findsOneWidget,
    );
    expect(find.text('Filigransız Doğrulama Kartı'), findsOneWidget);
    expect(find.text('Kasayı dışa aktar (PDF/CSV)'), findsOneWidget);
    expect(find.text('Kategori/tarih bazlı harcama raporu'), findsOneWidget);
    expect(find.text('Harika, devam et'), findsOneWidget);
    expect(find.byIcon(PhosphorIconsFill.crown), findsOneWidget);
  });

  testWidgets('karanlık temada da hata fırlatmadan render edilir', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.dark,
        home: const ProUnlockedScreen(),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Mühür Pro etkin!'), findsOneWidget);
  });

  testWidgets('devam butonu kendi rotasını pop eder', (tester) async {
    var closed = false;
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
                  await showProUnlockedScreen(context);
                  closed = true;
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

    expect(find.text('Mühür Pro etkin!'), findsOneWidget);
    expect(closed, isFalse);

    await tester.tap(find.byKey(const Key('proUnlockedContinue')));
    await tester.pumpAndSettle();

    expect(find.text('Mühür Pro etkin!'), findsNothing);
    expect(closed, isTrue);
  });

  testWidgets(
    '360dp genişlikte, 1.3x textScaler ile taşma olmadan render edilir '
    '(5 özellik + başlık + buton tek ekranda)',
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
            home: const ProUnlockedScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(find.text('Mühür Pro etkin!'), findsOneWidget);
    },
  );
}
