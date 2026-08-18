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

/// Ürüne bağlı, ADLANDIRILMIŞ bir periyodik bakım hatırlatıcısı — bir üründe
/// birden fazla olabilir (ör. araba: "Muayene · 24 ay", "Kasko · 12 ay",
/// "Bakım · 12 ay"). Firestore'da ürün belgesinin içinde
/// `maintenanceReminders` dizisi olarak saklanır (ayrı alt koleksiyon DEĞİL:
/// liste küçük ve sınırlı — bkz. [Product.maxMaintenanceReminders] — ürünle
/// atomik yazılır, sunucudaki mevcut `onProductWritten` trigger'ı ek trigger
/// gerekmeden tetiklenir ve `users/{uid}/**` owner-only güvenlik kuralı
/// değişmeden geçerli kalır).
class MaintenanceReminder {
  final String id;

  /// Kullanıcının verdiği ad ("Muayene", "Kombi bakımı"...). Boş string,
  /// eski tek-aralıklı kayıttan taşınan adsız hatırlatıcıyı temsil eder —
  /// arayüz bu durumda yerelleştirilmiş varsayılan adı
  /// (maintenanceDefaultReminderName) gösterir; sunucu da boş adda eski
  /// genel bildirim metnini kullanır (davranış korunumu).
  final String name;

  final int intervalMonths;

  /// En son yapıldığı tarih; `null` = hiç yapılmadı (sonraki tarih satın
  /// alma tarihinden hesaplanır — bkz. [nextDate]).
  final DateTime? lastDoneAt;

  const MaintenanceReminder({
    required this.id,
    required this.name,
    required this.intervalMonths,
    this.lastDoneAt,
  });

  /// Bir sonraki bakım tarihi — [Product.computeNextMaintenanceDate] ile aynı
  /// kural (taban: [lastDoneAt] ?? [purchaseDate], ay sonu kırpılır).
  DateTime nextDate(DateTime purchaseDate) =>
      Product.computeNextMaintenanceDate(
        purchaseDate: purchaseDate,
        maintenanceIntervalMonths: intervalMonths,
        lastMaintenanceAt: lastDoneAt,
      )!;

  MaintenanceReminder copyWith({
    String? id,
    String? name,
    int? intervalMonths,
    DateTime? lastDoneAt,
    bool clearLastDoneAt = false,
  }) {
    return MaintenanceReminder(
      id: id ?? this.id,
      name: name ?? this.name,
      intervalMonths: intervalMonths ?? this.intervalMonths,
      lastDoneAt: clearLastDoneAt ? null : (lastDoneAt ?? this.lastDoneAt),
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'intervalMonths': intervalMonths,
    'lastDoneAt': lastDoneAt?.toIso8601String(),
  };

  /// Geçersiz girdide (aralık pozitif tamsayı değil, tarih bozuk) `null`
  /// döner — bozuk tek bir dizi elemanı ürünün tamamının okunmasını
  /// ENGELLEMEMELİ (fromMap çağıran taraf null'ları eler).
  static MaintenanceReminder? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final interval = raw['intervalMonths'];
    if (interval is! int || interval <= 0) return null;
    DateTime? lastDoneAt;
    final lastDoneRaw = raw['lastDoneAt'];
    if (lastDoneRaw is String) {
      lastDoneAt = DateTime.tryParse(lastDoneRaw);
      if (lastDoneAt == null) return null;
    }
    return MaintenanceReminder(
      id: raw['id'] is String ? raw['id'] as String : '',
      name: raw['name'] is String ? raw['name'] as String : '',
      intervalMonths: interval,
      lastDoneAt: lastDoneAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MaintenanceReminder &&
      other.id == id &&
      other.name == name &&
      other.intervalMonths == intervalMonths &&
      other.lastDoneAt == lastDoneAt;

  @override
  int get hashCode => Object.hash(id, name, intervalMonths, lastDoneAt);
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

  /// Ürünün adlandırılmış periyodik bakım hatırlatıcıları. Boş liste = bakım
  /// hatırlatıcısı yok (varsayılan). ESKİ tek-aralıklı şema
  /// (`maintenanceIntervalMonths` + `lastMaintenanceAt`) [fromMap] içinde
  /// okuma anında bu listeye taşınır (adı boş tek kayıt) — var olan ürünler
  /// hiçbir toplu migration gerekmeden çalışmaya devam eder; ilk yazımda
  /// belge yeni şemaya döner ([toMap] eski alanları null tombstone yazar).
  /// Garanti alanlarından (warrantyMonths) tamamen bağımsızdır.
  final List<MaintenanceReminder> maintenanceReminders;

  /// Bir üründeki hatırlatıcı sayısı üst sınırı — istemci arayüzü bunu
  /// aşan ekleme sunmaz; sunucu tarafı da aynı sınırı bağımsızca uygular
  /// (functions/src/maintenanceNotifications.ts, MAX_MAINTENANCE_REMINDERS)
  /// ki kurcalanmış bir istemci sınırsız bildirim belgesi ürettiremesin.
  static const int maxMaintenanceReminders = 10;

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
    this.maintenanceReminders = const [],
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

  /// Bir hatırlatıcının bir sonraki bakım tarihi ([MaintenanceReminder.nextDate]
  /// bunu çağırır). Aralık `null` ise `null` döner. Taban tarih:
  /// `lastMaintenanceAt` varsa ondan, hiç bakım yapılmadıysa
  /// [purchaseDate]'ten başlar. Arayüz katmanında henüz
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
    List<MaintenanceReminder>? maintenanceReminders,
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
      maintenanceReminders: maintenanceReminders ?? this.maintenanceReminders,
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
      // İstemci UI'ı zaten [maxMaintenanceReminders]'ı aşan ekleme sunmuyor,
      // ama savunma amaçlı burada da kırpılır — aksi halde sunucu tarafı
      // (extractMaintenanceReminders) sessizce kırpardı ve istemci farkı
      // hiç göremezdi (maliyet riski yok, yalnız öngörülebilirlik).
      'maintenanceReminders': maintenanceReminders
          .take(maxMaintenanceReminders)
          .map((r) => r.toMap())
          .toList(),
      // ESKİ tek-aralıklı şemanın tombstone'ları: tam yazımda (`.set()`)
      // belgede kalmış eski değerleri açıkça null'a çeker — okuma tarafı
      // `maintenanceReminders` anahtarı VARSA yalnız onu dinler (bkz.
      // fromMap), böylece iki şema arasında çelişki oluşamaz.
      'maintenanceIntervalMonths': null,
      'lastMaintenanceAt': null,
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
      maintenanceReminders: _parseMaintenanceReminders(map),
      createdAt: DateTime.parse(map['createdAt'] as String),
      updatedAt: DateTime.parse(map['updatedAt'] as String),
    );
  }

  /// Bakım hatırlatıcılarını okur — GERİYE DÖNÜK UYUMLU:
  /// 1. `maintenanceReminders` anahtarı bir listeyse (boş olsa bile) tek
  ///    doğruluk kaynağı ODUR; eski alanlar tamamen yok sayılır. Bozuk dizi
  ///    elemanları tek tek elenir, ürünün okunmasını engellemez.
  /// 2. Anahtar hiç yoksa ESKİ şemaya bakılır: `maintenanceIntervalMonths`
  ///    pozitifse adı boş TEK hatırlatıcıya çevrilir (id `legacy`), son bakım
  ///    tarihi `lastMaintenanceAt`tan taşınır. Alanlar eski kayıtlardaki gibi
  ///    hiç yoksa/null ise liste boş kalır — davranış bugünkünün aynısı.
  /// Sunucu tarafı aynı önceliği bağımsızca uygular
  /// (functions/src/maintenanceNotifications.ts, extractMaintenanceReminders).
  static List<MaintenanceReminder> _parseMaintenanceReminders(
    Map<String, dynamic> map,
  ) {
    final raw = map['maintenanceReminders'];
    if (raw is List) {
      return raw
          .map(MaintenanceReminder.tryParse)
          .whereType<MaintenanceReminder>()
          .take(maxMaintenanceReminders)
          .toList();
    }
    final legacyInterval = map['maintenanceIntervalMonths'];
    if (legacyInterval is int && legacyInterval > 0) {
      final legacyLastRaw = map['lastMaintenanceAt'];
      return [
        MaintenanceReminder(
          id: 'legacy',
          name: '',
          intervalMonths: legacyInterval,
          lastDoneAt: legacyLastRaw is String
              ? DateTime.tryParse(legacyLastRaw)
              : null,
        ),
      ];
    }
    return const [];
  }
}
