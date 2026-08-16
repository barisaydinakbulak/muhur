import 'package:flutter/material.dart';

import '../l10n/generated/app_localizations.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';

/// Saf görünürlük kararı — widget'tan ayrı test edilebilsin diye. Misafir
/// (anonim) kullanıcıya ve şerit bu oturumda kapatılmamışsa gösterilir.
/// Google'a bağlı kullanıcıda ([isAnonymous] false) hiç gösterilmez.
bool shouldShowGuestBanner({
  required bool isAnonymous,
  required bool dismissed,
}) {
  return isAnonymous && !dismissed;
}

/// Kasa ekranının üstünde gösterilen ince "misafir moddasın" bilgi şeridi.
/// Dokununca [onConnectTap] çağrılır (Profil sekmesindeki mevcut Google
/// bağlama akışına yönlendirmek üzere); X'e dokununca [onDismiss] çağrılır —
/// kapatma yalnız bu oturum için geçerlidir (bkz. [shouldShowGuestBanner]).
class GuestBanner extends StatelessWidget {
  final AuthService authService;
  final bool dismissed;
  final VoidCallback onConnectTap;
  final VoidCallback onDismiss;

  const GuestBanner({
    super.key,
    required this.authService,
    required this.dismissed,
    required this.onConnectTap,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthUserInfo?>(
      stream: authService.authStateChanges(),
      initialData: authService.currentUser,
      builder: (context, snapshot) {
        final user = snapshot.data;
        final isAnonymous = user == null || user.isAnonymous;
        if (!shouldShowGuestBanner(
          isAnonymous: isAnonymous,
          dismissed: dismissed,
        )) {
          return const SizedBox.shrink();
        }

        final l10n = AppLocalizations.of(context);
        final colors = MuhurColors.of(context);

        // Görünürken alt boşluğu kendi taşır — gizliyken (SizedBox.shrink)
        // üst listede fazladan boşluk bırakmasın diye burada, dışarıda değil.
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: colors.warningBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: colors.warningBorder),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.shield_outlined,
                  size: 16,
                  color: colors.warningText,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: onConnectTap,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        l10n.guestBannerText,
                        style: TextStyle(
                          color: colors.warningText,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: onDismiss,
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Icon(
                      Icons.close,
                      size: 16,
                      color: colors.warningText,
                      semanticLabel: l10n.guestBannerDismiss,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
