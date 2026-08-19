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
    // Büyük yazı ölçeğinde başlık + dört seçenek ekrana sığmayabilir; sayfa
    // kendi içinde kaydırılabilir olsun diye (taşma yerine kaydırma).
    isScrollControlled: true,
    builder: (_) => const ReceiptScanSheetContent(),
  );
}

/// Bottom sheet'in içeriği — saf sunum widget'ı, Navigator.pop ile sonucu
/// döner. Ayrı bir widget olarak test edilebilir olması için dışa açık.
///
/// Hiyerarşi bilinçli: amiral özellik (kamera ile belge tarama) DOLU petrol
/// bir kart olarak öne çıkar, diğer üç seçenek onun altında sıradan satır
/// olarak durur. Galeri/PDF satırlarının alt metni "birden fazla
/// seçebilirsin" diyerek toplu taramayı görünür kılar — ayrı bir "toplu
/// tarama" seçeneği YOK, çoklu seçim bu iki kaynağın kendisinden geliyor
/// (bkz. `home_screen.dart` → `_scanAndReview`).
class ReceiptScanSheetContent extends StatelessWidget {
  const ReceiptScanSheetContent({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = MuhurColors.of(context);
    final l10n = AppLocalizations.of(context);

    return SafeArea(
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: colors.cardBorder),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 10),
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.cardBorder,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.scanSheetTitle,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.scanSheetSubtitle,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: colors.sectionLabel,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: _PrimaryScanOption(
                  icon: PhosphorIconsFill.camera,
                  label: l10n.scanCamera,
                  subtitle: l10n.scanCameraSubtitle,
                  badge: l10n.scanRecommendedBadge,
                  onTap: () =>
                      Navigator.of(context).pop(ReceiptScanChoice.camera),
                ),
              ),
              const SizedBox(height: 6),
              _ScanOption(
                icon: PhosphorIconsFill.imagesSquare,
                label: l10n.scanGallery,
                subtitle: l10n.scanGallerySubtitle,
                colors: colors,
                onTap: () =>
                    Navigator.of(context).pop(ReceiptScanChoice.gallery),
              ),
              _ScanOption(
                icon: PhosphorIconsFill.filePdf,
                label: l10n.scanPdf,
                subtitle: l10n.scanPdfSubtitle,
                colors: colors,
                onTap: () => Navigator.of(context).pop(ReceiptScanChoice.pdf),
              ),
              _ScanOption(
                icon: PhosphorIconsFill.notePencil,
                label: l10n.scanManual,
                subtitle: l10n.scanManualSubtitle,
                colors: colors,
                onTap: () =>
                    Navigator.of(context).pop(ReceiptScanChoice.manual),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

/// Amiral seçenek — dolu petrol kart, büyük ikon, "ÖNERİLEN" rozeti.
/// Diğer seçeneklerden görsel olarak bir kademe yukarıda durur.
class _PrimaryScanOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final String badge;
  final VoidCallback onTap;

  const _PrimaryScanOption({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.badge,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppPalette.primary,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 24, color: Colors.white),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Rozet + başlık büyük yazı ölçeğinde yan yana sığmayabilir
                    // — [Wrap] taşma yerine alt satıra indirir.
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          label,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppPalette.accent,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            badge,
                            style: const TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.6,
                              color: AppPalette.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Colors.white.withValues(alpha: 0.88),
                      ),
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

class _ScanOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final MuhurColors colors;
  final VoidCallback onTap;

  const _ScanOption({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.iconBoxBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: colors.selectionInk),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 12, color: colors.sectionLabel),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
