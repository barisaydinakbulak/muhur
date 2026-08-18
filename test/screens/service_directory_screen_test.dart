import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/data/turkey_districts.dart';
import 'package:muhur/l10n/generated/app_localizations.dart';
import 'package:muhur/screens/service_directory_screen.dart';
import 'package:muhur/services/device_location_service.dart';
import 'package:muhur/services/nearby_services_service.dart';
import 'package:muhur/services/service_links_service.dart';
import 'package:muhur/theme/app_theme.dart';

/// [ServiceDirectoryScreen]'in uçtan uca davranışını, GERÇEK AĞ ÇAĞRISI
/// OLMADAN doğrular — [NearbyServicesService] arayüzü sahteyle değiştirilir
/// (bkz. `thh_petition_screen_test.dart`daki aynı desen). [ServiceLinksService
/// .instance] bu dosyanın İZOLESİNDE `loadFromEntries` ile sabitlenir — gerçek
/// `assets/data/service_links.json`a bağımlı DEĞİLDİR. Aynı şekilde
/// [TurkeyDistrictsRepository.instance] `loadFromEntries` ile küçük, sabit
/// bir il/ilçe kümesine sabitlenir — gerçek 81 illik asset'e BAĞIMLI DEĞİLDİR
/// (bkz. "Konumuma göre sırala" grubu).
///
/// KRİTİK test: `whatsapp` alanı dolu ama `whatsappVerified` YOKSA WhatsApp
/// düğmesi kesinlikle görünmemeli (yanlış numaraya yönlendirme riski) — bkz.
/// aşağıdaki ilk grup.
class _CapturedSearch {
  final String brand;
  final String city;
  final double? lat;
  final double? lng;
  const _CapturedSearch({
    required this.brand,
    required this.city,
    this.lat,
    this.lng,
  });
}

/// [DeviceLocationService] sahtesi — "Konumuma göre sırala" testlerinde
/// GERÇEK GPS/izin diyaloğu OLMADAN [LocationRequestResult] enjekte eder.
/// [results] her `requestLocation()` çağrısında sırayla tüketilir (tek
/// eleman verilirse her çağrı AYNI sonucu döner) — kullanıcının kapatıp
/// tekrar açması gibi ART ARDA farklı sonuçlar gerektiren senaryolar için.
class _FakeDeviceLocationService implements DeviceLocationService {
  final List<LocationRequestResult> results;
  int _index = 0;
  int requestCount = 0;
  int openSettingsCount = 0;

  _FakeDeviceLocationService(this.results);

  @override
  Future<LocationRequestResult> requestLocation() async {
    requestCount++;
    final result =
        results[_index < results.length ? _index : results.length - 1];
    if (_index < results.length - 1) _index++;
    return result;
  }

  @override
  Future<void> openAppSettings() async {
    openSettingsCount++;
  }
}

/// [TurkeyDistrictsRepository] test kümesi — 81 illik gerçek asset yerine.
/// Yalnız testlerin kullandığı 3 il, birkaç ilçeyle.
List<TurkeyProvinceDistricts> _testProvinces() => const [
  TurkeyProvinceDistricts(
    province: 'İzmir',
    slug: 'izmir',
    districts: [
      TurkeyDistrictCenter(name: 'Konak', lat: 38.4237, lng: 27.1428),
      TurkeyDistrictCenter(name: 'Merkez', lat: 38.42, lng: 27.14),
    ],
  ),
  TurkeyProvinceDistricts(
    province: 'İstanbul',
    slug: 'istanbul',
    districts: [
      TurkeyDistrictCenter(name: 'Kadıköy', lat: 40.9833, lng: 29.0333),
      TurkeyDistrictCenter(name: 'Beşiktaş', lat: 41.0422, lng: 29.0067),
    ],
  ),
  // Bilerek "Merkez" adlı ilçesi OLMAYAN il — referenceCenterFor'ın listede
  // TANIMLI İLK ilçeye düşme davranışını (bkz. turkey_districts.dart) test
  // etmek için.
  TurkeyProvinceDistricts(
    province: 'Adana',
    slug: 'adana',
    districts: [
      TurkeyDistrictCenter(name: 'Seyhan', lat: 37.0, lng: 35.3213),
      TurkeyDistrictCenter(name: 'Yüreğir', lat: 36.99, lng: 35.36),
    ],
  ),
];

class _FakeNearbyServicesService implements NearbyServicesService {
  final NearbyServicesResponse? result;
  final Object? errorToThrow;

  /// Verilirse `search()` bu tamamlanana kadar ASILI kalır — yalnız
  /// "arama sürüyor" spinner testinde kullanılır (bkz. o testteki gerekçe:
  /// gecikmesiz sahte Future'lar spinner'ı hiçbir pump'ta YAKALANAMAYACAK
  /// kadar hızlı geçer).
  final Completer<void>? gate;

  final List<_CapturedSearch> calls = [];

  _FakeNearbyServicesService({this.result, this.errorToThrow, this.gate});

  @override
  Future<NearbyServicesResponse> search({
    required String brand,
    required String city,
    double? lat,
    double? lng,
  }) async {
    calls.add(_CapturedSearch(brand: brand, city: city, lat: lat, lng: lng));
    if (gate != null) await gate!.future;
    final error = errorToThrow;
    if (error != null) throw error;
    return result!;
  }
}

NearbyServicesResponse _response({
  List<NearbyServiceResult>? results,
  String attribution = 'Sonuçlar Google tarafından sağlanmaktadır.',
}) {
  return NearbyServicesResponse(
    results:
        results ??
        const [
          NearbyServiceResult(
            name: 'Aksoy Elektronik Servis',
            address: 'Alsancak Mah. No:12, İzmir',
            phone: '0232 444 11 22',
            mapsUrl: 'https://maps.google.com/?q=aksoy',
          ),
        ],
    attribution: attribution,
  );
}

Future<void> _pumpScreen(
  WidgetTester tester, {
  required String brand,
  NearbyServicesService? nearbyServicesService,
  Future<bool> Function(Uri uri)? openExternalLink,
  Future<String?> Function()? loadLastCity,
  Future<void> Function(String city)? saveLastCity,
  DeviceLocationService? deviceLocationService,
  TurkeyDistrictsRepository? turkeyDistrictsRepository,
  ThemeData? theme,
  Size size = const Size(400, 1700),
}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  return tester.pumpWidget(
    MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: theme ?? AppTheme.light,
      home: ServiceDirectoryScreen(
        brand: brand,
        nearbyServicesService: nearbyServicesService,
        openExternalLink: openExternalLink,
        loadLastCity: loadLastCity ?? () async => null,
        saveLastCity: saveLastCity ?? (_) async {},
        deviceLocationService: deviceLocationService,
        turkeyDistrictsRepository: turkeyDistrictsRepository,
      ),
    ),
  );
}

/// Şehir seçici alt sayfasını açıp [city]'yi seçer (tap + pumpAndSettle —
/// sheet'in giriş/çıkış animasyonu SONLU, `pumpAndSettle` burada güvenli).
///
/// Seçmeden ÖNCE arama kutusuna [city] yazılır: 81 illik `ListView.builder`
/// yalnız görünür + önbellek payındaki öğeleri İNŞA EDER — listede aşağıda
/// kalan bir il (ör. İzmir, 41. sırada) filtrelenmeden `find.byKey` ile
/// asla BULUNAMAZ (bkz. product_detail_screen_verification_card_test.dart'taki
/// aynı sınıf hata). Filtre gerçek kullanıcı akışını da yansıtır.
/// "Yakındaki servisler" bölümü VARSAYILAN KAPALI gelir (bkz.
/// service_directory_screen.dart'taki gerekçe) — şehir alanına dokunmadan
/// önce bölüm zaten açık değilse açar.
Future<void> _expandNearby(WidgetTester tester) async {
  if (find
      .byKey(const Key('serviceDirectoryCityField'))
      .evaluate()
      .isNotEmpty) {
    return;
  }
  await tester.tap(find.byKey(const Key('serviceDirectoryNearbyToggle')));
  await tester.pumpAndSettle();
}

Future<void> _pickCity(WidgetTester tester, String city) async {
  await _expandNearby(tester);
  await tester.tap(find.byKey(const Key('serviceDirectoryCityField')));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField), city);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key('cityOption_$city')));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    ServiceLinksService.instance.loadFromEntries(const [
      ServiceLinkEntry(
        brand: 'LG',
        brandNormalized: 'lg',
        serviceUrl: 'https://www.lg.com/tr/destek/garanti/',
        phone: '444 6 543',
        verifiedAt: '2026-08-17',
        whatsapp: '905309186543',
        // whatsappVerified BİLİNÇLİ OLARAK verilmedi -> false'a düşer.
      ),
      ServiceLinkEntry(
        brand: 'Dyson',
        brandNormalized: 'dyson',
        serviceUrl: 'https://www.dyson.com.tr/destek/',
        phone: '0850 532 11 44',
        verifiedAt: '2026-08-17',
        whatsapp: '905305321144',
        whatsappVerified: true,
      ),
      ServiceLinkEntry(
        brand: 'Bosch',
        brandNormalized: 'bosch',
        serviceUrl: 'https://www.bosch-homecomfort.com/tr/servis/',
        phone: '',
        verifiedAt: '2026-08-17',
      ),
    ]);
  });

  group('Marka resmî destek kartı', () {
    testWidgets(
      'KRİTİK: whatsapp alanı var ama whatsappVerified yok → WhatsApp düğmesi görünmez',
      (tester) async {
        await _pumpScreen(tester, brand: 'LG');
        await tester.pump();

        expect(
          find.byKey(const Key('serviceDirectoryOfficialCallButton')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('serviceDirectoryOfficialWhatsappButton')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'whatsappVerified true olan markada WhatsApp düğmesi görünür ve doğru wa.me linkini üretir',
      (tester) async {
        Uri? opened;
        await _pumpScreen(
          tester,
          brand: 'Dyson',
          openExternalLink: (uri) async {
            opened = uri;
            return true;
          },
        );
        await tester.pump();

        expect(
          find.byKey(const Key('serviceDirectoryOfficialWhatsappButton')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('serviceDirectoryOfficialWhatsappButton')),
        );
        await tester.pumpAndSettle();

        expect(opened, Uri.parse('https://wa.me/905305321144'));
      },
    );

    testWidgets(
      'ARA düğmesi numaradaki boşlukları temizleyip tel: bağlantısı üretir',
      (tester) async {
        Uri? opened;
        await _pumpScreen(
          tester,
          brand: 'LG',
          openExternalLink: (uri) async {
            opened = uri;
            return true;
          },
        );
        await tester.pump();

        await tester.tap(
          find.byKey(const Key('serviceDirectoryOfficialCallButton')),
        );
        await tester.pumpAndSettle();

        expect(opened, Uri(scheme: 'tel', path: '4446543'));
      },
    );

    testWidgets(
      'Telefonu boş olan markada destek kartı doğru mesajı gösterir, düğme yok',
      (tester) async {
        await _pumpScreen(tester, brand: 'Bosch');
        await tester.pump();

        expect(
          find.text('Bu marka için kayıtlı destek hattı yok.'),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('serviceDirectoryOfficialCallButton')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('serviceDirectoryOfficialWhatsappButton')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Tabloda hiç olmayan markada da aynı "kayıtlı hat yok" mesajı gösterilir',
      (tester) async {
        await _pumpScreen(tester, brand: 'BilinmeyenMarka');
        await tester.pump();

        expect(
          find.text('Bu marka için kayıtlı destek hattı yok.'),
          findsOneWidget,
        );
      },
    );
  });

  group('Yakındaki servisler — varsayılan kapalı bölüm', () {
    testWidgets(
      'Bölüm başlangıçta kapalıdır: şehir alanı ve uyarı şeridi görünmez, '
      'başlıkta "yetkili" GEÇMEZ',
      (tester) async {
        await _pumpScreen(tester, brand: 'LG');
        await tester.pump();

        expect(
          find.byKey(const Key('serviceDirectoryCityField')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('serviceDirectoryWarningBanner')),
          findsNothing,
        );
        // Nearby başlığı KENDİSİ "yetkili" içermemeli (sayfanın başka
        // yerinde -bölüm 1'in resmî bağlantısında- geçmesi sorun DEĞİL,
        // yalnız arama-sonucu bölümünün başlığı bunu ima ETMEMELİ).
        const nearbyLabel = 'YAKINDAKİ SERVİSLER (ARAMA SONUCU)';
        expect(nearbyLabel.toLowerCase().contains('yetkili'), isFalse);
        expect(find.text(nearbyLabel), findsOneWidget);
      },
    );

    testWidgets(
      'Bölüme dokununca açılır: şehir alanı ve uyarı şeridi (kalın/ikonlu) görünür',
      (tester) async {
        await _pumpScreen(tester, brand: 'LG');
        await tester.pump();

        await tester.tap(find.byKey(const Key('serviceDirectoryNearbyToggle')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('serviceDirectoryCityField')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('serviceDirectoryWarningBanner')),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
      },
    );
  });

  group('Yakındaki servisler — şehir seçimi', () {
    testWidgets('Şehir seçilmeden nearbyServices sorgusu yapılmaz', (
      tester,
    ) async {
      final service = _FakeNearbyServicesService(result: _response());
      await _pumpScreen(tester, brand: 'LG', nearbyServicesService: service);
      await tester.pump();
      await _expandNearby(tester);

      expect(service.calls, isEmpty);
      expect(
        find.text('Sonuçları görmek için bir şehir seçin.'),
        findsOneWidget,
      );
    });

    testWidgets(
      'Uyarı şeridi şehir seçilmeden önce de görünür (bölüm açıkken)',
      (tester) async {
        await _pumpScreen(tester, brand: 'LG');
        await tester.pump();
        await _expandNearby(tester);

        expect(
          find.byKey(const Key('serviceDirectoryWarningBanner')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Şehir seçilince doğru brand/city ile sorgu yapılır; sonuçlar + attribution gösterilir; '
      'uyarı şeridi sonuç listesinin ÜSTÜNDE kalır',
      (tester) async {
        final service = _FakeNearbyServicesService(result: _response());
        await _pumpScreen(tester, brand: 'LG', nearbyServicesService: service);
        await tester.pump();

        await _pickCity(tester, 'İzmir');

        expect(service.calls, hasLength(1));
        expect(service.calls.single.brand, 'LG');
        expect(service.calls.single.city, 'İzmir');

        expect(find.text('Aksoy Elektronik Servis'), findsOneWidget);
        expect(
          find.text('Sonuçlar Google tarafından sağlanmaktadır.'),
          findsOneWidget,
        );

        final bannerY = tester
            .getTopLeft(find.byKey(const Key('serviceDirectoryWarningBanner')))
            .dy;
        final resultY = tester
            .getTopLeft(find.text('Aksoy Elektronik Servis'))
            .dy;
        expect(bannerY, lessThan(resultY));
      },
    );

    testWidgets(
      'Sonuç kartındaki Ara ve Haritada aç düğmeleri doğru bağlantıları açar',
      (tester) async {
        final captured = <Uri>[];
        final service = _FakeNearbyServicesService(result: _response());
        await _pumpScreen(
          tester,
          brand: 'LG',
          nearbyServicesService: service,
          openExternalLink: (uri) async {
            captured.add(uri);
            return true;
          },
        );
        await tester.pump();
        await _pickCity(tester, 'İzmir');

        await tester.tap(
          find.byKey(const Key('resultCallButton_Aksoy Elektronik Servis')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('resultMapsButton_Aksoy Elektronik Servis')),
        );
        await tester.pumpAndSettle();

        expect(captured, [
          Uri(scheme: 'tel', path: '02324441122'),
          Uri.parse('https://maps.google.com/?q=aksoy'),
        ]);
      },
    );

    testWidgets(
      'Sonuç telefonu null ise o kartta Ara düğmesi yok, yalnız Haritada aç var',
      (tester) async {
        final service = _FakeNearbyServicesService(
          result: _response(
            results: const [
              NearbyServiceResult(
                name: 'Telefonsuz Servis',
                address: 'Bir adres',
                phone: null,
                mapsUrl: 'https://maps.google.com/?q=x',
              ),
            ],
          ),
        );
        await _pumpScreen(tester, brand: 'LG', nearbyServicesService: service);
        await tester.pump();
        await _pickCity(tester, 'İzmir');

        expect(
          find.byKey(const Key('resultCallButton_Telefonsuz Servis')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('resultMapsButton_Telefonsuz Servis')),
          findsOneWidget,
        );
      },
    );

    testWidgets('Sonuç boşsa "bu şehirde sonuç bulunamadı" gösterilir', (
      tester,
    ) async {
      final service = _FakeNearbyServicesService(
        result: _response(results: const []),
      );
      await _pumpScreen(tester, brand: 'LG', nearbyServicesService: service);
      await tester.pump();
      await _pickCity(tester, 'İzmir');

      expect(find.text('Bu şehirde sonuç bulunamadı.'), findsOneWidget);
    });

    testWidgets(
      'Arama sürerken yükleme göstergesi görünür, tamamlanınca sonuçlar gelir',
      (tester) async {
        final gate = Completer<void>();
        final service = _FakeNearbyServicesService(
          result: _response(),
          gate: gate,
        );
        await _pumpScreen(tester, brand: 'LG', nearbyServicesService: service);
        await tester.pump();
        await _expandNearby(tester);

        await tester.tap(find.byKey(const Key('serviceDirectoryCityField')));
        await tester.pumpAndSettle();
        // Filtrelemeden İzmir (81 illik lazy listede 41. sırada) inşa
        // edilmez — bkz. _pickCity'deki aynı gerekçe.
        await tester.enterText(find.byType(TextField), 'İzmir');
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('cityOption_İzmir')));
        // BİLİNÇLİ: pumpAndSettle YOK — CircularProgressIndicator sonsuz
        // animasyonlu, gate tamamlanana kadar pumpAndSettle SONSUZA dek bekler.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.text('Aksoy Elektronik Servis'), findsNothing);

        gate.complete();
        await tester.pumpAndSettle();

        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.text('Aksoy Elektronik Servis'), findsOneWidget);
      },
    );

    testWidgets(
      'Son seçilen şehir hatırlanıyorsa açılışta otomatik arama yapılır',
      (tester) async {
        final service = _FakeNearbyServicesService(result: _response());
        await _pumpScreen(
          tester,
          brand: 'LG',
          nearbyServicesService: service,
          loadLastCity: () async => 'İzmir',
        );
        await tester.pumpAndSettle();

        expect(service.calls, hasLength(1));
        expect(service.calls.single.city, 'İzmir');
        expect(find.text('İzmir'), findsWidgets);
        expect(find.text('Aksoy Elektronik Servis'), findsOneWidget);
      },
    );

    testWidgets('Şehir elle seçilince saveLastCity çağrılır', (tester) async {
      String? saved;
      final service = _FakeNearbyServicesService(result: _response());
      await _pumpScreen(
        tester,
        brand: 'LG',
        nearbyServicesService: service,
        saveLastCity: (city) async => saved = city,
      );
      await tester.pump();

      await _pickCity(tester, 'İzmir');
      await tester.pump();

      expect(saved, 'İzmir');
    });

    testWidgets('Şehir seçici arama kutusu listeyi filtreler', (tester) async {
      await _pumpScreen(tester, brand: 'LG');
      await tester.pump();
      await _expandNearby(tester);

      await tester.tap(find.byKey(const Key('serviceDirectoryCityField')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('cityOption_Ankara')), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'ista');
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('cityOption_İstanbul')), findsOneWidget);
      expect(find.byKey(const Key('cityOption_Ankara')), findsNothing);
    });
  });

  group('Hata durumları', () {
    testWidgets(
      'Kota hatası (resource-exhausted) anlaşılır mesajla düşer ve tekrar dene çalışır',
      (tester) async {
        final service = _FakeNearbyServicesService(
          errorToThrow: FirebaseFunctionsException(
            code: 'resource-exhausted',
            message: 'sunucu mesajı (kullanılmaz)',
          ),
        );
        await _pumpScreen(tester, brand: 'LG', nearbyServicesService: service);
        await tester.pump();
        await _pickCity(tester, 'İzmir');

        expect(
          find.text(
            'Servis sorgusu kotası bugünlük doldu. Lütfen daha sonra tekrar deneyin.',
          ),
          findsOneWidget,
        );

        await tester.tap(find.text('Tekrar dene'));
        await tester.pumpAndSettle();

        expect(service.calls, hasLength(2));
      },
    );

    testWidgets('Yapılandırma hatası (internal) anlaşılır mesajla düşer', (
      tester,
    ) async {
      final service = _FakeNearbyServicesService(
        errorToThrow: FirebaseFunctionsException(
          code: 'internal',
          message: 'x',
        ),
      );
      await _pumpScreen(tester, brand: 'LG', nearbyServicesService: service);
      await tester.pump();
      await _pickCity(tester, 'İzmir');

      expect(
        find.text(
          'Bu arama şu anda bir yapılandırma sorunu nedeniyle kullanılamıyor. '
          'Lütfen daha sonra tekrar deneyin.',
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'Ağ/genel hata (ör. fonksiyon henüz deploy edilmemiş — not-found) genel mesajla düşer, çökmez',
      (tester) async {
        final service = _FakeNearbyServicesService(
          errorToThrow: FirebaseFunctionsException(
            code: 'not-found',
            message: 'x',
          ),
        );
        await _pumpScreen(tester, brand: 'LG', nearbyServicesService: service);
        await tester.pump();
        await _pickCity(tester, 'İzmir');

        expect(tester.takeException(), isNull);
        expect(
          find.text(
            'Yakındaki servisler getirilemedi. Bağlantınızı kontrol edip tekrar deneyin.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('Düz Exception da genel ağ hatası mesajına düşer, çökmez', (
      tester,
    ) async {
      final service = _FakeNearbyServicesService(
        errorToThrow: Exception('ağ hatası'),
      );
      await _pumpScreen(tester, brand: 'LG', nearbyServicesService: service);
      await tester.pump();
      await _pickCity(tester, 'İzmir');

      expect(tester.takeException(), isNull);
      expect(
        find.text(
          'Yakındaki servisler getirilemedi. Bağlantınızı kontrol edip tekrar deneyin.',
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'Bağlantı açma başarısız dönerse (openExternalLink false) SnackBar gösterilir',
      (tester) async {
        await _pumpScreen(
          tester,
          brand: 'LG',
          openExternalLink: (uri) async => false,
        );
        await tester.pump();

        await tester.tap(
          find.byKey(const Key('serviceDirectoryOfficialCallButton')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Açılamadı'), findsOneWidget);
      },
    );
  });

  group('Markanın resmî listesi (alt bağlantı)', () {
    testWidgets('Eşleşen markada resmî serviceUrl açılır', (tester) async {
      Uri? opened;
      await _pumpScreen(
        tester,
        brand: 'LG',
        openExternalLink: (uri) async {
          opened = uri;
          return true;
        },
      );
      await tester.pump();

      expect(find.text('LG yetkili servis sayfası'), findsOneWidget);
      await tester.tap(
        find.byKey(const Key('serviceDirectoryOfficialLinkRow')),
      );
      await tester.pumpAndSettle();

      expect(opened, Uri.parse('https://www.lg.com/tr/destek/garanti/'));
    });

    testWidgets('Eşleşmeyen markada Google aramasına düşer', (tester) async {
      Uri? opened;
      await _pumpScreen(
        tester,
        brand: 'Beko',
        openExternalLink: (uri) async {
          opened = uri;
          return true;
        },
      );
      await tester.pump();

      expect(find.text('Beko yetkili servisini ara'), findsOneWidget);
      await tester.tap(
        find.byKey(const Key('serviceDirectoryOfficialLinkRow')),
      );
      await tester.pumpAndSettle();

      expect(
        opened,
        Uri.parse('https://www.google.com/search?q=Beko+yetkili+servis'),
      );
    });
  });

  group('Bölüm 1 — yetkili servis bulucu eylemi (serviceFinderTemplate)', () {
    setUp(() {
      // setUp() (dosyanın en üstü) LG/Dyson/Bosch'u YÜKLER; bu iç setUp
      // İkincisi çalışıp listeyi Arçelik'e (kalıplı) DEĞİŞTİRİR — testWidgets
      // her ikisini de sırayla (dıştan içe) çalıştırır.
      ServiceLinksService.instance.loadFromEntries(const [
        ServiceLinkEntry(
          brand: 'Arçelik',
          brandNormalized: 'arcelik',
          serviceUrl: 'https://www.arcelik.com.tr/tr/iletisim',
          phone: '0850 210 0888',
          verifiedAt: '2026-08-17',
          serviceFinderTemplate:
              'https://www.arcelik.com.tr/{sehir}-yetkili-servis',
          sehirBicimi: 'slug',
        ),
      ]);
    });

    testWidgets(
      'Şehir henüz seçilmediğinde birincil eylem yerine "Şehir seç" yönlendirmesi görünür',
      (tester) async {
        await _pumpScreen(tester, brand: 'Arçelik');
        await tester.pump();

        expect(
          find.byKey(const Key('serviceDirectoryFinderPickCityButton')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('serviceDirectoryFinderButton')),
          findsNothing,
        );
        expect(find.text('Şehir seç'), findsWidgets);
      },
    );

    testWidgets(
      'Şehir seçiliyken (Arçelik/İstanbul) doğru tam adresle harici tarayıcı açılır',
      (tester) async {
        Uri? opened;
        final service = _FakeNearbyServicesService(result: _response());
        await _pumpScreen(
          tester,
          brand: 'Arçelik',
          nearbyServicesService: service,
          openExternalLink: (uri) async {
            opened = uri;
            return true;
          },
        );
        await tester.pump();

        // "Şehir seç" yönlendirmesi -> mevcut şehir seçiciyi açar.
        await tester.tap(
          find.byKey(const Key('serviceDirectoryFinderPickCityButton')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'İstanbul');
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('cityOption_İstanbul')));
        await tester.pumpAndSettle();
        // İstanbul artık ilçe alt-sayfasına düşer (bkz. yaka gruplaması) —
        // ilçe belirtmeden "Tüm İstanbul" ile devam ediyoruz, davranış bu
        // testte İSTANBUL DEĞİŞMEDEN önceki gibi kalmalı (bkz. aşağıdaki
        // saf "İstanbul" slug beklentisi).
        await tester.tap(find.byKey(const Key('districtOption_wholeCity')));
        await tester.pumpAndSettle();

        // Şehir seçilince birincil eylem görünür, doğru etiketi taşır.
        expect(
          find.byKey(const Key('serviceDirectoryFinderButton')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('serviceDirectoryFinderPickCityButton')),
          findsNothing,
        );
        expect(
          find.text('Arçelik yetkili servisleri — İstanbul'),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('serviceDirectoryFinderButton')));
        await tester.pumpAndSettle();

        expect(
          opened,
          Uri.parse('https://www.arcelik.com.tr/istanbul-yetkili-servis'),
        );
      },
    );
  });

  group('Bölüm 1 — kalıbı OLMAYAN markada eski davranış korunur', () {
    testWidgets(
      'serviceFinderTemplate yoksa (LG) birincil bulucu eylemi hiç render edilmez, '
      'genel serviceUrl bağlantısı olduğu gibi kalır',
      (tester) async {
        await _pumpScreen(tester, brand: 'LG');
        await tester.pump();

        expect(
          find.byKey(const Key('serviceDirectoryFinderButton')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('serviceDirectoryFinderPickCityButton')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('serviceDirectoryOfficialLinkRow')),
          findsOneWidget,
        );
        expect(find.text('LG yetkili servis sayfası'), findsOneWidget);
      },
    );
  });

  testWidgets(
    '360dp genişlikte, 1.3x textScaler, koyu temada, uzun marka adı + uzun adresle taşma olmadan render edilir',
    (tester) async {
      const longBrand =
          'Çok Uzun Bir Marka Adı Anonim Şirketi Elektronik Sanayi';
      ServiceLinksService.instance.loadFromEntries(const [
        ServiceLinkEntry(
          brand: longBrand,
          brandNormalized:
              'cok uzun bir marka adi anonim sirketi elektronik sanayi',
          serviceUrl: 'https://example.com/servis',
          phone: '0850 532 11 44',
          verifiedAt: '2026-08-17',
          whatsapp: '905305321144',
          whatsappVerified: true,
        ),
      ]);
      final service = _FakeNearbyServicesService(
        result: _response(
          results: const [
            NearbyServiceResult(
              name:
                  'Çok Uzun İsimli Yetkili Servis ve Teknik Bakım Merkezi Ltd. Şti.',
              address:
                  'Çok Uzun Bir Mahalle Adı, Çok Uzun Bir Cadde Adı No: 123 Kat: 4 Daire: 56, '
                  'Bir İlçe / Bir Şehir',
              phone: '0850 532 11 44',
              mapsUrl: 'https://maps.google.com/?q=x',
            ),
          ],
        ),
      );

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
            home: ServiceDirectoryScreen(
              brand: longBrand,
              nearbyServicesService: service,
              loadLastCity: () async => 'İstanbul',
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
    },
  );

  group('İstanbul ilçe seçimi (Anadolu/Avrupa yakası gruplama)', () {
    testWidgets(
      'İstanbul seçilince ilçeler yakaya göre iki başlık altında gösterilir',
      (tester) async {
        await _pumpScreen(tester, brand: 'LG');
        await tester.pump();
        await _expandNearby(tester);

        await tester.tap(find.byKey(const Key('serviceDirectoryCityField')));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'İstanbul');
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('cityOption_İstanbul')));
        await tester.pumpAndSettle();

        expect(find.text('Anadolu Yakası'), findsOneWidget);
        expect(find.text('Avrupa Yakası'), findsOneWidget);
        expect(find.byKey(const Key('districtOption_Kadıköy')), findsOneWidget);
        // "Tüm İstanbul" seçeneği ilçe belirtmeden devam etmeyi sağlar —
        // ilçe seçimi ZORUNLU değil.
        expect(
          find.byKey(const Key('districtOption_wholeCity')),
          findsOneWidget,
        );

        // Liste (39 ilçe) `ListView`'in görünür alanı + önbellek payı
        // DIŞINDAKİ öğeleri inşa ETMEZ — Avrupa yakasının aşağıdaki bir
        // ilçesini görmek için arama kutusuyla filtrelemek gerekiyor (bkz.
        // il seçicideki aynı desenin gerekçesi, bu dosyanın başındaki
        // `_pickCity` dokümanı). Filtrelenince Anadolu grubu boşalır (başlığı
        // KAYBOLUR), Avrupa grubu/başlığı kalır — gruplamanın filtreyle de
        // doğru çalıştığını kanıtlar.
        await tester.enterText(find.byType(TextField), 'Beşiktaş');
        await tester.pumpAndSettle();

        expect(find.text('Anadolu Yakası'), findsNothing);
        expect(find.text('Avrupa Yakası'), findsOneWidget);
        expect(
          find.byKey(const Key('districtOption_Beşiktaş')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Bir ilçe seçilince arama şehir+ilçe birleşimiyle yapılır, şehir '
      'alanında da ikisi birden gösterilir',
      (tester) async {
        final service = _FakeNearbyServicesService(result: _response());
        await _pumpScreen(tester, brand: 'LG', nearbyServicesService: service);
        await tester.pump();
        await _expandNearby(tester);

        await tester.tap(find.byKey(const Key('serviceDirectoryCityField')));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'İstanbul');
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('cityOption_İstanbul')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('districtOption_Kadıköy')));
        await tester.pumpAndSettle();

        expect(service.calls, hasLength(1));
        expect(service.calls.single.city, 'İstanbul, Kadıköy');
        expect(find.text('İstanbul, Kadıköy'), findsOneWidget);
      },
    );

    testWidgets(
      '"Tüm İstanbul" seçilirse ilçe belirtilmeden yalnız il ile aranır — '
      'davranış ilçe özelliği ÖNCESİNDEKİYLE aynı',
      (tester) async {
        final service = _FakeNearbyServicesService(result: _response());
        await _pumpScreen(tester, brand: 'LG', nearbyServicesService: service);
        await tester.pump();
        await _expandNearby(tester);

        await tester.tap(find.byKey(const Key('serviceDirectoryCityField')));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'İstanbul');
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('cityOption_İstanbul')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('districtOption_wholeCity')));
        await tester.pumpAndSettle();

        expect(service.calls, hasLength(1));
        expect(service.calls.single.city, 'İstanbul');
        expect(find.text('İstanbul'), findsWidgets);
      },
    );

    testWidgets('geri düğmesi il listesine döner, başka bir il seçilebilir', (
      tester,
    ) async {
      final service = _FakeNearbyServicesService(result: _response());
      await _pumpScreen(tester, brand: 'LG', nearbyServicesService: service);
      await tester.pump();
      await _expandNearby(tester);

      await tester.tap(find.byKey(const Key('serviceDirectoryCityField')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'İstanbul');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('cityOption_İstanbul')));
      await tester.pumpAndSettle();
      expect(find.text('Anadolu Yakası'), findsOneWidget);

      await tester.tap(find.byKey(const Key('districtPickerBackButton')));
      await tester.pumpAndSettle();
      expect(find.text('Anadolu Yakası'), findsNothing);

      await tester.enterText(find.byType(TextField), 'İzmir');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('cityOption_İzmir')));
      await tester.pumpAndSettle();

      expect(service.calls, hasLength(1));
      expect(service.calls.single.city, 'İzmir');
    });

    testWidgets(
      'diğer 80 il için davranış DEĞİŞMEDİ — seçilince doğrudan kapanır, '
      'ilçe alt sayfası açılmaz',
      (tester) async {
        final service = _FakeNearbyServicesService(result: _response());
        await _pumpScreen(tester, brand: 'LG', nearbyServicesService: service);
        await tester.pump();

        await _pickCity(tester, 'İzmir');

        expect(service.calls, hasLength(1));
        expect(service.calls.single.city, 'İzmir');
        expect(find.text('Anadolu Yakası'), findsNothing);
      },
    );

    testWidgets(
      'ilçe alt sayfası koyu temada ve büyük textScaler ile taşma olmadan '
      'render edilir',
      (tester) async {
        tester.view.physicalSize = const Size(360, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        // NOT: textScaler `MaterialApp.builder` içinden (Navigator/Overlay'in
        // ÜSTÜNDE ama Localizations/Directionality'nin ALTINDA) enjekte
        // edilir — MaterialApp'i DIŞARIDAN saran bir MediaQuery ile
        // `showModalBottomSheet` etkileşimi bu ekranda güvenilir çalışmıyor
        // (sheet içeriği inşa edilmeden kalabiliyor).
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.dark,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.3)),
              child: child!,
            ),
            home: ServiceDirectoryScreen(
              brand: 'LG',
              loadLastCity: () async => null,
              saveLastCity: (_) async {},
            ),
          ),
        );
        await tester.pump();
        await _expandNearby(tester);

        await tester.tap(find.byKey(const Key('serviceDirectoryCityField')));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'İstanbul');
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('cityOption_İstanbul')));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Anadolu Yakası'), findsOneWidget);
      },
    );
  });

  group('Konumuma göre sırala', () {
    testWidgets('şehir seçilmeden ANAHTAR devre dışıdır, konum HİÇ istenmez', (
      tester,
    ) async {
      final location = _FakeDeviceLocationService(const [
        LocationRequestResult(status: LocationPermissionStatus.granted),
      ]);
      await _pumpScreen(
        tester,
        brand: 'LG',
        nearbyServicesService: _FakeNearbyServicesService(result: _response()),
        deviceLocationService: location,
      );
      await tester.pump();
      await _expandNearby(tester);

      final toggle = tester.widget<Switch>(
        find.byKey(const Key('serviceDirectoryLocationSortToggle')),
      );
      expect(toggle.onChanged, isNull);
      expect(find.text('Sıralamak için önce şehir seçin.'), findsOneWidget);

      // Devre dışı anahtara dokunmak hiçbir şey TETİKLEMEMELİ.
      await tester.tap(
        find.byKey(const Key('serviceDirectoryLocationSortToggle')),
      );
      await tester.pump();
      expect(location.requestCount, 0);
    });

    testWidgets(
      'düğmeye basılana kadar konum İSTENMEZ; basınca (izin verildiyse) '
      'gerçek GPS koordinatı gönderilir ve sonuç "km" etiketiyle görünür',
      (tester) async {
        final location = _FakeDeviceLocationService(const [
          LocationRequestResult(
            status: LocationPermissionStatus.granted,
            location: DeviceLocation(lat: 38.42, lng: 27.13),
          ),
        ]);
        final service = _FakeNearbyServicesService(
          result: _response(
            results: const [
              NearbyServiceResult(
                name: 'Aksoy Elektronik Servis',
                address: 'Alsancak Mah. No:12, İzmir',
                phone: '0232 444 11 22',
                mapsUrl: 'https://maps.google.com/?q=aksoy',
                distanceMeters: 1500,
              ),
            ],
          ),
        );
        await _pumpScreen(
          tester,
          brand: 'LG',
          nearbyServicesService: service,
          deviceLocationService: location,
        );
        await tester.pump();
        await _pickCity(tester, 'İzmir');

        // Şehir seçilince YALNIZ şehir metniyle bir arama zaten yapıldı —
        // konum HENÜZ istenmedi (düğmeye basılmadı).
        expect(location.requestCount, 0);
        expect(service.calls.last.lat, isNull);

        await tester.tap(
          find.byKey(const Key('serviceDirectoryLocationSortToggle')),
        );
        await tester.pumpAndSettle();

        expect(location.requestCount, 1);
        expect(service.calls.last.lat, 38.42);
        expect(service.calls.last.lng, 27.13);
        expect(find.text('Konumunuza göre sıralanıyor.'), findsOneWidget);
        expect(find.text('1.5 km'), findsOneWidget);
      },
    );

    testWidgets(
      'izin REDDEDİLİRSE seçili ilin merkez koordinatı fallback olarak '
      'gönderilir + ipucu metni gösterilir',
      (tester) async {
        TurkeyDistrictsRepository.instance.loadFromEntries(_testProvinces());
        final location = _FakeDeviceLocationService(const [
          LocationRequestResult(status: LocationPermissionStatus.denied),
        ]);
        final service = _FakeNearbyServicesService(result: _response());
        await _pumpScreen(
          tester,
          brand: 'LG',
          nearbyServicesService: service,
          deviceLocationService: location,
          turkeyDistrictsRepository: TurkeyDistrictsRepository.instance,
        );
        await tester.pump();
        await _pickCity(tester, 'İzmir');

        await tester.tap(
          find.byKey(const Key('serviceDirectoryLocationSortToggle')),
        );
        await tester.pumpAndSettle();

        // İzmir'de "Merkez" adlı ilçe VAR (bkz. _testProvinces) — fallback
        // onun koordinatına düşer.
        expect(service.calls.last.lat, 38.42);
        expect(service.calls.last.lng, 27.14);
        expect(
          find.text(
            'Konum izni verilmedi, İzmir, Merkez merkezine göre sıralanıyor.',
          ),
          findsOneWidget,
        );
        // Tekrar denenebilir olmalı: anahtar hâlâ açık/etkileşimli.
        final toggle = tester.widget<Switch>(
          find.byKey(const Key('serviceDirectoryLocationSortToggle')),
        );
        expect(toggle.onChanged, isNotNull);
      },
    );

    testWidgets(
      'cihazda konum servisi kapalıysa da fallback ile sıralama çalışmaya '
      'devam eder',
      (tester) async {
        TurkeyDistrictsRepository.instance.loadFromEntries(_testProvinces());
        final location = _FakeDeviceLocationService(const [
          LocationRequestResult(
            status: LocationPermissionStatus.serviceDisabled,
          ),
        ]);
        final service = _FakeNearbyServicesService(result: _response());
        await _pumpScreen(
          tester,
          brand: 'LG',
          nearbyServicesService: service,
          deviceLocationService: location,
          turkeyDistrictsRepository: TurkeyDistrictsRepository.instance,
        );
        await tester.pump();
        await _pickCity(tester, 'İzmir');

        await tester.tap(
          find.byKey(const Key('serviceDirectoryLocationSortToggle')),
        );
        await tester.pumpAndSettle();

        expect(service.calls.last.lat, isNotNull);
        expect(
          find.text(
            'Cihazda konum servisi kapalı, İzmir, Merkez merkezine göre sıralanıyor.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'kalıcı reddedilince "Ayarlara git" sunulur ve gerçekten ayarları açar',
      (tester) async {
        TurkeyDistrictsRepository.instance.loadFromEntries(_testProvinces());
        final location = _FakeDeviceLocationService(const [
          LocationRequestResult(status: LocationPermissionStatus.deniedForever),
        ]);
        final service = _FakeNearbyServicesService(result: _response());
        await _pumpScreen(
          tester,
          brand: 'LG',
          nearbyServicesService: service,
          deviceLocationService: location,
          turkeyDistrictsRepository: TurkeyDistrictsRepository.instance,
        );
        await tester.pump();
        await _pickCity(tester, 'İzmir');

        await tester.tap(
          find.byKey(const Key('serviceDirectoryLocationSortToggle')),
        );
        await tester.pumpAndSettle();

        final settingsButton = find.byKey(
          const Key('serviceDirectoryLocationOpenSettingsButton'),
        );
        expect(settingsButton, findsOneWidget);
        expect(
          find.text(
            'Konum izni kalıcı olarak reddedildi, İzmir, Merkez merkezine göre sıralanıyor.',
          ),
          findsOneWidget,
        );

        await tester.tap(settingsButton);
        await tester.pump();
        expect(location.openSettingsCount, 1);
      },
    );

    testWidgets(
      'il/ilçe referansı bulunamazsa (asset boş) sessizce kapalı kalır, '
      'çökme yok',
      (tester) async {
        // Bilerek BOŞ liste — referenceCenterFor her zaman null döner.
        TurkeyDistrictsRepository.instance.loadFromEntries(const []);
        final location = _FakeDeviceLocationService(const [
          LocationRequestResult(status: LocationPermissionStatus.denied),
        ]);
        final service = _FakeNearbyServicesService(result: _response());
        await _pumpScreen(
          tester,
          brand: 'LG',
          nearbyServicesService: service,
          deviceLocationService: location,
          turkeyDistrictsRepository: TurkeyDistrictsRepository.instance,
        );
        await tester.pump();
        await _pickCity(tester, 'İzmir');

        await tester.tap(
          find.byKey(const Key('serviceDirectoryLocationSortToggle')),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(service.calls.last.lat, isNull);
        final toggle = tester.widget<Switch>(
          find.byKey(const Key('serviceDirectoryLocationSortToggle')),
        );
        // Referans yoksa anahtar "açık" GÖRÜNMEZ — konum sıralaması fiilen
        // kapalı.
        expect(toggle.value, isFalse);
      },
    );

    testWidgets(
      'anahtarı kapatınca konum sunucuya GÖNDERİLMEZ (eski davranışa döner)',
      (tester) async {
        TurkeyDistrictsRepository.instance.loadFromEntries(_testProvinces());
        final location = _FakeDeviceLocationService(const [
          LocationRequestResult(
            status: LocationPermissionStatus.granted,
            location: DeviceLocation(lat: 38.42, lng: 27.13),
          ),
        ]);
        final service = _FakeNearbyServicesService(result: _response());
        await _pumpScreen(
          tester,
          brand: 'LG',
          nearbyServicesService: service,
          deviceLocationService: location,
          turkeyDistrictsRepository: TurkeyDistrictsRepository.instance,
        );
        await tester.pump();
        await _pickCity(tester, 'İzmir');

        final toggleFinder = find.byKey(
          const Key('serviceDirectoryLocationSortToggle'),
        );
        await tester.tap(toggleFinder);
        await tester.pumpAndSettle();
        expect(service.calls.last.lat, isNotNull);

        await tester.tap(toggleFinder);
        await tester.pumpAndSettle();

        expect(service.calls.last.lat, isNull);
        expect(service.calls.last.lng, isNull);
      },
    );

    testWidgets(
      'fallback modundayken şehir değiştirilirse referans YENİDEN hesaplanır',
      (tester) async {
        TurkeyDistrictsRepository.instance.loadFromEntries(_testProvinces());
        final location = _FakeDeviceLocationService(const [
          LocationRequestResult(status: LocationPermissionStatus.denied),
        ]);
        final service = _FakeNearbyServicesService(result: _response());
        await _pumpScreen(
          tester,
          brand: 'LG',
          nearbyServicesService: service,
          deviceLocationService: location,
          turkeyDistrictsRepository: TurkeyDistrictsRepository.instance,
        );
        await tester.pump();
        await _pickCity(tester, 'İzmir');

        await tester.tap(
          find.byKey(const Key('serviceDirectoryLocationSortToggle')),
        );
        await tester.pumpAndSettle();
        expect(service.calls.last.lat, 38.42); // İzmir, Merkez

        // Adana'nın "Merkez" adlı ilçesi YOK (bkz. _testProvinces) —
        // referenceCenterFor listede TANIMLI İLK ilçeye (Seyhan) düşmeli.
        await _pickCity(tester, 'Adana');
        await tester.pumpAndSettle();

        expect(service.calls.last.lat, 37.0);
        expect(service.calls.last.lng, 35.3213);
        expect(
          find.text(
            'Konum izni verilmedi, Adana, Seyhan merkezine göre sıralanıyor.',
          ),
          findsOneWidget,
        );
      },
    );
  });
}
