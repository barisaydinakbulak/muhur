import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import 'package:muhur/data/product_repository.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/profile_screen.dart';
import 'package:muhur/services/auth_service.dart';
import 'package:muhur/services/ingest_alias_service.dart';
import 'package:muhur/services/plan_service.dart';
import 'package:muhur/theme/app_theme.dart';

/// Telefonda yapılan kullanılabilirlik denetiminin Profil ekranına düşen
/// bulguları:
/// 1. "Kasayı dışa aktar"/"Harcama raporu" sıradan ayar satırı gibi
///    görünüyordu — Pro kilidi ancak dokununca anlaşılıyordu,
/// 2. misafir modda "Çıkış yap" ile "Hesabı sil" birebir aynı kırmızı
///    stildeydi — geri alınamaz işlem sıradan işlemle eşit ağırlıktaydı,
/// 3. satır ikonları karışık setti (Phosphor Fill + Material outline).
class _FakeProPlanService extends PlanService {
  _FakeProPlanService({required super.repository});

  @override
  Stream<PlanStatus> watchStatus() =>
      Stream.value(const PlanStatus(isPro: true, activeProductCount: 0));
}

class _FakeIngestAliasService implements IngestAliasService {
  @override
  Future<IngestAliasResult> getAlias() async => const IngestAliasResult(
    alias: 'kasa-abc@beklemede.muhur.example',
    active: false,
  );
}

class _FakeRepository implements ProductRepository {
  const _FakeRepository();

  @override
  Stream<List<Product>> watchProducts() => Stream.value(const []);

  @override
  Future<void> addProduct(Product product) async {}

  @override
  Future<void> deleteProduct(String id) async {}

  @override
  Future<void> updateNotificationPrefs(
    String id,
    NotificationPrefs prefs,
  ) async {}

  @override
  Future<void> updateReceiptDocument(
    String id, {
    required String storagePath,
    required String mimeType,
  }) async {}

  @override
  Future<void> updateMaintenanceReminders(
    String id,
    List<MaintenanceReminder> reminders,
  ) async {}

  @override
  Future<void> updateProduct(Product product) async {}
}

AuthService _authService({bool anonymous = false}) {
  final user = AuthUserInfo(uid: 'u1', isAnonymous: anonymous);
  return AuthService(
    getCurrentUser: () => user,
    watchAuthState: () => Stream.value(user),
  );
}

Future<void> _pumpProfile(
  WidgetTester tester, {
  bool isPro = false,
  bool anonymous = false,
  ThemeData? theme,
  double textScale = 1.0,
  Size viewSize = const Size(1200, 7200),
}) async {
  // Profil TEK bir ListView — "Çıkış yap"/"Hesabı sil" varsayılan 800x600
  // test yüzeyinde hiç build edilmiyor. Uzun bir görünüm kullanarak tüm
  // satırları aynı karede ölçüyoruz (kaydırma senaryosu ayrı testlerin işi).
  tester.view.physicalSize = viewSize;
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);

  const repository = _FakeRepository();
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: theme ?? AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: ProfileScreen(
        authService: _authService(anonymous: anonymous),
        repository: repository,
        ingestAliasService: _FakeIngestAliasService(),
        planService: isPro
            ? _FakeProPlanService(repository: repository)
            : PlanService(repository: repository),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Color? _foregroundOf(WidgetTester tester, String label) {
  final button = tester.widget<OutlinedButton>(
    find.widgetWithText(OutlinedButton, label),
  );
  return button.style?.foregroundColor?.resolve(<WidgetState>{});
}

void main() {
  testWidgets(
    'ücretsiz kullanıcıda dışa aktar ve harcama raporu satırları PRO rozeti taşır',
    (tester) async {
      await _pumpProfile(tester);

      expect(find.byKey(const Key('proLockBadge')), findsNWidgets(2));

      // Rozet gerçekten bu iki satırın İÇİNDE — ekranın başka yerinde değil.
      for (final rowKey in const ['exportVaultRow', 'spendingReportRow']) {
        expect(
          find.descendant(
            of: find.byKey(Key(rowKey)),
            matching: find.byKey(const Key('proLockBadge')),
          ),
          findsOneWidget,
          reason: '$rowKey satırında PRO rozeti yok',
        );
      }
    },
  );

  testWidgets('Pro aktifken kilit rozeti hiç gösterilmez', (tester) async {
    await _pumpProfile(tester, isPro: true);

    expect(find.byKey(const Key('proLockBadge')), findsNothing);
    // Pro'ya ait "sahip olma" rozeti ise başlıkta durur — ikisi karışmasın.
    expect(find.byKey(const Key('proBadge')), findsOneWidget);
  });

  testWidgets('"Çıkış yap" nötr, yalnız "Hesabı sil" tehlike rengini taşır', (
    tester,
  ) async {
    await _pumpProfile(tester, anonymous: true);

    final signOut = _foregroundOf(tester, 'Çıkış yap');
    final deleteAccount = _foregroundOf(tester, 'Hesabı sil');

    expect(deleteAccount, AppPalette.danger);
    expect(
      signOut,
      isNot(AppPalette.danger),
      reason:
          'Çıkış yap hâlâ hesap silmeyle aynı kırmızı stilde — geri '
          'alınamaz işlem sıradan işlemle eşit ağırlıkta görünüyor',
    );
  });

  testWidgets('Profil satır ikonları tek settir (Phosphor Fill)', (
    tester,
  ) async {
    await _pumpProfile(tester);

    // Yeni set — beklenen ikonlar yerinde.
    expect(find.byIcon(PhosphorIconsFill.shieldStar), findsOneWidget);
    expect(find.byIcon(PhosphorIconsFill.export), findsOneWidget);
    expect(find.byIcon(PhosphorIconsFill.chartPie), findsOneWidget);
    expect(find.byIcon(PhosphorIconsFill.shieldCheck), findsOneWidget);
    expect(find.byIcon(PhosphorIconsFill.chatCircleText), findsWidgets);
    expect(find.byIcon(PhosphorIconsFill.caretRight), findsWidgets);

    // Eski karışık set — hiçbiri kalmamalı.
    for (final legacy in const [
      Icons.shield_rounded,
      Icons.ios_share_outlined,
      Icons.pie_chart_outline,
      Icons.chat_bubble_outline,
      Icons.chevron_right,
      Icons.open_in_new,
      Icons.alternate_email,
      Icons.logout,
      Icons.delete_forever_outlined,
    ]) {
      expect(
        find.byIcon(legacy),
        findsNothing,
        reason: 'Material ikon hâlâ kullanımda: $legacy',
      );
    }
  });

  testWidgets('koyu temada ve büyük yazı ölçeğinde taşma/hata olmaz', (
    tester,
  ) async {
    await _pumpProfile(
      tester,
      theme: AppTheme.dark,
      anonymous: true,
      textScale: 1.8,
      // Gerçek telefon oranı — büyük yazı ölçeğinde taşma burada çıkar.
      viewSize: const Size(1080, 2340),
    );

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('exportVaultRow')), findsOneWidget);
    expect(find.byKey(const Key('proLockBadge')), findsNWidgets(2));
  });
}
