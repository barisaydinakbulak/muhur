import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/generated/app_localizations.dart';
import '../services/analytics_service.dart';
import '../services/plan_service.dart';
import '../theme/app_theme.dart';

/// [ProScreen]'i tam ekran modal olarak açar (alttan kayarak gelir).
/// Push edilen ekranın kendi [Scaffold]'u var — Material atası eksikliği
/// sorununa düşmez.
///
/// [trigger]: ekranın nereden açıldığı — analytics `pro_screen_shown`
/// olayına gider (ör. "limit"/"profile").
///
/// [infoMessage] verilirse (ör. toplu tarama akışında "3 belge işlendi, 4
/// tanesi için limit doldu") üstte, kapatma butonunun altında bir bilgi
/// şeridi olarak gösterilir.
///
/// Döndürdüğü `bool`: kullanıcı "Şimdilik devam et" seçtiyse `true` — yalnız
/// geçici-duvar tetikleyicilerinde (`limit`/`batch_limit`/`export`/`report`,
/// bkz. `_kBypassableTriggers`) ekranda görünür. Kapatma (X) veya arka plana
/// dokunma gibi diğer tüm çıkışlarda `false`.
Future<bool> showProScreen(
  BuildContext context, {
  String? uid,
  String trigger = 'unknown',
  String? infoMessage,
}) async {
  final result = await Navigator.of(context).push<bool>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) =>
          ProScreen(uid: uid, trigger: trigger, infoMessage: infoMessage),
    ),
  );
  return result ?? false;
}

/// RevenueCat bağlanana kadar "Şimdilik devam et" kaçış butonunun
/// göründüğü tetikleyiciler — satın alma yolu olmadığı için kullanıcının
/// tıkanmaması gereken TÜM geçici Pro duvarları (bkz. yukarıdaki yorum).
/// `hero`/`profile` gibi kullanıcının kendi isteğiyle açtığı, duvara
/// toslamadığı girişler kapsam dışıdır.
const _kBypassableTriggers = {'limit', 'batch_limit', 'export', 'report'};

enum _ProPlan { monthly, yearly }

/// "Mühür Pro" paywall ekranı — UI konseptindeki 04 numaralı ekrana birebir.
///
/// **Satın alma henüz bağlı DEĞİL**: "Pro'ya geç" butonu şimdilik yalnızca
/// bir bilgi SnackBar'ı gösterir ve niyet kaydı düşer. Plan seçimi burada
/// yerel state olarak tutuluyor; RevenueCat entegrasyonu sonraki aşamada bu
/// seçimi gerçek satın alma akışına bağlayacak.
class ProScreen extends StatefulWidget {
  /// Niyet kaydının yazılacağı kullanıcı — `null` ise (oturum bulunamadı)
  /// kayıt atlanır, ekran yine de çalışır.
  final String? uid;

  /// Ekranın açılış nedeni — `pro_screen_shown` analytics olayına gider.
  final String trigger;

  /// Verilirse üstte bir bilgi şeridi olarak gösterilir (ör. toplu tarama
  /// akışındaki limit dolma bilgisi).
  final String? infoMessage;

  /// Testler için enjekte edilebilir; verilmezse [PlanService.recordProInterest]
  /// üzerinden gerçek Firestore'a yazar.
  final Future<void> Function(String uid)? recordInterest;

  /// Testler için enjekte edilebilir; verilmezse gerçek Firebase Analytics
  /// üzerinden çalışan uygulama tembel oluşturulur.
  final AnalyticsService? analyticsService;

  const ProScreen({
    super.key,
    this.uid,
    this.trigger = 'unknown',
    this.infoMessage,
    this.recordInterest,
    this.analyticsService,
  });

  @override
  State<ProScreen> createState() => _ProScreenState();
}

class _ProScreenState extends State<ProScreen> {
  _ProPlan _selected = _ProPlan.yearly;

  late final AnalyticsService _analytics =
      widget.analyticsService ?? AnalyticsService();

  @override
  void initState() {
    super.initState();
    unawaited(_analytics.proScreenShown(trigger: widget.trigger));
  }

  Future<void> _onUpgradePressed() async {
    unawaited(_analytics.proInterest());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).proComingSoonSnackbar),
      ),
    );

    final uid = widget.uid;
    if (uid == null) return;
    final record = widget.recordInterest ?? PlanService.recordProInterest;
    try {
      await record(uid);
    } catch (_) {
      // Niyet kaydı başarısız olsa da kullanıcı akışını bozmayalım.
    }
  }

  // GEÇİCİ — bkz. yukarıdaki buton yorumu. RevenueCat canlıya alınınca bu
  // metot ve çağıran buton birlikte kaldırılacak.
  void _onContinueForNowPressed() {
    unawaited(_analytics.proLimitBypass());
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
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
        child: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.topLeft,
                child: IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.close, color: AppPalette.proInk),
                ),
              ),
              if (widget.infoMessage != null) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                  child: Container(
                    key: const Key('proInfoMessage'),
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.24),
                      ),
                    ),
                    child: Text(
                      widget.infoMessage!,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppPalette.proInk,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.shield_rounded,
                        size: 52,
                        color: AppPalette.proCheck,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        AppLocalizations.of(context).muhurProTitle,
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          color: AppPalette.proInk,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        AppLocalizations.of(context).proSubtitle,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppPalette.proSubtitle,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 28),
                      const _FeatureList(),
                      const SizedBox(height: 28),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: _PlanCard(
                                title: AppLocalizations.of(context).planMonthly,
                                price: '₺39,99',
                                subNote: '₺479,88/yıl',
                                selected: _selected == _ProPlan.monthly,
                                onTap: () => setState(
                                  () => _selected = _ProPlan.monthly,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _PlanCard(
                                title: AppLocalizations.of(context).planYearly,
                                price: '₺299',
                                subNote: '₺24,9/ay',
                                badgeText: '%38 avantaj',
                                selected: _selected == _ProPlan.yearly,
                                onTap: () =>
                                    setState(() => _selected = _ProPlan.yearly),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: Column(
                  children: [
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: _onUpgradePressed,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppPalette.accent,
                          foregroundColor: AppPalette.ink,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          AppLocalizations.of(context).upgradeToProButton,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      AppLocalizations.of(context).cancelAnytimeNote,
                      style: const TextStyle(
                        fontSize: 9.5,
                        color: AppPalette.proSubtitle,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    // GEÇİCİ KAÇIŞ YOLU — RevenueCat henüz bağlı değil, Pro
                    // satın alınamıyor. Tüm geçici-duvar tetikleyicilerinde
                    // (limit/batch_limit/export/report) görünür; kullanıcı
                    // paywall'ı bilinçli olarak erteler, sessiz limit
                    // yükseltmesi DEĞİLDİR (DURUM.md, 18 Ağu kararı — aynı
                    // ilke tüm Pro duvarlarına uygulanır). Abonelik canlıya
                    // alınınca bu buton ve [_onContinueForNowPressed]
                    // KALDIRILACAK.
                    if (_kBypassableTriggers.contains(widget.trigger)) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        height: 46,
                        child: OutlinedButton(
                          key: const Key('proContinueForNow'),
                          onPressed: _onContinueForNowPressed,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppPalette.proInk,
                            side: const BorderSide(
                              color: AppPalette.proSubtitle,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Text(
                            AppLocalizations.of(
                              context,
                            ).proContinueForNowButton,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppPalette.proInk,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeatureList extends StatelessWidget {
  const _FeatureList();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final features = [
      l10n.proFeatureUnlimited(PlanService.freeProductLimit),
      l10n.proFeatureFamilySharing,
      l10n.proFeatureNoWatermark,
      l10n.proFeatureBackupExport,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final feature in features) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.check, size: 16, color: AppPalette.proCheck),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  feature,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppPalette.proInk,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _PlanCard extends StatelessWidget {
  final String title;
  final String price;
  final String? subNote;
  final String? badgeText;
  final bool selected;
  final VoidCallback onTap;

  const _PlanCard({
    required this.title,
    required this.price,
    this.subNote,
    this.badgeText,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Beyaz (dolu) zemin SEÇİLİ kartı takip eder — hangi plan seçilirse o
    // öne çıkar; animasyonlu Container geçişi yumuşatır.
    final solid = selected;
    final titleColor = solid ? AppPalette.ink : AppPalette.proInk;
    final priceColor = solid ? AppPalette.ink : AppPalette.proInk;
    final subNoteColor = solid
        ? AppPalette.ink.withValues(alpha: 0.6)
        : AppPalette.proSubtitle;

    final card = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      // Seçim değişimi animasyonlu: kenarlık/zemin yumuşak geçer, seçilen
      // kart hafifçe büyür — "hangisi seçili" gözle takip edilir.
      child: AnimatedScale(
        scale: selected ? 1.0 : 0.94,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          width: double.infinity,
          padding: EdgeInsets.fromLTRB(16, badgeText != null ? 20 : 16, 16, 16),
          decoration: BoxDecoration(
            color: solid ? Colors.white : Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected
                  ? AppPalette.accent
                  : Colors.white.withValues(alpha: solid ? 0 : 0.24),
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: titleColor,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 6),
              Text(
                price,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: priceColor,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (subNote != null) ...[
                const SizedBox(height: 2),
                Text(
                  subNote!,
                  style: TextStyle(fontSize: 10.5, color: subNoteColor),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ),
    );

    if (badgeText == null) return card;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        card,
        Positioned(
          top: -10,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppPalette.accent,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                badgeText!,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: AppPalette.ink,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
