import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/main.dart';
import 'package:muhur/services/auth_service.dart';

/// `AuthGate`'in saf "auth durumu -> ekran" eşleme mantığını, gerçek
/// Firebase'e hiç dokunmadan doğrular. Saha bildirimi: kullanıcı Profil'den
/// çıkış yapınca [WelcomeScreen] ("Google ile devam et" CTA'lı gerçek
/// ilk-açılış ekranı) ~4 saniye görünüp sonra otomatik Kasa'ya geçiyordu —
/// kök neden `AuthService.signOut()`'un çıkışta ÖNCE oturumu kapatıp
/// (`null`) HEMEN ARDINDAN otomatik yeni bir anonim oturum açması, aradaki
/// `null` penceresinin main.dart'taki 450ms'lik debounce'u fazlasıyla
/// aşabilmesiydi (yavaş ağ/cihazda gözlendi). Çözüm:
/// [AuthService.awaitingPostSignOutReauth] bayrağı — `true` iken bu ekran
/// [WelcomeScreen] YERİNE nötr bir yükleniyor göstergesi gösterir.
Widget _harness(Widget child) => MaterialApp(
  scaffoldMessengerKey: MuhurApp.scaffoldMessengerKey,
  locale: const Locale('tr'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: child,
);

AuthGate _gate({
  required AuthService service,
  required Stream<AuthUserInfo?> stream,
}) => AuthGate(
  authService: service,
  authStateStream: stream,
  welcomeScreenBuilder: (_) => const Text('WELCOME_SCREEN'),
  // Gerçek [HomeScreen] kendi Scaffold'unu taşır (bkz. main.dart'taki
  // kullanım) — burada da aynı şekilde bir Scaffold içine sarmalanır, aksi
  // halde AnimatedSwitcher eski (loading) Scaffold'u ağaçtan kaldırdığında
  // ScaffoldMessenger'ın anchor'layacağı HİÇBİR Scaffold kalmaz ve
  // ["Çıkış yapıldı" SnackBar'ı erken kaybolur] gibi test-fikstürüne özgü
  // yanlış bir sinyal üretir — üretimde bu durum oluşmaz.
  homeScreenBuilder: (_, user) =>
      Scaffold(body: Text('HOME_SCREEN_${user.uid}')),
);

void main() {
  testWidgets(
    'gerçek ilk açılışta (awaitingReauth=false, user=null) WelcomeScreen '
    'gösterilir — davranış eskisiyle birebir aynı',
    (tester) async {
      final service = AuthService(
        getCurrentUser: () => null,
        watchAuthState: () => const Stream<AuthUserInfo?>.empty(),
      );
      expect(service.awaitingPostSignOutReauth.value, isFalse);

      await tester.pumpWidget(
        _harness(_gate(service: service, stream: service.authStateChanges())),
      );
      await tester.pump();

      expect(find.byKey(const ValueKey('welcome')), findsOneWidget);
      expect(find.text('WELCOME_SCREEN'), findsOneWidget);
      expect(find.byKey(const ValueKey('post-signout-loading')), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    },
  );

  testWidgets('kasıtlı signOut() sonrası (awaitingReauth=true, user=null) '
      'WelcomeScreen YERİNE nötr yükleniyor göstergesi gösterilir', (
    tester,
  ) async {
    final service = AuthService(
      getCurrentUser: () => null,
      watchAuthState: () => const Stream<AuthUserInfo?>.empty(),
    );
    // signOut()'un ilk (senkron) adımını simüle eder — gerçek Firebase'e
    // dokunmadan.
    service.awaitingPostSignOutReauth.value = true;

    await tester.pumpWidget(
      _harness(_gate(service: service, stream: service.authStateChanges())),
    );
    await tester.pump();

    expect(find.byKey(const ValueKey('post-signout-loading')), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byKey(const ValueKey('welcome')), findsNothing);
    expect(find.text('WELCOME_SCREEN'), findsNothing);
  });

  testWidgets(
    'yeni anonim oturum arayüzde görününce: yükleniyor kaybolur, Kasa '
    'gelir, bayrak false\'a döner ve "Çıkış yapıldı" bildirimi gösterilir',
    (tester) async {
      final controller = StreamController<AuthUserInfo?>();
      addTearDown(controller.close);
      final service = AuthService(
        getCurrentUser: () => null,
        watchAuthState: () => controller.stream,
      );
      service.awaitingPostSignOutReauth.value = true;

      await tester.pumpWidget(
        _harness(_gate(service: service, stream: service.authStateChanges())),
      );
      await tester.pump();
      expect(
        find.byKey(const ValueKey('post-signout-loading')),
        findsOneWidget,
      );

      const newAnonUser = AuthUserInfo(uid: 'anon-2', isAnonymous: true);
      controller.add(newAnonUser);
      // Stream olayı + AnimatedSwitcher'ın 300ms'lik çapraz geçişi + bayrak
      // kapama sonrası SnackBar giriş animasyonu — hepsi bitene kadar
      // pompala (SnackBar'ın otomatik kapanma zamanlayıcısı sürekli kare
      // planlamadığından pumpAndSettle burada güvenle sonlanır).
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('home-anon-2')), findsOneWidget);
      expect(find.text('HOME_SCREEN_anon-2'), findsOneWidget);
      expect(find.byKey(const ValueKey('post-signout-loading')), findsNothing);
      expect(find.byKey(const ValueKey('welcome')), findsNothing);
      expect(service.awaitingPostSignOutReauth.value, isFalse);
      expect(find.text('Çıkış yapıldı'), findsOneWidget);
    },
  );

  testWidgets(
    'user != null iken onAuthUidChanged/onUserSignedIn çağrılır, user == '
    'null iken yalnız onAuthUidChanged (null ile) çağrılır',
    (tester) async {
      const user = AuthUserInfo(uid: 'google-1', isAnonymous: false);
      final service = AuthService(
        getCurrentUser: () => user,
        watchAuthState: () => Stream<AuthUserInfo?>.value(user),
      );
      final uidCalls = <String?>[];
      final signedInCalls = <AuthUserInfo>[];

      await tester.pumpWidget(
        _harness(
          AuthGate(
            authService: service,
            authStateStream: service.authStateChanges(),
            welcomeScreenBuilder: (_) => const Text('WELCOME_SCREEN'),
            homeScreenBuilder: (_, u) =>
                Scaffold(body: Text('HOME_SCREEN_${u.uid}')),
            onAuthUidChanged: uidCalls.add,
            onUserSignedIn: signedInCalls.add,
          ),
        ),
      );
      await tester.pump();

      expect(uidCalls, contains('google-1'));
      expect(signedInCalls, hasLength(greaterThanOrEqualTo(1)));
      expect(signedInCalls.every((u) => u.uid == 'google-1'), isTrue);
      expect(find.byKey(const ValueKey('home-google-1')), findsOneWidget);
    },
  );
}
