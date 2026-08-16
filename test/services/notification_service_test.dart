import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/services/notification_service.dart';

/// Test yardımcısı: butona basınca [action]'ı context ile çağırır. Böylece
/// [NotificationService] metotlarının gösterdiği [showDialog] gerçek bir
/// [BuildContext] altında çalışır — gerçek Firebase'e hiç dokunmadan.
class _Trigger extends StatelessWidget {
  final Future<void> Function(BuildContext context) action;

  const _Trigger({required this.action});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () => action(context),
            child: const Text('tetikle'),
          ),
        ),
      ),
    );
  }
}

void main() {
  group('NotificationService.maybeRequestPermission', () {
    testWidgets('daha önce sorulmadıysa gerekçeli dialog gösterir', (
      tester,
    ) async {
      var asked = false;
      var requestCalled = false;
      final service = NotificationService(
        hasAskedBefore: () async => asked,
        markAsked: () async => asked = true,
        requestPermission: () async {
          requestCalled = true;
          return AuthorizationStatus.authorized;
        },
        getToken: () async => 'token123',
        registerToken: (uid, token) async {},
      );

      await tester.pumpWidget(
        _Trigger(
          action: (context) =>
              service.maybeRequestPermission(context, uid: 'u1'),
        ),
      );
      await tester.tap(find.text('tetikle'));
      await tester.pump();

      expect(find.text('Garantin bitmeden haber verelim mi?'), findsOneWidget);
      expect(requestCalled, isFalse); // Henüz kabul edilmedi.
    });

    testWidgets('"İzin ver" seçilince izin istenir, token kaydedilir', (
      tester,
    ) async {
      var asked = false;
      var requestCalled = false;
      String? registeredUid;
      String? registeredToken;
      final service = NotificationService(
        hasAskedBefore: () async => asked,
        markAsked: () async => asked = true,
        requestPermission: () async {
          requestCalled = true;
          return AuthorizationStatus.authorized;
        },
        getToken: () async => 'token123',
        registerToken: (uid, token) async {
          registeredUid = uid;
          registeredToken = token;
        },
        onTokenRefresh: () => const Stream<String>.empty(),
      );

      await tester.pumpWidget(
        _Trigger(
          action: (context) =>
              service.maybeRequestPermission(context, uid: 'u1'),
        ),
      );
      await tester.tap(find.text('tetikle'));
      await tester.pump();
      await tester.tap(find.text('İzin ver'));
      await tester.pumpAndSettle();

      expect(requestCalled, isTrue);
      expect(registeredUid, 'u1');
      expect(registeredToken, 'token123');
      expect(asked, isTrue);
    });

    testWidgets('"Şimdi değil" seçilince izin istenmez ama bir daha sorulmaz', (
      tester,
    ) async {
      var asked = false;
      var requestCalled = false;
      final service = NotificationService(
        hasAskedBefore: () async => asked,
        markAsked: () async => asked = true,
        requestPermission: () async {
          requestCalled = true;
          return AuthorizationStatus.authorized;
        },
        getToken: () async => 'token123',
        registerToken: (uid, token) async {},
      );

      await tester.pumpWidget(
        _Trigger(
          action: (context) =>
              service.maybeRequestPermission(context, uid: 'u1'),
        ),
      );
      await tester.tap(find.text('tetikle'));
      await tester.pump();
      await tester.tap(find.text('Şimdi değil'));
      await tester.pumpAndSettle();

      expect(requestCalled, isFalse);
      expect(asked, isTrue);
    });

    testWidgets('daha önce sorulduysa dialog hiç gösterilmez', (tester) async {
      var requestCalled = false;
      final service = NotificationService(
        hasAskedBefore: () async => true,
        markAsked: () async {},
        requestPermission: () async {
          requestCalled = true;
          return AuthorizationStatus.authorized;
        },
        getToken: () async => 'token123',
        registerToken: (uid, token) async {},
      );

      await tester.pumpWidget(
        _Trigger(
          action: (context) =>
              service.maybeRequestPermission(context, uid: 'u1'),
        ),
      );
      await tester.tap(find.text('tetikle'));
      await tester.pumpAndSettle();

      expect(find.text('Garantin bitmeden haber verelim mi?'), findsNothing);
      expect(requestCalled, isFalse);
    });
  });

  group('NotificationService.requestPermissionAndRegister', () {
    testWidgets('izin reddedilirse token istenmez/kaydedilmez', (tester) async {
      var getTokenCalled = false;
      final service = NotificationService(
        requestPermission: () async => AuthorizationStatus.denied,
        getToken: () async {
          getTokenCalled = true;
          return 'token123';
        },
        registerToken: (uid, token) async {},
      );

      await service.requestPermissionAndRegister(uid: 'u1');

      expect(getTokenCalled, isFalse);
    });
  });

  group('NotificationService.onProductSaved', () {
    testWidgets('yalnız ilk üründe izin akışını tetikler', (tester) async {
      var firstProductSaved = false;
      var asked = false;
      var promptCount = 0;
      final service = NotificationService(
        hasSavedFirstProduct: () async => firstProductSaved,
        markFirstProductSaved: () async => firstProductSaved = true,
        hasAskedBefore: () async => asked,
        markAsked: () async {
          asked = true;
          promptCount++;
        },
        requestPermission: () async => AuthorizationStatus.authorized,
        getToken: () async => 'token123',
        registerToken: (uid, token) async {},
      );

      await tester.pumpWidget(
        _Trigger(
          action: (context) => service.onProductSaved(context, uid: 'u1'),
        ),
      );

      // İlk kayıt: dialog gösterilir.
      await tester.tap(find.text('tetikle'));
      await tester.pump();
      expect(find.text('Garantin bitmeden haber verelim mi?'), findsOneWidget);
      await tester.tap(find.text('Şimdi değil'));
      await tester.pumpAndSettle();
      expect(promptCount, 1);

      // İkinci ürün kaydı: bir daha tetiklenmez (first-product bayrağı zaten set).
      await tester.tap(find.text('tetikle'));
      await tester.pumpAndSettle();
      expect(find.text('Garantin bitmeden haber verelim mi?'), findsNothing);
      expect(promptCount, 1);
    });
  });
}
