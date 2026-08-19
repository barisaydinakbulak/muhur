import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/services/auth_service.dart';

/// `AuthService.awaitingPostSignOutReauth` bayrağının kendisini test eder —
/// `signOut()` çağrıldığı AN (herhangi bir await beklemeden) senkron olarak
/// `true` olmalı (main.dart'taki AuthGate bunu build sırasında okuyabilsin
/// diye), ve otomatik yeniden-giriş BAŞARISIZ olursa kullanıcıyı sonsuza dek
/// yükleniyor ekranında bırakmamak için `false`'a dönüp hatayı fırlatmalı.
///
/// Başarı durumunda bayrağın KAPANMASI bilerek burada test edilmiyor: o
/// sorumluluk main.dart'taki AuthGate'e ait (yeni oturum arayüzde gerçekten
/// göründüğü an kapatılır) — bkz. `test/auth_gate_test.dart`.
void main() {
  group('AuthService.awaitingPostSignOutReauth', () {
    test('signOut() çağrıldığı anda senkron olarak true olur', () async {
      final service = AuthService(signOutGoogle: () async {});

      expect(service.awaitingPostSignOutReauth.value, isFalse);
      final future = service.signOut();
      // await'ten önce bile true olmalı: signOut() gövdesi ilk `await`'e
      // kadar senkron çalışır (Dart async fonksiyon semantiği).
      expect(service.awaitingPostSignOutReauth.value, isTrue);

      // Gerçek Firebase başlatılmamış test ortamında `_auth.signOut()`
      // kaçınılmaz olarak hata fırlatır (bkz. auth_service_test.dart'taki
      // deleteAccount testleriyle aynı desen) — burada asıl doğrulanan,
      // hatadan SONRA bayrağın false'a dönmesi.
      await expectLater(future, throwsA(anything));
      expect(service.awaitingPostSignOutReauth.value, isFalse);
    });

    test(
      'otomatik yeniden-giriş başarısız olursa bayrak false\'a döner (kullanıcı '
      'sonsuza dek yükleniyor ekranında kilitli kalmasın)',
      () async {
        final service = AuthService(
          signOutGoogle: () async => throw StateError('google çıkışı hata'),
        );

        await expectLater(service.signOut(), throwsA(isA<StateError>()));
        expect(service.awaitingPostSignOutReauth.value, isFalse);
      },
    );

    test('yeni AuthService örneğinde varsayılan false\'tur', () {
      final service = AuthService();
      expect(service.awaitingPostSignOutReauth.value, isFalse);
    });
  });
}
