import 'package:firebase_auth/firebase_auth.dart' show AuthCredential;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

import '../data/product_repository.dart';
import '../l10n/generated/app_localizations.dart';
import '../services/auth_service.dart';
import '../services/ingest_alias_service.dart';
import '../theme/app_theme.dart';
import '../utils/avatar_initial.dart';
import 'feedback_screen.dart';
import 'pro_screen.dart';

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

  const ProfileScreen({
    super.key,
    required this.authService,
    required this.repository,
    this.ingestAliasService,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _busy = false;

  late final IngestAliasService _ingestAliasService =
      widget.ingestAliasService ?? CloudFunctionsIngestAliasService();

  Future<void> _connectGoogle() async {
    setState(() => _busy = true);
    try {
      await widget.authService.continueWithGoogle();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).googleConnected)),
      );
    } on GoogleSignInCancelledException {
      // Kullanıcı vazgeçti — sessizce kal.
    } on GoogleAccountInUseException catch (e) {
      await _resolveAccountInUse(e.credential);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).connectFailed('$e')),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Google hesabı başka bir uid'e bağlıysa: kullanıcıya bu cihazdaki anonim
  /// kasadaki ürün sayısını göstererek "mevcut hesaba geç" ya da "vazgeç"
  /// seçeneği sunar. Geçiş onaylanırsa anonim verinin erişimi kaybolur.
  Future<void> _resolveAccountInUse(AuthCredential credential) async {
    var productCount = 0;
    try {
      productCount = (await widget.repository.watchProducts().first).length;
    } catch (_) {
      // Sayım alınamazsa uyarıyı 0 ürünle de gösterebiliriz; akış durmasın.
    }
    if (!mounted) return;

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
    if (confirmed != true || !mounted) return;

    try {
      await widget.authService.signInWithGoogleCredential(credential);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).switchFailed('$e')),
        ),
      );
    }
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

            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                _ProfileHeader(user: user, colors: colors),
                const SizedBox(height: 16),
                _ProEntryRow(
                  colors: colors,
                  onTap: () => showProScreen(
                    context,
                    uid: user?.uid,
                    trigger: 'profile',
                  ),
                ),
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
                    _EmailIngestRow(colors: colors, service: _ingestAliasService),
                  const SizedBox(height: 16),
                ],
                if (isAnonymous) ...[
                  _ConnectGoogleCard(
                    busy: _busy,
                    onTap: _connectGoogle,
                    colors: colors,
                  ),
                  const SizedBox(height: 16),
                ],
                _FeedbackEntryRow(colors: colors, onTap: _openFeedback),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _signOut,
                  icon: const Icon(Icons.logout),
                  label: Text(l10n.signOut),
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

class _ProfileHeader extends StatelessWidget {
  final AuthUserInfo? user;
  final MuhurColors colors;

  const _ProfileHeader({required this.user, required this.colors});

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
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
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
                Icons.shield_rounded,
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
            Icon(Icons.chevron_right, color: colors.sectionLabel),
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
              child: const Icon(
                Icons.chat_bubble_outline,
                size: 18,
                color: AppPalette.primary,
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
            Icon(Icons.chevron_right, color: colors.sectionLabel),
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
              child: const Icon(
                Icons.alternate_email,
                size: 18,
                color: AppPalette.primary,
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
            Icon(Icons.chevron_right, color: colors.sectionLabel),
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
                child: const Icon(
                  Icons.alternate_email,
                  size: 18,
                  color: AppPalette.primary,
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
                          _SoonBadge(colors: colors),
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
                  icon: const Icon(Icons.copy_outlined, size: 18),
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
  final MuhurColors colors;

  const _ConnectGoogleCard({
    required this.busy,
    required this.onTap,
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
                  : const Icon(Icons.g_mobiledata, size: 24),
              label: Text(AppLocalizations.of(context).connectWithGoogle),
              style: FilledButton.styleFrom(
                backgroundColor: AppPalette.primary,
                foregroundColor: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
