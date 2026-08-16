import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/data/product_repository.dart';
import 'package:muhur/models/parsed_receipt.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/add_product_screen.dart';
import 'package:muhur/theme/app_theme.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';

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
}

ParsedReceipt _result({
  double storeConfidence = 0.9,
  double productNameConfidence = 0.9,
  double purchaseDateConfidence = 0.9,
  double totalAmountConfidence = 0.9,
  ReceiptDocumentType documentType = ReceiptDocumentType.receipt,
  String? productName = 'MacBook Air M3',
  double? totalAmount = 54999,
}) {
  return ParsedReceipt(
    documentType: documentType,
    store: 'Apple Store',
    product: ParsedReceiptProduct(
      name: productName,
      brand: productName == null ? null : 'Apple',
      model: productName == null ? null : 'MacBook Air',
      serialNumber: productName == null ? null : 'SN-123',
    ),
    purchaseDate: DateTime(2026, 3, 10),
    totalAmount: totalAmount,
    currency: 'TRY',
    warrantyMonths: productName == null ? null : 24,
    category: 'electronics',
    otherItems: const [],
    confidence: ParsedReceiptConfidence(
      store: storeConfidence,
      productName: productNameConfidence,
      purchaseDate: purchaseDateConfidence,
      totalAmount: totalAmountConfidence,
    ),
    model: 'claude-haiku-4-5',
  );
}

void main() {
  testWidgets('AI sonucu form alanlarını önceden doldurur', (tester) async {
    // Üstteki önizleme/model şeridi eklendiği için varsayılan test
    // viewport'unda alt alanlar (garanti, detaylar) sliver dışına düşer —
    // ekranı uzatarak tüm alanları görünür kılıyoruz.
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repository = _FakeRepository();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: AddProductScreen(
          repository: repository,
          aiResult: _result(),
          receiptStoragePath: 'users/u1/receipts/x.jpg',
          receiptMimeType: 'image/jpeg',
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Fatura Onayı'), findsOneWidget);
    expect(find.text('MacBook Air M3'), findsOneWidget);
    expect(find.text('Apple Store'), findsOneWidget);
    expect(find.text('10.03.2026'), findsOneWidget);
    expect(find.text('54999,00'), findsOneWidget);
    expect(find.text('24'), findsOneWidget);
    expect(find.text('Fatura okundu ✓'), findsOneWidget); // model adı kullanıcıya gösterilmez
    // Detaylar bölümü marka/model/seri no doluysa otomatik açılır.
    expect(find.text('Apple'), findsOneWidget);
  });

  testWidgets('Düşük confidence alan amber uyarıyla vurgulanır', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: AddProductScreen(
          repository: _FakeRepository(),
          aiResult: _result(storeConfidence: 0.4),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('⚠ Bu alan net okunamadı — kontrol et'), findsOneWidget);
  });

  testWidgets('Birden çok düşük confidence alan ayrı ayrı vurgulanır', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: AddProductScreen(
          repository: _FakeRepository(),
          aiResult: _result(storeConfidence: 0.2, totalAmountConfidence: 0.5),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('⚠ Bu alan net okunamadı — kontrol et'), findsNWidgets(2));
  });

  testWidgets('Eşiğin tam üzerindeki confidence düşük sayılmaz', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: AddProductScreen(
          repository: _FakeRepository(),
          aiResult: _result(storeConfidence: 0.7),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('⚠ Bu alan net okunamadı — kontrol et'), findsNothing);
  });

  testWidgets('not_a_receipt belge için uyarı banner gösterilir', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: AddProductScreen(
          repository: _FakeRepository(),
          aiResult: _result(documentType: ReceiptDocumentType.notAReceipt),
        ),
      ),
    );
    await tester.pump();

    expect(find.textContaining('fatura/fiş gibi görünmüyor'), findsOneWidget);
  });

  testWidgets('aiResult verilmediğinde manuel ekle davranışı değişmez', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: AddProductScreen(repository: _FakeRepository()),
      ),
    );
    await tester.pump();

    expect(find.text('Ürün Ekle'), findsOneWidget);
    expect(find.text('⚠ Bu alan net okunamadı — kontrol et'), findsNothing);
    expect(find.textContaining('fatura/fiş gibi görünmüyor'), findsNothing);
  });

  testWidgets(
    'documentMissing: belge önizlemesi yerine bilgi şeridi gösterilir, kaydedince receiptStoragePath boş kalır',
    (tester) async {
      final repository = _FakeRepository();
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: AddProductScreen(
            repository: repository,
            aiResult: _result(),
            documentMissing: true,
          ),
        ),
      );
      await tester.pump();

      expect(
        find.text('Belge yok — bilgiler e-postadan çıkarıldı'),
        findsOneWidget,
      );
      expect(find.text('Belge önizlemesi'), findsNothing);

      await tester.tap(find.text('Kasaya ekle'));
      await tester.pumpAndSettle();

      expect(repository.added, hasLength(1));
      expect(repository.added.single.receiptStoragePath, isNull);
      expect(repository.added.single.receiptMimeType, isNull);
    },
  );

  testWidgets(
    'documentMissing olmayan durumda bilgi şeridi gösterilmez (önizleme kalır)',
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
            receiptStoragePath: 'users/u1/receipts/x.jpg',
            receiptMimeType: 'image/jpeg',
          ),
        ),
      );
      await tester.pump();

      expect(
        find.text('Belge yok — bilgiler e-postadan çıkarıldı'),
        findsNothing,
      );
      expect(find.text('Belge önizlemesi'), findsOneWidget);
    },
  );

  testWidgets(
    '360dp genişlikte, 1.3x textScaler ve koyu temada belgesiz AI onay ekranı taşma olmadan render edilir',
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
              documentMissing: true,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(find.text('Fatura Onayı'), findsOneWidget);
    },
  );

  testWidgets(
    'Kaydet -> Product receiptStoragePath/mimeType ve AI kaynağıyla yazılır',
    (tester) async {
      final repository = _FakeRepository();
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: AddProductScreen(
            repository: repository,
            aiResult: _result(),
            receiptStoragePath: 'users/u1/receipts/x.jpg',
            receiptMimeType: 'image/jpeg',
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Kasaya ekle'));
      await tester.pumpAndSettle();

      expect(repository.added, hasLength(1));
      final product = repository.added.single;
      expect(product.receiptStoragePath, 'users/u1/receipts/x.jpg');
      expect(product.receiptMimeType, 'image/jpeg');
      expect(product.warrantySource, WarrantySource.ai);
      expect(product.name, 'MacBook Air M3');
      expect(product.brand, 'Apple');
      expect(product.serialNumber, 'SN-123');
      expect(product.amountValue, 54999);
      expect(product.warrantyMonths, 24);
    },
  );

  testWidgets('360dp genişlikte, 1.3x textScaler ve koyu temada AI onay ekranı '
      '(düşük confidence + not_a_receipt) taşma olmadan render edilir', (
    tester,
  ) async {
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
            aiResult: _result(
              storeConfidence: 0.3,
              documentType: ReceiptDocumentType.notAReceipt,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(tester.takeException(), isNull);
    expect(find.text('Fatura Onayı'), findsOneWidget);
  });

  testWidgets(
    'product.name null + total_amount dolu: "garantili ürün yok" bilgi '
    'şeridi gösterilir, kayıt yine mümkündür',
    (tester) async {
      final repository = _FakeRepository();
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: AddProductScreen(
            repository: repository,
            aiResult: _result(productName: null),
          ),
        ),
      );
      await tester.pump();

      expect(
        find.textContaining('garanti takibi gereken bir ürün görünmüyor'),
        findsOneWidget,
      );

      // Kullanıcı ürün adını elle girip yine de kaydedebilir.
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'Çamaşır suyu (elle eklendi)',
      );
      await tester.tap(find.text('Kasaya ekle'));
      await tester.pumpAndSettle();

      expect(repository.added, hasLength(1));
      expect(repository.added.single.name, 'Çamaşır suyu (elle eklendi)');
    },
  );

  testWidgets(
    'product.name dolu geldiğinde "garantili ürün yok" şeridi gösterilmez',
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

      expect(
        find.textContaining('garanti takibi gereken bir ürün görünmüyor'),
        findsNothing,
      );
    },
  );

  testWidgets(
    'not_a_receipt uyarısı ile "garantili ürün yok" şeridi birlikte '
    'gösterilmez (not_a_receipt önceliklidir)',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: AddProductScreen(
            repository: _FakeRepository(),
            aiResult: _result(
              productName: null,
              documentType: ReceiptDocumentType.notAReceipt,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.textContaining('fatura/fiş gibi görünmüyor'), findsOneWidget);
      expect(
        find.textContaining('garanti takibi gereken bir ürün görünmüyor'),
        findsNothing,
      );
    },
  );

  testWidgets(
    '360dp genişlikte, 1.3x textScaler ve koyu temada "garantili ürün yok" '
    'şeridi taşma olmadan render edilir',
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
              aiResult: _result(productName: null),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(find.text('Fatura Onayı'), findsOneWidget);
    },
  );
}
