import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/product.dart';
import 'product_repository.dart';

/// [ProductRepository]'nin Firestore tabanlı uygulaması. Her kullanıcının
/// ürünleri `users/{uid}/products` altında saklanır — güvenlik kuralı yalnız
/// `request.auth.uid == uid` olan kullanıcının bu alt koleksiyona erişmesine
/// izin verir (bkz. firestore.rules).
class FirestoreProductRepository implements ProductRepository {
  final String uid;
  final FirebaseFirestore _firestore;

  FirestoreProductRepository({required this.uid, FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestore.collection('users').doc(uid).collection('products');

  @override
  Stream<List<Product>> watchProducts() {
    return _collection
        .where('status', isEqualTo: ProductStatus.active.key)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs.map((doc) => Product.fromMap(doc.data())).toList(),
        );
  }

  @override
  Future<void> addProduct(Product product) async {
    await _collection.doc(product.id).set(product.toMap());
  }

  @override
  Future<void> deleteProduct(String id) async {
    await _collection.doc(id).delete();
  }

  @override
  Future<void> updateNotificationPrefs(
    String id,
    NotificationPrefs prefs,
  ) async {
    await _collection.doc(id).update({'notificationPrefs': prefs.toMap()});
  }

  @override
  Future<void> updateReceiptDocument(
    String id, {
    required String storagePath,
    required String mimeType,
  }) async {
    await _collection.doc(id).update({
      'receiptStoragePath': storagePath,
      'receiptMimeType': mimeType,
    });
  }

  @override
  Future<void> updateMaintenanceReminders(
    String id,
    List<MaintenanceReminder> reminders,
  ) async {
    await _collection.doc(id).update({
      // Bkz. Product.toMap() aynı gerekçe: istemcide de kırp, sunucunun
      // sessizce kırpmasına güvenme.
      'maintenanceReminders': reminders
          .take(Product.maxMaintenanceReminders)
          .map((r) => r.toMap())
          .toList(),
      // Eski tek-aralıklı şemanın tombstone'ları — bkz. ProductRepository
      // dokümanı: ilk dokunuşta belge yeni şemaya göçer, okuma tarafı
      // `maintenanceReminders` anahtarı varken eski alanları yok sayar.
      'maintenanceIntervalMonths': null,
      'lastMaintenanceAt': null,
    });
  }

  @override
  Future<void> updateProduct(Product product) async {
    // `addProduct` ile aynı desen: `.set()` belgeyi TAMAMEN üzerine yazar —
    // kullanıcı bir alanı (ör. marka) boşalttıysa `.update()`'in aksine bu
    // gerçekten silinir. `updatedAt` çağıranın verdiği değerden bağımsız
    // burada tazelenir (bkz. ProductRepository.updateProduct dokümanı).
    final refreshed = product.copyWith(updatedAt: DateTime.now());
    await _collection.doc(product.id).set(refreshed.toMap());
  }
}
