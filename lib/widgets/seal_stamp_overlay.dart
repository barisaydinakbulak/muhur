import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Ürün kasaya eklendiğinde kısa bir onay hissi vermek için gösterilen mühür
/// damgası — seal SVG %120 -> %100 ölçek + fade-in/out, toplam ~700ms, hafif.
/// Ekrana dokununca anında kapanır.
///
/// Manuel ekleme ve tekil AI onayında HER kayıttan sonra gösterilir; toplu
/// tarama akışında (bkz. `home_screen.dart` `_startBatchScan`) her ürün
/// için DEĞİL, yalnız kuyruğun tamamı bittiğinde bir kez çağrılır.
///
/// `MediaQuery.disableAnimations` açıkken hiç gösterilmez (anında döner) —
/// bu salt dekoratif bir kutlama animasyonu, "son kare" diye anlamlı bir
/// durumu yok.
Future<void> showSealStampOverlay(BuildContext context) {
  if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
    return Future.value();
  }

  final overlayState = Overlay.of(context);
  final completer = Completer<void>();
  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _SealStampOverlay(
      onDone: () {
        if (entry.mounted) entry.remove();
        if (!completer.isCompleted) completer.complete();
      },
    ),
  );
  overlayState.insert(entry);
  return completer.future;
}

class _SealStampOverlay extends StatefulWidget {
  final VoidCallback onDone;

  const _SealStampOverlay({required this.onDone});

  @override
  State<_SealStampOverlay> createState() => _SealStampOverlayState();
}

class _SealStampOverlayState extends State<_SealStampOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  late final Animation<double> _scale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 1.2,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeOutBack)),
      weight: 40,
    ),
    TweenSequenceItem(tween: ConstantTween(1.0), weight: 60),
  ]).animate(_controller);

  late final Animation<double> _opacity = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 25),
    TweenSequenceItem(tween: ConstantTween(1.0), weight: 30),
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 45),
  ]).animate(_controller);

  @override
  void initState() {
    super.initState();
    _controller.forward().whenComplete(() {
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _dismissNow() {
    if (!mounted) return;
    _controller.stop();
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Positioned.fill(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _dismissNow,
        child: Material(
          type: MaterialType.transparency,
          child: Center(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, child) => Opacity(
                opacity: _opacity.value.clamp(0.0, 1.0),
                child: Transform.scale(scale: _scale.value, child: child),
              ),
              child: SvgPicture.asset(
                key: const Key('sealStampOverlaySvg'),
                isDark
                    ? 'assets/brand/seal_cream.svg'
                    : 'assets/brand/seal_petrol.svg',
                width: 96,
                height: 96,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
