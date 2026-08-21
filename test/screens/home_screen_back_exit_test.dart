import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/data/product_repository.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/home_screen.dart';
import 'package:muhur/screens/profile_screen.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';

import '../support/fake_auth_service.dart';

/// Kasa ekranı (kök rota) tek başına ürün içermez — burada boş kasa yeterli,
/// senaryo geri tuşu davranışını test ediyor.
class _EmptyRepository implements ProductRepository {
  const _EmptyRepository();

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

Future<void> _pump(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: HomeScreen(
        repository: const _EmptyRepository(),
        authService: fakeAuthService(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('Kasa ekranı geri tuşu (çift basışta çık)', () {
    testWidgets('ilk sistem geri tuşu uygulamayı KAPATMAZ, uyarı SnackBar'
        "ı gösterir", (tester) async {
      final popCalls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          popCalls.add(call);
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
      });

      await _pump(tester);

      // Sistemin geri tuşuna basmasını simüle eder (Navigator.maybePop
      // yoluyla PopScope.onPopInvokedWithResult'ı tetikler).
      await tester.binding.handlePopRoute();
      await tester.pump();

      expect(find.text('Çıkmak için tekrar basın'), findsOneWidget);
      // Uygulama hâlâ ayakta: kasa ekranı görünür, platforma çıkış
      // komutu GÖNDERİLMEDİ.
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(popCalls.where((c) => c.method == 'SystemNavigator.pop'), isEmpty);
    });

    testWidgets('2 saniye içinde ikinci geri tuşu gerçekten çıkışı tetikler', (
      tester,
    ) async {
      final popCalls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          popCalls.add(call);
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
      });

      await _pump(tester);

      await tester.binding.handlePopRoute();
      await tester.pump();
      // Hemen ardından (pencere içinde) ikinci basış.
      await tester.binding.handlePopRoute();
      await tester.pump();

      expect(
        popCalls.where((c) => c.method == 'SystemNavigator.pop'),
        hasLength(1),
      );
    });
  });

  group('Profil sekmesinde geri tuşu', () {
    testWidgets('Profil sekmesindeyken geri tuşu önce Kasa\'ya döner, çıkış '
        'SnackBar\'ı GÖRÜNMEZ', (tester) async {
      final popCalls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          popCalls.add(call);
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
      });

      await _pump(tester);

      // Profil sekmesine geç.
      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      expect(find.byType(ProfileScreen), findsOneWidget);

      // Sistem geri tuşu: doğrudan çıkış akışına girmemeli, Kasa'ya dönmeli.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byType(ProfileScreen), findsNothing);
      expect(find.text('Çıkmak için tekrar basın'), findsNothing);
      expect(popCalls.where((c) => c.method == 'SystemNavigator.pop'), isEmpty);

      // Kasa'dayken tekrar geri tuşuna basınca mevcut çıkış akışı
      // (regresyon yok) hâlâ çalışıyor olmalı.
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text('Çıkmak için tekrar basın'), findsOneWidget);
    });
  });
}
