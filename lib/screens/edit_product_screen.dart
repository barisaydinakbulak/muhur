import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../data/product_repository.dart';
import '../l10n/generated/app_localizations.dart';
import '../models/category.dart';
import '../models/product.dart';
import '../theme/app_theme.dart';
import '../utils/category_icon.dart';

/// Kayıtlı bir ürünün alanlarını düzeltmek için ürün detayından (AppBar'daki
/// kalem ikonu) push edilir. Kendi [Scaffold]'u vardır — push edilen
/// ekranlarda Material atası eksikse tema/stil gelmez (bkz.
/// add_product_screen.dart'taki aynı not).
///
/// NEDEN AYRI EKRAN (AddProductScreen YENİDEN KULLANILMADI): o ekranın alan
/// stilleri (`_FormCard`, `_CategoryChip`, `_LabeledField`) private olduğu
/// için gerçek kod paylaşımı yapılamıyor — yalnız görsel dili taklit
/// edilebilir. Üstüne AddProductScreen tamamen "AI onayı / ilk kayıt"
/// akışına kilitli: her kaydında YENİ id üretir, bildirim izni ister, mühür
/// damgası animasyonu oynatır, "Atla" davranışı taşır ve para birimi alanı
/// hiç yok. Bunların hepsini bir `isEditing` bayrağının arkasına gizlemek o
/// ekranı (dün gece baştan tasarlanan AI onay akışını) kırılgan hale
/// getirirdi. Bu yüzden dar kapsamlı, kendi doğrulamasını taşıyan ayrı bir
/// ekran yazıldı.
///
/// Kaydedilince güncellenmiş [Product] ile `Navigator.pop` yapılır —
/// [ProductDetailScreen] bunu yerel `_product` kopyasına yazar (belge ekleme
/// akışıyla aynı desen). İptal (geri tuşu) `null` ile döner, hiçbir yazma
/// olmaz.
class EditProductScreen extends StatefulWidget {
  final Product product;
  final ProductRepository repository;

  const EditProductScreen({
    super.key,
    required this.product,
    required this.repository,
  });

  @override
  State<EditProductScreen> createState() => _EditProductScreenState();
}

class _EditProductScreenState extends State<EditProductScreen> {
  final _formKey = GlobalKey<FormState>();

  late final _nameController = TextEditingController(text: widget.product.name);
  late final _storeController = TextEditingController(
    text: widget.product.store,
  );
  late final _amountController = TextEditingController(
    text: _formatAmountForField(widget.product.amountValue),
  );
  late final _warrantyController = TextEditingController(
    text: widget.product.warrantyMonths.toString(),
  );
  late final _brandController = TextEditingController(
    text: widget.product.brand ?? '',
  );
  late final _modelController = TextEditingController(
    text: widget.product.model ?? '',
  );
  late final _serialController = TextEditingController(
    text: widget.product.serialNumber ?? '',
  );

  late String _categoryId = widget.product.categoryId;
  late DateTime _purchaseDate = widget.product.purchaseDate;
  late String _currency = widget.product.amountCurrency;
  bool _saving = false;

  /// Kayıtlı ürünlerde şimdiye dek yalnız 'TRY' üretiliyor (bkz.
  /// Product.amountCurrency varsayılanı) — AI da bu alanı henüz forma
  /// yazmıyor. Eski/bilinmeyen bir kod gelirse listeye eklenir, seçili
  /// kalır (aşağıdaki `items` kurulumuna bak).
  static const List<String> _currencyOptions = ['TRY', 'USD', 'EUR', 'GBP'];

  @override
  void dispose() {
    _nameController.dispose();
    _storeController.dispose();
    _amountController.dispose();
    _warrantyController.dispose();
    _brandController.dispose();
    _modelController.dispose();
    _serialController.dispose();
    super.dispose();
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

  double? _parseAmount(String raw) {
    final normalized = raw.trim().replaceAll('.', '').replaceAll(',', '.');
    return double.tryParse(normalized);
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _saving = true);

    // `Product.copyWith` YERİNE doğrudan kurulum: `copyWith`teki
    // `alan ?? this.alan` deseni `null` geçirmeyi "değiştirme" sayar — marka/
    // model/seri no gibi nullable bir alanı kullanıcı BOŞALTTIYSA bu yoldan
    // temizlenemez. Değişmeyen alanlar (id, receiptStoragePath/MimeType,
    // status, notificationPrefs, bakım alanları, createdAt) eski üründen
    // aynen taşınır; updatedAt repository.updateProduct'ta tazelenir (bkz.
    // ProductRepository dokümanı) — burada eski değeri geçmek yeterli.
    final updated = Product(
      id: widget.product.id,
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
      amountValue: _parseAmount(_amountController.text) ?? 0,
      amountCurrency: _currency,
      warrantyMonths: int.tryParse(_warrantyController.text.trim()) ?? 0,
      // Elle düzenlenen bir garanti süresi artık AI'ın ilk okumasını değil,
      // kullanıcının onayladığı/düzelttiği değeri yansıtır.
      warrantySource: WarrantySource.user,
      receiptStoragePath: widget.product.receiptStoragePath,
      receiptMimeType: widget.product.receiptMimeType,
      status: widget.product.status,
      notificationPrefs: widget.product.notificationPrefs,
      maintenanceIntervalMonths: widget.product.maintenanceIntervalMonths,
      lastMaintenanceAt: widget.product.lastMaintenanceAt,
      createdAt: widget.product.createdAt,
      updatedAt: widget.product.updatedAt,
    );

    try {
      await widget.repository.updateProduct(updated);
      if (!mounted) return;
      Navigator.of(context).pop(updated);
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

  void _onCategorySelected(String key) {
    setState(() => _categoryId = key);
  }

  @override
  Widget build(BuildContext context) {
    final colors = MuhurColors.of(context);
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.editProductTitle)),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            children: [
              _FormCard(
                colors: colors,
                children: [
                  _LabeledField(
                    label: l10n.fieldProductName,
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
                    label: l10n.editProductFieldAmount,
                    child: TextFormField(
                      controller: _amountController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                      ],
                      validator: (v) {
                        final amount = _parseAmount(v ?? '');
                        if (amount == null || amount <= 0) {
                          return l10n.validationAmountInvalid;
                        }
                        return null;
                      },
                      decoration: const InputDecoration(hintText: '0'),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _LabeledField(
                    label: l10n.editProductFieldCurrency,
                    // Ayrı bir satırda (Row/Expanded DEĞİL) — büyük yazı
                    // ölçeğinde tutar alanıyla yan yana sıkışıp taşmasın diye
                    // (bkz. bilinen hata sınıfı: uzun tutar + büyük ölçek).
                    child: DropdownButtonFormField<String>(
                      initialValue: _currency,
                      isExpanded: true,
                      decoration: const InputDecoration(),
                      items: [
                        for (final code in _currencyOptions)
                          DropdownMenuItem(value: code, child: Text(code)),
                        // Beklenmeyen/eski bir kod gelirse (ör. gelecekte AI
                        // farklı bir para birimi yazarsa) listeye ekle —
                        // aksi halde DropdownButtonFormField mevcut değeri
                        // gösteremeyip assertion hatası fırlatır.
                        if (!_currencyOptions.contains(_currency))
                          DropdownMenuItem(
                            value: _currency,
                            child: Text(_currency),
                          ),
                      ],
                      onChanged: (value) {
                        if (value != null) setState(() => _currency = value);
                      },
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
                  const SizedBox(height: 14),
                  _LabeledField(
                    label: l10n.fieldWarrantyMonths,
                    child: TextFormField(
                      controller: _warrantyController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      validator: (v) {
                        final months = int.tryParse((v ?? '').trim());
                        // 0 kabul edilmez ("garantisi yok" demek istiyorsa
                        // ürünü garanti dışı bir kategoriye/akışa taşımalı,
                        // bu alan 0 ile "boş" arasındaki farkı temsil
                        // edemez) — üst sınır (600 ay = 50 yıl) yanlışlıkla
                        // yazılan saçma değerleri (ör. "2400") yakalar.
                        if (months == null || months <= 0 || months > 600) {
                          return l10n.editProductValidationWarrantyInvalid;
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
                  Text(
                    l10n.optionalDetailsLabel,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: colors.sectionLabel,
                    ),
                  ),
                  const SizedBox(height: 14),
                  _LabeledField(
                    label: l10n.labelBrand,
                    child: TextFormField(controller: _brandController),
                  ),
                  const SizedBox(height: 14),
                  _LabeledField(
                    label: l10n.labelModel,
                    child: TextFormField(controller: _modelController),
                  ),
                  const SizedBox(height: 14),
                  _LabeledField(
                    label: l10n.labelSerialNumber,
                    child: TextFormField(controller: _serialController),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            onPressed: _saving ? null : _submit,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppPalette.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: _saving
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    l10n.editProductSaveButton,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
          ),
        ),
      ),
    );
  }
}

/// Tutarı Türkçe alan formatına çevirir (ondalık virgül) — [_parseAmount]
/// bunu geri doğru şekilde çözer. add_product_screen.dart'taki aynı adlı
/// serbest fonksiyonun bir kopyası — o dosyadaki private olduğu için
/// paylaşılamıyor (bkz. dosya başı NEDEN notu).
String _formatAmountForField(double amount) {
  return amount.toStringAsFixed(2).replaceAll('.', ',');
}

/// add_product_screen.dart'taki `_FormCard` ile aynı görsel dil — private
/// olduğu için buraya kopyalandı (bkz. dosya başı NEDEN notu).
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

  const _LabeledField({required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        child,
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
              color: selected ? Colors.white : AppPalette.primary,
            ),
            const SizedBox(width: 6),
            Text(
              category.nameTr,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : colors.sectionLabel,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
