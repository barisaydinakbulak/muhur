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
/// Metne VEYA "Giriş yap" butonuna dokununca [onConnectTap] çağrılır — bu,
/// artık Profil sekmesine geçmez, `home_screen.dart` tarafından DOĞRUDAN
/// Profil sekmesindeki giriş akışıyla AYNI fonksiyona ([connectGoogleAccount],
/// bkz. `screens/profile_screen.dart`) bağlanır: kullanıcı ayrıca sekme
/// değiştirmek zorunda kalmaz (eski davranış "çok saçma" olarak bildirildi).
/// X'e dokununca [onDismiss] çağrılır — kapatma yalnız bu oturum için
/// geçerlidir (bkz. [shouldShowGuestBanner]). [busy] doğru olduğunda buton
/// bir yükleniyor göstergesine döner ve devre dışı kalır.
class GuestBanner extends StatelessWidget {
  final AuthService authService;
  final bool dismissed;
  final VoidCallback onConnectTap;
  final VoidCallback onDismiss;
  final bool busy;

  const GuestBanner({
    super.key,
    required this.authService,
    required this.dismissed,
    required this.onConnectTap,
    required this.onDismiss,
    this.busy = false,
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
            // TEK satır (Row) — bilinçli tercih: bir alt satıra ("Column")
            // ayrı bir buton eklemek şeridin yüksekliğini gözle görülür
            // artırıyordu, üstteki kartlar (halka/uyarı/güven) kalabalık bir
            // kasada "TÜM ÜRÜNLER" bölümünü ilk görünür alanın (+cache
            // extent) dışına itebiliyordu. Buton burada, kapatma X'inin
            // hemen solunda, kompakt biçimde duruyor.
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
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
                    onTap: busy ? null : onConnectTap,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        l10n.guestBannerText,
                        // 2 satırla sınırlı: "Giriş yap" butonu artık asıl
                        // eylem yolu (bkz. dosya başındaki dokümantasyon) —
                        // bu metin yalnız bağlam veriyor. Sınırsız satır
                        // bırakılırsa büyük textScaler'da şerit aşırı
                        // uzayıp altındaki kartları (ör. "TÜM ÜRÜNLER"
                        // bölümü) görünür alanın dışına itebiliyordu.
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.warningText,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                if (busy)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                else
                  OutlinedButton(
                    key: const Key('guestBannerSignInButton'),
                    onPressed: onConnectTap,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.warningText,
                      side: BorderSide(color: colors.warningBorder),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                    ),
                    child: Text(
                      l10n.guestBannerSignInAction,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                const SizedBox(width: 4),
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
