import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:muhur/core/feature_flags.dart';
import 'package:muhur/data/product_repository.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/profile_screen.dart';
import 'package:muhur/services/auth_service.dart';
import 'package:muhur/services/ingest_alias_service.dart';
import 'package:muhur/services/locale_service.dart';
import 'package:muhur/services/theme_service.dart';
import 'package:muhur/theme/app_theme.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';

/// getIngestAlias'a hiç gerçek ağ çağrısı yapmadan sabit bir alias döner —
/// gerçek [CloudFunctionsIngestAliasService] Firebase gerektirir, testte YOK.
class _FakeIngestAliasService implements IngestAliasService {
  final bool active;
  int callCount = 0;

  _FakeIngestAliasService({this.active = false});

  @override
  Future<IngestAliasResult> getAlias() async {
    callCount++;
    return IngestAliasResult(
      alias: 'kasa-abc123XYZ9@beklemede.muhur.example',
      active: active,
    );
  }
}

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

class _CredentialFake extends AuthCredential {
  const _CredentialFake()
    : super(providerId: 'google.com', signInMethod: 'google.com');
}

Product _product(String id) => Product(
  id: id,
  name: 'Ürün $id',
  store: 'Mağaza',
  categoryId: 'electronics',
  purchaseDate: DateTime(2026, 1, 1),
  amountValue: 100,
  warrantyMonths: 12,
  createdAt: DateTime(2026, 1, 1),
  updatedAt: DateTime(2026, 1, 1),
);

/// "Hesabı sil" satırı listenin en altında — anonim kullanıcıda (fazladan
/// "Google ile bağlan" kartı yüzünden) test viewport'unun cache extent'i
/// dışında kalabiliyor, önce ekrana kaydırılması gerekiyor.
/// `scrollUntilVisible` yalnız widget'ın KURULMASINI garanti eder (cache
/// extent içinde olabilir, gerçekte viewport dışında kalabilir) — asıl
/// hit-test edilebilir görünürlük için `ensureVisible` şart (bkz. satır
/// ~331 aynı gerekçe).
Future<void> _scrollToDeleteAccountRow(WidgetTester tester) async {
  await tester.scrollUntilVisible(find.text('Hesabı sil'), 300);
  await tester.ensureVisible(find.text('Hesabı sil'));
  await tester.pump();
}

/// "Hesabı sil" satırına dokunur, ürün sayısı çözülene kadar pump'lar, ilk
/// (özet) uyarı diyaloğundaki "Devam et"e basar — ikinci (yazılı onay)
/// diyaloğunu ekrana getirir. Birden çok testte tekrarlanan ortak akış.
Future<void> _openTypedConfirmDialog(WidgetTester tester) async {
  await _scrollToDeleteAccountRow(tester);
  await tester.tap(find.text('Hesabı sil'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));

  await tester.tap(find.text('Devam et'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  // Clipboard.setData bir platform kanalı çağrısıdır — testte hiç mock
  // edilmezse yanıt asla gelmez ve `await` süresiz beklemede kalır
  // (MissingPluginException FIRLAMAZ, sessizce asılı kalır). "E-posta ile
  // ekle" kopyalama testi için burada sahte bir yanıt kaydediyoruz.
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') return null;
          return null;
        });
    // ThemeService.modeNotifier BİLEREK statik (bkz. theme_service.dart) —
    // önceki testin bıraktığı değer sızmasın diye her testten önce sıfırla.
    ThemeService.modeNotifier.value = ThemeMode.system;
    // LocaleService.localeNotifier aynı gerekçeyle (bkz. locale_service.dart).
    LocaleService.localeNotifier.value = null;
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    debugDefaultTargetPlatformOverride = null;
    FeatureFlags.debugAppleSignInOverride = null;
  });

  testWidgets('anonim kullanıcı: misafir metni + bağlan kartı + çıkış yap', (
    tester,
  ) async {
    final service = AuthService(
      getCurrentUser: () =>
          const AuthUserInfo(uid: 'anon-1', isAnonymous: true),
      watchAuthState: () =>
          Stream.value(const AuthUserInfo(uid: 'anon-1', isAnonymous: true)),
    );
    final ingestService = _FakeIngestAliasService();

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: ProfileScreen(
          authService: service,
          ingestAliasService: ingestService,
          repository: _FakeRepository([]),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Misafir kullanıcı'), findsOneWidget);
    expect(find.text('Mühür Pro'), findsOneWidget);
    // "Kasayı dışa aktar"/"Harcama raporu"/"GÖRÜNÜM" kartları eklenince
    // "Google ile bağlan"/"Çıkış yap" listenin görünür alan + önbellek payı
    // DIŞINA düşüyor (bkz. `_scrollToDeleteAccountRow` ile aynı gerekçe) —
    // bulmadan önce kaydırmak gerekiyor. Kaydırma yukarıdaki öğeleri (ör.
    // "Mühür Pro") ağaçtan düşürebileceği için bu kontroller EN SONA alındı.
    await tester.scrollUntilVisible(find.text('Google ile bağlan'), 300);
    expect(find.text('Google ile bağlan'), findsOneWidget);
    // appleSignInEnabled varsayılan test platformunda (Android) KAPALI —
    // bkz. `core/feature_flags.dart`.
    expect(find.text('Apple ile bağlan'), findsNothing);
    await tester.scrollUntilVisible(find.text('Çıkış yap'), 300);
    expect(find.text('Çıkış yap'), findsOneWidget);
  });

  testWidgets(
    'appleSignInEnabled AÇIKKEN anonim kullanıcıda "Apple ile bağlan" '
    'Google ile EŞİT ağırlıkta görünür ve connectAppleAccount\'ı tetikler',
    (tester) async {
      FeatureFlags.debugAppleSignInOverride = true;
      var appleCalled = false;
      final service = AuthService(
        getCurrentUser: () =>
            const AuthUserInfo(uid: 'anon-1', isAnonymous: true),
        watchAuthState: () =>
            Stream.value(const AuthUserInfo(uid: 'anon-1', isAnonymous: true)),
        appleSignInOrLink: () async {
          appleCalled = true;
          throw AppleSignInCancelledException();
        },
      );
      final ingestService = _FakeIngestAliasService();

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: ProfileScreen(
            authService: service,
            ingestAliasService: ingestService,
            repository: _FakeRepository([]),
          ),
        ),
      );
      await tester.pump();

      await tester.scrollUntilVisible(find.text('Google ile bağlan'), 300);
      expect(find.text('Google ile bağlan'), findsOneWidget);
      expect(find.text('Apple ile bağlan'), findsOneWidget);

      // "Apple ile bağlan" Google düğmesinin hemen altında — cache extent
      // içinde kurulmuş olabilir ama hit-test edilebilir görünürlük için
      // ayrıca ekrana getirilmesi gerekiyor (bkz. dosya başındaki
      // `_scrollToDeleteAccountRow` ile aynı gerekçe).
      await tester.scrollUntilVisible(find.text('Apple ile bağlan'), 300);
      await tester.ensureVisible(find.text('Apple ile bağlan'));
      await tester.pump();

      await tester.tap(find.text('Apple ile bağlan'));
      await tester.pumpAndSettle();

      expect(appleCalled, isTrue);
      // İptal sessizce yutulur — hata snackbar'ı gösterilmez.
      expect(find.byType(SnackBar), findsNothing);
    },
  );

  testWidgets(
    'anonim kullanıcı: "E-posta ile ekle" yerine bağlanma yönlendirmesi '
    'gösterilir, getIngestAlias hiç çağrılmaz',
    (tester) async {
      final service = AuthService(
        getCurrentUser: () =>
            const AuthUserInfo(uid: 'anon-1', isAnonymous: true),
        watchAuthState: () =>
            Stream.value(const AuthUserInfo(uid: 'anon-1', isAnonymous: true)),
      );
      final ingestService = _FakeIngestAliasService();

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: ProfileScreen(
            authService: service,
            ingestAliasService: ingestService,
            repository: _FakeRepository([]),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      // "Görünüm"/"Dil" kartları eklenince bu satır görünür alan dışına
      // düşüyor — önce kaydır (aynı gerekçe: dosyadaki diğer kaydırmalar).
      await tester.scrollUntilVisible(find.text('E-posta ile ekle'), 300);

      expect(find.text('E-posta ile ekle'), findsOneWidget);
      expect(
        find.text('Kalıcı e-posta adresin için önce Google ile bağlan'),
        findsOneWidget,
      );
      expect(ingestService.callCount, 0);
    },
  );

  testWidgets(
    '"Mühür Pro" satırı her zaman görünür (anonim ve bağlı kullanıcıda) ve '
    'dokununca Pro ekranını açar',
    (tester) async {
      const user = AuthUserInfo(
        uid: 'u1',
        isAnonymous: false,
        displayName: 'Barış Aydın',
        email: 'baris@example.com',
      );
      final service = AuthService(
        getCurrentUser: () => user,
        watchAuthState: () => Stream.value(user),
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: ProfileScreen(
            authService: service,
            ingestAliasService: _FakeIngestAliasService(),
            repository: _FakeRepository([]),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Mühür Pro'), findsOneWidget);

      await tester.tap(find.text('Mühür Pro'));
      await tester.pumpAndSettle();

      expect(
        find.text('Kasanın sınırını kaldır, her şeyini güvenceye al'),
        findsOneWidget,
      );
    },
  );

  testWidgets('bağlı kullanıcı: ad/e-posta gösterir, bağlan kartı yok', (
    tester,
  ) async {
    const user = AuthUserInfo(
      uid: 'u1',
      isAnonymous: false,
      displayName: 'Barış Aydın',
      email: 'baris@example.com',
    );
    final service = AuthService(
      getCurrentUser: () => user,
      watchAuthState: () => Stream.value(user),
    );

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: ProfileScreen(
          authService: service,
          ingestAliasService: _FakeIngestAliasService(),
          repository: _FakeRepository([]),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Barış Aydın'), findsOneWidget);
    expect(find.text('baris@example.com'), findsOneWidget);
    expect(find.text('Google ile bağlan'), findsNothing);
    // Yeni "Kasayı dışa aktar"/"Harcama raporu" satırları eklenince "Çıkış
    // yap" görünür alan dışına düşüyor — bkz. yukarıdaki aynı gerekçe.
    await tester.scrollUntilVisible(find.text('Çıkış yap'), 300);
    expect(find.text('Çıkış yap'), findsOneWidget);
  });

  testWidgets(
    'Google hesabı kullanımdaysa uyarı ürün sayısını gösterir; vazgeçilirse '
    'hesap geçişi çağrılmaz',
    (tester) async {
      const credential = _CredentialFake();
      var switchCalled = false;
      final service = AuthService(
        getCurrentUser: () =>
            const AuthUserInfo(uid: 'anon-1', isAnonymous: true),
        watchAuthState: () =>
            Stream.value(const AuthUserInfo(uid: 'anon-1', isAnonymous: true)),
        obtainGoogleCredential: () async => credential,
        linkOrSignIn: (c) async => throw GoogleAccountInUseException(c),
        signInWithCredential: (c) async {
          switchCalled = true;
          return const AuthUserInfo(uid: 'other-uid', isAnonymous: false);
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: ProfileScreen(
            authService: service,
            ingestAliasService: _FakeIngestAliasService(),
            repository: _FakeRepository([_product('p1'), _product('p2')]),
          ),
        ),
      );
      await tester.pump();

      // pumpAndSettle kullanılmıyor: buton meşgulken gösterilen
      // CircularProgressIndicator süresiz döner, pumpAndSettle'ı asla
      // bitirmez. Diyalog geçiş animasyonu için sabit süre pump'lıyoruz.
      // "Kasayı dışa aktar"/"Harcama raporu" satırları eklenince buton
      // görünür alan dışına düşebiliyor — önce kaydır.
      await tester.scrollUntilVisible(find.text('Google ile bağlan'), 300);
      // scrollUntilVisible yalnız widget'ın KURULMASINI garanti eder; kartlar
      // çoğaldıkça satır hâlâ ekranın altında kalıp dokunuşu ıskalıyordu.
      await tester.ensureVisible(find.text('Google ile bağlan'));
      await tester.pump();
      await tester.tap(find.text('Google ile bağlan'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.textContaining('2 ürünlük'), findsOneWidget);

      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();

      expect(switchCalled, isFalse);
    },
  );

  testWidgets('"Mevcut hesabımdaki kasaya geç" onaylanırsa hesap değişir', (
    tester,
  ) async {
    const credential = _CredentialFake();
    var switchCalled = false;
    final service = AuthService(
      getCurrentUser: () =>
          const AuthUserInfo(uid: 'anon-1', isAnonymous: true),
      watchAuthState: () =>
          Stream.value(const AuthUserInfo(uid: 'anon-1', isAnonymous: true)),
      obtainGoogleCredential: () async => credential,
      linkOrSignIn: (c) async => throw GoogleAccountInUseException(c),
      signInWithCredential: (c) async {
        switchCalled = true;
        return const AuthUserInfo(uid: 'other-uid', isAnonymous: false);
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: ProfileScreen(
          authService: service,
          ingestAliasService: _FakeIngestAliasService(),
          repository: _FakeRepository([_product('p1')]),
        ),
      ),
    );
    await tester.pump();

    // "Kasayı dışa aktar"/"Harcama raporu" satırları eklenince buton
    // görünür alan dışına düşebiliyor — önce kaydır.
    await tester.scrollUntilVisible(find.text('Google ile bağlan'), 300);
    // scrollUntilVisible yalnız widget'ın KURULMASINI garanti eder; kartlar
    // çoğaldıkça satır hâlâ ekranın altında kalıp dokunuşu ıskalıyordu.
    await tester.ensureVisible(find.text('Google ile bağlan'));
    await tester.pump();
    await tester.tap(find.text('Google ile bağlan'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('Mevcut hesabımdaki kasaya geç'));
    await tester.pumpAndSettle();

    expect(switchCalled, isTrue);
  });

  testWidgets(
    '360dp genişlikte, 1.3x textScaler, koyu tema ve uzun ad/e-posta ile '
    'taşma olmadan render edilir',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const user = AuthUserInfo(
        uid: 'u1',
        isAnonymous: false,
        displayName: 'Çok Uzun Bir Ad Soyad Örneği Burada Devam Ediyor',
        email: 'cok.uzun.bir.eposta.adresi.ornegi@example.com',
      );
      final service = AuthService(
        getCurrentUser: () => user,
        watchAuthState: () => Stream.value(user),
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
            home: ProfileScreen(
              authService: service,
              ingestAliasService: _FakeIngestAliasService(),
              repository: _FakeRepository([]),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      // Yeni satırlar eklenince "Çıkış yap" görünür alan dışına düşebiliyor.
      await tester.scrollUntilVisible(find.text('Çıkış yap'), 300);
      expect(find.text('Çıkış yap'), findsOneWidget);
    },
  );

  testWidgets(
    'E-posta ile ekle: domain aktifse alias\'ı gösterir, kopyala çalışır',
    (tester) async {
      const user = AuthUserInfo(uid: 'u1', isAnonymous: false);
      final service = AuthService(
        getCurrentUser: () => user,
        watchAuthState: () => Stream.value(user),
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: ProfileScreen(
            authService: service,
            ingestAliasService: _FakeIngestAliasService(active: true),
            repository: _FakeRepository([]),
          ),
        ),
      );
      await tester.pump();

      // "Görünüm"/"Dil" kartları eklenince bu satır görünür alan dışına
      // düşüyor — önce kaydır (aynı gerekçe: dosyadaki diğer kaydırmalar).
      await tester.scrollUntilVisible(find.text('E-posta ile ekle'), 300);

      expect(find.text('E-posta ile ekle'), findsOneWidget);
      expect(
        find.text('kasa-abc123XYZ9@beklemede.muhur.example'),
        findsOneWidget,
      );
      expect(find.text('Çok yakında'), findsNothing);
      expect(
        find.text('Bu adres hesabına bağlıdır — değişmez'),
        findsOneWidget,
      );

      await tester.tap(find.byIcon(PhosphorIconsFill.copy));
      await tester.pump();
      await tester.pump();

      expect(find.text('Kopyalandı'), findsOneWidget);
    },
  );

  testWidgets(
    'E-posta ile ekle: domain hâlâ yer tutucuysa "Çok yakında" rozeti '
    'gösterir ve kopyalama pasiftir',
    (tester) async {
      const user = AuthUserInfo(uid: 'u1', isAnonymous: false);
      final service = AuthService(
        getCurrentUser: () => user,
        watchAuthState: () => Stream.value(user),
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: ProfileScreen(
            authService: service,
            ingestAliasService: _FakeIngestAliasService(active: false),
            repository: _FakeRepository([]),
          ),
        ),
      );
      await tester.pump();

      // "Görünüm"/"Dil" kartları eklenince bu satır görünür alan dışına
      // düşüyor — önce kaydır (aynı gerekçe: dosyadaki diğer kaydırmalar).
      await tester.scrollUntilVisible(find.text('E-posta ile ekle'), 300);

      expect(find.text('Çok yakında'), findsOneWidget);

      final button = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, PhosphorIconsFill.copy),
      );
      expect(button.onPressed, isNull);
    },
  );

  group('Hesabı sil', () {
    testWidgets(
      'misafir kullanıcıda uyarı diyaloğu "kasan" dilini kullanır, e-posta '
      'geçmez',
      (tester) async {
        final service = AuthService(
          getCurrentUser: () =>
              const AuthUserInfo(uid: 'anon-1', isAnonymous: true),
          watchAuthState: () => Stream.value(
            const AuthUserInfo(uid: 'anon-1', isAnonymous: true),
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.light,
            home: ProfileScreen(
              authService: service,
              ingestAliasService: _FakeIngestAliasService(),
              repository: _FakeRepository([_product('p1')]),
            ),
          ),
        );
        await tester.pump();

        await _scrollToDeleteAccountRow(tester);
        await tester.tap(find.text('Hesabı sil'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Kasanı sil'), findsOneWidget);
        expect(find.text('Hesabını sil'), findsNothing);
        expect(
          find.textContaining('1 ürün ve bunlara ait tüm belgeler dahil'),
          findsOneWidget,
        );
      },
    );

    testWidgets('bağlı kullanıcıda uyarı diyaloğu "hesabın" dilini ve e-posta '
        'adresini gösterir', (tester) async {
      const user = AuthUserInfo(
        uid: 'u1',
        isAnonymous: false,
        email: 'baris@example.com',
      );
      final service = AuthService(
        getCurrentUser: () => user,
        watchAuthState: () => Stream.value(user),
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: ProfileScreen(
            authService: service,
            ingestAliasService: _FakeIngestAliasService(),
            repository: _FakeRepository([_product('p1'), _product('p2')]),
          ),
        ),
      );
      await tester.pump();

      await _scrollToDeleteAccountRow(tester);
      await tester.tap(find.text('Hesabı sil'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Hesabını sil'), findsOneWidget);
      expect(
        find.textContaining('baris@example.com adresine bağlı'),
        findsOneWidget,
      );
    });

    testWidgets(
      'yazılı onayda yanlış kelime düğmeyi pasif bırakır, doğru kelime '
      'aktifleştirir',
      (tester) async {
        const user = AuthUserInfo(uid: 'u1', isAnonymous: false);
        final service = AuthService(
          getCurrentUser: () => user,
          watchAuthState: () => Stream.value(user),
        );

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.light,
            home: ProfileScreen(
              authService: service,
              ingestAliasService: _FakeIngestAliasService(),
              repository: _FakeRepository([]),
            ),
          ),
        );
        await tester.pump();

        await _openTypedConfirmDialog(tester);
        expect(find.text('Son adım'), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'yanlis');
        await tester.pump();
        expect(
          tester
              .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Kalıcı olarak sil'),
              )
              .onPressed,
          isNull,
        );

        // Küçük harfle yazım da (büyük/küçük harf duyarlılığı) pasif kalmalı.
        await tester.enterText(find.byType(TextField), 'sil');
        await tester.pump();
        expect(
          tester
              .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Kalıcı olarak sil'),
              )
              .onPressed,
          isNull,
        );

        await tester.enterText(find.byType(TextField), 'SİL');
        await tester.pump();
        expect(
          tester
              .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Kalıcı olarak sil'),
              )
              .onPressed,
          isNotNull,
        );
      },
    );

    testWidgets(
      'doğru kelime ile onaylanınca authService.deleteAccount() çağrılır',
      (tester) async {
        const user = AuthUserInfo(uid: 'u1', isAnonymous: false);
        var deleteCallInvoked = false;
        final service = AuthService(
          getCurrentUser: () => user,
          watchAuthState: () => Stream.value(user),
          deleteAccountCall: () async => deleteCallInvoked = true,
          signOutGoogle: () async {},
        );

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.light,
            home: ProfileScreen(
              authService: service,
              ingestAliasService: _FakeIngestAliasService(),
              repository: _FakeRepository([]),
            ),
          ),
        );
        await tester.pump();

        await _openTypedConfirmDialog(tester);
        await tester.enterText(find.byType(TextField), 'SİL');
        await tester.pump();

        await tester.tap(
          find.widgetWithText(FilledButton, 'Kalıcı olarak sil'),
        );
        // deleteAccount() kendi içinde signOut() da çağırır; signOut()
        // gerçek FirebaseAuth.instance'a dokunduğundan bu testte (Firebase
        // başlatılmadığı için) o adım kaçınılmaz olarak hata verir — ama
        // ProfileScreen bunu kendi try/catch'iyle yutar (bkz. aşağıdaki
        // takeException beklentisi). Burada asıl doğrulanan, doğru kelime
        // yazılınca sunucu çağrısının GERÇEKTEN tetiklendiği.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(deleteCallInvoked, isTrue);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'silme hatası: anlaşılır mesaj + tekrar deneme eylemi gösterir, '
      'kullanıcı "silindi" sanmaz',
      (tester) async {
        const user = AuthUserInfo(uid: 'u1', isAnonymous: false);
        final service = AuthService(
          getCurrentUser: () => user,
          watchAuthState: () => Stream.value(user),
          deleteAccountCall: () async => throw StateError('ağ bağlantısı yok'),
          signOutGoogle: () async {},
        );

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.light,
            home: ProfileScreen(
              authService: service,
              ingestAliasService: _FakeIngestAliasService(),
              repository: _FakeRepository([]),
            ),
          ),
        );
        await tester.pump();

        await _openTypedConfirmDialog(tester);
        await tester.enterText(find.byType(TextField), 'SİL');
        await tester.pump();

        await tester.tap(
          find.widgetWithText(FilledButton, 'Kalıcı olarak sil'),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.textContaining('Hesap silinemedi'), findsOneWidget);
        expect(find.text('Tekrar dene'), findsOneWidget);
        // Ekran hâlâ "Hesabı sil" girişini gösteriyor — kullanıcı yanlışlıkla
        // hesabın silindiğini düşünüp kasadan/uygulamadan ayrılmıyor.
        expect(find.text('Hesabı sil'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'koyu tema + 1.3x textScaler + uzun e-posta ile iki diyalog da taşma '
      'olmadan render edilir',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const user = AuthUserInfo(
          uid: 'u1',
          isAnonymous: false,
          email: 'cok.uzun.bir.eposta.adresi.ornegi@example.com',
        );
        final service = AuthService(
          getCurrentUser: () => user,
          watchAuthState: () => Stream.value(user),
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
              home: ProfileScreen(
                authService: service,
                ingestAliasService: _FakeIngestAliasService(),
                repository: _FakeRepository([_product('p1'), _product('p2')]),
              ),
            ),
          ),
        );
        await tester.pump();

        await _scrollToDeleteAccountRow(tester);
        await tester.tap(find.text('Hesabı sil'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Devam et'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);

        expect(find.text('Son adım'), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'SİL');
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Görünüm ve Dil kartları', () {
    /// Gerçek telefon genişliği (375x812 mantıksal) — varsayılan 800x600 test
    /// yüzeyi taşmaları GİZLER; segmentli seçim şeridi asıl darlığı dar
    /// ekranda yaşar.
    void usePhoneSurface(WidgetTester tester) {
      tester.view.physicalSize = const Size(1125, 2436);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    }

    /// Kartlar profil listesinin ortasında; 800x600 test yüzeyinde bile
    /// alta düşebiliyorlar. Kaydırma her testte açıkça yapılır ki bir kart
    /// yanlışlıkla hiç kurulmadığında test SESSİZCE geçmesin.
    Future<void> scrollTo(WidgetTester tester, Finder finder) async {
      await tester.scrollUntilVisible(finder, 200);
      await tester.ensureVisible(finder);
      await tester.pump();
    }

    Future<void> pump(
      WidgetTester tester, {
      ThemeService? themeService,
      LocaleService? localeService,
      Future<bool> Function(Uri uri)? openExternalLink,
      ThemeMode themeMode = ThemeMode.light,
      Locale locale = const Locale('tr'),
      double textScale = 1.0,
    }) async {
      usePhoneSurface(tester);
      const user = AuthUserInfo(uid: 'u1', isAnonymous: false);
      final service = AuthService(
        getCurrentUser: () => user,
        watchAuthState: () => Stream.value(user),
      );
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
          child: MaterialApp(
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: themeMode,
            home: ProfileScreen(
              authService: service,
              ingestAliasService: _FakeIngestAliasService(),
              repository: _FakeRepository([]),
              themeService:
                  themeService ??
                  ThemeService(
                    loadThemeMode: () async => null,
                    persistThemeMode: (_) async {},
                  ),
              localeService:
                  localeService ??
                  LocaleService(
                    loadLanguageCode: () async => null,
                    persistLanguageCode: (_) async {},
                  ),
              openExternalLink: openExternalLink,
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('Görünüm kartı üç seçenek gösterir, varsayılan Sistem', (
      tester,
    ) async {
      await pump(tester);
      await scrollTo(tester, find.byKey(const Key('appearanceCard')));

      expect(find.byKey(const Key('appearanceCard')), findsOneWidget);
      expect(find.text('Görünüm'), findsOneWidget);
      expect(find.text('Sistem'), findsOneWidget);
      expect(find.text('Açık'), findsOneWidget);
      expect(find.text('Koyu'), findsOneWidget);
      expect(ThemeService.modeNotifier.value, ThemeMode.system);
    });

    testWidgets('"Koyu"ya dokununca hem kaydedilir hem uygulama genelindeki '
        'notifier anında güncellenir', (tester) async {
      final persisted = <ThemeMode>[];
      await pump(
        tester,
        themeService: ThemeService(
          loadThemeMode: () async => null,
          persistThemeMode: (mode) async => persisted.add(mode),
        ),
      );
      expect(ThemeService.modeNotifier.value, ThemeMode.system);
      await scrollTo(tester, find.byKey(const Key('appearanceCard')));

      await tester.tap(find.byKey(const Key('appearanceDarkChip')));
      await tester.pump();

      expect(ThemeService.modeNotifier.value, ThemeMode.dark);
      expect(persisted, [ThemeMode.dark]);
    });

    testWidgets('Dil kartı üç seçenek gösterir, varsayılan "Cihaz dili"', (
      tester,
    ) async {
      await pump(tester);
      await scrollTo(tester, find.byKey(const Key('languageCard')));

      expect(find.byKey(const Key('languageCard')), findsOneWidget);
      expect(find.text('Dil'), findsOneWidget);
      expect(find.text('Cihaz dili'), findsOneWidget);
      expect(find.text('Türkçe'), findsOneWidget);
      expect(find.text('English'), findsOneWidget);
      // Elle seçim yapılmadıkça karar cihaz diline (locale_resolver) kalır.
      expect(LocaleService.localeNotifier.value, isNull);
    });

    testWidgets('"English"e dokununca hem kaydedilir hem uygulama genelindeki '
        'notifier anında güncellenir', (tester) async {
      final persisted = <String?>[];
      await pump(
        tester,
        localeService: LocaleService(
          loadLanguageCode: () async => null,
          persistLanguageCode: (code) async => persisted.add(code),
        ),
      );

      await scrollTo(tester, find.byKey(const Key('languageCard')));
      await tester.tap(find.byKey(const Key('languageEnChip')));
      await tester.pump();

      expect(LocaleService.localeNotifier.value, const Locale('en'));
      expect(persisted, ['en']);
    });

    testWidgets(
      '"Cihaz dili"ne geri dönünce seçim temizlenir (null kaydedilir)',
      (tester) async {
        final persisted = <String?>[];
        await pump(
          tester,
          localeService: LocaleService(
            loadLanguageCode: () async => null,
            persistLanguageCode: (code) async => persisted.add(code),
          ),
        );

        await scrollTo(tester, find.byKey(const Key('languageCard')));
        await tester.tap(find.byKey(const Key('languageTrChip')));
        await tester.pump();
        expect(LocaleService.localeNotifier.value, const Locale('tr'));

        await tester.tap(find.byKey(const Key('languageSystemChip')));
        await tester.pump();

        expect(LocaleService.localeNotifier.value, isNull);
        expect(persisted, ['tr', null]);
      },
    );

    testWidgets('kayıtlı dil tercihi (ör. Locale("tr","TR")) seçili görünür — '
        'karşılaştırma ülke koduna takılmaz', (tester) async {
      LocaleService.localeNotifier.value = const Locale('tr', 'TR');

      await pump(tester);
      await scrollTo(tester, find.byKey(const Key('languageCard')));

      final tile = tester.widget<Semantics>(
        find
            .descendant(
              of: find.byKey(const Key('languageTrChip')),
              matching: find.byType(Semantics),
            )
            .first,
      );
      expect(tile.properties.selected, isTrue);
    });

    testWidgets('Gizlilik Politikası satırı yayındaki politikayı açar', (
      tester,
    ) async {
      final opened = <Uri>[];
      await pump(
        tester,
        openExternalLink: (uri) async {
          opened.add(uri);
          return true;
        },
      );

      await scrollTo(tester, find.byKey(const Key('privacyPolicyRow')));
      expect(find.text('Gizlilik Politikası'), findsOneWidget);

      await tester.tap(find.byKey(const Key('privacyPolicyRow')));
      await tester.pump();

      expect(opened, [Uri.parse('https://muhur-kasa.web.app/gizlilik.html')]);
    });

    testWidgets('Gizlilik Politikası satırı, elle dil seçimi yokken cihaz dili '
        'İngilizce ise privacy.html açar (Localizations.localeOf düşümü)', (
      tester,
    ) async {
      final opened = <Uri>[];
      await pump(
        tester,
        locale: const Locale('en'),
        openExternalLink: (uri) async {
          opened.add(uri);
          return true;
        },
      );

      await scrollTo(tester, find.byKey(const Key('privacyPolicyRow')));
      await tester.tap(find.byKey(const Key('privacyPolicyRow')));
      await tester.pump();

      expect(opened, [Uri.parse('https://muhur-kasa.web.app/privacy.html')]);
    });

    testWidgets(
      'Gizlilik Politikası satırı, LocaleService İngilizce seçiliyken '
      'cihaz/MaterialApp dili tr olsa da privacy.html açar (elle seçim '
      'cihaz dilini ezer)',
      (tester) async {
        LocaleService.localeNotifier.value = const Locale('en');
        final opened = <Uri>[];
        await pump(
          tester,
          locale: const Locale('tr'),
          openExternalLink: (uri) async {
            opened.add(uri);
            return true;
          },
        );

        await scrollTo(tester, find.byKey(const Key('privacyPolicyRow')));
        await tester.tap(find.byKey(const Key('privacyPolicyRow')));
        await tester.pump();

        expect(opened, [Uri.parse('https://muhur-kasa.web.app/privacy.html')]);
      },
    );

    testWidgets('Gizlilik Politikası satırı, LocaleService Türkçe seçiliyken '
        'cihaz/MaterialApp dili en olsa da gizlilik.html açar', (tester) async {
      LocaleService.localeNotifier.value = const Locale('tr');
      final opened = <Uri>[];
      await pump(
        tester,
        locale: const Locale('en'),
        openExternalLink: (uri) async {
          opened.add(uri);
          return true;
        },
      );

      await scrollTo(tester, find.byKey(const Key('privacyPolicyRow')));
      await tester.tap(find.byKey(const Key('privacyPolicyRow')));
      await tester.pump();

      expect(opened, [Uri.parse('https://muhur-kasa.web.app/gizlilik.html')]);
    });

    testWidgets('link açılamazsa (fırlatan launcher) ekran çökmez', (
      tester,
    ) async {
      await pump(
        tester,
        openExternalLink: (uri) async => throw Exception('tarayıcı yok'),
      );

      await scrollTo(tester, find.byKey(const Key('privacyPolicyRow')));
      await tester.tap(find.byKey(const Key('privacyPolicyRow')));
      await tester.pump();

      expect(tester.takeException(), isNull);
    });

    // Her iki tema x her iki dil, 1.3x yazı ölçeğinde, gerçek telefon
    // genişliğinde: kartlar taşmadan çizilir ve gizlilik satırına kadar
    // kaydırılabilir.
    for (final themeMode in [ThemeMode.light, ThemeMode.dark]) {
      for (final locale in [const Locale('tr'), const Locale('en')]) {
        testWidgets(
          '${themeMode.name}/${locale.languageCode} + 1.3x yazı ölçeğinde '
          'taşma olmadan render edilir',
          (tester) async {
            await pump(
              tester,
              themeMode: themeMode,
              locale: locale,
              textScale: 1.3,
            );

            expect(tester.takeException(), isNull);
            await scrollTo(tester, find.byKey(const Key('appearanceCard')));
            await scrollTo(tester, find.byKey(const Key('languageCard')));
            expect(tester.takeException(), isNull);

            await scrollTo(tester, find.byKey(const Key('privacyPolicyRow')));
            expect(tester.takeException(), isNull);
          },
        );
      }
    }

    testWidgets(
      'karanlık temada ve 2.0 yazı ölçeğinde de taşma olmadan render edilir',
      (tester) async {
        await pump(tester, themeMode: ThemeMode.dark, textScale: 2.0);

        expect(tester.takeException(), isNull);
        await scrollTo(tester, find.byKey(const Key('appearanceCard')));
        expect(find.text('Görünüm'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Not: kaydırma sonrası önceki kart görünür alandan çıkıp
        // KURULMAMIŞ olabilir — her kartın metni kendi kaydırmasından
        // hemen sonra doğrulanır.
        await scrollTo(tester, find.byKey(const Key('languageCard')));
        expect(find.text('Dil'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('"Uygulamayı değerlendir" satırı (platform gate)', () {
    // `in_app_review` iOS/macOS'ta `appStoreId` şartı koşuyor; Mühür şu an
    // yalnız Android'de yayında (App Store'da hiç listelenmedi, gerçek ID
    // yok) — bu yüzden satır yalnız Android'de görünmeli (bkz.
    // review_service.dart üstündeki not).
    Future<void> pumpProfile(WidgetTester tester) async {
      const user = AuthUserInfo(uid: 'u1', isAnonymous: false);
      final service = AuthService(
        getCurrentUser: () => user,
        watchAuthState: () => Stream.value(user),
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: ProfileScreen(
            authService: service,
            ingestAliasService: _FakeIngestAliasService(),
            repository: _FakeRepository([]),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('Android: satır görünür', (tester) async {
      // Test invariant kontrolü (`debugAssertAllFoundationVarsUnset`) test
      // gövdesi bitmeden override'ın null'a dönmüş olmasını şart koşuyor —
      // addTearDown YETERSİZ (invariants ondan önce çalışıyor), try/finally
      // şart (bkz. flutter/test/material/expansion_tile_test.dart aynı desen).
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        await pumpProfile(tester);

        await tester.scrollUntilVisible(
          find.text('Uygulamayı değerlendir'),
          300,
        );
        expect(find.text('Uygulamayı değerlendir'), findsOneWidget);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('iOS: satır hiç görünmez', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        await pumpProfile(tester);

        // scrollUntilVisible bulunamazsa fırlatır — yerine tüm listeyi sona
        // kadar kaydırıp yokluğu doğruluyoruz.
        await tester.scrollUntilVisible(find.text('Çıkış yap'), 300);
        expect(find.text('Uygulamayı değerlendir'), findsNothing);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  });

  group('openPlaySubscriptions (mağaza reddi, 2026-08-30)', () {
    // Apple, iOS'ta rakip mağazaya (Google Play) yönlendiren uygulamayı
    // reddedebilir — "Yönet" iOS/macOS'ta App Store Abonelikleri sayfasını,
    // Android'de (gerçek tahsilat kanalı hâlâ Play) Play sayfasını açmalı.
    test('iOS ve macOS: App Store Abonelikleri adresini açar', () async {
      for (final p in [TargetPlatform.iOS, TargetPlatform.macOS]) {
        debugDefaultTargetPlatformOverride = p;
        try {
          Uri? opened;
          await openPlaySubscriptions(
            launch: (uri) async {
              opened = uri;
              return true;
            },
          );
          expect(opened, appStoreSubscriptionsUri, reason: '$p');
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      }
    });

    test('Android: Play Abonelikleri adresini açar', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        Uri? opened;
        await openPlaySubscriptions(
          launch: (uri) async {
            opened = uri;
            return true;
          },
        );
        expect(opened, playSubscriptionsUri);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  });
}
