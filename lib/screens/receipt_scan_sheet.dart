import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../l10n/generated/app_localizations.dart';
import '../theme/app_theme.dart';

/// FAB'a dokununca gösterilen kaynak seçimi.
enum ReceiptScanChoice { camera, gallery, pdf, manual }

/// "Fatura tara (kamera)" / "Galeriden seç" / "PDF seç" / "Elle ekle"
/// seçeneklerini gösteren bottom sheet'i açar; seçilen [ReceiptScanChoice]'ı
/// döner (kullanıcı dışarı dokunursa `null`).
Future<ReceiptScanChoice?> showReceiptScanSheet(BuildContext context) {
  return showModalBottomSheet<ReceiptScanChoice>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (_) => const ReceiptScanSheetContent(),
  );
}

/// Bottom sheet'in içeriği — saf sunum widget'ı, Navigator.pop ile sonucu
/// döner. Ayrı bir widget olarak test edilebilir olması için dışa açık.
class ReceiptScanSheetContent extends StatelessWidget {
  const ReceiptScanSheetContent({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = MuhurColors.of(context);
    final l10n = AppLocalizations.of(context);

    return SafeArea(
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: colors.cardBorder),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 4),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: colors.cardBorder,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(height: 8),
            _ScanOption(
              icon: PhosphorIconsFill.camera,
              label: l10n.scanCamera,
              colors: colors,
              onTap: () => Navigator.of(context).pop(ReceiptScanChoice.camera),
            ),
            _ScanOption(
              icon: PhosphorIconsFill.imagesSquare,
              label: l10n.scanGallery,
              colors: colors,
              onTap: () => Navigator.of(context).pop(ReceiptScanChoice.gallery),
            ),
            _ScanOption(
              icon: PhosphorIconsFill.filePdf,
              label: l10n.scanPdf,
              colors: colors,
              onTap: () => Navigator.of(context).pop(ReceiptScanChoice.pdf),
            ),
            _ScanOption(
              icon: PhosphorIconsFill.notePencil,
              label: l10n.scanManual,
              colors: colors,
              onTap: () => Navigator.of(context).pop(ReceiptScanChoice.manual),
            ),
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }
}

class _ScanOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final MuhurColors colors;
  final VoidCallback onTap;

  const _ScanOption({
    required this.icon,
    required this.label,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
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
              child: Icon(icon, size: 18, color: AppPalette.primary),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
