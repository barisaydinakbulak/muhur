import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/generated/app_localizations.dart';

/// 44px'lik geri sayım halkası: kalan_gün/garanti_toplam oranında dolu yay
/// çizer, ortasında "{gün}g" etiketi gösterir.
class WarrantyRing extends StatelessWidget {
  final int remainingDays;
  final int totalWarrantyDays;
  final Color ringColor;
  final Color trackColor;
  final double size;

  const WarrantyRing({
    super.key,
    required this.remainingDays,
    required this.totalWarrantyDays,
    required this.ringColor,
    required this.trackColor,
    this.size = 44,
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
        ),
        child: Center(
          // Halka etiketi her zaman aynı boyutta kalsın — büyük textScaler'da
          // 44px'lik halkayı taşırmasın.
          child: MediaQuery.withNoTextScaling(
            child: Text(
              '$remainingDays'
              '${AppLocalizations.of(context).warrantyRingDaySuffix}',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: ringColor,
              ),
              maxLines: 1,
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double fraction;
  final Color ringColor;
  final Color trackColor;

  _RingPainter({
    required this.fraction,
    required this.ringColor,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 4.0;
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
        oldDelegate.trackColor != trackColor;
  }
}
