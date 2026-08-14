import 'package:cloud_functions/cloud_functions.dart';

import '../models/parsed_receipt.dart';

/// `parseReceipt` Cloud Function'ını çağıran kaynağın arayüzü.
/// [CloudFunctionsReceiptParser] gerçek Functions üzerinden çalışır;
/// testlerde sahte bir uygulama kullanılır — gerçek API çağrısı testte YOK.
abstract class ReceiptParser {
  Future<ParsedReceipt> parseReceipt({
    required String storagePath,
    required String mimeType,
  });
}

class CloudFunctionsReceiptParser implements ReceiptParser {
  final FirebaseFunctions _functions;

  CloudFunctionsReceiptParser({FirebaseFunctions? functions})
    : _functions =
          functions ?? FirebaseFunctions.instanceFor(region: 'europe-west1');

  @override
  Future<ParsedReceipt> parseReceipt({
    required String storagePath,
    required String mimeType,
  }) async {
    final callable = _functions.httpsCallable('parseReceipt');
    final result = await callable.call<Object?>({
      'storagePath': storagePath,
      'mimeType': mimeType,
    });

    final data = result.data;
    if (data is Map) {
      return ParsedReceipt.fromMap(
        data.map((key, value) => MapEntry(key.toString(), value)),
      );
    }
    throw StateError('parseReceipt beklenmeyen bir yanıt döndürdü: $data');
  }
}
