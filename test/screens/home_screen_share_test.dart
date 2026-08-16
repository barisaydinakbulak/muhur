import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/data/product_repository.dart';
import 'package:muhur/main.dart';
import 'package:muhur/models/parsed_receipt.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/add_product_screen.dart';
import 'package:muhur/screens/home_screen.dart';
import 'package:muhur/services/receipt_intake_controller.dart';
import 'package:muhur/services/receipt_parser.dart';
import 'package:muhur/services/receipt_uploader.dart';
import 'package:muhur/services/share_intent_service.dart';

import '../support/fake_auth_service.dart';

class _FakeRepository implements ProductRepository {
  @override
  Stream<List<Product>> watchProducts() => Stream.value(const []);

  @override
  Future<void> addProduct(Product product) async {}

  @override
  Future<void> deleteProduct(String id) async {}

  @override
  Future<void> updateNotificationPrefs(
    String id,
    NotificationPrefs prefs,
  ) async {}
}

class _FakeUploader implements ReceiptUploader {
  @override
  Future<String> uploadReceipt({
    required String uid,
    required File file,
    required String extension,
    required String mimeType,
    void Function(double progress)? onProgress,
  }) async {
    onProgress?.call(1.0);
    return 'users/u1/receipts/paylasim.$extension';
  }
}

class _FakeParser implements ReceiptParser {
  @override
  Future<ParsedReceipt> parseReceipt({
    required String storagePath,
    required String mimeType,
  }) async {
    return const ParsedReceipt(
      documentType: ReceiptDocumentType.receipt,
      store: 'E-posta mağazası',
      product: ParsedReceiptProduct(name: 'Paylaşılan Fatura Ürünü'),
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
  }
}

ReceiptIntakeController _fakeController() => ReceiptIntakeController(
  uploader: _FakeUploader(),
  parser: _FakeParser(),
  compressImage: (file) async => file,
);

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('home_screen_share_test');
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  testWidgets(
    'pendingShare (karşılama ekranında bekletilmiş paylaşım) ekran kurulunca '
    'otomatik AI onay ekranına düşer',
    (tester) async {
      final pdfPath = '${tempDir.path}/fatura.pdf';
      File(pdfPath).writeAsBytesSync([1, 2, 3]);

      await tester.pumpWidget(
        MuhurApp(
          locale: const Locale('tr'),
          home: HomeScreen(
            repository: _FakeRepository(),
            uid: 'u1',
            authService: fakeAuthService(),
            receiptIntakeController: _fakeController(),
            pendingShare: ShareIntentResult(
              file: SharedFile(path: pdfPath, mimeType: 'application/pdf'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AddProductScreen), findsOneWidget);
      expect(find.text('Paylaşılan Fatura Ürünü'), findsOneWidget);
    },
  );

  testWidgets(
    'shareEvents akışından gelen paylaşım (uygulama zaten açıkken) da AI '
    'onay ekranına düşer',
    (tester) async {
      final pdfPath = '${tempDir.path}/fatura2.pdf';
      File(pdfPath).writeAsBytesSync([1, 2, 3]);
      final controller = StreamController<ShareIntentResult>();

      await tester.pumpWidget(
        MuhurApp(
          locale: const Locale('tr'),
          home: HomeScreen(
            repository: _FakeRepository(),
            uid: 'u1',
            authService: fakeAuthService(),
            receiptIntakeController: _fakeController(),
            shareEvents: controller.stream,
          ),
        ),
      );
      await tester.pump();

      controller.add(
        ShareIntentResult(
          file: SharedFile(path: pdfPath, mimeType: 'application/pdf'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AddProductScreen), findsOneWidget);
      expect(find.text('Paylaşılan Fatura Ürünü'), findsOneWidget);

      await controller.close();
    },
  );

  testWidgets('desteklenmeyen tür paylaşılırsa nazik SnackBar gösterir', (
    tester,
  ) async {
    final controller = StreamController<ShareIntentResult>();

    await tester.pumpWidget(
      MuhurApp(
        locale: const Locale('tr'),
        home: HomeScreen(
          repository: _FakeRepository(),
          uid: 'u1',
          authService: fakeAuthService(),
          receiptIntakeController: _fakeController(),
          shareEvents: controller.stream,
        ),
      ),
    );
    await tester.pump();

    controller.add(const ShareIntentResult(unsupported: true));
    await tester.pump();

    expect(find.textContaining('Bu dosya türünü okuyamıyorum'), findsOneWidget);
    expect(find.byType(AddProductScreen), findsNothing);

    await controller.close();
  });

  testWidgets(
    'birden fazla dosya paylaşılırsa bilgi SnackBar\'ı gösterir ve yine de '
    'ilk dosyayı işler',
    (tester) async {
      final pdfPath = '${tempDir.path}/fatura3.pdf';
      File(pdfPath).writeAsBytesSync([1, 2, 3]);
      final controller = StreamController<ShareIntentResult>();

      await tester.pumpWidget(
        MuhurApp(
          locale: const Locale('tr'),
          home: HomeScreen(
            repository: _FakeRepository(),
            uid: 'u1',
            authService: fakeAuthService(),
            receiptIntakeController: _fakeController(),
            shareEvents: controller.stream,
          ),
        ),
      );
      await tester.pump();

      controller.add(
        ShareIntentResult(
          file: SharedFile(path: pdfPath, mimeType: 'application/pdf'),
          wasMultiple: true,
        ),
      );
      await tester.pump();

      expect(
        find.textContaining('Şimdilik tek belge işleyebiliyorum'),
        findsOneWidget,
      );

      await tester.pumpAndSettle();
      expect(find.byType(AddProductScreen), findsOneWidget);

      await controller.close();
    },
  );
}
