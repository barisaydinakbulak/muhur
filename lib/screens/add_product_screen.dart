import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../data/product_repository.dart';
import '../models/category.dart';
import '../models/product.dart';
import '../theme/app_theme.dart';
import '../utils/category_icon.dart';

/// FAB'dan açılan "Ürün Ekle" ekranı. Kendi [Scaffold]'u vardır — push
/// edilen ekranlarda Material atası eksikse tema/stil gelmez.
class AddProductScreen extends StatefulWidget {
  final ProductRepository repository;

  const AddProductScreen({super.key, required this.repository});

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

  @override
  void initState() {
    super.initState();
    _warrantyController.text = categoryByKey(
      _categoryId,
    ).defaultWarrantyMonths.toString();
  }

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

  void _onCategorySelected(String key) {
    setState(() {
      _categoryId = key;
      _warrantyController.text = categoryByKey(
        key,
      ).defaultWarrantyMonths.toString();
    });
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
      amountValue: _parseAmount(_amountController.text) ?? 0,
      warrantyMonths: int.tryParse(_warrantyController.text.trim()) ?? 0,
      warrantySource: WarrantySource.user,
      createdAt: now,
      updatedAt: now,
    );

    try {
      await widget.repository.addProduct(product);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Kaydedilemedi: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = MuhurColors.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Ürün Ekle')),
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
                    label: 'Ürün adı *',
                    child: TextFormField(
                      controller: _nameController,
                      textInputAction: TextInputAction.next,
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Ürün adı gerekli'
                          : null,
                      decoration: const InputDecoration(
                        hintText: 'Örn. MacBook Air M3',
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _LabeledField(
                    label: 'Mağaza *',
                    child: TextFormField(
                      controller: _storeController,
                      textInputAction: TextInputAction.next,
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Mağaza gerekli'
                          : null,
                      decoration: const InputDecoration(hintText: 'Örn. Apple'),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _LabeledField(
                    label: 'Tarih *',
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
                    label: 'Tutar (₺) *',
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
                          return 'Geçerli bir tutar girin';
                        }
                        return null;
                      },
                      decoration: const InputDecoration(hintText: '0'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _FormCard(
                colors: colors,
                children: [
                  Text(
                    'KATEGORİ',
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
                    label: 'Garanti süresi (ay)',
                    child: TextFormField(
                      controller: _warrantyController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      validator: (v) {
                        final months = int.tryParse((v ?? '').trim());
                        if (months == null || months < 0) {
                          return 'Geçerli bir ay sayısı girin';
                        }
                        return null;
                      },
                      decoration: const InputDecoration(hintText: 'Örn. 12'),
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
                            'Detaylar (opsiyonel)',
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
                    const SizedBox(height: 14),
                    _LabeledField(
                      label: 'Marka',
                      child: TextFormField(controller: _brandController),
                    ),
                    const SizedBox(height: 14),
                    _LabeledField(
                      label: 'Model',
                      child: TextFormField(controller: _modelController),
                    ),
                    const SizedBox(height: 14),
                    _LabeledField(
                      label: 'Seri No',
                      child: TextFormField(controller: _serialController),
                    ),
                  ],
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
                : const Text(
                    'Kasaya ekle',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
          ),
        ),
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
