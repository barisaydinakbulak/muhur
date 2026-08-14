import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/main.dart';
import 'package:muhur/screens/home_screen.dart';
import 'package:muhur/theme/app_theme.dart';

void main() {
  testWidgets('Kasa ekranı örnek ürünleri ve gezinmeyi gösterir', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MuhurApp());
    await tester.pump();

    expect(find.text('Mühür'), findsOneWidget);
    expect(find.textContaining('TÜM ÜRÜNLER ·'), findsOneWidget);
    expect(find.text('Kasa'), findsOneWidget);
    expect(find.text('Profil'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.add).first);
    await tester.pump();
    expect(find.text('yakında'), findsOneWidget);
  });

  testWidgets('Profil sekmesine geçilebiliyor', (WidgetTester tester) async {
    await tester.pumpWidget(const MuhurApp());

    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();

    expect(find.text('Profil ayarları yakında burada olacak.'), findsOneWidget);
  });

  testWidgets('Koyu temada taşma olmadan render edilir', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.dark, home: const HomeScreen()),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Mühür'), findsOneWidget);
  });

  testWidgets('Büyük textScaler ile taşma olmadan render edilir', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
        child: const MuhurApp(),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Mühür'), findsOneWidget);

    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
