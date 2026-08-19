import 'package:flutter/material.dart';

import '../l10n/generated/app_localizations.dart';
import '../services/onboarding_service.dart';
import '../theme/app_theme.dart';

/// [OnboardingService] bayrağına göre önce [OnboardingScreen]'i, daha sonra
/// (ya da hiç gösterilmemişse baştan) [builder]'ın döndürdüğü asıl ekranı
/// gösterir. Firebase'e dokunmadığı için kendi başına test edilebilir — asıl
/// açılış zinciri (main.dart) bunu [WelcomeScreen]/[HomeScreen] kararından
/// ÖNCE sarmalayarak kullanır.
class OnboardingGate extends StatefulWidget {
  final OnboardingService onboardingService;
  final WidgetBuilder builder;

  const OnboardingGate({
    super.key,
    required this.onboardingService,
    required this.builder,
  });

  @override
  State<OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends State<OnboardingGate> {
  bool? _hasSeenOnboarding;

  @override
  void initState() {
    super.initState();
    widget.onboardingService
        .hasSeenOnboarding()
        .then((seen) {
          if (mounted) setState(() => _hasSeenOnboarding = seen);
        })
        .catchError((Object _) {
          // Bayrak okunamazsa kullanıcıyı yükleme çemberinde bırakma —
          // onboarding'i atla, uygulama her koşulda açılsın.
          if (mounted) setState(() => _hasSeenOnboarding = true);
        });
  }

  Future<void> _finishOnboarding() async {
    await widget.onboardingService.markSeen();
    if (mounted) setState(() => _hasSeenOnboarding = true);
  }

  @override
  Widget build(BuildContext context) {
    final seen = _hasSeenOnboarding;
    if (seen == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!seen) {
      return OnboardingScreen(onFinish: _finishOnboarding);
    }
    return widget.builder(context);
  }
}

/// Uygulamanın ilk kurulumunda (karşılama ekranından ÖNCE) bir kez gösterilen
/// 3 sayfalık tanıtım. Gösterilip gösterilmediği [OnboardingService] ile
/// SharedPreferences'ta işaretlenir — bu widget kendi başına o kararı
/// vermez, yalnızca sayfaları gezdirir ve bitince/atlanınca [onFinish]'i
/// çağırır. Kendi [Scaffold]'u vardır — `MuhurApp.home` zincirine doğrudan
/// verilebilir, tema kaybı olmaz.
class OnboardingScreen extends StatefulWidget {
  final VoidCallback onFinish;

  const OnboardingScreen({super.key, required this.onFinish});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  static const _pageCount = 6;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onNextPressed() {
    if (_page == _pageCount - 1) {
      widget.onFinish();
      return;
    }
    _controller.nextPage(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = MuhurColors.of(context);
    final isLastPage = _page == _pageCount - 1;

    final pages = [
      _OnboardingPageData(
        icon: Icons.receipt_long_outlined,
        title: l10n.onboardingTitle1,
        body: l10n.onboardingBody1,
      ),
      _OnboardingPageData(
        icon: Icons.notifications_active_outlined,
        title: l10n.onboardingTitle2,
        body: l10n.onboardingBody2,
      ),
      _OnboardingPageData(
        icon: Icons.handyman_outlined,
        title: l10n.onboardingTitle3,
        body: l10n.onboardingBody3,
      ),
      _OnboardingPageData(
        icon: Icons.support_agent_outlined,
        title: l10n.onboardingTitle4,
        body: l10n.onboardingBody4,
      ),
      _OnboardingPageData(
        icon: Icons.verified_outlined,
        title: l10n.onboardingTitle5,
        body: l10n.onboardingBody5,
      ),
      _OnboardingPageData(
        icon: Icons.folder_shared_outlined,
        title: l10n.onboardingTitle6,
        body: l10n.onboardingBody6,
      ),
    ];

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 4, top: 4),
                child: TextButton(
                  onPressed: widget.onFinish,
                  child: Text(
                    l10n.onboardingSkip,
                    style: TextStyle(color: colors.sectionLabel),
                  ),
                ),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: pages.length,
                onPageChanged: (index) => setState(() => _page = index),
                itemBuilder: (context, index) =>
                    _OnboardingPage(data: pages[index], colors: colors),
              ),
            ),
            _DotsIndicator(count: pages.length, index: _page),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 0, 28, 24),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _onNextPressed,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppPalette.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    isLastPage ? l10n.onboardingStart : l10n.onboardingNext,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingPageData {
  final IconData icon;
  final String title;
  final String body;

  const _OnboardingPageData({
    required this.icon,
    required this.title,
    required this.body,
  });
}

class _OnboardingPage extends StatelessWidget {
  final _OnboardingPageData data;
  final MuhurColors colors;

  const _OnboardingPage({required this.data, required this.colors});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(32, 24, 32, 8),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 96,
                  height: 96,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.iconBoxBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(data.icon, size: 46, color: AppPalette.primary),
                ),
                const SizedBox(height: 28),
                Text(
                  data.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppPalette.primary,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  data.body,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.sectionLabel,
                    fontSize: 14.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DotsIndicator extends StatelessWidget {
  final int count;
  final int index;

  const _DotsIndicator({required this.count, required this.index});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: i == index ? 20 : 6,
            height: 6,
            decoration: BoxDecoration(
              color: i == index
                  ? AppPalette.primary
                  : AppPalette.primary.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ],
      ],
    );
  }
}
