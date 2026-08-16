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
    final priceText = NumberFormat.currency(
      locale: 'tr_TR',
      symbol: '₺',
      decimalDigits: 0,
    ).format(totalValue);
    final isNearLimit =
        products.length >= PlanService.nearLimitWarningThreshold;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppPalette.heroBackgroundTop,
            AppPalette.heroBackgroundBottom,
          ],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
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
                Text(
                  priceText,
                  style: const TextStyle(
                    color: AppPalette.heroInk,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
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
                InkWell(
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
                      '${products.length}/${PlanService.freeProductLimit}',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: isNearLimit
                            ? AppPalette.ink
                            : AppPalette.heroSubtitleInk,
                      ),
                      maxLines: 1,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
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
