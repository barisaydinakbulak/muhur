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
    final fraction = totalWarrantyDays <= 0
        ? 0.0
        : (remainingDays / totalWarrantyDays).clamp(0.0, 1.0);

    return SizedBox(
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
          // Halka etiketi her zaman aynı boyutta kalsın — büyük textScaler'da
          // halkayı taşırmasın.
          child: MediaQuery.withNoTextScaling(
            child: large
                ? _buildLargeLabel(context)
                : _buildCompactLabel(context),
          ),
        ),
      ),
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
    // Uzun "GÜN KALDI" başlığı halka çizgisine taşıyordu — anlam artık
    // halkanın yanındaki özet satırında anlatılıyor.
    final innerWidth = size - strokeWidth * 2 - 10;
    return SizedBox(
      width: innerWidth,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text.rich(
          TextSpan(
            text: '$remainingDays',
            style: TextStyle(
              fontSize: 27,
              fontWeight: FontWeight.w900,
              color: ringColor,
            ),
            children: [
              TextSpan(
                text: AppLocalizations.of(context).warrantyRingDaySuffix,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: ringColor,
                ),
              ),
            ],
          ),
          maxLines: 1,
          textAlign: TextAlign.center,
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
