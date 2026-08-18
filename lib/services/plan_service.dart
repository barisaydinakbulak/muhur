import 'package:cloud_firestore/cloud_firestore.dart';

import '../data/product_repository.dart';
import 'revenuecat_service.dart';

/// Kullanıcının plan durumu — `isPro` şimdilik hep `false` (herkes ücretsiz
/// katmanda). Gerçek durum [PlanService.checkIsPro] ile ayrıca sorgulanır
/// (bkz. o metodun yorumu neden `watchStatus()`'a gömülmediği için).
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

  /// Aktif ürün sayısına göre plan durumunu canlı akıtır.
  ///
  /// `isPro` burada KASITLI olarak hep `false` — RevenueCat sorgusu
  /// ([checkIsPro]) bilinçli olarak bu akışın içine (`asyncMap`/`async*` ile)
  /// gömülmedi. Denendi ve widget testlerinde (`tester.tap` +
  /// `pumpAndSettle`) stream event'inin içine gömülü bir `await`, event hiç
  /// teslim edilmeden kalıcı olarak kilitleniyor (birden fazla pump/gerçek
  /// süre denendi, açılmadı) — bu Flutter test altyapısıyla ilgili bir
  /// zon/stream etkileşim sorunu gibi görünüyor. Bu yüzden `isPro`'nun gerçek
  /// değeri ayrı, senkron olmayan bir `Future` olan [checkIsPro] ile
  /// sorgulanır; ekranlar ikisini kendi state'inde birleştirebilir.
  Stream<PlanStatus> watchStatus() {
    return repository.watchProducts().map(
      (products) =>
          PlanStatus(isPro: false, activeProductCount: products.length),
    );
  }

  /// RevenueCat'ten güncel Pro (entitlement) durumunu sorgular. Key boşken
  /// (bugün — bkz. `revenuecat_service.dart`) her zaman `false` döner, ağ/SDK
  /// hatasında da `false`'a düşer. `watchStatus()`'a neden gömülmediği için
  /// yukarıdaki yoruma bakın.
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
