import 'dart:async';
import 'dart:typed_data';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';

import '../data/maintenance_catalog.dart';
import '../data/product_repository.dart';
import '../l10n/generated/app_localizations.dart';
import '../models/category.dart';
import '../models/product.dart';
import '../services/analytics_service.dart';
import '../services/document_picker.dart';
import '../services/notification_service.dart';
import '../services/pdf_thumbnail.dart';
import '../services/plan_service.dart';
import '../services/receipt_document_service.dart';
import '../services/receipt_uploader.dart';
import '../services/review_service.dart';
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

  /// Sistem bildirim izninin O ANKİ durumunu okur — "GARANTİ BİLDİRİMLERİ"
  /// kartı bunu yansıtır. İzin yokken üç anahtar AÇIK görünüyordu; kullanıcı
  /// "Şimdi değil" dediyse hiçbir bildirim gelmeyecekken arayüz aksini
  /// söylüyordu (saha denetimi, 2026-08-20). Testler için enjekte edilebilir;
  /// verilmezse FirebaseMessaging'den okunur, okunamazsa (Firebase yoksa)
  /// eski davranış korunur ve `true` döner.
  final Future<bool> Function()? readNotificationPermission;

  /// Karttaki "İzin ver" düğmesinin eylemi — sistem izin diyaloğunu açar ve
  /// izin verilirse FCM token'ını kaydeder; yeni izin durumunu döner.
  final Future<bool> Function()? requestNotificationPermission;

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
    this.readNotificationPermission,
    this.requestNotificationPermission,
  });

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen>
    with WidgetsBindingObserver {
  bool _deleting = false;
  bool _documentBusy = false;
  bool _attachingDocument = false;
  bool _prefsSaving = false;
  bool _maintenanceSaving = false;

  /// Sistem bildirim izni. İYİMSER başlar: ilk kare izin okunmadan çizilir,
  /// gereksiz "izin yok" uyarısı yanıp sönmesin.
  bool _notificationsAllowed = true;
  bool _requestingNotificationPermission = false;

  /// Belge ekleme başarılı olunca anında güncellenmesi için ürünün yerel
  /// kopyası — [widget.product] değişmez, ekran bir sonraki açılışta zaten
  /// güncel veriyi alır (bkz. [_notificationPrefs] ile aynı desen).
  late Product _product = widget.product;
  late NotificationPrefs _notificationPrefs = widget.product.notificationPrefs;

  /// Adlandırılmış bakım hatırlatıcıları — [_notificationPrefs] ile aynı
  /// desen: [_product]'tan AYRI tutulur, optimistik güncelleme sonrası
  /// hatada eski değerine geri alınabilsin diye.
  late List<MaintenanceReminder> _maintenanceReminders =
      widget.product.maintenanceReminders;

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

  static bool _isGranted(AuthorizationStatus status) =>
      status == AuthorizationStatus.authorized ||
      status == AuthorizationStatus.provisional;

  /// Firebase hazır değilse (widget testleri) okunamaz — o durumda eski
  /// davranışı koruyup `true` döner, yani hiçbir uyarı gösterilmez.
  static Future<bool> _defaultReadNotificationPermission() async {
    try {
      final settings = await FirebaseMessaging.instance
          .getNotificationSettings();
      return _isGranted(settings.authorizationStatus);
    } catch (_) {
      return true;
    }
  }

  /// Sistem izin diyaloğunu açar. İzin verilirse FCM token'ı da kaydedilir —
  /// kullanıcı ilk sorulduğunda "Şimdi değil" dediyse token hiç yazılmamış
  /// olur, yalnız izni açmak bildirim gelmesine yetmez.
  Future<bool> _defaultRequestNotificationPermission() async {
    try {
      final uid = widget.uid;
      if (uid != null) {
        await NotificationService().requestPermissionAndRegister(uid: uid);
      } else {
        await FirebaseMessaging.instance.requestPermission();
      }
      return _defaultReadNotificationPermission();
    } catch (_) {
      return false;
    }
  }

  Future<void> _refreshNotificationPermission() async {
    final read =
        widget.readNotificationPermission ?? _defaultReadNotificationPermission;
    final allowed = await read();
    if (!mounted || allowed == _notificationsAllowed) return;
    setState(() => _notificationsAllowed = allowed);
  }

  Future<void> _onRequestNotificationPermission() async {
    if (_requestingNotificationPermission) return;
    setState(() => _requestingNotificationPermission = true);
    final request =
        widget.requestNotificationPermission ??
        _defaultRequestNotificationPermission;
    final allowed = await request();
    if (!mounted) return;
    setState(() {
      _notificationsAllowed = allowed;
      _requestingNotificationPermission = false;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Kullanıcı sistem ayarlarından izni açıp dönebilir — kart bayat kalmasın.
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshNotificationPermission());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refreshNotificationPermission());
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
    // Yıkıcı eylem rengi: `ColorScheme.error` her iki temada da
    // `AppPalette.danger`'a bağlıdır (bkz. app_theme.dart) — ham hex yok.
    final danger = Theme.of(context).colorScheme.error;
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
          // Yıkıcı eylem "Vazgeç" ile AYNI petrol yeşiliydi, ikisi ayırt
          // edilmiyordu (saha denetimi, 2026-08-20) — tehlike rengi + kalın.
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: danger),
            child: Text(
              l10n.delete,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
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

  /// Hatırlatıcı listesinin YENİ halini yazar (ekleme/silme/"yapıldı" hepsi
  /// buradan geçer). Optimistik günceller, hata olursa eski listeye geri
  /// alır (bkz. [_updateNotificationPrefs] ile aynı desen). Başarılıysa
  /// `true`, hata SnackBar'ı zaten gösterilmiş bir hatada `false` döner —
  /// çağıran taraf yalnız kendi başarı geri bildirimini (varsa) bu sonuca
  /// göre gösterir.
  Future<bool> _saveMaintenanceReminders(
    List<MaintenanceReminder> updated,
  ) async {
    final previous = _maintenanceReminders;
    setState(() {
      _maintenanceReminders = updated;
      _maintenanceSaving = true;
    });
    try {
      await widget.repository.updateMaintenanceReminders(_product.id, updated);
      return true;
    } catch (e) {
      if (!mounted) return false;
      setState(() => _maintenanceReminders = previous);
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

  /// [reminder]'ın son yapılma tarihini [lastDoneAt] yapar ve kaydeder;
  /// diğer hatırlatıcılara dokunmaz.
  Future<void> _setReminderLastDone(
    MaintenanceReminder reminder,
    DateTime lastDoneAt,
  ) async {
    final updated = [
      for (final r in _maintenanceReminders)
        if (r.id == reminder.id) r.copyWith(lastDoneAt: lastDoneAt) else r,
    ];
    final saved = await _saveMaintenanceReminders(updated);
    if (!saved || !mounted) return;
    unawaited(ReviewService.recordMaintenanceDone());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).maintenanceMarkDoneSnackbar),
      ),
    );
  }

  Future<void> _onMarkReminderDoneToday(MaintenanceReminder reminder) async {
    final now = DateTime.now();
    await _setReminderLastDone(
      reminder,
      DateTime(now.year, now.month, now.day),
    );
  }

  /// "Farklı tarih seç" — kullanıcı bakımı geçmişte (bugünden ÖNCE) bir
  /// tarihte yaptırdıysa o günü elle seçebilir; [_onMarkReminderDoneToday]
  /// gibi bugüne ZORLAMAZ. Sıradaki bakım tarihi
  /// `Product.computeNextMaintenanceDate` üzerinden seçilen tarih baz
  /// alınarak hesaplanır — burada ayrı bir hesap YOK (firstDate 2000,
  /// lastDate bugün — bakım gelecekte "yapılmış" olamaz).
  Future<void> _onPickReminderDate(MaintenanceReminder reminder) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: reminder.lastDoneAt ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      locale: const Locale('tr', 'TR'),
    );
    if (picked == null || !mounted) return;
    await _setReminderLastDone(
      reminder,
      DateTime(picked.year, picked.month, picked.day),
    );
  }

  Future<void> _onDeleteReminder(MaintenanceReminder reminder) async {
    final updated = [
      for (final r in _maintenanceReminders)
        if (r.id != reminder.id) r,
    ];
    await _saveMaintenanceReminders(updated);
  }

  /// "Hatırlatıcı ekle" — ad + aralık soran alt sayfayı açar; katalogdan bu
  /// ürüne uyan (henüz eklenmemiş) şablonlar hızlı doldurma çipi olarak
  /// sunulur. Sayfa bir [MaintenanceReminder] döndürürse listeye eklenir.
  Future<void> _onAddReminder() async {
    final l10n = AppLocalizations.of(context);
    if (_maintenanceReminders.length >= Product.maxMaintenanceReminders) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n.maintenanceReminderLimitReached(
              Product.maxMaintenanceReminders,
            ),
          ),
        ),
      );
      return;
    }
    final existingIds = _maintenanceReminders.map((r) => r.id).toSet();
    final reminder = await showModalBottomSheet<MaintenanceReminder>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _AddReminderSheet(
        templates: suggestMaintenanceTemplates(
          categoryId: _product.categoryId,
          productName: _product.name,
          existingReminderIds: existingIds,
        ),
        existingReminderIds: existingIds,
      ),
    );
    if (reminder == null || !mounted) return;
    await _saveMaintenanceReminders([..._maintenanceReminders, reminder]);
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
                label: Text(
                  l10n.thhCreatePetitionButton,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            // "THH" kısaltması uygulamada hiçbir yerde açılmıyordu (saha
            // denetimi, 2026-08-20) — kısaltmanın GEÇTİĞİ İLK YERDE açılır.
            const SizedBox(height: 6),
            Text(
              l10n.thhAbbreviationHint,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5, color: colors.sectionLabel),
            ),
            const SizedBox(height: 16),
            _NotificationPrefsCard(
              colors: colors,
              prefs: _notificationPrefs,
              busy: _prefsSaving,
              onChanged: _updateNotificationPrefs,
              permissionGranted: _notificationsAllowed,
              requestingPermission: _requestingNotificationPermission,
              onRequestPermission: _onRequestNotificationPermission,
            ),
            const SizedBox(height: 16),
            _MaintenanceCard(
              colors: colors,
              reminders: _maintenanceReminders,
              purchaseDate: product.purchaseDate,
              busy: _maintenanceSaving,
              onMarkDoneToday: _onMarkReminderDoneToday,
              onPickDate: _onPickReminderDate,
              onDelete: _onDeleteReminder,
              onAddReminder: _onAddReminder,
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
///
/// [permissionGranted] `false` iken (kullanıcı izin diyaloğunda "Şimdi değil"
/// dedi ya da izni sistemden kapattı) anahtarlar KAPALI ve devre dışı çizilir:
/// kayıtlı tercih ne olursa olsun o ürüne bildirim gitmiyor, üç anahtarı açık
/// göstermek yanlış durum bildirmekti (saha denetimi, 2026-08-20). Kayıtlı
/// tercihe dokunulmaz — izin geri verilince eski değerleriyle görünür.
class _NotificationPrefsCard extends StatelessWidget {
  final MuhurColors colors;
  final NotificationPrefs prefs;
  final bool busy;
  final ValueChanged<NotificationPrefs> onChanged;
  final bool permissionGranted;
  final bool requestingPermission;
  final VoidCallback onRequestPermission;

  const _NotificationPrefsCard({
    required this.colors,
    required this.prefs,
    required this.busy,
    required this.onChanged,
    required this.permissionGranted,
    required this.requestingPermission,
    required this.onRequestPermission,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locked = !permissionGranted;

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
            l10n.warrantyNotificationsLabel,
            style: TextStyle(
              color: colors.sectionLabel,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
            ),
          ),
          if (locked) ...[
            const SizedBox(height: 10),
            _NotificationPermissionNotice(
              colors: colors,
              busy: requestingPermission,
              onRequest: onRequestPermission,
            ),
          ],
          const SizedBox(height: 4),
          _ToggleRow(
            label: l10n.notify60Label,
            value: prefs.notify60 && permissionGranted,
            onChanged: (busy || locked)
                ? null
                : (v) => onChanged(prefs.copyWith(notify60: v)),
          ),
          _ToggleRow(
            label: l10n.notify30Label,
            value: prefs.notify30 && permissionGranted,
            onChanged: (busy || locked)
                ? null
                : (v) => onChanged(prefs.copyWith(notify30: v)),
          ),
          _ToggleRow(
            label: l10n.notify7Label,
            value: prefs.notify7 && permissionGranted,
            onChanged: (busy || locked)
                ? null
                : (v) => onChanged(prefs.copyWith(notify7: v)),
          ),
        ],
      ),
    );
  }
}

/// İzin verilmediğinde bildirim kartının başına giren uyarı şeridi + tek
/// çıkış yolu olan "İzin ver" düğmesi. Gerekçeli diyalog ömür boyu bir kez
/// gösterildiği için (`NotificationService._askedPrefKey`) "Şimdi değil"
/// diyen kullanıcının başka dönüş yolu YOKTU.
class _NotificationPermissionNotice extends StatelessWidget {
  final MuhurColors colors;
  final bool busy;
  final VoidCallback onRequest;

  const _NotificationPermissionNotice({
    required this.colors,
    required this.busy,
    required this.onRequest,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
      decoration: BoxDecoration(
        color: colors.warningBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.warningBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row + Expanded: uzun uyarı metni büyük textScaler'da sarmalanır,
          // ikonun yanından taşmaz.
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.notifications_off_outlined,
                size: 16,
                color: colors.warningText,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.notifPermissionBlockedWarning,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.3,
                    color: colors.warningText,
                  ),
                ),
              ),
            ],
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: busy ? null : onRequest,
              style: TextButton.styleFrom(
                foregroundColor: colors.warningText,
                visualDensity: VisualDensity.compact,
              ),
              child: busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      l10n.notifPermissionEnableButton,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
            ),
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

/// Periyodik bakım kartı — ürünün ADLANDIRILMIŞ hatırlatıcılarını listeler
/// (araba: "Muayene · 24 ay", "Kasko · 12 ay"...). Her satırın kendi
/// "yapıldı bugün"/"farklı tarih"/"sil" eylemleri vardır; "Hatırlatıcı ekle"
/// alt sayfası yenisini ekler. Eski tek-aralıklı üründen taşınan adsız
/// hatırlatıcı yerelleştirilmiş varsayılan adla ("Bakım") gösterilir.
class _MaintenanceCard extends StatelessWidget {
  final MuhurColors colors;
  final List<MaintenanceReminder> reminders;
  final DateTime purchaseDate;
  final bool busy;
  final void Function(MaintenanceReminder) onMarkDoneToday;
  final void Function(MaintenanceReminder) onPickDate;
  final void Function(MaintenanceReminder) onDelete;
  final VoidCallback onAddReminder;

  const _MaintenanceCard({
    required this.colors,
    required this.reminders,
    required this.purchaseDate,
    required this.busy,
    required this.onMarkDoneToday,
    required this.onPickDate,
    required this.onDelete,
    required this.onAddReminder,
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
          if (reminders.isEmpty)
            Text(
              l10n.maintenanceNoReminders,
              style: TextStyle(color: colors.sectionLabel, fontSize: 13),
            )
          else
            for (final reminder in reminders) ...[
              _MaintenanceReminderTile(
                colors: colors,
                reminder: reminder,
                purchaseDate: purchaseDate,
                busy: busy,
                onMarkDoneToday: () => onMarkDoneToday(reminder),
                onPickDate: () => onPickDate(reminder),
                onDelete: () => onDelete(reminder),
              ),
              if (reminder != reminders.last)
                Divider(height: 18, color: colors.cardBorder),
            ],
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              key: const Key('maintenanceAddReminderButton'),
              onPressed: busy ? null : onAddReminder,
              icon: const Icon(Icons.add, size: 16),
              label: Text(l10n.maintenanceAddReminderButton),
            ),
          ),
        ],
      ),
    );
  }
}

/// [_MaintenanceCard] içindeki tek hatırlatıcı satırı.
class _MaintenanceReminderTile extends StatelessWidget {
  final MuhurColors colors;
  final MaintenanceReminder reminder;
  final DateTime purchaseDate;
  final bool busy;
  final VoidCallback onMarkDoneToday;
  final VoidCallback onPickDate;
  final VoidCallback onDelete;

  const _MaintenanceReminderTile({
    required this.colors,
    required this.reminder,
    required this.purchaseDate,
    required this.busy,
    required this.onMarkDoneToday,
    required this.onPickDate,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final name = reminder.name.trim().isEmpty
        ? l10n.maintenanceDefaultReminderName
        : reminder.name;
    final nextDate = reminder.nextDate(purchaseDate);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '$name · ${l10n.monthsSuffix(reminder.intervalMonths)}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            IconButton(
              key: Key('maintenanceDeleteButton_${reminder.id}'),
              tooltip: l10n.maintenanceReminderDeleteTooltip,
              onPressed: busy ? null : onDelete,
              icon: Icon(
                Icons.delete_outline,
                size: 18,
                color: colors.sectionLabel,
              ),
            ),
          ],
        ),
        Text(
          l10n.maintenanceNextDateLabel(
            DateFormat('dd.MM.yyyy').format(nextDate),
          ),
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            OutlinedButton(
              key: Key('maintenanceMarkDoneButton_${reminder.id}'),
              onPressed: busy ? null : onMarkDoneToday,
              child: Text(l10n.maintenanceMarkDoneButton),
            ),
            TextButton(
              key: Key('maintenancePickDateButton_${reminder.id}'),
              onPressed: busy ? null : onPickDate,
              child: Text(l10n.maintenancePickDateButton),
            ),
          ],
        ),
      ],
    );
  }
}

/// "Hatırlatıcı ekle" alt sayfası — ad + aralık (6/12/24 ay) sorar;
/// [templates] doluysa katalog önerileri hızlı doldurma çipi olarak en
/// üstte gösterilir (çipe dokunmak adı+aralığı doldurur; kullanıcı yine de
/// düzenleyebilir). Kaydet, [MaintenanceReminder] döndürür.
class _AddReminderSheet extends StatefulWidget {
  final List<MaintenanceTemplate> templates;
  final Set<String> existingReminderIds;

  const _AddReminderSheet({
    required this.templates,
    required this.existingReminderIds,
  });

  @override
  State<_AddReminderSheet> createState() => _AddReminderSheetState();
}

class _AddReminderSheetState extends State<_AddReminderSheet> {
  final _nameController = TextEditingController();
  int _intervalMonths = 12;

  /// Çipten doldurulduysa şablonun id'si — ad/aralık sonradan elle
  /// DEĞİŞTİRİLMEDİYSE hatırlatıcı şablonun sabit `tpl_*` id'siyle kaydedilir
  /// (aynı şablonun ikinci kez önerilmesini engeller).
  String? _selectedTemplateReminderId;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _applyTemplate(MaintenanceTemplate template) {
    final languageCode = Localizations.localeOf(context).languageCode;
    setState(() {
      _nameController.text = template.nameForLanguage(languageCode);
      _intervalMonths = template.intervalMonths;
      _selectedTemplateReminderId = template.reminderId;
    });
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    final id =
        _selectedTemplateReminderId ??
        'r_${DateTime.now().microsecondsSinceEpoch}';
    Navigator.of(context).pop(
      MaintenanceReminder(id: id, name: name, intervalMonths: _intervalMonths),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = MuhurColors.of(context);
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.maintenanceAddReminderButton,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          if (widget.templates.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final template in widget.templates)
                  ActionChip(
                    key: Key('maintenanceTemplateChip_${template.id}'),
                    label: Text(
                      l10n.maintenanceSuggestChipLabel(
                        template.nameForLanguage(
                          Localizations.localeOf(context).languageCode,
                        ),
                        template.intervalMonths,
                      ),
                    ),
                    onPressed: () => _applyTemplate(template),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            key: const Key('maintenanceReminderNameField'),
            controller: _nameController,
            decoration: InputDecoration(
              labelText: l10n.maintenanceReminderNameLabel,
              hintText: l10n.maintenanceReminderNameHint,
            ),
            onChanged: (_) {
              // Elle düzenleme şablon bağını koparır — ad artık şablonu
              // birebir yansıtmıyor olabilir.
              if (_selectedTemplateReminderId != null) {
                setState(() => _selectedTemplateReminderId = null);
              }
            },
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 12),
          Text(
            l10n.maintenanceIntervalLabel,
            style: TextStyle(
              color: colors.sectionLabel,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final months in const [6, 12, 24])
                ChoiceChip(
                  key: Key('maintenanceIntervalChoice_$months'),
                  label: Text(l10n.monthsSuffix(months)),
                  selected: _intervalMonths == months,
                  onSelected: (_) {
                    setState(() {
                      _intervalMonths = months;
                      _selectedTemplateReminderId = null;
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('maintenanceReminderSaveButton'),
              onPressed: _submit,
              child: Text(l10n.maintenanceReminderSaveButton),
            ),
          ),
        ],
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
      unawaited(ReviewService.recordCardShared());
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
    final scheme = Theme.of(context).colorScheme;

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
                    // Sayfanın BİRİNCİL eylemi. ElevatedButton'un Material 3
                    // varsayılanı soluk gri-yeşil bir yüzeydi ve en zayıf
                    // buton gibi duruyordu (saha denetimi, 2026-08-20) —
                    // marka rengiyle DOLU çizilir.
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: FilledButton.icon(
                        onPressed: _sharing ? null : () => _share(isPro),
                        style: FilledButton.styleFrom(
                          backgroundColor: scheme.primary,
                          foregroundColor: scheme.onPrimary,
                          textStyle: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: _sharing
                            ? SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: scheme.onPrimary,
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
