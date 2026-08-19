import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/generated/app_localizations.dart';

/// Geri sayım halkası: kalan_gün/garanti_toplam oranında dolu yay çizer.
///
/// İki görünüm biçimi var:
/// - Kompakt (varsayılan, [large]=false): küçük liste kartlarında tek satır
///   "{gün}g" etiketi (ör. 44px'lik "yaklaşan garantiler" kartları).
/// - Büyük ([large]=true): kasa hero kartı ve ürün detayında — ortada BÜYÜK
///   gün sayısı + altında küçük harf aralıklı "GÜN KALDI" altyazısı.
///   Altyazı gösterildiğinde rakamın "g" soneki YAZILMAZ: ikisi birlikte
///   "731g GÜN KALDI" ("731 gün gün kaldı") gibi okunuyordu ve küçük "g"
///   gram sanılıyordu (saha denetimi, 2026-08-20).
class WarrantyRing extends StatelessWidget {
  final int remainingDays;
  final int totalWarrantyDays;
  final Color ringColor;
  final Color trackColor;
  final double size;
  final double strokeWidth;
  final bool large;

  const WarrantyRing({
    super.key,
    required this.remainingDays,
    required this.totalWarrantyDays,
    required this.ringColor,
    required this.trackColor,
    this.size = 44,
    this.strokeWidth = 4,
    this.large = false,
  });

  @override
  Widget build(BuildContext context) {
    final targetFraction = totalWarrantyDays <= 0
        ? 0.0
        : (remainingDays / totalWarrantyDays).clamp(0.0, 1.0);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final disableAnimations = MediaQuery.of(context).disableAnimations;

    Widget buildRing(double fraction) => Stack(
      alignment: Alignment.center,
      children: [
        // Halkanın DIŞINDA yumuşak hale — halka rengiyle aynı ton, koyu
        // temada belirgin, açıkta hafif.
        IgnorePointer(
          child: Container(
            width: size + strokeWidth,
            height: size + strokeWidth,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: ringColor.withValues(alpha: isDark ? 0.32 : 0.13),
                  blurRadius: size * 0.26,
                  spreadRadius: size * 0.015,
                ),
              ],
            ),
          ),
        ),
        // Halka merkezi hafif koyulaştırılmış zemin — iç gölge hissi.
        IgnorePointer(
          child: Container(
            width: (size - strokeWidth * 1.8).clamp(0, size),
            height: (size - strokeWidth * 1.8).clamp(0, size),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                radius: 0.85,
                colors: [
                  isDark
                      ? Colors.black.withValues(alpha: 0.22)
                      : Colors.black.withValues(alpha: 0.035),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
        SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _RingPainter(
              fraction: fraction,
              ringColor: ringColor,
              trackColor: trackColor,
              strokeWidth: strokeWidth,
            ),
            child: Center(
              // Halka etiketi her zaman aynı boyutta kalsın — büyük
              // textScaler'da halkayı taşırmasın.
              child: MediaQuery.withNoTextScaling(
                child: large
                    ? _buildLargeLabel(context)
                    : _buildCompactLabel(context),
              ),
            ),
          ),
        ),
      ],
    );

    if (disableAnimations) return buildRing(targetFraction);

    // Açılışta 0 -> hedef orana dolar (bkz. sınıf dokümanı: hero + detay +
    // yaklaşan kartları).
    return TweenAnimationBuilder<double>(
      key: ValueKey('$remainingDays-$totalWarrantyDays'),
      tween: Tween(begin: 0, end: targetFraction),
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) => buildRing(value),
    );
  }

  Widget _buildCompactLabel(BuildContext context) {
    return Text(
      '$remainingDays${AppLocalizations.of(context).warrantyRingDaySuffix}',
      style: TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.bold,
        color: ringColor,
      ),
      maxLines: 1,
    );
  }

  Widget _buildLargeLabel(BuildContext context) {
    // İç çapa güvenle sığan tek öge: büyük rakam + küçük gün soneki.
    // Uzun "GÜN KALDI" başlığı 80px'lik hero halkasının çizgisine taşıyordu —
    // orada anlam halkanın yanındaki özet satırında anlatılıyor. 120px+
    // (yalnız ürün detayının büyük halkası) altına sığdığı için orada geri
    // gösteriliyor.
    final innerWidth = size - strokeWidth * 2 - 10;
    // Rakam boyutu halka boyutuyla ölçeklenir — büyük detay halkasında
    // (136px) 34sp hedefine oturur; FittedBox zaten sığmazsa küçültür, bu
    // yalnız orantıyı belirler.
    final numberFontSize = (size * 0.25).clamp(16.0, 40.0);
    // "GÜN KALDI" altyazısı yalnız 120px+ halkalarda sığıyor; birimi orada
    // altyazı taşıdığı için rakamın soneki gereksiz (bkz. sınıf dokümanı).
    final showCaption = size >= 120;
    final numberLine = Text.rich(
      TextSpan(
        text: '$remainingDays',
        style: TextStyle(
          fontSize: numberFontSize,
          fontWeight: FontWeight.w900,
          color: ringColor,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
        children: [
          if (!showCaption)
            TextSpan(
              text: AppLocalizations.of(context).warrantyRingDaySuffix,
              style: TextStyle(
                fontSize: numberFontSize * 0.48,
                fontWeight: FontWeight.w700,
                color: ringColor,
              ),
            ),
        ],
      ),
      maxLines: 1,
      textAlign: TextAlign.center,
    );

    if (!showCaption) {
      return SizedBox(
        width: innerWidth,
        child: FittedBox(fit: BoxFit.scaleDown, child: numberLine),
      );
    }

    return SizedBox(
      width: innerWidth,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            numberLine,
            const SizedBox(height: 2),
            Text(
              AppLocalizations.of(context).warrantyRingDaysLeftCaption,
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 2.2,
                color: ringColor.withValues(alpha: 0.85),
              ),
              maxLines: 1,
            ),
          ],
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double fraction;
  final Color ringColor;
  final Color trackColor;
  final double strokeWidth;

  _RingPainter({
    required this.fraction,
    required this.ringColor,
    required this.trackColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, trackPaint);

    if (fraction <= 0) return;

    final ringPaint = Paint()
      ..color = ringColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    const startAngle = -math.pi / 2;
    final sweepAngle = 2 * math.pi * fraction;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepAngle,
      false,
      ringPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) {
    return oldDelegate.fraction != fraction ||
        oldDelegate.ringColor != ringColor ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
