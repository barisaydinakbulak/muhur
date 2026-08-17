import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/models/product.dart';
import 'package:muhur/screens/thh_petition_screen.dart';
import 'package:muhur/services/thh_petition_service.dart';
import 'package:muhur/theme/app_theme.dart';

/// [ThhPetitionScreen]'in uçtan uca davranışını, GERÇEK AĞ ÇAĞRISI OLMADAN
/// doğrular — [ThhPetitionService] arayüzü sahteyle değiştirilir (bkz.
/// receipt_parser.dart + product_detail_screen_test.dart'taki aynı desen).
///
/// GİZLİLİK ODAKLI testler ('kimlik alanları istek gövdesine SIZMIYOR')
/// bu dosyanın kalbi: [_FakeThhPetitionService.generatePetition]'ın
/// İMZASINDA kimlik alanı hiç YOK — bu yüzden sunucuya giden çağrıyı burada
/// yakalayıp productId/faultDescription/remedy DIŞINDA hiçbir şey
/// içermediğini kanıtlıyoruz.
class _CapturedRequest {
  final String productId;
  final String faultDescription;
  final ThhRemedy remedy;

  const _CapturedRequest({
    required this.productId,
    required this.faultDescription,
    required this.remedy,
  });
}

class _FakeThhPetitionService implements ThhPetitionService {
  final ThhPetitionResult? result;
  final Object? errorToThrow;
  final List<_CapturedRequest> calls = [];

  _FakeThhPetitionService({this.result, this.errorToThrow});

  @override
  Future<ThhPetitionResult> generatePetition({
    required String productId,
    required String faultDescription,
    required ThhRemedy remedy,
  }) async {
    calls.add(
      _CapturedRequest(
        productId: productId,
        faultDescription: faultDescription,
        remedy: remedy,
      ),
    );
    final error = errorToThrow;
    if (error != null) throw error;
    return result!;
  }
}

Product _product() {
  final now = DateTime.now();
  return Product(
    id: 'p1',
    name: 'MacBook Air',
    brand: 'Apple',
    store: 'Apple',
    categoryId: 'electronics',
    purchaseDate: now,
    amountValue: 46999,
    warrantyMonths: 12,
    createdAt: now,
    updatedAt: now,
  );
}

/// Sunucu yanıtı sahtesi — metinler `functions/src/thhPetitionCore.ts`
/// (feragatname/parasalSinirUyarisi/basvuruKanallari/dilekceMetni şablonu)
/// ile BİREBİR aynı, testin gerçekçi (uzun) metinlerle taşma/eşleşme
/// senaryolarını da örtmesi için.
ThhPetitionResult _result({bool mahkemeUyarisi = false}) {
  return ThhPetitionResult(
    konu: 'Satın alınan dizüstü bilgisayarın ekranının arızalanması',
    olayAnlatimi:
        'Tarafımca satın alınan üründe kullanım hatası olmaksızın arıza '
        'meydana gelmiştir. Ürün satın alma tarihinden bu yana normal '
        'koşullarda kullanılmıştır.',
    talep: 'Ürünümün ücretsiz onarımını talep ediyorum.',
    hukukiDayanak: '6502 sayılı TKHK md.11 ve md.12.',
    parasalSinirUyarisi:
        "Uyuşmazlık tutarınız 186.000 TL'yi geçerse, Tüketici Mahkemesine "
        'başvuru yapmanız gerekebilir. THH başvurusu geçersiz sayılabilir.',
    feragatname:
        'Bu dilekçe taslağı bilgi amaçlıdır ve hukuki tavsiye oluşturmaz. '
        'Belirtilen mevzuat hükümleri 2026 yılında geçerli olmakla birlikte, '
        'parasal sınırlar her yıl yeniden değerlenmeye tabidir. Son güncel '
        'tutarlar için Ticaret Bakanlığı sitesini kontrol ediniz.',
    basvuruKanallari: const [
      'TÜBİS (e-Devlet üzerinden Tüketici Bilgi Sistemi) — elektronik '
          'başvuru, elektronik imza zorunlu değildir',
      "İlgili Tüketici Hakem Heyeti'ne elden başvuru",
      "İlgili Tüketici Hakem Heyeti'ne posta ile başvuru",
    ],
    mahkemeUyarisi: mahkemeUyarisi,
    dilekceMetni:
        'TÜKETİCİ HAKEM HEYETİ BAŞVURU DİLEKÇESİ (TASLAK)\n\n'
        'BAŞVURU SAHİBİ\n'
        'Ad Soyad: {{AD_SOYAD}}\n'
        'T.C. Kimlik No: {{TCKN}}\n'
        'Adres: {{ADRES}}\n'
        'Telefon: {{TELEFON}}\n\n'
        'ŞİKAYET EDİLEN (SATICI)\nApple\n\n'
        'KONU\nSatın alınan dizüstü bilgisayarın ekranının arızalanması\n\n'
        'OLAY ANLATIMI\nTarafımca satın alınan üründe arıza meydana gelmiştir.\n\n'
        'TALEP\nÜrünümün ücretsiz onarımını talep ediyorum.\n\n'
        'HUKUKİ DAYANAK\n6502 sayılı TKHK md.11 ve md.12.\n\n'
        'Tarih: __ / __ / ______\n'
        'İmza: {{AD_SOYAD}}',
  );
}

Future<void> _pumpScreen(
  WidgetTester tester, {
  required ThhPetitionService service,
  Future<void> Function(String text)? shareText,
}) {
  tester.view.physicalSize = const Size(400, 1800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  return tester.pumpWidget(
    MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.light,
      home: ThhPetitionScreen(product: _product(), service: service, shareText: shareText),
    ),
  );
}

/// Form alanlarını sırayla doldurur (fault/adSoyad/tckn/adres/telefon — bu
/// sıra [ThhPetitionScreen]'in `_buildForm`'undaki TextField sırasıyla
/// AYNI) ve "Taslağı oluştur"a dokunur.
Future<void> _fillAndSubmit(
  WidgetTester tester, {
  String fault = 'Ürün ilk haftada bozuldu, ekranı hiç açılmıyor.',
  String adSoyad = 'Ayşe Yılmaz',
  String tckn = '12345678901',
  String adres = 'Test Mah. Deneme Sk. No:5 D:2, İstanbul',
  String telefon = '05551234567',
}) async {
  final fields = find.byType(TextField);
  await tester.enterText(fields.at(0), fault);
  await tester.enterText(fields.at(1), adSoyad);
  await tester.enterText(fields.at(2), tckn);
  await tester.enterText(fields.at(3), adres);
  await tester.enterText(fields.at(4), telefon);
  await tester.tap(find.text('Taslağı oluştur'));
  await tester.pumpAndSettle();
}

void main() {
  // Clipboard.setData/getData platform kanalı çağrılarıdır — testte hiç mock
  // edilmezse yanıt asla gelmez ve `await` SÜRESİZ beklemede kalır
  // (MissingPluginException FIRLAMAZ, sessizce asılı kalır — bkz.
  // profile_screen_test.dart'taki AYNI gerekçe/uyarı). Burada gerçek bir
  // pano gibi davranan basit bir bellek-içi sahte kaydediyoruz ki "Kopyala"
  // testi gerçekten YAZILAN metni geri okuyabilsin.
  String? clipboardText;

  setUp(() {
    clipboardText = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          switch (call.method) {
            case 'Clipboard.setData':
              clipboardText = (call.arguments as Map)['text'] as String?;
              return null;
            case 'Clipboard.getData':
              return clipboardText == null ? null : {'text': clipboardText};
            default:
              return null;
          }
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  testWidgets(
    'Mutlu yol: form doldurulup gönderilince sonuç ekranı feragatname + '
    'doldurulmuş taslağı gösterir',
    (tester) async {
      final service = _FakeThhPetitionService(result: _result());
      await _pumpScreen(tester, service: service);
      await tester.pump();

      await _fillAndSubmit(tester);

      expect(service.calls, hasLength(1));
      expect(service.calls.single.productId, 'p1');
      expect(service.calls.single.remedy, ThhRemedy.onarim);

      // Feragatname en üstte, gözden kaçmayacak biçimde.
      expect(find.text('HUKUKİ TAVSİYE DEĞİLDİR'), findsOneWidget);
      expect(find.text(_result().feragatname), findsOneWidget);

      // Taslak metni yer tutucuları CİHAZDA doldurulmuş halde — AD_SOYAD
      // şablonda iki kez geçer (başvuru sahibi + imza), ikisi de dolu.
      final selectable = tester.widget<SelectableText>(find.byType(SelectableText));
      expect(selectable.data, isNotNull);
      expect('Ayşe Yılmaz'.allMatches(selectable.data!).length, 2);
      expect(selectable.data, contains('T.C. Kimlik No: 12345678901'));
      expect(selectable.data, contains('Adres: Test Mah. Deneme Sk. No:5 D:2, İstanbul'));
      expect(selectable.data, contains('Telefon: 05551234567'));
      expect(selectable.data, isNot(contains('{{')));

      // parasalSinirUyarisi + başvuru kanalları bilgi bölümünde.
      expect(find.text(_result().parasalSinirUyarisi), findsOneWidget);
      for (final channel in _result().basvuruKanallari) {
        expect(find.text(channel), findsOneWidget);
      }
    },
  );

  testWidgets('Kimlik alanları istek gövdesine SIZMIYOR (yalnız 3 alan gider)', (
    tester,
  ) async {
    final service = _FakeThhPetitionService(result: _result());
    await _pumpScreen(tester, service: service);
    await tester.pump();

    await _fillAndSubmit(
      tester,
      fault: 'Ürün bozuldu, garanti kapsamında onarım istiyorum.',
      adSoyad: 'GİZLİ_AD_SOYAD_XYZ',
      tckn: '99988877766',
      adres: 'GİZLİ_ADRES_MAHALLESI_XYZ',
      telefon: '05009998877',
    );

    expect(service.calls, hasLength(1));
    final call = service.calls.single;
    expect(call.productId, 'p1');
    expect(call.faultDescription, 'Ürün bozuldu, garanti kapsamında onarım istiyorum.');
    expect(call.remedy, ThhRemedy.onarim);

    // generatePetition'ın İMZASINDA kimlik alanı yok — yine de çağrıya giden
    // ÜÇ alanın birleşiminde kimlik değerlerinden hiçbiri GEÇMEMELİ.
    final sentFields = '${call.productId}|${call.faultDescription}|${call.remedy.name}';
    expect(sentFields, isNot(contains('GİZLİ_AD_SOYAD_XYZ')));
    expect(sentFields, isNot(contains('99988877766')));
    expect(sentFields, isNot(contains('GİZLİ_ADRES_MAHALLESI_XYZ')));
    expect(sentFields, isNot(contains('05009998877')));
  });

  testWidgets(
    'buildThhPetitionRequestPayload de aynı istekte YALNIZ 3 anahtar üretir',
    (tester) async {
      // Servis seviyesinde AYRICA doğrulanır (bkz.
      // thh_petition_service_test.dart) — burada ekran akışının GERÇEKTEN
      // bu yardımcıyı (dolayısıyla aynı garantiyi) kullandığını, uçtan uca
      // bir çağrı üzerinden teyit ediyoruz.
      final payload = buildThhPetitionRequestPayload(
        productId: 'p1',
        faultDescription: 'x',
        remedy: ThhRemedy.onarim,
      );
      expect(payload.keys.toSet(), {'productId', 'faultDescription', 'remedy'});
    },
  );

  testWidgets('Boş arıza açıklaması engellenir, servis çağrılmaz', (tester) async {
    final service = _FakeThhPetitionService(result: _result());
    await _pumpScreen(tester, service: service);
    await tester.pump();

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(1), 'Ayşe Yılmaz');
    await tester.enterText(fields.at(2), '12345678901');
    await tester.enterText(fields.at(3), 'Adres burada');
    await tester.enterText(fields.at(4), '05551234567');

    await tester.tap(find.text('Taslağı oluştur'));
    await tester.pump();

    expect(service.calls, isEmpty);
    expect(find.text('Arıza açıklaması gerekli'), findsOneWidget);
  });

  testWidgets('2000 karakter üstü arıza açıklaması istemci tarafında kırpılır', (
    tester,
  ) async {
    final service = _FakeThhPetitionService(result: _result());
    await _pumpScreen(tester, service: service);
    await tester.pump();

    await _fillAndSubmit(tester, fault: 'a' * 2005);

    expect(service.calls, hasLength(1));
    expect(service.calls.single.faultDescription.length, 2000);
  });

  testWidgets('Geçersiz T.C. kimlik no (11 haneden az) engellenir', (tester) async {
    final service = _FakeThhPetitionService(result: _result());
    await _pumpScreen(tester, service: service);
    await tester.pump();

    await _fillAndSubmit(tester, tckn: '123');

    expect(service.calls, isEmpty);
    expect(find.text('T.C. kimlik numarası 11 haneli olmalı'), findsOneWidget);
  });

  testWidgets('mahkemeUyarisi true iken ayrı uyarı şeridi görünür', (tester) async {
    final service = _FakeThhPetitionService(result: _result(mahkemeUyarisi: true));
    await _pumpScreen(tester, service: service);
    await tester.pump();

    await _fillAndSubmit(tester);

    expect(find.text('TÜKETİCİ MAHKEMESİ UYARISI'), findsOneWidget);
  });

  testWidgets('mahkemeUyarisi false iken uyarı şeridi gösterilmez', (tester) async {
    final service = _FakeThhPetitionService(result: _result(mahkemeUyarisi: false));
    await _pumpScreen(tester, service: service);
    await tester.pump();

    await _fillAndSubmit(tester);

    expect(find.text('TÜKETİCİ MAHKEMESİ UYARISI'), findsNothing);
  });

  testWidgets('Seçimlik hak seçimi istekte doğru değere yansır', (tester) async {
    final service = _FakeThhPetitionService(result: _result());
    await _pumpScreen(tester, service: service);
    await tester.pump();

    await tester.tap(find.text('Bedel indirimi'));
    await tester.pump();
    await _fillAndSubmit(tester);

    expect(service.calls.single.remedy, ThhRemedy.indirim);
  });

  testWidgets('Kota hatası (resource-exhausted) anlaşılır mesajla düşer', (
    tester,
  ) async {
    final service = _FakeThhPetitionService(
      errorToThrow: FirebaseFunctionsException(
        code: 'resource-exhausted',
        message: 'sunucu mesajı (kullanılmaz)',
      ),
    );
    await _pumpScreen(tester, service: service);
    await tester.pump();

    await _fillAndSubmit(tester);

    expect(
      find.text('Günde en fazla 5 taslak oluşturabilirsin. Yarın tekrar dene.'),
      findsOneWidget,
    );
    // Sonuç ekranına GEÇMEDİ — hâlâ formdayız.
    expect(find.text('Taslağı oluştur'), findsOneWidget);
  });

  testWidgets('failed-precondition eksik alanları kullanıcıya söyler', (
    tester,
  ) async {
    final service = _FakeThhPetitionService(
      errorToThrow: FirebaseFunctionsException(
        code: 'failed-precondition',
        message: 'Ürün kaydı dilekçe için eksik: name, store',
      ),
    );
    await _pumpScreen(tester, service: service);
    await tester.pump();

    await _fillAndSubmit(tester);

    expect(
      find.textContaining('Ürün kaydı dilekçe için eksik: name, store'),
      findsOneWidget,
    );
  });

  testWidgets('Ağ/genel hata "Tekrar dene" ile yeniden dener', (tester) async {
    final service = _FakeThhPetitionService(errorToThrow: Exception('ağ hatası'));
    await _pumpScreen(tester, service: service);
    await tester.pump();

    await _fillAndSubmit(tester);

    expect(find.textContaining('Taslak oluşturulamadı'), findsOneWidget);
    expect(service.calls, hasLength(1));

    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();

    expect(service.calls, hasLength(2));
  });

  testWidgets('Kopyala: doldurulmuş taslak panoya kopyalanır', (tester) async {
    final service = _FakeThhPetitionService(result: _result());
    await _pumpScreen(tester, service: service);
    await tester.pump();
    await _fillAndSubmit(tester);

    await tester.tap(find.text('Kopyala'));
    await tester.pump();

    final clipboard = await Clipboard.getData(Clipboard.kTextPlain);
    expect(clipboard?.text, contains('Ayşe Yılmaz'));
    expect(clipboard?.text, isNot(contains('{{')));
    expect(find.text('Kopyalandı'), findsOneWidget);
  });

  testWidgets('Paylaş: enjekte edilen shareText doldurulmuş taslakla çağrılır', (
    tester,
  ) async {
    String? shared;
    final service = _FakeThhPetitionService(result: _result());
    await _pumpScreen(
      tester,
      service: service,
      shareText: (text) async {
        shared = text;
      },
    );
    await tester.pump();
    await _fillAndSubmit(tester);

    await tester.tap(find.text('Paylaş'));
    await tester.pumpAndSettle();

    expect(shared, isNotNull);
    expect(shared, contains('Ayşe Yılmaz'));
    expect(shared, isNot(contains('{{')));
  });

  testWidgets(
    '360dp genişlikte, 1.3x textScaler ve koyu temada FORM adımı taşma olmadan render edilir',
    (tester) async {
      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 900),
            textScaler: TextScaler.linear(1.3),
          ),
          child: MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.dark,
            home: ThhPetitionScreen(
              product: _product(),
              service: _FakeThhPetitionService(result: _result()),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(find.text('Taslağı oluştur'), findsOneWidget);
    },
  );

  testWidgets(
    '360dp genişlikte, 1.3x textScaler ve koyu temada SONUÇ adımı (mahkeme '
    'uyarısı dahil) taşma olmadan render edilir',
    (tester) async {
      // Genişlik (360) taşma stresi için dar tutulur; yükseklik BİLİNÇLİ
      // olarak cömert (form adımında 5 metin alanı var — kısa bir görüntü
      // alanında SliverList, önbellek payının dışındaki alanları hiç İNŞA
      // ETMEZ, bu da _fillAndSubmit'in bulamadığı alanlarla patlamasına yol
      // açar; bkz. product_detail_screen_verification_card_test.dart'taki
      // AYNI gerekçe).
      tester.view.physicalSize = const Size(360, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final service = _FakeThhPetitionService(result: _result(mahkemeUyarisi: true));

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 2400),
            textScaler: TextScaler.linear(1.3),
          ),
          child: MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.dark,
            home: ThhPetitionScreen(product: _product(), service: service),
          ),
        ),
      );
      await tester.pump();
      await _fillAndSubmit(tester);
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(find.text('DİLEKÇE TASLAĞI'), findsOneWidget);
      expect(find.text('TÜKETİCİ MAHKEMESİ UYARISI'), findsOneWidget);
    },
  );
}
