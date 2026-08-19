import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/screens/onboarding_screen.dart';
import 'package:muhur/services/onboarding_service.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    locale: const Locale('tr'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  );
}

void main() {
  group('OnboardingGate', () {
    testWidgets(
      'ilk açılışta (bayrak yokken) onboarding gösterilir, asıl ekran değil',
      (tester) async {
        final service = OnboardingService(
          hasSeenOnboarding: () async => false,
          markSeen: () async {},
        );

        await tester.pumpWidget(
          _wrap(
            OnboardingGate(
              onboardingService: service,
              builder: (context) => const Scaffold(body: Text('ASIL EKRAN')),
            ),
          ),
        );
        await tester.pump();

        expect(find.byType(OnboardingScreen), findsOneWidget);
        expect(find.text('ASIL EKRAN'), findsNothing);
      },
    );

    testWidgets(
      '"Başla" onboarding\'i bir kez işaretler ve asıl ekrana geçer — '
      'bayrak zaten işaretliyse (yeniden açılış) onboarding hiç gösterilmez',
      (tester) async {
        // Servisin gerçek SharedPreferences'a dokunmadan, bellekte tuttuğu
        // bayrak — "bir kez gösterilir" davranışını simüle eder.
        var seenFlag = false;
        final service = OnboardingService(
          hasSeenOnboarding: () async => seenFlag,
          markSeen: () async => seenFlag = true,
        );

        await tester.pumpWidget(
          _wrap(
            OnboardingGate(
              onboardingService: service,
              builder: (context) => const Scaffold(body: Text('ASIL EKRAN')),
            ),
          ),
        );
        await tester.pump();
        expect(find.byType(OnboardingScreen), findsOneWidget);

        // 6 sayfayı gez: 5 kez İleri, sonra son sayfada "Başla".
        for (var i = 0; i < 5; i++) {
          await tester.tap(find.text('İleri'));
          await tester.pumpAndSettle();
        }
        await tester.tap(find.text('Başla'));
        await tester.pumpAndSettle();

        expect(seenFlag, isTrue);
        expect(find.byType(OnboardingScreen), findsNothing);
        expect(find.text('ASIL EKRAN'), findsOneWidget);

        // Uygulama "yeniden açılıyormuş" gibi aynı bayrağı taşıyan yeni bir
        // OnboardingGate kur — bir daha onboarding'e düşmemeli.
        await tester.pumpWidget(
          _wrap(
            OnboardingGate(
              onboardingService: service,
              builder: (context) => const Scaffold(body: Text('ASIL EKRAN')),
            ),
          ),
        );
        await tester.pump();

        expect(find.byType(OnboardingScreen), findsNothing);
        expect(find.text('ASIL EKRAN'), findsOneWidget);
      },
    );

    testWidgets('"Atla" da onboarding\'i işaretleyip asıl ekrana geçer', (
      tester,
    ) async {
      var marked = false;
      final service = OnboardingService(
        hasSeenOnboarding: () async => false,
        markSeen: () async => marked = true,
      );

      await tester.pumpWidget(
        _wrap(
          OnboardingGate(
            onboardingService: service,
            builder: (context) => const Scaffold(body: Text('ASIL EKRAN')),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Atla'));
      await tester.pumpAndSettle();

      expect(marked, isTrue);
      expect(find.text('ASIL EKRAN'), findsOneWidget);
    });
  });

  group('OnboardingScreen görsel doğrulama', () {
    testWidgets('360dp genişlik + 1.3x textScaler + koyu temada taşma olmaz', (
      tester,
    ) async {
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
            theme: ThemeData.dark(),
            home: OnboardingScreen(onFinish: () {}),
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('Fişini çek, gerisini bırak'), findsOneWidget);

      // Son sayfaya kadar (6 sayfa) ilerlerken de taşma olmamalı.
      for (var i = 0; i < 5; i++) {
        await tester.tap(find.text('İleri'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      expect(find.text('Başla'), findsOneWidget);
    });

    testWidgets(
      '360dp genişlik + 1.3x textScaler + açık temada + EN dilinde taşma olmaz',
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
              locale: const Locale('en'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              theme: ThemeData.light(),
              home: OnboardingScreen(onFinish: () {}),
            ),
          ),
        );
        await tester.pump();

        expect(tester.takeException(), isNull);

        for (var i = 0; i < 5; i++) {
          await tester.tap(find.text('Next'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
        expect(find.text('Get started'), findsOneWidget);
      },
    );

    testWidgets(
      '6 sayfanın tamamı (yeni özellikler dahil) sırayla görüntülenir',
      (tester) async {
        await tester.pumpWidget(_wrap(OnboardingScreen(onFinish: () {})));
        await tester.pump();

        const expectedTitles = [
          'Fişini çek, gerisini bırak',
          'Garantin bitmeden haber veririz',
          'Bakımını da unutmayız',
          'Sorun çıkarsa yanındayız',
          'İkinci elde güven ver',
          'Belgen hep yanında',
        ];

        for (var i = 0; i < expectedTitles.length; i++) {
          expect(find.text(expectedTitles[i]), findsOneWidget);
          if (i < expectedTitles.length - 1) {
            await tester.tap(find.text('İleri'));
            await tester.pumpAndSettle();
          }
        }

        // Son sayfada artık "İleri" değil "Başla" gösterilir.
        expect(find.text('İleri'), findsNothing);
        expect(find.text('Başla'), findsOneWidget);
      },
    );
  });
}
