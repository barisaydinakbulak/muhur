import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/screens/welcome_screen.dart';
import 'package:muhur/services/auth_service.dart';
import 'package:muhur/theme/app_theme.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';

/// Ekrandaki mühür markasının (bkz. assets/brand/seal_petrol.svg) tam olarak
/// tek bir kopyası ve doğru asset yolu ile render edildiğini doğrular —
/// marka(uygulama-içi): geçici Icons.shield_outlined yerine gerçek logo.
void _expectSealMark(WidgetTester tester) {
  final svgFinder = find.byType(SvgPicture);
  expect(svgFinder, findsOneWidget);
  final svg = tester.widget<SvgPicture>(svgFinder);
  final loader = svg.bytesLoader;
  expect(loader, isA<SvgAssetLoader>());
  expect((loader as SvgAssetLoader).assetName, 'assets/brand/seal_petrol.svg');
}

void main() {
  testWidgets('kendi Scaffold\'u vardır, marka ve iki eylem gösterir', (
    tester,
  ) async {
    final service = AuthService(
      getCurrentUser: () => null,
      watchAuthState: () => const Stream<AuthUserInfo?>.empty(),
    );

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: WelcomeScreen(authService: service),
      ),
    );
    await tester.pump();

    expect(find.byType(Scaffold), findsOneWidget);
    expect(find.text('Mühür'), findsOneWidget);
    expect(find.text('Google ile devam et'), findsOneWidget);
    expect(find.text('Şimdilik atla'), findsOneWidget);
    _expectSealMark(tester);
  });

  testWidgets('"Google ile devam et" continueWithGoogle\'ı çağırır', (
    tester,
  ) async {
    var googleCalled = false;
    var anonCalled = false;
    final service = AuthService(
      getCurrentUser: () => null,
      watchAuthState: () => const Stream<AuthUserInfo?>.empty(),
      obtainGoogleCredential: () async {
        googleCalled = true;
        throw GoogleSignInCancelledException();
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: WelcomeScreen(authService: service),
      ),
    );
    await tester.tap(find.text('Google ile devam et'));
    await tester.pumpAndSettle();

    expect(googleCalled, isTrue);
    expect(anonCalled, isFalse);
    // İptal sessizce yutulur — hata snackbar'ı gösterilmez.
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('"Şimdilik atla" anonim devamı tetikler', (tester) async {
    // continueAnonymously enjekte edilebilir değil (gerçek FirebaseAuth'a
    // gider); burada Firebase başlatılmadığı için çağrı hata fırlatır — bu,
    // butonun doğru metodu tetiklediğini ve hatanın yakalanıp snackbar'la
    // gösterildiğini birlikte doğrular.
    final service = AuthService(
      getCurrentUser: () => null,
      watchAuthState: () => const Stream<AuthUserInfo?>.empty(),
    );

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: WelcomeScreen(authService: service),
      ),
    );
    await tester.tap(find.text('Şimdilik atla'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Devam edilemedi'), findsOneWidget);
  });

  testWidgets('360dp genişlikte, 1.3x textScaler ve koyu temada taşma olmadan '
      'render edilir', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = AuthService(
      getCurrentUser: () => null,
      watchAuthState: () => const Stream<AuthUserInfo?>.empty(),
    );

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
          home: WelcomeScreen(authService: service),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Mühür'), findsOneWidget);
    _expectSealMark(tester);
  });
}
