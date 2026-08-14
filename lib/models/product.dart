/// Garanti süresinin nasıl belirlendiğini gösterir.
enum WarrantySource {
  ai,
  user,
  defaults;

  String get key => name;

  static WarrantySource fromKey(String? key) {
    return WarrantySource.values.firstWhere(
      (v) => v.key == key,
      orElse: () => WarrantySource.defaults,
    );
  }
}

/// Ürünün kasa durumu.
enum ProductStatus {
  active,
  archived;

  String get key => name;

  static ProductStatus fromKey(String? key) {
    return ProductStatus.values.firstWhere(
      (v) => v.key == key,
      orElse: () => ProductStatus.active,
    );
  }
}

/// Kasadaki bir ürünü/faturayı temsil eder.
class Product {
  final String id;
  final String name;
  final String? brand;
  final String? model;
  final String? serialNumber;
  final String store;
  final String categoryId;
  final DateTime purchaseDate;
  final double amountValue;
  final String amountCurrency;
  final int warrantyMonths;
  final WarrantySource warrantySource;
  final String? receiptStoragePath;
  final String? receiptMimeType;
  final ProductStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Product({
    required this.id,
    required this.name,
    this.brand,
    this.model,
    this.serialNumber,
    required this.store,
    required this.categoryId,
    required this.purchaseDate,
    required this.amountValue,
    this.amountCurrency = 'TRY',
    required this.warrantyMonths,
    this.warrantySource = WarrantySource.defaults,
    this.receiptStoragePath,
    this.receiptMimeType,
    this.status = ProductStatus.active,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Garantinin bittiği tarih: satın alma tarihi + [warrantyMonths] ay.
  DateTime get warrantyEndDate {
    final endYear =
        purchaseDate.year + ((purchaseDate.month - 1 + warrantyMonths) ~/ 12);
    final endMonth = ((purchaseDate.month - 1 + warrantyMonths) % 12) + 1;
    final lastDayOfEndMonth = DateTime(endYear, endMonth + 1, 0).day;
    final endDay = purchaseDate.day > lastDayOfEndMonth
        ? lastDayOfEndMonth
        : purchaseDate.day;
    return DateTime(
      endYear,
      endMonth,
      endDay,
      purchaseDate.hour,
      purchaseDate.minute,
      purchaseDate.second,
      purchaseDate.millisecond,
      purchaseDate.microsecond,
    );
  }

  /// Garanti bitimine kalan gün sayısı; süre dolmuşsa negatif olabilir.
  int get remainingWarrantyDays {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final end = warrantyEndDate;
    final endDay = DateTime(end.year, end.month, end.day);
    return endDay.difference(today).inDays;
  }

  /// Garanti süresi hâlâ geçerli mi.
  bool get isUnderWarranty => remainingWarrantyDays >= 0;

  Product copyWith({
    String? id,
    String? name,
    String? brand,
    String? model,
    String? serialNumber,
    String? store,
    String? categoryId,
    DateTime? purchaseDate,
    double? amountValue,
    String? amountCurrency,
    int? warrantyMonths,
    WarrantySource? warrantySource,
    String? receiptStoragePath,
    String? receiptMimeType,
    ProductStatus? status,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Product(
      id: id ?? this.id,
      name: name ?? this.name,
      brand: brand ?? this.brand,
      model: model ?? this.model,
      serialNumber: serialNumber ?? this.serialNumber,
      store: store ?? this.store,
      categoryId: categoryId ?? this.categoryId,
      purchaseDate: purchaseDate ?? this.purchaseDate,
      amountValue: amountValue ?? this.amountValue,
      amountCurrency: amountCurrency ?? this.amountCurrency,
      warrantyMonths: warrantyMonths ?? this.warrantyMonths,
      warrantySource: warrantySource ?? this.warrantySource,
      receiptStoragePath: receiptStoragePath ?? this.receiptStoragePath,
      receiptMimeType: receiptMimeType ?? this.receiptMimeType,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Firestore uyumlu Map çıktısı (tarihler ISO 8601 string olarak saklanır).
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'brand': brand,
      'model': model,
      'serialNumber': serialNumber,
      'store': store,
      'categoryId': categoryId,
      'purchaseDate': purchaseDate.toIso8601String(),
      'amountValue': amountValue,
      'amountCurrency': amountCurrency,
      'warrantyMonths': warrantyMonths,
      'warrantySource': warrantySource.key,
      'receiptStoragePath': receiptStoragePath,
      'receiptMimeType': receiptMimeType,
      'status': status.key,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory Product.fromMap(Map<String, dynamic> map) {
    return Product(
      id: map['id'] as String,
      name: map['name'] as String,
      brand: map['brand'] as String?,
      model: map['model'] as String?,
      serialNumber: map['serialNumber'] as String?,
      store: map['store'] as String,
      categoryId: map['categoryId'] as String,
      purchaseDate: DateTime.parse(map['purchaseDate'] as String),
      amountValue: (map['amountValue'] as num).toDouble(),
      amountCurrency: map['amountCurrency'] as String? ?? 'TRY',
      warrantyMonths: map['warrantyMonths'] as int,
      warrantySource: WarrantySource.fromKey(map['warrantySource'] as String?),
      receiptStoragePath: map['receiptStoragePath'] as String?,
      receiptMimeType: map['receiptMimeType'] as String?,
      status: ProductStatus.fromKey(map['status'] as String?),
      createdAt: DateTime.parse(map['createdAt'] as String),
      updatedAt: DateTime.parse(map['updatedAt'] as String),
    );
  }
}
