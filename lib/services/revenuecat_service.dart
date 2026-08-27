import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart'
    show MissingPluginException, PlatformException;
import 'package:purchases_flutter/purchases_flutter.dart';

/// RevenueCat Android genel (public) SDK anahtarı.
///
/// RevenueCat panelindeki "Mühür (Play Store)" uygulamasının public SDK
/// anahtarı (19 Ağu 2026'da bağlandı). Gizli bir sır DEĞİLDİR — istemci
/// koduna gömülmesi tasarım gereğidir; satın alma doğrulaması sunucu
/// tarafında Play service account ile yapılır.
const String _revenueCatAndroidApiKey = 'goog_rTPHWinqJMxsIldOIyjqzvQttuj';

/// RevenueCat iOS genel (public) SDK anahtarı.
///
/// RevenueCat panelindeki "Mühür (App Store)" uygulamasının public SDK
/// anahtarı (28 Ağu 2026'da bağlandı). Android anahtarı gibi sır değildir;
/// doğrulama sunucu tarafında App Store in-app purchase key + app-specific
/// shared secret ile yapılır (ikisi de yalnız RevenueCat panelinde durur).
const String _revenueCatAppleApiKey = 'appl_WnrRHEaCrZNMaCTmmgPRPYoXXIc';

/// Çalışılan platformun public SDK anahtarı — tek karar noktası
/// (Takiply'deki `revenue_cat_config.dart` deseniyle aynı).
///
/// Birim test ortamı (macOS host) ve Android, Android anahtarına düşer;
/// yalnız gerçek iOS çalıştırması Apple anahtarını alır. `kIsWeb` koruması
/// web derlemesinde `Platform.isIOS`'un fırlatmasını engeller.
String get _revenueCatApiKey {
  if (!kIsWeb && Platform.isIOS) return _revenueCatAppleApiKey;
  return _revenueCatAndroidApiKey;
}

/// `default` offering'in aylık/yıllık paketleri (bkz. [RevenueCatService.getOfferings]).
///
/// Yalnız Play ürünü olan paketler burada yer alır — RevenueCat panelindeki
/// `$rc_lifetime` paketi yalnız Test Store'a bağlı (Play ürünü YOK), o yüzden
/// bilinçli olarak listelenmez.
class ProOfferings {
  final Package? monthly;
  final Package? annual;

  const ProOfferings({this.monthly, this.annual});

  bool get isEmpty => monthly == null && annual == null;
}

/// Aktif Pro aboneliğinin plan türü — paywall'ın "Pro zaten aktif" dallanması
/// için (bkz. [RevenueCatService.getActiveProPlan]).
enum ProPlanType { monthly, yearly }

/// Aktif "Mühür Pro" entitlement'ının hangi Play planına ait olduğu.
class ActiveProPlan {
  /// `null` = plan türü ayırt edilemedi (beklenmedik base plan kimliği).
  /// Çağıran bu durumda GÜVENLİ tarafa düşmeli: hiçbir satın alma/plan
  /// değişikliği butonu göstermemeli (çifte abonelik riskine karşı
  /// fail-closed), yalnız "Pro aktif" + Yönet sunmalı.
  final ProPlanType? planType;

  /// Play ürün kimliği, base plan eki OLMADAN (örn. `muhur_pro` —
  /// `muhur_pro:monthly` DEĞİL). Plan değişikliğinde
  /// [RevenueCatService.purchasePlanChange]'e `oldProductId` olarak geçilir;
  /// Play Billing eski satın almayı bu kimlikle arar (base plan ekiyle
  /// aranırsa bulunamaz ve akış hata ile durur).
  final String oldProductId;

  const ActiveProPlan({required this.planType, required this.oldProductId});
}

/// Aktif "Mühür Pro" entitlement'ının profil ekranında gösterilecek özeti —
/// bkz. [RevenueCatService.getProEntitlement]. `expirationDate` `null` olabilir
/// (RevenueCat ömür boyu/karşılığı olmayan bir giriş için bunu boş bırakır);
/// bu durumda profil ekranı yalnız "Pro aktif" gösterir, tarih vermez.
class ProEntitlementStatus {
  final DateTime? expirationDate;
  final bool willRenew;

  const ProEntitlementStatus({this.expirationDate, required this.willRenew});
}

/// RevenueCat/Play Billing entegrasyonunun ince kabuğu.
///
/// Panel tarafı tamamlandı: entitlement `Mühür Pro`, offering `default`,
/// paketler `$rc_monthly` → `muhur_pro:monthly` ve `$rc_annual` →
/// `muhur_pro:yearly`. `configure`/`checkIsPro`/`getOfferings`/
/// `restorePurchases` hiçbir zaman fırlatmaz — ağ/SDK hatasında güvenli
/// tarafa (null/boş/false) düşerler. [purchasePackage] tek istisna: kullanıcı
/// iptalini sessizce `false`'a düşürür ama GERÇEK hataları (ekran katmanının
/// hata/iptal ayrımı yapabilmesi için, bkz. o metodun yorumu) tekrar fırlatır
/// — çağıranı çökertmez çünkü çağıran (`pro_screen.dart`) her zaman
/// `try/catch` ile karşılar.
class RevenueCatService {
  const RevenueCatService();

  /// Pro entitlement kimliği — RevenueCat panelinde tanımlı, tek kaynak
  /// burası (boşluklu ve Türkçe karakterli, aynen böyle kullanılmalı).
  static const String entitlementId = 'Mühür Pro';

  bool get _isConfigured => _revenueCatApiKey.isNotEmpty;

  /// [configure] çağrısının tamamlanma anı — [syncIdentity] SDK henüz
  /// yapılandırılmadan `Purchases.logIn` çağırmasın diye bekletilir
  /// (configure açılışta `unawaited` koşar, auth dinleyicisi onu geçebilir).
  static Future<void>? _configureCompleted;

  /// Uygulama açılışında bir kez çağrılır. Key boşsa (henüz bağlanmadıysa)
  /// hiçbir şey yapmadan sessizce döner — `Purchases.configure` çağrılmaz,
  /// hata fırlatılmaz.
  Future<void> configure() async {
    if (!_isConfigured) return;
    final call = _doConfigure();
    _configureCompleted = call;
    await call;
  }

  Future<void> _doConfigure() async {
    try {
      await Purchases.configure(PurchasesConfiguration(_revenueCatApiKey));
    } catch (error, stack) {
      // Açılışı asla bloklamaz/çökertmez — Pro durumu yalnız `false`'a düşer.
      debugPrint('RevenueCatService.configure hata: $error\n$stack');
    }
  }

  /// RevenueCat kimliğini Firebase oturumuyla eşitler.
  ///
  /// [linkedUid]: kullanıcı Google'a bağlıysa Firebase uid'i; misafir
  /// (anonim) ya da oturum yoksa `null`. Firebase'in GEÇİCİ anonim uid'i
  /// RevenueCat'e bilinçli olarak YAZILMAZ — yazılsaydı misafirken yapılan
  /// bir satın alma o çöp uid'e kilitlenir, hesap geçişinde (farklı uid'e
  /// `logIn`) alias'lanmadan geride kalırdı. Misafirde RevenueCat kendi
  /// anonim kimliğinde bırakılır; Google'a bağlanınca yapılan `logIn`,
  /// RevenueCat'in anonim kimliğinde birikmiş olası satın almaları SDK
  /// davranışı gereği otomatik alias'lar — hiçbir satın alma kaybolmaz.
  ///
  /// [linkedUid] `null` iken RevenueCat'te kimlikli bir kullanıcı duruyorsa
  /// `logOut` çağrılır (yeni anonim kimlik açılır) — çıkış sonrası cihazı
  /// devralan misafir, önceki sahibin Pro'sunu önbellekten devralmasın.
  ///
  /// Kimlik gerçekten değiştiyse `true` döner (çağıran Pro önbelleğini
  /// tazelemeli); değişiklik yoksa ya da hata olursa `false`. Asla fırlatmaz.
  Future<bool> syncIdentity({required String? linkedUid}) async {
    if (!_isConfigured) return false;
    final configured = _configureCompleted;
    if (configured != null) await configured;
    try {
      final currentId = await Purchases.appUserID;
      if (linkedUid != null) {
        if (currentId == linkedUid) return false;
        await Purchases.logIn(linkedUid);
        return true;
      }
      final anonymous = await Purchases.isAnonymous;
      if (anonymous) return false;
      await Purchases.logOut();
      return true;
    } catch (error, stack) {
      debugPrint('RevenueCatService.syncIdentity hata: $error\n$stack');
      return false;
    }
  }

  /// Kullanıcının verilen entitlement'a (varsayılan [entitlementId]) sahip
  /// olup olmadığını döner. Key boşken (SDK configure edilmemişken)
  /// `Purchases.getCustomerInfo()` hiç çağrılmaz — configure edilmemiş
  /// SDK'da bu çağrı hata fırlatır. Ağ/SDK hatası olursa da uygulama
  /// çökmesin diye `false`'a düşülür.
  Future<bool> checkIsPro({
    String entitlementId = RevenueCatService.entitlementId,
  }) async {
    if (!_isConfigured) return false;
    try {
      final info = await Purchases.getCustomerInfo();
      return info.entitlements.active.containsKey(entitlementId);
    } catch (error, stack) {
      debugPrint('RevenueCatService.checkIsPro hata: $error\n$stack');
      return false;
    }
  }

  /// Aktif "Mühür Pro" entitlement'ının bitiş tarihini/yenilenme durumunu
  /// döner — profildeki "Pro aktif" satırı için. Entitlement aktif değilse
  /// ya da SDK configure edilmemişse `null` döner; asla fırlatmaz.
  Future<ProEntitlementStatus?> getProEntitlement({
    String entitlementId = RevenueCatService.entitlementId,
  }) async {
    if (!_isConfigured) return null;
    try {
      final info = await Purchases.getCustomerInfo();
      final entitlement = info.entitlements.active[entitlementId];
      if (entitlement == null) return null;
      final rawExpiration = entitlement.expirationDate;
      return ProEntitlementStatus(
        expirationDate: rawExpiration != null
            ? DateTime.tryParse(rawExpiration)
            : null,
        willRenew: entitlement.willRenew,
      );
    } catch (error, stack) {
      debugPrint('RevenueCatService.getProEntitlement hata: $error\n$stack');
      return null;
    }
  }

  /// Aktif "Mühür Pro" entitlement'ının hangi plana (aylık/yıllık) ait
  /// olduğunu döner. Entitlement aktif değilse, SDK configure edilmemişse
  /// ya da ağ/SDK hatası olursa `null` döner; asla fırlatmaz.
  ///
  /// Kaynak: `Purchases.getCustomerInfo()` →
  /// `entitlements.active[entitlementId]`. Paket kimlikleri panelde
  /// `muhur_pro:monthly` / `muhur_pro:yearly` (ürün `muhur_pro`, base plan
  /// `monthly`/`yearly`) — çözümleme mantığı için bkz. [parseActiveProPlan].
  Future<ActiveProPlan?> getActiveProPlan({
    String entitlementId = RevenueCatService.entitlementId,
  }) async {
    if (!_isConfigured) return null;
    try {
      final info = await Purchases.getCustomerInfo();
      final entitlement = info.entitlements.active[entitlementId];
      if (entitlement == null) return null;
      // Kalıcı teşhis satırı: plan geçişi sahada ters giderse RevenueCat'in
      // hangi kimlikleri döndürdüğü logcat'ten okunabilsin (PII içermez).
      debugPrint(
        'RevenueCatService.getActiveProPlan aktif entitlement: '
        'productIdentifier=${entitlement.productIdentifier} '
        'productPlanIdentifier=${entitlement.productPlanIdentifier} '
        'store=${entitlement.store} '
        'isSandbox=${entitlement.isSandbox}',
      );
      return parseActiveProPlan(
        productIdentifier: entitlement.productIdentifier,
        productPlanIdentifier: entitlement.productPlanIdentifier,
      );
    } catch (error, stack) {
      debugPrint('RevenueCatService.getActiveProPlan hata: $error\n$stack');
      return null;
    }
  }

  /// [getActiveProPlan]'ın saf çözümleme çekirdeği — birim testi için ayrık.
  ///
  /// RevenueCat sürümüne/mağazaya göre `productIdentifier` üç biçimde
  /// gelebilir:
  /// - Play: `muhur_pro:monthly` (base plan eki ürün kimliğinin içinde),
  /// - Play: yalnız `muhur_pro` + ayrı `productPlanIdentifier: 'monthly'`,
  /// - App Store: `com.kirpictures.muhur.pro.monthly` / `...pro.yearly`
  ///   (base plan kavramı yok, `productPlanIdentifier` hep `null`; plan türü
  ///   ürün kimliğinin `.monthly`/`.yearly` son ekinden okunur).
  ///
  /// Üçü de desteklenir; plan türü hiçbir kaynaktan okunamazsa ya da
  /// bilinmeyen bir değerse `planType` `null` kalır (çağıran fail-closed
  /// davranır). `oldProductId` yalnız Play plan değişikliğinde kullanılır —
  /// App Store'da aynı abonelik grubundaki diğer ürünü satın almak StoreKit
  /// tarafında zaten plan değişikliği sayılır, bu kimlik orada okunmaz.
  static ActiveProPlan parseActiveProPlan({
    required String productIdentifier,
    String? productPlanIdentifier,
  }) {
    final colon = productIdentifier.indexOf(':');
    final oldProductId = colon >= 0
        ? productIdentifier.substring(0, colon)
        : productIdentifier;
    final basePlan =
        productPlanIdentifier ??
        (colon >= 0
            ? productIdentifier.substring(colon + 1)
            : _appStorePlanSuffix(productIdentifier));
    final planType = switch (basePlan) {
      'monthly' => ProPlanType.monthly,
      'yearly' || 'annual' => ProPlanType.yearly,
      _ => null,
    };
    return ActiveProPlan(planType: planType, oldProductId: oldProductId);
  }

  /// App Store ürün kimliğinin (`com.kirpictures.muhur.pro.monthly` gibi)
  /// `.monthly`/`.yearly`/`.annual` son ekini base plan adına çevirir;
  /// eşleşme yoksa `null` (fail-closed). Nokta İÇEREN kimlik şartı,
  /// Play'in eksiz `muhur_pro` kimliğinin yanlışlıkla eşleşmesini önler.
  static String? _appStorePlanSuffix(String productIdentifier) {
    if (productIdentifier.endsWith('.monthly')) return 'monthly';
    if (productIdentifier.endsWith('.yearly')) return 'yearly';
    if (productIdentifier.endsWith('.annual')) return 'annual';
    return null;
  }

  /// `default` offering'in aylık/yıllık paketlerini döner. Offering
  /// yüklenemezse (ağ hatası, configure edilmemiş SDK, panelde offering
  /// yoksa) boş [ProOfferings] döner — çökertmez.
  Future<ProOfferings> getOfferings() async {
    if (!_isConfigured) return const ProOfferings();
    try {
      final offerings = await Purchases.getOfferings();
      final current = offerings.current;
      if (current == null) return const ProOfferings();
      return ProOfferings(monthly: current.monthly, annual: current.annual);
    } catch (error, stack) {
      debugPrint('RevenueCatService.getOfferings hata: $error\n$stack');
      return const ProOfferings();
    }
  }

  /// Verilen paketi satın alır, başarıda güncel `CustomerInfo`'dan
  /// [entitlementId]'in aktif olup olmadığını döner.
  ///
  /// Kullanıcı satın almayı iptal ederse (`purchaseCancelledError`) sessizce
  /// `false` döner — çağıran (bkz. `pro_screen.dart`) bunu sessizce ele alır.
  /// Diğer tüm hatalar (store sorunu, ağ, vb.) burada loglanır ve TEKRAR
  /// fırlatılır — bu, "iptal" ile "gerçek hata"yı çağıranın ayırt edip
  /// yalnız gerçek hatada bir SnackBar göstermesini sağlar; uygulamayı
  /// çökertmez çünkü çağıran her zaman bunu `try/catch` ile karşılar.
  Future<bool> purchasePackage(Package package) async {
    if (!_isConfigured) return false;
    try {
      // `purchasePackage` bu SDK sürümünde deprecated (`purchase(PurchaseParams)`
      // lehine) ama panelde tanımlı paket akışıyla en dolaysız eşleşen API bu —
      // bilinçli olarak kullanılıyor.
      // ignore: deprecated_member_use
      final result = await Purchases.purchasePackage(package);
      return result.customerInfo.entitlements.active.containsKey(entitlementId);
    } on PlatformException catch (error, stack) {
      final errorCode = PurchasesErrorHelper.getErrorCode(error);
      if (errorCode == PurchasesErrorCode.purchaseCancelledError) {
        return false;
      }
      // `errorCode` tek başına neden söylemez (ör. unknownError) — Play
      // Billing'in gerçek mesajı PlatformException'ın message/details
      // alanlarında taşınır, teşhis için birlikte loglanır.
      debugPrint(
        'RevenueCatService.purchasePackage hata: $errorCode '
        '(${error.message}; details=${error.details})\n$stack',
      );
      rethrow;
    } on MissingPluginException catch (error) {
      // Native taraf hiç yok (birim test ortamı ya da desteklenmeyen
      // platform) — "gerçek hata" değil, sessizce güvenli tarafa düş.
      debugPrint('RevenueCatService.purchasePackage kanal yok: $error');
      return false;
    } catch (error, stack) {
      debugPrint(
        'RevenueCatService.purchasePackage beklenmeyen hata: $error\n$stack',
      );
      rethrow;
    }
  }

  /// Mevcut aboneliği verilen pakete DEĞİŞTİRİR (aylık → yıllık geçişi) —
  /// [purchasePackage]'ten farkı: Play Billing'e bunun yeni/bağımsız bir
  /// abonelik değil bir PLAN DEĞİŞİKLİĞİ olduğu bildirilir
  /// (`StoreProductChangeInfo`), böylece kullanıcı iki ayrı abonelikten
  /// ÇİFTE ÖDEME yapamaz.
  ///
  /// Çifte ödeme riski nasıl kapalı (SDK kaynağından doğrulandı,
  /// purchases-android 10.16.1 `replaceOldPurchaseWithNewProduct`):
  /// - Eski satın alma cihazın aktif Play satın almaları içinde
  ///   [oldProductId] ile TAM eşleşme aranarak bulunur; bulunamazsa akış
  ///   HATA ile durur — yeni bağımsız abonelik ASLA açılmaz (fail-closed).
  /// - [StoreReplacementMode.withoutProration]: plan ANINDA değişir, yıllık
  ///   ücret ödenmiş aylık dönem BİTİNCE tahsil edilir — kullanıcı aynı
  ///   dönem için iki kez ödemez, ödediği aylık süreyi sonuna kadar kullanır.
  ///
  /// Replacement modu SEÇİMİ neden `withoutProration` (canlı cihazda
  /// kanıtlandı, 2026-08-20): aylık→yıllık geçiş AYNI Play ürününün
  /// (`muhur_pro`) base planları arasında. Play Billing, aynı ürünün
  /// `SubscriptionOption`'ları arasında geçişte `WITH_TIME_PRORATION`'ı
  /// REDDEDER — canlıda `DEVELOPER_ERROR: "Requested replacement mode is
  /// not supported for this request"` üretir (RevenueCat
  /// `GoogleReplacementMode.WITH_TIME_PRORATION` dokümanında da yazılı:
  /// "purchase will fail if this mode is used when switching between
  /// SubscriptionOptions of the same StoreProduct").
  /// `CHARGE_PRORATED_PRICE` de olmaz: yalnız birim-zaman fiyatı ARTAN
  /// geçişlerde geçerli; yıllıkta birim fiyat düşer. `DEFERRED` geçişi
  /// dönem sonuna erteler ("Yıllığa geç" butonunun vaadiyle çelişir).
  /// Aynı-ürün geçişinde güvenli iki moddan (`WITHOUT_PRORATION`,
  /// `CHARGE_FULL_PRICE`) RevenueCat'in kendi varsayılanı olan ve anında
  /// ek tahsilat yapmayan `WITHOUT_PRORATION` seçildi.
  ///
  /// [oldProductId] base plan eki İÇERMEMELİ (`muhur_pro`,
  /// `muhur_pro:monthly` DEĞİL) — SDK eki kırpsa da burada ayrıca
  /// normalize edilir (bkz. [ActiveProPlan.oldProductId]).
  ///
  /// Hata sözleşmesi [purchasePackage] ile aynı: kullanıcı iptali sessizce
  /// `false`, gerçek hatalar loglanıp tekrar fırlatılır.
  Future<bool> purchasePlanChange(
    Package package, {
    required String oldProductId,
  }) async {
    if (!_isConfigured) return false;
    final normalizedOldId = oldProductId.split(':').first;
    try {
      final result = await Purchases.purchase(
        PurchaseParams.package(
          package,
          productChangeInfo: StoreProductChangeInfo(
            normalizedOldId,
            replacementMode: StoreReplacementMode.withoutProration,
          ),
        ),
      );
      return result.customerInfo.entitlements.active.containsKey(entitlementId);
    } on PlatformException catch (error, stack) {
      final errorCode = PurchasesErrorHelper.getErrorCode(error);
      if (errorCode == PurchasesErrorCode.purchaseCancelledError) {
        return false;
      }
      // `errorCode` tek başına neden söylemez (ör. unknownError) — Play
      // Billing'in gerçek mesajı (örn. eski satın alma bulunamadı, base plan
      // yapılandırması) message/details alanlarında taşınır.
      debugPrint(
        'RevenueCatService.purchasePlanChange hata: $errorCode '
        '(${error.message}; details=${error.details})\n$stack',
      );
      rethrow;
    } on MissingPluginException catch (error) {
      debugPrint('RevenueCatService.purchasePlanChange kanal yok: $error');
      return false;
    } catch (error, stack) {
      debugPrint(
        'RevenueCatService.purchasePlanChange beklenmeyen hata: $error\n$stack',
      );
      rethrow;
    }
  }

  /// Cihaz/hesap değiştiren kullanıcı için satın alımları geri yükler,
  /// güncel `CustomerInfo`'dan [entitlementId]'in aktif olup olmadığını
  /// döner. Hata durumunda `false`'a düşer, çökertmez.
  Future<bool> restorePurchases() async {
    if (!_isConfigured) return false;
    try {
      final info = await Purchases.restorePurchases();
      return info.entitlements.active.containsKey(entitlementId);
    } catch (error, stack) {
      debugPrint('RevenueCatService.restorePurchases hata: $error\n$stack');
      return false;
    }
  }
}
