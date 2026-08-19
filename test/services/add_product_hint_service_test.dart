import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/services/add_product_hint_service.dart';

void main() {
  group('AddProductHintService', () {
    test('varsayılan olarak (hiç işaretlenmemiş) görülmemiş sayılır', () async {
      final service = AddProductHintService(
        hasSeenHint: () async => false,
        markSeen: () async {},
      );

      expect(await service.hasSeenAddProductHint(), isFalse);
    });

    test('markSeen çağrıldıktan sonra bir daha görülmemiş sayılmaz', () async {
      var seen = false;
      final service = AddProductHintService(
        hasSeenHint: () async => seen,
        markSeen: () async => seen = true,
      );

      expect(await service.hasSeenAddProductHint(), isFalse);
      await service.markSeen();
      expect(await service.hasSeenAddProductHint(), isTrue);
    });
  });
}
