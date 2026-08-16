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
  /// Desteklenen türdeki (PDF/görsel) dosyalar — sırayla, hepsi kuyruğa
  /// alınmak üzere. Paylaşımda desteklenmeyen türde dosyalar da varsa
  /// sessizce elenir; hiç desteklenen dosya yoksa boş kalır ([unsupported]
  /// `true` olur).
  final List<SharedFile> files;

  /// Paylaşım geldi ama MIME türü desteklenmiyor (PDF/görsel değil) — hiç
  /// desteklenen dosya bulunamadı.
  final bool unsupported;

  const ShareIntentResult({this.files = const [], this.unsupported = false});

  /// Geriye dönük kolaylık: ilk dosya (varsa).
  SharedFile? get file => files.isEmpty ? null : files.first;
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
    final supported = [
      for (final m in media)
        if (isSupportedShareMimeType(m.mimeType))
          SharedFile(path: m.path, mimeType: m.mimeType!),
    ];
    if (supported.isEmpty) return const ShareIntentResult(unsupported: true);
    return ShareIntentResult(files: supported);
  }
}
