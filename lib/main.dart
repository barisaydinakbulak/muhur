import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'data/firestore_product_repository.dart';
import 'firebase_options.dart';
import 'screens/home_screen.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const MuhurApp());
}

class MuhurApp extends StatelessWidget {
  /// Testlerde Firebase önyüklemesine dokunmadan sabit bir ekran vermek için;
  /// üretimde `null` bırakılır ve [_AppBootstrap] Firebase+anonim oturumu
  /// başlatır.
  final Widget? home;

  const MuhurApp({super.key, this.home});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mühür',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      home: home ?? const _AppBootstrap(),
    );
  }
}

/// Açılışta Firebase'i başlatır ve anonim oturum açar. Auth başarısız olursa
/// uygulama çökmez; kısa bir hata ekranı gösterilir.
class _AppBootstrap extends StatefulWidget {
  const _AppBootstrap();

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
    if (auth.currentUser != null) return auth.currentUser;
    final credential = await auth.signInAnonymously();
    return credential.user;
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
