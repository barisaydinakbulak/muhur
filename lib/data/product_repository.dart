import '../models/product.dart';

/// Kasadaki ürünleri sağlayan kaynağın arayüzü. Şimdilik [SampleProductRepository]
/// örnek veri döner; ileride Firestore tabanlı bir uygulama bu arayüzü karşılar.
abstract class ProductRepository {
  Future<List<Product>> fetchProducts();
}
