import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/data/product_repository.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/add_product_screen.dart';
import 'package:muhur/theme/app_theme.dart';

class _FakeRepository implements ProductRepository {
  final List<Product> added = [];

  @override
  Stream<List<Product>> watchProducts() => Stream.value(const []);

  @override
  Future<void> addProduct(Product product) async {
    added.add(product);
  }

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

Future<void> _pump(WidgetTester tester, ProductRepository repository) async {
  tester.view.physicalSize = const Size(400, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.light,
      home: AddProductScreen(repository: repository),
    ),
  );
  await tester.pump();
}

Future<void> _fillRequiredFields(
  WidgetTester tester, {
  required String name,
}) async {
  await tester.enterText(find.byType(TextFormField).at(0), name);
  await tester.enterText(find.byType(TextFormField).at(1), 'Mağaza');
  await tester.enterText(find.byType(TextFormField).at(2), '1000');
  await tester.pump();
}

Future<void> _save(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Kasaya ekle'));
  await tester.tap(find.text('Kasaya ekle'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Ürün adı "kombi" içerince öneri kartı belirir ama VARSAYILAN SEÇİLİ '
    'DEĞİL — seçmeden kaydedilirse hatırlatıcı EKLENMEZ',
    (tester) async {
      final repository = _FakeRepository();
      await _pump(tester, repository);

      await _fillRequiredFields(tester, name: 'Vaillant Kombi');

      expect(find.text('Bakım hatırlatıcısı kuralım mı?'), findsOneWidget);
      expect(
        find.byKey(const Key('maintenanceSuggestionChip_boiler')),
        findsOneWidget,
      );

      await _save(tester);

      expect(repository.added, hasLength(1));
      expect(repository.added.single.maintenanceReminders, isEmpty);
    },
  );

  testWidgets(
    'Öneri çipi seçilip kaydedilince ürün adlandırılmış hatırlatıcıyla '
    'kaydedilir (ad kayıt dilinde, sabit tpl_* id)',
    (tester) async {
      final repository = _FakeRepository();
      await _pump(tester, repository);

      await _fillRequiredFields(tester, name: 'Vaillant Kombi');
      final chip = find.byKey(const Key('maintenanceSuggestionChip_boiler'));
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await tester.pump();

      await _save(tester);

      expect(repository.added, hasLength(1));
      final reminders = repository.added.single.maintenanceReminders;
      expect(reminders, hasLength(1));
      expect(reminders.single.id, 'tpl_boiler');
      expect(reminders.single.name, 'Kombi bakımı');
      expect(reminders.single.intervalMonths, 12);
      expect(reminders.single.lastDoneAt, isNull);
    },
  );

  testWidgets('Otomotiv kategorisi seçilince araç muayenesi (24 ay) önerilir — '
      'seçilirse ürünle kaydedilir', (tester) async {
    final repository = _FakeRepository();
    await _pump(tester, repository);

    await _fillRequiredFields(tester, name: 'Fiat Egea');
    await tester.ensureVisible(find.text('Otomotiv'));
    await tester.tap(find.text('Otomotiv'));
    await tester.pump();

    final chip = find.byKey(
      const Key('maintenanceSuggestionChip_car_inspection'),
    );
    expect(chip, findsOneWidget);
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pump();

    await _save(tester);

    expect(repository.added, hasLength(1));
    final reminders = repository.added.single.maintenanceReminders;
    expect(reminders, hasLength(1));
    expect(reminders.single.id, 'tpl_car_inspection');
    expect(reminders.single.name, 'Araç muayenesi');
    expect(reminders.single.intervalMonths, 24);
  });

  testWidgets(
    'Ad değişip öneri artık eşleşmeyince kart kaybolur ve önceki SEÇİM DE '
    'düşer — gizlenen öneri sessizce kaydedilmez',
    (tester) async {
      final repository = _FakeRepository();
      await _pump(tester, repository);

      await _fillRequiredFields(tester, name: 'Vaillant Kombi');
      final chip = find.byKey(const Key('maintenanceSuggestionChip_boiler'));
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await tester.pump();

      // Kullanıcı adı tamamen değiştirdi — kombi önerisi artık geçersiz.
      await tester.enterText(find.byType(TextFormField).at(0), 'Televizyon');
      await tester.pump();

      expect(find.text('Bakım hatırlatıcısı kuralım mı?'), findsNothing);

      await _save(tester);

      expect(repository.added, hasLength(1));
      expect(repository.added.single.maintenanceReminders, isEmpty);
    },
  );

  testWidgets('Eşleşme olmayan üründe öneri kartı hiç görünmez', (
    tester,
  ) async {
    final repository = _FakeRepository();
    await _pump(tester, repository);

    await _fillRequiredFields(tester, name: 'MacBook Air M3');

    expect(find.text('Bakım hatırlatıcısı kuralım mı?'), findsNothing);
  });

  testWidgets('Şablon çipi seçilince aralık seçici (ChoiceChip) görünür, çip '
      'kaldırılınca kaybolur', (tester) async {
    final repository = _FakeRepository();
    await _pump(tester, repository);

    await _fillRequiredFields(tester, name: 'Vaillant Kombi');
    final chip = find.byKey(const Key('maintenanceSuggestionChip_boiler'));
    await tester.ensureVisible(chip);

    expect(
      find.byKey(const Key('maintenanceSuggestionIntervalChoice_boiler_6')),
      findsNothing,
    );

    await tester.tap(chip);
    await tester.pump();

    expect(
      find.byKey(const Key('maintenanceSuggestionIntervalChoice_boiler_6')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('maintenanceSuggestionIntervalChoice_boiler_12')),
      findsOneWidget,
    );

    await tester.tap(chip);
    await tester.pump();

    expect(
      find.byKey(const Key('maintenanceSuggestionIntervalChoice_boiler_6')),
      findsNothing,
    );
  });

  testWidgets(
    'Aralık seçici dokunulmazsa şablonun varsayılan ayı korunur (12)',
    (tester) async {
      final repository = _FakeRepository();
      await _pump(tester, repository);

      await _fillRequiredFields(tester, name: 'Vaillant Kombi');
      final chip = find.byKey(const Key('maintenanceSuggestionChip_boiler'));
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await tester.pump();

      await _save(tester);

      expect(repository.added, hasLength(1));
      final reminders = repository.added.single.maintenanceReminders;
      expect(reminders.single.intervalMonths, 12);
    },
  );

  testWidgets(
    'Aralık seçicide 6 ay seçilince kaydedilen hatırlatıcı 12 yerine 6 '
    'ay ile kaydedilir',
    (tester) async {
      final repository = _FakeRepository();
      await _pump(tester, repository);

      await _fillRequiredFields(tester, name: 'Vaillant Kombi');
      final chip = find.byKey(const Key('maintenanceSuggestionChip_boiler'));
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await tester.pump();

      final sixMonthChoice = find.byKey(
        const Key('maintenanceSuggestionIntervalChoice_boiler_6'),
      );
      await tester.ensureVisible(sixMonthChoice);
      await tester.tap(sixMonthChoice);
      await tester.pump();

      await _save(tester);

      expect(repository.added, hasLength(1));
      final reminders = repository.added.single.maintenanceReminders;
      expect(reminders, hasLength(1));
      expect(reminders.single.id, 'tpl_boiler');
      expect(reminders.single.intervalMonths, 6);
    },
  );

  testWidgets('Araç muayenesi önerisinde seçenekler 12/24 — 12 seçilince o ay '
      'kaydedilir (varsayılan 24 değil)', (tester) async {
    final repository = _FakeRepository();
    await _pump(tester, repository);

    await _fillRequiredFields(tester, name: 'Fiat Egea');
    await tester.ensureVisible(find.text('Otomotiv'));
    await tester.tap(find.text('Otomotiv'));
    await tester.pump();

    final chip = find.byKey(
      const Key('maintenanceSuggestionChip_car_inspection'),
    );
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pump();

    final twelveMonthChoice = find.byKey(
      const Key('maintenanceSuggestionIntervalChoice_car_inspection_12'),
    );
    await tester.ensureVisible(twelveMonthChoice);
    await tester.tap(twelveMonthChoice);
    await tester.pump();

    await _save(tester);

    final reminders = repository.added.single.maintenanceReminders;
    expect(reminders.single.id, 'tpl_car_inspection');
    expect(reminders.single.intervalMonths, 12);
  });

  testWidgets('Aralık seçici açıkken koyu tema + 1.3x textScaler + dar ekranda '
      'taşma olmadan render edilir', (tester) async {
    tester.view.physicalSize = const Size(360, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repository = _FakeRepository();
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 1400),
          textScaler: TextScaler.linear(1.3),
        ),
        child: MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.dark,
          home: AddProductScreen(repository: repository),
        ),
      ),
    );
    await tester.pump();

    await _fillRequiredFields(tester, name: 'Su Arıtma Cihazı 5 Aşamalı');
    final chip = find.byKey(
      const Key('maintenanceSuggestionChip_water_filter'),
    );
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    // 3/6/12 ay seçenekleri (en geniş şablon) taşmadan görünmeli.
    expect(
      find.byKey(
        const Key('maintenanceSuggestionIntervalChoice_water_filter_3'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
