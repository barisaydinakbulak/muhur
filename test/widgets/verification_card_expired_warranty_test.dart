import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/theme/app_theme.dart';
import 'package:muhur/widgets/verification_card.dart';

/// KIRMIZI TEST — bağımsız testçi tespiti (Mühür, 17 Ağustos 2026 gece
/// programı doğrulaması: "İkinci el Doğrulama Kartı" özelliği).
///
/// `_product()`/`_pump()` yardımcıları `verification_card_test.dart`daki
/// desenle BİREBİR aynıdır (o dosyadaki `_` ile başlayan yardımcılar
/// dosyaya özeldir, buraya import edilemez — bilinçli küçük tekrar).
Product _product({
  String name = 'Eski Laptop',
  String? brand = 'Marka',
  String? model = 'X1',
  String? serialNumber = 'SN1',
  String store = 'Mağaza',
  double amountValue = 10000,
  int warrantyMonths = 12,
  DateTime? purchaseDate,
}) {
  final now = DateTime.now();
  return Product(
    id: 'p-expired',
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
}) {
  return tester.pumpWidget(
    MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.light,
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
  testWidgets(
    'süresi dolmuş garantili üründe kart ham negatif gün sayısı '
    'göstermemeli (satılan ürünü alan kişi kartı görecek)',
    (tester) async {
      // 2 yıl önce alınmış, 1 yıl garantili -> garanti ~1 yıldır bitmiş.
      // Bu senaryo "ikinci el satış" özelliğinin TAM hedef kullanım alanı:
      // kullanıcı yıllar önce aldığı bir ürünü şimdi satıyor.
      final expiredProduct = _product(
        purchaseDate: DateTime.now().subtract(const Duration(days: 730)),
        warrantyMonths: 12,
      );
      final remaining = expiredProduct.remainingWarrantyDays;
      expect(
        remaining,
        lessThan(0),
        reason: 'test kurgusu: garanti gerçekten dolmuş olmalı',
      );

      await _pump(tester, product: expiredProduct);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));

      // Mevcut davranış: WarrantyRing büyük etiketi `$remainingDays` alanını
      // olduğu gibi basıyor (lib/widgets/warranty_ring.dart _buildLargeLabel),
      // yani kart üzerinde "-712g" gibi bir metin görünüyor. Bu kart bir
      // ALICIYLA paylaşılıyor — negatif bir gün sayısı okuyucu için anlamsız/
      // güven kırıcı. verification_card.dart hiçbir yerde
      // `remainingWarrantyDays < 0` durumunu ayrıca ele almıyor.
      expect(
        find.textContaining('$remaining'),
        findsNothing,
        reason:
            'Paylaşılan Doğrulama Kartı ham negatif gün sayısını '
            '("$remaining") göstermemeli; garanti bittiğinde okunaklı bir '
            'ifade (ör. "Garanti sona erdi") beklenir.',
      );
    },
  );
}
