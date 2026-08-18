import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/data/product_repository.dart';
import 'package:muhur/main.dart';
import 'package:muhur/models/parsed_receipt.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/home_screen.dart';
import 'package:muhur/services/plan_service.dart';
import 'package:muhur/services/receipt_intake_controller.dart';
import 'package:muhur/services/receipt_parser.dart';
import 'package:muhur/services/receipt_uploader.dart';
import 'package:muhur/services/share_intent_service.dart';

import '../support/fake_auth_service.dart';

/// Toplu tarama sınırının ("tek işlemde en fazla [PlanService
/// .freeBatchScanLimit] belge") ücretsiz kullanıcıda genel ürün limitinden
/// BAĞIMSIZ, ayrı bir tavan olduğunu doğrular — kasada hiç ürün yokken
/// (kalan hak tamamı: 15) bile tek seferde 5'ten fazla belge işlenmez.
/// Paylaşım akışı ([HomeScreen._handleShareResult] -> `_startBatchScan`)
/// üzerinden tetikleniyor çünkü resim/dosya seçici platform kanallarını
/// mock'lamaya gerek bırakmıyor — `home_screen_share_test.dart`daki AYNI
/// harness.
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

class _FakeUploader implements ReceiptUploader {
  int uploadCount = 0;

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
    return 'users/u1/receipts/toplu$uploadCount.$extension';
  }

  @override
  Future<void> deleteReceipt(String storagePath) async {}
}

class _FakeParser implements ReceiptParser {
  @override
  Future<ParsedReceipt> parseReceipt({
    required String storagePath,
    required String mimeType,
  }) async {
    return ParsedReceipt(
      documentType: ReceiptDocumentType.receipt,
      store: 'Mağaza',
      product: const ParsedReceiptProduct(name: 'Toplu Ürün'),
      purchaseDate: DateTime(2026, 1, 15),
      totalAmount: 100,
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
    tempDir = Directory.systemTemp.createTempSync(
      'home_screen_batch_limit_test',
    );
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  testWidgets('ücretsiz kullanıcı 6 belge paylaşırsa yalnız 5 tanesi işlenir, '
      'kalanı için Pro ekranı (batch_limit) açılır', (tester) async {
    final uploader = _FakeUploader();
    final paths = <String>[];
    for (var i = 0; i < 6; i++) {
      final path = '${tempDir.path}/fatura$i.pdf';
      File(path).writeAsBytesSync([1, 2, 3]);
      paths.add(path);
    }
    final controller = StreamController<ShareIntentResult>();

    await tester.pumpWidget(
      MuhurApp(
        locale: const Locale('tr'),
        home: HomeScreen(
          repository: _FakeRepository(),
          uid: 'u1',
          authService: fakeAuthService(),
          receiptIntakeController: ReceiptIntakeController(
            uploader: uploader,
            parser: _FakeParser(),
            compressImage: (file) async => file,
          ),
          shareEvents: controller.stream,
        ),
      ),
    );
    await tester.pump();

    await tester.runAsync(() async {
      controller.add(
        ShareIntentResult(
          files: [
            for (final path in paths)
              SharedFile(path: path, mimeType: 'application/pdf'),
          ],
        ),
      );
      await _waitUntil(
        tester,
        () => uploader.uploadCount >= PlanService.freeBatchScanLimit,
      );
      // Kuyruk kapanana kadar biraz daha bekleyip pump et — kalan
      // dosyalar `limitSkipped` olarak hızlıca işaretlenir (ağa hiç
      // gitmez), ardından Pro ekranı açılır.
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await tester.pump();
    });
    await tester.pumpAndSettle();

    // Serbest sınır (5) aşılmadı — 6. dosya hiç ağa gönderilmedi.
    expect(uploader.uploadCount, PlanService.freeBatchScanLimit);

    // Limit dolduğu için Pro ekranı (batch_limit) bilgilendirmesiyle açık.
    expect(find.text('Mühür Pro'), findsOneWidget);
    expect(
      find.textContaining('5 belge işlendi, 1 tanesi için limit doldu'),
      findsOneWidget,
    );

    await controller.close();
  });

  testWidgets(
    'Kalan ürün hakkı sınırdan azsa, o daha dar hak geçerli olur (mevcut '
    'davranış korunur)',
    (tester) async {
      final uploader = _FakeUploader();
      final paths = <String>[];
      for (var i = 0; i < 3; i++) {
        final path = '${tempDir.path}/az$i.pdf';
        File(path).writeAsBytesSync([1, 2, 3]);
        paths.add(path);
      }
      final controller = StreamController<ShareIntentResult>();

      // 14 ürünle kalan hak yalnız 1 — toplu tarama sınırı (5) daha geniş
      // olsa da geçerli olan bu daha dar hak.
      final repository = _RepositoryWithProducts(14);

      await tester.pumpWidget(
        MuhurApp(
          locale: const Locale('tr'),
          home: HomeScreen(
            repository: repository,
            uid: 'u1',
            authService: fakeAuthService(),
            receiptIntakeController: ReceiptIntakeController(
              uploader: uploader,
              parser: _FakeParser(),
              compressImage: (file) async => file,
            ),
            shareEvents: controller.stream,
          ),
        ),
      );
      await tester.pump();

      await tester.runAsync(() async {
        controller.add(
          ShareIntentResult(
            files: [
              for (final path in paths)
                SharedFile(path: path, mimeType: 'application/pdf'),
            ],
          ),
        );
        await _waitUntil(tester, () => uploader.uploadCount >= 1);
        await Future<void>.delayed(const Duration(milliseconds: 200));
        await tester.pump();
      });
      await tester.pumpAndSettle();

      expect(uploader.uploadCount, 1);
      expect(find.text('Mühür Pro'), findsOneWidget);

      await controller.close();
    },
  );

  testWidgets(
    // Regresyon: denetci bulgusu — kullanıcı ürün limitinde (15/15) iken
    // "Şimdilik devam et" ile bypass ettiğinde, [_startBatchScan] kalan
    // hakkı BAĞIMSIZ olarak yeniden hesaplıyordu
    // (`PlanService.freeProductLimit - activeProductCount`), bu da hep 0
    // çıkıyor ve bypass'a rağmen HİÇBİR dosya işlenmiyordu. Artık bypass
    // kararı [_startBatchScan]'a taşınıyor ve o TEK işlem için Pro
    // kullanıcı gibi davranıyor.
    'ürün limitinde "Şimdilik devam et" ile bypass edilirse, paylaşılan '
    'TÜM dosyalar işlenir (kalan hak yeniden 0 çıkmaz)',
    (tester) async {
      final uploader = _FakeUploader();
      final paths = <String>[];
      for (var i = 0; i < 3; i++) {
        final path = '${tempDir.path}/bypass$i.pdf';
        File(path).writeAsBytesSync([1, 2, 3]);
        paths.add(path);
      }
      final controller = StreamController<ShareIntentResult>();

      // Tam limitte (15/15) — normalde kalan hak 0, hiçbir dosya
      // işlenmezdi.
      final repository = _RepositoryWithProducts(15);

      await tester.pumpWidget(
        MuhurApp(
          locale: const Locale('tr'),
          home: HomeScreen(
            repository: repository,
            uid: 'u1',
            authService: fakeAuthService(),
            receiptIntakeController: ReceiptIntakeController(
              uploader: uploader,
              parser: _FakeParser(),
              compressImage: (file) async => file,
            ),
            shareEvents: controller.stream,
          ),
        ),
      );
      await tester.pump();

      controller.add(
        ShareIntentResult(
          files: [
            for (final path in paths)
              SharedFile(path: path, mimeType: 'application/pdf'),
          ],
        ),
      );
      await tester.pumpAndSettle();

      // Paylaşım, ürün eklemeden önceki genel limit gate'ine takılır
      // (trigger: 'limit') — henüz hiçbir dosya ağa gitmedi.
      expect(find.text('Mühür Pro'), findsOneWidget);
      expect(uploader.uploadCount, 0);

      await tester.tap(find.byKey(const Key('proContinueForNow')));
      await tester.pump();

      await tester.runAsync(() async {
        await _waitUntil(tester, () => uploader.uploadCount >= 3);
        await Future<void>.delayed(const Duration(milliseconds: 200));
        await tester.pump();
      });
      await tester.pumpAndSettle();

      // Bypass, bu tek işlem için Pro gibi davranmalı — 3 dosyanın 3'ü de
      // işlendi, kalan hak yeniden 0'a düşüp akışı durdurmadı.
      expect(uploader.uploadCount, 3);
      // Hiç dosya atlanmadığı için "batch_limit" Pro ekranı tekrar
      // açılmaz.
      expect(find.text('Mühür Pro'), findsNothing);

      await controller.close();
    },
  );
}

class _RepositoryWithProducts implements ProductRepository {
  final int count;

  _RepositoryWithProducts(this.count);

  @override
  Stream<List<Product>> watchProducts() => Stream.value(
    List.generate(
      count,
      (i) => Product(
        id: 'p$i',
        name: 'Ürün $i',
        store: 'Mağaza',
        categoryId: 'electronics',
        purchaseDate: DateTime(2026, 1, 1),
        amountValue: 100,
        warrantyMonths: 12,
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      ),
    ),
  );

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
