import 'package:flutter/foundation.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

/// RevenueCat Android genel (public) SDK anahtarı.
///
/// RevenueCat panelindeki "Mühür (Play Store)" uygulamasının public SDK
/// anahtarı (19 Ağu 2026'da bağlandı). Gizli bir sır DEĞİLDİR — istemci
/// koduna gömülmesi tasarım gereğidir; satın alma doğrulaması sunucu
/// tarafında Play service account ile yapılır.
///
/// NOT: Play service account bağlantısı ve abonelik ürünleri henüz
/// tamamlanmadı; SDK başlatılıyor ama hiçbir entitlement dönmediği için
/// `isPro` pratikte `false` kalmaya devam ediyor.
const String _revenueCatAndroidApiKey = 'goog_rTPHWinqJMxsIldOIyjqzvQttuj';

/// RevenueCat/Play Billing entegrasyonunun ince kabuğu.
///
/// Amaç şu an TAM satın alma akışı değil: `purchases_flutter` paketinin
/// Android native bağımlılığı APK manifestine `com.android.vending.BILLING`
/// iznini otomatik kazandırır — Play Console'da abonelik ürünü açabilmek
/// için önce bu izin gerekiyor. Gerçek key gelene kadar bu sınıf sessizce
/// hiçbir şey yapmaz.
class RevenueCatService {
  const RevenueCatService();

  bool get _isConfigured => _revenueCatAndroidApiKey.isNotEmpty;

  /// Uygulama açılışında bir kez çağrılır. Key boşsa (henüz bağlanmadıysa)
  /// hiçbir şey yapmadan sessizce döner — `Purchases.configure` çağrılmaz,
  /// hata fırlatılmaz.
  Future<void> configure() async {
    if (!_isConfigured) return;
    try {
      await Purchases.configure(
        PurchasesConfiguration(_revenueCatAndroidApiKey),
      );
    } catch (error, stack) {
      // Açılışı asla bloklamaz/çökertmez — Pro durumu yalnız `false`'a düşer.
      debugPrint('RevenueCatService.configure hata: $error\n$stack');
    }
  }

  /// Kullanıcının verilen entitlement'a (varsayılan `pro`) sahip olup
  /// olmadığını döner. Key boşken (SDK configure edilmemişken)
  /// `Purchases.getCustomerInfo()` hiç çağrılmaz — configure edilmemiş SDK'da
  /// bu çağrı hata fırlatır. Ağ/SDK hatası olursa da uygulama çökmesin diye
  /// `false`'a düşülür.
  Future<bool> checkIsPro({String entitlementId = 'pro'}) async {
    if (!_isConfigured) return false;
    try {
      final info = await Purchases.getCustomerInfo();
      return info.entitlements.active.containsKey(entitlementId);
    } catch (error, stack) {
      debugPrint('RevenueCatService.checkIsPro hata: $error\n$stack');
      return false;
    }
  }
}
