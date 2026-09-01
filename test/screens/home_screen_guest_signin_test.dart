import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/core/feature_flags.dart';
import 'package:muhur/data/product_repository.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/home_screen.dart';
import 'package:muhur/screens/profile_screen.dart';
import 'package:muhur/services/auth_service.dart';

/// Kasa ekranı (kök rota) tek başına ürün içermez — misafir şeridi
/// senaryosu ürün sayısından bağımsız çalışır.
class _EmptyRepository implements ProductRepository {
  const _EmptyRepository();

  @override
  Stream<List<Product>> watchProducts() => Stream.value(const []);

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

class _CredentialFake extends AuthCredential {
  const _CredentialFake()
    : super(providerId: 'google.com', signInMethod: 'google.com');
}

void main() {
  tearDown(() {
    FeatureFlags.debugAppleSignInOverride = null;
  });

  group('Kasa ekranındaki misafir şeridi — "Giriş yap" butonu', () {
    testWidgets(
      'seçim sayfasını açar (Profil sekmesine geçmez), Google seçilince '
      'DOĞRUDAN o giriş akışını başlatır — bkz. saha bildirimi: eskiden '
      'yalnız sekme değiştiriyordu',
      (tester) async {
        var linkCalled = false;
        final service = AuthService(
          getCurrentUser: () =>
              const AuthUserInfo(uid: 'anon-1', isAnonymous: true),
          watchAuthState: () => Stream.value(
            const AuthUserInfo(uid: 'anon-1', isAnonymous: true),
          ),
          obtainGoogleCredential: () async => const _CredentialFake(),
          linkOrSignIn: (c) async {
            linkCalled = true;
            return const AuthUserInfo(
              uid: 'anon-1',
              isAnonymous: false,
              email: 'baris@example.com',
            );
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: HomeScreen(
              repository: const _EmptyRepository(),
              uid: 'anon-1',
              authService: service,
            ),
          ),
        );
        await tester.pump();

        expect(
          find.byKey(const Key('guestBannerSignInButton')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('guestBannerSignInButton')));
        await tester.pumpAndSettle();

        // Seçim sayfası açıldı, giriş henüz BAŞLAMADI.
        expect(linkCalled, isFalse);
        expect(find.text('Google ile bağlan'), findsOneWidget);

        await tester.tap(find.text('Google ile bağlan'));
        // pumpAndSettle kullanılmıyor: buton meşgulken gösterilen
        // CircularProgressIndicator süresiz döner (bkz. profile_screen_test.dart
        // içindeki aynı gerekçe).
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(linkCalled, isTrue);
        // Hâlâ Kasa sekmesindeyiz — eski davranış (yalnız sekme değiştirme)
        // ile karışmasın diye Profil ekranının içeriği YOK.
        expect(find.byType(ProfileScreen), findsNothing);
        expect(
          find.textContaining('Google hesabınıza bağlandı'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'appleSignInEnabled AÇIKKEN seçim sayfası Apple\'ı da Google ile EŞİT '
      'ağırlıkta sunar — saha bulgusu (2026-08-31): eskiden bu buton '
      'DOĞRUDAN Google\'a gidiyordu, Apple hiç sunulmuyordu (Guideline 4.8 '
      'ihlali riski)',
      (tester) async {
        FeatureFlags.debugAppleSignInOverride = true;
        var appleCalled = false;
        final service = AuthService(
          getCurrentUser: () =>
              const AuthUserInfo(uid: 'anon-1', isAnonymous: true),
          watchAuthState: () => Stream.value(
            const AuthUserInfo(uid: 'anon-1', isAnonymous: true),
          ),
          appleSignInOrLink: () async {
            appleCalled = true;
            throw AppleSignInCancelledException();
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: HomeScreen(
              repository: const _EmptyRepository(),
              uid: 'anon-1',
              authService: service,
            ),
          ),
        );
        await tester.pump();

        await tester.tap(find.byKey(const Key('guestBannerSignInButton')));
        await tester.pumpAndSettle();

        expect(find.text('Google ile bağlan'), findsOneWidget);
        expect(find.text('Apple ile bağlan'), findsOneWidget);

        await tester.tap(find.text('Apple ile bağlan'));
        await tester.pump();

        expect(appleCalled, isTrue);
      },
    );
  });
}
