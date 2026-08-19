import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/main.dart';
import 'package:muhur/services/locale_service.dart';

/// [MuhurApp]'in `MaterialApp.locale`'i [LocaleService.localeNotifier]'a
/// bağladığını uçtan uca doğrular: profildeki "Dil" kartı yalnız bu notifier'ı
/// güncellediği için, bağlantı koparsa seçim hiçbir yere yansımaz ve
/// ekran testleri bunu YAKALAYAMAZ (onlar locale'i kendileri sabitliyor).
void main() {
  setUp(() {
    LocaleService.localeNotifier.value = null;
  });

  tearDown(() {
    LocaleService.localeNotifier.value = null;
  });

  Widget probe() => Builder(
    builder: (context) =>
        Scaffold(body: Text(AppLocalizations.of(context).navProfile)),
  );

  testWidgets('seçili dil yokken cihaz diline düşülür (çözümleyici çalışır)', (
    tester,
  ) async {
    // Test ortamının cihaz dili `en` — resolveAppLocale listede `tr`
    // bulamayınca İngilizce'ye düşer.
    await tester.pumpWidget(MuhurApp(home: probe()));
    await tester.pump();

    expect(find.text('Profile'), findsOneWidget);
  });

  testWidgets('elle seçilen dil MaterialApp.locale\'e anında yansır', (
    tester,
  ) async {
    await tester.pumpWidget(MuhurApp(home: probe()));
    await tester.pump();

    LocaleService.localeNotifier.value = const Locale('tr');
    await tester.pump();

    expect(find.text('Profil'), findsOneWidget);

    LocaleService.localeNotifier.value = const Locale('en');
    await tester.pump();

    expect(find.text('Profile'), findsOneWidget);
  });

  testWidgets('"cihaz dili"ne dönülünce (null) çözümleyiciye geri düşülür', (
    tester,
  ) async {
    LocaleService.localeNotifier.value = const Locale('tr');
    await tester.pumpWidget(MuhurApp(home: probe()));
    await tester.pump();
    expect(find.text('Profil'), findsOneWidget);

    LocaleService.localeNotifier.value = null;
    await tester.pump();

    expect(find.text('Profile'), findsOneWidget);
  });

  testWidgets('testlerin sabitlediği locale kullanıcı seçiminden ÖNCE gelir', (
    tester,
  ) async {
    LocaleService.localeNotifier.value = const Locale('en');

    await tester.pumpWidget(
      MuhurApp(locale: const Locale('tr'), home: probe()),
    );
    await tester.pump();

    expect(find.text('Profil'), findsOneWidget);
  });
}
