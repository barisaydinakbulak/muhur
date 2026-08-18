import 'package:flutter/material.dart';

import '../l10n/generated/app_localizations.dart';
import '../services/vault_export_service.dart';
import '../theme/app_theme.dart';

/// "Kasayı dışa aktar" satırına dokununca gösterilen format seçim sheet'i —
/// `receipt_scan_sheet.dart`daki [ReceiptScanSheetContent] ile AYNI görsel
/// dil (yuvarlak köşeli, `MuhurColors.card`/`cardBorder`, ikon kutusu +
/// başlık satırı deseni). Seçilen [VaultExportFormat]'ı döner (kullanıcı
/// dışarı dokunursa `null`).
Future<VaultExportFormat?> showVaultExportFormatSheet(BuildContext context) {
  return showModalBottomSheet<VaultExportFormat>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (_) => const VaultExportFormatSheetContent(),
  );
}

class VaultExportFormatSheetContent extends StatelessWidget {
  const VaultExportFormatSheetContent({super.key});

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
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  l10n.exportFormatSheetTitle,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: colors.sectionLabel,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            _FormatOption(
              key: const Key('vaultExportFormatCsv'),
              icon: Icons.table_chart_outlined,
              label: l10n.exportFormatCsv,
              colors: colors,
              onTap: () => Navigator.of(context).pop(VaultExportFormat.csv),
            ),
            _FormatOption(
              key: const Key('vaultExportFormatPdf'),
              icon: Icons.picture_as_pdf_outlined,
              label: l10n.exportFormatPdf,
              colors: colors,
              onTap: () => Navigator.of(context).pop(VaultExportFormat.pdf),
            ),
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }
}

class _FormatOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final MuhurColors colors;
  final VoidCallback onTap;

  const _FormatOption({
    super.key,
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
