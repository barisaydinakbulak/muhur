import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/generated/app_localizations.dart';
import '../models/product.dart';
import '../services/plan_service.dart';
import '../theme/app_theme.dart';
import 'warranty_ring.dart';

/// Kasa'nın imza öğesi — listenin üstünde HER ZAMAN görünen petrol zeminli
/// özet kartı: solda en yakın garanti bitişine kalan gün halkası, sağda
/// ürün sayısı/toplam değer ve ücretsiz katman rozeti (dokununca Pro açılır).
///
/// Önceki tasarımda geri sayım halkası yalnızca "yaklaşan garanti" listesinde
/// (≤30 gün) görünüyordu — sağlıklı bir kasada (tüm ürünler >30 gün) halka
/// hiç görünmüyordu. Bu kart bu boşluğu kapatır.
class VaultHeroCard extends StatelessWidget {
  final List<Product> products;
  final VoidCallback onBadgeTap;

  const VaultHeroCard({
    super.key,
    required this.products,
    required this.onBadgeTap,
  });

  /// Garantisi hâlâ geçerli ürünler arasında bitişi en yakın olanı — yoksa
  /// `null` (halka nötr "—" gösterir).
  Product? get _nearest {
    final active = products.where((p) => p.remainingWarrantyDays >= 0).toList()
      ..sort(
        (a, b) => a.remainingWarrantyDays.compareTo(b.remainingWarrantyDays),
      );
    return active.isEmpty ? null : active.first;
  }

  @override
  Widget build(BuildContext context) {
    final colors = MuhurColors.of(context);
    final l10n = AppLocalizations.of(context);
    final nearest = _nearest;
    final totalValue = products.fold<double>(
      0,
      (sum, p) => sum + p.amountValue,
    );
    final isNearLimit =
        products.length >= PlanService.nearLimitWarningThreshold;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: colors.isDark ? 0.32 : 0.14),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          children: [
            // Petrol degrade zemin.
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
            // Sağ-üst köşeden radyal ışıma.
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment.topRight,
                      radius: 1.1,
                      colors: [colors.heroGlow, Colors.transparent],
                    ),
                  ),
                ),
              ),
            ),
            // Üst kenara ince iç ışık çizgisi.
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: SizedBox(
                  height: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: Color(0x33FFFFFF)),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: _HeroContent(
                colors: colors,
                l10n: l10n,
                nearest: nearest,
                products: products,
                totalValue: totalValue,
                isNearLimit: isNearLimit,
                onBadgeTap: onBadgeTap,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroContent extends StatelessWidget {
  final MuhurColors colors;
  final AppLocalizations l10n;
  final Product? nearest;
  final List<Product> products;
  final double totalValue;
  final bool isNearLimit;
  final VoidCallback onBadgeTap;

  const _HeroContent({
    required this.colors,
    required this.l10n,
    required this.nearest,
    required this.products,
    required this.totalValue,
    required this.isNearLimit,
    required this.onBadgeTap,
  });

  static String _formatValue(double value) => NumberFormat.currency(
    locale: 'tr_TR',
    symbol: '₺',
    decimalDigits: 0,
  ).format(value);

  @override
  Widget build(BuildContext context) {
    final nearest = this.nearest;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (nearest != null)
          WarrantyRing(
            remainingDays: nearest.remainingWarrantyDays,
            totalWarrantyDays: nearest.warrantyEndDate
                .difference(nearest.purchaseDate)
                .inDays,
            ringColor: ringColorFor(nearest.remainingWarrantyDays, colors),
            trackColor: Colors.white.withValues(alpha: 0.18),
            size: 80,
            strokeWidth: 10,
            large: true,
          )
        else
          const _NeutralRing(),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.heroValueCaption,
                style: const TextStyle(
                  color: AppPalette.heroSubtitleInk,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              _HeroValueCounter(value: totalValue),
              if (nearest != null) ...[
                const SizedBox(height: 4),
                Text(
                  l10n.heroSummaryLine(
                    products.length,
                    nearest.remainingWarrantyDays,
                  ),
                  style: const TextStyle(
                    color: AppPalette.heroSubtitleInk,
                    fontSize: 11.5,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              const SizedBox(height: 10),
              // Çipin etiketi: çıplak "1/2" saha denetiminde "bu ne?" diye
              // sorulan bir rakam çiftiydi — neyin sayıldığı yazılmadan
              // ücretsiz ürün limiti anlaşılmıyordu. Artık "1/2 ürün" yazar,
              // uzun basınca (ve ekran okuyucuda) limitin ne olduğunu
              // anlatan ipucu görünür.
              Tooltip(
                message: l10n.heroFreeQuotaTooltip(
                  PlanService.freeProductLimit,
                ),
                child: InkWell(
                  key: const Key('heroBadge'),
                  borderRadius: BorderRadius.circular(999),
                  onTap: onBadgeTap,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isNearLimit
                          ? AppPalette.accent
                          : Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      l10n.heroFreeQuotaChip(
                        products.length,
                        PlanService.freeProductLimit,
                      ),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: isNearLimit
                            ? AppPalette.ink
                            : AppPalette.heroSubtitleInk,
                      ),
                      maxLines: 1,
                      // Büyük textScaler'da çip kart genişliğini aşmasın.
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Hero kartındaki toplam değer — açılışta 0'dan hedef değere 700ms'de
/// zıplamasız (tabular rakam) sayar. `disableAnimations` açıkken anında son
/// kare gösterilir.
class _HeroValueCounter extends StatelessWidget {
  final double value;

  const _HeroValueCounter({required this.value});

  static const _style = TextStyle(
    color: AppPalette.heroInk,
    fontSize: 23,
    fontWeight: FontWeight.w800,
    height: 1.1,
    letterSpacing: -0.4,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) {
      return Text(
        _HeroContent._formatValue(value),
        style: _style,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }
    return TweenAnimationBuilder<double>(
      key: ValueKey(value),
      tween: Tween(begin: 0, end: value),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (context, animatedValue, _) => Text(
        _HeroContent._formatValue(animatedValue),
        style: _style,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

/// Kasada garantisi hâlâ geçerli bir ürün yokken gösterilen nötr halka —
/// [WarrantyRing]'in gün oranı hesabı burada anlamsız olduğu için ayrı,
/// sade bir gösterim kullanılır.
class _NeutralRing extends StatelessWidget {
  const _NeutralRing();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 80,
      height: 80,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.24),
            width: 10,
          ),
        ),
        child: Center(
          child: MediaQuery.withNoTextScaling(
            child: Text(
              '—',
              style: TextStyle(
                fontSize: 27,
                fontWeight: FontWeight.w900,
                color: AppPalette.heroSubtitleInk,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
