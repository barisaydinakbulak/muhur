import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/services/auth_service.dart';

// Regresyon: kullanılmış (tek seferlik) Google credential'ı ile "kasama geç"
// denemesi invalid-credential ile düşerse, hesap seçici yeniden açılıp taze
// credential ile bir kez daha denenmeli — kullanıcı boş kasada bırakılmamalı.
void main() {
  final staleCredential = GoogleAuthProvider.credential(idToken: 'stale');
  final freshCredential = GoogleAuthProvider.credential(idToken: 'fresh');
  const linkedUser = AuthUserInfo(uid: 'google-uid', isAnonymous: false);

  test(
    'tüketilmiş credential sonrası taze credential ile yeniden dener',
    () async {
      var obtainCalls = 0;
      final attempted = <AuthCredential>[];

      final service = AuthService(
        obtainGoogleCredential: () async {
          obtainCalls++;
          return freshCredential;
        },
        signInWithCredential: (credential) async {
          attempted.add(credential);
          if (credential == staleCredential) {
            throw FirebaseAuthException(code: 'invalid-credential');
          }
          return linkedUser;
        },
      );

      final result = await service.signInWithGoogleCredential(staleCredential);

      expect(result.uid, 'google-uid');
      expect(obtainCalls, 1);
      expect(attempted, [staleCredential, freshCredential]);
    },
  );

  test('kalıcı hatalarda (ör. ağ) yeniden denemez, hatayı yükseltir', () async {
    var obtainCalls = 0;
    final service = AuthService(
      obtainGoogleCredential: () async {
        obtainCalls++;
        return freshCredential;
      },
      signInWithCredential: (credential) async {
        throw FirebaseAuthException(code: 'network-request-failed');
      },
    );

    await expectLater(
      service.signInWithGoogleCredential(staleCredential),
      throwsA(isA<FirebaseAuthException>()),
    );
    expect(obtainCalls, 0);
  });
}
