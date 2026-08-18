import 'package:home_widget/home_widget.dart';

import '../models/home_widget_summary.dart';
import '../models/product.dart';

/// Android'de yüklüyse ana ekran widget'ını [Product] listesi her
/// değiştiğinde tazeler.
///
/// [NotificationService]/[AnalyticsService] ile aynı desen: gerçek
/// `home_widget` platform kanalı çağrıları enjekte edilebilir fonksiyonların
/// arkasına sarılmıştır (testler gerçek platform kanalına dokunmadan mantığı
/// doğrulayabilir) ve her çağrı kendi hatasını yutar — widget'ı
/// güncelleyemesek bile kasa akışı (ekranın kendisi) ASLA bundan etkilenmez.
/// Bilinen sınır (v1): yalnız Android'de native taraf var; iOS'ta
/// `home_widget` çağrıları hiçbir widget bulamadığı için sessizce no-op
/// döner (platforma özel dallanma YOK, iOS eklendiğinde bu servis
/// değişmeden çalışır — bkz. DURUM.md).
class HomeWidgetSyncService {
  final Future<bool?> Function(String id, String? data) _saveWidgetData;
  final Future<bool?> Function() _updateWidget;

  HomeWidgetSyncService({
    Future<bool?> Function(String id, String? data)? saveWidgetData,
    Future<bool?> Function()? updateWidget,
  }) : _saveWidgetData = saveWidgetData ?? _defaultSaveWidgetData,
       _updateWidget = updateWidget ?? _defaultUpdateWidget;

  static Future<bool?> _defaultSaveWidgetData(String id, String? data) {
    return HomeWidget.saveWidgetData<String>(id, data);
  }

  static Future<bool?> _defaultUpdateWidget() {
    return HomeWidget.updateWidget(
      // Android tarafı sınıf adı — bkz.
      // android/app/src/main/kotlin/com/kirpictures/muhur/MuhurWidgetProvider.kt.
      // `iOSName` bilerek verilmedi: iOS widget'ı henüz yok, eklenince tek
      // satır eklenir.
      androidName: 'MuhurWidgetProvider',
      qualifiedAndroidName: 'com.kirpictures.muhur.MuhurWidgetProvider',
    );
  }

  /// [products] güncel kasa listesi (zaten aktif-durum filtrelenmiş —
  /// bkz. [HomeWidgetSummary.fromProducts]). [defaultMaintenanceName]
  /// çağıran ekranın `AppLocalizations`'tan okuduğu yerelleştirilmiş
  /// varsayılan bakım adı.
  Future<void> sync(
    List<Product> products, {
    required String defaultMaintenanceName,
  }) async {
    try {
      final summary = HomeWidgetSummary.fromProducts(
        products,
        defaultMaintenanceName: defaultMaintenanceName,
      );
      for (final entry in summary.toWidgetData().entries) {
        await _saveWidgetData(entry.key, entry.value);
      }
      await _updateWidget();
    } catch (_) {
      // Widget güncellemesi başarısız olsa da (ör. widget hiç eklenmemiş,
      // platform kanalı yok/test ortamı) kasa ekranı akışı bozulmamalı.
    }
  }
}
