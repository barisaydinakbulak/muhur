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
}
