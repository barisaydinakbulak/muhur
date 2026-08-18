import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/data/product_repository.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/spending_report_screen.dart';
import 'package:muhur/theme/app_theme.dart';

class _FakeRepository implements ProductRepository {
  final List<Product> products;

  _FakeRepository(this.products);

  @override
  Stream<List<Product>> watchProducts() => Stream.value(products);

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
  Future<void> updateMaintenanceReminders(
    String id,
    List<MaintenanceReminder> reminders,
  ) async {}

  @override
  Future<void> updateProduct(Product product) async {}
}

Product _product({
  required String id,
  required String categoryId,
  required double amountValue,
  String amountCurrency = 'TRY',
  String name = 'Ürün',
  DateTime? purchaseDate,
}) {
  final date = purchaseDate ?? DateTime(2026, 3, 1);
  return Product(
    id: id,
    name: name,
    store: 'Mağaza',
    categoryId: categoryId,
    purchaseDate: date,
    amountValue: amountValue,
    amountCurrency: amountCurrency,
    warrantyMonths: 12,
    createdAt: date,
    updatedAt: date,
  );
}

Future<void> _pump(
  WidgetTester tester,
  List<Product> products, {
  ThemeData? theme,
  TextScaler textScaler = TextScaler.noScaling,
}) async {
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(textScaler: textScaler),
      child: MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: theme ?? AppTheme.light,
        home: SpendingReportScreen(repository: _FakeRepository(products)),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('kategori satırları toplam + ürün sayısıyla görünür', (
    tester,
  ) async {
    await _pump(tester, [
      _product(id: 'p1', categoryId: 'electronics', amountValue: 1000),
      _product(id: 'p2', categoryId: 'electronics', amountValue: 500),
      _product(id: 'p3', categoryId: 'appliance', amountValue: 2000),
    ]);

    expect(find.text('Elektronik'), findsOneWidget);
    expect(find.text('Beyaz Eşya'), findsOneWidget);
    expect(find.textContaining('2 ürün'), findsOneWidget); // elektronik
    expect(find.textContaining('1 ürün'), findsOneWidget); // beyaz eşya (satır)
  });

  testWidgets('farklı para birimleri AYRI kartlarda gösterilir, karışık '
      'toplam yok', (tester) async {
    await _pump(tester, [
      _product(
        id: 'p1',
        categoryId: 'electronics',
        amountValue: 1000,
        amountCurrency: 'TRY',
      ),
      _product(
        id: 'p2',
        categoryId: 'electronics',
        amountValue: 500,
        amountCurrency: 'USD',
      ),
    ]);

    expect(find.textContaining('TRY'), findsOneWidget);
    expect(find.textContaining('USD'), findsOneWidget);
  });

  testWidgets('yıl çipleri görünür, seçilince listeyi filtreler', (
    tester,
  ) async {
    await _pump(tester, [
      _product(
        id: 'p1',
        categoryId: 'electronics',
        amountValue: 1000,
        purchaseDate: DateTime(2025, 1, 1),
      ),
      _product(
        id: 'p2',
        categoryId: 'appliance',
        amountValue: 2000,
        purchaseDate: DateTime(2026, 1, 1),
      ),
    ]);

    expect(find.text('Tümü'), findsOneWidget);
    expect(find.text('2026'), findsOneWidget);
    expect(find.text('2025'), findsOneWidget);
    // Varsayılan: Tümü seçili, her iki kategori de görünür.
    expect(find.text('Elektronik'), findsOneWidget);
    expect(find.text('Beyaz Eşya'), findsOneWidget);

    await tester.tap(find.byKey(const Key('spendingYearChip_2025')));
    await tester.pump();

    expect(find.text('Elektronik'), findsOneWidget);
    expect(find.text('Beyaz Eşya'), findsNothing);
  });

  testWidgets('ürün yoksa boş durum mesajı gösterir', (tester) async {
    await _pump(tester, const []);
    expect(find.text('Bu dönemde ürün yok.'), findsOneWidget);
  });

  testWidgets(
    'koyu tema + 2.0x textScaler + uzun kategori/tutar ile taşma olmaz',
    (tester) async {
      await _pump(
        tester,
        [
          _product(
            id: 'p1',
            categoryId: 'electronics',
            amountValue: 1234567,
            name: 'Çok Uzun Bir Ürün Adı Burada Devam Ediyor Gidiyor',
          ),
          _product(
            id: 'p2',
            categoryId: 'appliance',
            amountValue: 999999,
            amountCurrency: 'USD',
          ),
        ],
        theme: AppTheme.dark,
        textScaler: const TextScaler.linear(2.0),
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('açık temada taşma olmadan render edilir', (tester) async {
    await _pump(tester, [
      _product(id: 'p1', categoryId: 'electronics', amountValue: 1000),
    ], theme: AppTheme.light);
    expect(tester.takeException(), isNull);
  });
}
