import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'data/firestore_product_repository.dart';
import 'firebase_options.dart';
import 'screens/home_screen.dart';
import 'services/notification_service.dart';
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

/// Açılışta Firebase'i başlatır ve anonim oturum açar. Auth başarısız olursa
/// uygulama çökmez; kısa bir hata ekranı gösterilir.
class _AppBootstrap extends StatefulWidget {
  final GlobalKey<NavigatorState>? navigatorKey;

  const _AppBootstrap({this.navigatorKey});

  @override
  State<_AppBootstrap> createState() => _AppBootstrapState();
}

class _AppBootstrapState extends State<_AppBootstrap> {
  late final Future<User?> _future = _initialize();

  Future<User?> _initialize() async {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    final auth = FirebaseAuth.instance;
    // Zaten oturum açıksa tekrar açma.
    final user = auth.currentUser ?? (await auth.signInAnonymously()).user;
    final navigatorKey = widget.navigatorKey;
    if (navigatorKey != null) {
      NotificationService.configureTapHandling(navigatorKey);
    }
    return user;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<User?>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError || snapshot.data == null) {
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
        return HomeScreen(
          repository: FirestoreProductRepository(uid: snapshot.data!.uid),
          uid: snapshot.data!.uid,
        );
      },
    );
  }
}
