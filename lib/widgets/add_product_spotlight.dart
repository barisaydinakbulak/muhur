import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Ana ekrana ilk gelişte ürün ekleme butonunu (FAB) tanıtan, kendiliğinden
/// kaybolan bir "spotlight/coach mark" ipucu ekler.
///
/// [targetKey]'in bağlı olduğu widget'ın (FAB) o anki global konum ve
/// boyutunu okuyup etrafına nabız gibi atan bir halka + üstüne kısa bir
/// açıklama balonu çizer. [autoDismissAfter] süresi dolunca VEYA ekranın
/// herhangi bir yerine dokununca (tam ekranı kaplayan şeffaf bir
/// [GestureDetector] ile) kapanır — hangisi önce gerçekleşirse.
///
/// [targetKey]'in bağlı olduğu widget henüz çizilmemişse (RenderBox yoksa)
/// sessizce hiçbir şey yapmaz — çağıran taraf (`home_screen.dart`) bunu her
/// zaman ilk frame çizildikten SONRA (`addPostFrameCallback`) çağırır, bu
/// yüzden pratikte yalnız savunma amaçlıdır.
Future<void> showAddProductSpotlight(
  BuildContext context, {
  required GlobalKey targetKey,
  required String message,
  Duration autoDismissAfter = const Duration(seconds: 3),
}) {
  final renderObject = targetKey.currentContext?.findRenderObject();
  if (renderObject is! RenderBox || !renderObject.attached) {
    return Future.value();
  }

  final targetSize = renderObject.size;
  final targetCenter = renderObject.localToGlobal(
    targetSize.center(Offset.zero),
  );

  final overlayState = Overlay.of(context);
  final completer = Completer<void>();
  late final OverlayEntry entry;
  Timer? timer;

  void dismiss() {
    if (completer.isCompleted) return;
    timer?.cancel();
    entry.remove();
    completer.complete();
  }

  entry = OverlayEntry(
    builder: (_) => _SpotlightOverlay(
      targetCenter: targetCenter,
      targetSize: targetSize,
      message: message,
      onDismiss: dismiss,
    ),
  );

  overlayState.insert(entry);
  timer = Timer(autoDismissAfter, dismiss);

  return completer.future;
}

class _SpotlightOverlay extends StatefulWidget {
  final Offset targetCenter;
  final Size targetSize;
  final String message;
  final VoidCallback onDismiss;

  const _SpotlightOverlay({
    required this.targetCenter,
    required this.targetSize,
    required this.message,
    required this.onDismiss,
  });

  @override
  State<_SpotlightOverlay> createState() => _SpotlightOverlayState();
}

class _SpotlightOverlayState extends State<_SpotlightOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );
  late final Animation<double> _pulse = CurvedAnimation(
    parent: _pulseController,
    curve: Curves.easeOut,
  );

  bool _animationDecided = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Küçük abartısız bir nabız — büyük/karmaşık paket yerine tek
    // `AnimationController` ile scale+opacity. `disableAnimations` açıkken
    // (erişilebilirlik: azaltılmış hareket) tek karede sabit halka gösterir.
    // `initState`'te DEĞİL burada: `MediaQuery.of` bağımlılığı ilk build
    // öncesinde tam kurulmamış olabilir ([_StaggeredListItemState] ile aynı
    // desen).
    if (_animationDecided) return;
    _animationDecided = true;
    if (!MediaQuery.of(context).disableAnimations) {
      _pulseController.repeat();
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final ringDiameter = widget.targetSize.longestSide + 24;

    return Stack(
      key: const Key('addProductSpotlight'),
      children: [
        // Tam ekranı kaplayan şeffaf katman: herhangi bir yere dokununca
        // kapatır. Alttadır — üstteki (IgnorePointer'lı) halka/balon
        // dokunuşu buraya geçirir.
        Positioned.fill(
          child: GestureDetector(
            key: const Key('addProductSpotlightBarrier'),
            behavior: HitTestBehavior.opaque,
            onTap: widget.onDismiss,
            child: const SizedBox.expand(),
          ),
        ),
        // Nabız halkası — FAB'ın etrafında büyüyüp solan halka.
        Positioned(
          left: widget.targetCenter.dx - ringDiameter,
          top: widget.targetCenter.dy - ringDiameter,
          width: ringDiameter * 2,
          height: ringDiameter * 2,
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _pulse,
              builder: (context, _) {
                final scale = 0.7 + _pulse.value * 0.5;
                final opacity = (1 - _pulse.value).clamp(0.0, 1.0);
                return Center(
                  child: Transform.scale(
                    scale: scale,
                    child: Container(
                      width: ringDiameter,
                      height: ringDiameter,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppPalette.accent.withValues(alpha: opacity),
                          width: 3,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        // Sabit ince çerçeve — FAB'ın hemen etrafında, nabız halkası dinlenme
        // konumundayken de görünür kalsın diye.
        Positioned(
          left: widget.targetCenter.dx - (widget.targetSize.width / 2 + 6),
          top: widget.targetCenter.dy - (widget.targetSize.height / 2 + 6),
          width: widget.targetSize.width + 12,
          height: widget.targetSize.height + 12,
          child: IgnorePointer(
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppPalette.accent, width: 2.5),
              ),
            ),
          ),
        ),
        // Açıklama balonu — FAB'ın üstünde, ekrana yatayda ortalanmış.
        // Büyük `textScaler`da taşmasın diye genişlik ekran genişliğinden
        // pay çıkarılarak hesaplanır, metin `Flexible` içinde sarmalanır.
        Positioned(
          left: 24,
          right: 24,
          bottom:
              (screenSize.height - widget.targetCenter.dy) +
              widget.targetSize.height / 2 +
              20,
          child: IgnorePointer(
            child: _SpotlightBubble(message: widget.message),
          ),
        ),
      ],
    );
  }
}

class _SpotlightBubble extends StatelessWidget {
  final String message;

  const _SpotlightBubble({required this.message});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: AppPalette.primary,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        CustomPaint(
          size: const Size(16, 8),
          painter: _BubbleArrowPainter(color: AppPalette.primary),
        ),
      ],
    );
  }
}

/// Balonun altındaki küçük ok — FAB'a doğru işaret eder.
class _BubbleArrowPainter extends CustomPainter {
  final Color color;

  const _BubbleArrowPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _BubbleArrowPainter oldDelegate) =>
      oldDelegate.color != color;
}
