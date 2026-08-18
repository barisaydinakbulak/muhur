import 'product.dart';

/// Android ana ekran widget'ının hangi görünümü göstereceği.
enum HomeWidgetVaultState {
  /// Kasada garanti süresi hâlâ dolmamış (>= 0 gün) en az bir ürün var —
  /// [HomeWidgetSummary.productName]/[HomeWidgetSummary.remainingWarrantyDays]
  /// doludur.
  hasWarranty,

  /// Kasada ürün var ama hiçbirinin garantisi aktif değil (hepsi dolmuş).
  noActiveWarranty,

  /// Kasa tamamen boş.
  emptyVault,
}

/// Native Android ana ekran widget'ına yazılacak özet — kasadaki EN YAKIN
/// biten garanti (+ varsa tüm ürünler arasındaki en yakın bakım
/// hatırlatıcısı).
///
/// **Kişisel veri minimizasyonu (bilinçli tasarım kararı):** widget yalnız
/// gösterilecek en dar alan kümesini taşır — ürün adı ve kalan gün sayısı
/// (+ bakım adı/günü). Tutar, fatura/belge yolu, seri no, uid gibi hiçbir
/// alan BURADA yok ve widget storage'a hiç yazılmaz (bkz. [toWidgetData]).
/// Ürün id'si de YOK: widget'a dokununca yalnız uygulamanın ana ekranı
/// açılır (bkz. DURUM.md karar notu — ürün detayına derin bağlantı v1
/// kapsamı dışında bırakıldı), bu yüzden bir tanımlayıcıya hiç gerek yok.
///
/// [watchProducts]'ın döndürdüğü listenin zaten yalnız `status: active`
/// ürünleri içerdiği varsayılır (bkz. `FirestoreProductRepository`) —
/// burada ayrıca durum filtresi uygulanmaz.
class HomeWidgetSummary {
  final HomeWidgetVaultState state;
  final String? productName;
  final int? remainingWarrantyDays;
  final String? maintenanceName;
  final int? maintenanceRemainingDays;

  const HomeWidgetSummary._({
    required this.state,
    this.productName,
    this.remainingWarrantyDays,
    this.maintenanceName,
    this.maintenanceRemainingDays,
  });

  /// [products] kasadaki (zaten aktif-durum filtrelenmiş) ürün listesi.
  ///
  /// [defaultMaintenanceName], kullanıcının adlandırmadığı (boş ad) eski
  /// tek-aralıklı bakım kayıtları için gösterilecek yerelleştirilmiş
  /// varsayılan ad — bkz. `AppLocalizations.maintenanceDefaultReminderName`.
  /// Bu fonksiyon l10n'a bağımlı olmasın diye ad çağıran taraftan (ekran,
  /// `BuildContext` erişimi olan yerde) enjekte edilir.
  ///
  /// [now], testlerde bakım tarihi karşılaştırması için sabitlenebilir;
  /// verilmezse [DateTime.now] kullanılır. Garanti tarafı
  /// [Product.remainingWarrantyDays] üzerinden gerçek "şimdi"yi kullanır
  /// (enjekte edilemez) — testler bunun yerine [Product.purchaseDate]'i
  /// `DateTime.now()`'a göreli kurar (bkz. test dosyası).
  factory HomeWidgetSummary.fromProducts(
    List<Product> products, {
    required String defaultMaintenanceName,
    DateTime? now,
  }) {
    if (products.isEmpty) {
      return const HomeWidgetSummary._(state: HomeWidgetVaultState.emptyVault);
    }

    Product? nearestWarranty;
    for (final product in products) {
      if (product.remainingWarrantyDays < 0) continue;
      if (nearestWarranty == null ||
          product.remainingWarrantyDays <
              nearestWarranty.remainingWarrantyDays) {
        nearestWarranty = product;
      }
    }

    String? maintenanceName;
    int? maintenanceDays;
    final today = _startOfDay(now ?? DateTime.now());
    for (final product in products) {
      for (final reminder in product.maintenanceReminders) {
        final nextDate = _startOfDay(reminder.nextDate(product.purchaseDate));
        final daysUntil = nextDate.difference(today).inDays;
        if (daysUntil < 0) continue;
        if (maintenanceDays == null || daysUntil < maintenanceDays) {
          maintenanceDays = daysUntil;
          maintenanceName = reminder.name.isEmpty
              ? defaultMaintenanceName
              : reminder.name;
        }
      }
    }

    if (nearestWarranty == null) {
      return HomeWidgetSummary._(
        state: HomeWidgetVaultState.noActiveWarranty,
        maintenanceName: maintenanceName,
        maintenanceRemainingDays: maintenanceDays,
      );
    }

    return HomeWidgetSummary._(
      state: HomeWidgetVaultState.hasWarranty,
      productName: nearestWarranty.name,
      remainingWarrantyDays: nearestWarranty.remainingWarrantyDays,
      maintenanceName: maintenanceName,
      maintenanceRemainingDays: maintenanceDays,
    );
  }

  static DateTime _startOfDay(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  /// `home_widget` paketinin `saveWidgetData` çağrılarına verilecek
  /// anahtar/değer çiftleri — tamamı String (native tarafta ayrıştırılır).
  /// Kullanılmayan alanlar boş string / "-1" ile YAZILIR (silinmez) ki eski
  /// bir durumdan kalan veri widget'ta görünmeye devam etmesin.
  Map<String, String> toWidgetData() {
    return {
      keyState: switch (state) {
        HomeWidgetVaultState.hasWarranty => stateHasWarranty,
        HomeWidgetVaultState.noActiveWarranty => stateNoActiveWarranty,
        HomeWidgetVaultState.emptyVault => stateEmptyVault,
      },
      keyProductName: productName ?? '',
      keyRemainingWarrantyDays: '${remainingWarrantyDays ?? -1}',
      keyMaintenanceName: maintenanceName ?? '',
      keyMaintenanceRemainingDays: '${maintenanceRemainingDays ?? -1}',
    };
  }

  /// `home_widget` SharedPreferences anahtarları — Kotlin tarafındaki
  /// `MuhurWidgetProvider.kt` ile AYNI değerler olmalı.
  static const String keyState = 'muhur_widget_state';
  static const String keyProductName = 'muhur_widget_product_name';
  static const String keyRemainingWarrantyDays = 'muhur_widget_remaining_days';
  static const String keyMaintenanceName = 'muhur_widget_maintenance_name';
  static const String keyMaintenanceRemainingDays =
      'muhur_widget_maintenance_days';

  static const String stateHasWarranty = 'hasWarranty';
  static const String stateNoActiveWarranty = 'noActiveWarranty';
  static const String stateEmptyVault = 'emptyVault';
}
