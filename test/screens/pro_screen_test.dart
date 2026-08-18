import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/screens/pro_screen.dart';
import 'package:muhur/theme/app_theme.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';

void main() {
  testWidgets('aydınlık temada tüm içerik render edilir', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: const ProScreen(uid: 'u1'),
      ),
    );
    await tester.pump();

    expect(find.text('Mühür Pro'), findsOneWidget);
    expect(
      find.text('Kasanın sınırını kaldır, her şeyini güvenceye al'),
      findsOneWidget,
    );
    expect(find.text('Sınırsız ürün (ücretsizde 15)'), findsOneWidget);
    expect(find.text('Aile paylaşımı — yakında'), findsOneWidget);
    expect(find.text('Filigransız satış kartı — yakında'), findsOneWidget);
    expect(find.text('Yedekleme & dışa aktarma — yakında'), findsOneWidget);
    expect(find.text('Aylık'), findsOneWidget);
    expect(find.text('₺39,99'), findsOneWidget);
    expect(find.text('Yıllık'), findsOneWidget);
    expect(find.text('₺299'), findsOneWidget);
    expect(find.text('%38 avantaj'), findsOneWidget);
    expect(find.text('₺24,9/ay'), findsOneWidget);
    expect(find.text("Pro'ya geç"), findsOneWidget);
    expect(
      find.text('İstediğin an iptal · Google Play üzerinden'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.close), findsOneWidget);
  });

  testWidgets('karanlık temada da render edilir, hata fırlatmaz', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.dark,
        home: const ProScreen(uid: 'u1'),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Mühür Pro'), findsOneWidget);
  });

  testWidgets(
    "'Pro'ya geç' dokununca SnackBar gösterir ve niyet kaydı çağrılır",
    (tester) async {
      String? recordedUid;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: ProScreen(
            uid: 'u1',
            recordInterest: (uid) async {
              recordedUid = uid;
            },
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text("Pro'ya geç"));
      await tester.pump();

      expect(
        find.text('Çok yakında — Pro satışa açıldığında haber vereceğiz'),
        findsOneWidget,
      );
      expect(recordedUid, 'u1');
    },
  );

  testWidgets('uid yokken de "Pro\'ya geç" çalışır, kayıt çağrılmaz', (
    tester,
  ) async {
    var recordCalled = false;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: ProScreen(
          recordInterest: (uid) async {
            recordCalled = true;
          },
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text("Pro'ya geç"));
    await tester.pump();

    expect(
      find.text('Çok yakında — Pro satışa açıldığında haber vereceğiz'),
      findsOneWidget,
    );
    expect(recordCalled, isFalse);
  });

  testWidgets('aylık kart seçilebilir, hata fırlatmaz', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: const ProScreen(uid: 'u1'),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Aylık'));
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'trigger "limit" iken "Şimdilik devam et" görünür, dokununca true ile kapanır',
    (tester) async {
      bool? popped;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    popped = await showProScreen(
                      context,
                      uid: 'u1',
                      trigger: 'limit',
                    );
                  },
                  child: const Text('Aç'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Aç'));
      await tester.pumpAndSettle();

      expect(find.text('Şimdilik devam et'), findsOneWidget);

      await tester.tap(find.byKey(const Key('proContinueForNow')));
      await tester.pumpAndSettle();

      expect(find.text('Mühür Pro'), findsNothing);
      expect(popped, isTrue);
    },
  );

  testWidgets('trigger "hero" iken "Şimdilik devam et" görünmez', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: const ProScreen(uid: 'u1', trigger: 'hero'),
      ),
    );
    await tester.pump();

    expect(find.text('Şimdilik devam et'), findsNothing);
  });

  testWidgets('trigger "profile" iken "Şimdilik devam et" görünmez', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: const ProScreen(uid: 'u1', trigger: 'profile'),
      ),
    );
    await tester.pump();

    expect(find.text('Şimdilik devam et'), findsNothing);
  });

  // Regresyon: denetci bulgusu — dışa aktarma ve harcama raporu Pro
  // duvarları "Şimdilik devam et" butonu olmadan açılıyordu; satın alma
  // yolu (RevenueCat) bağlı olmadığından bu iki özellik fiilen HİÇBİR
  // kullanıcı tarafından açılamıyordu. `export`/`report`/`batch_limit`
  // tetikleyicilerinin de `limit` ile aynı GEÇİCİ kaçışa sahip olması
  // gerekir (bkz. `_kBypassableTriggers`, pro_screen.dart).
  for (final trigger in ['export', 'report', 'batch_limit']) {
    testWidgets(
      'trigger "$trigger" iken "Şimdilik devam et" görünür, dokununca true '
      'ile kapanır',
      (tester) async {
        bool? popped;
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.light,
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      popped = await showProScreen(
                        context,
                        uid: 'u1',
                        trigger: trigger,
                      );
                    },
                    child: const Text('Aç'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Aç'));
        await tester.pumpAndSettle();

        expect(find.text('Şimdilik devam et'), findsOneWidget);

        await tester.tap(find.byKey(const Key('proContinueForNow')));
        await tester.pumpAndSettle();

        expect(find.text('Mühür Pro'), findsNothing);
        expect(popped, isTrue);
      },
    );
  }

  testWidgets('kapat butonu (X) false ile döner, "devam et" ile karışmaz', (
    tester,
  ) async {
    bool? popped;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  popped = await showProScreen(
                    context,
                    uid: 'u1',
                    trigger: 'limit',
                  );
                },
                child: const Text('Aç'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Aç'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    expect(popped, isFalse);
  });

  testWidgets('kapat butonu ekranı geri kapatır', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showProScreen(context, uid: 'u1'),
                child: const Text('Aç'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Aç'));
    await tester.pumpAndSettle();
    expect(find.text('Mühür Pro'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.text('Mühür Pro'), findsNothing);
  });

  testWidgets(
    '360dp genişlikte, 1.3x textScaler ile taşma olmadan render edilir',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 800),
            textScaler: TextScaler.linear(1.3),
          ),
          child: MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.dark,
            home: const ProScreen(uid: 'u1'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(find.text('Mühür Pro'), findsOneWidget);
    },
  );

  testWidgets('trigger "limit", 360dp genişlikte, 1.3x textScaler, koyu temada '
      '"Şimdilik devam et" dahil taşma olmadan render edilir', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 800),
          textScaler: TextScaler.linear(1.3),
        ),
        child: MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.dark,
          home: const ProScreen(uid: 'u1', trigger: 'limit'),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(tester.takeException(), isNull);
    expect(find.text('Şimdilik devam et'), findsOneWidget);
  });
}
