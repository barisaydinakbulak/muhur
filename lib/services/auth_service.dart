import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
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

/// Kullanıcı Apple giriş panelini iptal ettiğinde fırlatılır — hata değil,
/// akış kontrolü. [GoogleSignInCancelledException] ile aynı rol.
class AppleSignInCancelledException implements Exception {}

/// Apple hesabı zaten başka bir uid'e bağlıyken bağlama denendiğinde
/// fırlatılır — [GoogleAccountInUseException] ile aynı rol. Çağıran taraf
/// [AuthService.signInWithAppleCredential] ile mevcut Apple hesabındaki
/// kasaya geçebilir (anonim kullanıcının o ana kadarki verileri kaybolur).
class AppleAccountInUseException implements Exception {
  final AuthCredential credential;
  const AppleAccountInUseException(this.credential);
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

/// Apple hesap panelini açar; oturum yoksa doğrudan Apple ile giriş yapar,
/// anonim oturum varsa mevcut hesaba bağlar (link) — [_realLinkOrSignIn] ile
/// AYNI karar mantığı (giriş var mı / anonim mi). FARK: Firebase'in
/// `signInWithProvider`/`linkWithProvider` çağrısı OAuth değişimini TEK
/// adımda yapar — `google_sign_in`'deki gibi ayrı bir "hesap seçici" adımı
/// yok, dolayısıyla Google'daki "credential elde et" + "bağla/giriş yap"
/// ikilisi burada ayrı iki enjekte edilebilir fonksiyona BÖLÜNEMEZ; tek
/// fonksiyon olarak enjekte edilir (bkz. [AuthService] alanı
/// `_appleSignInOrLink`). Ayrı bir `sign_in_with_apple` paketi GEREKMEZ —
/// Firebase'in yerel `AppleAuthProvider` akışı yeterli (iOS'ta native Apple
/// paneli, App Store Guideline 4.8 şartını karşılar).
Future<AuthUserInfo> _realAppleSignInOrLink() async {
  final provider = AppleAuthProvider()
    ..addScope('email')
    ..addScope('name');
  final current = FirebaseAuth.instance.currentUser;
  try {
    final result = current == null
        ? await FirebaseAuth.instance.signInWithProvider(provider)
        : await current.linkWithProvider(provider);
    return _toInfo(result.user)!;
  } on FirebaseAuthException catch (e) {
    if (e.code == 'credential-already-in-use') {
      final cred = e.credential;
      if (cred == null) rethrow;
      throw AppleAccountInUseException(cred);
    }
    const cancelCodes = {
      'canceled',
      'web-context-canceled',
      'popup-closed-by-user',
    };
    if (cancelCodes.contains(e.code)) {
      throw AppleSignInCancelledException();
    }
    rethrow;
  }
}

/// Sunucudaki `deleteAccount` callable'ını çağırır (Storage + Firestore +
/// Auth kaydını siler — bkz. functions/src/deleteAccount.ts). Fonksiyon
/// hangi uid'i sileceğine YALNIZ kendi `request.auth.uid`'inden karar verir;
/// istemci tarafında ayrıca bir uid göndermek gerekmez/mümkün değildir.
Future<void> _realDeleteAccountCall() async {
  final functions = FirebaseFunctions.instanceFor(region: 'europe-west1');
  await functions.httpsCallable('deleteAccount').call<Object?>();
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
  final Future<AuthUserInfo> Function() _appleSignInOrLink;
  final Future<AuthUserInfo> Function(AuthCredential) _signInWithCredential;
  final Future<void> Function() _signOutGoogle;
  final AuthUserInfo? Function()? _getCurrentUser;
  final Stream<AuthUserInfo?> Function()? _watchAuthState;
  final Future<void> Function() _deleteAccountCall;

  /// [signOut] ÖNCE oturumu kapatır (`null`) HEMEN ARDINDAN yeni bir anonim
  /// oturum açar (uygulama her zaman çalışır kalsın diye). Bu iki olay
  /// arasındaki `null` penceresi, ağ/cihaz yavaşsa `main.dart`'taki
  /// debounce'un (450ms) kapsayabileceğinden çok daha uzun sürebilir (gerçek
  /// cihazda ~4sn gözlendi) — o pencerede [WelcomeScreen]'in tam "Google ile
  /// devam et" CTA'sını göstermek yanlış: kullanıcı sanki tekrar giriş
  /// yapması gerekiyormuş hisseder, oysa bu her zaman otomatik olacak bir
  /// yeniden-giriş.
  ///
  /// [signOut] çağrıldığı AN `true` olur; yeni oturum (anonim ya da Google)
  /// arayüzde gerçekten görünür hale gelene kadar `true` kalır — `main.dart`
  /// bu süre boyunca [WelcomeScreen] yerine nötr bir yükleniyor göstergesi
  /// gösterir. Kapatma sorumluluğu bilerek `main.dart`'a bırakıldı (bkz.
  /// `_AppBootstrapState`): yalnız [signOut] içinde `signInAnonymously()`
  /// tamamlanır tamamlanmaz kapatılsaydı, debounce'un stream'e o olayı
  /// yansıtması için gereken ek 450ms'lik pencerede tekrar (kısaca)
  /// [WelcomeScreen] görünürdü — tam çözülmeye çalışılan sorunun küçük bir
  /// tekrarı. `signInAnonymously()` tamamen BAŞARISIZ olursa (ör. ağ hatası)
  /// bayrak burada `false`'a çekilir — kullanıcı sonsuza dek yükleniyor
  /// ekranında kilitli kalmasın, gerçek [WelcomeScreen] üzerinden elle
  /// tekrar deneyebilsin.
  final ValueNotifier<bool> awaitingPostSignOutReauth = ValueNotifier<bool>(
    false,
  );

  AuthService({
    FirebaseAuth? auth,
    Future<AuthCredential> Function()? obtainGoogleCredential,
    Future<AuthUserInfo> Function(AuthCredential)? linkOrSignIn,
    Future<AuthUserInfo> Function()? appleSignInOrLink,
    Future<AuthUserInfo> Function(AuthCredential)? signInWithCredential,
    Future<void> Function()? signOutGoogle,
    AuthUserInfo? Function()? getCurrentUser,
    Stream<AuthUserInfo?> Function()? watchAuthState,
    Future<void> Function()? deleteAccountCall,
  }) : _authOverride = auth,
       _obtainGoogleCredential =
           obtainGoogleCredential ?? _realObtainGoogleCredential,
       _linkOrSignIn = linkOrSignIn ?? _realLinkOrSignIn,
       _appleSignInOrLink = appleSignInOrLink ?? _realAppleSignInOrLink,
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
       _deleteAccountCall = deleteAccountCall ?? _realDeleteAccountCall,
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

  /// Apple hesap panelini açar; oturum yoksa doğrudan giriş yapar, anonim
  /// oturumda ise mevcut hesaba bağlar — [continueWithGoogle] ile AYNI karar
  /// mantığı (bkz. [_realAppleSignInOrLink] belgesi: farkı tek enjekte
  /// edilebilir fonksiyon olması). Kullanıcı paneli iptal ederse
  /// [AppleSignInCancelledException], Apple hesabı başka bir uid'e bağlıysa
  /// [AppleAccountInUseException] fırlatır.
  Future<AuthUserInfo> continueWithApple() => _appleSignInOrLink();

  /// [AppleAccountInUseException] sonrası kullanıcı "mevcut hesaba geç"
  /// derse çağrılır. Anonim kullanıcının o ana kadarki verileri kaybolur.
  ///
  /// [signInWithGoogleCredential]'ın aksine credential tükenmişse (ör.
  /// `invalid-credential`) YENİDEN DENEME yapılmaz: Apple'ın
  /// `signInWithProvider` akışı, Google'daki gibi "hesap seçiciyi aç, taze
  /// credential al" adımını ayrı sunmuyor (bkz. [_realAppleSignInOrLink]) —
  /// tükenirse çağıran taraf kullanıcıya "Apple ile devam et"i yeniden
  /// başlatmasını söylemeli.
  Future<AuthUserInfo> signInWithAppleCredential(AuthCredential credential) {
    return _signInWithCredential(credential);
  }

  /// "Şimdilik atla" — anonim oturumla devam eder.
  Future<AuthUserInfo> continueAnonymously() async {
    final result = await _auth.signInAnonymously();
    return _toInfo(result.user)!;
  }

  /// Google oturumunu ve Firebase oturumunu kapatır, ardından uygulamanın
  /// her zaman çalışır durumda kalması için otomatik yeni bir anonim
  /// oturum açar. Bu akış boyunca [awaitingPostSignOutReauth] `true`'dur
  /// (bkz. alan belgesi) — arayüz o bayrağa bakarak ara `null` durumunda
  /// [WelcomeScreen] yerine yükleniyor göstergesi gösterir.
  Future<void> signOut() async {
    awaitingPostSignOutReauth.value = true;
    try {
      await _signOutGoogle();
      await _auth.signOut();
      await _auth.signInAnonymously();
    } catch (_) {
      // Otomatik yeniden-giriş başarısız oldu — kullanıcıyı sonsuz
      // yükleniyor ekranında bırakmamak için bayrağı burada kapat, gerçek
      // WelcomeScreen'e düşsün (elle "Şimdilik atla"/Google ile tekrar
      // dener). Başarı durumunda bayrağı KAPATMIYORUZ — bkz. field belgesi.
      awaitingPostSignOutReauth.value = false;
      rethrow;
    }
  }

  /// Hesabı ve TÜM kasa verisini kalıcı olarak siler. Sunucudaki
  /// `deleteAccount` Cloud Function'ını çağırır (Storage + Firestore + Auth
  /// kaydını temizler — hangi uid'in silineceğine sunucu YALNIZ kendi
  /// `request.auth.uid`'inden karar verir), ardından yerel oturumu
  /// [signOut] ile kapatır (uygulama her zaman çalışır kalsın diye otomatik
  /// yeni bir anonim oturum açılır).
  ///
  /// Sunucu çağrısı hata verirse bu metot hatayı OLDUĞU GİBİ fırlatır ve
  /// [signOut] hiç ÇAĞRILMAZ — böylece bir hata durumunda kullanıcı hâlâ
  /// giriş yapmış sayılır ve "silindi" sanıp yanlış bilgilenmez; çağıran
  /// taraf (bkz. ProfileScreen) tekrar deneme imkânı sunmalı.
  Future<void> deleteAccount() async {
    await _deleteAccountCall();
    await signOut();
  }
}
