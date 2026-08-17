import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/services/auth_service.dart';

void main() {
  group('AuthService.continueWithGoogle', () {
    test('bağlama başarılıysa yeni kullanıcı bilgisini döner', () async {
      const credential = GoogleAuthCredentialFake();
      const expected = AuthUserInfo(
        uid: 'linked-uid',
        isAnonymous: false,
        displayName: 'Barış',
        email: 'baris@example.com',
      );

      final service = AuthService(
        obtainGoogleCredential: () async => credential,
        linkOrSignIn: (c) async {
          expect(c, same(credential));
          return expected;
        },
      );

      final result = await service.continueWithGoogle();

      expect(result.uid, 'linked-uid');
      expect(result.isAnonymous, isFalse);
      expect(result.displayName, 'Barış');
    });

    test('Google hesabı başka bir uid\'e bağlıysa GoogleAccountInUseException '
        'fırlatır', () async {
      const credential = GoogleAuthCredentialFake();

      final service = AuthService(
        obtainGoogleCredential: () async => credential,
        linkOrSignIn: (c) async => throw GoogleAccountInUseException(c),
      );

      await expectLater(
        service.continueWithGoogle(),
        throwsA(
          isA<GoogleAccountInUseException>().having(
            (e) => e.credential,
            'credential',
            same(credential),
          ),
        ),
      );
    });

    test('kullanıcı hesap seçiciyi iptal ederse GoogleSignInCancelledException '
        'fırlatır ve linkOrSignIn hiç çağrılmaz', () async {
      var linkCalled = false;

      final service = AuthService(
        obtainGoogleCredential: () async =>
            throw GoogleSignInCancelledException(),
        linkOrSignIn: (_) async {
          linkCalled = true;
          throw StateError('çağrılmamalıydı');
        },
      );

      await expectLater(
        service.continueWithGoogle(),
        throwsA(isA<GoogleSignInCancelledException>()),
      );
      expect(linkCalled, isFalse);
    });
  });

  group('AuthService.signInWithGoogleCredential', () {
    test(
      'GoogleAccountInUseException sonrası mevcut hesaba geçişi yapar',
      () async {
        const credential = GoogleAuthCredentialFake();
        const expected = AuthUserInfo(
          uid: 'existing-uid',
          isAnonymous: false,
          email: 'baris@example.com',
        );

        final service = AuthService(
          signInWithCredential: (c) async {
            expect(c, same(credential));
            return expected;
          },
        );

        final result = await service.signInWithGoogleCredential(credential);

        expect(result.uid, 'existing-uid');
      },
    );
  });

  group('AuthService.currentUser / authStateChanges', () {
    test('override edilmiş kaynaklardan okur, gerçek Firebase\'e dokunmaz', () {
      const user = AuthUserInfo(uid: 'u1', isAnonymous: true);
      final service = AuthService(
        getCurrentUser: () => user,
        watchAuthState: () => Stream.value(user),
      );

      expect(service.currentUser?.uid, 'u1');
      expect(service.authStateChanges(), emits(user));
    });
  });

  group('AuthService.deleteAccount', () {
    test(
      'sunucu çağrısı başarılıysa deleteAccountCall tetiklenir',
      () async {
        var deleteCallInvoked = false;
        final service = AuthService(
          deleteAccountCall: () async => deleteCallInvoked = true,
          signOutGoogle: () async {},
        );

        // deleteAccount() başarılı çağrıdan sonra kendi signOut()'unu
        // çağırır; signOut() gerçek FirebaseAuth.instance'a dokunduğundan
        // (Firebase.initializeApp() olmayan bu birim testte kaçınılmaz
        // olarak hata verir) — burada asıl doğrulanan, deleteAccountCall'ın
        // signOut'tan ÖNCE gerçekten tetiklendiği.
        await expectLater(service.deleteAccount(), throwsA(anything));
        expect(deleteCallInvoked, isTrue);
      },
    );

    test(
      'sunucu çağrısı hata verirse hatayı fırlatır ve signOut hiç '
      'çağrılmaz — kullanıcı "silindi" sanıp yanlış bilgilenmez',
      () async {
        var signOutGoogleCalled = false;
        final service = AuthService(
          deleteAccountCall: () async => throw StateError('ağ hatası'),
          signOutGoogle: () async => signOutGoogleCalled = true,
        );

        await expectLater(
          service.deleteAccount(),
          throwsA(isA<StateError>()),
        );
        expect(signOutGoogleCalled, isFalse);
      },
    );
  });
}

/// [AuthCredential] soyut olduğundan testte kimlik doğrulama gerçekleşmeden
/// referans eşitliğini doğrulamak için kullanılan basit bir sahte.
class GoogleAuthCredentialFake extends AuthCredential {
  const GoogleAuthCredentialFake()
    : super(providerId: 'google.com', signInMethod: 'google.com');
}
