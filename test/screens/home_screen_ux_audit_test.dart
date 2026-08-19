import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/data/product_repository.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/home_screen.dart';
import 'package:muhur/services/auth_service.dart';
import 'package:muhur/theme/app_theme.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';

import '../support/fake_auth_service.dart';

/// 19-20 Ağustos gecesi yapılan telefon üzerinde kullanılabilirlik denetiminin
/// Kasa ekranıyla ilgili bulgularının regresyon testleri:
/// 1) boş kasa illüstrasyonu (pubspec asset listesinde yoktu, hiç çizilmiyordu)
/// 2) arama açıkken FAB arama kutusunun üstünde kalıyordu
/// 3) misafir avatarı "?" ile yardım düğmesi sanılıyordu
/// 4) arama açıkken üst blok ekranın yarısını kaplıyordu
/// 5) kahraman karttaki "1/2" çipi etiketsizdi
/// 6) kategori çip satırının başlığı yoktu / kaydırma ipucu yoktu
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

Product _product({
  required String id,
  required String name,
  int warrantyMonths = 24,
}) {
  final now = DateTime.now();
  return Product(
    id: id,
    name: name,
    store: 'Test Mağaza',
    categoryId: 'electronics',
    purchaseDate: DateTime(now.year, now.month, now.day),
    amountValue: 18499,
    warrantyMonths: warrantyMonths,
    createdAt: now,
    updatedAt: now,
  );
}

Future<void> _pump(
  WidgetTester tester, {
  List<Product> products = const [],
  AuthUserInfo? user,
  Brightness brightness = Brightness.light,
  double textScale = 1.0,
  Size size = const Size(400, 1800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: HomeScreen(
        repository: _FakeRepository(products),
        authService: fakeAuthService(user: user),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openSearch(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('vaultSearchToggle')));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {});

  group('Boş kasa illüstrasyonu (bulgu 1)', () {
    testWidgets('SVG paketten yüklenir ve hata fırlatmaz', (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await _pump(tester);

      final illustration = find.byKey(const Key('emptyVaultIllustration'));
      expect(illustration, findsOneWidget);
      expect(tester.widget<SvgPicture>(illustration), isA<SvgPicture>());
      // Asset pubspec.yaml'ın `assets:` listesinde olmasaydı yükleme burada
      // hata olarak düşerdi (uygulamada bomboş beyaz kart görünüyordu).
      expect(tester.takeException(), isNull);
    });

    testWidgets('SVG test paketinde gerçekten var (pubspec assets kaydı)', (
      tester,
    ) async {
      // Doğrudan asset paketinden okur: dosya `pubspec.yaml`'ın `assets:`
      // listesinde değilse burası patlar — bulgunun kök nedeni tam olarak
      // buydu (dosya diskte vardı, pakette yoktu).
      final data = await rootBundle.load('assets/brand/empty_vault.svg');
      expect(data.lengthInBytes, greaterThan(0));

      // Kontrol: paket gerçekten yalnız kayıtlı dosyaları veriyor mu — bu
      // beklenti kırmızıysa yukarıdaki test hiçbir şeyi doğrulamıyor demektir.
      Object? missingAssetError;
      try {
        await rootBundle.load('assets/brand/bulunmayan_dosya.svg');
      } catch (error) {
        missingAssetError = error;
      }
      expect(missingAssetError, isNotNull);
    });

    testWidgets('koyu temada da çizilir', (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await _pump(tester, brightness: Brightness.dark);

      expect(find.byKey(const Key('emptyVaultIllustration')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Arama modunda FAB (bulgu 2)', () {
    testWidgets('panel açılınca FAB gizlenir, kapanınca geri gelir', (
      tester,
    ) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await _pump(
        tester,
        products: [_product(id: 'p1', name: 'Buzdolabı')],
      );

      expect(find.byKey(const Key('vaultAddFab')), findsOneWidget);

      await _openSearch(tester);
      expect(find.byKey(const Key('vaultAddFab')), findsNothing);

      await _openSearch(tester); // aynı düğme kapatır
      expect(find.byKey(const Key('vaultAddFab')), findsOneWidget);
    });

    testWidgets('Profil sekmesine gidip dönünce FAB geri gelir', (
      tester,
    ) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await _pump(
        tester,
        products: [_product(id: 'p1', name: 'Buzdolabı')],
      );
      await _openSearch(tester);
      expect(find.byKey(const Key('vaultAddFab')), findsNothing);

      await tester.tap(find.text('Profil').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kasa').last);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('vaultAddFab')), findsOneWidget);
    });
  });

  group('Misafir avatarı (bulgu 3)', () {
    testWidgets('oturumsuzken "?" değil kişi silueti gösterir', (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await _pump(tester);

      final avatar = find.byKey(const Key('topBarAvatar'));
      expect(avatar, findsOneWidget);
      expect(
        find.descendant(
          of: avatar,
          matching: find.byKey(const Key('topBarAvatarGuestIcon')),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: avatar, matching: find.text('?')),
        findsNothing,
      );
    });

    testWidgets('adı olan kullanıcıda baş harf gösterilir', (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await _pump(
        tester,
        user: const AuthUserInfo(
          uid: 'u1',
          isAnonymous: false,
          displayName: 'Barış',
          email: 'b@example.com',
        ),
      );

      final avatar = find.byKey(const Key('topBarAvatar'));
      expect(
        find.descendant(of: avatar, matching: find.text('B')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('topBarAvatarGuestIcon')), findsNothing);
    });
  });

  group('Arama modunda üst blok (bulgu 4)', () {
    testWidgets('kahraman kart, misafir şeridi ve güven kartı gizlenir', (
      tester,
    ) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await _pump(
        tester,
        products: [_product(id: 'p1', name: 'Buzdolabı')],
      );

      expect(find.text('Kasandaki değer'), findsOneWidget);
      expect(
        find.text('Misafir moddasın — kasan yalnız bu cihazda'),
        findsOneWidget,
      );
      expect(find.text('Tüm garantilerin güvende'), findsOneWidget);

      await _openSearch(tester);
      expect(find.text('Kasandaki değer'), findsNothing);
      expect(
        find.text('Misafir moddasın — kasan yalnız bu cihazda'),
        findsNothing,
      );
      expect(find.text('Tüm garantilerin güvende'), findsNothing);
      // Liste ve arama kutusu yerinde kalır.
      expect(find.byKey(const Key('vaultSearchField')), findsOneWidget);
      expect(find.text('Buzdolabı'), findsOneWidget);

      await _openSearch(tester);
      expect(find.text('Kasandaki değer'), findsOneWidget);
    });
  });

  group('Kahraman kart limit çipi (bulgu 5)', () {
    testWidgets('çip "1/2 ürün" olarak etiketlenir', (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await _pump(
        tester,
        products: [_product(id: 'p1', name: 'Buzdolabı')],
      );

      final chip = find.byKey(const Key('heroBadge'));
      expect(chip, findsOneWidget);
      expect(
        find.descendant(of: chip, matching: find.text('1/2 ürün')),
        findsOneWidget,
      );
      // Çıplak "1/2" bir daha görünmemeli.
      expect(find.text('1/2'), findsNothing);
    });

    testWidgets('büyük yazı ölçeğinde kart taşmaz', (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await _pump(
        tester,
        products: [
          _product(id: 'p1', name: 'Çok Uzun Bir Ürün Adı Buraya Yazıldı'),
        ],
        textScale: 2.0,
      );

      expect(tester.takeException(), isNull);
    });
  });

  group('Tema/yazı ölçeği dayanıklılığı', () {
    testWidgets('koyu tema + 1.8 yazı ölçeği, arama açıkken taşma yok', (
      tester,
    ) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await _pump(
        tester,
        products: [
          _product(id: 'p1', name: 'Çok Uzun Bir Beyaz Eşya Marka Adı'),
        ],
        brightness: Brightness.dark,
        textScale: 1.8,
      );
      await _openSearch(tester);

      expect(find.byKey(const Key('vaultSearchField')), findsOneWidget);
      expect(find.text('KATEGORİ'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Filtre çipleri (bulgu 6)', () {
    testWidgets('kategori satırının başlığı var, iki "Tümü" ayırt edilir', (
      tester,
    ) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await _pump(
        tester,
        products: [_product(id: 'p1', name: 'Buzdolabı')],
      );
      await _openSearch(tester);

      expect(find.text('KATEGORİ'), findsOneWidget);
      expect(find.text('GARANTİ DURUMU'), findsOneWidget);
      // Başlıklar iki ayrı "Tümü" çipini ayırır.
      expect(find.byKey(const Key('vaultCategoryFilter_all')), findsOneWidget);
      expect(find.byKey(const Key('vaultWarrantyFilter_all')), findsOneWidget);
    });

    testWidgets('taşan kategori satırında kaydırma ipucu çizilir', (
      tester,
    ) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await _pump(
        tester,
        products: [_product(id: 'p1', name: 'Buzdolabı')],
        size: const Size(360, 1800),
      );
      await _openSearch(tester);

      // Kategori satırı dar ekranda mutlaka taşar (11 kategori).
      expect(find.byKey(const Key('vaultFilterScrollHint')), findsWidgets);
    });

    testWidgets('geniş ekranda ipucu çizilmez', (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await _pump(
        tester,
        products: [_product(id: 'p1', name: 'Buzdolabı')],
        size: const Size(3000, 1800),
      );
      await _openSearch(tester);

      // Garanti durumu satırı 3000 px'e sığar; hiçbir satır taşmıyorsa ipucu
      // hiç çizilmez.
      expect(find.byKey(const Key('vaultFilterScrollHint')), findsNothing);
    });
  });
}
