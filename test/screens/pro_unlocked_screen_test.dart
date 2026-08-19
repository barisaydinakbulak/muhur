import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/screens/pro_unlocked_screen.dart';
import 'package:muhur/theme/app_theme.dart';

/// Satın alma sonrası "neler kazandın" özeti. Listelenen özellikler
/// `pro_screen.dart` `_FeatureList` ile birebir aynı kaynaktan (l10n) gelir —
/// kodda GERÇEKTEN Pro'ya kilitli özellikler dışında bir şey EKLENMEMELİ
/// (bkz. ekranın dosya başı yorumu).
///
/// Ekran tek bir [AnimationController] ile sahnelenir; testlerde ya
/// `pumpAndSettle` ile son kareye gidilir ya da `disableAnimations` ile
/// animasyon hiç koşturulmaz.
Widget _harness({
  required ThemeData theme,
  Locale locale = const Locale('tr'),
  Widget? home,
}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: theme,
    home: home ?? const ProUnlockedScreen(),
  );
}

void main() {
  testWidgets('aydınlık temada tüm özellikler + devam butonu render edilir', (
    tester,
  ) async {
    await tester.pumpWidget(_harness(theme: AppTheme.light));
    await tester.pumpAndSettle();

    expect(find.text('Mühür Pro etkin!'), findsOneWidget);
    expect(find.text('Artık kasanda şunlar açık:'), findsOneWidget);
    expect(find.text('Sınırsız ürün (ücretsizde 15)'), findsOneWidget);
    expect(
      find.text('Sınırsız toplu tarama (ücretsizde tek seferde 5 belge)'),
      findsOneWidget,
    );
    expect(find.text('Filigransız Doğrulama Kartı'), findsOneWidget);
    expect(find.text('Kasayı dışa aktar (PDF/CSV)'), findsOneWidget);
    expect(find.text('Kategori/tarih bazlı harcama raporu'), findsOneWidget);
    expect(find.text('Harika, devam et'), findsOneWidget);

    // Marka jesti: mühür damgası + taç rozeti + özellik başına onay işareti.
    expect(find.byKey(const Key('proUnlockedSeal')), findsOneWidget);
    expect(find.byIcon(PhosphorIconsFill.crown), findsOneWidget);
    expect(find.byIcon(PhosphorIconsFill.checkCircle), findsNWidgets(5));
  });

  testWidgets('karanlık temada da hata fırlatmadan render edilir', (
    tester,
  ) async {
    await tester.pumpWidget(_harness(theme: AppTheme.dark));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Mühür Pro etkin!'), findsOneWidget);
    expect(find.text('Harika, devam et'), findsOneWidget);
    // Pro yüzeyi temadan bağımsız: koyu temada da aynı petrol zemin.
    expect(find.byKey(const Key('proUnlockedSeal')), findsOneWidget);
  });

  testWidgets('İngilizce yerelde başlık ve buton çevrilir', (tester) async {
    await tester.pumpWidget(
      _harness(theme: AppTheme.light, locale: const Locale('en')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Mühür Pro is active!'), findsOneWidget);
    expect(
      find.text("Here's what just unlocked in your vault:"),
      findsOneWidget,
    );
    expect(find.text('Great, continue'), findsOneWidget);
    expect(find.text('Mühür Pro etkin!'), findsNothing);
  });

  testWidgets('devam butonu kendi rotasını pop eder', (tester) async {
    var closed = false;
    await tester.pumpWidget(
      _harness(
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
    'giriş animasyonu sahnelenir: buton önce görünmez, sonunda tam görünür',
    (tester) async {
      await tester.pumpWidget(_harness(theme: AppTheme.dark));
      await tester.pump();

      double buttonOpacity() => tester
          .widget<Opacity>(
            find
                .descendant(
                  of: find.byKey(const Key('proUnlockedButtonReveal')),
                  matching: find.byType(Opacity),
                )
                .first,
          )
          .opacity;

      // İlk karede buton henüz belirmemiş (sahne mühürle başlar).
      expect(buttonOpacity(), 0.0);

      await tester.pumpAndSettle();
      expect(buttonOpacity(), 1.0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('disableAnimations açıkken ilk karede son hâl gösterilir '
      '(içerik dekoratif değil, atlanamaz)', (tester) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: _harness(theme: AppTheme.light),
      ),
    );
    await tester.pump();

    final opacity = tester
        .widget<Opacity>(
          find
              .descendant(
                of: find.byKey(const Key('proUnlockedButtonReveal')),
                matching: find.byType(Opacity),
              )
              .first,
        )
        .opacity;
    expect(opacity, 1.0);
    expect(find.text('Mühür Pro etkin!'), findsOneWidget);
  });

  testWidgets(
    '360dp genişlikte, 1.6x textScaler ile taşma olmadan render edilir',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 800),
            textScaler: TextScaler.linear(1.6),
          ),
          child: _harness(theme: AppTheme.dark),
        ),
      );
      await tester.pumpAndSettle();

      // Taşma (RenderFlex overflow) boya sırasında istisna olarak yakalanır.
      expect(tester.takeException(), isNull);
      expect(find.text('Mühür Pro etkin!'), findsOneWidget);
      // Buton sabit yükseklikte ve büyük ölçekte de tek satırda kalmalı.
      expect(find.text('Harika, devam et'), findsOneWidget);
    },
  );

  testWidgets(
    'dar ekranda uzun liste kaydırılabilir (buton hep erişilebilir)',
    (tester) async {
      tester.view.physicalSize = const Size(320, 560);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 560),
            textScaler: TextScaler.linear(1.3),
          ),
          child: _harness(theme: AppTheme.light),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(SingleChildScrollView), findsOneWidget);
      // Buton kaydırma alanının DIŞINDA, alt kenarda sabit: hiç kaydırma
      // yapılmadan dokunulabilir durumda.
      expect(
        find.byKey(const Key('proUnlockedContinue')).hitTestable(),
        findsOneWidget,
      );
    },
  );
}
