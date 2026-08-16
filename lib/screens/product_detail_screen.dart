import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';

import '../data/product_repository.dart';
import '../l10n/generated/app_localizations.dart';
import '../models/category.dart';
import '../models/product.dart';
import '../services/analytics_service.dart';
import '../services/receipt_document_service.dart';
import '../theme/app_theme.dart';
import '../utils/store_display.dart';
import '../widgets/document_viewer_screen.dart';
import '../widgets/warranty_ring.dart';

/// Ürün satırına dokununca açılan basit detay ekranı. Kendi [Scaffold]'u
/// vardır — push edilen ekranlarda Material atası eksikse tema gelmez.
class ProductDetailScreen extends StatefulWidget {
  final Product product;
  final ProductRepository repository;

  /// Testler için enjekte edilebilir; verilmezse gerçek Firebase Storage
  /// üzerinden çalışan uygulama ilk kullanımda tembel oluşturulur.
  final ReceiptDocumentService? documentService;

  /// "Aç" butonunun davranışı — varsayılan [OpenFilex.open]. Testte sahtesi
  /// enjekte edilebilir.
  final Future<void> Function(String path)? openFile;

  /// "Paylaş" butonunun davranışı — varsayılan [SharePlus.instance.share].
  /// Testte sahtesi enjekte edilebilir.
  final Future<void> Function(String path, String label)? shareFile;

  /// Testler için enjekte edilebilir; verilmezse gerçek Firebase Analytics
  /// üzerinden çalışan uygulama tembel oluşturulur.
  final AnalyticsService? analyticsService;

  const ProductDetailScreen({
    super.key,
    required this.product,
    required this.repository,
    this.documentService,
    this.openFile,
    this.shareFile,
    this.analyticsService,
  });

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  bool _deleting = false;
  bool _documentBusy = false;
  bool _prefsSaving = false;
  late NotificationPrefs _notificationPrefs = widget.product.notificationPrefs;

  late final ReceiptDocumentService _documentService =
      widget.documentService ?? FirebaseReceiptDocumentService();

  late final AnalyticsService _analytics =
      widget.analyticsService ?? AnalyticsService();

  static Future<void> _defaultOpenFile(String path) =>
      OpenFilex.open(path).then((_) {});

  static Future<void> _defaultShareFile(String path, String label) async {
    await SharePlus.instance.share(
      ShareParams(files: [XFile(path)], text: label),
    );
  }

  Future<void> Function(String path) get _openFile =>
      widget.openFile ?? _defaultOpenFile;

  Future<void> Function(String path, String label) get _shareFile =>
      widget.shareFile ?? _defaultShareFile;

  Future<void> _confirmDelete() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteProductTitle),
        content: Text(l10n.deleteProductBody(widget.product.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _deleting = true);
    try {
      await widget.repository.deleteProduct(widget.product.id);
      unawaited(_analytics.productDeleted());
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _deleting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).deleteFailed('$e')),
        ),
      );
    }
  }

  Future<void> _updateNotificationPrefs(NotificationPrefs updated) async {
    final previous = _notificationPrefs;
    setState(() {
      _notificationPrefs = updated;
      _prefsSaving = true;
    });
    try {
      await widget.repository.updateNotificationPrefs(
        widget.product.id,
        updated,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _notificationPrefs = previous);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).notifPrefSaveFailed('$e')),
        ),
      );
    } finally {
      if (mounted) setState(() => _prefsSaving = false);
    }
  }

  String _documentFileExtension() {
    return (widget.product.receiptMimeType ?? '').contains('pdf')
        ? 'pdf'
        : 'jpg';
  }

  Future<void> _openDocument() async {
    final storagePath = widget.product.receiptStoragePath;
    if (storagePath == null || _documentBusy) return;
    setState(() => _documentBusy = true);
    try {
      final file = await _documentService.downloadToLocalFile(
        storagePath,
        '${widget.product.name}.${_documentFileExtension()}',
      );
      await _openFile(file.path);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).documentOpenFailed('$e')),
        ),
      );
    } finally {
      if (mounted) setState(() => _documentBusy = false);
    }
  }

  Future<void> _shareDocument() async {
    final storagePath = widget.product.receiptStoragePath;
    if (storagePath == null || _documentBusy) return;
    setState(() => _documentBusy = true);
    try {
      final file = await _documentService.downloadToLocalFile(
        storagePath,
        '${widget.product.name}.${_documentFileExtension()}',
      );
      await _shareFile(file.path, widget.product.name);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).documentShareFailed('$e')),
        ),
      );
    } finally {
      if (mounted) setState(() => _documentBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = MuhurColors.of(context);
    final l10n = AppLocalizations.of(context);
    final product = widget.product;
    final remaining = product.remainingWarrantyDays;
    final totalDays = product.warrantyEndDate
        .difference(product.purchaseDate)
        .inDays;
    final ringColor = ringColorFor(remaining, colors);
    final priceText = NumberFormat.currency(
      locale: 'tr_TR',
      symbol: '₺',
      decimalDigits: 0,
    ).format(product.amountValue);
    final category = categoryByKey(product.categoryId);
    final metaLine =
        '${displayStoreName(product.store)} · '
        '${DateFormat('dd.MM.yyyy').format(product.purchaseDate)} · '
        '$priceText · '
        '${l10n.monthsSuffix(product.warrantyMonths)}';

    return Scaffold(
      appBar: AppBar(title: Text(product.name)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          children: [
            Center(
              child: WarrantyRing(
                remainingDays: remaining,
                totalWarrantyDays: totalDays,
                ringColor: ringColor,
                trackColor: colors.cardBorder,
                size: 136,
                strokeWidth: 13,
                large: true,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              product.name,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text(
              metaLine,
              style: TextStyle(fontSize: 11.5, color: colors.sectionLabel),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 20),
            Text(
              l10n.detailsSectionLabel,
              style: TextStyle(
                color: colors.sectionLabel,
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 10),
            _InfoCard(
              colors: colors,
              rows: [
                _InfoRow(label: l10n.labelCategory, value: category.nameTr),
                _InfoRow(
                  label: l10n.labelWarrantyEnd,
                  value: DateFormat(
                    'dd.MM.yyyy',
                  ).format(product.warrantyEndDate),
                ),
                if (product.brand != null && product.brand!.isNotEmpty)
                  _InfoRow(label: l10n.labelBrand, value: product.brand!),
                if (product.model != null && product.model!.isNotEmpty)
                  _InfoRow(label: l10n.labelModel, value: product.model!),
                if (product.serialNumber != null &&
                    product.serialNumber!.isNotEmpty)
                  _InfoRow(
                    label: l10n.labelSerialNumber,
                    value: product.serialNumber!,
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _DocumentCard(
              product: product,
              colors: colors,
              // Belge yoksa Firebase Storage'a hiç dokunma — koşullu ifade
              // sağ tarafı yalnız storagePath doluyken değerlendirir, bu da
              // _documentService'in (lazy) Firebase kurulumu gerektiren
              // varsayılan uygulamasını tetiklemeyi engeller.
              documentService: product.receiptStoragePath == null
                  ? null
                  : _documentService,
              busy: _documentBusy,
              onOpen: _openDocument,
              onShare: _shareDocument,
            ),
            const SizedBox(height: 16),
            _NotificationPrefsCard(
              colors: colors,
              prefs: _notificationPrefs,
              busy: _prefsSaving,
              onChanged: _updateNotificationPrefs,
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton.icon(
                onPressed: _deleting ? null : _confirmDelete,
                icon: _deleting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2.2),
                      )
                    : Icon(Icons.delete_outline, color: colors.ringRed),
                label: Text(
                  l10n.delete,
                  style: TextStyle(
                    color: colors.ringRed,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: colors.ringRed),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fatura/fiş belge kartı — belge yoksa nötr bir bilgi satırı, varsa
/// görüntü için satır içi önizleme (PDF için ikon) + Aç/Paylaş butonları.
class _DocumentCard extends StatelessWidget {
  final Product product;
  final MuhurColors colors;
  final ReceiptDocumentService? documentService;
  final bool busy;
  final VoidCallback onOpen;
  final VoidCallback onShare;

  const _DocumentCard({
    required this.product,
    required this.colors,
    required this.documentService,
    required this.busy,
    required this.onOpen,
    required this.onShare,
  });

  @override
  Widget build(BuildContext context) {
    final storagePath = product.receiptStoragePath;
    final mimeType = product.receiptMimeType;

    if (storagePath == null) {
      final l10n = AppLocalizations.of(context);
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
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
                Icon(
                  Icons.insert_drive_file_outlined,
                  color: colors.sectionLabel,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.noDocumentAttached,
                    style: TextStyle(color: colors.sectionLabel),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            // Buton işlevi (belge ekleme) sonraki iş — şimdilik yalnız
            // bilgilendirme metni.
            Text(
              l10n.addDocumentComingSoon,
              style: TextStyle(color: colors.sectionLabel, fontSize: 12),
            ),
          ],
        ),
      );
    }

    final isImage = (mimeType ?? '').startsWith('image/');
    // storagePath != null olduğu için ebeveyn her zaman non-null geçirir.
    final service = documentService!;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isImage)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                height: 160,
                width: double.infinity,
                child: FutureBuilder<Uint8List?>(
                  future: service.loadPreviewBytes(storagePath),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return Container(
                        color: colors.iconBoxBg,
                        alignment: Alignment.center,
                        child: const CircularProgressIndicator(strokeWidth: 2),
                      );
                    }
                    final bytes = snapshot.data;
                    if (bytes == null) {
                      return Container(
                        color: colors.iconBoxBg,
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.broken_image_outlined,
                          color: colors.sectionLabel,
                        ),
                      );
                    }
                    // Görsel önizlemeye dokununca tam ekran + pinch-to-zoom
                    // görüntüleyici açılır. PDF akışı (Aç/Paylaş) buna hiç
                    // dokunmaz — aşağıdaki `else` dalı öncekiyle aynı kalır.
                    return GestureDetector(
                      onTap: () => showDocumentViewer(context, bytes),
                      child: Image.memory(bytes, fit: BoxFit.cover),
                    );
                  },
                ),
              ),
            )
          else
            Row(
              children: [
                Icon(Icons.picture_as_pdf_outlined, color: colors.sectionLabel),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    AppLocalizations.of(context).pdfDocumentLabel,
                    style: TextStyle(
                      color: colors.sectionLabel,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (!isImage) ...[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: busy ? null : onOpen,
                    icon: const Icon(Icons.open_in_new, size: 16),
                    label: Text(AppLocalizations.of(context).openLabel),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: busy ? null : onShare,
                  icon: const Icon(Icons.share_outlined, size: 16),
                  label: Text(AppLocalizations.of(context).shareLabel),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoRow {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});
}

class _InfoCard extends StatelessWidget {
  final MuhurColors colors;
  final List<_InfoRow> rows;

  const _InfoCard({required this.colors, required this.rows});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.cardBorder),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 18, color: colors.cardBorder),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    rows[i].label,
                    style: TextStyle(color: colors.sectionLabel),
                  ),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    rows[i].value,
                    textAlign: TextAlign.end,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Garanti bildirimi (60/30/7 gün kala) toggle'ları — kapatılan tip için
/// sunucudaki `onProductWritten` trigger'ı o ürünün zamanlanmış bildirimini
/// siler, açılınca yeniden hesaplar.
class _NotificationPrefsCard extends StatelessWidget {
  final MuhurColors colors;
  final NotificationPrefs prefs;
  final bool busy;
  final ValueChanged<NotificationPrefs> onChanged;

  const _NotificationPrefsCard({
    required this.colors,
    required this.prefs,
    required this.busy,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppLocalizations.of(context).warrantyNotificationsLabel,
            style: TextStyle(
              color: colors.sectionLabel,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 4),
          _ToggleRow(
            label: AppLocalizations.of(context).notify60Label,
            value: prefs.notify60,
            onChanged: busy
                ? null
                : (v) => onChanged(prefs.copyWith(notify60: v)),
          ),
          _ToggleRow(
            label: AppLocalizations.of(context).notify30Label,
            value: prefs.notify30,
            onChanged: busy
                ? null
                : (v) => onChanged(prefs.copyWith(notify30: v)),
          ),
          _ToggleRow(
            label: AppLocalizations.of(context).notify7Label,
            value: prefs.notify7,
            onChanged: busy
                ? null
                : (v) => onChanged(prefs.copyWith(notify7: v)),
          ),
        ],
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;

  const _ToggleRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        Switch(value: value, onChanged: onChanged),
      ],
    );
  }
}
