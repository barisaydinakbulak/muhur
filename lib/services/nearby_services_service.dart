import 'package:cloud_functions/cloud_functions.dart';

/// `nearbyServices` callable'ına gönderilecek istek gövdesi — brand/city
/// ZORUNLU; [lat]/[lng] OPSİYONEL (bkz. `thh_petition_service.dart`taki
/// `buildThhPetitionRequestPayload` ile aynı "payload şeklini sabitle"
/// deseni). Sunucu (`nearbyServicesCore.ts` `normalizeNearbyServicesLocation`)
/// zaten `lat`/`lng` eksik/geçersizse hata VERMEDEN konumsuz aramaya devam
/// ediyor — bu yüzden burada da ikisi de doluysa eklenir, aksi halde alan
/// HİÇ gönderilmez (eski istemcilerle birebir aynı payload şekli korunur).
Map<String, dynamic> buildNearbyServicesRequestPayload({
  required String brand,
  required String city,
  double? lat,
  double? lng,
}) {
  final payload = <String, dynamic>{'brand': brand, 'city': city};
  if (lat != null && lng != null) {
    payload['lat'] = lat;
    payload['lng'] = lng;
  }
  return payload;
}

/// `nearbyServices` yanıtındaki tek bir servis satırı. [phone] kayıtta
/// olmayabilir (`null`) — arama motoru sonucunda telefon her zaman
/// bulunamaz. [distanceMeters] YALNIZ istek `lat`/`lng` içerdiyse VE bu
/// sonucun konumu Places'te varsa dolu (bkz. nearbyServicesCore.ts
/// `sortResultsByDistance`) — aksi halde `null`, arayüz mesafe etiketini
/// göstermez.
class NearbyServiceResult {
  final String name;
  final String address;
  final String? phone;
  final String mapsUrl;
  final double? distanceMeters;

  const NearbyServiceResult({
    required this.name,
    required this.address,
    required this.phone,
    required this.mapsUrl,
    this.distanceMeters,
  });

  factory NearbyServiceResult.fromMap(Map<String, dynamic> map) {
    return NearbyServiceResult(
      name: map['name'] as String,
      address: map['address'] as String,
      phone: map['phone'] as String?,
      mapsUrl: map['mapsUrl'] as String,
      distanceMeters: (map['distanceMeters'] as num?)?.toDouble(),
    );
  }
}

/// `nearbyServices` callable'ının tam yanıtı — [attribution] Google'ın
/// lisans şartı gereği sonuç listesinin ALTINDA aynen gösterilmesi gereken
/// metindir (bkz. ServiceDirectoryScreen).
class NearbyServicesResponse {
  final List<NearbyServiceResult> results;
  final String attribution;

  const NearbyServicesResponse({
    required this.results,
    required this.attribution,
  });

  factory NearbyServicesResponse.fromMap(Map<String, dynamic> map) {
    final rawResults = map['results'] as List<dynamic>? ?? const [];
    return NearbyServicesResponse(
      results: rawResults
          .map(
            (e) => NearbyServiceResult.fromMap(
              (e as Map).map((key, value) => MapEntry(key.toString(), value)),
            ),
          )
          .toList(),
      attribution: map['attribution'] as String? ?? '',
    );
  }
}

/// `nearbyServices` Cloud Function'ını (europe-west1) çağıran kaynağın
/// arayüzü. [CloudFunctionsNearbyServicesService] gerçek Functions üzerinden
/// çalışır; testlerde sahte bir uygulama kullanılır — gerçek API çağrısı
/// testte YOK (bkz. `thh_petition_service.dart`taki aynı desen).
///
/// UYARI: fonksiyon bu görev sırasında henüz DEPLOY EDİLMEMİŞ olabilir —
/// çağıran taraf (ServiceDirectoryScreen) bu servisin fırlattığı
/// [FirebaseFunctionsException]'ı (ör. `not-found`) YAKALAYIP düzgün bir
/// mesaja çevirmeli, asla çökmemeli.
abstract class NearbyServicesService {
  Future<NearbyServicesResponse> search({
    required String brand,
    required String city,
    double? lat,
    double? lng,
  });
}

class CloudFunctionsNearbyServicesService implements NearbyServicesService {
  final FirebaseFunctions _functions;

  CloudFunctionsNearbyServicesService({FirebaseFunctions? functions})
    : _functions =
          functions ?? FirebaseFunctions.instanceFor(region: 'europe-west1');

  @override
  Future<NearbyServicesResponse> search({
    required String brand,
    required String city,
    double? lat,
    double? lng,
  }) async {
    final callable = _functions.httpsCallable('nearbyServices');
    final result = await callable.call<Object?>(
      buildNearbyServicesRequestPayload(
        brand: brand,
        city: city,
        lat: lat,
        lng: lng,
      ),
    );

    final data = result.data;
    if (data is Map) {
      return NearbyServicesResponse.fromMap(
        data.map((key, value) => MapEntry(key.toString(), value)),
      );
    }
    throw StateError('nearbyServices beklenmeyen bir yanıt döndürdü: $data');
  }
}
