import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../data/maintenance_catalog.dart';
import '../data/product_repository.dart';
import '../l10n/generated/app_localizations.dart';
import '../models/category.dart';
import '../models/parsed_receipt.dart';
import '../models/product.dart';
import '../services/analytics_service.dart';
import '../services/feedback_service.dart';
import '../services/notification_service.dart';
import '../services/pdf_thumbnail.dart';
import '../services/receipt_document_service.dart';
import '../services/review_service.dart';
import '../services/warranty_defaults_service.dart';
import '../theme/app_theme.dart';
import '../utils/amount_input_formatter.dart';
import '../utils/category_icon.dart';
import '../widgets/seal_stamp_overlay.dart';
import 'feedback_screen.dart';

/// FAB'dan açılan "Ürün Ekle" ekranı. Kendi [Scaffold]'u vardır — push
/// edilen ekranlarda Material atası eksikse tema/stil gelmez.
///
/// [aiResult] verildiğinde ekran "AI Onay" moduna geçer: alanlar AI
/// sonucuyla önceden doldurulur, düşük confidence'lı alanlar amber kenarlıkla
/// vurgulanır ve üstte belge önizlemesi + "Fatura okundu — {model}" şeridi
/// gösterilir.
class AddProductScreen extends StatefulWidget {
  final ProductRepository repository;
  final ParsedReceipt? aiResult;
  final String? receiptStoragePath;
  final String? receiptMimeType;

  /// Yerelde zaten var olan ham belge baytları (görsel JPEG/PNG ya da PDF) —
  /// kamera/galeri/PDF seçim ve paylaşım akışlarından gelir. `null` ise ve
  /// [documentService] + [receiptStoragePath] verilmişse (e-posta gelen
  /// kutusu akışı) önizleme kartı Storage'dan indirir.
  final Uint8List? documentBytes;

  /// Belge önizlemesinin (PDF ilk sayfa render + e-posta gelen kutusu
  /// akışında Storage indirme) kullandığı servis. `null` ise (varsayılan)
  /// önizleme kartı yalnız [documentBytes] varsa gösterir, hiçbir ağ çağrısı
  /// yapmaz. Testler için enjekte edilebilir.
  final ReceiptDocumentService? documentService;

  /// PDF ilk sayfasını görsele çeviren servis. Testler için enjekte
  /// edilebilir; verilmezse gerçek pdfx tabanlı
  /// [PdfxFirstPageRenderer.instance] kullanılır.
  final PdfFirstPageRenderer? pdfRenderer;

  /// `true` ise: sunucu ek/bağlantıdan belge bulamamış, [aiResult] yalnız
  /// e-posta gövde metninden çıkarılmıştır — [receiptStoragePath] `null`'dur,
  /// belge önizlemesi yerine bilgi şeridi gösterilir (bkz. `DURUM.md` /
  /// e-posta akıllı işleme).
  final bool documentMissing;

  /// `true` ise (toplu tarama art arda onay akışında) kaydet butonunun
  /// üstünde bir "Atla" bağlantısı gösterilir — bu belge kaydedilmeden
  /// geçilir. [onSkip] varsa (Storage'daki dosyayı silmek gibi) çağrılır,
  /// sonra ekran `pop(false)` ile kapanır.
  final bool showSkipButton;

  /// "Atla" seçildiğinde çağrılır — çağıran taraf yüklenen belgeyi Storage'dan
  /// siler. `null` ise atlama yalnız ekranı kapatır.
  final VoidCallback? onSkip;

  /// Mevcut kullanıcının uid'i — ürün kaydedildikten sonra bildirim izni
  /// akışını tetiklemek için kullanılır. `null` ise (oturum yoksa) akış
  /// atlanır.
  final String? uid;

  /// Testler için enjekte edilebilir; verilmezse gerçek Firebase Messaging
  /// üzerinden çalışan uygulama tembel oluşturulur.
  final NotificationService? notificationService;

  /// Testler için enjekte edilebilir; verilmezse gerçek Firebase Analytics
  /// üzerinden çalışan uygulama tembel oluşturulur.
  final AnalyticsService? analyticsService;

  const AddProductScreen({
    super.key,
    required this.repository,
    this.aiResult,
    this.receiptStoragePath,
    this.receiptMimeType,
    this.documentBytes,
    this.documentService,
    this.pdfRenderer,
    this.documentMissing = false,
    this.showSkipButton = false,
    this.onSkip,
    this.uid,
    this.notificationService,
    this.analyticsService,
  });

  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _storeController = TextEditingController();
  final _amountController = TextEditingController();
  final _warrantyController = TextEditingController();
  final _brandController = TextEditingController();
  final _modelController = TextEditingController();
  final _serialController = TextEditingController();

  String _categoryId = defaultCategories.first.key;
  DateTime _purchaseDate = DateTime.now();
  bool _detailsExpanded = false;
  bool _saving = false;

  /// Garanti süresi alanı marka+kategori tablosundan dolduysa buradaki kayıt
  /// set edilir — alan altında bilgi notu göstermek için kullanılır. Belgeden
  /// (AI) okunan bir süre varsa bu hiç set edilmez (belge her zaman öncelikli).
  WarrantyDefaultEntry? _warrantyTableMatch;

  /// Bakım kataloğundan bu ürüne (kategori + ad) uyan şablon önerileri —
  /// kategori seçilince ve ad her değiştiğinde yeniden hesaplanır. Boş
  /// değilse form içinde "Bakım hatırlatıcısı kuralım mı?" kartı görünür.
  List<MaintenanceTemplate> _maintenanceSuggestions = const [];

  /// Kullanıcının öneri kartında SEÇTİĞİ şablonların id'leri — yalnız
  /// seçilenler kayıt sırasında ürüne adlandırılmış hatırlatıcı olarak
  /// eklenir (öneri asla kendiliğinden eklenmez).
  final Set<String> _selectedMaintenanceTemplateIds = {};

  /// Seçilen şablonlar için kullanıcının değiştirdiği aralık (ay) — şablon
  /// id'sinden aya. Kullanıcı hiç dokunmazsa map'te kayıt olmaz ve şablonun
  /// varsayılan [MaintenanceTemplate.intervalMonths]'ı kullanılır.
  final Map<String, int> _maintenanceTemplateIntervals = {};

  late final NotificationService _notificationService =
      widget.notificationService ?? NotificationService();

  late final AnalyticsService _analytics =
      widget.analyticsService ?? AnalyticsService();

  bool get _nameLowConfidence =>
      (widget.aiResult?.confidence.productName ?? 1) < 0.7;
  bool get _storeLowConfidence =>
      (widget.aiResult?.confidence.store ?? 1) < 0.7;
  bool get _dateLowConfidence =>
      (widget.aiResult?.confidence.purchaseDate ?? 1) < 0.7;
  bool get _amountLowConfidence =>
      (widget.aiResult?.confidence.totalAmount ?? 1) < 0.7;

  @override
  void initState() {
    super.initState();
    final aiResult = widget.aiResult;

    if (aiResult != null) {
      if (defaultCategories.any((c) => c.key == aiResult.category)) {
        _categoryId = aiResult.category;
      }
      _nameController.text = aiResult.product.name ?? '';
      _storeController.text = aiResult.store ?? '';
      if (aiResult.totalAmount != null) {
        _amountController.text = formatAmountForField(aiResult.totalAmount!);
      }
      if (aiResult.purchaseDate != null) {
        _purchaseDate = aiResult.purchaseDate!;
      }
      _brandController.text = aiResult.product.brand ?? '';
      _modelController.text = aiResult.product.model ?? '';
      _serialController.text = aiResult.product.serialNumber ?? '';
      _detailsExpanded =
          _brandController.text.isNotEmpty ||
          _modelController.text.isNotEmpty ||
          _serialController.text.isNotEmpty;
    }

    // Garanti süresi önceliği: (1) belgeden okunan warranty_months varsa o
    // kullanılır ve marka/kategori değişse de değişmez — (2)/(3) devreye
    // girmez. Yoksa marka+kategori tablosu, o da yoksa kategori varsayılanı.
    if (aiResult?.warrantyMonths != null) {
      _warrantyController.text = aiResult!.warrantyMonths!.toString();
    } else {
      _applyWarrantyFromTableOrCategory(callSetState: false);
    }

    _brandController.addListener(_onBrandOrWarrantyContextChanged);
    _warrantyController.addListener(_onWarrantyFieldEdited);
    _nameController.addListener(_onNameChangedForMaintenance);
    _recomputeMaintenanceSuggestions(callSetState: false);

    // Asset yükleme tamamlandığında (ilk açılışta henüz bitmemiş olabilir)
    // marka zaten doluysa tabloyu tekrar dener.
    WarrantyDefaultsService.instance.ensureLoaded().then((_) {
      if (!mounted) return;
      _onBrandOrWarrantyContextChanged();
    });
  }

  @override
  void dispose() {
    _brandController.removeListener(_onBrandOrWarrantyContextChanged);
    _warrantyController.removeListener(_onWarrantyFieldEdited);
    _nameController.removeListener(_onNameChangedForMaintenance);
    _nameController.dispose();
    _storeController.dispose();
    _amountController.dispose();
    _warrantyController.dispose();
    _brandController.dispose();
    _modelController.dispose();
    _serialController.dispose();
    super.dispose();
  }

  /// Marka metni veya kategori değiştiğinde garanti süresini yeniden
  /// hesaplar — belgeden gelen bir süre varsa dokunmaz (öncelik 1 kalıcıdır).
  void _onBrandOrWarrantyContextChanged() {
    if (widget.aiResult?.warrantyMonths != null) return;
    _applyWarrantyFromTableOrCategory(callSetState: true);
  }

  /// Kullanıcı garanti alanını elle tabloda önerilenden farklı bir değere
  /// değiştirirse bilgi notu kaybolur — not artık geçerli değeri açıklamıyor.
  void _onWarrantyFieldEdited() {
    if (_warrantyTableMatch == null) return;
    final current = int.tryParse(_warrantyController.text.trim());
    if (current != _warrantyTableMatch!.months) {
      setState(() => _warrantyTableMatch = null);
    }
  }

  void _applyWarrantyFromTableOrCategory({required bool callSetState}) {
    final match = WarrantyDefaultsService.instance.lookup(
      brand: _brandController.text,
      category: _categoryId,
    );
    final months =
        match?.months ?? categoryByKey(_categoryId).defaultWarrantyMonths;
    void apply() {
      _warrantyTableMatch = match;
      _warrantyController.text = months.toString();
    }

    if (callSetState) {
      setState(apply);
    } else {
      apply();
    }
  }

  void _onCategorySelected(String key) {
    setState(() {
      _categoryId = key;
    });
    // Kategori değişince belge önceliği de sıfırlanır — kullanıcı bilinçli
    // olarak kategoriyi değiştirdi, marka+kategori tablosu yeniden denenir.
    _applyWarrantyFromTableOrCategory(callSetState: true);
    _recomputeMaintenanceSuggestions(callSetState: true);
  }

  void _onNameChangedForMaintenance() {
    _recomputeMaintenanceSuggestions(callSetState: true);
  }

  /// Katalog önerilerini kategori + ürün adına göre tazeler. Artık
  /// eşleşmeyen bir şablonun seçimi de düşürülür — kullanıcı adı "kombi"den
  /// başka bir şeye çevirdiyse gizlenen öneri sessizce kaydedilmemeli.
  void _recomputeMaintenanceSuggestions({required bool callSetState}) {
    final suggestions = suggestMaintenanceTemplates(
      categoryId: _categoryId,
      productName: _nameController.text,
    );
    void apply() {
      _maintenanceSuggestions = suggestions;
      final suggestionIds = suggestions.map((t) => t.id).toSet();
      _selectedMaintenanceTemplateIds.retainAll(suggestionIds);
      _maintenanceTemplateIntervals.removeWhere(
        (id, _) => !suggestionIds.contains(id),
      );
    }

    if (callSetState) {
      setState(apply);
    } else {
      apply();
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _purchaseDate,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      locale: const Locale('tr', 'TR'),
    );
    if (picked != null) {
      setState(() => _purchaseDate = picked);
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _saving = true);
    final now = DateTime.now();
    final product = Product(
      id: now.microsecondsSinceEpoch.toString(),
      name: _nameController.text.trim(),
      brand: _brandController.text.trim().isEmpty
          ? null
          : _brandController.text.trim(),
      model: _modelController.text.trim().isEmpty
          ? null
          : _modelController.text.trim(),
      serialNumber: _serialController.text.trim().isEmpty
          ? null
          : _serialController.text.trim(),
      store: _storeController.text.trim(),
      categoryId: _categoryId,
      purchaseDate: _purchaseDate,
      amountValue: parseAmount(_amountController.text) ?? 0,
      warrantyMonths: int.tryParse(_warrantyController.text.trim()) ?? 0,
      warrantySource: widget.aiResult != null
          ? WarrantySource.ai
          : WarrantySource.user,
      receiptStoragePath: widget.receiptStoragePath,
      receiptMimeType: widget.receiptMimeType,
      // Öneri kartında SEÇİLEN katalog şablonları adlandırılmış hatırlatıcı
      // olarak ürünle birlikte kaydedilir (ad, kayıt anındaki cihaz dilinde).
      maintenanceReminders: [
        for (final template in _maintenanceSuggestions)
          if (_selectedMaintenanceTemplateIds.contains(template.id))
            template.toReminder(
              languageCode: Localizations.localeOf(context).languageCode,
              intervalMonthsOverride:
                  _maintenanceTemplateIntervals[template.id],
            ),
      ],
      createdAt: now,
      updatedAt: now,
    );

    try {
      await widget.repository.addProduct(product);
      unawaited(
        _analytics.productSaved(
          source: widget.aiResult != null ? 'ai' : 'manual',
        ),
      );
      if (!mounted) return;
      final uid = widget.uid;
      if (uid != null) {
        await _notificationService.onProductSaved(context, uid: uid);
      }
      if (!mounted) return;
      // Toplu tarama akışında (bkz. widget dokümanı) her belgede DEĞİL,
      // yalnız kuyruğun tamamı bittiğinde bir kez gösterilir — o çağrı
      // home_screen.dart'ta yapılır. Burada yalnız tekil (manuel/AI) kayıt.
      if (!widget.showSkipButton) {
        await showSealStampOverlay(context);
        // Ürün sayacı da aynı gerekçeyle yalnız burada: toplu taramada
        // home_screen.dart kuyruğun tamamı bittiğinde toplu artırır —
        // burada da artırsaydık çift sayardık.
        unawaited(ReviewService.recordProductsSaved(1));
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).productSaveFailed('$e')),
        ),
      );
    }
  }

  void _skip() {
    widget.onSkip?.call();
    Navigator.of(context).pop(false);
  }

  /// "Sonuç hatalı mıydı?" bağlantısı — geri bildirim ekranını kategori
  /// "Hata" ön seçili ve mesaja model adı + ekran bağlamı eklenmiş olarak
  /// açar.
  Future<void> _openAiFeedback(
    BuildContext context,
    ParsedReceipt aiResult,
  ) async {
    final l10n = AppLocalizations.of(context);
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => FeedbackScreen(
          initialCategory: FeedbackCategory.bug,
          initialMessage: l10n.aiFeedbackContextMessage('AI'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = MuhurColors.of(context);
    final l10n = AppLocalizations.of(context);
    final aiResult = widget.aiResult;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          aiResult != null ? l10n.receiptApprovalTitle : l10n.addProductTitle,
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            // Alt padding sabit "Kasaya ekle" çubuğunun yüksekliği kadar:
            // kaydırma sonunda son alan (garanti süresi / opsiyonel
            // detaylar) düğmeye YAPIŞIK bitmesin, altında nefes payı kalsın
            // (saha denetimi: alan kırpılmış gibi okunuyordu).
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 72),
            children: [
              if (aiResult != null) ...[
                if (widget.documentMissing) ...[
                  const _DocumentMissingBanner(),
                  const SizedBox(height: 10),
                ] else ...[
                  _AiPreviewCard(
                    documentBytes: widget.documentBytes,
                    mimeType: widget.receiptMimeType,
                    receiptStoragePath: widget.receiptStoragePath,
                    documentService: widget.documentService,
                    pdfRenderer: widget.pdfRenderer,
                  ),
                  const SizedBox(height: 10),
                ],
                _AiModelBanner(model: aiResult.model),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => _openAiFeedback(context, aiResult),
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      l10n.aiResultWrongLink,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: colors.sectionLabel,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (aiResult?.documentType ==
                  ReceiptDocumentType.notAReceipt) ...[
                const _NotAReceiptBanner(),
                const SizedBox(height: 16),
              ] else if (aiResult != null &&
                  aiResult.product.name == null &&
                  aiResult.totalAmount != null) ...[
                const _NoWarrantyProductBanner(),
                const SizedBox(height: 16),
              ],
              _FormCard(
                colors: colors,
                children: [
                  _LabeledField(
                    label: l10n.fieldProductName,
                    lowConfidence: _nameLowConfidence,
                    child: TextFormField(
                      controller: _nameController,
                      textInputAction: TextInputAction.next,
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? l10n.validationProductNameRequired
                          : null,
                      decoration: InputDecoration(
                        hintText: l10n.hintProductName,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _LabeledField(
                    label: l10n.fieldStore,
                    lowConfidence: _storeLowConfidence,
                    child: TextFormField(
                      controller: _storeController,
                      textInputAction: TextInputAction.next,
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? l10n.validationStoreRequired
                          : null,
                      decoration: InputDecoration(hintText: l10n.hintStore),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _LabeledField(
                    label: l10n.fieldDate,
                    lowConfidence: _dateLowConfidence,
                    child: InkWell(
                      onTap: _pickDate,
                      borderRadius: BorderRadius.circular(10),
                      child: InputDecorator(
                        decoration: const InputDecoration(),
                        child: Text(
                          DateFormat('dd.MM.yyyy').format(_purchaseDate),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _LabeledField(
                    label: l10n.fieldAmount,
                    lowConfidence: _amountLowConfidence,
                    child: TextFormField(
                      controller: _amountController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: const [AmountInputFormatter()],
                      validator: (v) {
                        final amount = parseAmount(v ?? '');
                        if (amount == null || amount <= 0) {
                          return l10n.validationAmountInvalid;
                        }
                        return null;
                      },
                      // İpucu metni yok: eskiden burada soluk bir "0" vardı ve
                      // alan ÖN DOLU sanılıyordu (saha denetimi, 2026-08-20).
                      // Etiket zaten "Tutar (₺)" diyor.
                      decoration: const InputDecoration(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _FormCard(
                colors: colors,
                children: [
                  Text(
                    l10n.categoryLabel,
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
                      for (final category in defaultCategories)
                        _CategoryChip(
                          category: category,
                          selected: category.key == _categoryId,
                          colors: colors,
                          onTap: () => _onCategorySelected(category.key),
                        ),
                    ],
                  ),
                  if (_maintenanceSuggestions.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _MaintenanceSuggestionCard(
                      colors: colors,
                      suggestions: _maintenanceSuggestions,
                      selectedIds: _selectedMaintenanceTemplateIds,
                      selectedIntervals: _maintenanceTemplateIntervals,
                      onToggle: (template, selected) {
                        setState(() {
                          if (selected) {
                            _selectedMaintenanceTemplateIds.add(template.id);
                            _maintenanceTemplateIntervals.putIfAbsent(
                              template.id,
                              () => template.intervalMonths,
                            );
                          } else {
                            _selectedMaintenanceTemplateIds.remove(template.id);
                          }
                        });
                      },
                      onIntervalChanged: (template, months) {
                        setState(() {
                          _maintenanceTemplateIntervals[template.id] = months;
                        });
                      },
                    ),
                  ],
                  const SizedBox(height: 14),
                  _LabeledField(
                    label: l10n.fieldWarrantyMonths,
                    helperNote: _warrantyTableMatch == null
                        ? null
                        : l10n.warrantyTableHelperNote(
                            _warrantyTableMatch!.brand,
                            _warrantyTableMatch!.months,
                          ),
                    child: TextFormField(
                      controller: _warrantyController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      validator: (v) {
                        final months = int.tryParse((v ?? '').trim());
                        if (months == null || months < 0) {
                          return l10n.validationMonthsInvalid;
                        }
                        return null;
                      },
                      decoration: InputDecoration(
                        hintText: l10n.hintWarrantyMonths,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _FormCard(
                colors: colors,
                children: [
                  InkWell(
                    onTap: () =>
                        setState(() => _detailsExpanded = !_detailsExpanded),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.optionalDetailsLabel,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: colors.sectionLabel,
                            ),
                          ),
                        ),
                        Icon(
                          _detailsExpanded
                              ? Icons.expand_less
                              : Icons.expand_more,
                          color: colors.sectionLabel,
                        ),
                      ],
                    ),
                  ),
                  if (_detailsExpanded) ...[
                    const SizedBox(height: 10),
                    _LabeledField(
                      label: l10n.labelBrand,
                      child: TextFormField(
                        controller: _brandController,
                        textInputAction: TextInputAction.next,
                        decoration: _denseDetailDecoration,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _LabeledField(
                      label: l10n.labelModel,
                      child: TextFormField(
                        controller: _modelController,
                        textInputAction: TextInputAction.next,
                        decoration: _denseDetailDecoration,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _LabeledField(
                      label: l10n.labelSerialNumber,
                      child: TextFormField(
                        controller: _serialController,
                        decoration: _denseDetailDecoration,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: DecoratedBox(
        // Formun kaydırılabilir alanı ile sabit düğme arasında görünür bir
        // sınır — düğme "formun içindeki son eleman" gibi durup üstündeki
        // alanı kırpıyormuş izlenimi vermesin.
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          border: Border(top: BorderSide(color: colors.cardBorder)),
        ),
        child: SafeArea(
          minimum: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.showSkipButton) ...[
                TextButton(
                  onPressed: _saving ? null : _skip,
                  child: Text(
                    l10n.batchSkipButton,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: colors.sectionLabel,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
              ],
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _saving ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppPalette.primary,
                    foregroundColor: Colors.white,
                    // Kaydederken `onPressed: null` veriliyor; Material'ın
                    // varsayılan "devre dışı" rengi düğmeyi DÜZ GRİ bir bloğa
                    // çeviriyor ve beyaz spinner o zeminde kayboluyordu
                    // (saha denetimi: "bozulmuş gibi duruyor"). Marka rengi
                    // korunur, yalnız hafifçe soldurulur.
                    disabledBackgroundColor: AppPalette.primary.withValues(
                      alpha: 0.78,
                    ),
                    disabledForegroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _saving
                      ? Row(
                          key: const Key('addProductSavingIndicator'),
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.6,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Flexible(
                              child: Text(
                                l10n.savingLabel,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        )
                      : Text(
                          l10n.addToVaultButton,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Detaylar (opsiyonel)" bölümündeki alanların dekorasyonu. Material 3'ün
/// varsayılan `InputDecoration` yüksekliği (~56 px) burada ETİKET + alan
/// başına yüzen bir boşluk bırakıyordu; ipucu metni de olmadığı için alanlar
/// "boş kutu" gibi görünüyordu (saha denetimi, 2026-08-20). Zorunlu alanların
/// yüksekliği bilinçli olarak DEĞİŞMEDİ — yalnız opsiyonel blok sıkıldı.
const InputDecoration _denseDetailDecoration = InputDecoration(
  isDense: true,
  contentPadding: EdgeInsets.only(top: 6, bottom: 8),
);

/// Belge önizleme kartı — görsel belgelerde satır içi küçük resim, PDF'lerde
/// [PdfFirstPageRenderer] ile render edilen ilk sayfa, hiçbiri yoksa/hata
/// olursa nötr bir dosya ikonu gösterir.
///
/// Bayt kaynağı önceliği: (1) [documentBytes] verilmişse doğrudan kullanılır
/// — hiçbir ağ çağrısı yapılmaz. (2) `null`sa ve [documentService] +
/// [receiptStoragePath] verilmişse (yalnız e-posta gelen kutusu akışı)
/// Storage'dan indirilir. [documentService] `null` bırakılırsa (varsayılan,
/// diğer tüm akışlar) bu adım hiç denenmez.
class _AiPreviewCard extends StatefulWidget {
  final Uint8List? documentBytes;
  final String? mimeType;
  final String? receiptStoragePath;
  final ReceiptDocumentService? documentService;
  final PdfFirstPageRenderer? pdfRenderer;

  const _AiPreviewCard({
    this.documentBytes,
    this.mimeType,
    this.receiptStoragePath,
    this.documentService,
    this.pdfRenderer,
  });

  @override
  State<_AiPreviewCard> createState() => _AiPreviewCardState();
}

class _AiPreviewCardState extends State<_AiPreviewCard> {
  bool get _isImage => (widget.mimeType ?? '').startsWith('image/');
  bool get _isPdf => (widget.mimeType ?? '').contains('pdf');

  /// Yalnız bir kez hesaplanır (initState sırasında) — form alanlarındaki
  /// her `setState` çağrısında (ör. marka yazarken) tekrar tekrar
  /// Storage'a/pdfx'e gitmesin diye.
  late final Future<Uint8List?> _previewFuture = _resolve();

  Future<Uint8List?> _resolve() async {
    if (!_isImage && !_isPdf) return null;

    var bytes = widget.documentBytes;
    if (bytes == null) {
      final path = widget.receiptStoragePath;
      final service = widget.documentService;
      if (path == null || service == null) return null;
      try {
        bytes = await service.loadPreviewBytes(path);
      } catch (_) {
        return null;
      }
    }
    if (bytes == null) return null;
    if (_isImage) return bytes;

    // PDF: ilk sayfayı görsele çevir. NOT: burada gerçek pdfx'e otomatik
    // düşülmez (documentService'in aksine) — pdfx'in native platform kanalı
    // kayıtlı değilse (ör. widget testinde) çağrı hata FIRLATMAK yerine
    // SONSUZA DEK ASILI kalabiliyor. Bu yüzden [widget.pdfRenderer] `null`sa
    // render hiç denenmez; gerçek uygulama HomeScreen üzerinden enjekte
    // eder (main.dart).
    final renderer = widget.pdfRenderer;
    if (renderer == null) return null;
    try {
      return await renderer.renderFirstPage(bytes);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = MuhurColors.of(context);

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        height: 120,
        width: double.infinity,
        color: colors.iconBoxBg,
        child: FutureBuilder<Uint8List?>(
          future: _previewFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                ),
              );
            }
            final bytes = snapshot.data;
            if (bytes != null) {
              return Image.memory(bytes, fit: BoxFit.cover);
            }
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.insert_drive_file_outlined,
                    color: colors.sectionLabel,
                    size: 28,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    AppLocalizations.of(context).documentPreviewLabel,
                    style: TextStyle(color: colors.sectionLabel, fontSize: 11),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _AiModelBanner extends StatelessWidget {
  final String model;

  const _AiModelBanner({required this.model});

  @override
  Widget build(BuildContext context) {
    final colors = MuhurColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.ringGreen.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.ringGreen),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle_outline, color: colors.ringGreen, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              AppLocalizations.of(context).receiptRead,
              style: TextStyle(
                color: colors.ringGreen,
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

/// Sunucu ek/bağlantıdan belge bulamayıp yalnız e-posta gövde metninden
/// taslak çıkardığında [_AiPreviewCard] yerine gösterilir — belge önizlemesi
/// yok, kullanıcı bunu bilerek onaylar.
class _DocumentMissingBanner extends StatelessWidget {
  const _DocumentMissingBanner();

  @override
  Widget build(BuildContext context) {
    final colors = MuhurColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.iconBoxBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.sectionLabel.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: colors.sectionLabel, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              AppLocalizations.of(context).documentMissingBanner,
              style: TextStyle(
                color: colors.sectionLabel,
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

/// AI, belgede garanti takibi yapılacak dayanıklı bir ürün BULAMADIYSA (yalnız
/// sarf malzemesi/gıda/temizlik gibi kalemler varsa — `product.name == null`
/// ama `total_amount` dolu geldiyse) gösterilir. Kayıt yine mümkündür,
/// kullanıcı isterse alanları elle doldurup devam eder.
class _NoWarrantyProductBanner extends StatelessWidget {
  const _NoWarrantyProductBanner();

  @override
  Widget build(BuildContext context) {
    final colors = MuhurColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.iconBoxBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.sectionLabel.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: colors.sectionLabel, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              AppLocalizations.of(context).noWarrantyProductBanner,
              style: TextStyle(
                color: colors.sectionLabel,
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

class _NotAReceiptBanner extends StatelessWidget {
  const _NotAReceiptBanner();

  @override
  Widget build(BuildContext context) {
    final colors = MuhurColors.of(context);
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
              AppLocalizations.of(context).notAReceiptWarning,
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

class _FormCard extends StatelessWidget {
  final MuhurColors colors;
  final List<Widget> children;

  const _FormCard({required this.colors, required this.children});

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
        children: children,
      ),
    );
  }
}

class _LabeledField extends StatelessWidget {
  final String label;
  final Widget child;
  final bool lowConfidence;

  /// Marka+kategori garanti tablosundan bir eşleşme bulunduğunda gösterilen
  /// bilgi notu — ör. "Samsung standart garantisi: 24 ay".
  final String? helperNote;

  const _LabeledField({
    required this.label,
    required this.child,
    this.lowConfidence = false,
    this.helperNote,
  });

  @override
  Widget build(BuildContext context) {
    final colors = MuhurColors.of(context);
    final wrappedChild = lowConfidence
        ? Container(
            decoration: BoxDecoration(
              border: Border.all(color: colors.ringAmber, width: 1.4),
              borderRadius: BorderRadius.circular(10),
            ),
            padding: const EdgeInsets.all(2),
            child: child,
          )
        : child;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        wrappedChild,
        if (lowConfidence) ...[
          const SizedBox(height: 4),
          Text(
            AppLocalizations.of(context).lowConfidenceFieldWarning,
            style: TextStyle(
              color: colors.ringAmber,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        if (helperNote != null) ...[
          const SizedBox(height: 4),
          Text(
            helperNote!,
            style: TextStyle(
              color: colors.sectionLabel,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }
}

class _CategoryChip extends StatelessWidget {
  final Category category;
  final bool selected;
  final MuhurColors colors;
  final VoidCallback onTap;

  const _CategoryChip({
    required this.category,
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
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              categoryIcon(category.key),
              size: 15,
              // Seçilmemişte `AppPalette.primary` sabitti — koyu temada
              // #0D5C55 ikon, #1E2B28 çip zemininde neredeyse görünmüyordu.
              color: selected ? Colors.white : colors.selectionInk,
            ),
            const SizedBox(width: 6),
            Text(
              category.nameTr,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                // Seçilmemiş etiket `sectionLabel` ile yazılıyordu: açık
                // temada #7B8B86 metin, #E2EEEC pastel çip zemininde ~2.4:1
                // kontrast — WCAG AA'nın (4.5:1) çok altı, etiketler
                // "soluk/pasif" okunuyordu. Gövde mürekkebi (onSurface =
                // AppPalette.ink/inkDark) her iki temada da 12:1 üzerinde.
                color: selected
                    ? Colors.white
                    : Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kategori/ürün adı bakım kataloğuyla eşleşince görünen "Bakım
/// hatırlatıcısı kuralım mı?" kartı. Öneriler [FilterChip] olarak listelenir
/// ve VARSAYILAN OLARAK SEÇİLİ DEĞİLDİR — kullanıcı açıkça seçmezse hiçbir
/// hatırlatıcı eklenmez (katalog önerisi kabule bağlıdır). Birden fazla
/// eşleşme (ör. araçta muayene + başka bir şablon) ayrı ayrı seçilebilir.
class _MaintenanceSuggestionCard extends StatelessWidget {
  final MuhurColors colors;
  final List<MaintenanceTemplate> suggestions;
  final Set<String> selectedIds;

  /// Şablon id'sinden kullanıcının seçtiği aya — girdi yoksa şablonun
  /// varsayılan [MaintenanceTemplate.intervalMonths]'ı kullanılır.
  final Map<String, int> selectedIntervals;

  final void Function(MaintenanceTemplate template, bool selected) onToggle;
  final void Function(MaintenanceTemplate template, int months)
  onIntervalChanged;

  const _MaintenanceSuggestionCard({
    required this.colors,
    required this.suggestions,
    required this.selectedIds,
    required this.selectedIntervals,
    required this.onToggle,
    required this.onIntervalChanged,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final languageCode = Localizations.localeOf(context).languageCode;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.iconBoxBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.maintenanceSuggestTitle,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.maintenanceSuggestSubtitle,
            style: TextStyle(color: colors.sectionLabel, fontSize: 12),
          ),
          const SizedBox(height: 8),
          for (final template in suggestions) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilterChip(
                        key: Key('maintenanceSuggestionChip_${template.id}'),
                        label: Text(
                          l10n.maintenanceSuggestChipLabel(
                            template.nameForLanguage(languageCode),
                            selectedIntervals[template.id] ??
                                template.intervalMonths,
                          ),
                        ),
                        selected: selectedIds.contains(template.id),
                        onSelected: (selected) => onToggle(template, selected),
                      ),
                    ],
                  ),
                  if (selectedIds.contains(template.id) &&
                      template.effectiveIntervalOptions.length > 1) ...[
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final months
                              in template.effectiveIntervalOptions)
                            ChoiceChip(
                              key: Key(
                                'maintenanceSuggestionIntervalChoice_${template.id}_$months',
                              ),
                              label: Text(l10n.monthsSuffix(months)),
                              selected:
                                  (selectedIntervals[template.id] ??
                                      template.intervalMonths) ==
                                  months,
                              onSelected: (_) =>
                                  onIntervalChanged(template, months),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
