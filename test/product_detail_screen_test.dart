import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/data/product_repository.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/product_detail_screen.dart';
import 'package:muhur/theme/app_theme.dart';

class _FakeRepository implements ProductRepository {
  final List<String> deleted = [];
  Object? errorToThrow;

  @override
  Stream<List<Product>> watchProducts() => Stream.value(const []);

  @override
  Future<void> addProduct(Product product) async {}

  @override
  Future<void> deleteProduct(String id) async {
    if (errorToThrow != null) throw errorToThrow!;
    deleted.add(id);
  }
}

Product _product() {
  final now = DateTime.now();
  return Product(
    id: 'p1',
    name: 'iPhone 15',
    brand: 'Apple',
    store: 'Apple',
    categoryId: 'electronics',
    purchaseDate: now,
    amountValue: 46999,
    warrantyMonths: 12,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  testWidgets('Ürün bilgileri gösterilir', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ProductDetailScreen(
          product: _product(),
          repository: _FakeRepository(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('iPhone 15'), findsWidgets);
    expect(find.text('Apple'), findsWidgets);
    expect(find.textContaining('₺46.999'), findsOneWidget);
    expect(find.text('Belge kartı — yakında'), findsOneWidget);
  });

  testWidgets('Sil, onay diyaloğu olmadan silmez', (tester) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repository = _FakeRepository();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ProductDetailScreen(product: _product(), repository: repository),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Sil'));
    await tester.pump();

    expect(find.text('Ürünü sil'), findsOneWidget);
    expect(repository.deleted, isEmpty);

    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(repository.deleted, isEmpty);
  });

  testWidgets('Sil onaylanınca repository.deleteProduct çağrılır', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repository = _FakeRepository();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ProductDetailScreen(product: _product(), repository: repository),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Sil'));
    await tester.pump();
    await tester.tap(find.text('Sil').last);
    await tester.pumpAndSettle();

    expect(repository.deleted, ['p1']);
  });

  testWidgets(
    '360dp genişlikte, 1.3x textScaler ve koyu temada taşma olmadan render edilir',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 800),
            textScaler: TextScaler.linear(1.3),
          ),
          child: MaterialApp(
            theme: AppTheme.dark,
            home: ProductDetailScreen(
              product: _product(),
              repository: _FakeRepository(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(find.text('iPhone 15'), findsWidgets);
    },
  );
}
