import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/services/auth_service.dart';
import 'package:muhur/theme/app_theme.dart';
import 'package:muhur/widgets/guest_banner.dart';

import '../support/fake_auth_service.dart';

void main() {
  group('shouldShowGuestBanner (saf görünürlük mantığı)', () {
    test('anonim + kapatılmamış -> görünür', () {
      expect(
        shouldShowGuestBanner(isAnonymous: true, dismissed: false),
        isTrue,
      );
    });

    test(
      'Google\'a bağlı (anonim değil) -> görünmez, kapatılmış olsa da olmasa da',
      () {
        expect(
          shouldShowGuestBanner(isAnonymous: false, dismissed: false),
          isFalse,
        );
        expect(
          shouldShowGuestBanner(isAnonymous: false, dismissed: true),
          isFalse,
        );
      },
    );

    test('anonim + kapatılmış -> görünmez', () {
      expect(
        shouldShowGuestBanner(isAnonymous: true, dismissed: true),
        isFalse,
      );
    });
  });

  Widget wrap(Widget child, {ThemeData? theme}) {
    return MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: theme,
      home: Scaffold(body: child),
    );
  }

  group('GuestBanner widget', () {
    testWidgets('misafir (anonim) kullanıcıda görünür ve dokununca '
        'onConnectTap tetiklenir', (tester) async {
      var connectTapped = false;
      await tester.pumpWidget(
        wrap(
          GuestBanner(
            authService: fakeAuthService(),
            dismissed: false,
            onConnectTap: () => connectTapped = true,
            onDismiss: () {},
          ),
        ),
      );
      await tester.pump();

      expect(find.textContaining('Misafir moddasın'), findsOneWidget);
      await tester.tap(find.textContaining('Misafir moddasın'));
      await tester.pump();
      expect(connectTapped, isTrue);
    });

    testWidgets('Google\'a bağlı kullanıcıda hiç görünmez', (tester) async {
      await tester.pumpWidget(
        wrap(
          GuestBanner(
            authService: fakeAuthService(
              user: const AuthUserInfo(uid: 'u1', isAnonymous: false),
            ),
            dismissed: false,
            onConnectTap: () {},
            onDismiss: () {},
          ),
        ),
      );
      await tester.pump();

      expect(find.textContaining('Misafir moddasın'), findsNothing);
    });

    testWidgets('kapatılmışsa (dismissed) misafir olsa bile görünmez', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          GuestBanner(
            authService: fakeAuthService(),
            dismissed: true,
            onConnectTap: () {},
            onDismiss: () {},
          ),
        ),
      );
      await tester.pump();

      expect(find.textContaining('Misafir moddasın'), findsNothing);
    });

    testWidgets('X\'e dokununca onDismiss tetiklenir', (tester) async {
      var dismissed = false;
      await tester.pumpWidget(
        wrap(
          GuestBanner(
            authService: fakeAuthService(),
            dismissed: false,
            onConnectTap: () {},
            onDismiss: () => dismissed = true,
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byIcon(Icons.close));
      await tester.pump();
      expect(dismissed, isTrue);
    });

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
          child: wrap(
            GuestBanner(
              authService: fakeAuthService(),
              dismissed: false,
              onConnectTap: () {},
              onDismiss: () {},
            ),
            theme: AppTheme.dark,
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.textContaining('Misafir moddasın'), findsOneWidget);
    });

    testWidgets(
      '360dp genişlik + 1.3x textScaler + AÇIK temada (Giriş yap butonuyla '
      'birlikte) taşma olmaz',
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
            child: wrap(
              GuestBanner(
                authService: fakeAuthService(),
                dismissed: false,
                onConnectTap: () {},
                onDismiss: () {},
              ),
              theme: AppTheme.light,
            ),
          ),
        );
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(find.textContaining('Misafir moddasın'), findsOneWidget);
        expect(
          find.byKey(const Key('guestBannerSignInButton')),
          findsOneWidget,
        );
      },
    );

    // Saha bulgusu (19 Ağu): "Giriş yap" butonu eklenince eski uzun metin
    // ("... Google ile bağla, güvenceye al") 2 satıra sığmayıp kırpılıyordu
    // — metin kısaltıldı. Bu test yalnız RenderFlex taşmasını değil, metnin
    // ELLIPSIS'e düşmeden TAM göründüğünü de doğrular (didExceedMaxLines).
    for (final locale in const [Locale('tr'), Locale('en')]) {
      testWidgets(
        '360dp genişlik + 1.3x textScaler (${locale.languageCode}): taşma yok '
        've şerit metni kırpılmadan tam görünür',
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
                locale: locale,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                theme: AppTheme.light,
                home: Scaffold(
                  body: GuestBanner(
                    authService: fakeAuthService(),
                    dismissed: false,
                    onConnectTap: () {},
                    onDismiss: () {},
                  ),
                ),
              ),
            ),
          );
          await tester.pump();

          expect(tester.takeException(), isNull);

          final bannerTextFinder = find.textContaining(
            locale.languageCode == 'tr' ? 'Misafir moddasın' : 'Guest mode',
          );
          expect(bannerTextFinder, findsOneWidget);
          final paragraph = tester.renderObject<RenderParagraph>(
            bannerTextFinder,
          );
          expect(
            paragraph.didExceedMaxLines,
            isFalse,
            reason: 'Şerit metni ellipsis ile kırpılmamalı — tamamı görünmeli',
          );
        },
      );
    }

    testWidgets(
      '"Giriş yap" butonuna dokununca onConnectTap tetiklenir (bug: eskiden '
      'yalnız Profil sekmesine geçiyordu, artık DOĞRUDAN giriş akışını çağırır)',
      (tester) async {
        var connectTapped = false;
        await tester.pumpWidget(
          wrap(
            GuestBanner(
              authService: fakeAuthService(),
              dismissed: false,
              onConnectTap: () => connectTapped = true,
              onDismiss: () {},
            ),
          ),
        );
        await tester.pump();

        expect(
          find.byKey(const Key('guestBannerSignInButton')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('guestBannerSignInButton')));
        await tester.pump();
        expect(connectTapped, isTrue);
      },
    );

    testWidgets(
      'busy: true iken buton yerine yükleniyor göstergesi gösterilir ve '
      'metne dokununca onConnectTap TETİKLENMEZ',
      (tester) async {
        var connectTapped = false;
        await tester.pumpWidget(
          wrap(
            GuestBanner(
              authService: fakeAuthService(),
              dismissed: false,
              onConnectTap: () => connectTapped = true,
              onDismiss: () {},
              busy: true,
            ),
          ),
        );
        await tester.pump();

        expect(find.byKey(const Key('guestBannerSignInButton')), findsNothing);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        await tester.tap(find.textContaining('Misafir moddasın'));
        await tester.pump();
        expect(connectTapped, isFalse);
      },
    );
  });
}
