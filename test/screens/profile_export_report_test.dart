import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/data/product_repository.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/pro_screen.dart';
import 'package:muhur/screens/profile_screen.dart';
import 'package:muhur/screens/spending_report_screen.dart';
import 'package:muhur/services/auth_service.dart';
import 'package:muhur/services/ingest_alias_service.dart';
import 'package:muhur/services/plan_service.dart';
import 'package:muhur/services/vault_export_service.dart';
import 'package:muhur/theme/app_theme.dart';

/// "Kasayı dışa aktar"/"Harcama raporu" satırları için Pro gate testleri.
/// `PlanService.watchStatus()` şu an HER ZAMAN `isPro: false` döner (bkz.
/// `plan_service.dart` dosya başı yorumu — RevenueCat henüz bağlı değil).
/// Bu sınıf, "Pro zaten var" senaryosunu enjekte edebilmek için override
/// eder — [PlanService] kapalı (final) bir sınıf DEĞİL, testler için bu yol
/// açık bırakılmış.
class _FakeProPlanService extends PlanService {
  _FakeProPlanService({required super.repository});

  @override
  Stream<PlanStatus> watchStatus() =>
      Stream.value(const PlanStatus(isPro: true, activeProductCount: 0));
}

/// Kullanıcı `isAnonymous: false` olduğunda [ProfileScreen] "E-posta ile
/// ekle" satırı için gerçek `CloudFunctionsIngestAliasService`'i (Firebase
/// gerektirir) tembel kurar — bu testlerde Firebase HİÇ başlatılmadığından
/// sahte enjekte etmek şart (bkz. `profile_screen_test.dart`daki aynı desen).
class _FakeIngestAliasService implements IngestAliasService {
  @override
  Future<IngestAliasResult> getAlias() async => const IngestAliasResult(
    alias: 'kasa-abc@beklemede.muhur.example',
    active: false,
  );
}

class _FakeRepository implements ProductRepository {
  final List<Product> products;

  _FakeRepository(this.products);

  @override
  Stream<List<Product>> watchProducts() => Stream.value(products);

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

Product _product(String id) => Product(
  id: id,
  name: 'Ürün $id',
  store: 'Mağaza',
  categoryId: 'electronics',
  purchaseDate: DateTime(2026, 1, 1),
  amountValue: 100,
  warrantyMonths: 12,
  createdAt: DateTime(2026, 1, 1),
  updatedAt: DateTime(2026, 1, 1),
);

AuthService _authService() => AuthService(
  getCurrentUser: () => const AuthUserInfo(uid: 'u1', isAnonymous: false),
  watchAuthState: () =>
      Stream.value(const AuthUserInfo(uid: 'u1', isAnonymous: false)),
);

Future<void> _pumpProfile(
  WidgetTester tester, {
  required List<Product> products,
  PlanService? planService,
  VaultExportService? exportService,
}) async {
  final repository = _FakeRepository(products);
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.light,
      home: ProfileScreen(
        authService: _authService(),
        repository: repository,
        ingestAliasService: _FakeIngestAliasService(),
        planService: planService ?? PlanService(repository: repository),
        exportService: exportService,
      ),
    ),
  );
  await tester.pump();
}

void main() {
  group('Kasayı dışa aktar', () {
    testWidgets('satır görünür', (tester) async {
      await _pumpProfile(tester, products: [_product('p1')]);
      expect(find.text('Kasayı dışa aktar'), findsOneWidget);
    });

    testWidgets(
      'isPro=false iken dokununca Pro ekranı açılır, format sheet AÇILMAZ',
      (tester) async {
        await _pumpProfile(tester, products: [_product('p1')]);

        await tester.tap(find.text('Kasayı dışa aktar'));
        await tester.pumpAndSettle();

        expect(find.text('Mühür Pro'), findsOneWidget);
        expect(find.text('CSV (e-tablo)'), findsNothing);
        expect(find.text('PDF (tablo)'), findsNothing);
      },
    );

    testWidgets(
      // Regresyon: denetci bulgusu — pro_screen.dart'taki kaçış butonu
      // yalnız trigger:'limit' iken çiziliyordu, bu yüzden export/report
      // Pro duvarları RevenueCat bağlanana kadar HİÇBİR kullanıcı
      // tarafından geçilemiyordu (bkz. `pro_screen_test.dart`daki
      // trigger bazlı testler). "Şimdilik devam et" sonrası format sheet
      // açılmalı ve seçilen format export servisine gitmeli.
      'isPro=false iken "Şimdilik devam et" ile devam edilirse format '
      'sheet açılır ve export çalışır',
      (tester) async {
        String? writtenFileName;
        final exportService = VaultExportService(
          fileWriter: (bytes, name) async {
            writtenFileName = name;
            return '/fake/tmp/$name';
          },
          sharer: (path) async {},
        );

        await _pumpProfile(
          tester,
          products: [_product('p1')],
          exportService: exportService,
        );

        await tester.tap(find.text('Kasayı dışa aktar'));
        await tester.pumpAndSettle();

        expect(find.byType(ProScreen), findsOneWidget);
        await tester.tap(find.byKey(const Key('proContinueForNow')));
        await tester.pumpAndSettle();

        // find.text('Mühür Pro') KULLANMA — profil ekranında kalıcı bir
        // "Mühür Pro" giriş noktası (satırı) var, paywall kapansa da o
        // satır her zaman görünür; asıl kanıt paywall widget'ının
        // (ProScreen) kalkmış olması ve format sheet'in açılmış olması.
        expect(find.byType(ProScreen), findsNothing);
        expect(find.text('Nasıl dışa aktaralım?'), findsOneWidget);

        await tester.tap(find.text('CSV (e-tablo)'));
        await tester.pumpAndSettle();

        expect(writtenFileName, 'muhur-kasa.csv');
      },
    );

    testWidgets(
      'Pro kullanıcıda + boş kasa: format sheet açılmadan bilgi mesajı '
      'gösterilir',
      (tester) async {
        final repository = _FakeRepository(const []);
        await _pumpProfile(
          tester,
          products: const [],
          planService: _FakeProPlanService(repository: repository),
        );

        await tester.tap(find.text('Kasayı dışa aktar'));
        await tester.pump();
        await tester.pump();

        expect(
          find.text('Kasan boş — dışa aktaracak ürün yok.'),
          findsOneWidget,
        );
        expect(find.text('CSV (e-tablo)'), findsNothing);
      },
    );

    testWidgets(
      'Pro kullanıcıda + ürün var: format sheet açılır, CSV seçilince '
      'export servisine doğru biçimle iletilir',
      (tester) async {
        final repository = _FakeRepository([_product('p1')]);
        final calls = <String>[];
        String? writtenFileName;

        final exportService = VaultExportService(
          fileWriter: (bytes, name) async {
            calls.add('write:$name');
            writtenFileName = name;
            return '/fake/tmp/$name';
          },
          sharer: (path) async {
            calls.add('share:$path');
          },
        );

        await _pumpProfile(
          tester,
          products: [_product('p1')],
          planService: _FakeProPlanService(repository: repository),
          exportService: exportService,
        );

        await tester.tap(find.text('Kasayı dışa aktar'));
        await tester.pumpAndSettle();

        expect(find.text('Nasıl dışa aktaralım?'), findsOneWidget);
        expect(find.text('CSV (e-tablo)'), findsOneWidget);
        expect(find.text('PDF (tablo)'), findsOneWidget);

        await tester.tap(find.text('CSV (e-tablo)'));
        await tester.pumpAndSettle();

        expect(writtenFileName, 'muhur-kasa.csv');
        expect(calls, [
          'write:muhur-kasa.csv',
          'share:/fake/tmp/muhur-kasa.csv',
        ]);
      },
    );

    testWidgets('PDF seçilince export servisine PDF olarak iletilir', (
      tester,
    ) async {
      final repository = _FakeRepository([_product('p1')]);
      String? writtenFileName;

      final exportService = VaultExportService(
        fileWriter: (bytes, name) async {
          writtenFileName = name;
          expect(bytes, isA<Uint8List>());
          expect(bytes.length, greaterThan(0));
          return '/fake/tmp/$name';
        },
        sharer: (path) async {},
      );

      await _pumpProfile(
        tester,
        products: [_product('p1')],
        planService: _FakeProPlanService(repository: repository),
        exportService: exportService,
      );

      await tester.tap(find.text('Kasayı dışa aktar'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('PDF (tablo)'));
      await tester.pumpAndSettle();

      expect(writtenFileName, 'muhur-kasa.pdf');
      expect(tester.takeException(), isNull);
    });
  });

  group('Harcama raporu', () {
    testWidgets('satır görünür', (tester) async {
      await _pumpProfile(tester, products: [_product('p1')]);
      expect(find.text('Harcama raporu'), findsOneWidget);
    });

    testWidgets('isPro=false iken dokununca Pro ekranı açılır, rapor açılmaz', (
      tester,
    ) async {
      await _pumpProfile(tester, products: [_product('p1')]);

      await tester.tap(find.text('Harcama raporu'));
      await tester.pumpAndSettle();

      expect(find.text('Mühür Pro'), findsOneWidget);
      expect(find.byType(SpendingReportScreen), findsNothing);
    });

    testWidgets('Pro kullanıcıda dokununca rapor ekranı açılır', (
      tester,
    ) async {
      final repository = _FakeRepository([_product('p1')]);
      await _pumpProfile(
        tester,
        products: [_product('p1')],
        planService: _FakeProPlanService(repository: repository),
      );

      await tester.tap(find.text('Harcama raporu'));
      await tester.pumpAndSettle();

      expect(find.byType(SpendingReportScreen), findsOneWidget);
      expect(find.text('Harcama Raporu'), findsOneWidget);
    });

    testWidgets(
      // Regresyon: bkz. yukarıdaki "Kasayı dışa aktar" bypass testinin
      // yorumu — aynı kaçış yolu Harcama raporu için de çalışmalı.
      'isPro=false iken "Şimdilik devam et" ile devam edilirse rapor '
      'ekranı açılır',
      (tester) async {
        await _pumpProfile(tester, products: [_product('p1')]);

        await tester.tap(find.text('Harcama raporu'));
        await tester.pumpAndSettle();

        expect(find.byType(ProScreen), findsOneWidget);
        await tester.tap(find.byKey(const Key('proContinueForNow')));
        await tester.pumpAndSettle();

        expect(find.byType(ProScreen), findsNothing);
        expect(find.byType(SpendingReportScreen), findsOneWidget);
      },
    );
  });
}
