import 'dart:async';
import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/data/product_repository.dart';
import 'package:muhur/main.dart';
import 'package:muhur/models/parsed_receipt.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/add_product_screen.dart';
import 'package:muhur/screens/home_screen.dart';
import 'package:muhur/services/notification_service.dart';
import 'package:muhur/services/receipt_intake_controller.dart';
import 'package:muhur/services/receipt_parser.dart';
import 'package:muhur/services/receipt_uploader.dart';
import 'package:muhur/services/share_intent_service.dart';

import '../support/fake_auth_service.dart';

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

class _FakeUploader implements ReceiptUploader {
  int uploadCount = 0;
  final List<String> deletedPaths = [];

  @override
  Future<String> uploadReceipt({
    required String uid,
    required File file,
    required String extension,
    required String mimeType,
    void Function(double progress)? onProgress,
  }) async {
    uploadCount++;
    onProgress?.call(1.0);
    return 'users/u1/receipts/paylasim$uploadCount.$extension';
  }

  @override
  Future<void> deleteReceipt(String storagePath) async {
    deletedPaths.add(storagePath);
  }
}

class _FakeParser implements ReceiptParser {
  @override
  Future<ParsedReceipt> parseReceipt({
    required String storagePath,
    required String mimeType,
  }) async {
    return ParsedReceipt(
      documentType: ReceiptDocumentType.receipt,
      store: 'E-posta mağazası',
      product: const ParsedReceiptProduct(name: 'Paylaşılan Fatura Ürünü'),
      purchaseDate: DateTime(2026, 1, 15),
      totalAmount: 499.9,
      category: 'electronics',
      otherItems: const [],
      confidence: const ParsedReceiptConfidence(
        store: 0.9,
        productName: 0.9,
        purchaseDate: 0.9,
        totalAmount: 0.9,
      ),
      model: 'claude-haiku-4-5',
    );
  }
}

ReceiptIntakeController _fakeController({_FakeUploader? uploader}) =>
    ReceiptIntakeController(
      uploader: uploader ?? _FakeUploader(),
      parser: _FakeParser(),
      compressImage: (file) async => file,
    );

/// [HomeScreen._fileInput] artık dosya baytlarını gerçekten okuyor (belge
/// önizlemesi için) — bu gerçek dart:io I/O, `pumpAndSettle`'ın izlediği
/// frame zamanlamasından bağımsız çalışır (hiçbir widget'ı hemen kirletmez).
/// `runAsync` içinde çağrılmalı: [condition] doğru olana kadar kısa
/// aralıklarla gerçek zaman bekleyip pump eder.
Future<void> _waitUntil(
  WidgetTester tester,
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 5),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!condition() && DateTime.now().isBefore(deadline)) {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await tester.pump();
  }
}

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('home_screen_share_test');
  });

  // AddProductScreen kaydedince uid varsa gerçek NotificationService'in ilk
  // ürün bildirim izni diyaloğunu tetiklemesini önler (o akış ayrıca
  // notification_service_test.dart / add_product_screen_test.dart'ta
  // doğrulanıyor) — burada AI onay/atlama akışına odaklanıyoruz.
  NotificationService fakeNotificationService() => NotificationService(
    hasSavedFirstProduct: () async => true,
    markFirstProductSaved: () async {},
    hasAskedBefore: () async => true,
    markAsked: () async {},
    requestPermission: () async => AuthorizationStatus.authorized,
    getToken: () async => 'token',
    registerToken: (uid, token) async {},
  );

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  testWidgets(
    'pendingShare (karşılama ekranında bekletilmiş paylaşım) ekran kurulunca '
    'otomatik AI onay ekranına düşer',
    (tester) async {
      final pdfPath = '${tempDir.path}/fatura.pdf';
      File(pdfPath).writeAsBytesSync([1, 2, 3]);

      // Paylaşım akışı artık dosya baytlarını gerçekten okuyor (bkz.
      // [HomeScreen._fileInput], önizleme kartı için) — gerçek dart:io I/O
      // içerdiğinden `runAsync` + [_waitUntil] gerekiyor, aksi halde
      // pumpAndSettle bu gerçek asenkron adımı beklemeden döner.
      await tester.runAsync(() async {
        await tester.pumpWidget(
          MuhurApp(
            locale: const Locale('tr'),
            home: HomeScreen(
              repository: _FakeRepository(),
              uid: 'u1',
              authService: fakeAuthService(),
              receiptIntakeController: _fakeController(),
              pendingShare: ShareIntentResult(
                files: [SharedFile(path: pdfPath, mimeType: 'application/pdf')],
              ),
            ),
          ),
        );
        await _waitUntil(
          tester,
          () => find.byType(AddProductScreen).evaluate().isNotEmpty,
        );
        await tester.pumpAndSettle();
      });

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

      // Paylaşım akışı artık dosya baytlarını gerçekten okuyor (bkz.
      // [HomeScreen._fileInput]) — gerçek dart:io I/O içerdiğinden
      // `runAsync` + [_waitUntil] gerekiyor.
      await tester.runAsync(() async {
        controller.add(
          ShareIntentResult(
            files: [SharedFile(path: pdfPath, mimeType: 'application/pdf')],
          ),
        );
        await _waitUntil(
          tester,
          () => find.byType(AddProductScreen).evaluate().isNotEmpty,
        );
        await tester.pumpAndSettle();
      });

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
    'birden fazla dosya paylaşılırsa hepsi kuyruğa alınır ve art arda onay '
    'ekranından geçirilir — kaydedilen sayı özet SnackBar\'ında görünür',
    (tester) async {
      final pdfPath1 = '${tempDir.path}/fatura3.pdf';
      final pdfPath2 = '${tempDir.path}/fatura4.pdf';
      File(pdfPath1).writeAsBytesSync([1, 2, 3]);
      File(pdfPath2).writeAsBytesSync([4, 5, 6]);
      final controller = StreamController<ShareIntentResult>();
      final uploader = _FakeUploader();

      await tester.pumpWidget(
        MuhurApp(
          locale: const Locale('tr'),
          home: HomeScreen(
            repository: _FakeRepository(),
            uid: 'u1',
            authService: fakeAuthService(),
            receiptIntakeController: _fakeController(uploader: uploader),
            shareEvents: controller.stream,
            notificationService: fakeNotificationService(),
          ),
        ),
      );
      await tester.pump();

      // Paylaşım akışı artık dosya baytlarını gerçekten okuyor (bkz.
      // [HomeScreen._fileInput]) — gerçek dart:io I/O içerdiğinden
      // `runAsync` + [_waitUntil] gerekiyor.
      await tester.runAsync(() async {
        controller.add(
          ShareIntentResult(
            files: [
              SharedFile(path: pdfPath1, mimeType: 'application/pdf'),
              SharedFile(path: pdfPath2, mimeType: 'application/pdf'),
            ],
          ),
        );
        await _waitUntil(tester, () => uploader.uploadCount >= 2);
        await tester.pumpAndSettle();
      });

      // Kuyruk bitti, ikisi de yüklendi — ilk belgenin onay ekranı açık.
      expect(uploader.uploadCount, 2);
      expect(find.byType(AddProductScreen), findsOneWidget);
      expect(find.text('Kasaya ekle'), findsOneWidget);
      expect(find.text('Atla'), findsOneWidget);

      // İlkini kaydet.
      await tester.tap(find.text('Kasaya ekle'));
      await tester.pumpAndSettle();

      // Otomatik olarak ikinci belgenin onay ekranı açılır.
      expect(find.byType(AddProductScreen), findsOneWidget);

      // İkincisini atla — Storage'daki dosyası silinmeli.
      await tester.tap(find.text('Atla'));
      await tester.pumpAndSettle();

      expect(uploader.deletedPaths, hasLength(1));
      expect(find.byType(AddProductScreen), findsNothing);
      expect(find.textContaining('1 ürün kasana eklendi'), findsOneWidget);

      await controller.close();
    },
  );
}
