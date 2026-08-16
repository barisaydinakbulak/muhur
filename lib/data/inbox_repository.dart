import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/inbox_item.dart';

/// E-posta ile gelen faturaların (`users/{uid}/inbox`) kaynağının arayüzü.
/// [FirestoreInboxRepository] gerçek Firestore üzerinden çalışır; testlerde
/// sahte bir uygulama kullanılır.
abstract class InboxRepository {
  /// Onay bekleyen (`pending_review`) öğeleri canlı olarak akıtır.
  Stream<List<InboxItem>> watchPendingReview();

  /// Onaylanan/reddedilen bir öğeyi gelen kutusundan siler.
  Future<void> deleteItem(String id);

  /// İşlenemeyen (`failed_no_attachment`/`failed_parse`) öğeleri canlı
  /// olarak akıtır — Kasa ekranındaki "okunamadı" bilgi şeridi için.
  Stream<List<InboxItem>> watchFailed();

  /// Verilen id'lere sahip kayıtları toplu siler ("Temizle").
  Future<void> deleteAll(List<String> ids);
}

class FirestoreInboxRepository implements InboxRepository {
  final String uid;
  final FirebaseFirestore _firestore;

  FirestoreInboxRepository({required this.uid, FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestore.collection('users').doc(uid).collection('inbox');

  @override
  Stream<List<InboxItem>> watchPendingReview() {
    return _collection
        .where('status', isEqualTo: 'pending_review')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => InboxItem.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  @override
  Future<void> deleteItem(String id) async {
    await _collection.doc(id).delete();
  }

  @override
  Stream<List<InboxItem>> watchFailed() {
    return _collection
        .where('status', whereIn: ['failed_no_attachment', 'failed_parse'])
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => InboxItem.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  @override
  Future<void> deleteAll(List<String> ids) async {
    if (ids.isEmpty) return;
    final batch = _firestore.batch();
    for (final id in ids) {
      batch.delete(_collection.doc(id));
    }
    await batch.commit();
  }
}
