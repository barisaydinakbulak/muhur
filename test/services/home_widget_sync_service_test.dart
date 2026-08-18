import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/models/home_widget_summary.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/services/home_widget_sync_service.dart';

Product _product({required String id, String name = 'Ürün'}) {
  final now = DateTime.now();
  return Product(
    id: id,
    name: name,
    store: 'Mağaza',
    categoryId: 'electronics',
    purchaseDate: now.subtract(const Duration(days: 5)),
    amountValue: 999,
    serialNumber: 'SN-999',
    warrantyMonths: 12,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  group('HomeWidgetSyncService.sync', () {
    test('özeti saveWidgetData ile yazar ve updateWidget çağırır', () async {
      final saved = <String, String?>{};
      var updateCalled = false;

      final service = HomeWidgetSyncService(
        saveWidgetData: (id, data) async {
          saved[id] = data;
          return true;
        },
        updateWidget: () async {
          updateCalled = true;
          return true;
        },
      );

      await service.sync([
        _product(id: 'p1', name: 'Dyson V11'),
      ], defaultMaintenanceName: 'Bakım');

      expect(updateCalled, isTrue);
      expect(
        saved[HomeWidgetSummary.keyState],
        HomeWidgetSummary.stateHasWarranty,
      );
      expect(saved[HomeWidgetSummary.keyProductName], 'Dyson V11');
      // Hiçbir hassas alan (id/tutar/seri no) SharedPreferences'a yazılan
      // anahtar kümesinde yer almamalı.
      expect(saved.keys, hasLength(5));
      expect(saved.values.join('|').contains('SN-999'), isFalse);
      expect(saved.values.join('|').contains('999'), isFalse);
    });

    test('boş kasada emptyVault durumunu yazar', () async {
      final saved = <String, String?>{};

      final service = HomeWidgetSyncService(
        saveWidgetData: (id, data) async {
          saved[id] = data;
          return true;
        },
        updateWidget: () async => true,
      );

      await service.sync(const [], defaultMaintenanceName: 'Bakım');

      expect(
        saved[HomeWidgetSummary.keyState],
        HomeWidgetSummary.stateEmptyVault,
      );
    });

    test('saveWidgetData hata fırlatsa bile sync() hatayı yutar', () async {
      final service = HomeWidgetSyncService(
        saveWidgetData: (id, data) async =>
            throw StateError('platform kanalı yok (test ortamı)'),
        updateWidget: () async => true,
      );

      // Hiçbir exception dışarı sızmamalı — kasa akışı asla bundan
      // etkilenmemeli.
      await expectLater(
        service.sync([_product(id: 'p1')], defaultMaintenanceName: 'Bakım'),
        completes,
      );
    });

    test('updateWidget hata fırlatsa bile sync() hatayı yutar', () async {
      final service = HomeWidgetSyncService(
        saveWidgetData: (id, data) async => true,
        updateWidget: () async => throw StateError('widget yok'),
      );

      await expectLater(
        service.sync([_product(id: 'p1')], defaultMaintenanceName: 'Bakım'),
        completes,
      );
    });
  });
}
