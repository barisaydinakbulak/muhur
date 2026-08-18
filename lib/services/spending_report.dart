import '../models/product.dart';

/// Tek bir kategorinin, tek bir para birimi bloğu içindeki toplamı.
class CategorySpending {
  final String categoryId;
  final double total;
  final int itemCount;

  const CategorySpending({
    required this.categoryId,
    required this.total,
    required this.itemCount,
  });
}

/// Tek bir para biriminin genel toplamı + kategori kırılımı. Farklı para
/// birimleri ASLA aynı toplamda karıştırılmaz — her biri kendi bloğunda.
class CurrencySpending {
  final String currency;
  final double total;
  final int itemCount;

  /// Toplama göre azalan sırada — en çok harcanan kategori en üstte.
  final List<CategorySpending> categories;

  const CurrencySpending({
    required this.currency,
    required this.total,
    required this.itemCount,
    required this.categories,
  });
}

/// [products]'ı (opsiyonel olarak yalnız [year] satın alma yılına ait
/// olanları) para birimi bazında ayrı ayrı bloklara, her blok içinde de
/// kategoriye göre gruplar. [year] `null` ise tüm ürünler dahil edilir (bu,
/// aynı zamanda "yıl bazlı toplam harcama"yı da karşılar: çağıran taraf
/// [year] değiştirerek o yılın toplamını görür).
///
/// Para birimleri TOPLAMDA HİÇ karıştırılmaz — [Product.amountCurrency]
/// bazında ayrı [CurrencySpending] blokları döner (bkz. `formatProductAmount`
/// üstündeki aynı ilke: motor faturadaki para birimini korur).
List<CurrencySpending> computeSpendingByCategory(
  List<Product> products, {
  int? year,
}) {
  final filtered = year == null
      ? products
      : products.where((p) => p.purchaseDate.year == year).toList();

  final byCurrency = <String, List<Product>>{};
  for (final product in filtered) {
    final currency = product.amountCurrency.trim().toUpperCase();
    byCurrency.putIfAbsent(currency, () => []).add(product);
  }

  final result = <CurrencySpending>[];
  for (final entry in byCurrency.entries) {
    final byCategory = <String, List<Product>>{};
    for (final product in entry.value) {
      byCategory.putIfAbsent(product.categoryId, () => []).add(product);
    }

    final categories =
        byCategory.entries
            .map(
              (e) => CategorySpending(
                categoryId: e.key,
                total: e.value.fold(0.0, (sum, p) => sum + p.amountValue),
                itemCount: e.value.length,
              ),
            )
            .toList()
          ..sort((a, b) => b.total.compareTo(a.total));

    final total = entry.value.fold(0.0, (sum, p) => sum + p.amountValue);

    result.add(
      CurrencySpending(
        currency: entry.key,
        total: total,
        itemCount: entry.value.length,
        categories: categories,
      ),
    );
  }

  // TRY her zaman ilk sırada (baskın para birimi), gerisi alfabetik.
  result.sort((a, b) {
    if (a.currency == 'TRY') return -1;
    if (b.currency == 'TRY') return 1;
    return a.currency.compareTo(b.currency);
  });

  return result;
}

/// [products] içindeki satın alma yıllarının azalan (en yeni önce) sırayla
/// tekil listesi — yıl seçici çipleri için.
List<int> distinctPurchaseYears(List<Product> products) {
  final years = products.map((p) => p.purchaseDate.year).toSet().toList()
    ..sort((a, b) => b.compareTo(a));
  return years;
}
