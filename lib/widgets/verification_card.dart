import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';

import '../l10n/generated/app_localizations.dart';
import '../models/product.dart';
import '../theme/app_theme.dart';
import '../utils/store_display.dart';
import 'warranty_ring.dart';

/// İkinci El Doğrulama Kartı — kullanıcının ürününü ikinci el satarken
/// (Sahibinden/Dolap/WhatsApp) paylaşabileceği, faturaya dayalı tek bir
/// görsel. Giriş noktası `product_detail_screen.dart`daki "Doğrulama Kartı
/// oluştur" eylemi; render/paylaşım akışı `verification_card_service.dart`da.
///
/// DÜRÜSTLÜK: bu kart ürünün orijinalliğini DOĞRULAMAZ — yalnızca
/// kullanıcının Mühür kasasındaki faturasını ve kalan garantisini özetler.
/// Metinlerde "onaylı/orijinal" YOK; "kasada kayıtlı / faturaya göre" dili
/// korunur (bkz. [AppLocalizations.verificationCardBrandTag] ve
/// [AppLocalizations.verificationCardColophon]).
///
/// Kendi SABİT paletini kullanır (koyu petrol zemin + krem/amber vurgu) —
/// ambient [Theme]'e bakmaz, böylece uygulama teması değişince kart bozulmaz
/// ve paylaşılan görsel her zaman aynı görünür. Genişlik SABİT ([width]),
/// yükseklik içeriğe göre serbesttir: uzun ürün adı/marka/seri no ya da
/// büyük `textScaler`, sabit bir yüksekliğe sığmaya zorlanıp TAŞMAK yerine
/// kartı olduğu gibi uzatır — paylaşılan bir görselde kırpma/scroll
/// mümkün olmadığından en güvenli taşma savunması budur.
class VerificationCard extends StatelessWidget {
  /// Kartın sabit tasarım genişliği (mantıksal piksel).
  static const double width = 360;

  /// PNG dışa aktarımında kullanılan piksel oranı — 360 mantıksal piksel
  /// genişliği yaklaşık 1080px'e büyütür (istenen "~1080x1350" hedefi;
  /// gerçek yükseklik içeriğe göre değişir, bkz. sınıf dokümanı).
  static const double exportPixelRatio = 3.0;

  final Product product;

  /// Tutar satırının gösterilip gösterilmeyeceği — gizlilik seçeneği,
  /// varsayılan AÇIK.
  final bool showAmount;

  /// Seri numarasının TAM mı yoksa son 4 haneyle mi (`••••4753`)
  /// gösterileceği — gizlilik seçeneği, varsayılan KAPALI (maskeli).
  final bool showSerialNumber;

  /// Pro kullanıcıda filigran gizlenir (bkz. `pro_screen.dart`daki
  /// "Filigransız satış kartı" vaadi).
  final bool isPro;

  /// Alt künyedeki "Oluşturma: ..." tarihi — çağıran taraf verir; widget
  /// kendi `DateTime.now()`'unu ÇAĞIRMAZ (test edilebilirlik).
  final DateTime generatedAt;

  const VerificationCard({
    super.key,
    required this.product,
    required this.showAmount,
    required this.showSerialNumber,
    required this.isPro,
    required this.generatedAt,
  });

  static const Color _ink = AppPalette.heroInk;
  static const Color _subtitleInk = AppPalette.heroSubtitleInk;

  /// `1234567890123` -> `••••0123`. 4 karakter veya daha kısaysa maskelemenin
  /// anlamı kalmadığından olduğu gibi döner.
  static String _maskSerial(String serial) {
    if (serial.length <= 4) return serial;
    return '••••${serial.substring(serial.length - 4)}';
  }

  /// Garantisi dolmuş ürün, ikinci el satışın en tipik senaryosu (2 yıl önce
  /// alınmış, 1 yıl garantili cihaz). Kart alıcıya gösterilen bir belge —
  /// halkada ham negatif gün ("-365g") yazmak hem yanlış hem kafa karıştırıcı.
  /// Bu durumda geri sayım yerine açıkça "Garanti sona erdi" denir; bitiş
  /// tarihi satırı korunur, çünkü alıcı için asıl bilgi odur.
  bool get _warrantyExpired => product.remainingWarrantyDays <= 0;

  Color _ringColor() => switch (dayBucketFor(product.remainingWarrantyDays)) {
    DayBucket.green => AppPalette.chipGreenTextDark,
    DayBucket.amber => AppPalette.chipAmberTextDark,
    DayBucket.red => AppPalette.chipRedTextDark,
  };

  String get _brandModelLine {
    final brand = product.brand;
    final model = product.model;
    final parts = <String>[
      if (brand != null && brand.trim().isNotEmpty) brand,
      if (model != null && model.trim().isNotEmpty) model,
    ];
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final brandModelLine = _brandModelLine;
    final metaParts = <String>[
      DateFormat('dd.MM.yyyy').format(product.purchaseDate),
      displayStoreName(product.store),
      if (showAmount)
        NumberFormat.currency(
          locale: 'tr_TR',
          symbol: '₺',
          decimalDigits: 0,
        ).format(product.amountValue),
    ];

    return Container(
      width: width,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          children: [
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      AppPalette.heroBackgroundTop,
                      AppPalette.heroBackgroundBottom,
                    ],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment.topRight,
                      radius: 1.2,
                      colors: [
                        AppPalette.primaryDark.withValues(alpha: 0.35),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 32, 28, 24),
              child: DefaultTextStyle(
                style: const TextStyle(color: _ink),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // FittedBox: ikon+metin ikilisini BİRLİKTE ölçekler — bu
                    // sabit metin (ürün verisinden bağımsız) geniş
                    // sistem/erişilebilirlik fontlarında 304px'lik iç
                    // genişliği aşabiliyor; ellipsis yerine oranı koruyarak
                    // küçültmek marka satırı için daha temiz.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SvgPicture.asset(
                            'assets/brand/seal_cream.svg',
                            width: 22,
                            height: 22,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            l10n.verificationCardBrandTag,
                            maxLines: 1,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),
                    Text(
                      product.name,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                    ),
                    if (brandModelLine.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        brandModelLine,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _subtitleInk,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        metaParts.join('  ·  '),
                        maxLines: 1,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: _subtitleInk,
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),
                    Text(
                      _warrantyExpired
                          ? l10n.verificationCardWarrantyStatusLabel
                          : l10n.verificationCardRemainingWarrantyLabel,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                        color: _subtitleInk,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (_warrantyExpired)
                      SizedBox(
                        width: 152,
                        height: 152,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.16),
                              width: 14,
                            ),
                          ),
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 26,
                              ),
                              child: Text(
                                l10n.verificationCardWarrantyEnded,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 15,
                                  height: 1.25,
                                  fontWeight: FontWeight.w700,
                                  color: _subtitleInk,
                                ),
                              ),
                            ),
                          ),
                        ),
                      )
                    else
                      WarrantyRing(
                        remainingDays: product.remainingWarrantyDays,
                        totalWarrantyDays: product.warrantyEndDate
                            .difference(product.purchaseDate)
                            .inDays,
                        ringColor: _ringColor(),
                        trackColor: Colors.white.withValues(alpha: 0.16),
                        size: 152,
                        strokeWidth: 14,
                        large: true,
                      ),
                    const SizedBox(height: 10),
                    Text(
                      '${l10n.labelWarrantyEnd}: '
                      '${DateFormat('dd.MM.yyyy').format(product.warrantyEndDate)}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _subtitleInk,
                      ),
                    ),
                    if (product.serialNumber != null &&
                        product.serialNumber!.trim().isNotEmpty) ...[
                      const SizedBox(height: 26),
                      Text(
                        l10n.labelSerialNumber,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                          color: _subtitleInk,
                        ),
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          showSerialNumber
                              ? product.serialNumber!
                              : _maskSerial(product.serialNumber!),
                          maxLines: 1,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 28),
                    Container(
                      height: 1,
                      width: double.infinity,
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                    const SizedBox(height: 14),
                    if (!isPro) ...[
                      Text(
                        l10n.verificationCardWatermark,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                          color: _subtitleInk.withValues(alpha: 0.85),
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                    Text(
                      l10n.verificationCardColophon(
                        DateFormat('dd.MM.yyyy').format(generatedAt),
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w500,
                        color: _subtitleInk.withValues(alpha: 0.75),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
