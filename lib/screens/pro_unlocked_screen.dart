import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../l10n/generated/app_localizations.dart';
import '../services/plan_service.dart';
import '../theme/app_theme.dart';

/// Başarılı bir Pro satın alması sonrası [ProScreen]'in KENDİ akışı
/// içinden (pop(true) ile kapanmadan HEMEN önce) push edilir — kullanıcıya
/// tam olarak neyin açıldığını gösterir. Kendi [Scaffold]'u var
/// (fullscreenDialog olarak push edilir; Material atası eksikliğine
/// düşmez). Kapandığında (tek buton) [ProScreen] kendi `pop(true)`'sunu
/// çağırır — bu ekran hiçbir değer döndürmez.
Future<void> showProUnlockedScreen(BuildContext context) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => const ProUnlockedScreen(),
    ),
  );
}

/// "Mühür Pro etkin!" kutlama ekranı.
///
/// Tasarım fikri — konfeti DEĞİL, markanın kendi jesti: **mühür vurulur.**
/// Tek bir [AnimationController] (1.5sn) sahneyi sırayla kurar:
/// ① amber darbe halkaları merkezden dışarı açılıp söner, ② mühür damgası
/// %145'ten %100'e inip oturur (easeOutBack = baskı hissi), ③ çevresindeki
/// amber halka saat yönünde çizilir, ④ amber taç rozeti "pat" diye yerine
/// oturur, ⑤ başlık, alt başlık, kazanım kartları ve buton sırayla aşağıdan
/// belirir. Üçüncü parti animasyon paketi yok.
///
/// Zemin, [ProScreen] paywall'ıyla aynı sabit koyu petrol degrade — Pro
/// yüzeyi aydınlık/karanlık temadan bağımsız hep aynı görünür (bkz.
/// `AppPalette.pro*`), bu yüzden [MuhurColors] yerine doğrudan Pro
/// token'ları kullanılır.
///
/// `MediaQuery.disableAnimations` açıkken animasyon hiç koşmaz, ilk karede
/// son hâl gösterilir — burada dekoratif olmayan GERÇEK içerik var, salt
/// süs olan `showSealStampOverlay`'in aksine atlanamaz.
///
/// Listelenen avantajlar KODDA GERÇEKTEN Pro'ya kilitli olan özelliklerle
/// birebir eşleşir (bkz. `plan_service.dart`, `home_screen.dart`
/// `_startBatchScan`, `verification_card.dart`, `profile_screen.dart`
/// `_openExport`/`_openSpendingReport`) — burada uydurma/henüz inşa
/// edilmemiş bir vaat EKLENMEZ.
class ProUnlockedScreen extends StatefulWidget {
  const ProUnlockedScreen({super.key});

  @override
  State<ProUnlockedScreen> createState() => _ProUnlockedScreenState();
}

class _ProUnlockedScreenState extends State<ProUnlockedScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.of(context).disableAnimations) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final perks = <(IconData, String)>[
      (
        PhosphorIconsFill.infinity,
        l10n.proFeatureUnlimited(PlanService.freeProductLimit),
      ),
      (PhosphorIconsFill.stack, l10n.proFeatureUnlimitedBatchScan),
      (PhosphorIconsFill.sealCheck, l10n.proFeatureNoWatermark),
      (PhosphorIconsFill.export, l10n.proFeatureBackupExport),
      (PhosphorIconsFill.chartPieSlice, l10n.proFeatureSpendingReport),
    ];

    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppPalette.proBackgroundTop,
              AppPalette.proBackgroundBottom,
            ],
          ),
        ),
        child: Stack(
          children: [
            // Mühürün arkasından yayılan amber ışıma — damga inerken açılır.
            Positioned(
              top: -80,
              left: 0,
              right: 0,
              height: 420,
              child: IgnorePointer(
                child: _Reveal(
                  animation: _controller,
                  begin: 0,
                  end: 0.45,
                  slide: 0,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        radius: 0.62,
                        colors: [AppPalette.proGlow, Colors.transparent],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 28, 24, 12),
                      child: Column(
                        children: [
                          _SealMedallion(animation: _controller),
                          const SizedBox(height: 26),
                          _Reveal(
                            animation: _controller,
                            begin: 0.34,
                            end: 0.58,
                            child: Text(
                              l10n.proUnlockedTitle,
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                height: 1.15,
                                letterSpacing: -0.3,
                                color: AppPalette.proInk,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                          const SizedBox(height: 8),
                          _Reveal(
                            animation: _controller,
                            begin: 0.42,
                            end: 0.64,
                            child: Text(
                              l10n.proUnlockedSubtitle,
                              style: const TextStyle(
                                fontSize: 13,
                                height: 1.35,
                                color: AppPalette.proSubtitle,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                          const SizedBox(height: 26),
                          for (var i = 0; i < perks.length; i++) ...[
                            if (i > 0) const SizedBox(height: 10),
                            _Reveal(
                              animation: _controller,
                              begin: 0.50 + i * 0.07,
                              end: 0.72 + i * 0.07,
                              child: _PerkCard(
                                icon: perks[i].$1,
                                label: perks[i].$2,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  _Reveal(
                    key: const Key('proUnlockedButtonReveal'),
                    animation: _controller,
                    begin: 0.80,
                    end: 1.0,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
                      child: SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: ElevatedButton(
                          key: const Key('proUnlockedContinue'),
                          onPressed: () => Navigator.of(context).pop(),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppPalette.accent,
                            foregroundColor: AppPalette.ink,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: Text(
                            l10n.proUnlockedContinueButton,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// [begin]–[end] aralığında aşağıdan yukarı süzülerek beliren sarmalayıcı.
/// [CurvedAnimation] yerine elle hesap: her `build`'de yeni bir
/// [CurvedAnimation] üretip dispose etmemek dinleyici sızdırır.
class _Reveal extends StatelessWidget {
  final Animation<double> animation;
  final double begin;
  final double end;

  /// Belirirken kat edilen dikey mesafe (px). 0 verilirse yalnız sönümlenir.
  final double slide;
  final Widget child;

  const _Reveal({
    super.key,
    required this.animation,
    required this.begin,
    required this.end,
    this.slide = 14,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final raw = ((animation.value - begin) / (end - begin)).clamp(0.0, 1.0);
        final t = Curves.easeOutCubic.transform(raw);
        return Opacity(
          opacity: t,
          child: slide == 0
              ? child
              : Transform.translate(
                  offset: Offset(0, slide * (1 - t)),
                  child: child,
                ),
        );
      },
    );
  }
}

/// Ekranın kahramanı: darbe halkaları + oturan mühür damgası + çizilen amber
/// halka + taç rozeti. Sabit ölçülüdür (yazı ölçeğinden etkilenmez).
class _SealMedallion extends StatelessWidget {
  final Animation<double> animation;

  const _SealMedallion({required this.animation});

  /// Dış kutu — darbe halkalarının açıldığı alan dahil.
  static const double _boxSize = 168;

  /// Mühürün oturduğu cam disk.
  static const double _diskSize = 116;

  static double _phase(double value, double begin, double end) =>
      ((value - begin) / (end - begin)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _boxSize,
      height: _boxSize,
      child: AnimatedBuilder(
        animation: animation,
        child: SvgPicture.asset(
          // Zemin her zaman koyu petrol — krem varyant doğru olan.
          'assets/brand/seal_cream.svg',
          key: const Key('proUnlockedSeal'),
          width: 72,
          height: 72,
        ),
        builder: (context, seal) {
          final value = animation.value;
          final stampT = Curves.easeOutBack.transform(
            _phase(value, 0.05, 0.42),
          );
          // easeOutBack 1'i aşar; ölçek bu yüzden hafifçe %100'ün altına
          // inip geri gelir — mühürün "bastırma" hissi.
          final stampScale = 1.45 + (1.0 - 1.45) * stampT;
          final stampOpacity = _phase(value, 0.05, 0.24);
          final ringT = Curves.easeOutCubic.transform(
            _phase(value, 0.18, 0.62),
          );
          final crownScale = Curves.easeOutBack.transform(
            _phase(value, 0.48, 0.72),
          );

          return Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              CustomPaint(
                size: const Size.square(_boxSize),
                painter: _StampRipplePainter(progress: _phase(value, 0, 0.62)),
              ),
              Opacity(
                opacity: stampOpacity,
                child: Transform.scale(
                  scale: stampScale,
                  child: SizedBox(
                    width: _diskSize,
                    height: _diskSize,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        const Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppPalette.proMedallionBg,
                            ),
                          ),
                        ),
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _SealRingPainter(progress: ringT),
                          ),
                        ),
                        seal!,
                      ],
                    ),
                  ),
                ),
              ),
              // Taç rozeti — halkanın sağ-alt 45°'sine oturur.
              Positioned(
                right: 24,
                bottom: 24,
                child: Transform.scale(
                  scale: crownScale,
                  child: Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppPalette.accent,
                      border: Border.all(
                        color: AppPalette.proBackgroundTop,
                        width: 3,
                      ),
                    ),
                    child: const Icon(
                      PhosphorIconsFill.crown,
                      size: 17,
                      color: AppPalette.proBackgroundTop,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Damga inerken merkezden dışarı açılıp sönen iki amber halka.
class _StampRipplePainter extends CustomPainter {
  final double progress;

  const _StampRipplePainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final center = size.center(Offset.zero);
    for (var i = 0; i < 2; i++) {
      final p = ((progress - i * 0.22) / 0.78).clamp(0.0, 1.0);
      if (p <= 0 || p >= 1) continue;
      canvas.drawCircle(
        center,
        58 + 25 * p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1 + 5 * (1 - p)
          ..color = AppPalette.accent.withValues(alpha: 0.5 * (1 - p)),
      );
    }
  }

  @override
  bool shouldRepaint(_StampRipplePainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Mührün çevresindeki baskı halkası — saat yönünde çizilir.
class _SealRingPainter extends CustomPainter {
  final double progress;

  const _SealRingPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 1.5;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = AppPalette.proRingTrack,
    );
    if (progress <= 0) return;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..color = AppPalette.accent,
    );
  }

  @override
  bool shouldRepaint(_SealRingPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Açılan tek bir özelliğin kartı — amber ikon kutusu + metin + onay işareti.
class _PerkCard extends StatelessWidget {
  final IconData icon;
  final String label;

  const _PerkCard({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppPalette.proCardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppPalette.proCardBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppPalette.proAccentSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 19, color: AppPalette.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13.5,
                height: 1.3,
                fontWeight: FontWeight.w600,
                color: AppPalette.proInk,
              ),
            ),
          ),
          const SizedBox(width: 10),
          const Icon(
            PhosphorIconsFill.checkCircle,
            size: 18,
            color: AppPalette.proCheck,
          ),
        ],
      ),
    );
  }
}
