import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../l10n/generated/app_localizations.dart';
import '../theme/app_theme.dart';

/// Pro aktifken profil ekranı başlığında ve ana ekran üst çubuğunda görünen
/// küçük rozet — çağıran taraf `isPro` kontrolünü yapar, bu widget Pro
/// DEĞİLKEN hiç ağaca eklenmemelidir (kendi içinde koşul YOK).
class ProBadge extends StatelessWidget {
  const ProBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('proBadge'),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: AppPalette.accent,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(PhosphorIconsFill.crown, size: 12, color: AppPalette.ink),
          const SizedBox(width: 3),
          Text(
            AppLocalizations.of(context).proBadgeLabel,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
              color: AppPalette.ink,
              height: 1.0,
            ),
            maxLines: 1,
          ),
        ],
      ),
    );
  }
}
