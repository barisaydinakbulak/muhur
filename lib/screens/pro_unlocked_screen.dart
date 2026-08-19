import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../l10n/generated/app_localizations.dart';
import '../services/plan_service.dart';
import '../theme/app_theme.dart';

/// Başarılı bir Pro satın alması sonrası [ProScreen]'in KENDİ akışı
/// içinden (pop(true) ile kapanmadan HEMEN önce) push edilir — kullanıcıya
/// tam olarak neyin açıldığını gösterir. Kendi [Scaffold]'u var
/// (fullscreenDialog olarak push edilir; Material atası eksikliğine
/// düşmez). Kapandığında (tek buton) [ProScreen] kendi `pop(true)`'sunu
/// çağırır — bu ekran hiçbir değer döndürmez.
Future<void> showProUnlockedScreen(BuildContext context) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => const ProUnlockedScreen(),
    ),
  );
}

/// Listelenen avantajlar KODDA GERÇEKTEN Pro'ya kilitli olan özelliklerle
/// birebir eşleşir (bkz. `plan_service.dart`, `home_screen.dart`
/// `_startBatchScan`, `verification_card.dart`, `profile_screen.dart`
/// `_openExport`/`_openSpendingReport`) — burada uydurma/henüz inşa
/// edilmemiş bir vaat EKLENMEZ.
class ProUnlockedScreen extends StatelessWidget {
  const ProUnlockedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final perks = <(IconData, String)>[
      (
        Icons.all_inclusive_rounded,
        l10n.proFeatureUnlimited(PlanService.freeProductLimit),
      ),
      (Icons.dynamic_feed_rounded, l10n.proFeatureUnlimitedBatchScan),
      (Icons.verified_outlined, l10n.proFeatureNoWatermark),
      (Icons.ios_share_outlined, l10n.proFeatureBackupExport),
      (Icons.pie_chart_outline, l10n.proFeatureSpendingReport),
    ];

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
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            child: Column(
              children: [
                const Icon(
                  PhosphorIconsFill.crown,
                  size: 56,
                  color: AppPalette.accent,
                ),
                const SizedBox(height: 14),
                Text(
                  l10n.proUnlockedTitle,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: AppPalette.proInk,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.proUnlockedSubtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppPalette.proSubtitle,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        for (final perk in perks) ...[
                          _PerkRow(icon: perk.$1, label: perk.$2),
                          const SizedBox(height: 12),
                        ],
                      ],
                    ),
                  ),
                ),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    key: const Key('proUnlockedContinue'),
                    onPressed: () => Navigator.of(context).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppPalette.accent,
                      foregroundColor: AppPalette.ink,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      l10n.proUnlockedContinueButton,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PerkRow extends StatelessWidget {
  final IconData icon;
  final String label;

  const _PerkRow({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: AppPalette.accent),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 7),
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13.5,
                color: AppPalette.proInk,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
