import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/data/product_repository.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/models/parsed_receipt.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/add_product_screen.dart';
import 'package:muhur/theme/app_theme.dart';

class _FakeRepository implements ProductRepository {
  final List<Product> added = [];

  @override
  Stream<List<Product>> watchProducts() => Stream.value(const []);

  @override
  Future<void> addProduct(Product product) async {
    added.add(product);
  }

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

ParsedReceipt _result() => const ParsedReceipt(
  documentType: ReceiptDocumentType.receipt,
  store: 'Apple Store',
  product: ParsedReceiptProduct(name: 'MacBook Air M3'),
  category: 'electronics',
  otherItems: [],
  confidence: ParsedReceiptConfidence(
    store: 0.9,
    productName: 0.9,
    purchaseDate: 0.9,
    totalAmount: 0.9,
  ),
  model: 'claude-haiku-4-5',
);

void main() {
  testWidgets(
    'showSkipButton false iken "Atla" görünmez (tekil akış değişmez)',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: AddProductScreen(
            repository: _FakeRepository(),
            aiResult: _result(),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Atla'), findsNothing);
    },
  );

  testWidgets(
    'showSkipButton true iken "Atla" onSkip\'i çağırır ve pop(false) ile kapanır',
    (tester) async {
      var skipCalled = false;
      final repository = _FakeRepository();
      bool? poppedWith;

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    poppedWith = await Navigator.of(context).push<bool>(
                      MaterialPageRoute(
                        builder: (_) => AddProductScreen(
                          repository: repository,
                          aiResult: _result(),
                          showSkipButton: true,
                          onSkip: () => skipCalled = true,
                        ),
                      ),
                    );
                  },
                  child: const Text('aç'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('aç'));
      await tester.pumpAndSettle();

      expect(find.text('Atla'), findsOneWidget);
      await tester.tap(find.text('Atla'));
      await tester.pumpAndSettle();

      expect(skipCalled, isTrue);
      expect(poppedWith, isFalse);
      expect(repository.added, isEmpty);
    },
  );

  testWidgets(
    '360dp genişlikte, 1.3x textScaler, koyu temada "Atla" ile taşma olmadan render edilir',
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
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.dark,
            home: AddProductScreen(
              repository: _FakeRepository(),
              aiResult: _result(),
              showSkipButton: true,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(find.text('Atla'), findsOneWidget);
    },
  );
}
