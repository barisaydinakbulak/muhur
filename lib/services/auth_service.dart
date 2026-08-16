import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart' as gsi;

/// Kullanıcı Google hesap seçiciyi iptal ettiğinde fırlatılır — hata değil,
/// akış kontrolü.
class GoogleSignInCancelledException implements Exception {}

/// Google hesabı zaten başka bir uid'e bağlıyken bağlama denendiğinde
/// fırlatılır. Çağıran taraf kullanıcıya seçim sunmalı: vazgeç, ya da
/// [credential] ile [AuthService.signInWithGoogleCredential] çağırıp mevcut
/// Google hesabındaki kasaya geç — bu, anonim kullanıcının o ana kadarki
/// verilerinin kaybolacağı anlamına gelir.
class GoogleAccountInUseException implements Exception {
  final AuthCredential credential;
  const GoogleAccountInUseException(this.credential);
}

/// Ekranların ihtiyaç duyduğu minimal kullanıcı bilgisi — gerçek [User]
/// nesnesini servis sınırının dışında tutar; böylece [AuthService]'in
/// dallanma mantığı gerçek Firebase'e dokunmadan sahte fonksiyonlarla test
/// edilebilir.
class AuthUserInfo {
  final String uid;
  final bool isAnonymous;
  final String? displayName;
  final String? email;
  final String? photoUrl;

  const AuthUserInfo({
    required this.uid,
    required this.isAnonymous,
    this.displayName,
    this.email,
    this.photoUrl,
  });
}

AuthUserInfo? _toInfo(User? user) {
  if (user == null) return null;
  return AuthUserInfo(
    uid: user.uid,
    isAnonymous: user.isAnonymous,
    displayName: user.displayName,
    email: user.email,
    photoUrl: user.photoURL,
  );
}

bool _googleInitialized = false;

Future<void> _ensureGoogleInitialized() async {
  if (_googleInitialized) return;
  await gsi.GoogleSignIn.instance.initialize();
  _googleInitialized = true;
}

/// Google hesap seçiciyi açar ve dönen kimliği Firebase [AuthCredential]'a
/// çevirir. İptal edilirse [GoogleSignInCancelledException] fırlatır.
Future<AuthCredential> _realObtainGoogleCredential() async {
  await _ensureGoogleInitialized();
  try {
    final account = await gsi.GoogleSignIn.instance.authenticate();
    return GoogleAuthProvider.credential(
      idToken: account.authentication.idToken,
    );
  } on gsi.GoogleSignInException catch (e) {
    if (e.code == gsi.GoogleSignInExceptionCode.canceled) {
      throw GoogleSignInCancelledException();
    }
    rethrow;
  }
}

/// Oturum yoksa doğrudan Google ile giriş yapar; anonim oturum varsa ona
/// bağlar (link) — böylece yeni hesap AÇILMAZ, mevcut kasa verisi korunur.
/// Google hesabı başka bir uid'e bağlıysa [GoogleAccountInUseException]
/// fırlatır.
Future<AuthUserInfo> _realLinkOrSignIn(AuthCredential credential) async {
  final current = FirebaseAuth.instance.currentUser;
  if (current == null) {
    final result = await FirebaseAuth.instance.signInWithCredential(credential);
    return _toInfo(result.user)!;
  }
  try {
    final result = await current.linkWithCredential(credential);
    return _toInfo(result.user)!;
  } on FirebaseAuthException catch (e) {
    if (e.code == 'credential-already-in-use') {
      // ÖNEMLİ: link denemesi eldeki tek seferlik idToken'ı tüketmiş
      // olabilir. Firebase bu hatayla birlikte giriş için geçerli GÜNCEL
      // credential'ı döndürür (e.credential) — geçiş onun üzerinden yapılmalı.
      throw GoogleAccountInUseException(e.credential ?? credential);
    }
    rethrow;
  }
}

/// Kimlik doğrulama iş mantığı: ilk açılışta/anonim hesapta Google ile
/// giriş, hesap çakışması çözümü, çıkış+otomatik yeni anonim oturum.
///
/// Gerçek Firebase/Google SDK çağrıları enjekte edilebilir fonksiyonların
/// arkasına saklanır — dallanma mantığı (bağlama başarılı / hesap zaten
/// kullanımda / iptal) sahte fonksiyonlarla birim testte doğrulanabilir.
class AuthService {
  // Gerçek [FirebaseAuth.instance] yalnız ilk gerçek kullanımda (lazy)
  // okunur — böylece testler, override edilmeyen üyelere hiç dokunmadığı
  // sürece Firebase.initializeApp() olmadan da AuthService oluşturabilir.
  final FirebaseAuth? _authOverride;
  FirebaseAuth get _auth => _authOverride ?? FirebaseAuth.instance;

  final Future<AuthCredential> Function() _obtainGoogleCredential;
  final Future<AuthUserInfo> Function(AuthCredential) _linkOrSignIn;
  final Future<AuthUserInfo> Function(AuthCredential) _signInWithCredential;
  final Future<void> Function() _signOutGoogle;
  final AuthUserInfo? Function()? _getCurrentUser;
  final Stream<AuthUserInfo?> Function()? _watchAuthState;

  AuthService({
    FirebaseAuth? auth,
    Future<AuthCredential> Function()? obtainGoogleCredential,
    Future<AuthUserInfo> Function(AuthCredential)? linkOrSignIn,
    Future<AuthUserInfo> Function(AuthCredential)? signInWithCredential,
    Future<void> Function()? signOutGoogle,
    AuthUserInfo? Function()? getCurrentUser,
    Stream<AuthUserInfo?> Function()? watchAuthState,
  }) : _authOverride = auth,
       _obtainGoogleCredential =
           obtainGoogleCredential ?? _realObtainGoogleCredential,
       _linkOrSignIn = linkOrSignIn ?? _realLinkOrSignIn,
       _signInWithCredential =
           signInWithCredential ??
           ((credential) async {
             final result = await FirebaseAuth.instance.signInWithCredential(
               credential,
             );
             return _toInfo(result.user)!;
           }),
       _signOutGoogle =
           signOutGoogle ?? (() => gsi.GoogleSignIn.instance.signOut()),
       // Field adları private olduğundan (dış API'de public isimler
       // kullanılsın diye) initializing formal kullanılamıyor.
       // ignore: prefer_initializing_formals
       _getCurrentUser = getCurrentUser,
       // ignore: prefer_initializing_formals
       _watchAuthState = watchAuthState;

  /// Şu anki kullanıcı — henüz hiç oturum açılmadıysa `null`.
  AuthUserInfo? get currentUser =>
      _getCurrentUser != null ? _getCurrentUser() : _toInfo(_auth.currentUser);

  /// Oturum durumu değiştikçe (giriş, bağlama, çıkış) yayın yapar.
  Stream<AuthUserInfo?> authStateChanges() => _watchAuthState != null
      ? _watchAuthState()
      : _auth.userChanges().map(_toInfo);

  /// Google hesap seçiciyi açar; ilk açılışta (oturum yokken) doğrudan
  /// giriş yapar, anonim oturumda ise mevcut hesaba bağlar. Kullanıcı
  /// seçiciyi iptal ederse [GoogleSignInCancelledException], Google hesabı
  /// başka bir uid'e bağlıysa [GoogleAccountInUseException] fırlatır.
  Future<AuthUserInfo> continueWithGoogle() async {
    final credential = await _obtainGoogleCredential();
    return _linkOrSignIn(credential);
  }

  /// [GoogleAccountInUseException] sonrası kullanıcı "mevcut hesaba geç"
  /// derse çağrılır. Anonim kullanıcının o ana kadarki verileri kaybolur.
  ///
  /// Eldeki credential geçersiz/tüketilmiş çıkarsa (tek seferlik idToken),
  /// hesap seçiciyi yeniden açıp taze bir credential ile bir kez daha dener —
  /// kullanıcı "kasama geç" dedikten sonra boş kasada bırakılmaz.
  Future<AuthUserInfo> signInWithGoogleCredential(
    AuthCredential credential,
  ) async {
    try {
      return await _signInWithCredential(credential);
    } on FirebaseAuthException catch (e) {
      const retryable = {'invalid-credential', 'user-mismatch'};
      if (!retryable.contains(e.code)) rethrow;
      final fresh = await _obtainGoogleCredential();
      return _signInWithCredential(fresh);
    }
  }

  /// "Şimdilik atla" — anonim oturumla devam eder.
  Future<AuthUserInfo> continueAnonymously() async {
    final result = await _auth.signInAnonymously();
    return _toInfo(result.user)!;
  }

  /// Google oturumunu ve Firebase oturumunu kapatır, ardından uygulamanın
  /// her zaman çalışır durumda kalması için otomatik yeni bir anonim
  /// oturum açar.
  Future<void> signOut() async {
    await _signOutGoogle();
    await _auth.signOut();
    await _auth.signInAnonymously();
  }
}
