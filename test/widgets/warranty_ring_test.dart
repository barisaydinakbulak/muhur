import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/widgets/warranty_ring.dart';

/// [_RingPainter] (kütüphane-özel) alanlarına `dynamic` üzerinden erişir —
/// alan adları (`fraction` vb.) altçizgisiz olduğu için erişilebilir, yalnız
/// sınıf adı dışa kapalı.
double _paintedFraction(WidgetTester tester) {
  final customPaint = tester.widget<CustomPaint>(
    find
        .descendant(
          of: find.byType(WarrantyRing),
          matching: find.byType(CustomPaint),
        )
        .first,
  );
  return (customPaint.painter as dynamic).fraction as double;
}

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  bool disableAnimations = false,
}) {
  return tester.pumpWidget(
    MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: Scaffold(body: Center(child: child)),
      ),
    ),
  );
}

void main() {
  group('WarrantyRing — halka dolum animasyonu', () {
    testWidgets(
      'Açılışta 0 fraction ile başlar, 800ms sonunda hedef orana ulaşır',
      (tester) async {
        await _pump(
          tester,
          const WarrantyRing(
            remainingDays: 50,
            totalWarrantyDays: 100,
            ringColor: Colors.green,
            trackColor: Colors.grey,
          ),
        );

        // İlk karede animasyon henüz başlamış (fraction hedefin altında).
        expect(_paintedFraction(tester), lessThan(0.5));

        await tester.pump(const Duration(milliseconds: 800));
        expect(_paintedFraction(tester), closeTo(0.5, 0.001));
      },
    );

    testWidgets(
      'disableAnimations açıkken ilk karede doğrudan hedef orana çizilir '
      '(animasyon atlanır)',
      (tester) async {
        await _pump(
          tester,
          const WarrantyRing(
            remainingDays: 25,
            totalWarrantyDays: 100,
            ringColor: Colors.red,
            trackColor: Colors.grey,
          ),
          disableAnimations: true,
        );

        // pump() yok — ilk (ve tek) çizimde bile hedef oran hazır olmalı.
        expect(_paintedFraction(tester), closeTo(0.25, 0.001));
      },
    );
  });

  group('WarrantyRing — büyük halka etiketi', () {
    testWidgets('Rakam tabular figürlerle çizilir (zıplamasız hizalanır)', (
      tester,
    ) async {
      await _pump(
        tester,
        const WarrantyRing(
          remainingDays: 10,
          totalWarrantyDays: 100,
          ringColor: Colors.red,
          trackColor: Colors.grey,
          size: 136,
          strokeWidth: 13,
          large: true,
        ),
        disableAnimations: true,
      );

      final richText = tester
          .widgetList<RichText>(find.byType(RichText))
          .firstWhere((rt) => rt.text.toPlainText().startsWith('10'));
      // Text.rich, verilen TextSpan'i bir dış sarmalayıcının (DefaultTextStyle
      // birleştirmesi için) çocuğu yapar — asıl stil bir seviye içeride.
      final wrapper = richText.text as TextSpan;
      final numberSpan = wrapper.children!.first as TextSpan;
      expect(
        numberSpan.style?.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
    });

    testWidgets(
      'Detay boyutunda (>=120px) "GÜN KALDI" alt başlığı gösterilir, hero '
      'boyutunda (80px) gösterilmez',
      (tester) async {
        await _pump(
          tester,
          const WarrantyRing(
            remainingDays: 10,
            totalWarrantyDays: 100,
            ringColor: Colors.red,
            trackColor: Colors.grey,
            size: 136,
            strokeWidth: 13,
            large: true,
          ),
          disableAnimations: true,
        );
        expect(find.text('GÜN KALDI'), findsOneWidget);

        await _pump(
          tester,
          const WarrantyRing(
            remainingDays: 10,
            totalWarrantyDays: 100,
            ringColor: Colors.red,
            trackColor: Colors.grey,
            size: 80,
            strokeWidth: 10,
            large: true,
          ),
          disableAnimations: true,
        );
        expect(find.text('GÜN KALDI'), findsNothing);
      },
    );

    // Saha denetimi 2026-08-20: "731ᵍ" + altında "GÜN KALDI" birlikte
    // "731 gün gün kaldı" gibi okunuyordu ve küçük "g" gram sanılıyordu.
    testWidgets(
      'Altyazı gösterilen halkada rakamın "g" soneki YOK; hero halkasında var',
      (tester) async {
        await _pump(
          tester,
          const WarrantyRing(
            remainingDays: 731,
            totalWarrantyDays: 731,
            ringColor: Colors.green,
            trackColor: Colors.grey,
            size: 136,
            strokeWidth: 13,
            large: true,
          ),
          disableAnimations: true,
        );

        expect(find.text('GÜN KALDI'), findsOneWidget);
        final detailText = tester
            .widgetList<RichText>(find.byType(RichText))
            .map((rt) => rt.text.toPlainText())
            .firstWhere((t) => t.startsWith('731'));
        expect(detailText, '731', reason: '"731g" birim tekrarı');

        // Hero (80px) halkasında altyazı yok — birim orada sonekle taşınır.
        await _pump(
          tester,
          const WarrantyRing(
            remainingDays: 731,
            totalWarrantyDays: 731,
            ringColor: Colors.green,
            trackColor: Colors.grey,
            size: 80,
            strokeWidth: 10,
            large: true,
          ),
          disableAnimations: true,
        );

        final heroText = tester
            .widgetList<RichText>(find.byType(RichText))
            .map((rt) => rt.text.toPlainText())
            .firstWhere((t) => t.startsWith('731'));
        expect(heroText, '731g');
      },
    );
  });
}
