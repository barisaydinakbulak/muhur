import 'dart:async';

import 'package:receive_sharing_intent/receive_sharing_intent.dart';

/// Başka bir uygulamadan "Paylaş" ile gelen, işlenebilecek tek bir dosya.
class SharedFile {
  final String path;
  final String mimeType;

  const SharedFile({required this.path, required this.mimeType});

  @override
  bool operator ==(Object other) =>
      other is SharedFile && other.path == path && other.mimeType == mimeType;

  @override
  int get hashCode => Object.hash(path, mimeType);

  @override
  String toString() => 'SharedFile($path, $mimeType)';
}

/// Bir paylaşım olayının (uygulama kapalıyken gelen "initial" ya da açıkken
/// gelen "stream") yorumlanmış hali.
class ShareIntentResult {
  /// Desteklenen türde (PDF/görsel) bir dosya geldiyse dolu.
  final SharedFile? file;

  /// Paylaşımda birden fazla dosya vardı, yalnız ilki [file] olarak alındı.
  final bool wasMultiple;

  /// Paylaşım geldi ama MIME türü desteklenmiyor (PDF/görsel değil).
  final bool unsupported;

  const ShareIntentResult({
    this.file,
    this.wasMultiple = false,
    this.unsupported = false,
  });
}

/// `application/pdf` ya da `image/*` dışındaki türler desteklenmez.
bool isSupportedShareMimeType(String? mimeType) {
  if (mimeType == null) return false;
  return mimeType == 'application/pdf' || mimeType.startsWith('image/');
}

/// Android/iOS'ta başka bir uygulamadan (ör. e-posta) "Paylaş" ile gelen
/// PDF/görseli yakalar. Gerçek platform kanalını (`receive_sharing_intent`
/// paketi) sarmalar; testte sahte bir uygulamayla değiştirilebilmesi için
/// soyut.
abstract class ShareIntentService {
  factory ShareIntentService() = _PluginShareIntentService;

  /// Uygulama kapalıyken paylaşımla açıldıysa o dosyayı döner. Yalnız bir kez
  /// anlamlı sonuç döner — sonraki çağrılarda `null` gelir (plugin tarafında
  /// tüketildiği için).
  Future<ShareIntentResult?> consumeInitialShare();

  /// Uygulama açıkken (ön/arka planda) gelen paylaşımlar.
  Stream<ShareIntentResult> shareStream();
}

class _PluginShareIntentService implements ShareIntentService {
  final ReceiveSharingIntent _plugin = ReceiveSharingIntent.instance;

  @override
  Future<ShareIntentResult?> consumeInitialShare() async {
    final media = await _plugin.getInitialMedia();
    // Aynı paylaşımın tekrar `getInitialMedia()`'dan dönmemesi için tüket.
    unawaited(_plugin.reset());
    return _toResult(media);
  }

  @override
  Stream<ShareIntentResult> shareStream() {
    return _plugin
        .getMediaStream()
        .map(_toResult)
        .where((r) => r != null)
        .cast<ShareIntentResult>();
  }

  ShareIntentResult? _toResult(List<SharedMediaFile> media) {
    if (media.isEmpty) return null;
    final first = media.first;
    final mimeType = first.mimeType;
    if (!isSupportedShareMimeType(mimeType)) {
      return const ShareIntentResult(unsupported: true);
    }
    return ShareIntentResult(
      file: SharedFile(path: first.path, mimeType: mimeType!),
      wasMultiple: media.length > 1,
    );
  }
}
