import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/models/home_widget_summary.dart';
import 'package:muhur/models/product.dart';

/// [purchaseDate] verilmezse `now` alınır — [Product.remainingWarrantyDays]
/// gerçek `DateTime.now()` üzerinden çalıştığı (enjekte edilemediği) için
/// testler tarihleri BUNA GÖRELİ kurar (bkz. `verification_card_test.dart`
/// ile aynı desen).
Product _product({
  required String id,
  String name = 'Ürün',
  DateTime? purchaseDate,
  int warrantyMonths = 12,
  double amountValue = 1000,
  String? serialNumber = 'SN-123',
  String? receiptStoragePath,
  List<MaintenanceReminder> maintenanceReminders = const [],
}) {
  final now = DateTime.now();
  return Product(
    id: id,
    name: name,
    store: 'Mağaza',
    categoryId: 'electronics',
    purchaseDate: purchaseDate ?? now,
    amountValue: amountValue,
    serialNumber: serialNumber,
    receiptStoragePath: receiptStoragePath,
    warrantyMonths: warrantyMonths,
    maintenanceReminders: maintenanceReminders,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  group('HomeWidgetSummary.fromProducts — garanti seçimi', () {
    test('kasa boşsa emptyVault döner, hiçbir alan dolu değildir', () {
      final summary = HomeWidgetSummary.fromProducts(
        const [],
        defaultMaintenanceName: 'Bakım',
      );

      expect(summary.state, HomeWidgetVaultState.emptyVault);
      expect(summary.productName, isNull);
      expect(summary.remainingWarrantyDays, isNull);
      expect(summary.maintenanceName, isNull);
      expect(summary.maintenanceRemainingDays, isNull);
    });

    test(
      'ürünler var ama hepsinin garantisi dolmuşsa noActiveWarranty döner',
      () {
        final expired1 = _product(
          id: 'p1',
          purchaseDate: DateTime.now().subtract(const Duration(days: 900)),
          warrantyMonths: 6,
        );
        final expired2 = _product(
          id: 'p2',
          purchaseDate: DateTime.now().subtract(const Duration(days: 800)),
          warrantyMonths: 3,
        );
        expect(expired1.isUnderWarranty, isFalse);
        expect(expired2.isUnderWarranty, isFalse);

        final summary = HomeWidgetSummary.fromProducts([
          expired1,
          expired2,
        ], defaultMaintenanceName: 'Bakım');

        expect(summary.state, HomeWidgetVaultState.noActiveWarranty);
        expect(summary.productName, isNull);
        expect(summary.remainingWarrantyDays, isNull);
      },
    );

    test(
      'birden çok aktif garanti arasından EN AZ kalan günlü ürün seçilir',
      () {
        // ~65 gün kaldı.
        final soon = _product(
          id: 'soon',
          name: 'Yakında Dolan',
          purchaseDate: DateTime.now().subtract(const Duration(days: 300)),
          warrantyMonths: 12,
        );
        // ~165 gün kaldı.
        final later = _product(
          id: 'later',
          name: 'Geç Dolan',
          purchaseDate: DateTime.now().subtract(const Duration(days: 200)),
          warrantyMonths: 12,
        );
        // Dolmuş — aday bile olmamalı.
        final expired = _product(
          id: 'expired',
          name: 'Dolmuş',
          purchaseDate: DateTime.now().subtract(const Duration(days: 900)),
          warrantyMonths: 6,
        );
        expect(soon.isUnderWarranty, isTrue);
        expect(later.isUnderWarranty, isTrue);
        expect(
          soon.remainingWarrantyDays,
          lessThan(later.remainingWarrantyDays),
        );

        final summary = HomeWidgetSummary.fromProducts([
          later,
          expired,
          soon,
        ], defaultMaintenanceName: 'Bakım');

        expect(summary.state, HomeWidgetVaultState.hasWarranty);
        expect(summary.productName, 'Yakında Dolan');
        expect(summary.remainingWarrantyDays, soon.remainingWarrantyDays);
      },
    );

    test('garantisi bugün dolan (0 gün kalan) ürün hâlâ aktif sayılır', () {
      // warrantyEndDate == bugün ise remainingWarrantyDays == 0, isUnderWarranty true.
      final today = _product(
        id: 'today',
        purchaseDate: DateTime.now(),
        warrantyMonths: 0,
      );
      expect(today.remainingWarrantyDays, 0);

      final summary = HomeWidgetSummary.fromProducts([
        today,
      ], defaultMaintenanceName: 'Bakım');

      expect(summary.state, HomeWidgetVaultState.hasWarranty);
      expect(summary.remainingWarrantyDays, 0);
    });
  });

  group('HomeWidgetSummary.fromProducts — bakım hatırlatıcısı', () {
    test('hiç bakım hatırlatıcısı yoksa maintenance alanları boş kalır', () {
      final product = _product(
        id: 'p1',
        purchaseDate: DateTime.now().subtract(const Duration(days: 10)),
        warrantyMonths: 12,
      );

      final summary = HomeWidgetSummary.fromProducts([
        product,
      ], defaultMaintenanceName: 'Bakım');

      expect(summary.maintenanceName, isNull);
      expect(summary.maintenanceRemainingDays, isNull);
    });

    test('geçmişte kalmış (bugün öncesi) bakım hatırlatıcısı gösterilmez', () {
      final overdueReminder = MaintenanceReminder(
        id: 'r1',
        name: 'Filtre',
        intervalMonths: 1,
        lastDoneAt: DateTime.now().subtract(const Duration(days: 400)),
      );
      final product = _product(
        id: 'p1',
        purchaseDate: DateTime.now().subtract(const Duration(days: 500)),
        warrantyMonths: 24,
        maintenanceReminders: [overdueReminder],
      );
      expect(
        overdueReminder.nextDate(product.purchaseDate).isBefore(DateTime.now()),
        isTrue,
      );

      final summary = HomeWidgetSummary.fromProducts([
        product,
      ], defaultMaintenanceName: 'Bakım');

      expect(summary.maintenanceName, isNull);
      expect(summary.maintenanceRemainingDays, isNull);
    });

    test(
      'birden çok üründeki hatırlatıcılar arasından EN YAKIN olan seçilir',
      () {
        final farReminder = MaintenanceReminder(
          id: 'r1',
          name: 'Muayene',
          intervalMonths: 11,
        );
        final nearReminder = MaintenanceReminder(
          id: 'r2',
          name: 'Kombi bakımı',
          intervalMonths: 1,
        );
        final productA = _product(
          id: 'a',
          purchaseDate: DateTime.now(),
          maintenanceReminders: [farReminder],
        );
        final productB = _product(
          id: 'b',
          purchaseDate: DateTime.now(),
          maintenanceReminders: [nearReminder],
        );

        final summary = HomeWidgetSummary.fromProducts([
          productA,
          productB,
        ], defaultMaintenanceName: 'Bakım');

        expect(summary.maintenanceName, 'Kombi bakımı');
        expect(summary.maintenanceRemainingDays, isNotNull);
      },
    );

    test('adsız (eski tek-aralıklı) hatırlatıcı varsayılan adı kullanır', () {
      final unnamed = MaintenanceReminder(
        id: 'r1',
        name: '',
        intervalMonths: 6,
      );
      final product = _product(
        id: 'p1',
        purchaseDate: DateTime.now(),
        maintenanceReminders: [unnamed],
      );

      final summary = HomeWidgetSummary.fromProducts([
        product,
      ], defaultMaintenanceName: 'Bakım');

      expect(summary.maintenanceName, 'Bakım');
    });

    test('garantisi olmayan (hepsi dolmuş) kasada da bakım gösterilebilir', () {
      // Bakım YAKIN ZAMANDA yapılmış (lastDoneAt), bu yüzden bir sonraki
      // tarih hâlâ gelecekte — satın alma tarihinin çok eski olması (garanti
      // uzun süredir dolmuş) bunu etkilemez.
      final reminder = MaintenanceReminder(
        id: 'r1',
        name: 'Muayene',
        intervalMonths: 3,
        lastDoneAt: DateTime.now().subtract(const Duration(days: 10)),
      );
      final expired = _product(
        id: 'p1',
        purchaseDate: DateTime.now().subtract(const Duration(days: 900)),
        warrantyMonths: 6,
        maintenanceReminders: [reminder],
      );
      expect(expired.isUnderWarranty, isFalse);

      final summary = HomeWidgetSummary.fromProducts([
        expired,
      ], defaultMaintenanceName: 'Bakım');

      expect(summary.state, HomeWidgetVaultState.noActiveWarranty);
      expect(summary.maintenanceName, 'Muayene');
      expect(summary.maintenanceRemainingDays, isNotNull);
    });
  });

  group('HomeWidgetSummary.toWidgetData — veri minimizasyonu', () {
    test('hasWarranty durumunda yalnız izin verilen alanlar yazılır', () {
      final product = _product(
        id: 'p1',
        name: 'iPhone 15 Pro',
        purchaseDate: DateTime.now().subtract(const Duration(days: 10)),
        warrantyMonths: 12,
        amountValue: 46999,
        serialNumber: 'TR1234567890',
        receiptStoragePath: 'users/uid123/receipts/p1.pdf',
      );

      final summary = HomeWidgetSummary.fromProducts([
        product,
      ], defaultMaintenanceName: 'Bakım');
      final data = summary.toWidgetData();

      // Yalnız BEŞ bilinen anahtar — başka hiçbir alan (id/uid/tutar/seri
      // no/fatura yolu) widget storage'a hiç yazılmaz.
      expect(data.keys.toSet(), {
        HomeWidgetSummary.keyState,
        HomeWidgetSummary.keyProductName,
        HomeWidgetSummary.keyRemainingWarrantyDays,
        HomeWidgetSummary.keyMaintenanceName,
        HomeWidgetSummary.keyMaintenanceRemainingDays,
      });

      expect(
        data[HomeWidgetSummary.keyState],
        HomeWidgetSummary.stateHasWarranty,
      );
      expect(data[HomeWidgetSummary.keyProductName], 'iPhone 15 Pro');
      expect(
        data[HomeWidgetSummary.keyRemainingWarrantyDays],
        '${product.remainingWarrantyDays}',
      );

      // Hassas alanlar hiçbir değerin İÇİNDE bile geçmemeli (id, tutar,
      // seri no, fatura yolu sızmasın).
      final allValues = data.values.join('|');
      expect(allValues.contains('46999'), isFalse);
      expect(allValues.contains('TR1234567890'), isFalse);
      expect(allValues.contains('receipts'), isFalse);
      expect(allValues.contains('p1'), isFalse);
    });

    test('emptyVault durumunda alanlar boş/-1 sentinel ile yazılır', () {
      final summary = HomeWidgetSummary.fromProducts(
        const [],
        defaultMaintenanceName: 'Bakım',
      );
      final data = summary.toWidgetData();

      expect(
        data[HomeWidgetSummary.keyState],
        HomeWidgetSummary.stateEmptyVault,
      );
      expect(data[HomeWidgetSummary.keyProductName], '');
      expect(data[HomeWidgetSummary.keyRemainingWarrantyDays], '-1');
      expect(data[HomeWidgetSummary.keyMaintenanceName], '');
      expect(data[HomeWidgetSummary.keyMaintenanceRemainingDays], '-1');
    });
  });
}
