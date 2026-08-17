import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/services/verification_card_service.dart';
import 'package:muhur/widgets/verification_card.dart';

Product _product() {
  final now = DateTime.now();
  return Product(
    id: 'p1',
    name: 'iPhone 15',
    store: 'Apple',
    categoryId: 'electronics',
    purchaseDate: now,
    amountValue: 46999,
    warrantyMonths: 12,
    createdAt: now,
    updatedAt: now,
  );
}

VerificationCard _card({bool isPro = false}) => VerificationCard(
  product: _product(),
  showAmount: true,
  showSerialNumber: false,
  isPro: isPro,
  generatedAt: DateTime(2026, 8, 17),
);

/// [VerificationCardService.shareCard] bir [BuildContext] gerektirir (gerçek
/// uygulamada [Overlay]'e mount için) — burada minik bir host widget'tan
/// gerçek bir context üretiyoruz.
Future<BuildContext> _pumpContext(WidgetTester tester) async {
  late BuildContext captured;
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) {
          captured = context;
          return const SizedBox.shrink();
        },
      ),
    ),
  );
  return captured;
}

void main() {
  group('VerificationCardService.shareCard — orkestrasyon (üç adım da sahte)', () {
    // Bu grupta renderer/fileWriter/sharer ÜÇÜ DE sahte — gerçek render
    // (Overlay+SVG) veya gerçek dart:io G/Ç'ye HİÇ dokunulmaz, bu yüzden
    // `tester.runAsync` gerekmez (bkz. `writeVerificationCardPngToTempFile`
    // grubu: gerçek dosya yazımı yalnız ORADA, izole test edilir).
    testWidgets(
      'render -> dosya yazımı -> paylaşım sırasıyla, doğru parametrelerle '
      'çağrılır',
      (tester) async {
        final context = await _pumpContext(tester);
        final bytes = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1, 2, 3]);
        final calls = <String>[];

        BuildContext? renderCtx;
        VerificationCard? renderedCard;
        Uint8List? writtenBytes;
        String? writtenProductId;
        String? sharedPath;
        String? sharedText;

        final service = VerificationCardService(
          renderer: (ctx, card) async {
            calls.add('render');
            renderCtx = ctx;
            renderedCard = card;
            return bytes;
          },
          fileWriter: (b, productId) async {
            calls.add('write');
            writtenBytes = b;
            writtenProductId = productId;
            return '/fake/tmp/muhur-dogrulama-$productId.png';
          },
          sharer: (path, text) async {
            calls.add('share');
            sharedPath = path;
            sharedText = text;
          },
        );

        final card = _card();
        await service.shareCard(
          context,
          card: card,
          productId: 'p1',
          shareText: 'iPhone 15',
        );

        expect(calls, ['render', 'write', 'share']);
        expect(renderCtx, context);
        expect(renderedCard, same(card));
        expect(writtenBytes, bytes);
        expect(writtenProductId, 'p1');
        expect(sharedPath, '/fake/tmp/muhur-dogrulama-p1.png');
        expect(sharedText, 'iPhone 15');
      },
    );

    testWidgets(
      'render hata fırlatırsa dosya yazımı/paylaşım hiç çağrılmaz, hata '
      'yukarı iletilir',
      (tester) async {
        final context = await _pumpContext(tester);
        var writeCalled = false;
        var shareCalled = false;

        final service = VerificationCardService(
          renderer: (ctx, card) async => throw Exception('render patladı'),
          fileWriter: (b, productId) async {
            writeCalled = true;
            return 'x';
          },
          sharer: (path, text) async => shareCalled = true,
        );

        await expectLater(
          service.shareCard(
            context,
            card: _card(),
            productId: 'p1',
            shareText: 'x',
          ),
          throwsA(isException),
        );
        expect(writeCalled, isFalse);
        expect(shareCalled, isFalse);
      },
    );

    testWidgets(
      'dosya yazımı hata fırlatırsa paylaşım hiç çağrılmaz, hata yukarı '
      'iletilir',
      (tester) async {
        final context = await _pumpContext(tester);
        var shareCalled = false;

        final service = VerificationCardService(
          renderer: (ctx, card) async => Uint8List.fromList([1]),
          fileWriter: (b, productId) async =>
              throw Exception('disk dolu'),
          sharer: (path, text) async => shareCalled = true,
        );

        await expectLater(
          service.shareCard(
            context,
            card: _card(),
            productId: 'p1',
            shareText: 'x',
          ),
          throwsA(isException),
        );
        expect(shareCalled, isFalse);
      },
    );

    testWidgets('farklı productId farklı dosya adına yazılır', (
      tester,
    ) async {
      final context = await _pumpContext(tester);
      final writtenIds = <String>[];

      final service = VerificationCardService(
        renderer: (ctx, card) async => Uint8List.fromList([1]),
        fileWriter: (b, productId) async {
          writtenIds.add(productId);
          return 'muhur-dogrulama-$productId.png';
        },
        sharer: (path, text) async {},
      );

      await service.shareCard(
        context,
        card: _card(),
        productId: 'abc',
        shareText: 'x',
      );
      await service.shareCard(
        context,
        card: _card(),
        productId: 'xyz',
        shareText: 'x',
      );

      expect(writtenIds, ['abc', 'xyz']);
    });

    testWidgets('varsayılan kurucu: renderer/fileWriter/sharer verilmezse '
        'hata fırlatmaz', (tester) async {
      // Yalnız enjeksiyonsuz kurucunun derlendiğini/çalıştığını doğrular —
      // gerçek render/G/Ç burada TETİKLENMEZ (shareCard() çağrılmıyor).
      expect(VerificationCardService(), isNotNull);
    });
  });

  group('writeVerificationCardPngToTempFile — gerçek dart:io dosya yazımı', () {
    testWidgets(
      'baytları geçici dizine <productId>.png olarak yazar ve yolunu döner',
      (tester) async {
        final bytes = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1, 2, 3]);
        String? path;

        // runAsync GEREKİR: bu gerçek, ASENKRON dart:io G/Ç'dir
        // (flush:true) — flutter_test'in sahte-async saat/olay döngüsü
        // gerçek OS G/Ç tamamlanma callback'ini asla çalıştırmaz; runAsync
        // olmadan bu satır SONSUZA DEK asılı kalır. Burada TEK BAŞINA
        // (widget pompalama/animasyon karışmadan) çağrıldığından güvenli —
        // ekran kablolama testlerinde bunu YAPMIYORUZ, onun yerine bu adımı
        // sahteyle değiştiriyoruz (bkz. product_detail_screen_verification
        // _card_test.dart).
        await tester.runAsync(() async {
          path = await writeVerificationCardPngToTempFile(bytes, 'p42');
        });

        expect(path, isNotNull);
        expect(path, endsWith('muhur-dogrulama-p42.png'));

        final written = File(path!);
        addTearDown(() {
          if (written.existsSync()) written.deleteSync();
        });
        expect(written.existsSync(), isTrue);
        expect(written.readAsBytesSync(), bytes);
      },
    );
  });
}
