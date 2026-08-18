import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:muhur/services/device_location_service.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

/// [GeolocatorDeviceLocationService]'in gerçek platform kanalı OLMADAN
/// doğrulanması — `geolocator` paketinin kendi test deseni: [GeolocatorPlatform
/// .instance]'ı [MockPlatformInterfaceMixin] uygulayan bir sahteyle
/// değiştirir (bkz. `geolocator` paketinin kendi test dosyalarındaki AYNI
/// yaklaşım). [ServiceDirectoryScreen] widget testlerinde BUNUN YERİNE
/// [DeviceLocationService] arayüzünün TAMAMI sahteyle değiştiriliyor (bkz.
/// service_directory_screen_test.dart) — burada yalnız GERÇEK sarmalayıcının
/// [LocationPermission]/servis durumu -> [LocationPermissionStatus] eşlemesi
/// test edilir.
class _FakeGeolocatorPlatform extends GeolocatorPlatform
    with MockPlatformInterfaceMixin {
  bool serviceEnabled = true;
  LocationPermission checkResult = LocationPermission.denied;
  LocationPermission requestResult = LocationPermission.denied;
  Position? position;
  int checkCalls = 0;
  int requestCalls = 0;
  int openSettingsCalls = 0;

  @override
  Future<bool> isLocationServiceEnabled() async => serviceEnabled;

  @override
  Future<LocationPermission> checkPermission() async {
    checkCalls++;
    return checkResult;
  }

  @override
  Future<LocationPermission> requestPermission() async {
    requestCalls++;
    return requestResult;
  }

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async => position!;

  @override
  Future<bool> openAppSettings() async {
    openSettingsCalls++;
    return true;
  }
}

Position _position({double lat = 38.42, double lng = 27.14}) => Position(
  latitude: lat,
  longitude: lng,
  timestamp: DateTime(2026, 8, 18),
  accuracy: 10,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

void main() {
  late _FakeGeolocatorPlatform fake;

  setUp(() {
    fake = _FakeGeolocatorPlatform();
    GeolocatorPlatform.instance = fake;
  });

  group('GeolocatorDeviceLocationService', () {
    test(
      'konum servisi kapalıysa izin HİÇ sorulmadan serviceDisabled döner',
      () async {
        fake.serviceEnabled = false;
        final result = await GeolocatorDeviceLocationService()
            .requestLocation();

        expect(result.status, LocationPermissionStatus.serviceDisabled);
        expect(result.location, isNull);
        expect(fake.checkCalls, 0);
        expect(fake.requestCalls, 0);
      },
    );

    test(
      'izin daha önce reddedilmemişse (checkPermission=denied) requestPermission ÇAĞRILIR',
      () async {
        fake.checkResult = LocationPermission.denied;
        fake.requestResult = LocationPermission.whileInUse;
        fake.position = _position();

        final result = await GeolocatorDeviceLocationService()
            .requestLocation();

        expect(fake.requestCalls, 1);
        expect(result.status, LocationPermissionStatus.granted);
        expect(result.location!.lat, 38.42);
        expect(result.location!.lng, 27.14);
      },
    );

    test(
      'izin zaten verilmişse (checkPermission=whileInUse) requestPermission TEKRAR ÇAĞRILMAZ',
      () async {
        fake.checkResult = LocationPermission.whileInUse;
        fake.position = _position(lat: 41.0, lng: 29.0);

        final result = await GeolocatorDeviceLocationService()
            .requestLocation();

        expect(fake.requestCalls, 0);
        expect(result.status, LocationPermissionStatus.granted);
        expect(result.location!.lat, 41.0);
      },
    );

    test(
      'requestPermission sonucu deniedForever ise deniedForever döner, GPS OKUNMAZ',
      () async {
        fake.checkResult = LocationPermission.denied;
        fake.requestResult = LocationPermission.deniedForever;

        final result = await GeolocatorDeviceLocationService()
            .requestLocation();

        expect(result.status, LocationPermissionStatus.deniedForever);
        expect(result.location, isNull);
      },
    );

    test(
      'requestPermission sonucu denied ise (tekrar sorulabilir) denied döner',
      () async {
        fake.checkResult = LocationPermission.denied;
        fake.requestResult = LocationPermission.denied;

        final result = await GeolocatorDeviceLocationService()
            .requestLocation();

        expect(result.status, LocationPermissionStatus.denied);
        expect(result.location, isNull);
      },
    );

    test('openAppSettings çağrısı platforma iletilir', () async {
      await GeolocatorDeviceLocationService().openAppSettings();
      expect(fake.openSettingsCalls, 1);
    });
  });
}
