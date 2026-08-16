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
}
