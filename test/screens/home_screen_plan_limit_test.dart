import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/data/product_repository.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/home_screen.dart';
import 'package:muhur/theme/app_theme.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';

import '../support/fake_auth_service.dart';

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

void main() {
  testWidgets(
    '14 ürün: FAB\'a dokununca ekleme sayfası (bottom sheet) açılır',
    (tester) async {
      final repository = _FakeRepository(
        List.generate(14, (i) => _product('p$i')),
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: HomeScreen(
            repository: repository,
            uid: 'u1',
            authService: fakeAuthService(),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();

      expect(find.text('Elle ekle'), findsOneWidget);
      expect(find.text('Mühür Pro'), findsNothing);
    },
  );

  testWidgets(
    '15 ürün: FAB\'a dokununca ekleme akışı yerine Pro ekranı açılır',
    (tester) async {
      final repository = _FakeRepository(
        List.generate(15, (i) => _product('p$i')),
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: HomeScreen(
            repository: repository,
            uid: 'u1',
            authService: fakeAuthService(),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();

      expect(find.text('Mühür Pro'), findsOneWidget);
      expect(find.text('Elle ekle'), findsNothing);
    },
  );

  testWidgets('15 ürün: Pro ekranında ücretsiz-geçiş butonu yok, kapatınca (X) '
      'ekleme akışı AÇILMAZ', (tester) async {
    final repository = _FakeRepository(
      List.generate(15, (i) => _product('p$i')),
    );

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: HomeScreen(
          repository: repository,
          uid: 'u1',
          authService: fakeAuthService(),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();

    expect(find.text('Mühür Pro'), findsOneWidget);
    // RevenueCat/Play canlıya alınıp satın alma doğrulandıktan sonra
    // "Şimdilik devam et" kaçış butonu kaldırıldı (19 Ağu kararı) — artık
    // limit duvarında ücretsiz geçiş yolu YOK.
    expect(find.text('Şimdilik devam et'), findsNothing);
    expect(find.byKey(const Key('proContinueForNow')), findsNothing);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    expect(find.text('Mühür Pro'), findsNothing);
    expect(find.text('Elle ekle'), findsNothing);
  });

  testWidgets(
    '12 ürün: hero kartın "12/15" rozeti görünür ama eski uyarı şeridi yok',
    (tester) async {
      final repository = _FakeRepository(
        List.generate(12, (i) => _product('p$i')),
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: HomeScreen(
            repository: repository,
            uid: 'u1',
            authService: fakeAuthService(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('sınırsız için Pro'), findsNothing);
      expect(find.text('12/15'), findsOneWidget);
    },
  );

  testWidgets(
    '13 ürün: hero kartın "13/15" rozetine dokununca Pro ekranı açılır',
    (tester) async {
      final repository = _FakeRepository(
        List.generate(13, (i) => _product('p$i')),
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: HomeScreen(
            repository: repository,
            uid: 'u1',
            authService: fakeAuthService(),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('13/15'), findsOneWidget);

      await tester.tap(find.byKey(const Key('heroBadge')));
      await tester.pumpAndSettle();

      expect(find.text('Mühür Pro'), findsOneWidget);
    },
  );
}
