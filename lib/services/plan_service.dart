import 'package:cloud_firestore/cloud_firestore.dart';

import '../data/product_repository.dart';
import 'revenuecat_service.dart';

/// Kullanıcının plan durumu — `isPro`, [PlanService.cachedIsPro] önbelleğinin
/// bir okumasıdır (bkz. o alanın ve [PlanService.watchStatus]'un yorumu).
class PlanStatus {
  final bool isPro;
  final int activeProductCount;

  const PlanStatus({required this.isPro, required this.activeProductCount});

  /// Ücretsiz katman sınırına ulaşıldı mı — Pro kullanıcılar hiç sınırlanmaz.
  bool get isAtLimit =>
      !isPro && activeProductCount >= PlanService.freeProductLimit;

  @override
  String toString() =>
      'PlanStatus(isPro: $isPro, activeProductCount: $activeProductCount)';
}

/// Ücretsiz/Pro katman kurallarının tek kaynağı: ürün limiti sabiti ve
/// mevcut plan durumu buradan okunur.
///
/// **Sunucu tarafı doğrulama henüz YOK.** `firestore.rules`'a
/// `productCount`'a dayalı bir yazma kısıtı bilinçli olarak eklenmedi
/// (kural içinde koleksiyon sayımı pahalı/kırılgan). İstemci limiti
/// atlatılabilir; gerçek yaptırım ödeme entegrasyonu (RevenueCat + sunucu
/// tarafı abonelik doğrulaması) ile birlikte gelecek.
class PlanService {
  /// Ücretsiz katımda izin verilen aktif ürün sayısı — tek kaynak burası.
  static const int freeProductLimit = 15;

  /// Kasa ekranındaki nazik "sınıra yaklaşıyorsun" şeridinin görüneceği eşik.
  static const int nearLimitWarningThreshold = 13;

  /// Ücretsiz katımda TEK bir toplu tarama işleminde (kamera/galeri/PDF çoklu
  /// seçim ya da "Paylaş" ile gelen çoklu dosya) işlenecek en fazla belge
  /// sayısı — kalan ürün hakkı bundan fazla olsa bile aşılamaz. Amaç: bir
  /// testçinin/kullanıcının tek dokunuşla 15 belgeyi API'ye göndermesini
  /// (maliyet + hız riski) engellemek, ama günlük kullanımı bozmamak — 5,
  /// tipik bir alışveriş fişi grubunu (market + birkaç fatura) tek seferde
  /// kapsar. Pro kullanıcı bu sınıra HİÇ tabi değildir (bkz.
  /// `home_screen.dart._startBatchScan`).
  static const int freeBatchScanLimit = 5;

  final ProductRepository repository;

  /// Test/enjeksiyon için açık — varsayılanı gerçek [RevenueCatService].
  final RevenueCatService revenueCatService;

  const PlanService({
    required this.repository,
    this.revenueCatService = const RevenueCatService(),
  });

  /// Son bilinen Pro (entitlement) durumu — `null` henüz hiç sorgulanmadığı
  /// anlamına gelir, [watchStatus] bunu `false` sayar. `static`: her ekran
  /// kendi `PlanService(repository: ...)` örneğini kuruyor (home/profile),
  /// ama gerçek Pro durumu tek — o yüzden örnek alanı değil sınıf alanı.
  ///
  /// Kim yazar: uygulama açılışında [refreshCachedIsPro]; satın alma/geri
  /// yükleme akışları kendi sonucunu (zaten bir `CustomerInfo` sorgusundan
  /// geldiği için) doğrudan buraya yazar (bkz. `pro_screen.dart`).
  static bool? cachedIsPro;

  /// [cachedIsPro]'yu RevenueCat'ten taze bir sorguyla günceller. Uygulama
  /// açılışında bir kez çağrılır; ağ/SDK hatasında güvenli tarafa (`false`)
  /// düşer (bkz. `RevenueCatService.checkIsPro`), hiçbir zaman fırlatmaz.
  static Future<void> refreshCachedIsPro({
    RevenueCatService revenueCatService = const RevenueCatService(),
  }) async {
    cachedIsPro = await revenueCatService.checkIsPro();
  }

  /// Aktif ürün sayısına göre plan durumunu canlı akıtır.
  ///
  /// `isPro`, [cachedIsPro]'nun senkron bir okumasıdır — RevenueCat sorgusu
  /// bilinçli olarak bu akışın içine (`asyncMap`/`async*` ile) gömülmedi.
  /// Denendi ve widget testlerinde (`tester.tap` + `pumpAndSettle`) stream
  /// event'inin içine gömülü bir `await`, event hiç teslim edilmeden kalıcı
  /// olarak kilitleniyor (birden fazla pump/gerçek süre denendi, açılmadı) —
  /// bu Flutter test altyapısıyla ilgili bir zon/stream etkileşim sorunu
  /// gibi görünüyor. Bu yüzden Pro durumu ayrı, önceden doldurulmuş bir
  /// önbellekten ([cachedIsPro]) senkron okunur.
  Stream<PlanStatus> watchStatus() {
    return repository.watchProducts().map(
      (products) => PlanStatus(
        isPro: cachedIsPro ?? false,
        activeProductCount: products.length,
      ),
    );
  }

  /// RevenueCat'ten güncel Pro (entitlement) durumunu sorgular — [cachedIsPro]'yu
  /// GÜNCELLEMEZ, yalnız anlık sonucu döner (bkz. [refreshCachedIsPro]). Ağ/SDK
  /// hatasında `false`'a düşer.
  Future<bool> checkIsPro() => revenueCatService.checkIsPro();

  /// "Pro'ya geç" butonuna dokunma niyetini `users/{uid}` dokümanına
  /// `proInterestAt` zaman damgasıyla kaydeder — satın alma henüz bağlı
  /// değilken talebi ölçmek için. Doküman yoksa oluşturur, varsa alanı
  /// birleştirir (merge).
  static Future<void> recordProInterest(
    String uid, {
    FirebaseFirestore? firestore,
  }) async {
    final db = firestore ?? FirebaseFirestore.instance;
    await db.collection('users').doc(uid).set({
      'proInterestAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }
}
