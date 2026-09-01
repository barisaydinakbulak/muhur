import 'package:firebase_auth/firebase_auth.dart' show AuthCredential;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:url_launcher/url_launcher.dart' as url_launcher;

import '../core/feature_flags.dart';
import '../data/product_repository.dart';
import '../l10n/generated/app_localizations.dart';
import '../models/product.dart';
import '../services/auth_service.dart';
import '../services/ingest_alias_service.dart';
import '../services/locale_service.dart';
import '../services/plan_service.dart';
import '../services/review_service.dart';
import '../services/revenuecat_service.dart';
import '../services/theme_service.dart';
import '../services/vault_export_service.dart';
import '../theme/app_theme.dart';
import '../utils/avatar_initial.dart';
import '../widgets/pro_badge.dart';
import 'feedback_screen.dart';
import 'pro_screen.dart';
import 'spending_report_screen.dart';
import 'vault_export_sheet.dart';

/// Play'in "Abonelikleri Yönet" sayfası — "Yönet/İptal" satırı bunu açar.
/// Play kendi hesap eşleşmesini yapar; belirli bir ürün/paket ID'si
/// GEREKMEZ (`package` parametresi doğru uygulamayı önceden seçili getirir).
final Uri playSubscriptionsUri = Uri.parse(
  'https://play.google.com/store/account/subscriptions?package=com.kirpictures.muhur',
);

/// Apple'ın "Abonelikleri Yönet" sayfası (App Store) — iOS/macOS'ta
/// [openPlaySubscriptions] bu adresi açar. Play'in aksine ürün/paket ID'si
/// gerekmez, Apple ID'ye bağlı tüm abonelikleri listeler.
final Uri appStoreSubscriptionsUri = Uri.parse(
  'https://apps.apple.com/account/subscriptions',
);

/// Harici link açmanın varsayılan uygulaması (aynı desen:
/// `service_directory_screen.dart`) — testlerde yerine sahte enjekte edilir.
Future<bool> defaultOpenExternalLink(Uri uri) {
  return url_launcher.launchUrl(
    uri,
    mode: url_launcher.LaunchMode.externalApplication,
  );
}

/// Mağaza Abonelikleri sayfasını dış uygulamada açar — Profil'deki "Yönet"
/// satırı ile paywall'daki (`pro_screen.dart`) "Yönet" butonunun ORTAK
/// mekanizması; kod tekrarı yapılmaz. Açılamazsa sessiz kalır (kullanıcı
/// tekrar dener). [launch] testler için enjekte edilebilir.
///
/// PLATFORM KURALI: iOS/macOS'ta gerçek abonelik App Store üzerinden
/// alındığı için [appStoreSubscriptionsUri] açılır — Play sayfasını açmak
/// iOS kullanıcısını yanlış (ve işe yaramaz) bir adrese gönderirdi.
Future<void> openPlaySubscriptions({
  Future<bool> Function(Uri uri)? launch,
}) async {
  final uri = FeatureFlags.isApplePlatform
      ? appStoreSubscriptionsUri
      : playSubscriptionsUri;
  try {
    await (launch ?? defaultOpenExternalLink)(uri);
  } catch (_) {
    // Harici uygulama açılamazsa sessiz kal — kullanıcı tekrar dener.
  }
}

/// Yayındaki gizlilik politikası (Firebase Hosting — bkz. `hosting/`), dil
/// bazında iki ayrı sayfa: Play Console'daki gizlilik URL'i TR sürümle AYNI
/// (mağaza formunda tek adres var), uygulama içi bağlantı ise EFEKTİF dile
/// göre TR/EN arasında seçim yapar — İngilizce kullanan birine Türkçe yasal
/// metin göstermek/dinlemek kullanıcı güveni sorunu.
final Uri _privacyPolicyUriTr = Uri.parse(
  'https://muhur-kasa.web.app/gizlilik.html',
);
final Uri _privacyPolicyUriEn = Uri.parse(
  'https://muhur-kasa.web.app/privacy.html',
);

/// Gizlilik politikası bağlantısı için EFEKTİF dil kodu: önce
/// [LocaleService.localeNotifier] (profilden elle seçim — `null` ise "cihaz
/// dili" demektir), o `null` ise `Localizations.localeOf(context)` üzerinden
/// [MuhurApp]'in zaten çözdüğü dil (bkz. `main.dart` ->
/// `localeListResolutionCallback` -> `resolveAppLocale`). Uygulama yalnız
/// tr/en destekliyor; `tr` DIŞINDAKİ her kod İngilizce sayılır.
String _effectivePrivacyPolicyLanguageCode(BuildContext context) {
  return (LocaleService.localeNotifier.value ?? Localizations.localeOf(context))
      .languageCode;
}

/// Google'a bağlanma akışı — Profil sekmesindeki "Google ile bağlan" kartı
/// VE Kasa sekmesindeki misafir şeridinin ("Giriş yap" butonu, bkz.
/// `home_screen.dart`/`guest_banner.dart`) ORTAK kullandığı TEK giriş
/// noktası; kod tekrarı yapılmaz. Hesap çakışması
/// ([GoogleAccountInUseException]) durumunda bu cihazdaki ürün sayısını
/// gösterip geçiş onayı ister — hangi ekrandan çağrıldığına bakılmaksızın
/// aynı diyalog/metin/davranış kullanılır. [onBusyChanged] çağıranın kendi
/// meşgul göstergesini (buton spinner'ı vb.) yönetmesi için.
Future<void> connectGoogleAccount({
  required BuildContext context,
  required AuthService authService,
  required ProductRepository repository,
  required ValueChanged<bool> onBusyChanged,
}) async {
  onBusyChanged(true);
  try {
    await authService.continueWithGoogle();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).googleConnected)),
    );
  } on GoogleSignInCancelledException {
    // Kullanıcı vazgeçti — sessizce kal.
  } on GoogleAccountInUseException catch (e) {
    await _resolveGoogleAccountInUse(
      context: context,
      authService: authService,
      repository: repository,
      credential: e.credential,
    );
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).connectFailed('$e'))),
    );
  } finally {
    onBusyChanged(false);
  }
}

/// Google hesabı başka bir uid'e bağlıysa: kullanıcıya bu cihazdaki anonim
/// kasadaki ürün sayısını göstererek "mevcut hesaba geç" ya da "vazgeç"
/// seçeneği sunar. Geçiş onaylanırsa anonim verinin erişimi kaybolur.
/// [connectGoogleAccount] tarafından çağrılır — ayrı bir ekran/State'e bağlı
/// olmadığı için hem Profil hem Kasa (misafir şeridi) akışında aynen
/// çalışır.
Future<void> _resolveGoogleAccountInUse({
  required BuildContext context,
  required AuthService authService,
  required ProductRepository repository,
  required AuthCredential credential,
}) async {
  var productCount = 0;
  try {
    productCount = (await repository.watchProducts().first).length;
  } catch (_) {
    // Sayım alınamazsa uyarıyı 0 ürünle de gösterebiliriz; akış durmasın.
  }
  if (!context.mounted) return;

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(AppLocalizations.of(dialogContext).accountInUseTitle),
      content: Text(
        AppLocalizations.of(dialogContext).accountInUseBody(productCount),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(AppLocalizations.of(dialogContext).cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(
            AppLocalizations.of(dialogContext).switchToExistingAccount,
          ),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;

  try {
    await authService.signInWithGoogleCredential(credential);
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).switchFailed('$e'))),
    );
  }
}

/// Apple'a bağlanma akışı — [connectGoogleAccount] ile AYNI yapı, yalnız
/// Apple'a özgü metin/istisnalarla. Profil ekranındaki "Apple ile bağlan"
/// düğmesi bunu kullanır (Guideline 4.8 — Google ile EŞİT ağırlıkta ikinci
/// bir giriş yolu).
Future<void> connectAppleAccount({
  required BuildContext context,
  required AuthService authService,
  required ProductRepository repository,
  required ValueChanged<bool> onBusyChanged,
}) async {
  onBusyChanged(true);
  try {
    await authService.continueWithApple();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).appleConnected)),
    );
  } on AppleSignInCancelledException {
    // Kullanıcı vazgeçti — sessizce kal.
  } on AppleAccountInUseException catch (e) {
    await _resolveAppleAccountInUse(
      context: context,
      authService: authService,
      repository: repository,
      credential: e.credential,
    );
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).connectFailed('$e'))),
    );
  } finally {
    onBusyChanged(false);
  }
}

/// Apple hesabı başka bir uid'e bağlıysa — [_resolveGoogleAccountInUse] ile
/// AYNI akış, yalnız Apple'a özgü metin/servis çağrısıyla.
Future<void> _resolveAppleAccountInUse({
  required BuildContext context,
  required AuthService authService,
  required ProductRepository repository,
  required AuthCredential credential,
}) async {
  var productCount = 0;
  try {
    productCount = (await repository.watchProducts().first).length;
  } catch (_) {
    // Sayım alınamazsa uyarıyı 0 ürünle de gösterebiliriz; akış durmasın.
  }
  if (!context.mounted) return;

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(AppLocalizations.of(dialogContext).appleAccountInUseTitle),
      content: Text(
        AppLocalizations.of(dialogContext).appleAccountInUseBody(productCount),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(AppLocalizations.of(dialogContext).cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(
            AppLocalizations.of(dialogContext).switchToExistingAccount,
          ),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;

  try {
    await authService.signInWithAppleCredential(credential);
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).switchFailed('$e'))),
    );
  }
}

/// Kasa sekmesindeki misafir şeridinin ("Giriş yap", bkz.
/// `widgets/guest_banner.dart`) açtığı seçim sayfası — Google VE (varsa)
/// Apple'ı EŞİT ağırlıkta gösterir (Guideline 4.8). Şerit tek bir küçük
/// düğmeye yer açacak kadar dar (bkz. `guest_banner.dart` düzen notu); eskiden
/// bu düğme doğrudan [connectGoogleAccount]'ı çağırıp Apple'ı hiç sunmuyordu
/// (saha bulgusu, 2026-08-31) — artık Profil sekmesindeki
/// [_ConnectGoogleCard] ile AYNI iki düğmeyi bir alt sayfada gösterir.
Future<void> showSignInOptionsSheet({
  required BuildContext context,
  required AuthService authService,
  required ProductRepository repository,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) {
      var busy = false;
      return StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          Future<void> run(
            Future<void> Function({
              required BuildContext context,
              required AuthService authService,
              required ProductRepository repository,
              required ValueChanged<bool> onBusyChanged,
            })
            action,
          ) async {
            await action(
              context: context,
              authService: authService,
              repository: repository,
              onBusyChanged: (value) => setSheetState(() => busy = value),
            );
            if (sheetContext.mounted) Navigator.of(sheetContext).pop();
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              20 + MediaQuery.of(sheetContext).viewInsets.bottom,
            ),
            child: _ConnectGoogleCard(
              busy: busy,
              onTap: () => run(connectGoogleAccount),
              onAppleTap: FeatureFlags.appleSignInEnabled
                  ? () => run(connectAppleAccount)
                  : null,
              colors: MuhurColors.of(sheetContext),
            ),
          );
        },
      );
    },
  );
}

/// Profil ekranı — gerçek kullanıcı bilgisi (Google'dan ad/e-posta/avatar),
/// anonim kullanıcı için "Google ile bağlan" kartı ve her zaman "Çıkış yap".
class ProfileScreen extends StatefulWidget {
  final AuthService authService;

  /// Google hesabı çakışması durumunda kullanıcıya "geçersen şu kadar ürün
  /// kaybolur" uyarısını gösterebilmek için gereken ürün sayısı kaynağı.
  final ProductRepository repository;

  /// "E-posta ile ekle" satırı için `getIngestAlias` çağıran kaynak. Testler
  /// için enjekte edilebilir; verilmezse gerçek Cloud Functions üzerinden
  /// çalışan uygulama tembel oluşturulur.
  final IngestAliasService? ingestAliasService;

  /// "Görünüm" kartındaki tema seçimini kaydeden/uygulayan kaynak. Testler
  /// için enjekte edilebilir (gerçek SharedPreferences'a dokunmadan); aynı
  /// desen [ingestAliasService] ile.
  final ThemeService? themeService;

  /// "Dil" kartındaki dil seçimini kaydeden/uygulayan kaynak — [themeService]
  /// ile birebir aynı desen ve aynı test gerekçesi.
  final LocaleService? localeService;

  /// "Kasayı dışa aktar"/"Harcama raporu" satırlarının Pro gate'i için.
  /// Testler için enjekte edilebilir; verilmezse `PlanService(repository:)`
  /// tembel oluşturulur (aynı desen: `home_screen.dart`daki `_planService`).
  final PlanService? planService;

  /// "Kasayı dışa aktar" satırının CSV/PDF üretim+paylaşım kaynağı. Testler
  /// için enjekte edilebilir; verilmezse gerçek dosya G/Ç'si + paylaşım
  /// sayfası açan uygulama tembel oluşturulur.
  final VaultExportService? exportService;

  /// Pro aktifken "Pro aktif" satırındaki bitiş tarihini okumak için.
  /// Testler için enjekte edilebilir; verilmezse gerçek [RevenueCatService].
  final RevenueCatService? revenueCatService;

  /// "Yönet/İptal" satırının Play Abonelikleri sayfasını açma davranışı.
  /// Testler için enjekte edilebilir; verilmezse `url_launcher`'ın
  /// `launchUrl`'ü (aynı desen: `service_directory_screen.dart`).
  final Future<bool> Function(Uri uri)? openExternalLink;

  const ProfileScreen({
    super.key,
    required this.authService,
    required this.repository,
    this.ingestAliasService,
    this.themeService,
    this.localeService,
    this.planService,
    this.exportService,
    this.revenueCatService,
    this.openExternalLink,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _busy = false;
  bool _deletingAccount = false;

  late final IngestAliasService _ingestAliasService =
      widget.ingestAliasService ?? CloudFunctionsIngestAliasService();

  late final ThemeService _themeService = widget.themeService ?? ThemeService();

  late final LocaleService _localeService =
      widget.localeService ?? LocaleService();

  late final PlanService _planService =
      widget.planService ?? PlanService(repository: widget.repository);

  late final VaultExportService _exportService =
      widget.exportService ?? VaultExportService();

  late final RevenueCatService _revenueCatService =
      widget.revenueCatService ?? const RevenueCatService();

  late final Future<bool> Function(Uri uri) _openExternalLink =
      widget.openExternalLink ?? defaultOpenExternalLink;

  /// "Mühür Pro" satırının şu anki durumu — bkz. [_refreshPlanStatus]. Pro
  /// zaten aktifken bu satır artık paywall'a DEĞİL, "Pro aktif" durumuna
  /// düşer (regresyon: eskiden `isPro` hiç kontrol edilmiyordu, Pro'ya
  /// geçmiş bir kullanıcı bile tekrar paywall'a düşüyordu).
  late Future<PlanStatus> _planStatusFuture = _planService.watchStatus().first;

  void _refreshPlanStatus() {
    if (!mounted) return;
    // NOT: `setState(() => x = future)` YAZMA — arrow body atama ifadesinin
    // DEĞERİNİ (bir `Future`) döner, Flutter "setState() callback argument
    // returned a Future" ile çöker. Blok gövdesi şart.
    setState(() {
      _planStatusFuture = _planService.watchStatus().first;
    });
  }

  /// "Kasayı dışa aktar"/"Harcama raporu" için ortak Pro gate: ücretsizse
  /// [showProScreen] açar; yalnız gerçek satın alma/geri yükleme başarılı
  /// olursa `true` döner ve akış devam eder. Pro zaten `true` ise Pro ekranı
  /// hiç açılmaz.
  Future<bool> _ensureProAccess(String trigger) async {
    final status = await _planService.watchStatus().first;
    if (status.isPro) return true;
    if (!mounted) return false;
    final user = widget.authService.currentUser;
    final result = await showProScreen(
      context,
      uid: user?.uid,
      trigger: trigger,
      authService: widget.authService,
      repository: widget.repository,
    );
    _refreshPlanStatus();
    return result;
  }

  Future<void> _openProScreen() async {
    final user = widget.authService.currentUser;
    await showProScreen(
      context,
      uid: user?.uid,
      trigger: 'profile',
      authService: widget.authService,
      repository: widget.repository,
    );
    _refreshPlanStatus();
  }

  Future<void> _openManageSubscription() =>
      openPlaySubscriptions(launch: _openExternalLink);

  Future<void> _openPrivacyPolicy() async {
    final languageCode = _effectivePrivacyPolicyLanguageCode(context);
    final uri = languageCode == 'tr'
        ? _privacyPolicyUriTr
        : _privacyPolicyUriEn;
    try {
      await _openExternalLink(uri);
    } catch (_) {
      // Tarayıcı açılamazsa sessiz kal — [_openManageSubscription] ile aynı
      // davranış; kullanıcı tekrar dokunabilir.
    }
  }

  Future<void> _openExport() async {
    if (!await _ensureProAccess('export')) return;
    if (!mounted) return;

    List<Product> products;
    try {
      products = await widget.repository.watchProducts().first;
    } catch (_) {
      products = const [];
    }
    if (!mounted) return;

    if (products.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).exportEmptyVaultMessage),
        ),
      );
      return;
    }

    final format = await showVaultExportFormatSheet(context);
    if (format == null || !mounted) return;

    final l10n = AppLocalizations.of(context);
    try {
      await _exportService.export(products, l10n, format: format);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.exportFailedSnackbar('$e'))));
    }
  }

  Future<void> _openSpendingReport() async {
    if (!await _ensureProAccess('report')) return;
    if (!mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => SpendingReportScreen(repository: widget.repository),
      ),
    );
  }

  /// Gerçek akış (bağlanma + hesap çakışması çözümü) artık paylaşılan
  /// [connectGoogleAccount]'ta — misafir şeridindeki ("Kasa" sekmesi)
  /// "Giriş yap" butonuyla AYNI fonksiyonu kullanır, kod tekrarı yapılmaz
  /// (bkz. dosya başındaki fonksiyon dokümantasyonu).
  Future<void> _connectGoogle() async {
    await connectGoogleAccount(
      context: context,
      authService: widget.authService,
      repository: widget.repository,
      onBusyChanged: (busy) {
        if (mounted) setState(() => _busy = busy);
      },
    );
  }

  /// [_connectGoogle] ile AYNI desen, Apple için — bkz. `connectAppleAccount`
  /// belgesi (Guideline 4.8).
  Future<void> _connectApple() async {
    await connectAppleAccount(
      context: context,
      authService: widget.authService,
      repository: widget.repository,
      onBusyChanged: (busy) {
        if (mounted) setState(() => _busy = busy);
      },
    );
  }

  Future<void> _openFeedback() async {
    final sent = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => const FeedbackScreen()));
    if (sent == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).feedbackSentSnackbar),
        ),
      );
    }
  }

  Future<void> _signOut() async {
    setState(() => _busy = true);
    try {
      await widget.authService.signOut();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).signOutFailed('$e')),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// İlk uyarı diyaloğu: neyin silineceğini (ürün sayısı, belgeler, varsa
  /// e-posta adresi) net biçimde sayar. Misafirde "hesabın" yerine "kasan"
  /// dili kullanılır — henüz bağlı bir Google hesabı yok. `true` dönerse
  /// kullanıcı devam etmeyi seçmiştir (henüz silme YAPILMAZ — bkz.
  /// [_DeleteAccountConfirmDialog], yazılı onay ikinci adımdır).
  Future<bool> _showDeleteWarningDialog(AuthUserInfo? user) async {
    final isAnonymous = user == null || user.isAnonymous;

    var productCount = 0;
    try {
      productCount = (await widget.repository.watchProducts().first).length;
    } catch (_) {
      // Sayım alınamazsa 0 ürünle devam — uyarı diyaloğu yine de açılmalı
      // (bkz. _resolveAccountInUse'daki aynı desen).
    }
    if (!mounted) return false;

    final l10n = AppLocalizations.of(context);
    final title = isAnonymous
        ? l10n.deleteAccountWarningTitleGuest
        : l10n.deleteAccountWarningTitleLinked;
    final body = isAnonymous
        ? l10n.deleteAccountWarningBodyGuest(productCount)
        : l10n.deleteAccountWarningBodyLinked(
            productCount,
            user.email ?? l10n.unknownUser,
          );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(AppLocalizations.of(dialogContext).cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppPalette.danger),
            child: Text(
              AppLocalizations.of(dialogContext).deleteAccountWarningContinue,
            ),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  /// Uçtan uca silme akışı: (1) neyin silineceğini sayan uyarı diyaloğu,
  /// (2) SİL/DELETE yazılı onay diyaloğu, (3) sunucu çağrısı + signOut.
  /// Herhangi bir adımda vazgeçilirse hiçbir şey silinmez.
  Future<void> _confirmAndDeleteAccount() async {
    final user = widget.authService.currentUser;
    final wantsToProceed = await _showDeleteWarningDialog(user);
    if (!mounted || !wantsToProceed) return;

    final typedConfirmed = await showDialog<bool>(
      context: context,
      builder: (_) => const _DeleteAccountConfirmDialog(),
    );
    if (!mounted || typedConfirmed != true) return;

    setState(() => _deletingAccount = true);
    try {
      await widget.authService.deleteAccount();
      if (!mounted) return;
      // NOT: Bu noktadan sonra bu ekran çoğunlukla zaten yerini yeni (taze
      // anonim) bir HomeScreen/ProfileScreen ağacına bırakmış olur —
      // deleteAccount() içindeki signOut() aynı _AppBootstrap kök
      // StreamBuilder'ını (main.dart) tetikler, normal "Çıkış yap" akışıyla
      // BİREBİR aynı yol. `mounted` kontrolü bu yarışı güvenli karşılar:
      // ekran hâlâ ayaktaysa kısa bilgi gösterilir, değilse sessizce geçilir
      // (_connectGoogle'daki aynı desen).
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).deleteAccountSuccessSnackbar,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.deleteAccountFailed('$e')),
          action: SnackBarAction(
            label: l10n.retryLabel,
            // Kullanıcı hiç "silindi" sanmasın diye baştan (uyarı +
            // yazılı onay dahil) yeniden başlatılır — yarım kalmış bir
            // silme denemesinden sonra tek tıkla tekrar onay ATLANMAZ.
            onPressed: _confirmAndDeleteAccount,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _deletingAccount = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = MuhurColors.of(context);
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.navProfile)),
      body: SafeArea(
        child: StreamBuilder<AuthUserInfo?>(
          stream: widget.authService.authStateChanges(),
          initialData: widget.authService.currentUser,
          builder: (context, snapshot) {
            final user = snapshot.data;
            final isAnonymous = user == null || user.isAnonymous;
            // Google'a bağlanma/çıkış/hesap silme birbiriyle ÇAKIŞMASIN diye
            // tek bir ortak meşgul bayrağı — herhangi biri sürerken diğer
            // ikisi de devre dışı kalır.
            final busy = _busy || _deletingAccount;

            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                // Header ve "Mühür Pro" satırı TEK kaynaktan (`_planStatusFuture`)
                // besleniyor — regresyon: eskiden bu satır `isPro`'yu hiç
                // kontrol etmiyordu, Pro'ya geçmiş bir kullanıcı tekrar
                // paywall'a düşüyordu (bkz. `_ProActiveRow`/`_openProScreen`).
                FutureBuilder<PlanStatus>(
                  future: _planStatusFuture,
                  builder: (context, planSnapshot) {
                    final isPro = planSnapshot.data?.isPro ?? false;
                    // Rozet YALNIZ plan durumu okunduktan sonra ve ücretsiz
                    // kullanıcıya gösterilir — yükleme sırasında "PRO" yanıp
                    // sönüp Pro kullanıcıdan kaybolmasın.
                    final locked =
                        planSnapshot.connectionState == ConnectionState.done &&
                        !isPro;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _ProfileHeader(
                          user: user,
                          colors: colors,
                          isPro: isPro,
                        ),
                        const SizedBox(height: 16),
                        // Saha bulgusu (2026-08-31): bu kart eskiden sayfanın
                        // sonuna yakındı (Pro/dışa aktarma/harcama/görünüm/dil
                        // kartlarının ARDINDAN) — misafir kullanıcı giriş
                        // seçeneğini görmeden sayfadan çıkıyordu. Başlığın
                        // hemen altına, ilk görülecek eylem olarak taşındı.
                        if (isAnonymous) ...[
                          _ConnectGoogleCard(
                            busy: busy,
                            onTap: _connectGoogle,
                            // Guideline 4.8 — Google girişi sunulan iOS'ta
                            // Apple girişi de EŞİT ağırlıkta sunulmalı (bkz.
                            // `core/feature_flags.dart`). `null` verilirse
                            // kart Apple düğmesini hiç göstermez (Android
                            // varsayılanı).
                            onAppleTap: FeatureFlags.appleSignInEnabled
                                ? _connectApple
                                : null,
                            colors: colors,
                          ),
                          const SizedBox(height: 16),
                        ],
                        if (isPro)
                          _ProActiveRow(
                            colors: colors,
                            revenueCatService: _revenueCatService,
                            onManageTap: _openManageSubscription,
                            onTap: _openProScreen,
                          )
                        else
                          _ProEntryRow(colors: colors, onTap: _openProScreen),
                        const SizedBox(height: 16),
                        // Bu iki satır Pro'ya kilitli — ücretsizken satırın
                        // kendisinde söylenir; yoksa sıradan bir ayar satırı
                        // gibi görünüp dokunulunca habersiz paywall açıyordu.
                        _ExportVaultEntryRow(
                          colors: colors,
                          onTap: _openExport,
                          locked: locked,
                        ),
                        const SizedBox(height: 16),
                        _SpendingReportEntryRow(
                          colors: colors,
                          onTap: _openSpendingReport,
                          locked: locked,
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),
                _AppearanceCard(colors: colors, themeService: _themeService),
                const SizedBox(height: 16),
                _LanguageCard(colors: colors, localeService: _localeService),
                const SizedBox(height: 16),
                if (user != null) ...[
                  // Anonim kullanıcıda alias GÖSTERİLMEZ/ÜRETİLMEZ — geçici
                  // adres hesap geçişinde sahipsiz kalıyordu. Yalnız istemci
                  // tarafında gating: getIngestAlias sunucu tarafında hâlâ
                  // anonim kullanıcı için de çalışır (bilinçli, sunucu
                  // değişikliği yok), burada çağrısı hiç TETİKLENMİYOR.
                  if (isAnonymous)
                    _EmailConnectGate(colors: colors, onTap: _connectGoogle)
                  else
                    _EmailIngestRow(
                      colors: colors,
                      service: _ingestAliasService,
                    ),
                  const SizedBox(height: 16),
                ],
                _FeedbackEntryRow(colors: colors, onTap: _openFeedback),
                const SizedBox(height: 16),
                // Şartsız her zaman görünür/tıklanabilir — uygunluk kontrolü
                // yalnız [ReviewService.maybeRequestReview] (otomatik diyalog)
                // içindir, bu manuel satır her zaman mağaza sayfasını açar.
                // YALNIZ ANDROID: Mühür şu an yalnız Android'de yayında, iOS
                // henüz Apple Developer onayı bekliyor — gerçek bir App
                // Store ID yok. `in_app_review` paketi iOS/macOS'ta
                // `appStoreId` şartı koşuyor; vermeden çağrılırsa
                // ArgumentError fırlatıyor (ReviewService yutuyor ama sonuç
                // sessiz no-op oluyor). Satırı iOS'ta hiç göstermiyoruz.
                if (defaultTargetPlatform == TargetPlatform.android) ...[
                  _RateAppEntryRow(
                    colors: colors,
                    onTap: ReviewService.openStoreListing,
                  ),
                  const SizedBox(height: 16),
                ],
                // Yasal: gizlilik politikası hesap silme/çıkış bloğunun hemen
                // üstünde — hesabıyla ilgili karar veren kullanıcı verisine ne
                // olduğunu aynı yerde görebilsin.
                _PrivacyPolicyRow(colors: colors, onTap: _openPrivacyPolicy),
                const SizedBox(height: 16),
                // "Çıkış yap" NÖTR: geri alınabilir, sıradan bir işlem.
                // Kırmızı/tehlike vurgusu yalnız GERİ ALINAMAZ olan "Hesabı
                // sil"e ait — ikisi aynı stildeyken misafir modda eşit ağırlıkta
                // görünüp kafa karıştırıyordu.
                OutlinedButton.icon(
                  onPressed: busy ? null : _signOut,
                  icon: const Icon(PhosphorIconsFill.signOut, size: 18),
                  label: Text(l10n.signOut),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.onSurface,
                    side: BorderSide(color: colors.cardBorder),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: busy ? null : _confirmAndDeleteAccount,
                  icon: _deletingAccount
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(PhosphorIconsFill.trash, size: 18),
                  label: Text(
                    _deletingAccount
                        ? l10n.deleteAccountDeletingLabel
                        : l10n.deleteAccountMenuTitle,
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppPalette.danger,
                    side: const BorderSide(color: AppPalette.danger),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Hesap silmenin ikinci (yazılı) onay adımı: kullanıcı tam olarak
/// [AppLocalizations.deleteAccountConfirmWord] ("SİL"/"DELETE") yazmadıkça
/// onay düğmesi pasif kalır — yanlış/eksik yazımda ASLA aktifleşmez.
class _DeleteAccountConfirmDialog extends StatefulWidget {
  const _DeleteAccountConfirmDialog();

  @override
  State<_DeleteAccountConfirmDialog> createState() =>
      _DeleteAccountConfirmDialogState();
}

class _DeleteAccountConfirmDialogState
    extends State<_DeleteAccountConfirmDialog> {
  final _controller = TextEditingController();
  String _typed = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final word = l10n.deleteAccountConfirmWord;
    // Tam ve BÜYÜK/küçük harf duyarlı eşleşme — kenar boşluğu (klavye
    // önerisi vb.) dışında hoşgörü YOK, "silmek istiyorum" gibi yaklaşık
    // yazımlar düğmeyi asla aktifleştirmemeli.
    final matches = _typed.trim() == word;

    return AlertDialog(
      title: Text(l10n.deleteAccountConfirmTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.deleteAccountConfirmInstruction(word)),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              hintText: word,
            ),
            onChanged: (value) => setState(() => _typed = value),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: matches ? () => Navigator.of(context).pop(true) : null,
          style: FilledButton.styleFrom(backgroundColor: AppPalette.danger),
          child: Text(l10n.deleteAccountConfirmButton),
        ),
      ],
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  final AuthUserInfo? user;
  final MuhurColors colors;

  /// Pro aktifken başlığın yanında [ProBadge] gösterilir; değilken hiç
  /// render edilmez (bkz. dosya başındaki `ProfileScreen` build metodu).
  final bool isPro;

  const _ProfileHeader({
    required this.user,
    required this.colors,
    required this.isPro,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isAnonymous = user == null || user!.isAnonymous;
    final title = isAnonymous
        ? l10n.guestUserTitle
        : (user!.displayName?.trim().isNotEmpty == true
              ? user!.displayName!
              : (user!.email ?? l10n.unknownUser));
    final subtitle = isAnonymous ? l10n.guestVaultSubtitle : user!.email;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.cardBorder),
      ),
      child: Row(
        children: [
          _ProfileAvatar(user: user),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isPro) ...[const SizedBox(width: 6), const ProBadge()],
                  ],
                ),
                if (subtitle != null && subtitle.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: colors.sectionLabel,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileAvatar extends StatelessWidget {
  final AuthUserInfo? user;

  const _ProfileAvatar({required this.user});

  @override
  Widget build(BuildContext context) {
    final photoUrl = user?.photoUrl;
    return SizedBox(
      width: 48,
      height: 48,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppPalette.primary,
          shape: BoxShape.circle,
          image: photoUrl != null && photoUrl.isNotEmpty
              ? DecorationImage(
                  image: NetworkImage(photoUrl),
                  fit: BoxFit.cover,
                )
              : null,
        ),
        child: photoUrl != null && photoUrl.isNotEmpty
            ? null
            : Center(
                child: MediaQuery.withNoTextScaling(
                  child: Text(
                    avatarInitialFor(user),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                  ),
                ),
              ),
      ),
    );
  }
}

/// Profildeki her zaman erişilebilir "Mühür Pro" giriş noktası.
class _ProEntryRow extends StatelessWidget {
  final MuhurColors colors;
  final VoidCallback onTap;

  const _ProEntryRow({required this.colors, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.cardBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.iconBoxBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                PhosphorIconsFill.shieldStar,
                size: 18,
                color: AppPalette.accent,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                AppLocalizations.of(context).muhurProTitle,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Icon(
              PhosphorIconsFill.caretRight,
              size: 18,
              color: colors.sectionLabel,
            ),
          ],
        ),
      ),
    );
  }
}

/// Pro AKTİFKEN [_ProEntryRow]'un yerini alır — bug düzeltmesi: eskiden bu
/// alan `isPro` durumundan bağımsız her zaman paywall'a (`showProScreen`)
/// gidiyordu. Artık dokunulmaz bir bilgi satırı + ayrı "Yönet" düğmesi
/// (Play Abonelikleri sayfasını açar).
class _ProActiveRow extends StatelessWidget {
  final MuhurColors colors;
  final RevenueCatService revenueCatService;
  final VoidCallback onManageTap;
  final VoidCallback onTap;

  const _ProActiveRow({
    required this.colors,
    required this.revenueCatService,
    required this.onManageTap,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return InkWell(
      key: const Key('proActiveRow'),
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.cardBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.iconBoxBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                PhosphorIconsFill.crown,
                size: 18,
                color: AppPalette.accent,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.proActiveLabel,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  // Bitiş/yenileme tarihi RevenueCat'ten okunabiliyorsa
                  // gösterilir; ağ hatası/entitlement bilgisi yoksa nötr bir
                  // "aboneliğin aktif" metnine düşülür (asla hata göstermez).
                  FutureBuilder<ProEntitlementStatus?>(
                    future: revenueCatService.getProEntitlement(),
                    builder: (context, snapshot) {
                      final expiry = snapshot.data?.expirationDate;
                      final subtitle = expiry != null
                          ? l10n.proActiveExpirySubtitle(
                              DateFormat('dd.MM.yyyy').format(expiry),
                            )
                          : l10n.proActiveNoExpirySubtitle;
                      return Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: colors.sectionLabel,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              key: const Key('proManageSubscription'),
              onPressed: onManageTap,
              style: TextButton.styleFrom(
                foregroundColor: AppPalette.primary,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
              ),
              child: Text(
                l10n.proManageSubscriptionAction,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Görünüm" kartı — Sistem/Açık/Koyu tema seçimi. Seçim
/// [ThemeService.setThemeMode] ile hem cihaza kaydedilir hem
/// [ThemeService.modeNotifier] üzerinden tüm uygulamaya (main.dart'taki
/// [ValueListenableBuilder]) anında yansır — bu ekranın kendisi de aynı
/// notifier'ı dinleyip seçili seçeneği günceller.
///
/// Görsel gövde [_SettingsChoiceCard]'ta; "Dil" kartıyla AYNI bileşen
/// paylaşılır (bkz. o sınıfın dokümanı).
class _AppearanceCard extends StatelessWidget {
  final MuhurColors colors;
  final ThemeService themeService;

  const _AppearanceCard({required this.colors, required this.themeService});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeService.modeNotifier,
      builder: (context, mode, _) {
        return _SettingsChoiceCard<ThemeMode>(
          cardKey: const Key('appearanceCard'),
          colors: colors,
          icon: PhosphorIconsFill.palette,
          title: l10n.appearanceSectionLabel,
          subtitle: l10n.appearanceCardSubtitle,
          selected: mode,
          onSelected: themeService.setThemeMode,
          choices: [
            _SettingsChoice(
              key: const Key('appearanceSystemChip'),
              value: ThemeMode.system,
              label: l10n.appearanceSystemLabel,
              icon: PhosphorIconsFill.circleHalf,
            ),
            _SettingsChoice(
              key: const Key('appearanceLightChip'),
              value: ThemeMode.light,
              label: l10n.appearanceLightLabel,
              icon: PhosphorIconsFill.sun,
            ),
            _SettingsChoice(
              key: const Key('appearanceDarkChip'),
              value: ThemeMode.dark,
              label: l10n.appearanceDarkLabel,
              icon: PhosphorIconsFill.moon,
            ),
          ],
        );
      },
    );
  }
}

/// "Dil" kartı — Cihaz dili/Türkçe/English. Uygulama dili eskiden YALNIZ
/// cihaz dil listesinden türetiliyordu (`utils/locale_resolver.dart`);
/// artık kullanıcı buradan elle de seçebiliyor. "Cihaz dili" seçeneği
/// [LocaleService.setLocale] `null` demektir ve kararı yine çözümleyiciye
/// bırakır.
///
/// [_AppearanceCard] ile aynı [_SettingsChoiceCard] bileşenini kullanır —
/// çip görünümü tek yerde tanımlı, iki kart otomatik tutarlı.
class _LanguageCard extends StatelessWidget {
  final MuhurColors colors;
  final LocaleService localeService;

  const _LanguageCard({required this.colors, required this.localeService});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return ValueListenableBuilder<Locale?>(
      valueListenable: LocaleService.localeNotifier,
      builder: (context, locale, _) {
        return _SettingsChoiceCard<String?>(
          cardKey: const Key('languageCard'),
          colors: colors,
          icon: PhosphorIconsFill.translate,
          title: l10n.languageSectionLabel,
          subtitle: l10n.languageCardSubtitle,
          // Seçim karşılaştırması `Locale` nesnesi yerine dil KODU üzerinden:
          // kayıttan/çözümleyiciden gelen `Locale('tr')` ile `Locale('tr','TR')`
          // eşit değildir, kod karşılaştırması bu tuzağı tamamen kapatır.
          selected: locale?.languageCode,
          onSelected: (code) =>
              localeService.setLocale(code == null ? null : Locale(code)),
          choices: [
            _SettingsChoice(
              key: const Key('languageSystemChip'),
              value: null,
              label: l10n.languageSystemLabel,
              icon: PhosphorIconsFill.deviceMobile,
            ),
            _SettingsChoice(
              key: const Key('languageTrChip'),
              value: 'tr',
              label: l10n.languageTurkishLabel,
              icon: PhosphorIconsFill.chatCircleText,
            ),
            _SettingsChoice(
              key: const Key('languageEnChip'),
              value: 'en',
              label: l10n.languageEnglishLabel,
              icon: PhosphorIconsFill.globe,
            ),
          ],
        );
      },
    );
  }
}

/// [_SettingsChoiceCard]'ın tek bir seçeneği.
class _SettingsChoice<T> {
  final Key key;
  final T value;
  final String label;
  final IconData icon;

  const _SettingsChoice({
    required this.key,
    required this.value,
    required this.label,
    required this.icon,
  });
}

/// Profil'deki ayar kartlarının ("Görünüm" ve "Dil") ORTAK gövdesi.
///
/// Başlık bloğu diğer profil satırlarıyla ([_ExportVaultEntryRow],
/// [_SpendingReportEntryRow], [_FeedbackEntryRow]) aynı görsel dili kullanır —
/// 34'lük ikon kutusu + 14 kalın başlık + 12.5 alt başlık — altındaki seçim
/// şeridi ise eşit üçe bölünmüş, ikonlu segmentlerden oluşur. Eski hâl
/// (küçük büyük-harf etiket + sola yaslı hap çipler) ekrandaki diğer hiçbir
/// kartla eşleşmiyordu, kullanıcı geri bildirimi bunun üzerine geldi.
///
/// Taşma güvenliği: segmentler [Expanded] ile eşit genişlikte, etiket
/// [FittedBox] `scaleDown` içinde — büyük `textScaler`'da (2.0'a kadar
/// doğrulandı) etiket kırpılmadan küçülür, satır asla taşmaz.
class _SettingsChoiceCard<T> extends StatelessWidget {
  final Key cardKey;
  final MuhurColors colors;
  final IconData icon;
  final String title;
  final String subtitle;
  final List<_SettingsChoice<T>> choices;
  final T selected;
  final ValueChanged<T> onSelected;

  const _SettingsChoiceCard({
    required this.cardKey,
    required this.colors,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.choices,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      key: cardKey,
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.iconBoxBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: AppPalette.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: colors.sectionLabel,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              for (var i = 0; i < choices.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _SettingsChoiceTile(
                    key: choices[i].key,
                    colors: colors,
                    label: choices[i].label,
                    icon: choices[i].icon,
                    selected: choices[i].value == selected,
                    onTap: () => onSelected(choices[i].value),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// [_SettingsChoiceCard]'ın tek segmenti: üstte ikon, altında etiket.
/// Seçili hâl DOLU petrol zemin + beyaz yazı DEĞİL — koyu temada bu kombinasyon
/// düşük kontrast veriyordu; onun yerine tonlu zemin + renkli kenarlık +
/// renkli mürekkep (bkz. [MuhurColors.selectionInk] ve komşuları).
class _SettingsChoiceTile extends StatelessWidget {
  final MuhurColors colors;
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _SettingsChoiceTile({
    super.key,
    required this.colors,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? colors.selectionInk : colors.sectionLabel;

    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? colors.selectionBg : colors.iconBoxBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? colors.selectionBorder : colors.cardBorder,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20, color: foreground),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.bold : FontWeight.w600,
                    color: foreground,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Gizlilik Politikası" satırı — yayındaki politikayı ([_privacyPolicyUri])
/// tarayıcıda açar. Uygulama içinde politikaya erişim hem Play Console
/// gereği hem kullanıcı güveni için şart; eskiden hiçbir ekranda yoktu.
class _PrivacyPolicyRow extends StatelessWidget {
  final MuhurColors colors;
  final VoidCallback onTap;

  const _PrivacyPolicyRow({required this.colors, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return InkWell(
      key: const Key('privacyPolicyRow'),
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.cardBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.iconBoxBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                PhosphorIconsFill.shieldCheck,
                size: 18,
                color: colors.iconBoxFg,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.privacyPolicyRowTitle,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    l10n.privacyPolicyRowSubtitle,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: colors.sectionLabel,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Icon(
              PhosphorIconsFill.arrowSquareOut,
              size: 18,
              color: colors.sectionLabel,
            ),
          ],
        ),
      ),
    );
  }
}

/// "Geri bildirim gönder" satırı — Profil'den her zaman erişilebilir.
class _FeedbackEntryRow extends StatelessWidget {
  final MuhurColors colors;
  final VoidCallback onTap;

  const _FeedbackEntryRow({required this.colors, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.cardBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.iconBoxBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                PhosphorIconsFill.chatCircleText,
                size: 18,
                color: colors.iconBoxFg,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                AppLocalizations.of(context).feedbackMenuTitle,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Icon(
              PhosphorIconsFill.caretRight,
              size: 18,
              color: colors.sectionLabel,
            ),
          ],
        ),
      ),
    );
  }
}

/// "Uygulamayı değerlendir" satırı — Profil'den her zaman erişilebilir,
/// şartsız Play mağaza sayfasını açar ([ReviewService.openStoreListing]).
/// Otomatik diyalog uygunluk şartına tabidir; bu MANUEL satır değildir.
class _RateAppEntryRow extends StatelessWidget {
  final MuhurColors colors;
  final VoidCallback onTap;

  const _RateAppEntryRow({required this.colors, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.cardBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.iconBoxBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                PhosphorIconsFill.star,
                size: 18,
                color: colors.iconBoxFg,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                AppLocalizations.of(context).rateAppMenuTitle,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Icon(
              PhosphorIconsFill.caretRight,
              size: 18,
              color: colors.sectionLabel,
            ),
          ],
        ),
      ),
    );
  }
}

/// "Kasayı dışa aktar" satırı — Pro gate'i [_ProfileScreenState._openExport]
/// uygular; bu widget yalnız görünümdür. [_EmailIngestRow] ile aynı iki
/// satırlı (başlık + alt bilgi) düzen.
class _ExportVaultEntryRow extends StatelessWidget {
  final MuhurColors colors;
  final VoidCallback onTap;

  /// Ücretsiz kullanıcıda `true` — başlığın yanında [ProLockBadge] görünür.
  final bool locked;

  const _ExportVaultEntryRow({
    required this.colors,
    required this.onTap,
    this.locked = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return InkWell(
      key: const Key('exportVaultRow'),
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.cardBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.iconBoxBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                PhosphorIconsFill.export,
                size: 18,
                color: colors.iconBoxFg,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          l10n.exportVaultRowTitle,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (locked) ...[
                        const SizedBox(width: 6),
                        const ProLockBadge(),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    l10n.exportVaultRowSubtitle,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: colors.sectionLabel,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Icon(
              PhosphorIconsFill.caretRight,
              size: 18,
              color: colors.sectionLabel,
            ),
          ],
        ),
      ),
    );
  }
}

/// "Harcama raporu" satırı — Pro gate'i
/// [_ProfileScreenState._openSpendingReport] uygular.
class _SpendingReportEntryRow extends StatelessWidget {
  final MuhurColors colors;
  final VoidCallback onTap;

  /// Ücretsiz kullanıcıda `true` — başlığın yanında [ProLockBadge] görünür.
  final bool locked;

  const _SpendingReportEntryRow({
    required this.colors,
    required this.onTap,
    this.locked = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return InkWell(
      key: const Key('spendingReportRow'),
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.cardBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.iconBoxBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                PhosphorIconsFill.chartPie,
                size: 18,
                color: colors.iconBoxFg,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          l10n.spendingReportRowTitle,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (locked) ...[
                        const SizedBox(width: 6),
                        const ProLockBadge(),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    l10n.spendingReportRowSubtitle,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: colors.sectionLabel,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Icon(
              PhosphorIconsFill.caretRight,
              size: 18,
              color: colors.sectionLabel,
            ),
          ],
        ),
      ),
    );
  }
}

/// "E-posta ile ekle" satırının anonim kullanıcıdaki karşılığı — alias
/// göstermek/üretmek yerine kalıcı bir adres için önce Google'a bağlanmaya
/// yönlendirir. `getIngestAlias` bu dalda hiç ÇAĞRILMAZ.
class _EmailConnectGate extends StatelessWidget {
  final MuhurColors colors;
  final VoidCallback onTap;

  const _EmailConnectGate({required this.colors, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.cardBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.iconBoxBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                PhosphorIconsFill.at,
                size: 18,
                color: colors.iconBoxFg,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.emailIngestTitle,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    l10n.connectGoogleForEmailSubtitle,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: colors.sectionLabel,
                    ),
                    maxLines: 2,
                  ),
                ],
              ),
            ),
            Icon(
              PhosphorIconsFill.caretRight,
              size: 18,
              color: colors.sectionLabel,
            ),
          ],
        ),
      ),
    );
  }
}

/// "E-posta ile ekle" satırı — alias'ı gösterir + kopyala butonu. Sunucudaki
/// `INGEST_DOMAIN` hâlâ yer tutucuysa (`getIngestAlias` -> `active: false`)
/// "Çok yakında" rozeti gösterilir ve kopyalama devre dışı kalır.
class _EmailIngestRow extends StatefulWidget {
  final MuhurColors colors;
  final IngestAliasService service;

  const _EmailIngestRow({required this.colors, required this.service});

  @override
  State<_EmailIngestRow> createState() => _EmailIngestRowState();
}

class _EmailIngestRowState extends State<_EmailIngestRow> {
  late final Future<IngestAliasResult> _future = widget.service.getAlias();

  Future<void> _copy(String alias) async {
    await Clipboard.setData(ClipboardData(text: alias));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).copiedSnackbar)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final l10n = AppLocalizations.of(context);

    return FutureBuilder<IngestAliasResult>(
      future: _future,
      builder: (context, snapshot) {
        final result = snapshot.data;
        final loading = snapshot.connectionState != ConnectionState.done;
        final failed = !loading && (snapshot.hasError || result == null);
        final active = result?.active ?? false;

        final subtitle = loading
            ? l10n.loadingEllipsis
            : failed
            ? l10n.currentlyUnavailable
            : result!.alias;

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.cardBorder),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.iconBoxBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  PhosphorIconsFill.at,
                  size: 18,
                  color: colors.iconBoxFg,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            l10n.emailIngestTitle,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (!loading && !failed && !active) ...[
                          const SizedBox(width: 6),
                          // Flexible ŞART: dar ekran + büyük yazı ölçeğinde
                          // ("Çok yakında" 2.0'da) rozet satırdan taşıyordu
                          // (375dp/2.0'da 23 px). Rozet artık kalan alana
                          // sığar, sığmazsa kendi metnini kısaltır.
                          Flexible(child: _SoonBadge(colors: colors)),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: colors.sectionLabel,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    // Bu satır yalnız Google'a bağlı kullanıcıda gösterilir
                    // (bkz. ProfileScreen.build — isAnonymous dalında bunun
                    // yerine _EmailConnectGate render edilir) — adresin
                    // kalıcı olduğunu, misafir alias'ı gibi hesap
                    // geçişinde kaybolmayacağını hatırlatır.
                    if (!loading && !failed) ...[
                      const SizedBox(height: 2),
                      Text(
                        l10n.emailAddressPermanentNote,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: colors.sectionLabel,
                        ),
                        maxLines: 2,
                      ),
                    ],
                  ],
                ),
              ),
              if (!loading && !failed)
                IconButton(
                  icon: const Icon(PhosphorIconsFill.copy, size: 18),
                  tooltip: l10n.copyTooltip,
                  onPressed: active ? () => _copy(result!.alias) : null,
                ),
            ],
          ),
        );
      },
    );
  }
}

class _SoonBadge extends StatelessWidget {
  final MuhurColors colors;

  const _SoonBadge({required this.colors});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: colors.warningBg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        AppLocalizations.of(context).comingSoonBadge,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.bold,
          color: colors.warningText,
        ),
      ),
    );
  }
}

class _ConnectGoogleCard extends StatelessWidget {
  final bool busy;
  final VoidCallback onTap;

  /// `null` ise Apple düğmesi hiç oluşturulmaz (Android varsayılanı).
  /// Verildiğinde Google'ınkiyle EŞİT ağırlıkta gösterilir (Guideline 4.8).
  final VoidCallback? onAppleTap;
  final MuhurColors colors;

  const _ConnectGoogleCard({
    required this.busy,
    required this.onTap,
    this.onAppleTap,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.warningBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.warningBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppLocalizations.of(context).backupVaultTitle,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.bold,
              color: colors.warningText,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            AppLocalizations.of(context).backupVaultBody,
            style: TextStyle(fontSize: 12.5, color: colors.warningText),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: busy ? null : onTap,
              icon: busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(PhosphorIconsFill.googleLogo, size: 20),
              label: Text(AppLocalizations.of(context).connectWithGoogle),
              style: FilledButton.styleFrom(
                backgroundColor: AppPalette.primary,
                foregroundColor: Colors.white,
              ),
            ),
          ),
          if (onAppleTap != null) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: busy ? null : onAppleTap,
                icon: busy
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
                        size: 20,
                        color: Colors.white,
                      ),
                label: Text(AppLocalizations.of(context).connectWithApple),
                // Apple'ın sabit "siyah düğme" kuralı — tema/palet token'ı
                // DEĞİL, her iki temada da aynı görünür.
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.black,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
