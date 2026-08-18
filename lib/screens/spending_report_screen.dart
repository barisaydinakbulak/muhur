import 'package:flutter/material.dart';

import '../data/product_repository.dart';
import '../l10n/generated/app_localizations.dart';
import '../models/category.dart';
import '../models/product.dart';
import '../services/spending_report.dart';
import '../theme/app_theme.dart';
import '../utils/category_icon.dart';
import '../utils/money.dart';

/// "Harcama raporu" — kategoriye ve satın alma yılına göre toplam harcama
/// özeti. Push edilen ekranın KENDİ [Scaffold]'u var (Material atası
/// eksikliğine düşmez). Pro gate çağıran taraftan ([ProfileScreen]) önce
/// uygulanır — bu ekran açıldığında zaten erişim onaylanmıştır.
class SpendingReportScreen extends StatefulWidget {
  final ProductRepository repository;

  const SpendingReportScreen({super.key, required this.repository});

  @override
  State<SpendingReportScreen> createState() => _SpendingReportScreenState();
}

class _SpendingReportScreenState extends State<SpendingReportScreen> {
  /// `null` = "Tümü" (tüm yıllar).
  int? _selectedYear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.spendingReportTitle)),
      body: SafeArea(
        child: StreamBuilder<List<Product>>(
          stream: widget.repository.watchProducts(),
          builder: (context, snapshot) {
            final products = snapshot.data ?? const <Product>[];
            final years = distinctPurchaseYears(products);
            final blocks = computeSpendingByCategory(
              products,
              year: _selectedYear,
            );

            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (years.isNotEmpty) ...[
                  _YearFilterRow(
                    key: const Key('spendingYearFilterRow'),
                    years: years,
                    selectedYear: _selectedYear,
                    l10n: l10n,
                    onSelected: (year) => setState(() => _selectedYear = year),
                  ),
                  const SizedBox(height: 16),
                ],
                if (blocks.isEmpty)
                  _SpendingEmptyState(l10n: l10n)
                else
                  for (var i = 0; i < blocks.length; i++) ...[
                    _CurrencyBlockCard(block: blocks[i], l10n: l10n),
                    if (i < blocks.length - 1) const SizedBox(height: 16),
                  ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _YearFilterRow extends StatelessWidget {
  final List<int> years;
  final int? selectedYear;
  final AppLocalizations l10n;
  final ValueChanged<int?> onSelected;

  const _YearFilterRow({
    super.key,
    required this.years,
    required this.selectedYear,
    required this.l10n,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ChoiceChip(
          key: const Key('spendingYearChip_all'),
          label: Text(l10n.spendingYearAll),
          selected: selectedYear == null,
          onSelected: (_) => onSelected(null),
        ),
        for (final year in years)
          ChoiceChip(
            key: Key('spendingYearChip_$year'),
            label: Text('$year'),
            selected: selectedYear == year,
            onSelected: (_) => onSelected(year),
          ),
      ],
    );
  }
}

class _SpendingEmptyState extends StatelessWidget {
  final AppLocalizations l10n;

  const _SpendingEmptyState({required this.l10n});

  @override
  Widget build(BuildContext context) {
    final colors = MuhurColors.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.cardBorder),
      ),
      child: Text(
        l10n.spendingEmptyState,
        textAlign: TextAlign.center,
        style: TextStyle(color: colors.sectionLabel, fontSize: 12.5),
      ),
    );
  }
}

/// Tek bir para birimi bloğu — üstte "TOPLAM" başlığı + genel toplam,
/// altında kategori satırları. Kart görünümü [_ProductRow]/[_AppearanceCard]
/// ile aynı desen (colors.card + cardBorder + circular 14).
class _CurrencyBlockCard extends StatelessWidget {
  final CurrencySpending block;
  final AppLocalizations l10n;

  const _CurrencyBlockCard({required this.block, required this.l10n});

  @override
  Widget build(BuildContext context) {
    final colors = MuhurColors.of(context);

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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${l10n.spendingTotalLabel.toUpperCase()} · ${block.currency}',
                      style: TextStyle(
                        color: colors.sectionLabel,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.spendingItemCount(block.itemCount),
                      style: TextStyle(
                        color: colors.sectionLabel,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                formatProductAmount(block.total, block.currency),
                style: TextStyle(
                  color: colors.brandInk,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: colors.cardBorder),
          const SizedBox(height: 8),
          for (var i = 0; i < block.categories.length; i++) ...[
            _CategorySpendingRow(
              spending: block.categories[i],
              currency: block.currency,
              colors: colors,
              l10n: l10n,
            ),
            if (i < block.categories.length - 1) const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

/// Kategori satırı — [_ProductRow]'daki (home_screen.dart) 34x34 gradyanlı
/// ikon kutusu deseniyle birebir aynı: `categoryGradient`/`categoryFg` +
/// [categoryIcon].
class _CategorySpendingRow extends StatelessWidget {
  final CategorySpending spending;
  final String currency;
  final MuhurColors colors;
  final AppLocalizations l10n;

  const _CategorySpendingRow({
    required this.spending,
    required this.currency,
    required this.colors,
    required this.l10n,
  });

  @override
  Widget build(BuildContext context) {
    final category = categoryByKey(spending.categoryId);
    final languageCode = Localizations.localeOf(context).languageCode;
    final categoryName = languageCode == 'tr'
        ? category.nameTr
        : category.nameEn;

    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: colors.categoryGradient(spending.categoryId),
            ),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            categoryIcon(spending.categoryId),
            size: 18,
            color: colors.categoryFg(spending.categoryId),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                categoryName,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                l10n.spendingItemCount(spending.itemCount),
                style: TextStyle(fontSize: 10.5, color: colors.sectionLabel),
                maxLines: 1,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          formatProductAmount(spending.total, currency),
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.bold,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
          maxLines: 1,
        ),
      ],
    );
  }
}
