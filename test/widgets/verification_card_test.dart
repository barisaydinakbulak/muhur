import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/theme/app_theme.dart';
import 'package:muhur/widgets/verification_card.dart';
import 'package:muhur/widgets/warranty_ring.dart';

Product _product({
  String name = 'iPhone 15 Pro',
  String? brand = 'Apple',
  String? model = 'A2848',
  String? serialNumber = 'TR1234567890123',
  String store = 'Apple Store / Bir Alt Marka A.Ş.',
  double amountValue = 46999,
  int warrantyMonths = 12,
  DateTime? purchaseDate,
}) {
  final now = DateTime.now();
  return Product(
    id: 'p1',
    name: name,
    brand: brand,
    model: model,
    serialNumber: serialNumber,
    store: store,
    categoryId: 'electronics',
    purchaseDate: purchaseDate ?? now,
    amountValue: amountValue,
    warrantyMonths: warrantyMonths,
    createdAt: now,
    updatedAt: now,
  );
}

Future<void> _pump(
  WidgetTester tester, {
  required Product product,
  bool showAmount = true,
  bool showSerialNumber = false,
  bool isPro = false,
  DateTime? generatedAt,
  ThemeData? theme,
}) {
  return tester.pumpWidget(
    MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: theme ?? AppTheme.light,
      home: Scaffold(
        body: Center(
          child: SingleChildScrollView(
            child: VerificationCard(
              product: product,
              showAmount: showAmount,
              showSerialNumber: showSerialNumber,
              isPro: isPro,
              generatedAt: generatedAt ?? DateTime(2026, 8, 17),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('Ürün adı, marka/model, marka etiketi ve halka gösterilir', (
    tester,
  ) async {
    await _pump(tester, product: _product());
    await tester.pump();

    expect(find.text('iPhone 15 Pro'), findsOneWidget);
    expect(find.text('Apple · A2848'), findsOneWidget);
    expect(find.text('Mühür ile kayıt altında'), findsOneWidget);
    expect(find.byType(WarrantyRing), findsOneWidget);
  });

  testWidgets(
    'Mağaza alanındaki " / " sonrası (fatura üstü uzun/legal ad) karta '
    'konulmaz — yalnız kısa mağaza adı gösterilir',
    (tester) async {
      await _pump(tester, product: _product());
      await tester.pump();

      expect(find.textContaining('Apple Store'), findsOneWidget);
      expect(find.textContaining('Bir Alt Marka'), findsNothing);
    },
  );

  testWidgets('showAmount=true iken tutar gösterilir', (tester) async {
    await _pump(
      tester,
      product: _product(amountValue: 46999),
      showAmount: true,
    );
    await tester.pump();

    expect(find.textContaining('₺46.999'), findsOneWidget);
  });

  testWidgets('showAmount=false iken tutar tamamen gizlenir', (tester) async {
    await _pump(
      tester,
      product: _product(amountValue: 46999),
      showAmount: false,
    );
    await tester.pump();

    expect(find.textContaining('₺'), findsNothing);
  });

  testWidgets('showSerialNumber=false iken seri no son 4 haneyle maskelenir', (
    tester,
  ) async {
    await _pump(
      tester,
      product: _product(serialNumber: 'TR1234567890123'),
      showSerialNumber: false,
    );
    await tester.pump();

    expect(find.text('••••0123'), findsOneWidget);
    expect(find.text('TR1234567890123'), findsNothing);
  });

  testWidgets('showSerialNumber=true iken seri no tam gösterilir', (
    tester,
  ) async {
    await _pump(
      tester,
      product: _product(serialNumber: 'TR1234567890123'),
      showSerialNumber: true,
    );
    await tester.pump();

    expect(find.text('TR1234567890123'), findsOneWidget);
    expect(find.text('••••0123'), findsNothing);
  });

  testWidgets(
    '4 karakter veya daha kısa seri no maskelenince olduğu gibi kalır',
    (tester) async {
      await _pump(
        tester,
        product: _product(serialNumber: 'AB12'),
        showSerialNumber: false,
      );
      await tester.pump();

      expect(find.text('AB12'), findsOneWidget);
    },
  );

  testWidgets('Seri no yoksa seri no bölümü (etiket dahil) hiç gösterilmez', (
    tester,
  ) async {
    await _pump(tester, product: _product(serialNumber: null));
    await tester.pump();

    expect(find.text('Seri No'), findsNothing);

    await _pump(tester, product: _product(serialNumber: '   '));
    await tester.pump();

    expect(find.text('Seri No'), findsNothing);
  });

  testWidgets('Marka/model yoksa o satır hiç gösterilmez', (tester) async {
    await _pump(tester, product: _product(brand: null, model: null));
    await tester.pump();

    expect(find.text('Apple · A2848'), findsNothing);
  });

  testWidgets('isPro=false iken filigran gösterilir', (tester) async {
    await _pump(tester, product: _product(), isPro: false);
    await tester.pump();

    expect(find.text('Mühür ile oluşturuldu'), findsOneWidget);
  });

  testWidgets('isPro=true iken filigran gösterilmez (Pro vaadi tutulur)', (
    tester,
  ) async {
    await _pump(tester, product: _product(), isPro: true);
    await tester.pump();

    expect(find.text('Mühür ile oluşturuldu'), findsNothing);
  });

  testWidgets('Alt künye oluşturma tarihini içerir', (tester) async {
    // purchaseDate bilinçli olarak generatedAt'ten FARKLI bir tarih —
    // _product() varsayılanı DateTime.now() kullanıyor, bu da bugünün
    // tarihiyle çakışıp meta satırı ("satın alma tarihi") ile künyeyi
    // ayırt edilemez hale getirebilirdi.
    await _pump(
      tester,
      product: _product(purchaseDate: DateTime(2020, 1, 5)),
      generatedAt: DateTime(2026, 8, 17),
    );
    await tester.pump();

    expect(find.textContaining('17.08.2026'), findsOneWidget);
    expect(find.textContaining('05.01.2020'), findsOneWidget);
  });

  testWidgets(
    'Uzun ürün adı/marka/seri no, büyük textScaler ve koyu temada taşma '
    'olmadan render edilir',
    (tester) async {
      tester.view.physicalSize = const Size(375, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final product = _product(
        name:
            'Çok Uzun Bir Ürün Adı Burada Sınırları Zorluyor XL Pro Max Ultra '
            'Edition',
        brand: 'Çok Uzun Marka Adı Anonim Şirketi',
        model: 'ULTRA-XL-9000-PRO-MAX-PLUS-EDITION',
        serialNumber: 'TR12345678901234567890ABCDEF',
        amountValue: 123456789,
      );

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(375, 1600),
            textScaler: TextScaler.linear(1.6),
          ),
          child: MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.dark,
            home: Scaffold(
              body: SingleChildScrollView(
                child: Center(
                  child: VerificationCard(
                    product: product,
                    showAmount: true,
                    showSerialNumber: true,
                    isPro: false,
                    generatedAt: DateTime(2026, 8, 17),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Hem aydınlık hem koyu ambient temada hatasız render edilir (kart kendi '
    'sabit paletini kullanır, ambient temadan etkilenmez)',
    (tester) async {
      await _pump(tester, product: _product(), theme: AppTheme.light);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('iPhone 15 Pro'), findsOneWidget);

      await _pump(tester, product: _product(), theme: AppTheme.dark);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('iPhone 15 Pro'), findsOneWidget);
    },
  );
}
