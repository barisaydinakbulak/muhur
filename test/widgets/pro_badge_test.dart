import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/theme/app_theme.dart';
import 'package:muhur/widgets/pro_badge.dart';

/// Ortak "PRO" rozeti — profil ve ana ekranda Pro aktifken kullanılır (bkz.
/// `profile_screen.dart` `_ProfileHeader`, `home_screen.dart` `_TopBar`).
/// Görünürlük kararı ÇAĞIRANDA — bu widget kendi başına her zaman render
/// edilir, koşulu yok.
void main() {
  Future<void> pumpBadge(WidgetTester tester, {required ThemeData theme}) {
    return tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: theme,
        home: const Scaffold(body: Center(child: ProBadge())),
      ),
    );
  }

  testWidgets('aydınlık temada "PRO" metni ve ikon render edilir', (
    tester,
  ) async {
    await pumpBadge(tester, theme: AppTheme.light);

    expect(find.byKey(const Key('proBadge')), findsOneWidget);
    expect(find.text('PRO'), findsOneWidget);
    expect(find.byIcon(PhosphorIconsFill.crown), findsOneWidget);
  });

  testWidgets('karanlık temada da hata fırlatmadan render edilir', (
    tester,
  ) async {
    await pumpBadge(tester, theme: AppTheme.dark);

    expect(tester.takeException(), isNull);
    expect(find.text('PRO'), findsOneWidget);
  });

  testWidgets('2x textScaler ile hata fırlatmadan render edilir', (
    tester,
  ) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
        child: MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: const Scaffold(body: Center(child: ProBadge())),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('PRO'), findsOneWidget);
  });
}
