import 'package:muhur/services/auth_service.dart';

/// Testlerde gerçek Firebase/Google SDK'sına hiç dokunmadan kullanılabilecek
/// bir [AuthService] üretir. Varsayılan olarak oturumsuz (misafir) durumu
/// simüle eder; [user] verilirse o kullanıcı oturumdaymış gibi davranır.
AuthService fakeAuthService({AuthUserInfo? user}) {
  return AuthService(
    getCurrentUser: () => user,
    watchAuthState: () => Stream<AuthUserInfo?>.value(user),
    obtainGoogleCredential: () =>
        throw UnimplementedError('fakeAuthService: Google akışı sahte değil'),
    appleSignInOrLink: () =>
        throw UnimplementedError('fakeAuthService: Apple akışı sahte değil'),
    signOutGoogle: () async {},
  );
}
