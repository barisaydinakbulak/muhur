import 'package:cloud_firestore/cloud_firestore.dart';

import 'parsed_receipt.dart';

/// `users/{uid}/inbox/{id}` dokümanının durumu — `functions/src/inboundEmail.ts`
/// tarafından yazılır.
enum InboxItemStatus {
  /// Ayrıştırma tamam, kullanıcının onayı bekleniyor.
  pendingReview,

  /// E-postada işlenebilir bir ek (görsel/PDF) yoktu.
  failedNoAttachment,

  /// Ek vardı ama Claude ayrıştıramadı / servis hatası oldu.
  failedParse;

  static InboxItemStatus fromKey(String? key) {
    switch (key) {
      case 'failed_no_attachment':
        return InboxItemStatus.failedNoAttachment;
      case 'failed_parse':
        return InboxItemStatus.failedParse;
      case 'pending_review':
      default:
        return InboxItemStatus.pendingReview;
    }
  }
}

Map<String, dynamic> _asStringMap(Object? value) {
  if (value is Map) {
    return value.map((key, v) => MapEntry(key.toString(), v));
  }
  return const {};
}

DateTime? _toDateTime(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

/// E-posta ile gelip henüz kasaya eklenmemiş bir faturayı temsil eder.
class InboxItem {
  final String id;
  final InboxItemStatus status;

  /// Yalnız [status] `pendingReview` iken dolu olur.
  final ParsedReceipt? parsed;
  final String? receiptStoragePath;
  final String? mimeType;
  final DateTime? receivedAt;

  /// Sunucu (`inboundEmail.ts`) ek/bağlantıdan belge bulamayıp yalnız e-posta
  /// gövde metninden taslak çıkardıysa `true` — bu durumda [receiptStoragePath]
  /// `null`'dur. Geriye uyumlu: eski dokümanlarda alan yok, `false` varsayılır.
  final bool documentMissing;

  const InboxItem({
    required this.id,
    required this.status,
    this.parsed,
    this.receiptStoragePath,
    this.mimeType,
    this.receivedAt,
    this.documentMissing = false,
  });

  factory InboxItem.fromMap(String id, Map<String, dynamic> map) {
    final parsedRaw = map['parsed'];
    return InboxItem(
      id: id,
      status: InboxItemStatus.fromKey(map['status'] as String?),
      parsed: parsedRaw is Map
          ? ParsedReceipt.fromMap(_asStringMap(parsedRaw))
          : null,
      receiptStoragePath: map['receiptStoragePath'] as String?,
      mimeType: map['mimeType'] as String?,
      receivedAt: _toDateTime(map['receivedAt']),
      documentMissing: map['documentMissing'] as bool? ?? false,
    );
  }
}
