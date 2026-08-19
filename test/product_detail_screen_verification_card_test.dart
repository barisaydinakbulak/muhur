import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/data/product_repository.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/product_detail_screen.dart';
import 'package:muhur/services/verification_card_service.dart';
import 'package:muhur/theme/app_theme.dart';
import 'package:muhur/widgets/verification_card.dart';

/// "Doğrulama Kartı oluştur" akışının [ProductDetailScreen] üzerinden uçtan
/// uca kablolanmasını doğrular — kart WİDGET davranışı (maskeleme/filigran/
/// taşma) `test/widgets/verification_card_test.dart`da, servis davranışı
/// `test/services/verification_card_service_test.dart`da ayrıca test edilir;
/// burada yalnız "düğme -> sheet -> gizlilik seçenekleri -> paylaşım servisi"
/// bağlantısı doğrulanır.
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

Product _product({String? serialNumber = 'TR1234567890123'}) {
  final now = DateTime.now();
  return Product(
    id: 'p1',
    name: 'iPhone 15',
    brand: 'Apple',
    serialNumber: serialNumber,
    store: 'Apple',
    categoryId: 'electronics',
    purchaseDate: now,
    amountValue: 46999,
    warrantyMonths: 12,
    createdAt: now,
    updatedAt: now,
  );
}

/// Yeni "Doğrulama Kartı oluştur" düğmesi + kart önizlemesi listeyi
/// uzattığından varsayılan (800x600) test görüntü alanında ekranın alt kısmı
/// (düğme, bildirim tercihleri) hiç İNŞA EDİLMEZ (`SliverList` görüntü alanı
/// + önbellek payının dışında kalır) — gerçek bir telefon boyutuna yakın,
/// uzun bir görüntü alanı veriyoruz (bkz. `product_detail_screen_test.dart`
/// içindeki kardeş testlerin aynı nedenle kullandığı `Size(400, 1400)`).
Future<void> _pumpScreen(
  WidgetTester tester, {
  required Product product,
  VerificationCardService? cardService,
}) {
  tester.view.physicalSize = const Size(400, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  return tester.pumpWidget(
    MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.light,
      home: ProductDetailScreen(
        product: product,
        repository: _FakeRepository(),
        verificationCardService: cardService,
      ),
    ),
  );
}

/// Belirli bir etiketin bulunduğu `_ToggleRow`daki [Switch]'i bulur. Modal
/// bottom sheet açıkken alttaki ekran ağaçtan KALKMAZ (bildirim tercihleri
/// için de Switch'ler var) — `find.byType(Switch)` tek başına belirsiz
/// olduğundan etiketin en yakın `Row` atasının içindeki Switch'i hedefleriz.
Finder _switchNear(String label) {
  final row = find
      .ancestor(of: find.text(label), matching: find.byType(Row))
      .first;
  return find.descendant(of: row, matching: find.byType(Switch));
}

/// Yalnız [VerificationCard] önizlemesinin İÇİNDE arar. Alttaki
/// [ProductDetailScreen] de aynı ürünün tutarını/seri no'sunu KENDİ
/// (gizlilik seçeneklerinden etkilenmeyen) bilgi kartında gösterir — sheet
/// açıkken o ekran ağaçtan kalkmadığından düz `find.text`/`textContaining`
/// iki eşleşme bulup testi belirsizleştirir.
Finder _inCard(Finder matching) {
  return find.descendant(of: find.byType(VerificationCard), matching: matching);
}

void main() {
  testWidgets(
    '"Doğrulama Kartı oluştur" dokununca sheet açılır; canlı önizleme + '
    'varsayılan gizlilik seçenekleri (tutar AÇIK, seri no KAPALI) gösterilir',
    (tester) async {
      await _pumpScreen(tester, product: _product());
      await tester.pump();

      await tester.tap(find.text('Doğrulama Kartı oluştur'));
      await tester.pumpAndSettle();

      expect(find.text('Doğrulama Kartı'), findsOneWidget);
      expect(find.byType(VerificationCard), findsOneWidget);
      expect(find.text('Tutarı göster'), findsOneWidget);
      expect(find.text('Seri numarasını göster'), findsOneWidget);

      // Varsayılan: tutar AÇIK (₺ görünür), seri no KAPALI (maskeli).
      // _inCard: alttaki ekran da aynı tutarı kendi bilgi kartında
      // gösterdiğinden düz find.textContaining iki eşleşme bulurdu.
      expect(_inCard(find.textContaining('₺46.999')), findsOneWidget);
      expect(_inCard(find.text('••••0123')), findsOneWidget);

      final amountSwitch = tester.widget<Switch>(_switchNear('Tutarı göster'));
      expect(amountSwitch.value, isTrue);
      final serialSwitch = tester.widget<Switch>(
        _switchNear('Seri numarasını göster'),
      );
      expect(serialSwitch.value, isFalse);
    },
  );

  testWidgets(
    'Seri numarası olmayan üründe "Seri numarasını göster" seçeneği hiç '
    'gösterilmez',
    (tester) async {
      await _pumpScreen(tester, product: _product(serialNumber: null));
      await tester.pump();

      await tester.tap(find.text('Doğrulama Kartı oluştur'));
      await tester.pumpAndSettle();

      expect(find.text('Seri numarasını göster'), findsNothing);
      expect(find.text('Tutarı göster'), findsOneWidget);
    },
  );

  testWidgets(
    '"Seri numarasını göster" açılınca önizleme tam seri numarayı gösterir',
    (tester) async {
      await _pumpScreen(tester, product: _product());
      await tester.pump();

      await tester.tap(find.text('Doğrulama Kartı oluştur'));
      await tester.pumpAndSettle();

      await tester.tap(_switchNear('Seri numarasını göster'));
      await tester.pumpAndSettle();

      expect(_inCard(find.text('TR1234567890123')), findsOneWidget);
      expect(_inCard(find.text('••••0123')), findsNothing);
    },
  );

  testWidgets('"Tutarı göster" kapatılınca önizlemede tutar kaybolur', (
    tester,
  ) async {
    await _pumpScreen(tester, product: _product());
    await tester.pump();

    await tester.tap(find.text('Doğrulama Kartı oluştur'));
    await tester.pumpAndSettle();

    await tester.tap(_switchNear('Tutarı göster'));
    await tester.pumpAndSettle();

    // Alttaki ekran KENDİ bilgi kartında tutarı her zaman gösterir (gizlilik
    // seçeneği yalnız kartı etkiler) — bu yüzden _inCard ile SADECE önizleme
    // içinde arıyoruz.
    expect(_inCard(find.textContaining('₺')), findsNothing);
  });

  testWidgets(
    'Paylaş: seçili gizlilik tercihleriyle VerificationCardService.shareCard '
    'doğru parametrelerle çağrılır, sheet kapanır',
    (tester) async {
      VerificationCard? sharedCard;
      String? sharedPath;
      String? sharedText;
      // Üç adımı da (render/dosya yazımı/paylaşım) sahteyle değiştiriyoruz —
      // gerçek render (Overlay+SVG) veya gerçek dart:io G/Ç'ye HİÇ
      // dokunulmaz, bu yüzden burada `tester.runAsync` gerekmez (gerçek
      // dosya yazımı yalnız `verification_card_service_test.dart`da, izole
      // test edilir — bkz. oradaki gerekçe notu).
      final service = VerificationCardService(
        renderer: (context, card) async {
          sharedCard = card;
          return Uint8List.fromList([1, 2, 3]);
        },
        fileWriter: (bytes, productId) async =>
            '/fake/tmp/muhur-dogrulama-$productId.png',
        sharer: (path, text) async {
          sharedPath = path;
          sharedText = text;
        },
      );

      await _pumpScreen(tester, product: _product(), cardService: service);
      await tester.pump();

      await tester.tap(find.text('Doğrulama Kartı oluştur'));
      await tester.pumpAndSettle();

      // Seri no gösterimini AÇ, sonra paylaş — kartın toggle durumunu
      // yansıttığını doğrula.
      await tester.tap(_switchNear('Seri numarasını göster'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'Paylaş'));
      await tester.pumpAndSettle();

      expect(sharedCard, isNotNull);
      expect(sharedCard!.showAmount, isTrue);
      expect(sharedCard!.showSerialNumber, isTrue);
      // RevenueCat henüz canlı değil — herkes ücretsiz kabul edilir.
      expect(sharedCard!.isPro, isFalse);
      expect(sharedText, 'iPhone 15');
      expect(sharedPath, '/fake/tmp/muhur-dogrulama-p1.png');

      // Sheet kapandı.
      expect(find.text('Doğrulama Kartı'), findsNothing);
    },
  );

  testWidgets('Paylaşım hata verirse sheet açık kalır ve SnackBar gösterilir', (
    tester,
  ) async {
    final service = VerificationCardService(
      renderer: (context, card) async => Uint8List.fromList([1]),
      fileWriter: (bytes, productId) async => '/fake/tmp/x.png',
      sharer: (path, text) async => throw Exception('paylaşım hatası'),
    );

    await _pumpScreen(tester, product: _product(), cardService: service);
    await tester.pump();

    await tester.tap(find.text('Doğrulama Kartı oluştur'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Paylaş'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Kart oluşturulamadı'), findsOneWidget);
    // Sheet hâlâ açık.
    expect(find.text('Doğrulama Kartı'), findsOneWidget);
  });

  testWidgets(
    '360dp genişlikte, 1.3x textScaler ve koyu temada giriş düğmesi taşma '
    'olmadan render edilir',
    (tester) async {
      // "Yetkili servis" satırı eklendiğinden liste uzadı (bu ürünün
      // markası "Apple") — bkz. product_detail_screen_test.dart'taki AYNI
      // gerekçe. Genişlik (360) taşma stresi için dar kalır, yükseklik
      // cömertleştirilir.
      tester.view.physicalSize = const Size(360, 1300);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 1300),
            textScaler: TextScaler.linear(1.3),
          ),
          child: MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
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
      expect(find.text('Doğrulama Kartı oluştur'), findsOneWidget);
    },
  );

  // Saha denetimi 2026-08-20: sheet'in birincil eylemi olan "Paylaş",
  // ElevatedButton'un Material 3 varsayılanıyla soluk gri-yeşil bir yüzeydi
  // ve sayfadaki en zayıf buton gibi duruyordu.
  for (final (themeName, theme) in [
    ('aydınlık', AppTheme.light),
    ('koyu', AppTheme.dark),
  ]) {
    testWidgets(
      '"Paylaş" birincil eylem: marka rengiyle DOLU çizilir ($themeName tema)',
      (tester) async {
        tester.view.physicalSize = const Size(400, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: theme,
            home: ProductDetailScreen(
              product: _product(),
              repository: _FakeRepository(),
            ),
          ),
        );
        await tester.pump();
        await tester.tap(find.text('Doğrulama Kartı oluştur'));
        await tester.pumpAndSettle();

        final button = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Paylaş'),
        );
        const enabled = <WidgetState>{};
        expect(
          button.style?.backgroundColor?.resolve(enabled),
          theme.colorScheme.primary,
          reason: 'Dolgu marka rengi olmalı',
        );
        expect(
          button.style?.foregroundColor?.resolve(enabled),
          theme.colorScheme.onPrimary,
        );
      },
    );
  }
}
