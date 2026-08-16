import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/theme/app_theme.dart';
import 'package:muhur/widgets/vault_hero_card.dart';
import 'package:muhur/widgets/warranty_ring.dart';

/// [remainingWarrantyDays] tam olarak [remainingDays] gün çıkacak şekilde bir
/// satın alma tarihi arar (bkz. test/home_screen_content_test.dart'taki eşi —
/// ay bazlı garanti hesabı gün kırpması yaptığından basit bir çıkarma
/// güvenilir değil).
Product _product({
  required String id,
  required int remainingDays,
  int warrantyMonths = 12,
  double amountValue = 1000,
}) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  DateTime guess = today.subtract(
    Duration(days: warrantyMonths * 30 - remainingDays),
  );
  for (var i = 0; i < 400; i++) {
    final candidate = Product(
      id: id,
      name: 'Ürün $id',
      store: 'Test Mağaza',
      categoryId: 'electronics',
      purchaseDate: guess,
      amountValue: amountValue,
      warrantyMonths: warrantyMonths,
      createdAt: now,
      updatedAt: now,
    );
    final diff = candidate.remainingWarrantyDays - remainingDays;
    if (diff == 0) return candidate;
    guess = guess.subtract(Duration(days: diff > 0 ? 1 : -1));
  }
  throw StateError('purchaseDate bulunamadı');
}

Future<void> _pump(
  WidgetTester tester,
  List<Product> products, {
  VoidCallback? onBadgeTap,
  ThemeData? theme,
}) {
  return tester.pumpWidget(
    MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: theme ?? AppTheme.light,
      home: Scaffold(
        body: VaultHeroCard(
          products: products,
          onBadgeTap: onBadgeTap ?? () {},
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('Ürün yokken halka nötr "—" gösterir, rozet "0/15" olur', (
    tester,
  ) async {
    await _pump(tester, const []);
    await tester.pump();

    // Yeni düzen: ürün sayısı özet satırında ve yalnız aktif garanti varken görünür.
    expect(find.textContaining('₺0'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
    expect(find.byType(WarrantyRing), findsNothing);
    expect(find.text('0/15'), findsOneWidget);
  });

  testWidgets('200 gün kalan ürün: halka yeşil renk kullanır', (tester) async {
    await _pump(tester, [_product(id: 'p1', remainingDays: 200)]);
    await tester.pump();

    final ring = tester.widget<WarrantyRing>(find.byType(WarrantyRing));
    expect(ring.remainingDays, 200);
    expect(ring.ringColor, AppPalette.success);
    expect(find.textContaining('1 ürün'), findsOneWidget);
  });

  testWidgets('60 gün kalan ürün: halka amber renk kullanır', (tester) async {
    await _pump(tester, [_product(id: 'p1', remainingDays: 60)]);
    await tester.pump();

    final ring = tester.widget<WarrantyRing>(find.byType(WarrantyRing));
    expect(ring.ringColor, AppPalette.accent);
  });

  testWidgets('10 gün kalan ürün: halka kırmızı renk kullanır', (tester) async {
    await _pump(tester, [_product(id: 'p1', remainingDays: 10)]);
    await tester.pump();

    final ring = tester.widget<WarrantyRing>(find.byType(WarrantyRing));
    expect(ring.ringColor, AppPalette.danger);
  });

  testWidgets('En yakın bitiş birden çok üründen en küçük kalan güne göre '
      'seçilir, süresi dolmuş ürünler yok sayılır', (tester) async {
    await _pump(tester, [
      _product(id: 'p1', remainingDays: 200),
      _product(id: 'p2', remainingDays: 5),
      _product(id: 'p3', remainingDays: -30), // süresi dolmuş — göz ardı
    ]);
    await tester.pump();

    final ring = tester.widget<WarrantyRing>(find.byType(WarrantyRing));
    expect(ring.remainingDays, 5);
    expect(ring.ringColor, AppPalette.danger);
    expect(find.textContaining('3 ürün'), findsOneWidget);
  });

  testWidgets('Toplam değer tüm ürünlerin toplamı olarak TR formatında '
      'gösterilir', (tester) async {
    await _pump(tester, [
      _product(id: 'p1', remainingDays: 200, amountValue: 15000),
      _product(id: 'p2', remainingDays: 100, amountValue: 17499),
    ]);
    await tester.pumpAndSettle();

    expect(find.textContaining('₺32.499'), findsOneWidget);
  });

  testWidgets('Rozete dokununca onBadgeTap çağrılır', (tester) async {
    var tapped = false;
    await _pump(tester, [
      _product(id: 'p1', remainingDays: 200),
    ], onBadgeTap: () => tapped = true);
    await tester.pump();

    await tester.tap(find.byKey(const Key('heroBadge')));
    await tester.pump();

    expect(tapped, isTrue);
  });

  testWidgets('12 üründe rozet amber değildir, 13 üründe amber olur', (
    tester,
  ) async {
    await _pump(
      tester,
      List.generate(12, (i) => _product(id: 'p$i', remainingDays: 200)),
    );
    await tester.pump();

    var badge = tester.widget<Container>(
      find
          .descendant(
            of: find.byKey(const Key('heroBadge')),
            matching: find.byType(Container),
          )
          .first,
    );
    expect((badge.decoration as BoxDecoration).color, isNot(AppPalette.accent));

    await _pump(
      tester,
      List.generate(13, (i) => _product(id: 'p$i', remainingDays: 200)),
    );
    await tester.pump();

    badge = tester.widget<Container>(
      find
          .descendant(
            of: find.byKey(const Key('heroBadge')),
            matching: find.byType(Container),
          )
          .first,
    );
    expect((badge.decoration as BoxDecoration).color, AppPalette.accent);
  });

  testWidgets(
    '320dp genişlikte, 1.3x textScaler ve koyu temada uzun mağaza/ürün '
    'sayısıyla taşma olmadan render edilir',
    (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 800),
            textScaler: TextScaler.linear(1.3),
          ),
          child: MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.dark,
            home: Scaffold(
              body: VaultHeroCard(
                products: List.generate(
                  13,
                  (i) => _product(
                    id: 'p$i',
                    remainingDays: 10,
                    amountValue: 123456789,
                  ),
                ),
                onBadgeTap: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'disableAnimations açıkken toplam değer sayaç animasyonu olmadan '
    'ilk karede son değerini gösterir',
    (tester) async {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.light,
            home: Scaffold(
              body: VaultHeroCard(
                products: [_product(id: 'p1', remainingDays: 200, amountValue: 5000)],
                onBadgeTap: () {},
              ),
            ),
          ),
        ),
      );
      // Tek pump — animasyon devre dışıyken ilk karede hedef değer hazır.
      await tester.pump();

      expect(find.textContaining('₺5.000'), findsOneWidget);
    },
  );
}
