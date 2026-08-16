import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/models/inbox_item.dart';

void main() {
  group('InboxItem.documentMissing', () {
    test('alan yoksa (eski doküman) false varsayılır', () {
      final item = InboxItem.fromMap('id1', {
        'status': 'pending_review',
        'parsed': {'document_type': 'receipt'},
      });

      expect(item.documentMissing, isFalse);
      expect(item.receiptStoragePath, isNull);
    });

    test('documentMissing:true doğru okunur, receiptStoragePath boştur', () {
      final item = InboxItem.fromMap('id2', {
        'status': 'pending_review',
        'parsed': {'document_type': 'receipt'},
        'documentMissing': true,
      });

      expect(item.documentMissing, isTrue);
      expect(item.receiptStoragePath, isNull);
    });

    test('documentMissing:false açıkça yazılmışsa false okunur', () {
      final item = InboxItem.fromMap('id3', {
        'status': 'pending_review',
        'documentMissing': false,
        'receiptStoragePath': 'users/u1/receipts/email-id3',
      });

      expect(item.documentMissing, isFalse);
      expect(item.receiptStoragePath, 'users/u1/receipts/email-id3');
    });
  });
}
