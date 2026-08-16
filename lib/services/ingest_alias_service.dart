import 'package:cloud_functions/cloud_functions.dart';

/// `getIngestAlias` callable'ının sonucu.
class IngestAliasResult {
  final String alias;

  /// Sunucudaki `INGEST_DOMAIN` hâlâ yer tutucu değerdeyse false — bu
  /// durumda Profil ekranı "Çok yakında" rozetiyle satırı pasif gösterir.
  final bool active;

  const IngestAliasResult({required this.alias, required this.active});
}

/// `getIngestAlias` Cloud Function'ını çağıran kaynağın arayüzü.
abstract class IngestAliasService {
  Future<IngestAliasResult> getAlias();
}

class CloudFunctionsIngestAliasService implements IngestAliasService {
  final FirebaseFunctions _functions;

  CloudFunctionsIngestAliasService({FirebaseFunctions? functions})
    : _functions =
          functions ?? FirebaseFunctions.instanceFor(region: 'europe-west1');

  @override
  Future<IngestAliasResult> getAlias() async {
    final callable = _functions.httpsCallable('getIngestAlias');
    final result = await callable.call<Object?>();

    final data = result.data;
    if (data is Map) {
      return IngestAliasResult(
        alias: data['alias'] as String? ?? '',
        active: data['active'] as bool? ?? false,
      );
    }
    throw StateError('getIngestAlias beklenmeyen bir yanıt döndürdü: $data');
  }
}
