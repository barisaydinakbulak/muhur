import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/product_repository.dart';
import '../models/category.dart';
import '../models/product.dart';
import '../theme/app_theme.dart';
import '../widgets/warranty_ring.dart';
import 'home_screen.dart' show ringDangerThresholdDays;

/// Ürün satırına dokununca açılan basit detay ekranı. Kendi [Scaffold]'u
/// vardır — push edilen ekranlarda Material atası eksikse tema gelmez.
class ProductDetailScreen extends StatefulWidget {
  final Product product;
  final ProductRepository repository;

  const ProductDetailScreen({
    super.key,
    required this.product,
    required this.repository,
  });

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  bool _deleting = false;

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
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: colors.cardBorder),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.insert_drive_file_outlined,
                    color: colors.sectionLabel,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Belge kartı — yakında',
                      style: TextStyle(color: colors.sectionLabel),
                    ),
                  ),
                ],
              ),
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
