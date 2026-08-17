import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/data/product_repository.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/edit_product_screen.dart';
import 'package:muhur/theme/app_theme.dart';

class _FakeRepository implements ProductRepository {
  final List<Product> updated = [];
  Object? errorToThrow;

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
  Future<void> updateMaintenance(
    String id, {
    required int? maintenanceIntervalMonths,
    required DateTime? lastMaintenanceAt,
  }) async {}

  @override
  Future<void> updateProduct(Product product) async {
    if (errorToThrow != null) throw errorToThrow!;
    updated.add(product);
  }
}

Product _product({
  String? brand = 'Apple',
  String? model = 'A2941',
  String? serialNumber = 'SN123',
  int maintenanceIntervalMonths = 12,
}) {
  final createdAt = DateTime(2024, 1, 5);
  return Product(
    id: 'p1',
    name: 'iPhone 15',
    brand: brand,
    model: model,
    serialNumber: serialNumber,
    store: 'Apple Store',
    categoryId: 'electronics',
    purchaseDate: DateTime(2024, 1, 5),
    amountValue: 46999,
    amountCurrency: 'TRY',
    warrantyMonths: 12,
    warrantySource: WarrantySource.ai,
    receiptStoragePath: 'users/u1/receipts/r1.jpg',
    receiptMimeType: 'image/jpeg',
    notificationPrefs: const NotificationPrefs(notify60: false),
    maintenanceIntervalMonths: maintenanceIntervalMonths,
    lastMaintenanceAt: DateTime(2024, 6, 1),
    createdAt: createdAt,
    updatedAt: createdAt,
  );
}

Future<void> _pump(
  WidgetTester tester,
  ProductRepository repository, {
  Product? product,
}) async {
  // Varsayılan test yüzeyi (800x600) formun tamamını (kategori çipleri +
  // garanti süresi + marka/model/seri no) göstermeye yetmiyor — ListView'in
  // görünüm dışındaki çocukları Finder'lar için "offstage" sayılır ve
  // `find.text`/`find.byType(...).at(n)` onları bulamaz/indeksleyemez (bkz.
  // test/product_detail_screen_authorized_service_test.dart'taki aynı
  // gerekçeyle ayarlanmış boyut).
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
      home: EditProductScreen(
        product: product ?? _product(),
        repository: repository,
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('Alanlar mevcut ürün verisiyle önceden doldurulur', (
    tester,
  ) async {
    final repository = _FakeRepository();
    await _pump(tester, repository);

    expect(find.text('iPhone 15'), findsOneWidget);
    expect(find.text('Apple Store'), findsOneWidget);
    expect(find.text('46999,00'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('Apple'), findsOneWidget);
    expect(find.text('A2941'), findsOneWidget);
    expect(find.text('SN123'), findsOneWidget);
    expect(find.text('05.01.2024'), findsOneWidget);
    expect(find.text('TRY'), findsOneWidget);
  });

  testWidgets('Boş ad/mağaza ile Kaydet basılırsa hata gösterilir, yazılmaz', (
    tester,
  ) async {
    final repository = _FakeRepository();
    await _pump(tester, repository);

    await tester.enterText(find.byType(TextFormField).at(0), '');
    await tester.enterText(find.byType(TextFormField).at(1), '');

    await tester.tap(find.text('Kaydet'));
    await tester.pump();

    expect(find.text('Ürün adı gerekli'), findsOneWidget);
    expect(find.text('Mağaza gerekli'), findsOneWidget);
    expect(repository.updated, isEmpty);
  });

  testWidgets('Negatif/sıfır tutar reddedilir', (tester) async {
    final repository = _FakeRepository();
    await _pump(tester, repository);

    // Tutar alanı: index 2.
    await tester.enterText(find.byType(TextFormField).at(2), '0');
    await tester.tap(find.text('Kaydet'));
    await tester.pump();

    expect(find.text('Geçerli bir tutar girin'), findsOneWidget);
    expect(repository.updated, isEmpty);
  });

  testWidgets('0 ay garanti süresi reddedilir', (tester) async {
    final repository = _FakeRepository();
    await _pump(tester, repository);

    // Garanti süresi alanı: index 3 (ad, mağaza, tutar'dan sonra).
    await tester.enterText(find.byType(TextFormField).at(3), '0');
    await tester.tap(find.text('Kaydet'));
    await tester.pump();

    expect(
      find.text('Geçerli bir garanti süresi girin (1-600 ay)'),
      findsOneWidget,
    );
    expect(repository.updated, isEmpty);
  });

  testWidgets('Saçma (aşırı büyük) garanti süresi reddedilir', (tester) async {
    final repository = _FakeRepository();
    await _pump(tester, repository);

    await tester.enterText(find.byType(TextFormField).at(3), '2400');
    await tester.tap(find.text('Kaydet'));
    await tester.pump();

    expect(
      find.text('Geçerli bir garanti süresi girin (1-600 ay)'),
      findsOneWidget,
    );
    expect(repository.updated, isEmpty);
  });

  testWidgets(
    'Geçerli formda Kaydet, repository.updateProduct\'ı doğru Product ile '
    'çağırır; değişmeyen alanlar (id, belge, bildirim, bakım, createdAt) '
    'korunur',
    (tester) async {
      final repository = _FakeRepository();
      final original = _product();
      await _pump(tester, repository, product: original);

      await tester.enterText(find.byType(TextFormField).at(0), 'iPhone 15 Pro');
      await tester.enterText(find.byType(TextFormField).at(1), 'MediaMarkt');
      await tester.enterText(find.byType(TextFormField).at(2), '54999');
      await tester.enterText(find.byType(TextFormField).at(3), '24');

      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();

      expect(repository.updated, hasLength(1));
      final saved = repository.updated.single;
      expect(saved.id, 'p1');
      expect(saved.name, 'iPhone 15 Pro');
      expect(saved.store, 'MediaMarkt');
      expect(saved.amountValue, 54999);
      expect(saved.warrantyMonths, 24);
      expect(saved.warrantySource, WarrantySource.user);
      // Değişmeyen alanlar aynen taşınmalı.
      expect(saved.receiptStoragePath, original.receiptStoragePath);
      expect(saved.receiptMimeType, original.receiptMimeType);
      expect(saved.notificationPrefs, original.notificationPrefs);
      expect(
        saved.maintenanceIntervalMonths,
        original.maintenanceIntervalMonths,
      );
      expect(saved.lastMaintenanceAt, original.lastMaintenanceAt);
      expect(saved.createdAt, original.createdAt);
    },
  );

  testWidgets('Marka alanı boşaltılırsa kaydedilen üründe null olur', (
    tester,
  ) async {
    final repository = _FakeRepository();
    await _pump(tester, repository);

    // Marka alanı: ad, mağaza, tutar, garanti süresinden sonra index 4.
    await tester.enterText(find.byType(TextFormField).at(4), '');

    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    expect(repository.updated.single.brand, isNull);
  });

  testWidgets('Para birimi değiştirilip kaydedilirse yeni kod yazılır', (
    tester,
  ) async {
    final repository = _FakeRepository();
    await _pump(tester, repository);

    await tester.tap(find.text('TRY'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('USD').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    expect(repository.updated.single.amountCurrency, 'USD');
  });

  testWidgets('Kategori değiştirilip kaydedilirse yeni kategori yazılır', (
    tester,
  ) async {
    final repository = _FakeRepository();
    await _pump(tester, repository);

    await tester.tap(find.text('Mobilya'));
    await tester.pump();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    expect(repository.updated.single.categoryId, 'furniture');
  });

  testWidgets('Geri tuşuyla çıkılırsa repository.updateProduct çağrılmaz', (
    tester,
  ) async {
    final repository = _FakeRepository();
    // EditProductScreen bir ÖNCEKİ rotanın (Aç butonu) üzerine push edilir —
    // yalnız KENDİSİ ana rota olsaydı `Navigator.canPop()` false kalır ve
    // AppBar otomatik geri okunu HİÇ ÇİZMEZDİ (geri dönülecek bir rota yok).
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
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => EditProductScreen(
                      product: _product(),
                      repository: repository,
                    ),
                  ),
                ),
                child: const Text('Aç'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Aç'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Değişmeyecek isim',
    );

    // `tester.pageBack()`/`find.byTooltip('Back')` İngilizce tooltip metnine
    // güvenir — burada locale 'tr' olduğundan tooltip yerelleştirilmiş metin
    // taşır ("Geri"). `BackButtonIcon` platform/dilden bağımsız, AppBar'ın
    // otomatik geri okunun İÇİNDEKİ ikon widget'ıdır — güvenilir hedef.
    await tester.tap(find.byType(BackButtonIcon));
    await tester.pumpAndSettle();

    expect(find.byType(EditProductScreen), findsNothing);

    expect(repository.updated, isEmpty);
  });

  testWidgets('Repository hata atarsa form açık kalır, hata gösterilir', (
    tester,
  ) async {
    final repository = _FakeRepository()..errorToThrow = Exception('ağ hatası');
    await _pump(tester, repository);

    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Kaydedilemedi'), findsOneWidget);
    expect(find.byType(EditProductScreen), findsOneWidget);
  });

  testWidgets(
    '360dp genişlikte, 1.3x textScaler, koyu temada, uzun marka/tutar ile '
    'taşma olmadan render edilir',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final longProduct =
          _product(
            brand:
                'Çok Uzun Bir Marka Adı Anonim Şirketi Uluslararası Ticaret Limited',
          ).copyWith(
            name: 'Aşırı Uzun Ürün Adı Burada Devam Ediyor Ve Bitmek Bilmiyor',
            amountValue: 1234567.89,
          );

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
            home: EditProductScreen(
              product: longProduct,
              repository: _FakeRepository(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(find.text('Ürün Düzenle'), findsOneWidget);
    },
  );
}
