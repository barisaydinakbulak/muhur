import 'dart:async';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'data/firestore_product_repository.dart';
import 'data/inbox_repository.dart';
import 'firebase_options.dart';
import 'screens/home_screen.dart';
import 'screens/welcome_screen.dart';
import 'services/auth_service.dart';
import 'services/notification_service.dart';
import 'services/share_intake_coordinator.dart';
import 'services/share_intent_service.dart';
import 'services/warranty_defaults_service.dart';
import 'theme/app_theme.dart';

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

  const MuhurApp({super.key, this.home, this.navigatorKey});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'Mühür',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      home: home ?? _AppBootstrap(navigatorKey: navigatorKey),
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

  /// E-postadaki PDF/görseli "Paylaş" ile doğrudan Mühür'e alma akışı.
  /// Kullanıcı karşılama ekranındaysa paylaşım burada bekletilir, oturum
  /// açılınca Kasa ekranına iletilir.
  final ShareIntakeCoordinator _shareCoordinator = ShareIntakeCoordinator(
    shareIntentService: ShareIntentService(),
  );

  Future<void> _initialize() async {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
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
    await _shareCoordinator.start();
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
          return const Scaffold(
            body: Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Oturum açılamadı. Lütfen internet bağlantınızı kontrol edip '
                  'uygulamayı yeniden başlatın.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }
        return StreamBuilder<AuthUserInfo?>(
          stream: _authService.authStateChanges(),
          initialData: _authService.currentUser,
          builder: (context, authSnapshot) {
            final user = authSnapshot.data;
            _shareCoordinator.updateAuthUid(user?.uid);
            if (user == null) {
              return WelcomeScreen(
                authService: _authService,
                countProductsForUid: (uid) async =>
                    (await FirestoreProductRepository(
                      uid: uid,
                    ).watchProducts().first).length,
              );
            }
            return HomeScreen(
              repository: FirestoreProductRepository(uid: user.uid),
              uid: user.uid,
              inboxRepository: FirestoreInboxRepository(uid: user.uid),
              authService: _authService,
              pendingShare: _shareCoordinator.takePending(),
              shareEvents: _shareCoordinator.events,
            );
          },
        );
      },
    );
  }
}
