/// `parseReceipt` Cloud Function'ının döndürdüğü yapılandırılmış sonucu
/// temsil eder. Alan adları fonksiyonun JSON şemasıyla birebir eşleşir
/// (functions/src/schema.ts).
library;

/// Belgenin türü — fatura/fiş dışı bir belgeyse [notAReceipt] döner.
enum ReceiptDocumentType {
  invoice,
  receipt,
  eInvoice,
  notAReceipt;

  static ReceiptDocumentType fromKey(String? key) {
    switch (key) {
      case 'invoice':
        return ReceiptDocumentType.invoice;
      case 'e_invoice':
        return ReceiptDocumentType.eInvoice;
      case 'not_a_receipt':
        return ReceiptDocumentType.notAReceipt;
      case 'receipt':
      default:
        return ReceiptDocumentType.receipt;
    }
  }
}

double _toDouble(Object? value) {
  if (value == null) return 0;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString()) ?? 0;
}

double? _toNullableDouble(Object? value) {
  if (value == null) return null;
  return _toDouble(value);
}

int? _toNullableInt(Object? value) {
  if (value == null) return null;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString());
}

/// Bir `Map`'in anahtarlarını Dart tarafında güvenle okunabilir hale getirir
/// — platform kanalından gelen sonuçlar `Map<Object?, Object?>` olabilir.
Map<String, dynamic> _asStringMap(Object? value) {
  if (value is Map) {
    return value.map((key, v) => MapEntry(key.toString(), v));
  }
  return const {};
}

class ParsedReceiptProduct {
  final String? name;
  final String? brand;
  final String? model;
  final String? serialNumber;

  const ParsedReceiptProduct({
    this.name,
    this.brand,
    this.model,
    this.serialNumber,
  });

  factory ParsedReceiptProduct.fromMap(Map<String, dynamic> map) {
    return ParsedReceiptProduct(
      name: map['name'] as String?,
      brand: map['brand'] as String?,
      model: map['model'] as String?,
      serialNumber: map['serial_number'] as String?,
    );
  }
}

class ParsedReceiptOtherItem {
  final String name;
  final double amount;

  const ParsedReceiptOtherItem({required this.name, required this.amount});

  factory ParsedReceiptOtherItem.fromMap(Map<String, dynamic> map) {
    return ParsedReceiptOtherItem(
      name: map['name'] as String? ?? '',
      amount: _toDouble(map['amount']),
    );
  }
}

/// Her alan için 0-1 arası model güveni. < 0.7 olan alanlar AI Onay
/// ekranında amber kenarlıkla vurgulanır.
class ParsedReceiptConfidence {
  final double store;
  final double productName;
  final double purchaseDate;
  final double totalAmount;

  const ParsedReceiptConfidence({
    required this.store,
    required this.productName,
    required this.purchaseDate,
    required this.totalAmount,
  });

  factory ParsedReceiptConfidence.fromMap(Map<String, dynamic> map) {
    return ParsedReceiptConfidence(
      store: _toDouble(map['store']),
      productName: _toDouble(map['product_name']),
      purchaseDate: _toDouble(map['purchase_date']),
      totalAmount: _toDouble(map['total_amount']),
    );
  }
}

class ParsedReceipt {
  final ReceiptDocumentType documentType;
  final String? store;
  final ParsedReceiptProduct product;
  final DateTime? purchaseDate;
  final double? totalAmount;
  final String? currency;
  final int? warrantyMonths;
  final String category;
  final List<ParsedReceiptOtherItem> otherItems;
  final ParsedReceiptConfidence confidence;

  /// Sonucu üreten model — "Fatura okundu — {model}" şeridinde gösterilir.
  final String model;

  const ParsedReceipt({
    required this.documentType,
    this.store,
    required this.product,
    this.purchaseDate,
    this.totalAmount,
    this.currency,
    this.warrantyMonths,
    required this.category,
    required this.otherItems,
    required this.confidence,
    required this.model,
  });

  factory ParsedReceipt.fromMap(Map<String, dynamic> map) {
    final rawDate = map['purchase_date'] as String?;
    return ParsedReceipt(
      documentType: ReceiptDocumentType.fromKey(
        map['document_type'] as String?,
      ),
      store: map['store'] as String?,
      product: ParsedReceiptProduct.fromMap(_asStringMap(map['product'])),
      purchaseDate: rawDate == null ? null : DateTime.tryParse(rawDate),
      totalAmount: _toNullableDouble(map['total_amount']),
      currency: map['currency'] as String?,
      warrantyMonths: _toNullableInt(map['warranty_months']),
      category: map['category'] as String? ?? 'other',
      otherItems: ((map['other_items'] as List?) ?? const [])
          .map((e) => ParsedReceiptOtherItem.fromMap(_asStringMap(e)))
          .toList(),
      confidence: ParsedReceiptConfidence.fromMap(
        _asStringMap(map['confidence']),
      ),
      model: map['model'] as String? ?? '',
    );
  }
}
