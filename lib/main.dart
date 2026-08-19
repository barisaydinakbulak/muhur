import 'dart:async';
import 'dart:ui';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'data/firestore_product_repository.dart';
import 'data/inbox_repository.dart';
import 'firebase_options.dart';
import 'l10n/generated/app_localizations.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/welcome_screen.dart';
import 'services/auth_service.dart';
import 'services/locale_service.dart';
import 'services/notification_service.dart';
import 'services/onboarding_service.dart';
import 'services/pdf_thumbnail.dart';
import 'services/receipt_document_service.dart';
import 'services/plan_service.dart';
import 'services/revenuecat_service.dart';
import 'services/service_links_service.dart';
import 'services/share_intake_coordinator.dart';
import 'services/share_intent_service.dart';
import 'services/theme_service.dart';
import 'services/warranty_defaults_service.dart';
import 'theme/app_theme.dart';
import 'utils/debounce_stream.dart';
import 'utils/locale_resolver.dart';

void main() {
  runApp(MuhurApp(navigatorKey: GlobalKey<NavigatorState>()));
}

class MuhurApp extends StatelessWidget {
  /// Testlerde Firebase önyüklemesine dokunmadan sabit bir ekran vermek için;
  /// üretimde `null` bırakılır ve [_AppBootstrap] Firebase+anonim oturumu
  /// başlatır.
  final Widget? home;

  /// Bildirime dokununca ilgili ürüne push edebilmek için — yalnız üretim
  /// açılışında ([home] null iken) kullanılır.
  final GlobalKey<NavigatorState>? navigatorKey;

  /// Testler için: cihaz diline VE kullanıcının kayıtlı dil tercihine
  /// bakılmaksızın locale'i sabitler (Flutter test ortamının varsayılan dili
  /// genelde `en`, TR metin bekleyen testler bunu verir). Üretimde `null`
  /// bırakılır — sırayla [LocaleService.localeNotifier] (profildeki elle
  /// seçim), o da `null` ise [localeListResolutionCallback] devreye girer.
  final Locale? locale;

  const MuhurApp({super.key, this.home, this.navigatorKey, this.locale});

  @override
  Widget build(BuildContext context) {
    // Tema tercihi (Sistem/Açık/Koyu) [ThemeService.modeNotifier] üzerinden
    // canlı dinlenir — profil ekranındaki seçim aradaki widget ağacına
    // (HomeScreen, tab geçişleri) hiçbir parametre taşımadan buraya ulaşır.
    // Testlerde (home: verilmişken) notifier hiç değiştirilmez, varsayılan
    // ThemeMode.system'de kalır.
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeService.modeNotifier,
      builder: (context, themeMode, _) {
        // Dil tercihi de aynı desende ([LocaleService.localeNotifier]) canlı
        // dinlenir: profildeki "DİL" kartındaki seçim buraya ulaşır. Değer
        // `null` iken (cihaz dili) MaterialApp.locale null kalır ve karar
        // aşağıdaki localeListResolutionCallback'e düşer.
        return ValueListenableBuilder<Locale?>(
          valueListenable: LocaleService.localeNotifier,
          builder: (context, selectedLocale, _) => MaterialApp(
            navigatorKey: navigatorKey,
            title: 'Mühür',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: themeMode,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            // Öncelik: testlerin sabitlediği [locale] > kullanıcının
            // profilden seçtiği dil > (ikisi de null ise) cihaz dili.
            locale: locale ?? selectedLocale,
            // Cihaz dil listesinde (öncelik sırası ne olursa olsun) `tr` var mı
            // diye bakılır; varsa TR, yoksa (boş/null dahil) EN. Flutter'ın
            // öntanımlı çözümleyicisi eşleşme yoksa `supportedLocales`'teki İLK
            // locale'e düşer (alfabetik: en) — bu yüzden burada elle karar
            // veriyoruz, listedeki sıraya bağlı kalmıyoruz. Yukarıdaki `locale`
            // set edilmişse (testlerde ya da kullanıcı elle dil seçmişse) bu
            // geri çağırım hiç çağrılmaz. Mantık test edilebilir saf fonksiyon
            // olarak `utils/locale_resolver.dart`'ta.
            localeListResolutionCallback: (deviceLocales, supported) =>
                resolveAppLocale(deviceLocales),
            home:
                home ??
                OnboardingGate(
                  onboardingService: OnboardingService(),
                  builder: (context) =>
                      _AppBootstrap(navigatorKey: navigatorKey),
                ),
          ),
        );
      },
    );
  }
}

/// Açılışta Firebase'i başlatır. Oturum durumuna göre yönlendirir:
/// hiç oturum yoksa (gerçek ilk açılış) [WelcomeScreen], varsa (anonim veya
/// Google) doğrudan [HomeScreen]. Auth akışındaki her değişikliği
/// ([WelcomeScreen]'deki "Google ile devam et"/"Şimdilik atla" dahil) dinler
/// ve otomatik geçiş yapar. Firebase başlatma başarısız olursa uygulama
/// çökmez; kısa bir hata ekranı gösterilir.
class _AppBootstrap extends StatefulWidget {
  final GlobalKey<NavigatorState>? navigatorKey;

  const _AppBootstrap({this.navigatorKey});

  @override
  State<_AppBootstrap> createState() => _AppBootstrapState();
}

class _AppBootstrapState extends State<_AppBootstrap> {
  late final Future<void> _future = _initialize();
  final AuthService _authService = AuthService();

  /// [AuthService.signOut] çıkışta ÖNCE oturumu kapatır (`null`) HEMEN
  /// ARDINDAN yeni bir anonim oturum açar (uygulama her zaman çalışır kalsın
  /// diye — bkz. `auth_service.dart`). Bu iki olay debounce edilmeden
  /// dinlenirse ekran bir anda Karşılama'ya geçip hemen ardından tekrar
  /// Kasa'ya döner: "tak diye çıkıyor" hissi tam olarak bu çifte geçiş.
  /// [debounceStream] ara `null` durumunu yutar, yalnız kalıcı son durum
  /// ekrana yansır. Süre, tipik bir `signInAnonymously()` ağ gidiş-dönüşünü
  /// (~birkaç yüz ms) güvenle kapsayacak ama gerçek Karşılama<->Kasa
  /// geçişlerinde fark edilmeyecek şekilde seçildi.
  late final Stream<AuthUserInfo?> _authStateStream = debounceStream(
    _authService.authStateChanges(),
    const Duration(milliseconds: 450),
  );

  /// E-postadaki PDF/görseli "Paylaş" ile doğrudan Mühür'e alma akışı.
  /// Kullanıcı karşılama ekranındaysa paylaşım burada bekletilir, oturum
  /// açılınca Kasa ekranına iletilir.
  final ShareIntakeCoordinator _shareCoordinator = ShareIntakeCoordinator(
    shareIntentService: ShareIntentService(),
  );

  @override
  void initState() {
    super.initState();
    // Firebase'e bağlı DEĞİL, çevrimdışı SharedPreferences okuması — Firebase
    // başlatmasını (aşağıdaki _future) bloklamadan paralel yürür.
    // [ThemeService.modeNotifier] güncellenince [MuhurApp]'taki
    // ValueListenableBuilder otomatik yeniden çizer.
    unawaited(ThemeService().loadAndApply());
    // Dil tercihi de aynı gerekçeyle burada, aynı desende yükleniyor:
    // [LocaleService.localeNotifier] güncellenince [MuhurApp]'taki
    // ValueListenableBuilder otomatik yeniden çizer.
    unawaited(LocaleService().loadAndApply());
  }

  Future<void> _initialize() async {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    // RevenueCat panel tarafı bağlı (bkz. revenuecat_service.dart) — configure
    // sonrası önce RevenueCat kimliği Firebase oturumuyla eşitlenir
    // ([RevenueCatService.syncIdentity] — Google'a bağlı kullanıcıda
    // `logIn(uid)`, misafirde RevenueCat'in kendi anonim kimliği), ardından
    // güncel Pro durumu önbelleğe ([PlanService.cachedEntitlementActive])
    // yazılır. Nihai Pro kararı [PlanService.isPro]'dadır — misafir (anonim)
    // kullanıcı, entitlement aktif görünse bile hiçbir zaman Pro sayılmaz.
    // Açılışı bloklamasın diye zincir unawaited; gate kontrolleri
    // (`_ensureCanAddProduct`/`_ensureProAccess`) `watchStatus().first`'ü
    // kullanıcının bir butona dokunduğu ANDA okur, çoğu zaman bu sorgu o ana
    // kadar tamamlanmış olur.
    unawaited(() async {
      await const RevenueCatService().configure();
      await _syncRevenueCatIdentity(_authService.currentUser);
      await PlanService.refreshCachedIsPro();
    }());
    // Crashlytics: yalnız release build'de rapor gönderir (kDebugMode'da
    // geliştirme sırasındaki çökmeler konsolu kirletmesin). Flutter
    // framework hataları ve zone dışı (async) hatalar buraya bağlanır —
    // ikisi de olmadan sessiz çökmeler kaçırılır.
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(
      !kDebugMode,
    );
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
    // Yaptırım (enforcement) Firebase konsolunda henüz KAPALI — bu yalnız
    // istemcinin App Check token'ı üretmesini sağlar, hiçbir isteği reddetmez.
    // Debug build'de Android/iOS "debug" sağlayıcı (logcat'te bir kerelik
    // secret token basılır, Firebase konsoluna elle eklenir); release'de
    // gerçek cihaz bütünlüğü sağlayıcıları (Play Integrity / App Attest).
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode
          ? const AndroidDebugProvider()
          : const AndroidPlayIntegrityProvider(),
      providerApple: kDebugMode
          ? const AppleDebugProvider()
          : const AppleAppAttestProvider(),
    );
    final navigatorKey = widget.navigatorKey;
    if (navigatorKey != null) {
      NotificationService.configureTapHandling(navigatorKey);
    }
    // Marka+kategori garanti tablosunu önceden yükle — Ürün Ekle ekranı
    // senkron lookup yapabilsin diye (asset okuma çevrimdışı, tek seferlik).
    unawaited(WarrantyDefaultsService.instance.ensureLoaded());
    // Yetkili servis tablosu — ürün detayındaki servis satırı senkron lookup
    // yapabilsin diye aynı gerekçeyle önceden yüklenir.
    unawaited(ServiceLinksService.instance.ensureLoaded());
    await _shareCoordinator.start();
  }

  /// RevenueCat kimliğini Firebase oturumuyla eşitler; kimlik gerçekten
  /// değiştiyse Pro önbelleğini de tazeler (ör. Pro'su olan Google hesabına
  /// geçildiğinde rozet/limitler beklemeden doğrulansın). Hem açılışta
  /// (configure sonrası) hem her auth durum değişiminde çağrılır —
  /// [RevenueCatService.syncIdentity] değişiklik yoksa no-op olduğundan
  /// tekrarlanan çağrılar zararsızdır.
  Future<void> _syncRevenueCatIdentity(AuthUserInfo? user) async {
    final changed = await const RevenueCatService().syncIdentity(
      linkedUid: (user != null && !user.isAnonymous) ? user.uid : null,
    );
    if (changed) await PlanService.refreshCachedIsPro();
  }

  @override
  void dispose() {
    _shareCoordinator.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _future,
      builder: (context, initSnapshot) {
        if (initSnapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (initSnapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  AppLocalizations.of(context).bootstrapAuthError,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }
        return StreamBuilder<AuthUserInfo?>(
          stream: _authStateStream,
          initialData: _authService.currentUser,
          builder: (context, authSnapshot) {
            final user = authSnapshot.data;
            _shareCoordinator.updateAuthUid(user?.uid);
            if (user != null) {
              // Anonim kullanıcılar dahil — Crashlytics raporlarını uid'e
              // bağlar ki saha triyajında hangi kullanıcının etkilendiği
              // anlaşılabilsin.
              unawaited(
                FirebaseCrashlytics.instance.setUserIdentifier(user.uid),
              );
              // RevenueCat kimliği auth durumunu takip eder: Google'a
              // bağlanınca `logIn(uid)` (anonim RC geçmişi alias'lanır),
              // çıkışta (yeni anonim oturumda) `logOut`. Değişiklik yoksa
              // no-op — her rebuild'de çağrılması zararsız.
              unawaited(_syncRevenueCatIdentity(user));
            }
            // AnimatedSwitcher: hem gerçek Karşılama<->Kasa geçişini (ör.
            // "Şimdilik atla") hem de çıkış sonrası kalan geçişi YUMUŞAK bir
            // çapraz geçişle gösterir — sert bir kesme "tak diye çıkma"
            // hissini güçlendirirdi. Anahtar uid'e göre: [HomeScreen] uid
            // değişince (ör. çıkış+otomatik yeni anonim oturum, ya da hesap
            // çakışmasında mevcut hesaba geçiş) YENİDEN kurulur — aksi halde
            // Flutter aynı widget türünü (HomeScreen) yerinde günceller,
            // `_VaultBody`'nin `late final` akışı ESKİ (artık oturumu kapalı)
            // kullanıcının repository'sine bağlı KALIRDI.
            return AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: user == null
                  ? WelcomeScreen(
                      key: const ValueKey('welcome'),
                      authService: _authService,
                      countProductsForUid: (uid) async =>
                          (await FirestoreProductRepository(
                            uid: uid,
                          ).watchProducts().first).length,
                    )
                  : HomeScreen(
                      key: ValueKey('home-${user.uid}'),
                      repository: FirestoreProductRepository(uid: user.uid),
                      uid: user.uid,
                      inboxRepository: FirestoreInboxRepository(uid: user.uid),
                      documentService: FirebaseReceiptDocumentService(),
                      pdfRenderer: PdfxFirstPageRenderer.instance,
                      authService: _authService,
                      pendingShare: _shareCoordinator.takePending(),
                      shareEvents: _shareCoordinator.events,
                    ),
            );
          },
        );
      },
    );
  }
}
