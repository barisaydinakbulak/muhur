import 'package:cloud_functions/cloud_functions.dart';

/// TKHK md.11 seçimlik hakları — sunucudaki (`functions/src/thhPetitionCore
/// .ts`) `ThhRemedy` tipiyle BİREBİR aynı 4 değer. Enum adları bilinçli
/// olarak sunucunun beklediği string değerlerle AYNI seçildi (`.name`
/// doğrudan istek gövdesine yazılır) — ayrı bir eşleme tablosu iki tarafın
/// birbirinden kayması riskini taşırdı.
enum ThhRemedy { onarim, degisim, indirim, iade }

/// Sunucuya (`thhPetition` callable) gönderilecek istek gövdesini üretir —
/// YALNIZ productId/faultDescription/remedy alanlarını içerir.
///
/// GİZLİLİK (İHLAL EDİLEMEZ): başvuru sahibinin kimliği (ad/TCKN/adres/
/// telefon) bu fonksiyonun İMZASINDA bile YOK — yanlışlıkla eklenmeleri bir
/// çalışma zamanı hatası değil, bir TİP DERLEME HATASI olurdu (bkz.
/// functions/src/thhPetitionCore.ts dosya başı yorumu — aynı ilke sunucu
/// tarafında da uygulanıyor). `test/services/thh_petition_service_test.dart`
/// bu haritanın anahtar kümesini tam olarak doğrular.
Map<String, dynamic> buildThhPetitionRequestPayload({
  required String productId,
  required String faultDescription,
  required ThhRemedy remedy,
}) {
  return {
    'productId': productId,
    'faultDescription': faultDescription,
    'remedy': remedy.name,
  };
}

// Kimlik yer tutucuları — sunucudaki (thhPetitionCore.ts) THH_PLACEHOLDER_*
// sabitleriyle BİREBİR aynı. Sunucu bu dizeleri `dilekceMetni` içine
// yazıyor; uygulama onları YALNIZ cihazda, kullanıcının kendi girdileriyle
// değiştirir (bkz. [fillThhPetitionPlaceholders]).
const String thhPlaceholderAdSoyad = '{{AD_SOYAD}}';
const String thhPlaceholderTckn = '{{TCKN}}';
const String thhPlaceholderAdres = '{{ADRES}}';
const String thhPlaceholderTelefon = '{{TELEFON}}';

/// [dilekceMetni] içindeki kimlik yer tutucularını CİHAZDA doldurur.
/// `AD_SOYAD` şablonda iki kez geçer (başvuru sahibi bölümü + imza satırı);
/// [String.replaceAll] her ikisini de değiştirir. Kimlik verisi bu
/// fonksiyona kadar hiçbir ağ çağrısına girmez.
String fillThhPetitionPlaceholders(
  String dilekceMetni, {
  required String adSoyad,
  required String tckn,
  required String adres,
  required String telefon,
}) {
  return dilekceMetni
      .replaceAll(thhPlaceholderAdSoyad, adSoyad)
      .replaceAll(thhPlaceholderTckn, tckn)
      .replaceAll(thhPlaceholderAdres, adres)
      .replaceAll(thhPlaceholderTelefon, telefon);
}

/// `thhPetition` callable'ının tam yanıtı — alanlar
/// `functions/src/thhPetitionCore.ts`'teki `ThhPetitionResponse` ile
/// BİREBİR eşleşir.
class ThhPetitionResult {
  final String konu;
  final String olayAnlatimi;
  final String talep;
  final String hukukiDayanak;
  final String parasalSinirUyarisi;
  final String feragatname;
  final List<String> basvuruKanallari;
  final bool mahkemeUyarisi;
  final String dilekceMetni;

  const ThhPetitionResult({
    required this.konu,
    required this.olayAnlatimi,
    required this.talep,
    required this.hukukiDayanak,
    required this.parasalSinirUyarisi,
    required this.feragatname,
    required this.basvuruKanallari,
    required this.mahkemeUyarisi,
    required this.dilekceMetni,
  });

  factory ThhPetitionResult.fromMap(Map<String, dynamic> map) {
    return ThhPetitionResult(
      konu: map['konu'] as String,
      olayAnlatimi: map['olayAnlatimi'] as String,
      talep: map['talep'] as String,
      hukukiDayanak: map['hukukiDayanak'] as String,
      parasalSinirUyarisi: map['parasalSinirUyarisi'] as String,
      feragatname: map['feragatname'] as String,
      basvuruKanallari: (map['basvuruKanallari'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      mahkemeUyarisi: map['mahkemeUyarisi'] as bool? ?? false,
      dilekceMetni: map['dilekceMetni'] as String,
    );
  }
}

/// `thhPetition` Cloud Function'ını çağıran kaynağın arayüzü.
/// [CloudFunctionsThhPetitionService] gerçek Functions üzerinden çalışır;
/// testlerde sahte bir uygulama kullanılır — gerçek API çağrısı testte YOK.
abstract class ThhPetitionService {
  Future<ThhPetitionResult> generatePetition({
    required String productId,
    required String faultDescription,
    required ThhRemedy remedy,
  });
}

class CloudFunctionsThhPetitionService implements ThhPetitionService {
  final FirebaseFunctions _functions;

  CloudFunctionsThhPetitionService({FirebaseFunctions? functions})
    : _functions =
          functions ?? FirebaseFunctions.instanceFor(region: 'europe-west1');

  @override
  Future<ThhPetitionResult> generatePetition({
    required String productId,
    required String faultDescription,
    required ThhRemedy remedy,
  }) async {
    final callable = _functions.httpsCallable('thhPetition');
    final result = await callable.call<Object?>(
      buildThhPetitionRequestPayload(
        productId: productId,
        faultDescription: faultDescription,
        remedy: remedy,
      ),
    );

    final data = result.data;
    if (data is Map) {
      return ThhPetitionResult.fromMap(
        data.map((key, value) => MapEntry(key.toString(), value)),
      );
    }
    throw StateError('thhPetition beklenmeyen bir yanıt döndürdü: $data');
  }
}
