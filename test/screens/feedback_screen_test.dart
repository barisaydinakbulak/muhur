import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/screens/feedback_screen.dart';
import 'package:muhur/services/feedback_service.dart';
import 'package:muhur/theme/app_theme.dart';

Widget _wrap(Widget child, {ThemeData? theme}) {
  return MaterialApp(
    locale: const Locale('tr'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: theme ?? AppTheme.light,
    home: child,
  );
}

ElevatedButton _sendButton(WidgetTester tester) => tester
    .widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Gönder'));

void main() {
  group('FeedbackScreen', () {
    testWidgets(
      'kategori seçilmeden ve mesaj boşken Gönder pasif, ikisi de dolunca aktif',
      (tester) async {
        var submitCalled = false;
        await tester.pumpWidget(
          _wrap(
            FeedbackScreen(
              feedbackService: FeedbackService(
                currentUid: () => 'u1',
                submit: (data) async {
                  submitCalled = true;
                },
              ),
            ),
          ),
        );

        // Başlangıçta hiçbir kategori seçili değil (varsayılan "Diğer" YOK)
        // ve buton pasif.
        expect(_sendButton(tester).onPressed, isNull);

        // Yalnız mesaj yazmak yetmez, kategori zorunlu.
        await tester.enterText(find.byType(TextField).first, 'a');
        await tester.pump();
        expect(_sendButton(tester).onPressed, isNull);

        // Kategori de seçilince ikisi birden tamam, buton etkinleşir.
        await tester.tap(find.text('Öneri'));
        await tester.pump();
        expect(_sendButton(tester).onPressed, isNotNull);

        // Mesajı boşaltınca kategori seçili kalsa bile buton yeniden pasifleşir.
        await tester.enterText(find.byType(TextField).first, '');
        await tester.pump();
        expect(_sendButton(tester).onPressed, isNull);
        expect(submitCalled, isFalse);
      },
    );

    testWidgets(
      "'e-postamla iletişime geçilebilir' açıkken e-posta boşsa gönderilemez",
      (tester) async {
        var submitCalled = false;
        await tester.pumpWidget(
          _wrap(
            FeedbackScreen(
              feedbackService: FeedbackService(
                currentUid: () => 'u1',
                submit: (data) async {
                  submitCalled = true;
                },
              ),
            ),
          ),
        );

        await tester.tap(find.text('Hata'));
        await tester.enterText(find.byType(TextField).first, 'Fatura okunmadı');
        await tester.pump();
        await tester.tap(find.text('E-postamla iletişime geçilebilir'));
        await tester.pump();
        await tester.tap(find.text('Gönder'));
        await tester.pump();

        expect(find.text('E-posta adresi gerekli'), findsOneWidget);
        expect(submitCalled, isFalse);
      },
    );

    testWidgets(
      'kategori seçimi + geçerli form: doğru payload ile gönderilir, true ile kapanır',
      (tester) async {
        FeedbackCategory? sentCategory;
        String? sentMessage;
        bool? sentContactOk;
        String? sentEmail;

        await tester.pumpWidget(
          _wrap(
            Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      final result = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(
                          builder: (_) => FeedbackScreen(
                            feedbackService: FeedbackService(
                              currentUid: () => 'u1',
                              getPackageInfo: () async =>
                                  (version: '1.2.0', buildNumber: '7'),
                              submit: (data) async {
                                sentCategory = FeedbackCategory.values
                                    .firstWhere(
                                      (c) => c.key == data['category'],
                                    );
                                sentMessage = data['message'] as String?;
                                sentContactOk = data['contactOk'] as bool?;
                                sentEmail = data['email'] as String?;
                              },
                            ),
                          ),
                        ),
                      );
                      lastResult = result;
                    },
                    child: const Text('aç'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('aç'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Öneri'));
        await tester.pump();
        await tester.enterText(
          find.byType(TextField).first,
          'Kategori önerisi ekleyin',
        );
        await tester.pump();
        await tester.tap(find.text('E-postamla iletişime geçilebilir'));
        await tester.pump();
        await tester.enterText(
          find.byType(TextField).last,
          'kullanici@ornek.com',
        );
        await tester.pump();
        await tester.tap(find.text('Gönder'));
        await tester.pumpAndSettle();

        expect(sentCategory, FeedbackCategory.suggestion);
        expect(sentMessage, 'Kategori önerisi ekleyin');
        expect(sentContactOk, isTrue);
        expect(sentEmail, 'kullanici@ornek.com');
        expect(lastResult, isTrue);
        expect(find.text('Geri Bildirim'), findsNothing); // ekran kapandı
      },
    );

    testWidgets('gönderim hata verirse ekranda kalır, hata mesajı gösterir', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          FeedbackScreen(
            feedbackService: FeedbackService(
              currentUid: () => 'u1',
              getPackageInfo: () async => (version: '1.0.0', buildNumber: '1'),
              submit: (data) async {
                throw Exception('ağ hatası');
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('Diğer'));
      await tester.enterText(find.byType(TextField).first, 'Bir sorun var');
      await tester.pump();
      await tester.tap(find.text('Gönder'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Gönderilemedi'), findsOneWidget);
      expect(find.text('Geri Bildirim'), findsOneWidget); // ekran hâlâ açık
    });

    testWidgets(
      'initialCategory ve initialMessage ile ön dolu açılır (AI "sonuç hatalı mıydı" bağlamı)',
      (tester) async {
        await tester.pumpWidget(
          _wrap(
            FeedbackScreen(
              initialCategory: FeedbackCategory.bug,
              initialMessage: 'Model: claude-haiku',
              feedbackService: FeedbackService(
                currentUid: () => 'u1',
                submit: (data) async {},
              ),
            ),
          ),
        );

        expect(find.text('Model: claude-haiku'), findsOneWidget);
        // Bağlamdan gelen "Hata" ön seçili olduğu için mesaj da dolu
        // geldiğinden buton doğrudan aktif olmalı.
        expect(_sendButton(tester).onPressed, isNotNull);
      },
    );

    testWidgets('karanlık temada render edilir, hata fırlatmaz', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          FeedbackScreen(
            feedbackService: FeedbackService(
              currentUid: () => 'u1',
              submit: (data) async {},
            ),
          ),
          theme: AppTheme.dark,
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('Geri Bildirim'), findsOneWidget);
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
            child: _wrap(
              FeedbackScreen(
                feedbackService: FeedbackService(
                  currentUid: () => 'u1',
                  submit: (data) async {},
                ),
              ),
              theme: AppTheme.dark,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(tester.takeException(), isNull);
      },
    );
  });
}

bool? lastResult;
