import '../models/product.dart';

/// Kasadaki ürünleri sağlayan kaynağın arayüzü.
/// [SampleProductRepository] örnek veri döner; [FirestoreProductRepository]
/// gerçek kullanıcı verisiyle Firestore üzerinden çalışır.
abstract class ProductRepository {
  /// Aktif ürünleri canlı olarak akıtır.
  Stream<List<Product>> watchProducts();

  /// Yeni bir ürün ekler (ya da aynı id'ye sahip ürünü günceller).
  Future<void> addProduct(Product product);

  /// Ürünü kalıcı olarak siler.
  Future<void> deleteProduct(String id);

  /// Garanti bildirimi tercihlerini (60/30/7 gün kala toggle'ları) günceller.
  /// Sunucudaki `onProductWritten` trigger'ı bu değişikliği okuyup
  /// bildirimleri yeniden planlar.
  Future<void> updateNotificationPrefs(String id, NotificationPrefs prefs);

  /// Belgesiz eklenmiş bir ürüne sonradan fatura/fiş belgesi iliştirir
  /// ("Belge ekle"). AI ile yeniden ayrıştırma YAPILMAZ — yalnız Storage
  /// yolu/mime tipi kaydedilir.
  Future<void> updateReceiptDocument(
    String id, {
    required String storagePath,
    required String mimeType,
  });

  /// Ürünün adlandırılmış bakım hatırlatıcı listesinin TAMAMINI yeni
  /// haliyle yazar (ekleme/silme/"yapıldı" işaretleme hepsi bu tek yoldan
  /// geçer — çağıran taraf her zaman istenen nihai listeyi geçer, belirsiz
  /// "değiştirme" durumu olmaz; boş liste = hatırlatıcı yok). ESKİ
  /// tek-aralıklı alanlar (`maintenanceIntervalMonths`/`lastMaintenanceAt`)
  /// aynı yazımda null'a çekilir — belge bu ilk dokunuşta yeni şemaya göçer.
  /// Sunucudaki `onProductWritten` trigger'ı bu değişikliği okuyup HER
  /// hatırlatıcı için bakım bildirimlerini (7 gün kala + bakım tarihinde)
  /// yeniden planlar.
  Future<void> updateMaintenanceReminders(
    String id,
    List<MaintenanceReminder> reminders,
  );

  /// Kayıtlı bir ürünün düzenlenebilir tüm alanlarını (ad, marka, model, seri
  /// no, mağaza, kategori, satın alma tarihi, tutar, para birimi, garanti
  /// süresi) [EditProductScreen] üzerinden günceller. [product.id] hangi
  /// belgenin güncelleneceğini belirler; belge tamamen [product.toMap]() ile
  /// üzerine yazılır (`addProduct` ile aynı desen), bu yüzden çağıran taraf
  /// DEĞİŞMEYECEK alanları (ör. `receiptStoragePath`, `notificationPrefs`,
  /// `maintenanceIntervalMonths`, `createdAt`) da eski değerleriyle geçmeli —
  /// bkz. [Product.copyWith] YERİNE doğrudan `Product(...)` kurulumu
  /// (nullable alanı temizlemek `copyWith`te mümkün değil, `x ?? this.x`
  /// `null`ı "değiştirme" sayar). [product.updatedAt] çağıran tarafın verdiği
  /// değerden bağımsız olarak uygulama tarafından TAZELENİR (bkz.
  /// `FirestoreProductRepository.updateProduct`). Sunucudaki
  /// `onProductWritten` trigger'ı (functions/src/productNotifications.ts) bu
  /// yazmayı da yakalar ve TÜM zamanlanmış bildirimleri (garanti + bakım)
  /// sıfırdan yeniden hesaplar.
  Future<void> updateProduct(Product product);
}
