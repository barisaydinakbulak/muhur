import 'package:flutter/foundation.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

/// RevenueCat Android genel (public) SDK anahtarı.
///
/// **BOŞ** — RevenueCat panelinde Android app + Play service account
/// bağlantısı tamamlanınca buraya gerçek public SDK key gelecek (RevenueCat
/// panelinden alınır, gizli bir sır değildir, istemci koduna gömülmesi
/// normaldir). Key boş kaldığı sürece [RevenueCatService] SDK'yı hiç
/// başlatmaz, uygulamanın geri kalanı bugünkü gibi çalışmaya devam eder.
const String _revenueCatAndroidApiKey = '';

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
