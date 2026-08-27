import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../core/feature_flags.dart';
import '../l10n/generated/app_localizations.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';

/// Uygulama ilk açılışta (hiç oturum yokken) gösterilen giriş/karşılama
/// ekranı. Kendi [Scaffold]'u vardır — `MuhurApp.home` olarak doğrudan
/// verilebilir, tema/stil kaybı olmaz.
///
/// "Google ile devam et" başarılı olursa veya "Şimdilik atla" anonim oturum
/// açarsa, [AuthService.authStateChanges] akışını dinleyen üst widget
/// (bootstrap) otomatik olarak kasa ekranına geçer — bu ekran kendi
/// navigasyonunu yapmaz.
class WelcomeScreen extends StatefulWidget {
  final AuthService authService;

  /// Verilen uid'nin kasasındaki ürün sayısını döndürür. Google hesabı zaten
  /// başka bir kasaya bağlıyken mevcut misafir oturumda veri olup olmadığını
  /// anlamak için kullanılır; null ise 0 varsayılır (sorunsuz geçiş).
  final Future<int> Function(String uid)? countProductsForUid;

  const WelcomeScreen({
    super.key,
    required this.authService,
    this.countProductsForUid,
  });

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  bool _busy = false;

  Future<void> _continueWithGoogle() async {
    setState(() => _busy = true);
    try {
      await widget.authService.continueWithGoogle();
      // Başarılıysa authStateChanges akışı üst widget'ı otomatik yönlendirir.
    } on GoogleSignInCancelledException {
      // Kullanıcı vazgeçti — sessizce kal.
    } on GoogleAccountInUseException catch (e) {
      // Bu Google hesabına bağlı bir kasa zaten var. Karşılama ekranındaki
      // oturum tipik olarak taze (boş) misafir oturumdur — boşsa sormadan
      // kullanıcının gerçek kasasına geç; doluysa ürün kaybı uyarısıyla sor.
      await _switchToExistingVault(e);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).googleSignInFailed('$e')),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _switchToExistingVault(GoogleAccountInUseException e) async {
    var guestCount = 0;
    final uid = widget.authService.currentUser?.uid;
    final counter = widget.countProductsForUid;
    if (uid != null && counter != null) {
      try {
        guestCount = await counter(uid);
      } catch (_) {
        guestCount = 0; // Sayım başarısızsa geçişi engelleme.
      }
    }

    if (guestCount > 0) {
      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(AppLocalizations.of(context).vaultAwaitsTitle),
          content: Text(
            AppLocalizations.of(context).vaultAwaitsBody(guestCount),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(AppLocalizations.of(context).cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(AppLocalizations.of(context).switchToMyVault),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    try {
      await widget.authService.signInWithGoogleCredential(e.credential);
      // Başarılıysa authStateChanges üst widget'ı kasaya yönlendirir.
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).vaultSwitchFailed('$err')),
        ),
      );
    }
  }

  Future<void> _continueWithApple() async {
    setState(() => _busy = true);
    try {
      await widget.authService.continueWithApple();
      // Başarılıysa authStateChanges akışı üst widget'ı otomatik yönlendirir.
    } on AppleSignInCancelledException {
      // Kullanıcı vazgeçti — sessizce kal.
    } on AppleAccountInUseException catch (e) {
      // Bu Apple hesabına bağlı bir kasa zaten var — Google'daki
      // [_switchToExistingVault] ile AYNI karar akışı.
      await _switchToExistingAppleVault(e);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).appleSignInFailed('$e')),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _switchToExistingAppleVault(AppleAccountInUseException e) async {
    var guestCount = 0;
    final uid = widget.authService.currentUser?.uid;
    final counter = widget.countProductsForUid;
    if (uid != null && counter != null) {
      try {
        guestCount = await counter(uid);
      } catch (_) {
        guestCount = 0; // Sayım başarısızsa geçişi engelleme.
      }
    }

    if (guestCount > 0) {
      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(AppLocalizations.of(context).vaultAwaitsTitle),
          content: Text(
            AppLocalizations.of(context).appleVaultAwaitsBody(guestCount),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(AppLocalizations.of(context).cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(AppLocalizations.of(context).switchToMyVault),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    try {
      await widget.authService.signInWithAppleCredential(e.credential);
      // Başarılıysa authStateChanges üst widget'ı kasaya yönlendirir.
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).vaultSwitchFailed('$err')),
        ),
      );
    }
  }

  Future<void> _continueAnonymously() async {
    setState(() => _busy = true);
    try {
      await widget.authService.continueAnonymously();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).continueFailed('$e')),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = MuhurColors.of(context);
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(28, 32, 28, 20),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 88,
                      height: 88,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: colors.iconBoxBg,
                        shape: BoxShape.circle,
                      ),
                      // Marka: K1 "Mum Mühür" — bkz. assets/brand/seal_petrol.svg.
                      child: SvgPicture.asset(
                        'assets/brand/seal_petrol.svg',
                        width: 56,
                        height: 56,
                        semanticsLabel: 'Mühür logosu',
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      l10n.appName,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppPalette.primary,
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      l10n.welcomeTagline,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: colors.sectionLabel,
                        fontSize: 14.5,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 40),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _busy ? null : _continueWithGoogle,
                        icon: _busy
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.g_mobiledata, size: 26),
                        label: Text(l10n.continueWithGoogle),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          backgroundColor: AppPalette.primary,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                    // Apple ile Giriş: yalnız iOS/macOS'ta görünür (App Store
                    // Guideline 4.8 — üçüncü taraf giriş sunan iOS
                    // uygulaması Apple girişini de EŞİT ağırlıkta sunmalı,
                    // bkz. `core/feature_flags.dart`). Renkler Apple'ın
                    // sabit "siyah düğme" kuralı gereği SABİT (tema/palet
                    // token'ı DEĞİL) — aydınlık/karanlık her iki temada da
                    // aynı görünür, kartın kendisi bağlamdan ayrışır.
                    if (FeatureFlags.appleSignInEnabled) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Expanded(child: Divider()),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Text(
                              l10n.orDivider,
                              style: TextStyle(
                                fontSize: 11,
                                color: colors.sectionLabel,
                              ),
                            ),
                          ),
                          const Expanded(child: Divider()),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _busy ? null : _continueWithApple,
                          icon: _busy
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.white,
                                    ),
                                  ),
                                )
                              : const Icon(
                                  PhosphorIconsFill.appleLogo,
                                  size: 22,
                                  color: Colors.white,
                                ),
                          label: Text(l10n.continueWithApple),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            backgroundColor: Colors.black,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: _busy ? null : _continueAnonymously,
                      child: Text(
                        l10n.skipForNow,
                        style: TextStyle(color: colors.sectionLabel),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
