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
import '../services/document_picker.dart';
import '../services/pdf_thumbnail.dart';
import '../services/plan_service.dart';
import '../services/receipt_document_service.dart';
import '../services/receipt_uploader.dart';
import '../services/service_links_service.dart';
import '../services/verification_card_service.dart';
import '../utils/money.dart';
import '../theme/app_theme.dart';
import '../utils/image_compression.dart';
import '../utils/store_display.dart';
import '../widgets/document_viewer_screen.dart';
import '../widgets/verification_card.dart';
import '../widgets/warranty_ring.dart';
import 'edit_product_screen.dart';
import 'service_directory_screen.dart';
import 'thh_petition_screen.dart';

/// Ürün satırına dokununca açılan basit detay ekranı. Kendi [Scaffold]'u
/// vardır — push edilen ekranlarda Material atası eksikse tema gelmez.
class ProductDetailScreen extends StatefulWidget {
  final Product product;
  final ProductRepository repository;

  /// Fatura yüklemelerinin gideceği `users/{uid}/` dizini için mevcut
  /// kullanıcının uid'i — yalnız "Belge ekle" akışında kullanılır. `null`
  /// ise (oturum bulunamadıysa) buton devre dışı kalır.
  final String? uid;

  /// Testler için enjekte edilebilir; verilmezse gerçek Firebase Storage
  /// üzerinden çalışan uygulama ilk kullanımda tembel oluşturulur.
  final ReceiptDocumentService? documentService;

  /// PDF belge kartındaki ilk sayfa önizlemesi için. Testler için enjekte
  /// edilebilir; verilmezse gerçek pdfx tabanlı
  /// [PdfxFirstPageRenderer.instance] kullanılır.
  final PdfFirstPageRenderer? pdfRenderer;

  /// "Belge ekle" akışının Storage yükleyicisi. Testler için enjekte
  /// edilebilir; verilmezse gerçek Firebase Storage üzerinden çalışan
  /// uygulama tembel oluşturulur.
  final ReceiptUploader? receiptUploader;

  /// "Belge ekle" akışının dosya seçicisi. Testler için enjekte edilebilir;
  /// verilmezse gerçek cihaz dosya seçicisi tembel oluşturulur.
  final DocumentPicker? documentPicker;

  /// "Aç" butonunun davranışı — varsayılan [OpenFilex.open]. Testte sahtesi
  /// enjekte edilebilir.
  final Future<void> Function(String path)? openFile;

  /// "Paylaş" butonunun davranışı — varsayılan [SharePlus.instance.share].
  /// Testte sahtesi enjekte edilebilir.
  final Future<void> Function(String path, String label)? shareFile;

  /// Testler için enjekte edilebilir; verilmezse gerçek Firebase Analytics
  /// üzerinden çalışan uygulama tembel oluşturulur.
  final AnalyticsService? analyticsService;

  /// "Doğrulama Kartı oluştur" akışının render+paylaşım mantığı. Testler
  /// için enjekte edilebilir; verilmezse gerçek RepaintBoundary render'ı ve
  /// share_plus üzerinden çalışan uygulama tembel oluşturulur.
  final VerificationCardService? verificationCardService;

  const ProductDetailScreen({
    super.key,
    required this.product,
    required this.repository,
    this.uid,
    this.documentService,
    this.pdfRenderer,
    this.receiptUploader,
    this.documentPicker,
    this.openFile,
    this.shareFile,
    this.analyticsService,
    this.verificationCardService,
  });

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  bool _deleting = false;
  bool _documentBusy = false;
  bool _attachingDocument = false;
  bool _prefsSaving = false;
  bool _maintenanceSaving = false;

  /// Belge ekleme başarılı olunca anında güncellenmesi için ürünün yerel
  /// kopyası — [widget.product] değişmez, ekran bir sonraki açılışta zaten
  /// güncel veriyi alır (bkz. [_notificationPrefs] ile aynı desen).
  late Product _product = widget.product;
  late NotificationPrefs _notificationPrefs = widget.product.notificationPrefs;

  /// Periyodik bakım aralığı/son bakım tarihi — [_notificationPrefs] ile
  /// aynı desen: [_product]'tan AYRI tutulur, optimistik güncelleme sonrası
  /// hatada eski değerine geri alınabilsin diye.
  late int? _maintenanceIntervalMonths =
      widget.product.maintenanceIntervalMonths;
  late DateTime? _lastMaintenanceAt = widget.product.lastMaintenanceAt;

  late final ReceiptDocumentService _documentService =
      widget.documentService ?? FirebaseReceiptDocumentService();

  late final ReceiptUploader _receiptUploader =
      widget.receiptUploader ?? FirebaseReceiptUploader();

  late final DocumentPicker _documentPicker =
      widget.documentPicker ?? FileSystemDocumentPicker();

  late final AnalyticsService _analytics =
      widget.analyticsService ?? AnalyticsService();

  late final VerificationCardService _verificationCardService =
      widget.verificationCardService ?? VerificationCardService();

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

  @override
  void initState() {
    super.initState();
    // Asset yükleme tamamlandığında (ilk açılışta henüz bitmemiş olabilir)
    // "Yetkili servis" satırının eşleşme durumunu yeniden değerlendirsin
    // diye (bkz. add_product_screen.dart'taki WarrantyDefaultsService ile
    // aynı desen).
    ServiceLinksService.instance.ensureLoaded().then((_) {
      if (!mounted) return;
      setState(() {});
    });
  }

  Future<void> _confirmDelete() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteProductTitle),
        content: Text(l10n.deleteProductBody(_product.name)),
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
      await widget.repository.deleteProduct(_product.id);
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
      await widget.repository.updateNotificationPrefs(_product.id, updated);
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

  /// [intervalMonths] `null` = bakımı kapat; [lastMaintenanceAt] `null` =
  /// hiç bakım yapılmadı bilgisini korur/ayarlar. Optimistik günceller,
  /// hata olursa eski değerlere geri alır (bkz. [_updateNotificationPrefs]
  /// ile aynı desen). Başarılıysa `true`, hata SnackBar'ı zaten gösterilmiş
  /// bir hatada `false` döner — çağıran taraf yalnız kendi başarı geri
  /// bildirimini (varsa) bu sonuca göre gösterir.
  Future<bool> _saveMaintenance({
    required int? intervalMonths,
    required DateTime? lastMaintenanceAt,
  }) async {
    final previousInterval = _maintenanceIntervalMonths;
    final previousLastMaintenance = _lastMaintenanceAt;
    setState(() {
      _maintenanceIntervalMonths = intervalMonths;
      _lastMaintenanceAt = lastMaintenanceAt;
      _maintenanceSaving = true;
    });
    try {
      await widget.repository.updateMaintenance(
        _product.id,
        maintenanceIntervalMonths: intervalMonths,
        lastMaintenanceAt: lastMaintenanceAt,
      );
      return true;
    } catch (e) {
      if (!mounted) return false;
      setState(() {
        _maintenanceIntervalMonths = previousInterval;
        _lastMaintenanceAt = previousLastMaintenance;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).maintenanceSaveFailed('$e'),
          ),
        ),
      );
      return false;
    } finally {
      if (mounted) setState(() => _maintenanceSaving = false);
    }
  }

  void _onMaintenanceIntervalSelected(int? months) {
    _saveMaintenance(
      intervalMonths: months,
      lastMaintenanceAt: _lastMaintenanceAt,
    );
  }

  Future<void> _onMarkMaintenanceDoneToday() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final saved = await _saveMaintenance(
      intervalMonths: _maintenanceIntervalMonths,
      lastMaintenanceAt: today,
    );
    if (!saved || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).maintenanceMarkDoneSnackbar),
      ),
    );
  }

  /// "Farklı tarih seç" — kullanıcı bakımı geçmişte (bugünden ÖNCE) bir
  /// tarihte yaptırdıysa o günü elle seçebilir; [_onMarkMaintenanceDoneToday]
  /// gibi bugüne ZORLAMAZ. Sıradaki bakım tarihi zaten [_saveMaintenance] ->
  /// `Product.computeNextMaintenanceDate` üzerinden seçilen tarih baz
  /// alınarak hesaplanır — burada ayrı bir hesap YOK, yalnız hangi tarihin
  /// kaydedileceği değişiyor (bkz. add_product_screen.dart'taki
  /// `_pickDate`/edit_product_screen.dart'taki aynı desen: firstDate 2000,
  /// lastDate bugün — bakım gelecekte "yapılmış" olamaz).
  Future<void> _onPickMaintenanceDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _lastMaintenanceAt ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      locale: const Locale('tr', 'TR'),
    );
    if (picked == null || !mounted) return;
    final normalized = DateTime(picked.year, picked.month, picked.day);
    final saved = await _saveMaintenance(
      intervalMonths: _maintenanceIntervalMonths,
      lastMaintenanceAt: normalized,
    );
    if (!saved || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).maintenanceMarkDoneSnackbar),
      ),
    );
  }

  String _documentFileExtension() {
    return (_product.receiptMimeType ?? '').contains('pdf') ? 'pdf' : 'jpg';
  }

  Future<void> _openDocument() async {
    final storagePath = _product.receiptStoragePath;
    if (storagePath == null || _documentBusy) return;
    setState(() => _documentBusy = true);
    try {
      final file = await _documentService.downloadToLocalFile(
        storagePath,
        '${_product.name}.${_documentFileExtension()}',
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
    final storagePath = _product.receiptStoragePath;
    if (storagePath == null || _documentBusy) return;
    setState(() => _documentBusy = true);
    try {
      final file = await _documentService.downloadToLocalFile(
        storagePath,
        '${_product.name}.${_documentFileExtension()}',
      );
      await _shareFile(file.path, _product.name);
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

  /// "Belge ekle" — belgesiz eklenmiş bir ürüne sonradan fatura/fiş
  /// iliştirir. AI ile yeniden ayrıştırma YOK: yalnız dosya seçilir, görselse
  /// sıkıştırılır, Storage'a yüklenir ve ürün dokümanına yol/mime yazılır.
  /// Başarılı olunca [_product] yerel olarak güncellenir — belge kartı
  /// ekrandan çıkmadan anında yenilenir.
  Future<void> _attachDocument() async {
    final uid = widget.uid;
    if (uid == null || _attachingDocument) return;

    PickedDocument? picked;
    try {
      picked = await _documentPicker.pickDocument();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).documentAttachFailed('$e'),
          ),
        ),
      );
      return;
    }
    if (picked == null || !mounted) return; // Kullanıcı vazgeçti.

    setState(() => _attachingDocument = true);
    try {
      final uploadFile = picked.mimeType.startsWith('image/')
          ? await compressReceiptImage(picked.file)
          : picked.file;

      final storagePath = await _receiptUploader.uploadReceipt(
        uid: uid,
        file: uploadFile,
        extension: extensionForMimeType(picked.mimeType),
        mimeType: picked.mimeType,
      );

      await widget.repository.updateReceiptDocument(
        _product.id,
        storagePath: storagePath,
        mimeType: picked.mimeType,
      );

      if (!mounted) return;
      setState(() {
        _product = _product.copyWith(
          receiptStoragePath: storagePath,
          receiptMimeType: picked!.mimeType,
        );
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).documentAttachedSnackbar),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).documentAttachFailed('$e'),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _attachingDocument = false);
    }
  }

  /// AppBar'daki kalem ikonu — [EditProductScreen]'i push eder. Ekran
  /// kaydedince güncellenmiş [Product] ile `pop` eder; burada [_product]
  /// yerel kopyasına yazılır (belge ekleme/`_attachDocument` ile aynı desen)
  /// — böylece bu ekran yeniden açılmadan güncel veriyi gösterir. İptal
  /// (geri tuşu) `null` döner, hiçbir şey değişmez.
  Future<void> _openEditScreen() async {
    final result = await Navigator.of(context).push<Product>(
      MaterialPageRoute(
        builder: (_) =>
            EditProductScreen(product: _product, repository: widget.repository),
      ),
    );
    if (result == null || !mounted) return;
    setState(() => _product = result);
  }

  /// "Doğrulama Kartı oluştur" — gizlilik seçenekleri + canlı önizleme
  /// içeren bottom sheet'i açar (bkz. [_VerificationCardSheet]).
  Future<void> _openVerificationCardSheet() {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _VerificationCardSheet(
        product: _product,
        planService: PlanService(repository: widget.repository),
        cardService: _verificationCardService,
        analytics: _analytics,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = MuhurColors.of(context);
    final l10n = AppLocalizations.of(context);
    final product = _product;
    final remaining = product.remainingWarrantyDays;
    final totalDays = product.warrantyEndDate
        .difference(product.purchaseDate)
        .inDays;
    final ringColor = ringColorFor(remaining, colors);
    final priceText = formatProductAmount(
      product.amountValue,
      product.amountCurrency,
    );
    final category = categoryByKey(product.categoryId);
    final metaPrefix =
        '${displayStoreName(product.store)} · '
        '${DateFormat('dd.MM.yyyy').format(product.purchaseDate)} · ';
    final metaSuffix = ' · ${l10n.monthsSuffix(product.warrantyMonths)}';

    return Scaffold(
      appBar: AppBar(
        title: Text(product.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: l10n.editProductTooltip,
            onPressed: _openEditScreen,
          ),
        ],
      ),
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
            Text.rich(
              TextSpan(
                text: metaPrefix,
                style: TextStyle(fontSize: 11.5, color: colors.sectionLabel),
                children: [
                  TextSpan(
                    text: priceText,
                    style: const TextStyle(
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  TextSpan(text: metaSuffix),
                ],
              ),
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
            // Servis satırı yalnız dayanıklı mal kategorilerinde gösterilir —
            // sarf malzemesinin (ör. temizlik ürünü, giyim) "yetkili servisi"
            // olmaz (bkz. categoryHasAuthorizedService gerekçesi).
            if (product.brand != null &&
                product.brand!.trim().isNotEmpty &&
                categoryHasAuthorizedService(product.categoryId)) ...[
              const SizedBox(height: 16),
              Text(
                l10n.authorizedServiceSectionLabel,
                style: TextStyle(
                  color: colors.sectionLabel,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 10),
              _AuthorizedServiceRow(
                colors: colors,
                brand: product.brand!.trim(),
                match: ServiceLinksService.instance.lookup(product.brand),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        ServiceDirectoryScreen(brand: product.brand!.trim()),
                  ),
                ),
              ),
            ],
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
              pdfRenderer: widget.pdfRenderer,
              busy: _documentBusy,
              onOpen: _openDocument,
              onShare: _shareDocument,
              attachingDocument: _attachingDocument,
              onAttach: widget.uid == null ? null : _attachDocument,
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _openVerificationCardSheet,
                icon: const Icon(Icons.verified_outlined, size: 16),
                label: Text(l10n.verificationCardCreateButton),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ThhPetitionScreen(product: product),
                  ),
                ),
                icon: const Icon(Icons.description_outlined, size: 16),
                label: Text(l10n.thhCreatePetitionButton),
              ),
            ),
            const SizedBox(height: 16),
            _NotificationPrefsCard(
              colors: colors,
              prefs: _notificationPrefs,
              busy: _prefsSaving,
              onChanged: _updateNotificationPrefs,
            ),
            const SizedBox(height: 16),
            _MaintenanceCard(
              colors: colors,
              intervalMonths: _maintenanceIntervalMonths,
              nextDate: Product.computeNextMaintenanceDate(
                purchaseDate: product.purchaseDate,
                maintenanceIntervalMonths: _maintenanceIntervalMonths,
                lastMaintenanceAt: _lastMaintenanceAt,
              ),
              busy: _maintenanceSaving,
              onIntervalSelected: _onMaintenanceIntervalSelected,
              onMarkDoneToday: _onMarkMaintenanceDoneToday,
              onPickDate: _onPickMaintenanceDate,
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
  final PdfFirstPageRenderer? pdfRenderer;
  final bool busy;
  final VoidCallback onOpen;
  final VoidCallback onShare;
  final bool attachingDocument;
  final VoidCallback? onAttach;

  const _DocumentCard({
    required this.product,
    required this.colors,
    required this.documentService,
    this.pdfRenderer,
    required this.busy,
    required this.onOpen,
    required this.onShare,
    required this.attachingDocument,
    required this.onAttach,
  });

  /// Storage'dan ham PDF baytlarını indirip ilk sayfayı render eder.
  /// Herhangi bir adımda hata olursa `null` döner — çağıran taraf mevcut
  /// ikon+etiket satırına düşer, akış asla kesilmez.
  ///
  /// UYARI (test yazarken): [pdfRenderer] enjekte edilmezse gerçek
  /// [PdfxFirstPageRenderer.instance] kullanılır — pdfx'in native platform
  /// kanalı widget testinde kayıtlı DEĞİLDİR ve çağrı hata fırlatmak yerine
  /// SONSUZA DEK ASILI kalabilir (bkz. home_screen_share_test.dart'taki
  /// olay). Bir testte PDF belgesi için `previewBytes` set edeceksen MUTLAKA
  /// sahte bir [PdfFirstPageRenderer] enjekte et.
  Future<Uint8List?> _pdfThumbnail(
    ReceiptDocumentService service,
    String storagePath,
  ) async {
    Uint8List? bytes;
    try {
      bytes = await service.loadPreviewBytes(storagePath);
    } catch (_) {
      return null;
    }
    if (bytes == null) return null;
    try {
      return await (pdfRenderer ?? PdfxFirstPageRenderer.instance)
          .renderFirstPage(bytes);
    } catch (_) {
      return null;
    }
  }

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
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: colors.cardGradient,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.cardBorder),
          boxShadow: colors.cardShadow,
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
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: (onAttach == null || attachingDocument)
                    ? null
                    : onAttach,
                icon: attachingDocument
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.attach_file, size: 16),
                label: Text(l10n.addDocumentButton),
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
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors.cardGradient,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.cardBorder),
        boxShadow: colors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isImage)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                // PDF önizlemesiyle aynı gerekçe: fiş fotoğrafı da kırpılmadan,
                // bütün olarak görünmeli (aşağıda `contain`). Fişler genelde
                // uzun ve dar olduğu için 160 yerine 220 yükseklik veriliyor.
                height: 220,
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
                      child: Container(
                        color: const Color(0xFFF4F5F3),
                        padding: const EdgeInsets.all(8),
                        child: Image.memory(bytes, fit: BoxFit.contain),
                      ),
                    );
                  },
                ),
              ),
            )
          else
            // PDF: ilk sayfa render edilebilirse görsel önizleme (dokununca
            // mevcut "Aç" akışı) — aksi halde (yükleniyor/başarısız) önceki
            // kompakt ikon+etiket satırı korunur.
            FutureBuilder<Uint8List?>(
              future: _pdfThumbnail(service, storagePath),
              builder: (context, snapshot) {
                final thumbnail = snapshot.data;
                if (thumbnail == null) {
                  return Row(
                    children: [
                      Icon(
                        Icons.picture_as_pdf_outlined,
                        color: colors.sectionLabel,
                      ),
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
                  );
                }
                // Fatura önizlemesi SAYFANIN TAMAMINI gösterir (`contain`).
                // Önceden `cover` kullanılıyordu: kutuyu doldurmak için A4
                // sayfayı kırpıyor ve ortadan rastgele bir şerit gösteriyordu —
                // kullanıcı "faturanın belli bir kısmı görünüyor, garip duruyor"
                // diye bildirdi. Amaç okumak değil TANIMAK olduğu için sayfa
                // küçük ama bütün görünmeli; kâğıt beyazı zemin de belgenin
                // kenarlarını belli eder (koyu temada karta gömülmesin diye).
                return ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    height: 220,
                    width: double.infinity,
                    color: const Color(0xFFF4F5F3),
                    padding: const EdgeInsets.all(8),
                    child: GestureDetector(
                      onTap: busy ? null : onOpen,
                      child: Image.memory(thumbnail, fit: BoxFit.contain),
                    ),
                  ),
                );
              },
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

/// "Yetkili servis" satırı — marka [ServiceLinksService] tablosunda
/// eşleşiyorsa/eşleşmiyorsa etikette farklı metin gösterir, ama HER İKİ
/// durumda da dokununca [ServiceDirectoryScreen]'i açar (marka resmî destek
/// hattı + WhatsApp + yakındaki servisler + resmî sayfa oradan sunulur — bu
/// satır artık siteyi/telefonu DOĞRUDAN AÇMAZ). Marka boşsa ebeveyn
/// (build()) bu widget'ı hiç kurmaz — satır tamamen kaybolur, "eşleşme yok"
/// durumuyla KARIŞTIRILMAZ.
class _AuthorizedServiceRow extends StatelessWidget {
  final MuhurColors colors;
  final String brand;
  final ServiceLinkEntry? match;
  final VoidCallback onTap;

  const _AuthorizedServiceRow({
    required this.colors,
    required this.brand,
    required this.match,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final entry = match;
    final label = entry != null
        ? l10n.authorizedServicePageLabel(entry.brand)
        : l10n.authorizedServiceSearchLabel(brand);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors.cardGradient,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.cardBorder),
        boxShadow: colors.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(Icons.support_agent_outlined, color: colors.sectionLabel),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(Icons.chevron_right, color: colors.sectionLabel),
            ],
          ),
        ),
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
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors.cardGradient,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.cardBorder),
        boxShadow: colors.cardShadow,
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

/// Periyodik bakım kartı — kombi bakımı, araç muayenesi gibi TEKRARLAYAN
/// hatırlatmalar için. Ayrı bir açma/kapama [Switch]'i YOK: "Kapalı" da
/// diğer aralıklar (6/12/24 ay) gibi seçilebilir bir çip — bu hem daha
/// basit hem de bu ekrandaki mevcut testlerin `find.byType(Switch)` ile
/// yaptığı garanti bildirimi toggle'ı varsayımlarını (bkz.
/// product_detail_screen_test.dart) etkilemez.
class _MaintenanceCard extends StatelessWidget {
  final MuhurColors colors;
  final int? intervalMonths;
  final DateTime? nextDate;
  final bool busy;
  final ValueChanged<int?> onIntervalSelected;
  final VoidCallback onMarkDoneToday;
  final VoidCallback onPickDate;

  const _MaintenanceCard({
    required this.colors,
    required this.intervalMonths,
    required this.nextDate,
    required this.busy,
    required this.onIntervalSelected,
    required this.onMarkDoneToday,
    required this.onPickDate,
  });

  @override
  Widget build(BuildContext context) {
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
          Text(
            l10n.maintenanceSectionLabel,
            style: TextStyle(
              color: colors.sectionLabel,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _MaintenanceIntervalChip(
                label: l10n.maintenanceOffLabel,
                selected: intervalMonths == null,
                colors: colors,
                onTap: busy ? null : () => onIntervalSelected(null),
              ),
              for (final months in const [6, 12, 24])
                _MaintenanceIntervalChip(
                  label: l10n.monthsSuffix(months),
                  selected: intervalMonths == months,
                  colors: colors,
                  onTap: busy ? null : () => onIntervalSelected(months),
                ),
            ],
          ),
          if (intervalMonths != null && nextDate != null) ...[
            const SizedBox(height: 12),
            Text(
              l10n.maintenanceNextDateLabel(
                DateFormat('dd.MM.yyyy').format(nextDate!),
              ),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: busy ? null : onMarkDoneToday,
                child: Text(l10n.maintenanceMarkDoneButton),
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                key: const Key('maintenancePickDateButton'),
                onPressed: busy ? null : onPickDate,
                child: Text(l10n.maintenancePickDateButton),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// [_MaintenanceCard]'daki "Kapalı"/"6 ay"/"12 ay"/"24 ay" seçenek çipi —
/// add_product_screen.dart'taki `_CategoryChip` ile aynı görsel dil
/// (ikonsuz sürümü).
class _MaintenanceIntervalChip extends StatelessWidget {
  final String label;
  final bool selected;
  final MuhurColors colors;
  final VoidCallback? onTap;

  const _MaintenanceIntervalChip({
    required this.label,
    required this.selected,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppPalette.primary : colors.iconBoxBg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppPalette.primary : colors.cardBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : colors.sectionLabel,
          ),
        ),
      ),
    );
  }
}

/// "Doğrulama Kartı oluştur" ile açılan gizlilik seçenekleri + canlı
/// önizleme sayfası. Kullanıcı tutar/seri no görünürlüğünü ayarlar; "Paylaş"
/// dokununca [VerificationCardService] kartı PNG'ye çevirip cihazın
/// paylaşım sayfasını açar. Pro durumu [PlanService.watchStatus] üzerinden
/// canlı okunur — Pro henüz canlı değil (herkes ücretsiz) ama kod hazır:
/// RevenueCat bağlanınca filigran otomatik kalkar.
class _VerificationCardSheet extends StatefulWidget {
  final Product product;
  final PlanService planService;
  final VerificationCardService cardService;
  final AnalyticsService analytics;

  const _VerificationCardSheet({
    required this.product,
    required this.planService,
    required this.cardService,
    required this.analytics,
  });

  @override
  State<_VerificationCardSheet> createState() => _VerificationCardSheetState();
}

class _VerificationCardSheetState extends State<_VerificationCardSheet> {
  // Varsayılanlar kullanıcı lehine: tutar açık, seri no kapalı (görev
  // notundaki GİZLİLİK kararı).
  bool _showAmount = true;
  bool _showSerialNumber = false;
  bool _sharing = false;

  bool get _hasSerial =>
      widget.product.serialNumber != null &&
      widget.product.serialNumber!.trim().isNotEmpty;

  Future<void> _share(bool isPro) async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      await widget.cardService.shareCard(
        context,
        card: VerificationCard(
          product: widget.product,
          showAmount: _showAmount,
          showSerialNumber: _showSerialNumber,
          isPro: isPro,
          generatedAt: DateTime.now(),
        ),
        productId: widget.product.id,
        shareText: widget.product.name,
      );
      if (!mounted) return;
      unawaited(
        widget.analytics.verificationCardShared(
          showAmount: _showAmount,
          showSerialNumber: _showSerialNumber,
          isPro: isPro,
        ),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).verificationCardGenerateFailed('$e'),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  // `late final` — YALNIZ BİR KEZ oluşturulur. `build()` içinde
  // `watchStatus()` çağırmak HER rebuild'de (ör. switch değişince) YENİ bir
  // Stream nesnesi üretir; StreamBuilder kimliği DEĞİŞEN her stream'e yeniden
  // abone olur, o da emit edince yeniden rebuild tetikler — kartopu gibi
  // SONSUZ rebuild döngüsüne girer (repro: `pumpAndSettle timed out`).
  late final Stream<PlanStatus> _planStatus = widget.planService.watchStatus();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = MuhurColors.of(context);

    return StreamBuilder<PlanStatus>(
      stream: _planStatus,
      builder: (context, snapshot) {
        final isPro = snapshot.data?.isPro ?? false;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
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
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: colors.cardBorder,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    Text(
                      l10n.verificationCardSheetTitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.verificationCardSheetSubtitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: colors.sectionLabel,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Center(
                      child: VerificationCard(
                        product: widget.product,
                        showAmount: _showAmount,
                        showSerialNumber: _showSerialNumber,
                        isPro: isPro,
                        generatedAt: DateTime.now(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _ToggleRow(
                      label: l10n.verificationCardShowAmountLabel,
                      value: _showAmount,
                      onChanged: (v) => setState(() => _showAmount = v),
                    ),
                    if (_hasSerial)
                      _ToggleRow(
                        label: l10n.verificationCardShowSerialLabel,
                        value: _showSerialNumber,
                        onChanged: (v) => setState(() => _showSerialNumber = v),
                      ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: _sharing ? null : () => _share(isPro),
                        icon: _sharing
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                ),
                              )
                            : const Icon(Icons.share_outlined, size: 18),
                        label: Text(l10n.shareLabel),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
