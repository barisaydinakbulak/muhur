import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/services/nearby_services_service.dart';

/// [CloudFunctionsNearbyServicesService] kendisi (gerçek `httpsCallable`)
/// burada test EDİLMEZ — platform kanalı widget testinde kayıtlı değil
/// (bkz. `service_directory_screen_test.dart`taki sahte [NearbyServicesService]
/// deseni, `thh_petition_service_test.dart` ile AYNI yaklaşım). Burada
/// yalnız payload şekli + yanıt ayrıştırma gibi SAF fonksiyonlar doğrulanır.
void main() {
  group('buildNearbyServicesRequestPayload', () {
    test('lat/lng verilmezse YALNIZ brand/city içerir', () {
      final payload = buildNearbyServicesRequestPayload(
        brand: 'LG',
        city: 'İzmir',
      );
      expect(payload.keys.toSet(), {'brand', 'city'});
      expect(payload['brand'], 'LG');
      expect(payload['city'], 'İzmir');
    });

    test("lat/lng ikisi de verilirse payload'a eklenir", () {
      final payload = buildNearbyServicesRequestPayload(
        brand: 'LG',
        city: 'İzmir',
        lat: 38.42,
        lng: 27.14,
      );
      expect(payload.keys.toSet(), {'brand', 'city', 'lat', 'lng'});
      expect(payload['lat'], 38.42);
      expect(payload['lng'], 27.14);
    });

    test('lat/lng YALNIZ biri verilirse (diğeri null) İKİSİ DE eklenmez', () {
      final payload = buildNearbyServicesRequestPayload(
        brand: 'LG',
        city: 'İzmir',
        lat: 38.42,
      );
      expect(payload.keys.toSet(), {'brand', 'city'});
    });
  });

  group('NearbyServiceResult.fromMap', () {
    test('tüm alanlar dolu satırı ayrıştırır', () {
      final result = NearbyServiceResult.fromMap({
        'name': 'Aksoy Elektronik Servis',
        'address': 'Alsancak Mah. No:12, İzmir',
        'phone': '02324441122',
        'mapsUrl': 'https://maps.google.com/?q=Aksoy+Elektronik',
      });
      expect(result.name, 'Aksoy Elektronik Servis');
      expect(result.address, 'Alsancak Mah. No:12, İzmir');
      expect(result.phone, '02324441122');
      expect(result.mapsUrl, 'https://maps.google.com/?q=Aksoy+Elektronik');
    });

    test('phone alanı yoksa null olarak kalır (çökmez)', () {
      final result = NearbyServiceResult.fromMap({
        'name': 'İsimsiz Servis',
        'address': 'Bir yerde',
        'mapsUrl': 'https://maps.google.com/?q=x',
      });
      expect(result.phone, isNull);
    });

    test('distanceMeters alanı doluysa double olarak ayrıştırılır', () {
      final result = NearbyServiceResult.fromMap({
        'name': 'Aksoy Elektronik Servis',
        'address': 'Alsancak Mah. No:12, İzmir',
        'phone': '02324441122',
        'mapsUrl': 'https://maps.google.com/?q=Aksoy+Elektronik',
        'distanceMeters': 1523,
      });
      expect(result.distanceMeters, 1523.0);
    });

    test(
      'distanceMeters alanı yoksa null olarak kalır (konum sıralaması kapalıyken)',
      () {
        final result = NearbyServiceResult.fromMap({
          'name': 'İsimsiz Servis',
          'address': 'Bir yerde',
          'mapsUrl': 'https://maps.google.com/?q=x',
        });
        expect(result.distanceMeters, isNull);
      },
    );
  });

  group('NearbyServicesResponse.fromMap', () {
    test('birden çok sonuç + attribution ayrıştırılır', () {
      final response = NearbyServicesResponse.fromMap({
        'results': [
          {
            'name': 'Servis A',
            'address': 'Adres A',
            'phone': '05551112233',
            'mapsUrl': 'https://maps.google.com/?q=a',
          },
          {
            'name': 'Servis B',
            'address': 'Adres B',
            'phone': null,
            'mapsUrl': 'https://maps.google.com/?q=b',
          },
        ],
        'attribution': 'Sonuçlar Google tarafından sağlanmaktadır.',
      });

      expect(response.results, hasLength(2));
      expect(response.results[0].name, 'Servis A');
      expect(response.results[1].phone, isNull);
      expect(
        response.attribution,
        'Sonuçlar Google tarafından sağlanmaktadır.',
      );
    });

    test('results alanı yoksa boş liste döner, çökmez', () {
      final response = NearbyServicesResponse.fromMap({'attribution': 'x'});
      expect(response.results, isEmpty);
    });

    test('attribution alanı yoksa boş dizeye düşer, çökmez', () {
      final response = NearbyServicesResponse.fromMap({'results': []});
      expect(response.attribution, '');
    });

    // Platform kanalından gelen haritalar genelde Map<Object?, Object?>
    // tipindedir (String-anahtarlı DEĞİL) — fromMap bunu tolere etmeli.
    test('Map<Object?, Object?> iç içe satırları da ayrıştırır', () {
      final Map<Object?, Object?> rawRow = {
        'name': 'Servis C',
        'address': 'Adres C',
        'phone': '05001112233',
        'mapsUrl': 'https://maps.google.com/?q=c',
      };
      final response = NearbyServicesResponse.fromMap({
        'results': [rawRow],
        'attribution': 'x',
      });
      expect(response.results.single.name, 'Servis C');
    });
  });
}
