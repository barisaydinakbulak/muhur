import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/data/inbox_repository.dart';
import 'package:muhur/data/product_repository.dart';
import 'package:muhur/models/inbox_item.dart';
import 'package:muhur/models/parsed_receipt.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/main.dart';
import 'package:muhur/screens/add_product_screen.dart';
import 'package:muhur/screens/home_screen.dart';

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

class _FakeInboxRepository implements InboxRepository {
  final StreamController<List<InboxItem>> _controller;
  final StreamController<List<InboxItem>> _failedController;
  final List<String> deletedIds = [];
  final List<List<String>> deleteAllCalls = [];

  /// [failedController] verilmezse hiç yayın yapmayan bir stream kullanılır
  /// — mevcut "onay bekliyor" testleri "okunamadı" şeridini hiç görmez,
  /// davranış değişmez.
  _FakeInboxRepository(
    this._controller, {
    StreamController<List<InboxItem>>? failedController,
  }) : _failedController =
           failedController ?? StreamController<List<InboxItem>>.broadcast();

  @override
  Stream<List<InboxItem>> watchPendingReview() => _controller.stream;

  @override
  Future<void> deleteItem(String id) async {
    deletedIds.add(id);
  }

  @override
  Stream<List<InboxItem>> watchFailed() => _failedController.stream;

  @override
  Future<void> deleteAll(List<String> ids) async {
    deleteAllCalls.add(ids);
  }
}

InboxItem _pendingItem(String id, {String name = 'E-posta Ürünü'}) {
  return InboxItem(
    id: id,
    status: InboxItemStatus.pendingReview,
    parsed: ParsedReceipt(
      documentType: ReceiptDocumentType.receipt,
      store: 'E-posta Mağazası',
      product: ParsedReceiptProduct(name: name),
      purchaseDate: DateTime(2026, 1, 1),
      totalAmount: 999,
      category: 'electronics',
      otherItems: const [],
      confidence: const ParsedReceiptConfidence(
        store: 0.9,
        productName: 0.9,
        purchaseDate: 0.9,
        totalAmount: 0.9,
      ),
      model: 'claude-haiku-4-5',
    ),
    receiptStoragePath: 'users/u1/receipts/email-$id',
    mimeType: 'application/pdf',
  );
}

void main() {
  testWidgets('inbox boşsa gelen kutusu şeridi görünmez', (tester) async {
    final controller = StreamController<List<InboxItem>>();
    addTearDown(controller.close);

    await tester.pumpWidget(
      MuhurApp(
        locale: const Locale('tr'),
        home: HomeScreen(
          repository: _FakeRepository(),
          uid: 'u1',
          authService: fakeAuthService(),
          inboxRepository: _FakeInboxRepository(controller),
        ),
      ),
    );
    controller.add(const []);
    await tester.pump();

    expect(find.textContaining('onay bekliyor'), findsNothing);
  });

  testWidgets(
    '2 e-posta faturası bekliyorsa şerit sayıyı gösterir; dokununca ilkinin '
    'AI Onay ekranı açılır',
    (tester) async {
      final controller = StreamController<List<InboxItem>>();
      addTearDown(controller.close);

      await tester.pumpWidget(
        MuhurApp(
          locale: const Locale('tr'),
          home: HomeScreen(
            repository: _FakeRepository(),
            uid: 'u1',
            authService: fakeAuthService(),
            inboxRepository: _FakeInboxRepository(controller),
          ),
        ),
      );
      controller.add([_pendingItem('i1'), _pendingItem('i2', name: 'İkinci')]);
      await tester.pump();

      expect(find.text('2 e-posta faturası onay bekliyor'), findsOneWidget);

      await tester.tap(find.text('2 e-posta faturası onay bekliyor'));
      await tester.pumpAndSettle();

      expect(find.byType(AddProductScreen), findsOneWidget);
      expect(find.text('E-posta Ürünü'), findsOneWidget);
    },
  );

  testWidgets('onaylanınca ürün eklenir ve inbox dokümanı silinir', (
    tester,
  ) async {
    final controller = StreamController<List<InboxItem>>();
    addTearDown(controller.close);
    final repository = _FakeRepository();
    final inboxRepository = _FakeInboxRepository(controller);

    // uid: null — AddProductScreen'in kayıt sonrası bildirim izni akışı
    // (NotificationService.onProductSaved) yalnız uid varken tetiklenir ve
    // gerçek SharedPreferences'a dokunur; burada inbox onay+silme akışını
    // izole test ediyoruz (notificationService enjeksiyonu bu yoldan
    // erişilebilir değil — bkz. add_product_screen_test.dart'taki ayrı
    // "bildirim dialoğu" testleri).
    await tester.pumpWidget(
      MuhurApp(
        locale: const Locale('tr'),
        home: HomeScreen(
          repository: repository,
          authService: fakeAuthService(),
          inboxRepository: inboxRepository,
        ),
      ),
    );
    controller.add([_pendingItem('i1')]);
    await tester.pump();

    await tester.tap(find.text('1 e-posta faturası onay bekliyor'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Kasaya ekle'));
    await tester.pumpAndSettle();

    expect(repository.added, hasLength(1));
    expect(inboxRepository.deletedIds, ['i1']);
    expect(find.text('Kasaya eklendi'), findsOneWidget);
  });

  testWidgets('okunamayan e-posta yoksa "okunamadı" şeridi görünmez', (
    tester,
  ) async {
    final controller = StreamController<List<InboxItem>>();
    addTearDown(controller.close);
    final failedController = StreamController<List<InboxItem>>();
    addTearDown(failedController.close);

    await tester.pumpWidget(
      MuhurApp(
        locale: const Locale('tr'),
        home: HomeScreen(
          repository: _FakeRepository(),
          uid: 'u1',
          authService: fakeAuthService(),
          inboxRepository: _FakeInboxRepository(
            controller,
            failedController: failedController,
          ),
        ),
      ),
    );
    controller.add(const []);
    failedController.add(const []);
    await tester.pump();

    expect(find.textContaining('okunamadı'), findsNothing);
  });

  testWidgets(
    '2 okunamayan e-posta varsa şerit sayıyı gösterir; dokununca tarih + '
    'neden listelenir; Temizle ile deleteAll çağrılır',
    (tester) async {
      final controller = StreamController<List<InboxItem>>();
      addTearDown(controller.close);
      final failedController = StreamController<List<InboxItem>>();
      addTearDown(failedController.close);
      final inboxRepository = _FakeInboxRepository(
        controller,
        failedController: failedController,
      );

      await tester.pumpWidget(
        MuhurApp(
          locale: const Locale('tr'),
          home: HomeScreen(
            repository: _FakeRepository(),
            uid: 'u1',
            authService: fakeAuthService(),
            inboxRepository: inboxRepository,
          ),
        ),
      );
      controller.add(const []);
      failedController.add([
        InboxItem(
          id: 'f1',
          status: InboxItemStatus.failedNoAttachment,
          receivedAt: DateTime(2026, 8, 10),
        ),
        InboxItem(
          id: 'f2',
          status: InboxItemStatus.failedParse,
          receivedAt: DateTime(2026, 8, 12),
        ),
      ]);
      await tester.pump();

      expect(find.text('2 e-posta okunamadı'), findsOneWidget);

      await tester.tap(find.text('2 e-posta okunamadı'));
      await tester.pumpAndSettle();

      expect(find.text('Okunamayan e-postalar'), findsOneWidget);
      expect(find.text('10.08.2026'), findsOneWidget);
      expect(find.text('Ekinde fatura yoktu'), findsOneWidget);
      expect(find.text('12.08.2026'), findsOneWidget);
      expect(find.text('Belge okunamadı'), findsOneWidget);

      await tester.tap(find.text('Temizle'));
      await tester.pumpAndSettle();

      expect(inboxRepository.deleteAllCalls, [
        ['f1', 'f2'],
      ]);
      expect(find.text('Kayıtlar temizlendi'), findsOneWidget);
    },
  );

  testWidgets(
    'onay bekleyen VE okunamayan e-posta aynı anda varsa her iki şerit de '
    'görünür, onay bekliyor şeridinin davranışı değişmez',
    (tester) async {
      final controller = StreamController<List<InboxItem>>();
      addTearDown(controller.close);
      final failedController = StreamController<List<InboxItem>>();
      addTearDown(failedController.close);

      await tester.pumpWidget(
        MuhurApp(
          locale: const Locale('tr'),
          home: HomeScreen(
            repository: _FakeRepository(),
            uid: 'u1',
            authService: fakeAuthService(),
            inboxRepository: _FakeInboxRepository(
              controller,
              failedController: failedController,
            ),
          ),
        ),
      );
      controller.add([_pendingItem('i1')]);
      failedController.add([
        InboxItem(id: 'f1', status: InboxItemStatus.failedParse),
      ]);
      await tester.pump();

      expect(find.text('1 e-posta faturası onay bekliyor'), findsOneWidget);
      expect(find.text('1 e-posta okunamadı'), findsOneWidget);

      await tester.tap(find.text('1 e-posta faturası onay bekliyor'));
      await tester.pumpAndSettle();

      expect(find.byType(AddProductScreen), findsOneWidget);
    },
  );
}
