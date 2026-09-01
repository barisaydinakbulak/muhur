import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../data/inbox_repository.dart';
import '../data/product_repository.dart';
import '../data/sample_products.dart';
import '../l10n/generated/app_localizations.dart';
import '../models/category.dart';
import '../models/inbox_item.dart';
import '../models/parsed_receipt.dart';
import '../models/product.dart';
import '../services/analytics_service.dart';
import '../services/auth_service.dart';
import '../services/batch_scan_queue_controller.dart';
import '../services/home_widget_sync_service.dart';
import '../services/notification_service.dart';
import '../services/pdf_thumbnail.dart';
import '../services/plan_service.dart';
import '../services/receipt_document_service.dart';
import '../services/receipt_intake_controller.dart';
import '../services/receipt_parser.dart';
import '../services/receipt_uploader.dart';
import '../services/review_service.dart';
import '../services/share_intent_service.dart';
import '../utils/money.dart';
import '../theme/app_theme.dart';
import '../utils/avatar_initial.dart';
import '../utils/category_icon.dart';
import '../utils/store_display.dart';
import '../widgets/batch_scan_progress_dialog.dart';
import '../widgets/guest_banner.dart';
import '../widgets/pro_badge.dart';
import '../widgets/seal_stamp_overlay.dart';
import '../widgets/vault_hero_card.dart';
import '../widgets/warranty_ring.dart';
import 'add_product_screen.dart';
import 'pro_screen.dart';
import 'product_detail_screen.dart';
import 'profile_screen.dart';
import 'receipt_scan_sheet.dart';

/// Bu eşiğin altında/eşitinde olan ürünler "yaklaşan garanti" sayılır.
const int upcomingWarrantyThresholdDays = 30;

/// Geri sayım halkasında kırmızı gösterilecek eşik.
const int ringDangerThresholdDays = 15;

/// Kademeli giriş animasyonu (fade + yukarı kayma) yalnız listenin ilk bu
/// kadar satırında oynar — sonrakiler animasyonsuz belirir (uzun kasalarda
/// gecikme birikmesin diye).
const int staggeredListEntranceLimit = 10;

/// Kasa listesindeki "garanti durumu" filtresinin seçenekleri —
/// [Product.remainingWarrantyDays]'ten türetilir, ayrı bir alan tutulmaz.
enum VaultWarrantyFilter { upcoming, expired, active }

bool _matchesWarrantyFilter(Product product, VaultWarrantyFilter? filter) {
  if (filter == null) return true;
  final remaining = product.remainingWarrantyDays;
  return switch (filter) {
    VaultWarrantyFilter.expired => remaining < 0,
    VaultWarrantyFilter.upcoming =>
      remaining >= 0 && remaining <= upcomingWarrantyThresholdDays,
    VaultWarrantyFilter.active => remaining > upcomingWarrantyThresholdDays,
  };
}

bool _matchesSearchQuery(Product product, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  return product.name.toLowerCase().contains(q) ||
      product.store.toLowerCase().contains(q) ||
      (product.brand?.toLowerCase().contains(q) ?? false) ||
      (product.model?.toLowerCase().contains(q) ?? false);
}

/// "Kasa" ekranı — alt gezinme ve ortada ekle butonu.
class HomeScreen extends StatefulWidget {
  final ProductRepository repository;

  /// Fatura yüklemelerinin gideceği `users/{uid}/` dizini için mevcut
  /// kullanıcının uid'i. `null` ise kamera/galeri/PDF taraması devre dışı
  /// kalır ve kullanıcıya bilgi verilir (yalnızca "Elle ekle" çalışır).
  final String? uid;

  /// Testler için enjekte edilebilir; verilmezse Firebase Storage/Functions
  /// üzerinden çalışan gerçek uygulama ilk kullanımda tembel oluşturulur.
  final ReceiptIntakeController? receiptIntakeController;

  /// E-posta ile gelen faturaların (Gelen kutusu şeridi) kaynağı. `null` ise
  /// (varsayılan) şerit hiç gösterilmez. `product_repository` ile aynı
  /// desen: [FirestoreProductRepository] gibi gerçek uygulama BURADA
  /// otomatik OLUŞTURULMAZ (uid varken bile) — main.dart açılışta enjekte
  /// eder. Aksi halde `late final` olsa da `build()` içinde okunduğu için
  /// uid enjekte edip Firebase kurmayan mevcut widget testleri
  /// `FirebaseFirestore.instance` çağrısında çökerdi.
  final InboxRepository? inboxRepository;

  /// E-posta gelen kutusu (inbox) akışında AI Onay ekranının belge
  /// önizlemesi için — yerelde bayt yoktur, Storage'dan indirmek gerekir.
  /// `null` ise (varsayılan) önizleme kartı hiçbir ağ çağrısı yapmaz, yalnız
  /// fallback ikonu gösterir. `inboxRepository` ile aynı desen: gerçek
  /// uygulama bunu main.dart'tan enjekte eder.
  final ReceiptDocumentService? documentService;

  /// AI Onay ekranındaki PDF belge önizlemesi (ilk sayfa render) için.
  /// `null` ise (varsayılan) PDF önizlemesi hiç denenmez — yalnız fallback
  /// ikon gösterilir. Testlerde ASLA gerçek [PdfxFirstPageRenderer.instance]
  /// enjekte edilmemeli: pdfx'in native platform kanalı testte kayıtlı
  /// değilken çağrı hata fırlatmak yerine sonsuza dek asılı kalabiliyor.
  /// Gerçek uygulama bunu main.dart'tan enjekte eder.
  final PdfFirstPageRenderer? pdfRenderer;

  /// Profil sekmesine iletilir (Google ile bağlama/çıkış). Testler için
  /// enjekte edilebilir; verilmezse gerçek Firebase/Google ile çalışan
  /// [AuthService] tembel oluşturulur.
  final AuthService? authService;

  /// Karşılama ekranındayken (oturum yokken) gelen bir paylaşım varsa,
  /// oturum açılıp bu ekran kurulduğunda TEK SEFERLİK işlenmek üzere
  /// (main.dart'taki `ShareIntakeCoordinator.takePending()`'den).
  final ShareIntentResult? pendingShare;

  /// Bu ekran zaten açıkken (uygulama ön planda, oturum açık) gelen
  /// paylaşımlar — her olay AI tarama akışına yönlendirilir.
  final Stream<ShareIntentResult>? shareEvents;

  /// Testler için enjekte edilebilir; verilmezse gerçek Firebase Analytics
  /// üzerinden çalışan uygulama tembel oluşturulur.
  final AnalyticsService? analyticsService;

  /// AI Onay ekranına ([AddProductScreen]) iletilir — kaydedince ilk ürün
  /// bildirim izni akışını tetikler. Testler için enjekte edilebilir;
  /// verilmezse gerçek Firebase Messaging/SharedPreferences üzerinden
  /// çalışan uygulama tembel oluşturulur.
  final NotificationService? notificationService;

  /// Kasa listesi her değiştiğinde Android ana ekran widget'ını (en yakın
  /// biten garanti + yaklaşan bakım) tazeler. Testler için enjekte
  /// edilebilir; verilmezse gerçek `home_widget` platform kanalı üzerinden
  /// çalışan uygulama tembel oluşturulur (bkz. [HomeWidgetSyncService] —
  /// hatasını kendi içinde yutar, test ortamında platform kanalı kayıtlı
  /// olmasa bile ekranı çökertmez).
  final HomeWidgetSyncService? homeWidgetSyncService;

  const HomeScreen({
    super.key,
    this.repository = const SampleProductRepository(),
    this.uid,
    this.receiptIntakeController,
    this.inboxRepository,
    this.documentService,
    this.pdfRenderer,
    this.authService,
    this.pendingShare,
    this.shareEvents,
    this.analyticsService,
    this.notificationService,
    this.homeWidgetSyncService,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  /// Kasa sekmesindeki arama/filtre paneli açık mı — FAB'ın görünürlüğünü
  /// belirler (bkz. [_onVaultSearchActiveChanged]). Panelin kendi durumu
  /// [_VaultContentState]'te tutulur, buraya yalnız yansıtılır.
  bool _vaultSearchActive = false;

  /// Kök/ana ekranda sistem geri tuşuna TEK basışta uygulamadan çıkılmasın
  /// diye — bu ekran Navigator'ın en altındaki rotadır (pop edilecek başka
  /// sayfa yok), varsayılan davranış doğrudan uygulamayı kapatırdı. İlk
  /// basışta bir SnackBar gösterilir; bu alandaki zaman damgasından 2 saniye
  /// içinde ikinci kez basılırsa gerçekten çıkılır. İç ekranlar (ürün
  /// detayı, profil alt sayfaları vb.) [MaterialPageRoute] ile push
  /// edildiğinden kendi rotalarını normal şekilde pop eder — bu davranış
  /// yalnız burada, kökte devrededir.
  DateTime? _lastBackPressAt;

  static const _backPressExitWindow = Duration(seconds: 2);

  void _handleBackPress() {
    // Profil sekmesindeyken geri tuşu önce Kasa'ya döner — çıkış akışı
    // (double-back-to-exit) yalnız Kasa sekmesindeyken tetiklenir.
    if (_selectedIndex == 1) {
      _onNavTap(0);
      return;
    }
    final now = DateTime.now();
    final last = _lastBackPressAt;
    if (last != null && now.difference(last) <= _backPressExitWindow) {
      SystemNavigator.pop();
      return;
    }
    _lastBackPressAt = now;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).exitConfirmMessage),
        duration: _backPressExitWindow,
      ),
    );
  }

  /// Misafir şeridi bu oturum için kapatıldı mı — bellekte tutulur, kalıcı
  /// değildir (her yeni açılışta şerit tekrar değerlendirilir).
  bool _guestBannerDismissed = false;

  /// [GuestBanner]'ın kendi yükleniyor göstergesi artık ihtiyaç duymuyor —
  /// giriş seçimi (Google/Apple) [showSignInOptionsSheet] içindeki alt
  /// sayfada yapılıyor, o da kendi meşgul durumunu kendi yönetiyor. Şerit
  /// hep boşta (`false`) kalır; imzayı bozmamak için parametre duruyor.
  final bool _guestConnectBusy = false;

  late final ReceiptIntakeController _intakeController =
      widget.receiptIntakeController ??
      ReceiptIntakeController(
        uploader: FirebaseReceiptUploader(),
        parser: CloudFunctionsReceiptParser(),
      );

  late final AuthService _authService = widget.authService ?? AuthService();

  late final PlanService _planService = PlanService(
    repository: widget.repository,
  );

  late final AnalyticsService _analytics =
      widget.analyticsService ?? AnalyticsService();

  // NOT (bilinçli tercih): uid varsa OTOMATİK FirestoreInboxRepository
  // kurmuyoruz — [_authService]/[_planService]'in aksine bu alan `build()`
  // içinde okunur, `late final` olsa bile İLK build'de değerlendirilir. Eğer
  // burada uid'e göre gerçek Firestore'a bağlanan bir repository lazy
  // oluştursaydık, uid enjekte edip Firebase'i başlatmayan mevcut widget
  // testleri (ör. home_screen_plan_limit_test.dart) `FirebaseFirestore
  // .instance` çağrısında çökerdi. Bunun yerine `product_repository` ile
  // aynı deseni izliyoruz: gerçek uygulama bunu main.dart'tan enjekte eder.
  InboxRepository? get _inboxRepository => widget.inboxRepository;

  StreamSubscription<ShareIntentResult>? _shareSub;

  @override
  void initState() {
    super.initState();
    final pending = widget.pendingShare;
    if (pending != null) {
      // Ekran ilk çizimini bitirdikten sonra işle — henüz `build` sırasında
      // dialog/SnackBar açmaya çalışmayalım.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _handleShareResult(pending),
      );
    }
    final events = widget.shareEvents;
    if (events != null) {
      _shareSub = events.listen(_handleShareResult);
    }
    // Uygulama içi değerlendirme: soğuk açılışta Kasa ekranı nötr an sayılır
    // (mimar kararı) — başka HİÇBİR akışın ortasında tetiklenmez. Post-frame:
    // ilk çizim bitmeden platform diyaloğu açılmaya çalışılmasın.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(ReviewService.maybeRequestReview()),
    );
  }

  @override
  void dispose() {
    _shareSub?.cancel();
    super.dispose();
  }

  /// Android/iOS "Paylaş" ile gelen dosyaları (varsa, hepsini — birden fazla
  /// desteklenen dosya paylaşıldıysa tümü kuyruğa alınır) mevcut toplu tarama
  /// hattına ([_startBatchScan]) verir. Desteklenmeyen tür burada nazikçe
  /// bildirilir.
  void _handleShareResult(ShareIntentResult result) async {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    if (result.unsupported) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.shareUnsupportedFile)));
      return;
    }
    if (result.files.isEmpty) return;
    final gate = await _ensureCanAddProduct();
    if (!gate.allowed) return;
    if (!mounted) return;
    final inputs = [
      for (final shared in result.files)
        await _fileInput(File(shared.path), shared.mimeType),
    ];
    if (!mounted) return;
    unawaited(
      _startBatchScan(inputs, source: 'share', bypassLimit: gate.bypassed),
    );
  }

  /// Yeni ürün ekleme akışını (elle/AI tarama/paylaşım) başlatmadan önce
  /// ücretsiz katman limitini kontrol eder. Limit dolmuşsa Pro ekranını açar;
  /// kullanıcı satın almadan/geri yüklemeden kapatırsa `allowed: false`
  /// döner (akış başlamaz). Ekranda gerçek satın alma ya da geri yükleme
  /// başarılı olursa `allowed: true, bypassed: true` döner ve ekleme akışı
  /// devam eder. `bypassed`, çağıranın (toplu tarama akışında
  /// [_startBatchScan]) o TEK işlem için kalan-hak hesabını hemen limitten
  /// muaf tutabilmesi içindir — `watchStatus()`'un satın alma sonrası
  /// `isPro`'yu yansıtması için yeniden okunmasını beklemek yerine.
  Future<({bool allowed, bool bypassed})> _ensureCanAddProduct() async {
    final status = await _planService.watchStatus().first;
    if (!status.isAtLimit) return (allowed: true, bypassed: false);
    if (!mounted) return (allowed: false, bypassed: false);
    final bypassed = await showProScreen(
      context,
      uid: widget.uid,
      trigger: 'limit',
      authService: widget.authService,
      repository: widget.repository,
    );
    // Rozet/limit metni satın alma sonrası anında güncellensin diye —
    // `PlanService.isPro` girdilerinin değişimi kendiliğinden yeniden çizim tetiklemez.
    if (bypassed && mounted) setState(() {});
    return (allowed: bypassed, bypassed: bypassed);
  }

  Future<void> _onAddPressed() async {
    final gate = await _ensureCanAddProduct();
    if (!gate.allowed) return;
    if (!mounted) return;
    final choice = await showReceiptScanSheet(context);
    if (choice == null || !mounted) return;

    if (choice == ReceiptScanChoice.manual) {
      await _openManualAdd();
      return;
    }

    await _scanAndReview(choice, bypassLimit: gate.bypassed);
  }

  Future<void> _openManualAdd() async {
    final added = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            AddProductScreen(repository: widget.repository, uid: widget.uid),
      ),
    );
    if (added == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).addedToVault)),
      );
    }
  }

  /// Gelen kutusu şeridine dokununca açılır: mevcut AI Onay ekranı
  /// ([AddProductScreen]) e-postadan gelen ayrıştırma sonucuyla açılır.
  /// Kullanıcı onaylayıp kaydederse (ürün oluşturulunca) inbox dokümanı
  /// silinir; vazgeçerse (pop(false)/geri) doküman "onay bekliyor" olarak
  /// kalır — sessizce kaybolmaz.
  Future<void> _openInboxItem(InboxItem item) async {
    final parsed = item.parsed;
    if (parsed == null) return;

    // E-posta ile gelen fatura sunucuda (inboundEmail Cloud Function)
    // önceden ayrıştırılmıştır — istemci için "tarama" burada, kullanıcı
    // gelen kutusundaki öğeyi açtığında başlar/biter.
    unawaited(_analytics.scanStarted(source: 'email'));
    unawaited(
      _analytics.scanSucceeded(
        model: parsed.model,
        lowConfidence: _isLowConfidence(parsed),
      ),
    );

    final added = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AddProductScreen(
          repository: widget.repository,
          uid: widget.uid,
          aiResult: parsed,
          receiptStoragePath: item.receiptStoragePath,
          receiptMimeType: item.mimeType,
          documentMissing: item.documentMissing,
          // E-posta gelen kutusu akışında yerel bayt yok — belge yalnız
          // Storage'da. [widget.documentService] verilmişse (main.dart
          // gerçek uygulamada enjekte eder) önizleme kartı onu kullanıp
          // ilk sayfayı indirir; testlerde `null` kalır (ağ çağrısı yok).
          documentService: widget.documentService,
          pdfRenderer: widget.pdfRenderer,
          notificationService: widget.notificationService,
        ),
      ),
    );
    if (added == true) {
      await _inboxRepository?.deleteItem(item.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).addedToVault)),
      );
    }
  }

  /// FAB'dan "kamera/galeri/PDF" seçimi — galeri ve PDF çoklu seçime izin
  /// verir; kamera doğası gereği tek karedir. Sonuç, kaynağı ne olursa olsun
  /// (1 ya da N dosya) tek bir kuyruğa ([_startBatchScan]) verilir —
  /// KOPYALANMAZ.
  Future<void> _scanAndReview(
    ReceiptScanChoice choice, {
    bool bypassLimit = false,
  }) async {
    if (widget.uid == null) {
      // Kamera/galeriyi hiç açmadan erken çık — [_startBatchScan] da aynı
      // kontrolü yapar, ama burada picker'ı gereksiz tetiklememek için önce
      // biz bakıyoruz.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).sessionNotFound)),
      );
      return;
    }

    List<BatchScanInput> inputs;

    try {
      switch (choice) {
        case ReceiptScanChoice.camera:
          final xfile = await ImagePicker().pickImage(
            source: ImageSource.camera,
            imageQuality: 90,
          );
          if (xfile == null || !mounted) return;
          inputs = [
            await _fileInput(
              File(xfile.path),
              _imageMimeTypeForPath(xfile.path),
            ),
          ];
          break;
        case ReceiptScanChoice.gallery:
          final xfiles = await ImagePicker().pickMultiImage(imageQuality: 90);
          if (xfiles.isEmpty || !mounted) return;
          inputs = [
            for (final xfile in xfiles)
              await _fileInput(
                File(xfile.path),
                _imageMimeTypeForPath(xfile.path),
              ),
          ];
          break;
        case ReceiptScanChoice.pdf:
          final picked = await FilePicker.pickFiles(
            type: FileType.custom,
            allowedExtensions: ['pdf'],
          );
          final paths = picked.map((f) => f.path).whereType<String>().toList();
          if (paths.isEmpty || !mounted) return;
          inputs = [
            for (final path in paths)
              await _fileInput(File(path), 'application/pdf'),
          ];
          break;
        case ReceiptScanChoice.manual:
          return; // showReceiptScanSheet zaten manual'ı burada ayırıyor.
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).fileSelectFailed('$e')),
        ),
      );
      return;
    }

    if (!mounted) return;
    final source = switch (choice) {
      ReceiptScanChoice.camera => 'camera',
      ReceiptScanChoice.gallery => 'gallery',
      ReceiptScanChoice.pdf => 'pdf',
      ReceiptScanChoice.manual => 'manual',
    };
    await _startBatchScan(inputs, source: source, bypassLimit: bypassLimit);
  }

  /// Yerel dosya baytlarını okuyup [BatchScanInput.documentBytes]'a koyar —
  /// AI Onay ekranındaki önizleme kartı görsel VEYA PDF ilk sayfası için bu
  /// baytları kullanır. Kamera/galeri/PDF seçim ve paylaşım akışlarının
  /// (bkz. [_handleShareResult]) hepsi bu tek yoldan geçer — KOPYALANMAZ.
  Future<BatchScanInput> _fileInput(File file, String mimeType) async {
    Uint8List? bytes;
    try {
      bytes = await file.readAsBytes();
    } catch (_) {
      // Önizleme okunamazsa akışı durdurmaya gerek yok.
    }
    return BatchScanInput(file: file, mimeType: mimeType, documentBytes: bytes);
  }

  /// Seçilen (1 ya da N) belgeyi tek bir kuyrukta SIRAYLA (paralel DEĞİL)
  /// yükler+ayrıştırır ([BatchScanQueueController]), ilerlemeyi tam ekran
  /// olmayan bir panelde gösterir, sonra her başarılı belgeyi art arda AI
  /// Onay ekranından geçirir. Kamera/galeri/PDF FAB akışıyla ([_scanAndReview])
  /// ve paylaşım akışıyla ([_handleShareResult]) ortak — KOPYALANMAZ.
  Future<void> _startBatchScan(
    List<BatchScanInput> inputs, {
    required String source,
    bool bypassLimit = false,
  }) async {
    if (inputs.isEmpty || !mounted) return;
    final uid = widget.uid;
    if (uid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).sessionNotFound)),
      );
      return;
    }

    // Kalan hak kuyruk başlarken BİR KEZ hesaplanır — Pro kullanıcı hiç
    // sınırlanmaz, ücretsizde yalnız kalan kadarı işlenir (API maliyeti
    // yaratmasın diye kalanlar hiç ağa gönderilmez). Ücretsiz katımda AYRICA
    // tek işlemde en fazla [PlanService.freeBatchScanLimit] belge işlenir —
    // kalan ürün hakkı bundan fazla olsa bile TEK seferlik toplu tarama
    // sınırsız değildir (bkz. sabitin üstündeki gerekçe). İkisinden hangisi
    // daha darsa o geçerli olur; aşan kısım [BatchScanItemStatus.limitSkipped]
    // olur ve mevcut "batch_limit" Pro ekranı akışı (aşağıda) DEĞİŞMEDEN
    // devreye girer.
    //
    // [bypassLimit]: çağıran ([_ensureCanAddProduct]) bu tek işlem için
    // kullanıcının paywall'da GERÇEK bir satın alma/geri yükleme
    // tamamladığını bildirdiyse, bu tarama Pro kullanıcı gibi davranır —
    // limit burada TEKRAR uygulanmaz. Aksi halde `watchStatus()`'un satın
    // alma sonrası `isPro`'yu henüz yansıtmaması yüzünden allowance yeniden
    // 0 çıkar ve az önce satın alan kullanıcı tıkanırdı.
    final status = await _planService.watchStatus().first;
    if (!mounted) return;
    final unlimited = status.isPro || bypassLimit;
    final remainingProductSlots = unlimited
        ? inputs.length
        : (PlanService.freeProductLimit - status.activeProductCount).clamp(
            0,
            inputs.length,
          );
    final allowance = unlimited
        ? remainingProductSlots
        : remainingProductSlots.clamp(0, PlanService.freeBatchScanLimit);

    unawaited(_analytics.scanStarted(source: source));

    final controller = BatchScanQueueController(
      inputs: inputs,
      intakeController: _intakeController,
      uid: uid,
      allowance: allowance,
    );

    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => BatchScanProgressDialog(controller: controller),
      ),
    );

    await controller.run();

    for (final item in controller.items) {
      if (item.status == BatchScanItemStatus.success) {
        final result = item.result!;
        unawaited(
          _analytics.scanSucceeded(
            model: result.model,
            lowConfidence: _isLowConfidence(result),
          ),
        );
      } else if (item.status == BatchScanItemStatus.error) {
        unawaited(
          _analytics.scanFailed(reason: item.error.runtimeType.toString()),
        );
      }
    }

    if (!mounted) return;
    Navigator.of(context).pop(); // İlerleme panelini kapat.

    if (controller.limitSkippedCount > 0) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      await showProScreen(
        context,
        uid: uid,
        trigger: 'batch_limit',
        infoMessage: l10n.batchLimitInfoMessage(
          controller.successCount + controller.errorCount,
          controller.limitSkippedCount,
        ),
        authService: widget.authService,
        repository: widget.repository,
      );
      // Rozet satın alma sonrası anında güncellensin diye — Pro kararı (`PlanService.isPro`)
      // değişimi kendiliğinden yeniden çizim tetiklemez.
      if (mounted) setState(() {});
    }

    if (!mounted) return;
    final savedCount = await _reviewBatchItems(controller.successfulItems);

    // Toplu akışta her üründe DEĞİL, yalnız kuyruğun tamamı bittiğinde bir
    // kez gösterilir — tekil kayıtlardaki damga [AddProductScreen] içinde.
    if (savedCount > 0 && mounted) {
      await showSealStampOverlay(context);
      unawaited(ReviewService.recordProductsSaved(savedCount));
    }

    if (!mounted) return;
    final errorCount = controller.errorCount;
    if (savedCount == 0 && errorCount == 0) return;
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          errorCount > 0
              ? l10n.batchSummaryWithErrorsSnackbar(savedCount, errorCount)
              : l10n.batchSummarySnackbar(savedCount),
        ),
      ),
    );
  }

  /// Başarıyla işlenmiş her belgeyi TEK TEK, mevcut AI Onay ekranından
  /// ([AddProductScreen]) geçirir — biri kapanınca otomatik sıradaki açılır.
  /// "Atla" seçilirse belge kaydedilmez ve yüklenen Storage dosyası silinir.
  /// Döndürdüğü sayı: kullanıcının fiilen kaydettiği (atlamadığı) belge adedi.
  Future<int> _reviewBatchItems(List<BatchScanItem> items) async {
    var savedCount = 0;
    for (final item in items) {
      if (!mounted) break;
      final added = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => AddProductScreen(
            repository: widget.repository,
            uid: widget.uid,
            aiResult: item.result,
            receiptStoragePath: item.storagePath,
            receiptMimeType: item.input.mimeType,
            documentBytes: item.input.documentBytes,
            documentService: widget.documentService,
            pdfRenderer: widget.pdfRenderer,
            notificationService: widget.notificationService,
            showSkipButton: true,
            onSkip: () {
              final path = item.storagePath;
              if (path != null) {
                unawaited(_intakeController.uploader.deleteReceipt(path));
              }
            },
          ),
        ),
      );
      if (added == true) savedCount++;
    }
    return savedCount;
  }

  /// Herhangi bir alan < 0.7 güvenle okunduysa `true` — `scan_succeeded`
  /// analytics olayının `low_confidence` parametresi için.
  bool _isLowConfidence(ParsedReceipt result) {
    final c = result.confidence;
    return c.store < 0.7 ||
        c.productName < 0.7 ||
        c.purchaseDate < 0.7 ||
        c.totalAmount < 0.7;
  }

  void _onNavTap(int index) {
    setState(() {
      _selectedIndex = index;
      // Sekme değişince Kasa gövdesi ağaçtan çıkar ve arama paneli durumu
      // sıfırlanır — bayrak açık kalırsa Kasa'ya dönüldüğünde FAB gizli
      // kalırdı.
      _vaultSearchActive = false;
    });
  }

  /// Kasa'daki arama/filtre paneli açıkken FAB gizlenir: panel açılınca klavye
  /// de gelir ve merkeze yanaşmış FAB tam olarak arama kutusunun/sonuç
  /// metninin üstüne oturuyordu (saha denetimi bulgusu). Arama modunda
  /// kullanıcı ürün ARIYOR, ürün EKLEMİYOR — buton kapatılınca geri gelir.
  void _onVaultSearchActiveChanged(bool active) {
    if (_vaultSearchActive == active) return;
    setState(() => _vaultSearchActive = active);
  }

  void _dismissGuestBanner() {
    setState(() => _guestBannerDismissed = true);
  }

  /// Misafir şeridindeki "Giriş yap" butonu — Profil sekmesindeki mevcut
  /// giriş akışıyla ([showSignInOptionsSheet], `profile_screen.dart`) AYNI
  /// seçim sayfasını açar, kod tekrarı yapılmaz. Eskiden bu buton yalnız
  /// Profil sekmesine geçiyordu (kullanıcı bildirimi: "çok saçma" — giriş
  /// akışını başlatmadan yalnız sekme değiştiriyordu); DAHA SONRA doğrudan
  /// Google'a bağlanacak şekilde düzeltildi ama bu kez Apple'ı hiç
  /// sunmuyordu (saha bulgusu, 2026-08-31 — Guideline 4.8 iOS'ta Apple'ı da
  /// eşit ağırlıkta gerektiriyor). Artık şerit her iki seçeneği birden
  /// gösteren aynı alt sayfayı açıyor.
  Future<void> _connectGuestGoogle() async {
    await showSignInOptionsSheet(
      context: context,
      authService: _authService,
      repository: widget.repository,
    );
  }

  @override
  Widget build(BuildContext context) {
    final body = _selectedIndex == 0
        ? _VaultBody(
            onAvatarTap: () => _onNavTap(1),
            repository: widget.repository,
            authService: _authService,
            uid: widget.uid,
            analytics: _analytics,
            inboxRepository: _inboxRepository,
            onInboxItemTap: _openInboxItem,
            guestBannerDismissed: _guestBannerDismissed,
            onGuestBannerConnectTap: _connectGuestGoogle,
            onGuestBannerDismiss: _dismissGuestBanner,
            guestConnectBusy: _guestConnectBusy,
            homeWidgetSyncService: widget.homeWidgetSyncService,
            onSearchActiveChanged: _onVaultSearchActiveChanged,
          )
        : ProfileScreen(
            authService: _authService,
            repository: widget.repository,
          );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleBackPress();
      },
      child: Scaffold(
        body: SafeArea(child: body),
        floatingActionButton: _selectedIndex == 0 && !_vaultSearchActive
            ? _SealFab(key: const Key('vaultAddFab'), onPressed: _onAddPressed)
            : null,
        floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
        bottomNavigationBar: BottomAppBar(
          shape: const CircularNotchedRectangle(),
          notchMargin: 8,
          height: 72,
          child: SafeArea(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _NavButton(
                  icon: Icons.inventory_2_outlined,
                  label: AppLocalizations.of(context).navVault,
                  selected: _selectedIndex == 0,
                  onTap: () => _onNavTap(0),
                ),
                const SizedBox(width: 48),
                _NavButton(
                  icon: Icons.person_outline,
                  label: AppLocalizations.of(context).navProfile,
                  selected: _selectedIndex == 1,
                  onTap: () => _onNavTap(1),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// [path]'in uzantısına göre görüntü MIME tipini tahmin eder — varsayılan
/// image/jpeg (kamera çekimleri genelde jpg/heic döner, sıkıştırma zaten
/// JPEG'e çevirir).
String _imageMimeTypeForPath(String path) {
  final lower = path.toLowerCase();
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.webp')) return 'image/webp';
  if (lower.endsWith('.gif')) return 'image/gif';
  return 'image/jpeg';
}

class _VaultBody extends StatefulWidget {
  final VoidCallback? onAvatarTap;
  final ProductRepository repository;
  final AuthService authService;
  final String? uid;
  final AnalyticsService analytics;
  final InboxRepository? inboxRepository;
  final ValueChanged<InboxItem> onInboxItemTap;
  final bool guestBannerDismissed;
  final VoidCallback onGuestBannerConnectTap;
  final VoidCallback onGuestBannerDismiss;
  final bool guestConnectBusy;
  final HomeWidgetSyncService? homeWidgetSyncService;

  /// Arama/filtre paneli açılıp kapandığında haber verir — ana ekran FAB'ı
  /// buna göre gizler/gösterir.
  final ValueChanged<bool>? onSearchActiveChanged;

  const _VaultBody({
    this.onAvatarTap,
    required this.repository,
    required this.authService,
    this.uid,
    required this.analytics,
    this.inboxRepository,
    required this.onInboxItemTap,
    required this.guestBannerDismissed,
    required this.onGuestBannerConnectTap,
    required this.onGuestBannerDismiss,
    this.guestConnectBusy = false,
    this.homeWidgetSyncService,
    this.onSearchActiveChanged,
  });

  @override
  State<_VaultBody> createState() => _VaultBodyState();
}

class _VaultBodyState extends State<_VaultBody> {
  late final Stream<List<Product>> _stream = widget.repository.watchProducts();
  late final Stream<List<InboxItem>>? _inboxStream = widget.inboxRepository
      ?.watchPendingReview();
  late final Stream<List<InboxItem>>? _failedInboxStream = widget
      .inboxRepository
      ?.watchFailed();

  late final HomeWidgetSyncService _homeWidgetSync =
      widget.homeWidgetSyncService ?? HomeWidgetSyncService();

  /// [HomeWidgetSummary]'nin ihtiyaç duyduğu yerelleştirilmiş varsayılan
  /// bakım adı — [didChangeDependencies]'te önbelleklenir (initState'te
  /// `AppLocalizations.of(context)` çağırmak GÜVENLİ değildir, ilgili widget
  /// ağaca henüz tam bağlanmamış olabilir).
  String _defaultMaintenanceName = '';

  /// Kasa listesi her değiştiğinde ana ekran widget'ını tazeler — ayrı bir
  /// `watchProducts()` çağrısıyla ([_stream]'i PAYLAŞMAZ): `_stream` yalnız
  /// bir kez dinlenebilen (single-subscription) bir akış da olabilir
  /// ([SampleProductRepository.watchProducts] tam olarak böyle,
  /// `Stream.value(...)`) — aynı akışı ikinci kez dinlemeye çalışmak
  /// mevcut StreamBuilder'ı çökertirdi.
  StreamSubscription<List<Product>>? _widgetSyncSub;

  @override
  void initState() {
    super.initState();
    _widgetSyncSub = widget.repository.watchProducts().listen(
      (products) => _homeWidgetSync.sync(
        products,
        defaultMaintenanceName: _defaultMaintenanceName,
      ),
      onError: (_) {},
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _defaultMaintenanceName = AppLocalizations.of(
      context,
    ).maintenanceDefaultReminderName;
  }

  @override
  void dispose() {
    _widgetSyncSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Product>>(
      stream: _stream,
      builder: (context, snapshot) {
        final products = snapshot.data ?? const <Product>[];
        final inboxStream = _inboxStream;
        if (inboxStream == null) {
          return _VaultContent(
            onAvatarTap: widget.onAvatarTap,
            products: products,
            repository: widget.repository,
            authService: widget.authService,
            uid: widget.uid,
            analytics: widget.analytics,
            inboxItems: const [],
            onInboxItemTap: widget.onInboxItemTap,
            failedInboxItems: const [],
            inboxRepository: widget.inboxRepository,
            guestBannerDismissed: widget.guestBannerDismissed,
            onGuestBannerConnectTap: widget.onGuestBannerConnectTap,
            onGuestBannerDismiss: widget.onGuestBannerDismiss,
            guestConnectBusy: widget.guestConnectBusy,
            onSearchActiveChanged: widget.onSearchActiveChanged,
          );
        }
        return StreamBuilder<List<InboxItem>>(
          stream: inboxStream,
          builder: (context, inboxSnapshot) {
            return StreamBuilder<List<InboxItem>>(
              // inboxStream null değilse (aynı inboxRepository'den geldiği
              // için) bu da null değildir.
              stream: _failedInboxStream!,
              builder: (context, failedSnapshot) {
                return _VaultContent(
                  onAvatarTap: widget.onAvatarTap,
                  products: products,
                  repository: widget.repository,
                  authService: widget.authService,
                  uid: widget.uid,
                  analytics: widget.analytics,
                  inboxItems: inboxSnapshot.data ?? const [],
                  onInboxItemTap: widget.onInboxItemTap,
                  failedInboxItems: failedSnapshot.data ?? const [],
                  inboxRepository: widget.inboxRepository,
                  guestBannerDismissed: widget.guestBannerDismissed,
                  onGuestBannerConnectTap: widget.onGuestBannerConnectTap,
                  onGuestBannerDismiss: widget.onGuestBannerDismiss,
                  guestConnectBusy: widget.guestConnectBusy,
                  onSearchActiveChanged: widget.onSearchActiveChanged,
                );
              },
            );
          },
        );
      },
    );
  }
}

class _VaultContent extends StatefulWidget {
  final VoidCallback? onAvatarTap;
  final List<Product> products;
  final ProductRepository repository;
  final AuthService authService;
  final String? uid;
  final AnalyticsService analytics;
  final List<InboxItem> inboxItems;
  final ValueChanged<InboxItem> onInboxItemTap;

  /// `failed_no_attachment`/`failed_parse` durumundaki okunamayan e-postalar.
  final List<InboxItem> failedInboxItems;

  /// "Temizle" akışı için — yalnız [failedInboxItems] boş değilken kullanılır.
  final InboxRepository? inboxRepository;
  final bool guestBannerDismissed;
  final VoidCallback onGuestBannerConnectTap;
  final VoidCallback onGuestBannerDismiss;
  final bool guestConnectBusy;

  /// Arama/filtre paneli açılıp kapandığında ana ekrana haber verir.
  final ValueChanged<bool>? onSearchActiveChanged;

  const _VaultContent({
    this.onAvatarTap,
    required this.products,
    required this.repository,
    required this.authService,
    this.uid,
    required this.analytics,
    this.inboxItems = const [],
    required this.onInboxItemTap,
    this.failedInboxItems = const [],
    this.inboxRepository,
    required this.guestBannerDismissed,
    required this.onGuestBannerConnectTap,
    required this.onGuestBannerDismiss,
    this.guestConnectBusy = false,
    this.onSearchActiveChanged,
  });

  @override
  State<_VaultContent> createState() => _VaultContentState();
}

class _VaultContentState extends State<_VaultContent> {
  /// Arama/filtre paneli varsayılan KAPALI — yoğun bir kasada her zaman açık
  /// bir arama kutusu üst kısmı gereksiz yer kaplardı. Bir ikonla açılıp
  /// kapanır (bkz. [_SearchToggleButton]).
  bool _searchPanelOpen = false;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String? _categoryFilter;
  VaultWarrantyFilter? _warrantyFilter;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Paneli açar/kapatır. Kapatınca arama metni ve seçili filtreler de
  /// SIFIRLANIR: panel kapalıyken ekranda hiçbir filtre göstergesi
  /// bulunmadığından, kapalı panelin arkasında "gizli" bir filtre aktif
  /// kalması kafa karıştırıcı olurdu. Yeniden açmak her zaman temiz bir
  /// aramayla başlar.
  void _toggleSearchPanel() {
    setState(() {
      _searchPanelOpen = !_searchPanelOpen;
      if (!_searchPanelOpen) {
        _searchController.clear();
        _searchQuery = '';
        _categoryFilter = null;
        _warrantyFilter = null;
      }
    });
    // Ana ekran FAB'ı arama modunda gizlensin (bkz.
    // [_HomeScreenState._onVaultSearchActiveChanged]).
    widget.onSearchActiveChanged?.call(_searchPanelOpen);
  }

  void _onSearchChanged(String value) {
    setState(() => _searchQuery = value);
  }

  void _onCategoryFilterTap(String key) {
    setState(() {
      _categoryFilter = _categoryFilter == key ? null : key;
    });
  }

  void _onWarrantyFilterTap(VaultWarrantyFilter filter) {
    setState(() {
      _warrantyFilter = _warrantyFilter == filter ? null : filter;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = MuhurColors.of(context);
    final l10n = AppLocalizations.of(context);
    final products = widget.products;
    final onAvatarTap = widget.onAvatarTap;
    final repository = widget.repository;
    final authService = widget.authService;
    final uid = widget.uid;
    final analytics = widget.analytics;
    final inboxItems = widget.inboxItems;
    final onInboxItemTap = widget.onInboxItemTap;
    final failedInboxItems = widget.failedInboxItems;
    final inboxRepository = widget.inboxRepository;
    final guestBannerDismissed = widget.guestBannerDismissed;
    final onGuestBannerConnectTap = widget.onGuestBannerConnectTap;
    final onGuestBannerDismiss = widget.onGuestBannerDismiss;
    final guestConnectBusy = widget.guestConnectBusy;

    final hasActiveFilter =
        _searchQuery.trim().isNotEmpty ||
        _categoryFilter != null ||
        _warrantyFilter != null;
    final filteredProducts = hasActiveFilter
        ? products
              .where(
                (p) =>
                    _matchesSearchQuery(p, _searchQuery) &&
                    (_categoryFilter == null ||
                        p.categoryId == _categoryFilter) &&
                    _matchesWarrantyFilter(p, _warrantyFilter),
              )
              .toList()
        : products;

    // NOT (tasarım kararı, saha denetimiyle GÜNCELLENDİ): kasanın genel
    // sağlığını özetleyen üst blok (kahraman kart, misafir şeridi, gelen
    // kutusu şeritleri, yaklaşan garantiler / "hepsi güvende" kartı) arama
    // paneli KAPALIYKEN her zaman görünür — ama panel açıkken tamamen
    // gizlenir. Gerekçe: telefonda bu blok ekranın yarısını kaplıyordu,
    // arama sonuçları katlamanın altında kalıyordu (bkz. gece denetimi).
    // Arama modunda kullanıcı tek bir ürünü arıyor, "büyük resmi" değil;
    // panel kapanınca blok olduğu gibi geri gelir.
    //
    // Hesap yine `products` üzerinden yapılır, `filteredProducts` üzerinden
    // DEĞİL: blok göründüğünde kasanın tamamını özetlemelidir.
    final headerVisible = !_searchPanelOpen;
    final upcoming =
        products
            .where(
              (p) =>
                  p.remainingWarrantyDays >= 0 &&
                  p.remainingWarrantyDays <= upcomingWarrantyThresholdDays,
            )
            .toList()
          ..sort(
            (a, b) =>
                a.remainingWarrantyDays.compareTo(b.remainingWarrantyDays),
          );

    final nearestUpcomingEnd = products
        .where((p) => p.remainingWarrantyDays >= 0)
        .map((p) => p.warrantyEndDate)
        .fold<DateTime?>(
          null,
          (earliest, end) =>
              earliest == null || end.isBefore(earliest) ? end : earliest,
        );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        _TopBar(
          authService: authService,
          onAvatarTap: onAvatarTap,
          // Merkezî Pro kararı — misafir (anonim) kullanıcıda entitlement
          // aktif olsa bile HER ZAMAN false (bkz. PlanService.isPro).
          isPro: PlanService.isPro,
        ),
        // `headerVisible == false` (arama aktif) durumunda bile bu boşluk
        // KOŞULSUZ kalmalı — aksi halde hemen altındaki arama başlığı satırı
        // (avatar/kapat düğmesi) TopBar'ın avatarına yapışık render olur
        // (saha bulgusu: "dip dibe duruyorlar, birbirlerine değiyorlar").
        const SizedBox(height: 16),
        if (headerVisible) ...[
          VaultHeroCard(
            products: products,
            onBadgeTap: () async {
              final purchased = await showProScreen(
                context,
                uid: uid,
                trigger: 'hero',
                authService: widget.authService,
                repository: widget.repository,
              );
              // Rozet + kart ("n/2 ürün") satın alma sonrası anında güncellensin
              // diye — `PlanService.isPro` girdilerinin değişimi kendiliğinden yeniden çizim
              // tetiklemez (bkz. `plan_service.dart`).
              if (purchased && mounted) setState(() {});
            },
          ),
          const SizedBox(height: 16),
          GuestBanner(
            authService: authService,
            dismissed: guestBannerDismissed,
            onConnectTap: onGuestBannerConnectTap,
            onDismiss: onGuestBannerDismiss,
            busy: guestConnectBusy,
          ),
          if (inboxItems.isNotEmpty) ...[
            _InboxStrip(
              count: inboxItems.length,
              colors: colors,
              onTap: () => onInboxItemTap(inboxItems.first),
            ),
            const SizedBox(height: 8),
          ],
          if (failedInboxItems.isNotEmpty) ...[
            _FailedInboxStrip(
              count: failedInboxItems.length,
              colors: colors,
              onTap: () => showFailedInboxDialog(
                context,
                failedInboxItems,
                inboxRepository!,
              ),
            ),
            const SizedBox(height: 20),
          ] else if (inboxItems.isNotEmpty)
            const SizedBox(height: 12),
          if (products.isNotEmpty) ...[
            if (upcoming.isNotEmpty) ...[
              _WarningBanner(count: upcoming.length, colors: colors),
              const SizedBox(height: 20),
              _SectionLabel(text: l10n.upcomingWarrantiesLabel, colors: colors),
              const SizedBox(height: 10),
              // Sabit yükseklik yerine SingleChildScrollView + Row: kartların
              // yüksekliği içeriğe göre belirlenir, büyük textScaler'da taşmaz.
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < upcoming.length; i++) ...[
                      if (i > 0) const SizedBox(width: 10),
                      _WarrantyRingCard(
                        product: upcoming[i],
                        colors: colors,
                        repository: repository,
                        uid: uid,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ] else ...[
              _TrustCard(colors: colors, nearestEnd: nearestUpcomingEnd),
              const SizedBox(height: 20),
            ],
          ],
        ],
        Row(
          children: [
            Expanded(
              child: _SectionLabel(
                text: l10n.allProductsLabelBase,
                badgeCount: filteredProducts.length,
                colors: colors,
              ),
            ),
            _SearchToggleButton(
              isOpen: _searchPanelOpen,
              colors: colors,
              tooltip: l10n.vaultSearchTooltip,
              closeTooltip: l10n.closeAction,
              onTap: _toggleSearchPanel,
            ),
          ],
        ),
        if (_searchPanelOpen) ...[
          const SizedBox(height: 10),
          _VaultSearchField(
            colors: colors,
            controller: _searchController,
            placeholder: l10n.vaultSearchPlaceholder,
            onChanged: _onSearchChanged,
          ),
          const SizedBox(height: 12),
          // Kategori satırının başlığı: alttaki "GARANTİ DURUMU" satırının
          // başlığı vardı ama bunun yoktu — iki satır da "Tümü" çipiyle
          // başladığı için ekranda üst üste iki aynı çip görünüyor, hangisinin
          // neyi filtrelediği anlaşılmıyordu (saha denetimi bulgusu).
          _SectionLabel(text: l10n.vaultCategoryLabel, colors: colors),
          const SizedBox(height: 8),
          _FilterChipRow(
            colors: colors,
            children: [
              _FilterChip(
                key: const Key('vaultCategoryFilter_all'),
                label: l10n.vaultFilterAllChip,
                selected: _categoryFilter == null,
                colors: colors,
                onTap: () => setState(() => _categoryFilter = null),
              ),
              for (final category in defaultCategories)
                _FilterChip(
                  key: Key('vaultCategoryFilter_${category.key}'),
                  label: category.nameForLanguage(
                    Localizations.localeOf(context).languageCode,
                  ),
                  icon: categoryIcon(category.key),
                  selected: _categoryFilter == category.key,
                  colors: colors,
                  onTap: () => _onCategoryFilterTap(category.key),
                ),
            ],
          ),
          const SizedBox(height: 10),
          _SectionLabel(text: l10n.vaultWarrantyStatusLabel, colors: colors),
          const SizedBox(height: 8),
          _FilterChipRow(
            colors: colors,
            children: [
              _FilterChip(
                key: const Key('vaultWarrantyFilter_all'),
                label: l10n.vaultFilterAllChip,
                selected: _warrantyFilter == null,
                colors: colors,
                onTap: () => setState(() => _warrantyFilter = null),
              ),
              _FilterChip(
                key: const Key('vaultWarrantyFilter_upcoming'),
                label: l10n.vaultWarrantyStatusUpcoming,
                selected: _warrantyFilter == VaultWarrantyFilter.upcoming,
                colors: colors,
                bucket: DayBucket.amber,
                onTap: () => _onWarrantyFilterTap(VaultWarrantyFilter.upcoming),
              ),
              _FilterChip(
                key: const Key('vaultWarrantyFilter_expired'),
                label: l10n.vaultWarrantyStatusExpired,
                selected: _warrantyFilter == VaultWarrantyFilter.expired,
                colors: colors,
                bucket: DayBucket.red,
                onTap: () => _onWarrantyFilterTap(VaultWarrantyFilter.expired),
              ),
              _FilterChip(
                key: const Key('vaultWarrantyFilter_active'),
                label: l10n.vaultWarrantyStatusActive,
                selected: _warrantyFilter == VaultWarrantyFilter.active,
                colors: colors,
                bucket: DayBucket.green,
                onTap: () => _onWarrantyFilterTap(VaultWarrantyFilter.active),
              ),
            ],
          ),
        ],
        const SizedBox(height: 10),
        if (products.isEmpty)
          _EmptyState(colors: colors, l10n: l10n)
        else if (filteredProducts.isEmpty)
          _EmptySearchState(colors: colors, l10n: l10n)
        else
          for (var i = 0; i < filteredProducts.length; i++) ...[
            if (i < staggeredListEntranceLimit)
              _StaggeredListItem(
                index: i,
                child: _ProductRow(
                  product: filteredProducts[i],
                  colors: colors,
                  repository: repository,
                  uid: uid,
                  analytics: analytics,
                ),
              )
            else
              _ProductRow(
                product: filteredProducts[i],
                colors: colors,
                repository: repository,
                uid: uid,
                analytics: analytics,
              ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  final MuhurColors colors;
  final AppLocalizations l10n;

  const _EmptyState({required this.colors, required this.l10n});

  @override
  Widget build(BuildContext context) {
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
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
              child: Column(
                children: [
                  // Boş kasa illüstrasyonu: logodaki mühür geometrisini (10
                  // tırtık) tekrarlayan ama İÇİ BOŞ bir halka, ortasında "+"
                  // — "aşağıdaki + düğmesine bas" davetiyle görsel olarak
                  // örtüşür. Eskiden burada %7 opaklıkta dev bir mühür
                  // filigranı + genel bir kutu ikonu vardı; illüstrasyon da
                  // mühür formunda olduğu için ikisi üst üste binince iç içe
                  // iki mühür çıkıyordu — filigran KALDIRILDI, tek net görsel kaldı.
                  //
                  // `SvgTheme(currentColor:)` kullanılıyor, `colorFilter`
                  // DEĞİL: filtre tüm çizimi tek renge indirger ve sağ üstteki
                  // amber parıltıyı da öldürürdü. Bu yolla gövde temaya uyar,
                  // amber vurgu korunur.
                  SvgPicture.asset(
                    key: const Key('emptyVaultIllustration'),
                    'assets/brand/empty_vault.svg',
                    width: 180,
                    theme: SvgTheme(currentColor: colors.sectionLabel),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.emptyVaultTitle,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.emptyVaultSubtitle,
                    style: TextStyle(
                      color: colors.sectionLabel,
                      fontSize: 12.5,
                    ),
                    textAlign: TextAlign.center,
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

/// "Sonuç bulunamadı" durumu — [_EmptyState] ile AYNI kart/gradient deseni,
/// ama farklı ikon/metin: kasa tamamen boş DEĞİL, yalnız arama/filtre hiçbir
/// ürünle eşleşmiyor. İkisi karıştırılmasın diye ayrı bir widget (aynı
/// metinlere sahip tek bir parametrik widget yerine — anlam farkı nettir).
class _EmptySearchState extends StatelessWidget {
  final MuhurColors colors;
  final AppLocalizations l10n;

  const _EmptySearchState({required this.colors, required this.l10n});

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('vaultSearchEmptyState'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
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
          Icon(Icons.search_off_rounded, size: 34, color: colors.sectionLabel),
          const SizedBox(height: 10),
          Text(
            l10n.vaultSearchEmptyTitle,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            l10n.vaultSearchEmptySubtitle,
            style: TextStyle(color: colors.sectionLabel, fontSize: 12.5),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

/// Kasa listesinin arama/filtre panelini açıp kapatan ikon düğmesi — panel
/// kapalıyken büyüteç, açıkken kapatma ikonu gösterir (durumu görsel olarak
/// yansıtır).
class _SearchToggleButton extends StatelessWidget {
  final bool isOpen;
  final MuhurColors colors;
  final String tooltip;
  final String closeTooltip;
  final VoidCallback onTap;

  const _SearchToggleButton({
    required this.isOpen,
    required this.colors,
    required this.tooltip,
    required this.closeTooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: const Key('vaultSearchToggle'),
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Tooltip(
        message: isOpen ? closeTooltip : tooltip,
        child: Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isOpen ? AppPalette.primary : colors.iconBoxBg,
            shape: BoxShape.circle,
          ),
          child: Icon(
            isOpen ? Icons.close_rounded : Icons.search_rounded,
            size: 17,
            color: isOpen ? Colors.white : AppPalette.primary,
          ),
        ),
      ),
    );
  }
}

/// Kasa arama kutusu — mevcut kart/degrade dilini kullanır, ham
/// [Material] `SearchBar` yerine tema token'larıyla tutarlı özel bir kutu.
class _VaultSearchField extends StatelessWidget {
  final MuhurColors colors;
  final TextEditingController controller;
  final String placeholder;
  final ValueChanged<String> onChanged;

  const _VaultSearchField({
    required this.colors,
    required this.controller,
    required this.placeholder,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors.cardGradient,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.cardBorder),
      ),
      child: TextField(
        key: const Key('vaultSearchField'),
        controller: controller,
        autofocus: true,
        onChanged: onChanged,
        style: const TextStyle(fontSize: 13),
        decoration: InputDecoration(
          isDense: true,
          hintText: placeholder,
          hintStyle: TextStyle(color: colors.sectionLabel, fontSize: 13),
          prefixIcon: Icon(
            Icons.search_rounded,
            size: 18,
            color: colors.sectionLabel,
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 4,
            vertical: 12,
          ),
        ),
      ),
    );
  }
}

/// Filtre çip grubu için yatay kaydırmalı satır — kategori listesi 11 öğeye
/// çıktığında (bkz. [defaultCategories]) bir [Wrap] dikeyde çok yer
/// kaplardı; mevcut "yaklaşan garantiler" şeridiyle aynı yatay kaydırma
/// deseni burada da kullanılıyor.
class _FilterChipRow extends StatefulWidget {
  final MuhurColors colors;
  final List<Widget> children;

  const _FilterChipRow({required this.colors, required this.children});

  @override
  State<_FilterChipRow> createState() => _FilterChipRowState();
}

class _FilterChipRowState extends State<_FilterChipRow> {
  /// Kaydırma ipucu (sağ kenardaki solma) yalnız gerçekten kaydırılacak
  /// içerik varken çizilir — ilk kare çizilmeden `maxScrollExtent` bilinmez,
  /// bu yüzden ilk kareden sonra bir kez daha kurulur.
  final ScrollController _controller = ScrollController();
  bool _hasMoreRight = false;

  static const double _fadeWidth = 28;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_syncFade);
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncFade());
  }

  @override
  void dispose() {
    _controller.removeListener(_syncFade);
    _controller.dispose();
    super.dispose();
  }

  void _syncFade() {
    if (!mounted || !_controller.hasClients) return;
    final hasMore = _controller.position.extentAfter > 1;
    if (hasMore != _hasMoreRight) setState(() => _hasMoreRight = hasMore);
  }

  @override
  Widget build(BuildContext context) {
    final row = SingleChildScrollView(
      controller: _controller,
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < widget.children.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            widget.children[i],
          ],
        ],
      ),
    );
    if (!_hasMoreRight) return row;
    // Sağdaki çip eskiden kelimenin ortasından kesiliyordu ve satırın
    // kaydırılabildiğine dair hiçbir işaret yoktu (saha denetimi bulgusu).
    // Zemin rengine bağlı bir gradyan yerine içeriğin kendisini saydamlaştıran
    // maske kullanılır — hem aydınlık hem karanlık temada aynı şekilde çalışır.
    return ShaderMask(
      key: const Key('vaultFilterScrollHint'),
      shaderCallback: (bounds) => LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: const [Colors.white, Colors.white, Colors.transparent],
        stops: [
          0,
          bounds.width <= _fadeWidth
              ? 0
              : (1 - _fadeWidth / bounds.width).clamp(0.0, 1.0),
          1,
        ],
      ).createShader(bounds),
      blendMode: BlendMode.dstIn,
      child: row,
    );
  }
}

/// Tek bir filtre çipi — [bucket] verilmezse nötr (kategori filtresi gibi)
/// tona sahiptir; verilirse (garanti durumu filtresi) seçiliyken
/// [DayBucket] renk kovasına göre boyanır — ürün satırındaki gün çipiyle
/// AYNI anlamsal renk dilini kullanır (bkz. `_ProductRow`).
class _FilterChip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final MuhurColors colors;
  final DayBucket? bucket;
  final VoidCallback onTap;

  const _FilterChip({
    super.key,
    required this.label,
    this.icon,
    required this.selected,
    required this.colors,
    this.bucket,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bucket = this.bucket;
    final Color bg;
    final Color fg;
    if (!selected) {
      bg = colors.iconBoxBg;
      fg = colors.sectionLabel;
    } else if (bucket != null) {
      bg = colors.chipBg(bucket);
      fg = colors.chipText(bucket);
    } else {
      bg = AppPalette.primary;
      fg = Colors.white;
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: selected ? bg : colors.cardBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: fg),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  final AuthService authService;
  final VoidCallback? onAvatarTap;

  /// Pro aktifken başlığın yanında [ProBadge] gösterilir; değilken hiç
  /// render edilmez.
  final bool isPro;

  const _TopBar({
    required this.authService,
    this.onAvatarTap,
    required this.isPro,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // Marka: K1 "Mum Mühür" — koyu temada krem varyant (petrol mühür
        // koyu zeminde kayboluyordu), açık temada petrol varyant.
        SvgPicture.asset(
          key: const Key('brandSeal'),
          Theme.of(context).brightness == Brightness.dark
              ? 'assets/brand/seal_cream.svg'
              : 'assets/brand/seal_petrol.svg',
          width: 30,
          height: 30,
          semanticsLabel: 'Mühür logosu',
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: Text(
                  AppLocalizations.of(context).appName,
                  style: TextStyle(
                    color: MuhurColors.of(context).brandInk,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    height: 1.0,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (isPro) ...[const SizedBox(width: 8), const ProBadge()],
            ],
          ),
        ),
        const SizedBox(width: 12),
        _Avatar(authService: authService, onTap: onAvatarTap),
      ],
    );
  }
}

class _Avatar extends StatelessWidget {
  final AuthService authService;
  final VoidCallback? onTap;

  const _Avatar({required this.authService, this.onTap});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthUserInfo?>(
      stream: authService.authStateChanges(),
      initialData: authService.currentUser,
      builder: (context, snapshot) {
        final user = snapshot.data;
        final hasInitial = avatarHasInitialFor(user);
        return Tooltip(
          message: AppLocalizations.of(context).navProfile,
          child: InkWell(
            key: const Key('topBarAvatar'),
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Semantics(
              button: true,
              label: AppLocalizations.of(context).navProfile,
              child: SizedBox(
                width: 32,
                height: 32,
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    color: AppPalette.primary,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    // Misafirde (ad/e-posta yokken) baş harf "?" olurdu ve koyu
                    // daire içindeki soru işareti saha denetiminde "yardım
                    // düğmesi" sanıldı — oysa buton Profil'e götürür. Artık
                    // misafirde net bir kişi silueti çizilir.
                    child: hasInitial
                        // Baş harf her zaman aynı boyutta kalsın — büyük
                        // textScaler'da halkayı taşırmasın.
                        ? MediaQuery.withNoTextScaling(
                            child: Text(
                              avatarInitialFor(user),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                              maxLines: 1,
                            ),
                          )
                        : const Icon(
                            key: Key('topBarAvatarGuestIcon'),
                            Icons.person_rounded,
                            size: 19,
                            color: Colors.white,
                          ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// "{n} e-posta faturası onay bekliyor" şeridi — dokununca ilk bekleyen
/// öğenin AI Onay ekranı açılır (bkz. [_HomeScreenState._openInboxItem]).
class _InboxStrip extends StatelessWidget {
  final int count;
  final MuhurColors colors;
  final VoidCallback onTap;

  const _InboxStrip({
    required this.count,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: colors.iconBoxBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colors.cardBorder),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.mark_email_unread_outlined,
              size: 16,
              color: AppPalette.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                AppLocalizations.of(context).inboxPendingCount(count),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: colors.sectionLabel,
                ),
              ),
            ),
            Icon(Icons.chevron_right, size: 18, color: colors.sectionLabel),
          ],
        ),
      ),
    );
  }
}

/// "{n} e-posta okunamadı" bilgi şeridi — `failed_no_attachment`/
/// `failed_parse` durumundaki kayıtlar için. [_InboxStrip]'in aksine nötr
/// gri: bir uyarı değil, temizlenebilir bir bilgi notu. Dokununca
/// [showFailedInboxDialog] açılır.
class _FailedInboxStrip extends StatelessWidget {
  final int count;
  final MuhurColors colors;
  final VoidCallback onTap;

  const _FailedInboxStrip({
    required this.count,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colors.cardBorder),
        ),
        child: Row(
          children: [
            Icon(Icons.info_outline, size: 16, color: colors.sectionLabel),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                AppLocalizations.of(context).failedInboxCount(count),
                style: TextStyle(fontSize: 12, color: colors.sectionLabel),
              ),
            ),
            Icon(Icons.chevron_right, size: 18, color: colors.sectionLabel),
          ],
        ),
      ),
    );
  }
}

/// "Okunamayan e-postalar" listesini gösterir — her satırda tarih + neden.
/// "Temizle"ye dokununca [InboxRepository.deleteAll] tüm görünen kayıtları
/// siler. `pending_review` şeridinin akışına hiç dokunmaz.
Future<void> showFailedInboxDialog(
  BuildContext context,
  List<InboxItem> items,
  InboxRepository repository,
) async {
  final l10n = AppLocalizations.of(context);
  final ids = items.map((item) => item.id).toList();

  final cleared = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(l10n.failedInboxDialogTitle),
      content: SizedBox(
        width: double.maxFinite,
        child: ListView.separated(
          shrinkWrap: true,
          itemCount: items.length,
          separatorBuilder: (_, _) => const Divider(height: 18),
          itemBuilder: (_, index) {
            final item = items[index];
            final reason = item.status == InboxItemStatus.failedNoAttachment
                ? l10n.inboxFailedReasonNoAttachment
                : l10n.inboxFailedReasonParseFailed;
            final receivedAt = item.receivedAt;
            final dateText = receivedAt == null
                ? '—'
                : DateFormat('dd.MM.yyyy').format(receivedAt);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  dateText,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 2),
                Text(reason),
              ],
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(l10n.closeAction),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(l10n.clearAction),
        ),
      ],
    ),
  );

  if (cleared != true) return;
  await repository.deleteAll(ids);
  if (!context.mounted) return;
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(l10n.failedInboxCleared)));
}

class _WarningBanner extends StatelessWidget {
  final int count;
  final MuhurColors colors;

  const _WarningBanner({required this.count, required this.colors});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.warningBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.warningBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('⚠', style: TextStyle(color: colors.warningText, fontSize: 13)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              AppLocalizations.of(
                context,
              ).warrantyEndingSoon(count, upcomingWarrantyThresholdDays),
              style: TextStyle(
                color: colors.warningText,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Yaklaşan garantiler" bölümü boşken (ürün var ama hiçbiri 30 gün içinde
/// bitmiyor) gösterilen tek satır güven kartı — bölümü tamamen gizlemek
/// yerine kasanın sağlıklı olduğunu olumlu biçimde bildirir.
class _TrustCard extends StatelessWidget {
  final MuhurColors colors;
  final DateTime? nearestEnd;

  const _TrustCard({required this.colors, required this.nearestEnd});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final nearestEnd = this.nearestEnd;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors.cardGradient,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.ringGreen.withValues(alpha: 0.4)),
        boxShadow: colors.cardShadow,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '✓',
            style: TextStyle(
              color: colors.chipText(DayBucket.green),
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.vaultAllSafeTitle,
                  style: TextStyle(
                    color: colors.chipText(DayBucket.green),
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (nearestEnd != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    l10n.vaultAllSafeSubtitle(
                      DateFormat('dd.MM.yyyy').format(nearestEnd),
                    ),
                    style: TextStyle(
                      color: colors.chipText(DayBucket.green),
                      fontSize: 11,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  final MuhurColors colors;

  /// Verilirse başlığın yanına küçük bir sayı rozeti eklenir (ör.
  /// "TÜM ÜRÜNLER [2]") — `null` ise rozet gösterilmez.
  final int? badgeCount;

  const _SectionLabel({
    required this.text,
    required this.colors,
    this.badgeCount,
  });

  @override
  Widget build(BuildContext context) {
    final label = Text(
      text,
      style: TextStyle(
        color: colors.sectionLabel,
        fontSize: 11,
        fontWeight: FontWeight.bold,
        letterSpacing: 0.8,
      ),
    );
    final badgeCount = this.badgeCount;
    if (badgeCount == null) return label;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        label,
        const SizedBox(width: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          decoration: BoxDecoration(
            color: colors.iconBoxBg,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            '$badgeCount',
            style: TextStyle(
              color: colors.sectionLabel,
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class _WarrantyRingCard extends StatelessWidget {
  final Product product;
  final MuhurColors colors;
  final ProductRepository repository;
  final String? uid;

  const _WarrantyRingCard({
    required this.product,
    required this.colors,
    required this.repository,
    this.uid,
  });

  @override
  Widget build(BuildContext context) {
    final remaining = product.remainingWarrantyDays;
    final totalDays = product.warrantyEndDate
        .difference(product.purchaseDate)
        .inDays;
    final ringColor = remaining < ringDangerThresholdDays
        ? colors.ringRed
        : colors.ringAmber;

    return InkWell(
      key: Key('warrantyRingCard_${product.id}'),
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ProductDetailScreen(
              product: product,
              repository: repository,
              uid: uid,
            ),
          ),
        );
      },
      child: Container(
        width: 128,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            WarrantyRing(
              remainingDays: remaining,
              totalWarrantyDays: totalDays,
              ringColor: ringColor,
              trackColor: colors.cardBorder,
            ),
            const SizedBox(height: 8),
            Text(
              product.name,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              '${displayStoreName(product.store)} · ${product.purchaseDate.year}',
              style: TextStyle(fontSize: 10.5, color: colors.sectionLabel),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _ProductRow extends StatelessWidget {
  final Product product;
  final MuhurColors colors;
  final ProductRepository repository;
  final String? uid;
  final AnalyticsService analytics;

  const _ProductRow({
    required this.product,
    required this.colors,
    required this.repository,
    this.uid,
    required this.analytics,
  });

  @override
  Widget build(BuildContext context) {
    final remaining = product.remainingWarrantyDays;
    final bucket = dayBucketFor(remaining);
    final priceText = formatProductAmount(
      product.amountValue,
      product.amountCurrency,
    );

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ProductDetailScreen(
              product: product,
              repository: repository,
              uid: uid,
            ),
          ),
        );
      },
      // Detay ekranına girmeden hızlı silme (saha isteği, 2026-08-21):
      // basılı tutunca panel açılır, "Sil" seçilirse detay ekranındakiyle
      // AYNI onay dialog'u ([_confirmAndDelete]) devreye girer — bu satırda
      // ekstra bir "hızlı yol, onaysız sil" YOK.
      onLongPress: () => _onLongPress(context),
      child: Container(
        padding: const EdgeInsets.all(10),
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
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: colors.categoryGradient(product.categoryId),
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                categoryIcon(product.categoryId),
                size: 18,
                color: colors.categoryFg(product.categoryId),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    product.name,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text.rich(
                    TextSpan(
                      text: '${displayStoreName(product.store)} · ',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: colors.sectionLabel,
                      ),
                      children: [
                        TextSpan(
                          text: priceText,
                          style: const TextStyle(
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: colors.chipBg(bucket),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                AppLocalizations.of(context).daysRemainingChip(remaining),
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: colors.chipText(bucket),
                ),
                maxLines: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Basılı tutma anındaki hafif titreşim + hızlı eylem paneli. Panel yalnız
  /// "Sil"e mi basıldığını döner ([bool]); GERÇEK silme burada değil,
  /// [_confirmAndDelete]'te (onay dialog'undan SONRA) tetiklenir.
  Future<void> _onLongPress(BuildContext context) async {
    HapticFeedback.mediumImpact();
    final wantsDelete = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          _ProductQuickActionsSheet(productName: product.name, colors: colors),
    );
    if (wantsDelete != true) return;
    if (!context.mounted) return;
    await _confirmAndDelete(context);
  }

  /// Ürün detay ekranındaki ([ProductDetailScreen._confirmDelete]) ile AYNI
  /// onay dialog'u + hata deseni — kod tekrarı bilinçli: iki yer aynı
  /// l10n anahtarlarını (`deleteProductTitle`/`deleteProductBody`/`delete`/
  /// `deleteFailed`) kullanır, ayrı bir paylaşılan widget'a çıkarmak bu
  /// küçük özellik için gereksiz katman eklerdi.
  Future<void> _confirmAndDelete(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final danger = Theme.of(context).colorScheme.error;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteProductTitle),
        content: Text(l10n.deleteProductBody(product.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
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

    try {
      await repository.deleteProduct(product.id);
      unawaited(analytics.productDeleted());
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.deleteFailed('$e'))));
    }
  }
}

/// Ürün satırına basılı tutunca açılan hızlı eylem paneli — kapsam minimal:
/// tek seçenek (Sil). `Navigator.pop(true)` yalnız "kullanıcı Sil'e bastı"
/// bilgisini döner, GERÇEK silme çağıranda ([_ProductRow._onLongPress] →
/// [_ProductRow._confirmAndDelete]) onay dialog'undan sonra olur.
class _ProductQuickActionsSheet extends StatelessWidget {
  final String productName;
  final MuhurColors colors;

  const _ProductQuickActionsSheet({
    required this.productName,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: colors.cardBorder),
        ),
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
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                productName,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 4),
            InkWell(
              key: const Key('productQuickDeleteAction'),
              onTap: () => Navigator.of(context).pop(true),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Icon(Icons.delete_outline, color: colors.ringRed),
                    const SizedBox(width: 14),
                    Text(
                      l10n.delete,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: colors.ringRed,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NavButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = selected
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurface.withValues(alpha: 0.6);
    return InkWell(
      onTap: onTap,
      customBorder: const StadiumBorder(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 2),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: theme.textTheme.labelSmall?.copyWith(color: color),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kasa'nın ekle butonu — amber degrade (üstte açık, altta koyu), üst iç
/// parlaklık ve renkli gölge ile. Standart [FloatingActionButton] yalnız düz
/// zemin renginin desteklediği için gölgeyi kendisi çizmez — dış [Container]
/// glow'u, iç dairesel gradyan da üstte açık/altta koyu geçişi sağlar.
class _SealFab extends StatelessWidget {
  final VoidCallback onPressed;

  const _SealFab({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final iconColor = isDark ? AppPalette.inkDark : AppPalette.ink;

    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: AppPalette.accent.withValues(alpha: isDark ? 0.5 : 0.38),
            blurRadius: 18,
            spreadRadius: 1,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        shape: const CircleBorder(),
        color: Colors.transparent,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: ClipOval(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFFAC878), AppPalette.accent],
                ),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Üst iç parlaklık.
                  Positioned(
                    top: 6,
                    child: Container(
                      width: 26,
                      height: 10,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(6),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white.withValues(alpha: 0.4),
                            Colors.white.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Icon(Icons.add, color: iconColor),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Liste satırını [index] * 40ms gecikmeyle fade + 8px yukarı kayma ile
/// açığa çıkarır — yalnız ilk [staggeredListEntranceLimit] satırda kullanılır
/// (bkz. çağıran taraf). `disableAnimations` açıkken gecikme/animasyon hiç
/// çalışmaz, satır anında son karesinde belirir.
class _StaggeredListItem extends StatefulWidget {
  final int index;
  final Widget child;

  const _StaggeredListItem({required this.index, required this.child});

  @override
  State<_StaggeredListItem> createState() => _StaggeredListItemState();
}

class _StaggeredListItemState extends State<_StaggeredListItem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );
  late final Animation<double> _fade = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOut,
  );
  bool _scheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_scheduled) return;
    _scheduled = true;
    if (MediaQuery.of(context).disableAnimations) {
      _controller.value = 1;
      return;
    }
    Future.delayed(Duration(milliseconds: 40 * widget.index), () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _fade,
      builder: (context, child) => Opacity(
        opacity: _fade.value,
        child: Transform.translate(
          offset: Offset(0, (1 - _fade.value) * 8),
          child: child,
        ),
      ),
      child: widget.child,
    );
  }
}
