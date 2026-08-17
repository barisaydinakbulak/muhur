import '../models/product.dart';
import 'product_repository.dart';

/// UI konseptini örnek verilerle göstermek için sabit ürün listesi.
///
/// Kalan gün sayıları burada YAZILMAZ — her ürünün [Product.remainingWarrantyDays]
/// alanı satın alma tarihi + garanti ayı üzerinden çalışma anında hesaplanır.
/// Bu yüzden aşağıdaki tarihler, bu dosyanın yazıldığı gün (2026-08-14) itibarıyla
/// istenen yaklaşık kalan gün sayılarını (12, 27, 29, 418, 312, 64, ~50, ~200)
/// üretecek şekilde seçilmiştir.
final List<Product> sampleProducts = [
  Product(
    id: 'p1',
    name: 'Dyson V11 Şarjlı Süpürge',
    brand: 'Dyson',
    store: 'Teknosa',
    categoryId: 'appliance',
    purchaseDate: DateTime(2023, 8, 26),
    amountValue: 14999,
    warrantyMonths: 36,
    warrantySource: WarrantySource.user,
    createdAt: DateTime(2023, 8, 26),
    updatedAt: DateTime(2023, 8, 26),
  ),
  Product(
    id: 'p2',
    name: 'Arçelik No-Frost Buzdolabı',
    brand: 'Arçelik',
    store: 'Arçelik',
    categoryId: 'appliance',
    purchaseDate: DateTime(2024, 9, 10),
    amountValue: 28500,
    warrantyMonths: 24,
    createdAt: DateTime(2024, 9, 10),
    updatedAt: DateTime(2024, 9, 10),
  ),
  Product(
    id: 'p3',
    name: 'iPhone 15',
    brand: 'Apple',
    store: 'Apple',
    categoryId: 'electronics',
    purchaseDate: DateTime(2025, 9, 12),
    amountValue: 46999,
    warrantyMonths: 12,
    createdAt: DateTime(2025, 9, 12),
    updatedAt: DateTime(2025, 9, 12),
  ),
  Product(
    id: 'p4',
    name: 'Samsung 55" QLED Televizyon',
    brand: 'Samsung',
    store: 'MediaMarkt',
    categoryId: 'electronics',
    purchaseDate: DateTime(2025, 10, 6),
    amountValue: 32499,
    warrantyMonths: 24,
    createdAt: DateTime(2025, 10, 6),
    updatedAt: DateTime(2025, 10, 6),
  ),
  Product(
    id: 'p5',
    name: 'MacBook Air M3',
    brand: 'Apple',
    store: 'Apple',
    categoryId: 'electronics',
    purchaseDate: DateTime(2025, 6, 22),
    amountValue: 54999,
    warrantyMonths: 24,
    createdAt: DateTime(2025, 6, 22),
    updatedAt: DateTime(2025, 6, 22),
  ),
  Product(
    id: 'p6',
    name: 'Bosch Çamaşır Makinesi',
    brand: 'Bosch',
    store: 'Koçtaş',
    categoryId: 'appliance',
    purchaseDate: DateTime(2024, 10, 17),
    amountValue: 18750,
    warrantyMonths: 24,
    createdAt: DateTime(2024, 10, 17),
    updatedAt: DateTime(2024, 10, 17),
  ),
  Product(
    id: 'p7',
    name: 'Sony WH-1000XM5 Kulaklık',
    brand: 'Sony',
    store: 'MediaMarkt',
    categoryId: 'electronics',
    purchaseDate: DateTime(2024, 10, 3),
    amountValue: 12999,
    warrantyMonths: 24,
    createdAt: DateTime(2024, 10, 3),
    updatedAt: DateTime(2024, 10, 3),
  ),
  Product(
    id: 'p8',
    name: 'Decathlon Dağ Bisikleti',
    brand: 'Decathlon',
    store: 'Decathlon',
    categoryId: 'sports',
    purchaseDate: DateTime(2026, 3, 2),
    amountValue: 8999,
    warrantyMonths: 12,
    createdAt: DateTime(2026, 3, 2),
    updatedAt: DateTime(2026, 3, 2),
  ),
];

/// [ProductRepository]'nin örnek veriyle çalışan uygulaması. Yalnız UI
/// konseptini göstermek içindir; ekleme/silme işlemleri kalıcı değildir.
class SampleProductRepository implements ProductRepository {
  const SampleProductRepository();

  @override
  Stream<List<Product>> watchProducts() => Stream.value(sampleProducts);

  @override
  Future<void> addProduct(Product product) async {}

  @override
  Future<void> deleteProduct(String id) async {}

  @override
  Future<void> updateNotificationPrefs(
    String id,
    NotificationPrefs prefs,
  ) async {}

  @override
  Future<void> updateReceiptDocument(
    String id, {
    required String storagePath,
    required String mimeType,
  }) async {}

  @override
  Future<void> updateMaintenance(
    String id, {
    required int? maintenanceIntervalMonths,
    required DateTime? lastMaintenanceAt,
  }) async {}

  @override
  Future<void> updateProduct(Product product) async {}
}
