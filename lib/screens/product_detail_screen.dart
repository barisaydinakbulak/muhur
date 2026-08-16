import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';

import '../data/product_repository.dart';
import '../models/category.dart';
import '../models/product.dart';
import '../services/receipt_document_service.dart';
import '../theme/app_theme.dart';
import '../widgets/warranty_ring.dart';
import 'home_screen.dart' show ringDangerThresholdDays;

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

  const ProductDetailScreen({
    super.key,
    required this.product,
    required this.repository,
    this.documentService,
    this.openFile,
    this.shareFile,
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ürünü sil'),
        content: Text(
          '"${widget.product.name}" kasadan kalıcı olarak silinecek. '
          'Emin misiniz?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _deleting = true);
    try {
      await widget.repository.deleteProduct(widget.product.id);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _deleting = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Silinemedi: $e')));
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
        SnackBar(content: Text('Bildirim tercihi kaydedilemedi: $e')),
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Belge açılamadı: $e')));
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Paylaşılamadı: $e')));
    } finally {
      if (mounted) setState(() => _documentBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = MuhurColors.of(context);
    final product = widget.product;
    final remaining = product.remainingWarrantyDays;
    final totalDays = product.warrantyEndDate
        .difference(product.purchaseDate)
        .inDays;
    final ringColor = remaining < ringDangerThresholdDays
        ? colors.ringRed
        : (remaining <= 90 ? colors.ringAmber : colors.ringGreen);
    final priceText = NumberFormat.currency(
      locale: 'tr_TR',
      symbol: '₺',
      decimalDigits: 0,
    ).format(product.amountValue);
    final category = categoryByKey(product.categoryId);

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
                size: 120,
              ),
            ),
            const SizedBox(height: 20),
            _InfoCard(
              colors: colors,
              rows: [
                _InfoRow(label: 'Mağaza', value: product.store),
                _InfoRow(label: 'Kategori', value: category.nameTr),
                _InfoRow(
                  label: 'Satın alma tarihi',
                  value: DateFormat('dd.MM.yyyy').format(product.purchaseDate),
                ),
                _InfoRow(label: 'Tutar', value: priceText),
                _InfoRow(
                  label: 'Garanti süresi',
                  value: '${product.warrantyMonths} ay',
                ),
                _InfoRow(
                  label: 'Garanti bitiş',
                  value: DateFormat(
                    'dd.MM.yyyy',
                  ).format(product.warrantyEndDate),
                ),
                if (product.brand != null && product.brand!.isNotEmpty)
                  _InfoRow(label: 'Marka', value: product.brand!),
                if (product.model != null && product.model!.isNotEmpty)
                  _InfoRow(label: 'Model', value: product.model!),
                if (product.serialNumber != null &&
                    product.serialNumber!.isNotEmpty)
                  _InfoRow(label: 'Seri No', value: product.serialNumber!),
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
                  'Sil',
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
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.cardBorder),
        ),
        child: Row(
          children: [
            Icon(Icons.insert_drive_file_outlined, color: colors.sectionLabel),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Bu ürüne bağlı bir belge yok',
                style: TextStyle(color: colors.sectionLabel),
              ),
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
                    return Image.memory(bytes, fit: BoxFit.cover);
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
                    'PDF belge',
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
                    label: const Text('Aç'),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: busy ? null : onShare,
                  icon: const Icon(Icons.share_outlined, size: 16),
                  label: const Text('Paylaş'),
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
            'GARANTİ BİLDİRİMLERİ',
            style: TextStyle(
              color: colors.sectionLabel,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 4),
          _ToggleRow(
            label: '60 gün kala',
            value: prefs.notify60,
            onChanged: busy
                ? null
                : (v) => onChanged(prefs.copyWith(notify60: v)),
          ),
          _ToggleRow(
            label: '30 gün kala',
            value: prefs.notify30,
            onChanged: busy
                ? null
                : (v) => onChanged(prefs.copyWith(notify30: v)),
          ),
          _ToggleRow(
            label: '7 gün kala',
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
