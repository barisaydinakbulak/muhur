import 'dart:async';

import 'package:flutter/material.dart';

import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:purchases_flutter/purchases_flutter.dart' show Package;

import '../core/feature_flags.dart';
import '../data/product_repository.dart';
import '../l10n/generated/app_localizations.dart';
import '../services/analytics_service.dart';
import '../services/auth_service.dart';
import '../services/plan_service.dart';
import '../services/revenuecat_service.dart';
import '../theme/app_theme.dart';
import '../utils/legal_links.dart';
import 'profile_screen.dart'
    show connectGoogleAccount, defaultOpenExternalLink, openPlaySubscriptions;
import 'pro_unlocked_screen.dart';

/// [ProScreen]'i tam ekran modal olarak açar (alttan kayarak gelir).
/// Push edilen ekranın kendi [Scaffold]'u var — Material atası eksikliği
/// sorununa düşmez.
///
/// [trigger]: ekranın nereden açıldığı — analytics `pro_screen_shown`
/// olayına gider (ör. "limit"/"profile").
///
/// [infoMessage] verilirse (ör. toplu tarama akışında "3 belge işlendi, 4
/// tanesi için limit doldu") üstte, kapatma butonunun altında bir bilgi
/// şeridi olarak gösterilir.
///
/// Döndürdüğü `bool`: kullanıcı gerçekten Pro satın aldıysa YA DA satın
/// alımlarını geri yüklediyse (aktif entitlement bulunduysa) `true`. Kapatma
/// (X) veya arka plana dokunma gibi diğer tüm çıkışlarda `false`.
Future<bool> showProScreen(
  BuildContext context, {
  String? uid,
  String trigger = 'unknown',
  String? infoMessage,
  AuthService? authService,
  ProductRepository? repository,
}) async {
  final result = await Navigator.of(context).push<bool>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => ProScreen(
        uid: uid,
        trigger: trigger,
        infoMessage: infoMessage,
        authService: authService,
        repository: repository,
      ),
    ),
  );
  return result ?? false;
}

enum _ProPlan { monthly, yearly }

/// "Mühür Pro" paywall ekranı — UI konseptindeki 04 numaralı ekrana birebir.
///
/// "Pro'ya geç" butonu artık gerçek RevenueCat/Play satın alma akışını
/// tetikler: ekran açılışında `default` offering'in aylık/yıllık paketleri
/// çekilir (fiyat etiketleri SDK'dan gelen `priceString` ile gösterilir,
/// offering yüklenemezse sabit ₺ metinlerine düşülür), seçili plana karşılık
/// gelen paket satın alınır. Offering hiç yüklenemediyse (SDK yapılandırılmamış
/// ya da ağ/panel sorunu) `proComingSoonSnackbar` yedek akışı devreye girer.
class ProScreen extends StatefulWidget {
  /// Niyet kaydının yazılacağı kullanıcı — `null` ise (oturum bulunamadı)
  /// kayıt atlanır, ekran yine de çalışır.
  final String? uid;

  /// Ekranın açılış nedeni — `pro_screen_shown` analytics olayına gider.
  final String trigger;

  /// Verilirse üstte bir bilgi şeridi olarak gösterilir (ör. toplu tarama
  /// akışındaki limit dolma bilgisi).
  final String? infoMessage;

  /// Testler için enjekte edilebilir; verilmezse [PlanService.recordProInterest]
  /// üzerinden gerçek Firestore'a yazar.
  final Future<void> Function(String uid)? recordInterest;

  /// Testler için enjekte edilebilir; verilmezse gerçek Firebase Analytics
  /// üzerinden çalışan uygulama tembel oluşturulur.
  final AnalyticsService? analyticsService;

  /// Offering/satın alma/geri yükleme çağrılarının kaynağı. Testler için
  /// enjekte edilebilir (platform kanalı olmadan sahte paket/entitlement
  /// dönebilmek için); verilmezse gerçek [RevenueCatService] kullanılır.
  final RevenueCatService? revenueCatService;

  /// Satın alma öncesi MİSAFİR KAPISI için oturum kaynağı: misafir (anonim)
  /// kullanıcı gerçek parayla satın alma yapmadan önce Google girişi zorunlu
  /// — Pro üyeliği yalnız cihaza bağlı kalmasın (cihaz/veri kaybında
  /// "Pro'yum" bağı fiilen kopar, destek yüküne döner). `null` verilirse ya
  /// da oturum okunamazsa GÜVENLİ tarafta kalınır: satın alma hiç başlamaz
  /// (fail-closed), kullanıcıya giriş gerektiği söylenir.
  final AuthService? authService;

  /// Misafir kapısındaki Google bağlama akışının ([connectGoogleAccount])
  /// hesap-çakışması diyaloğu için gereken ürün sayısı kaynağı.
  final ProductRepository? repository;

  /// Pro aktifken "Yönet" butonunun Play Abonelikleri sayfasını açma
  /// davranışı — profildeki "Yönet" satırıyla AYNI mekanizma
  /// ([openPlaySubscriptions]). Testler için enjekte edilebilir.
  final Future<bool> Function(Uri uri)? openExternalLink;

  const ProScreen({
    super.key,
    this.uid,
    this.trigger = 'unknown',
    this.infoMessage,
    this.recordInterest,
    this.analyticsService,
    this.revenueCatService,
    this.authService,
    this.repository,
    this.openExternalLink,
  });

  @override
  State<ProScreen> createState() => _ProScreenState();
}

class _ProScreenState extends State<ProScreen> {
  _ProPlan _selected = _ProPlan.yearly;

  late final AnalyticsService _analytics =
      widget.analyticsService ?? AnalyticsService();

  late final RevenueCatService _revenueCat =
      widget.revenueCatService ?? const RevenueCatService();

  /// `null` = henüz yüklenmedi/başarısız oldu — bu durumda fiyat etiketleri
  /// sabit ₺ metinlerine düşer ve "Pro'ya geç" `proComingSoonSnackbar` yedek
  /// akışına gider (bkz. `_onUpgradePressed`).
  ProOfferings? _offerings;

  bool _purchasing = false;
  bool _restoring = false;

  /// Ekran AÇILDIĞI ANDA Pro muydu — Pro aktifken bu ekran artık satın alma
  /// arayüzü DEĞİL, plan durumu + (aylıksa) "Yıllığa geç" gösterir; Pro
  /// zaten aktifken ikinci bir bağımsız abonelik satın alınmasına İZİN
  /// VERİLMEZ (çifte ödeme riski). Açılış anında dondurulur — ekran
  /// ortasında değişip arayüzü kaydırmasın.
  late final bool _isProAtOpen = PlanService.isPro;

  /// Pro aktifken aktif planın türü/eski ürün kimliği — `null` + yüklenmiş
  /// durumda GÜVENLİ tarafa düşülür: yalnız "Yönet" gösterilir, hiçbir
  /// satın alma/geçiş butonu görünmez (bkz. [ActiveProPlan.planType]).
  ActiveProPlan? _activePlan;
  bool _activePlanLoaded = false;

  @override
  void initState() {
    super.initState();
    unawaited(_analytics.proScreenShown(trigger: widget.trigger));
    unawaited(_loadOfferings());
    if (_isProAtOpen) unawaited(_loadActivePlan());
  }

  Future<void> _loadOfferings() async {
    final offerings = await _revenueCat.getOfferings();
    if (!mounted) return;
    setState(() => _offerings = offerings);
  }

  Future<void> _loadActivePlan() async {
    final plan = await _revenueCat.getActiveProPlan();
    if (!mounted) return;
    setState(() {
      _activePlan = plan;
      _activePlanLoaded = true;
    });
  }

  Package? get _selectedPackage {
    final offerings = _offerings;
    if (offerings == null) return null;
    return _selected == _ProPlan.monthly ? offerings.monthly : offerings.annual;
  }

  Future<void> _onUpgradePressed() async {
    if (_purchasing) return;
    // Savunma katmanı: Pro aktifken bu buton hiç render edilmez (bkz.
    // `build`), yine de bir yoldan tetiklenirse ikinci bağımsız abonelik
    // satın alınmasın — çifte ödeme kapısı burada da kapalı.
    if (_isProAtOpen) return;
    unawaited(_analytics.proInterest());

    final uid = widget.uid;
    if (uid != null) {
      final record = widget.recordInterest ?? PlanService.recordProInterest;
      unawaited(
        record(uid).catchError((_) {
          // Niyet kaydı başarısız olsa da kullanıcı akışını bozmayalım.
        }),
      );
    }

    final package = _selectedPackage;
    if (package == null) {
      // Offering yüklenemedi (SDK yapılandırılmamış, ağ/panel sorunu) —
      // satın alma yapılamıyor, yedek "yakında" akışı.
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).proComingSoonSnackbar),
        ),
      );
      return;
    }

    // --- Misafir kapısı ---
    // RevenueCat/Play kimliği Firebase oturumundan bağımsız çalışabildiği
    // için misafir (anonim) kullanıcı da gerçek parayla satın alma
    // YAPABİLİRDİ — Pro'su yalnız cihaza bağlı kalırdı. Satın almadan önce
    // Google girişi zorunlu; giriş başarılıysa aynı dokunuşta satın alma
    // kesintisiz devam eder, iptal/başarısızlıkta hiç başlamaz.
    final auth = widget.authService;
    final currentUser = auth?.currentUser;
    if (currentUser == null || currentUser.isAnonymous) {
      final repository = widget.repository;
      if (auth == null || repository == null) {
        // Oturum kaynağı bu ekrana bağlanmamış — kim olduğunu bilmeden
        // satın alma başlatılmaz (fail-closed).
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context).proSignInRequiredSnackbar,
            ),
          ),
        );
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).proSignInPromptSnackbar),
        ),
      );
      await connectGoogleAccount(
        context: context,
        authService: auth,
        repository: repository,
        onBusyChanged: (busy) {
          if (mounted) setState(() => _purchasing = busy);
        },
      );
      if (!mounted) return;
      final linked = auth.currentUser;
      if (linked == null || linked.isAnonymous) {
        // Giriş iptal edildi ya da başarısız oldu — satın alma başlamaz.
        final messenger = ScaffoldMessenger.of(context);
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context).proSignInRequiredSnackbar,
            ),
          ),
        );
        return;
      }
      // Satın alma, az önce giriş yapan kullanıcının kimliğine yazılsın —
      // main.dart'taki (debounce'lu) auth dinleyicisini beklemeden burada
      // eşitle. `syncIdentity` idempotent, asla fırlatmaz.
      await _revenueCat.syncIdentity(linkedUid: linked.uid);
      if (!mounted) return;
    } else {
      // Google'a bağlı kullanıcıda da kimliğin eşitlendiğini garanti et —
      // açılıştaki eşitleme (main.dart) henüz koşmamış olabilir.
      await _revenueCat.syncIdentity(linkedUid: currentUser.uid);
      if (!mounted) return;
    }

    setState(() => _purchasing = true);
    bool success = false;
    Object? purchaseError;
    try {
      success = await _revenueCat.purchasePackage(package);
    } catch (error) {
      // Kullanıcı iptali [RevenueCatService.purchasePackage] içinde sessizce
      // `false`'a düşer, buraya hiç ulaşmaz — burası yalnız GERÇEK hatalar
      // için (store sorunu, ağ, vb.).
      purchaseError = error;
    }
    if (!mounted) return;
    setState(() => _purchasing = false);

    if (success) {
      PlanService.cachedEntitlementActive = true;
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.proPurchaseSuccessSnackbar)));
      await Future<void>.delayed(const Duration(milliseconds: 700));
      if (!mounted) return;
      // SnackBar'ın overlay girişi ROOT ScaffoldMessenger'a ait — push edilen
      // yeni ekranın (ProUnlockedScreen) ÜSTÜNDE de görünmeye devam eder ve
      // ~4sn boyunca alttaki "devam et" butonunu kapatabilir/dokunuşu
      // engelleyebilir. `clearSnackBars` (hide değil): misafir kapısı akışında
      // KUYRUKTA bekleyen SnackBar'lar da olabilir (giriş bilgilendirmesi +
      // "Google hesabınıza bağlandı") — yalnız görüneni gizlemek kuyruktakini
      // özetin üstüne çıkarırdı. "Neler kazandın" özeti — kullanıcı bunu
      // KAPATANA kadar bekler, sonra bu ekran (ProScreen) `true` ile kapanır
      // (bkz. `pro_unlocked_screen.dart`).
      ScaffoldMessenger.of(context).clearSnackBars();
      await showProUnlockedScreen(context);
      if (!mounted) return;
      Navigator.of(context).pop(true);
      return;
    }

    if (purchaseError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).proPurchaseErrorSnackbar),
        ),
      );
    }
    // Aksi halde kullanıcı satın almayı iptal etti — sessiz kal.
  }

  /// Aylık plan aktifken "Yıllığa geç" — Play Billing PLAN DEĞİŞİKLİĞİ
  /// akışı ([RevenueCatService.purchasePlanChange]): eski aylık abonelik
  /// yıllıkla DEĞİŞTİRİLİR, ikinci bağımsız abonelik açılmaz; plan anında
  /// yıllığa döner, yıllık ücret ödenmiş aylık dönem bitince tahsil edilir
  /// (WITHOUT_PRORATION — mod seçiminin gerekçesi serviste). Başarıda ekran `true` ile
  /// kapanır; "neler kazandın" özeti AÇILMAZ (kullanıcı zaten Pro,
  /// kazanılan yeni özellik yok — yalnız plan değişti).
  Future<void> _onSwitchToYearlyPressed() async {
    if (_purchasing) return;
    final plan = _activePlan;
    final annual = _offerings?.annual;
    if (plan == null ||
        plan.planType != ProPlanType.monthly ||
        annual == null) {
      // Plan/paket bilgisi yok — geçiş güvenle başlatılamaz (fail-closed).
      // Sahada teşhis edilebilsin diye hangi parçanın eksik olduğu loglanır
      // (buton yalnız plan yüklüyken görünür ama offering ayrı yükleniyor —
      // `annual` null kalmış olabilir).
      debugPrint(
        'ProScreen.yıllığa geçiş başlatılamadı: '
        'planType=${plan?.planType} oldProductId=${plan?.oldProductId} '
        'annualPaketiVar=${annual != null}',
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).proPurchaseErrorSnackbar),
        ),
      );
      return;
    }

    setState(() => _purchasing = true);
    bool success = false;
    Object? purchaseError;
    try {
      success = await _revenueCat.purchasePlanChange(
        annual,
        oldProductId: plan.oldProductId,
      );
    } catch (error) {
      // Kullanıcı iptali serviste sessizce `false`'a düşer — burası yalnız
      // gerçek hatalar için (aynı sözleşme: `_onUpgradePressed`).
      purchaseError = error;
    }
    if (!mounted) return;
    setState(() => _purchasing = false);

    if (success) {
      PlanService.cachedEntitlementActive = true;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).proSwitchToYearlySuccessSnackbar,
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 700));
      if (!mounted) return;
      Navigator.of(context).pop(true);
      return;
    }

    if (purchaseError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).proPurchaseErrorSnackbar),
        ),
      );
    }
    // Aksi halde kullanıcı geçişi iptal etti — sessiz kal.
  }

  /// Yıllık (ya da türü ayırt edilemeyen) plan aktifken "Yönet" — Play
  /// Abonelikleri sayfası, profildeki "Yönet" satırıyla AYNI mekanizma.
  Future<void> _onManagePressed() =>
      openPlaySubscriptions(launch: widget.openExternalLink);

  /// Ekran hangi KİLİTLİ ÖZELLİK yüzünden açıldı — profildeki satırlar
  /// `trigger: 'export'`/`'report'` ile gelir. Bağlamsal başlık yoksa
  /// (`'profile'`, `'limit'`, …) `null` döner ve şerit hiç gösterilmez.
  /// Pro zaten aktifken de gösterilmez: kilitli özellik kalmamıştır.
  ({String title, String subtitle})? _triggerContext(BuildContext context) {
    if (_isProAtOpen) return null;
    final l10n = AppLocalizations.of(context);
    return switch (widget.trigger) {
      'export' => (
        title: l10n.proGateExportTitle,
        subtitle: l10n.proGateExportSubtitle,
      ),
      'report' => (
        title: l10n.proGateReportTitle,
        subtitle: l10n.proGateReportSubtitle,
      ),
      _ => null,
    };
  }

  /// Yalnız AYLIK plan doğrulanmış olarak aktifken `true` — diğer tüm
  /// durumlarda (yıllık, tür bilinmiyor, henüz yüklenmedi) geçiş butonu
  /// gösterilmez (fail-closed).
  bool get _showSwitchToYearly =>
      _isProAtOpen &&
      _activePlanLoaded &&
      _activePlan?.planType == ProPlanType.monthly;

  /// Alt ana buton üç duruma dallanır:
  /// - Pro değil → "Pro'ya geç" (mevcut satın alma akışı, AYNEN),
  /// - Pro + aylık → "Yıllığa geç" (plan değişikliği),
  /// - Pro + yıllık/bilinmiyor → "Yönet" (Play Abonelikleri; satın alma YOK).
  Widget _buildPrimaryAction(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final style = ElevatedButton.styleFrom(
      backgroundColor: AppPalette.accent,
      foregroundColor: AppPalette.ink,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    );
    const progress = SizedBox(
      width: 22,
      height: 22,
      child: CircularProgressIndicator(
        strokeWidth: 2.4,
        valueColor: AlwaysStoppedAnimation<Color>(AppPalette.ink),
      ),
    );

    if (!_isProAtOpen) {
      return ElevatedButton(
        onPressed: _purchasing ? null : _onUpgradePressed,
        style: style,
        child: _purchasing
            ? progress
            : Text(
                l10n.upgradeToProButton,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
      );
    }

    if (_showSwitchToYearly) {
      return ElevatedButton(
        key: const Key('proSwitchToYearly'),
        onPressed: _purchasing ? null : _onSwitchToYearlyPressed,
        style: style,
        child: _purchasing
            ? progress
            : Text(
                l10n.switchToYearlyButton,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
      );
    }

    return ElevatedButton(
      key: const Key('proManageSubscriptionPaywall'),
      onPressed: _onManagePressed,
      style: style,
      child: Text(
        l10n.proManageSubscriptionAction,
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
    );
  }

  /// Ana butonun altındaki küçük not — duruma göre değişir; yıllık dışı
  /// Pro durumlarında (tür bilinmiyor/yüklenmedi) not gösterilmez.
  String? _primaryNoteText(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (!_isProAtOpen) {
      return FeatureFlags.isApplePlatform
          ? l10n.cancelAnytimeNoteIos
          : l10n.cancelAnytimeNote;
    }
    if (_showSwitchToYearly) return l10n.proSwitchProrationNote;
    if (_activePlan?.planType == ProPlanType.yearly) {
      return l10n.proYearlyTopPlanNote;
    }
    return null;
  }

  /// Cihaz/hesap değiştiren ya da satın alımı farklı bir oturumda yapmış
  /// kullanıcı için — Google Play politikası gereği ayrıca sunulmalı.
  Future<void> _onRestorePressed() async {
    if (_restoring) return;
    setState(() => _restoring = true);
    final restored = await _revenueCat.restorePurchases();
    if (!mounted) return;
    setState(() => _restoring = false);
    PlanService.cachedEntitlementActive = restored;

    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          restored
              ? l10n.restoreSuccessSnackbar
              : l10n.restoreNothingFoundSnackbar,
        ),
      ),
    );
    if (restored) {
      await Future<void>.delayed(const Duration(milliseconds: 700));
      if (!mounted) return;
      Navigator.of(context).pop(true);
    }
  }

  /// Guideline 3.1.2(c) — abonelik satın alma ekranında Kullanım Şartları
  /// (Apple'ın standart EULA'sı) ve Gizlilik Politikası'na FONKSİYONEL,
  /// tıklanabilir link zorunlu; App Store metadata'ya eklemek yetmiyor.
  Future<void> _openTermsOfUse() async {
    try {
      await (widget.openExternalLink ?? defaultOpenExternalLink)(
        termsOfUseUri,
      );
    } catch (_) {
      // Tarayıcı açılamazsa sessiz kal — [_onRestorePressed] ile aynı desen.
    }
  }

  Future<void> _openPrivacyPolicy() async {
    try {
      await (widget.openExternalLink ?? defaultOpenExternalLink)(
        effectivePrivacyPolicyUri(context),
      );
    } catch (_) {
      // Tarayıcı açılamazsa sessiz kal — [_onRestorePressed] ile aynı desen.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppPalette.proBackgroundTop,
              AppPalette.proBackgroundBottom,
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.topLeft,
                child: IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  // NOT: kapatma ikonu bilinçli olarak Material `Icons.close` —
                  // paywall'ı kapatma yolu 5 ayrı test dosyasında bu ikonla
                  // aranıyor; ikon setini burada değiştirmenin görsel kazancı
                  // yok, kırılma riski var.
                  icon: const Icon(Icons.close, color: AppPalette.proInk),
                ),
              ),
              if (widget.infoMessage != null) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                  child: Container(
                    key: const Key('proInfoMessage'),
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.24),
                      ),
                    ),
                    child: Text(
                      widget.infoMessage!,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppPalette.proInk,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
              Expanded(
                // Dikey ölü alan düzeltmesi: içerik ekrana sığdığında yukarı
                // yapışıyor, plan kartlarıyla satın al butonu arasında ~300px
                // boşluk kalıyordu. Kalan yüksekliği MİNİMUM yapıp içeriği
                // ortalıyoruz; sığmadığında (büyük yazı ölçeği) eskisi gibi
                // kaydırılır — taşma yok.
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final available = constraints.maxHeight - 16;
                    final gate = _triggerContext(context);
                    return SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: available > 0 ? available : 0,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              PhosphorIconsFill.shieldStar,
                              size: 46,
                              color: AppPalette.proCheck,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              AppLocalizations.of(context).muhurProTitle,
                              style: const TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w800,
                                color: AppPalette.proInk,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              AppLocalizations.of(context).proSubtitle,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppPalette.proSubtitle,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            // Ekran kilitli bir özellikten açıldıysa HANGİSİ
                            // olduğunu söyle — bağlamsız paywall kullanıcıyı
                            // "neden buradayım?" diye bırakıyordu.
                            if (gate != null) ...[
                              const SizedBox(height: 14),
                              _TriggerGateBanner(
                                title: gate.title,
                                subtitle: gate.subtitle,
                              ),
                            ],
                            const SizedBox(height: 18),
                            const _FeatureList(),
                            const SizedBox(height: 18),
                            // Pro ZATEN aktifken plan seçim kartları (satın
                            // alma arayüzü) hiç gösterilmez — yerine mevcut
                            // plan durumu.
                            if (_isProAtOpen)
                              _ProActivePlanCard(
                                activePlan: _activePlan,
                                loaded: _activePlanLoaded,
                              )
                            else
                              IntrinsicHeight(
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Expanded(
                                      child: _PlanCard(
                                        title: AppLocalizations.of(
                                          context,
                                        ).planMonthly,
                                        // SDK'dan gelen yerelleştirilmiş
                                        // gerçek fiyat (bkz. `_offerings`);
                                        // offering yüklenemezse Play'deki
                                        // güncel TR fiyatına düşülür.
                                        price:
                                            _offerings
                                                ?.monthly
                                                ?.storeProduct
                                                .priceString ??
                                            '₺19,99',
                                        // Yıllıkla KARŞILAŞTIRMA tutarı, ikinci
                                        // bir gerçek fiyat değil — üstü çizili
                                        // gösterilir.
                                        subNote: '₺239,88/yıl',
                                        subNoteStruckThrough: true,
                                        selected: _selected == _ProPlan.monthly,
                                        onTap: () => setState(
                                          () => _selected = _ProPlan.monthly,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: _PlanCard(
                                        title: AppLocalizations.of(
                                          context,
                                        ).planYearly,
                                        price:
                                            _offerings
                                                ?.annual
                                                ?.storeProduct
                                                .priceString ??
                                            '₺119,99',
                                        subNote: '₺10/ay',
                                        badgeText: '%50 avantaj',
                                        selected: _selected == _ProPlan.yearly,
                                        onTap: () => setState(
                                          () => _selected = _ProPlan.yearly,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: Column(
                  children: [
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: _buildPrimaryAction(context),
                    ),
                    const SizedBox(height: 8),
                    if (_primaryNoteText(context) != null)
                      Text(
                        _primaryNoteText(context)!,
                        style: const TextStyle(
                          fontSize: 9.5,
                          color: AppPalette.proSubtitle,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    const SizedBox(height: 4),
                    TextButton(
                      key: const Key('proRestorePurchases'),
                      onPressed: _restoring ? null : _onRestorePressed,
                      style: TextButton.styleFrom(
                        foregroundColor: AppPalette.proSubtitle,
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 32),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        AppLocalizations.of(context).restorePurchasesAction,
                        style: const TextStyle(
                          fontSize: 11.5,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                    Wrap(
                      alignment: WrapAlignment.center,
                      children: [
                        TextButton(
                          key: const Key('proTermsOfUse'),
                          onPressed: _openTermsOfUse,
                          style: TextButton.styleFrom(
                            foregroundColor: AppPalette.proSubtitle,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: const Size(0, 28),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            AppLocalizations.of(context).proTermsOfUseAction,
                            style: const TextStyle(
                              fontSize: 10.5,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                        TextButton(
                          key: const Key('proPrivacyPolicy'),
                          onPressed: _openPrivacyPolicy,
                          style: TextButton.styleFrom(
                            foregroundColor: AppPalette.proSubtitle,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: const Size(0, 28),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            AppLocalizations.of(
                              context,
                            ).proPrivacyPolicyAction,
                            style: const TextStyle(
                              fontSize: 10.5,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pro ZATEN aktifken plan seçim kartlarının yerini alan durum kartı —
/// hangi planın aktif olduğunu söyler; hiçbir satın alma/seçim davranışı
/// yoktur (Pro aktifken tekrar satın almaya izin verilmez).
class _ProActivePlanCard extends StatelessWidget {
  final ActiveProPlan? activePlan;
  final bool loaded;

  const _ProActivePlanCard({required this.activePlan, required this.loaded});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final title = switch (activePlan?.planType) {
      ProPlanType.monthly => l10n.proActivePlanMonthly,
      ProPlanType.yearly => l10n.proActivePlanYearly,
      // Tür bilinmiyor ya da henüz yükleniyor — nötr "Pro aktif".
      null => l10n.proActiveLabel,
    };
    return Container(
      key: const Key('proActivePlanCard'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
      ),
      child: Row(
        children: [
          const Icon(PhosphorIconsFill.sealCheck, color: AppPalette.proCheck),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: AppPalette.proInk,
              ),
            ),
          ),
          if (!loaded)
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(AppPalette.proInk),
              ),
            ),
        ],
      ),
    );
  }
}

/// Paywall'ın "neden buradayım?" sorusunu yanıtlayan bağlamsal şerit —
/// yalnız ekran KİLİTLİ bir özellikten açıldığında (`trigger: 'export'` /
/// `'report'`) gösterilir; bkz. [_ProScreenState._triggerContext].
class _TriggerGateBanner extends StatelessWidget {
  final String title;
  final String subtitle;

  const _TriggerGateBanner({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('proTriggerGateBanner'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppPalette.proAccentSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppPalette.accent.withValues(alpha: 0.55)),
      ),
      child: Row(
        children: [
          const Icon(
            PhosphorIconsFill.lockKey,
            size: 18,
            color: AppPalette.accent,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppPalette.proInk,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppPalette.proSubtitle,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureList extends StatelessWidget {
  const _FeatureList();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Yalnız kodda GERÇEKTEN Pro'ya kilitli özellikler listelenir (bkz.
    // `pro_unlocked_screen.dart`daki aynı uyarı) — arama/filtre gibi
    // ücretsizde de açık olanlar burada YOKTUR.
    final features = [
      l10n.proFeatureUnlimited(PlanService.freeProductLimit),
      l10n.proFeatureUnlimitedBatchScan,
      l10n.proFeatureNoWatermark,
      l10n.proFeatureBackupExport,
      l10n.proFeatureSpendingReport,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final feature in features) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                PhosphorIconsFill.checkCircle,
                size: 16,
                color: AppPalette.proCheck,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  feature,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppPalette.proInk,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _PlanCard extends StatelessWidget {
  final String title;
  final String price;
  final String? subNote;

  /// [subNote] gerçek bir fiyat DEĞİL, karşılaştırma tutarıysa `true`
  /// (aylıktaki "₺239,88/yıl") — üstü çizili gösterilir, ikinci bir fiyat
  /// sanılmasın.
  final bool subNoteStruckThrough;
  final String? badgeText;
  final bool selected;
  final VoidCallback onTap;

  const _PlanCard({
    required this.title,
    required this.price,
    this.subNote,
    this.subNoteStruckThrough = false,
    this.badgeText,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Beyaz (dolu) zemin SEÇİLİ kartı takip eder — hangi plan seçilirse o
    // öne çıkar; animasyonlu Container geçişi yumuşatır.
    final solid = selected;
    final titleColor = solid ? AppPalette.ink : AppPalette.proInk;
    final priceColor = solid ? AppPalette.ink : AppPalette.proInk;
    final subNoteColor = solid
        ? AppPalette.ink.withValues(alpha: 0.6)
        : AppPalette.proSubtitle;

    final card = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      // Seçim değişimi animasyonlu: kenarlık/zemin yumuşak geçer, seçilen
      // kart hafifçe büyür — "hangisi seçili" gözle takip edilir.
      child: AnimatedScale(
        scale: selected ? 1.0 : 0.94,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          width: double.infinity,
          padding: EdgeInsets.fromLTRB(16, badgeText != null ? 20 : 16, 16, 16),
          decoration: BoxDecoration(
            color: solid ? Colors.white : Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected
                  ? AppPalette.accent
                  : Colors.white.withValues(alpha: solid ? 0 : 0.24),
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: titleColor,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 6),
              Text(
                price,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: priceColor,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (subNote != null) ...[
                const SizedBox(height: 2),
                Text(
                  subNote!,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: subNoteColor,
                    decoration: subNoteStruckThrough
                        ? TextDecoration.lineThrough
                        : null,
                    decorationColor: subNoteColor,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ),
    );

    if (badgeText == null) return card;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        card,
        Positioned(
          top: -10,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppPalette.accent,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                badgeText!,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: AppPalette.ink,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
