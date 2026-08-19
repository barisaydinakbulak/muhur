import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/data/product_repository.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/home_screen.dart';
import 'package:muhur/services/add_product_hint_service.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';

import '../support/fake_auth_service.dart';

/// Kasa ekranı (kök rota) tek başına ürün içermez — spotlight FAB'a
/// odaklandığı için ürün listesi bu senaryolarda önemsiz.
class _EmptyRepository implements ProductRepository {
  const _EmptyRepository();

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

Future<void> _pump(
  WidgetTester tester, {
  required AddProductHintService hintService,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: HomeScreen(
        repository: const _EmptyRepository(),
        authService: fakeAuthService(),
        addProductHintService: hintService,
      ),
    ),
  );
  // İlk frame bittikten sonra `initState`teki `addPostFrameCallback` içinde
  // sırayla `hasSeenAddProductHint()` ve `markSeen()` `await`lenir; her biri
  // ayrı bir mikro görev turu ister. `pumpAndSettle` KULLANILMAZ: nabız
  // halkası `AnimationController.repeat()` ile SONSUZ döner, asla bitmez.
  for (var i = 0; i < 5; i++) {
    await tester.pump();
  }
}

void main() {
  group('Ana ekran — ürün ekleme spotlight (ilk açılış ipucu)', () {
    testWidgets('görülmemişse FAB etrafında spotlight gösterilir', (
      tester,
    ) async {
      var markSeenCalled = false;
      final hintService = AddProductHintService(
        hasSeenHint: () async => false,
        markSeen: () async => markSeenCalled = true,
      );

      await _pump(tester, hintService: hintService);

      expect(find.byKey(const Key('addProductSpotlight')), findsOneWidget);
      expect(find.text('Fatura/fiş eklemek için buraya dokun'), findsOneWidget);
      expect(markSeenCalled, isTrue);

      // Temizlik: nabız animasyonu + otomatik-kapanma zamanlayıcısı test
      // bitmeden iptal edilmeli (dokununca kapatma zaten aşağıda ayrıca
      // test ediliyor).
      await tester.tap(find.byKey(const Key('addProductSpotlightBarrier')));
      await tester.pump();
    });

    testWidgets('daha önce görüldüyse (bayrak set) bir daha gösterilmez', (
      tester,
    ) async {
      var markSeenCalled = false;
      final hintService = AddProductHintService(
        hasSeenHint: () async => true,
        markSeen: () async => markSeenCalled = true,
      );

      await _pump(tester, hintService: hintService);

      expect(find.byKey(const Key('addProductSpotlight')), findsNothing);
      expect(markSeenCalled, isFalse);
    });

    testWidgets('ekranın herhangi bir yerine dokununca hemen kapanır', (
      tester,
    ) async {
      final hintService = AddProductHintService(
        hasSeenHint: () async => false,
        markSeen: () async {},
      );

      await _pump(tester, hintService: hintService);
      expect(find.byKey(const Key('addProductSpotlight')), findsOneWidget);

      // Balonun/halkanın kendisine dokunmak bile kapatmalı — o katmanlar
      // `IgnorePointer` ile sarmalı, dokunuş alttaki tam ekran bariyere
      // geçer.
      await tester.tapAt(const Offset(10, 10));
      await tester.pump();

      expect(find.byKey(const Key('addProductSpotlight')), findsNothing);
    });

    testWidgets(
      'birkaç saniye sonra kullanıcı dokunmasa da otomatik kaybolur',
      (tester) async {
        final hintService = AddProductHintService(
          hasSeenHint: () async => false,
          markSeen: () async {},
        );

        await _pump(tester, hintService: hintService);
        expect(find.byKey(const Key('addProductSpotlight')), findsOneWidget);

        await tester.pump(const Duration(seconds: 3));

        expect(find.byKey(const Key('addProductSpotlight')), findsNothing);
      },
    );
  });
}
