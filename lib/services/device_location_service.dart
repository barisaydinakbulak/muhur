import 'package:geolocator/geolocator.dart';

/// Cihazdan alınan tek bir konum noktası — yalnız [ServiceDirectoryScreen]nın
/// ihtiyacı olan enlem/boylam. `Position`'ın (geolocator) diğer alanları
/// (hız, irtifa, doğruluk...) bu özellik için kullanılmıyor — arayüzü küçük
/// tutmak için sarmalandı (bkz. `NearbyServiceResult` ile aynı "yalnız
/// gereken alan" deseni).
class DeviceLocation {
  final double lat;
  final double lng;

  const DeviceLocation({required this.lat, required this.lng});
}

/// [DeviceLocationService.requestLocation] çağrısının sonuç durumu.
///
/// `denied`: kullanıcı reddetti ama tekrar SORULABİLİR (Android'de "Yalnız
/// bu sefer"/"Reddet" ilk reddediş; iOS'ta ilk reddediş genelde kalıcıdır —
/// [Geolocator] platform farkını zaten [LocationPermission.deniedForever]
/// ile ayırt eder).
/// `deniedForever`: kullanıcı kalıcı reddetti — yeniden SORULAMAZ, yalnız
/// uygulama ayarlarından açılabilir (bkz. [DeviceLocationService.openAppSettings]).
/// `serviceDisabled`: cihazda konum servisi (GPS) tamamen kapalı — izinle
/// ilgisi yok, ayrı bir durum (kullanıcıya farklı bir ipucu gösterilir).
enum LocationPermissionStatus {
  granted,
  denied,
  deniedForever,
  serviceDisabled,
}

/// [DeviceLocationService.requestLocation]'ın tam sonucu. [location] yalnız
/// [status] `granted` ise doludur.
class LocationRequestResult {
  final LocationPermissionStatus status;
  final DeviceLocation? location;

  const LocationRequestResult({required this.status, this.location});
}

/// Cihazın GPS konumunu okuyan kaynağın arayüzü. [ServiceDirectoryScreen]
/// bunu YALNIZ kullanıcı "Konumuma göre sırala" düğmesine basınca çağırır —
/// ekran açılışında/otomatik OTOMATİK izin istemi YOK (bkz. o ekrandaki
/// gerekçe: Play veri güvenliği beyanı yalnız gerçekten istendiğinde konum
/// toplandığını doğru yansıtmalı).
///
/// Gerçek uygulamada [GeolocatorDeviceLocationService] `geolocator` paketini
/// sarar; testlerde sahte bir uygulama enjekte edilir (bkz.
/// `nearby_services_service.dart`taki [NearbyServicesService] ile AYNI desen
/// — gerçek platform kanalı widget testinde kayıtlı DEĞİLDİR).
abstract class DeviceLocationService {
  Future<LocationRequestResult> requestLocation();

  /// Kalıcı reddedilmiş izin durumunda ([LocationPermissionStatus
  /// .deniedForever]) kullanıcıyı uygulamanın sistem ayarlar sayfasına
  /// yönlendirir — o durumda tekrar [requestLocation] çağırmak izin
  /// diyaloğunu YENİDEN GÖSTERMEZ (işletim sistemi kısıtlaması).
  Future<void> openAppSettings();
}

class GeolocatorDeviceLocationService implements DeviceLocationService {
  @override
  Future<LocationRequestResult> requestLocation() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return const LocationRequestResult(
        status: LocationPermissionStatus.serviceDisabled,
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.deniedForever) {
      return const LocationRequestResult(
        status: LocationPermissionStatus.deniedForever,
      );
    }
    if (permission == LocationPermission.denied) {
      return const LocationRequestResult(
        status: LocationPermissionStatus.denied,
      );
    }

    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.medium,
      ),
    );
    return LocationRequestResult(
      status: LocationPermissionStatus.granted,
      location: DeviceLocation(lat: position.latitude, lng: position.longitude),
    );
  }

  @override
  Future<void> openAppSettings() => Geolocator.openAppSettings();
}
