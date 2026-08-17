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

/// Garanti bildirimlerinin (60/30/7 gün kala) hangilerinin açık olduğu.
/// Eksik/`null` alanlar varsayılan olarak açık kabul edilir — hem burada hem
/// sunucu tarafında (functions/src/notifications.ts) aynı kural geçerlidir.
class NotificationPrefs {
  final bool notify60;
  final bool notify30;
  final bool notify7;

  const NotificationPrefs({
    this.notify60 = true,
    this.notify30 = true,
    this.notify7 = true,
  });

  NotificationPrefs copyWith({bool? notify60, bool? notify30, bool? notify7}) {
    return NotificationPrefs(
      notify60: notify60 ?? this.notify60,
      notify30: notify30 ?? this.notify30,
      notify7: notify7 ?? this.notify7,
    );
  }

  /// Sunucu (functions/src/notifications.ts) ile aynı anahtar adlarını kullanır.
  Map<String, dynamic> toMap() => {
    'd60': notify60,
    'd30': notify30,
    'd7': notify7,
  };

  factory NotificationPrefs.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const NotificationPrefs();
    return NotificationPrefs(
      notify60: map['d60'] as bool? ?? true,
      notify30: map['d30'] as bool? ?? true,
      notify7: map['d7'] as bool? ?? true,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is NotificationPrefs &&
      other.notify60 == notify60 &&
      other.notify30 == notify30 &&
      other.notify7 == notify7;

  @override
  int get hashCode => Object.hash(notify60, notify30, notify7);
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
  final NotificationPrefs notificationPrefs;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Periyodik bakım aralığı (ay). `null` = bakım hatırlatıcısı KAPALI
  /// (varsayılan — eski kayıtlarda bu alan hiç yoktur, [fromMap] `null`
  /// üretir). Kombi bakımı, araç muayenesi gibi TEKRARLAYAN hatırlatmalar
  /// için; garanti alanlarından (warrantyMonths) tamamen bağımsızdır.
  final int? maintenanceIntervalMonths;

  /// En son bakımın yapıldığı tarih — "Bakımı bugün yaptırdım" eylemiyle
  /// güncellenir. `null` ise (bakım açıldı ama hiç yapılmadı) sonraki bakım
  /// tarihi [purchaseDate] baz alınarak hesaplanır (bkz. [nextMaintenanceDate]).
  final DateTime? lastMaintenanceAt;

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
    this.notificationPrefs = const NotificationPrefs(),
    this.maintenanceIntervalMonths,
    this.lastMaintenanceAt,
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

  /// Bir sonraki periyodik bakım tarihi. [maintenanceIntervalMonths] `null`
  /// ise (bakım kapalı) `null` döner. Taban tarih: [lastMaintenanceAt]
  /// varsa ondan, hiç bakım yapılmadıysa [purchaseDate]'ten başlar.
  DateTime? get nextMaintenanceDate => Product.computeNextMaintenanceDate(
    purchaseDate: purchaseDate,
    maintenanceIntervalMonths: maintenanceIntervalMonths,
    lastMaintenanceAt: lastMaintenanceAt,
  );

  /// [nextMaintenanceDate] ile aynı hesap — arayüz katmanında henüz
  /// kaydedilmemiş (kullanıcının seçtiği ama repository'ye yazılmayı
  /// bekleyen) aralık/son-bakım değerleriyle önizleme yapabilmek için ayrı
  /// bir `Product` örneği kurmaya gerek kalmadan statik olarak çağrılabilir.
  static DateTime? computeNextMaintenanceDate({
    required DateTime purchaseDate,
    required int? maintenanceIntervalMonths,
    required DateTime? lastMaintenanceAt,
  }) {
    final interval = maintenanceIntervalMonths;
    if (interval == null) return null;
    return _addMonthsClamped(lastMaintenanceAt ?? purchaseDate, interval);
  }

  /// [months] ay ekler; hedef ayda böyle bir gün yoksa (örn. 31 Ocak + 1 ay)
  /// o ayın son gününe kırpar — [warrantyEndDate] ile AYNI ay-sonu kuralı
  /// (periyodik bakım tarihi hesabı için eklendi; `warrantyEndDate`'in
  /// kendi gövdesi DEĞİŞTİRİLMEDİ, bu ayrı/yeni bir yardımcıdır).
  static DateTime _addMonthsClamped(DateTime date, int months) {
    final endYear = date.year + ((date.month - 1 + months) ~/ 12);
    final endMonth = ((date.month - 1 + months) % 12) + 1;
    final lastDayOfEndMonth = DateTime(endYear, endMonth + 1, 0).day;
    final endDay = date.day > lastDayOfEndMonth ? lastDayOfEndMonth : date.day;
    return DateTime(
      endYear,
      endMonth,
      endDay,
      date.hour,
      date.minute,
      date.second,
      date.millisecond,
      date.microsecond,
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
    NotificationPrefs? notificationPrefs,
    int? maintenanceIntervalMonths,
    DateTime? lastMaintenanceAt,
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
      notificationPrefs: notificationPrefs ?? this.notificationPrefs,
      maintenanceIntervalMonths:
          maintenanceIntervalMonths ?? this.maintenanceIntervalMonths,
      lastMaintenanceAt: lastMaintenanceAt ?? this.lastMaintenanceAt,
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
      'notificationPrefs': notificationPrefs.toMap(),
      'maintenanceIntervalMonths': maintenanceIntervalMonths,
      'lastMaintenanceAt': lastMaintenanceAt?.toIso8601String(),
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
      notificationPrefs: NotificationPrefs.fromMap(
        map['notificationPrefs'] as Map<String, dynamic>?,
      ),
      // İkisi de opsiyonel: eski kayıtlarda (bu alanlar eklenmeden önce
      // oluşturulmuş) anahtarlar hiç yok — `map['...']` `null` döner, `as
      // int?`/koşullu parse null'a düşer, hata FIRLATMAZ.
      maintenanceIntervalMonths: map['maintenanceIntervalMonths'] as int?,
      lastMaintenanceAt: map['lastMaintenanceAt'] != null
          ? DateTime.parse(map['lastMaintenanceAt'] as String)
          : null,
      createdAt: DateTime.parse(map['createdAt'] as String),
      updatedAt: DateTime.parse(map['updatedAt'] as String),
    );
  }
}
