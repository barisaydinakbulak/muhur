import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import '../widgets/verification_card.dart';

/// [VerificationCard] widget ağacını PNG baytlarına çeviren fonksiyon imzası.
/// Gerçek uygulama [renderVerificationCardToPng] — [context]'in ait olduğu
/// [Overlay] üzerinden ekranın dışına, kullanıcı hiç görmeden yerleştirip
/// [RenderRepaintBoundary.toImage] ile yakalar. Testlerde sahte enjekte
/// edilebilir: gerçek render bir [Overlay]'e mount + en az bir kare + SVG
/// asset yükleme gerektirir, bu da widget testinde YAVAŞ/gereksiz kırılgan
/// olur (bkz. `product_detail_screen.dart`daki pdfx uyarısıyla aynı gerekçe).
typedef CardBytesRenderer =
    Future<Uint8List> Function(BuildContext context, VerificationCard card);

/// PNG baytlarını paylaşılabilir bir dosyaya yazıp yolunu döner. Varsayılan
/// [writeVerificationCardPngToTempFile] gerçek `dart:io` dosya yazımı yapar.
/// Testte sahte enjekte edilebilir — gerçek yazım ASENKRON gerçek G/Ç'dir,
/// widget testinin sahte-zaman/olay döngüsünde `tester.runAsync` olmadan
/// SONSUZA DEK asılı kalabilir (bkz. `verification_card_service_test.dart`
/// ve `product_detail_screen_verification_card_test.dart`daki notlar).
typedef CardFileWriter =
    Future<String> Function(Uint8List bytes, String productId);

/// "Paylaş" adımının davranışı — varsayılan [SharePlus.instance.share].
/// Testte sahte enjekte edilebilir.
typedef CardSharer = Future<void> Function(String filePath, String shareText);

/// İkinci El Doğrulama Kartı'nın üretim (widget -> PNG) ve paylaşım
/// (PNG -> cihazın paylaşım sayfası) akışı. Ekran [VerificationCard]
/// widget'ını kullanıcının gizlilik tercihlerine göre kurar; bu servis onu
/// baytlara çevirip cihazın geçici dizinine yazar ve paylaşım sayfasını açar.
///
/// Üç adım (render/dosya yazımı/paylaşım) AYRI AYRI enjekte edilebilir —
/// ekran KABLOLAMA testleri (`product_detail_screen_verification_card_test
/// .dart`) üçünü de sahteyle değiştirip gerçek render/G/Ç/platform kanalına
/// HİÇ dokunmadan "doğru parametrelerle çağrıldı mı" doğrular; gerçek dosya
/// yazımının kendisi yalnız `verification_card_service_test.dart`da, izole
/// biçimde test edilir.
class VerificationCardService {
  final CardBytesRenderer _render;
  final CardFileWriter _writeFile;
  final CardSharer _share;

  VerificationCardService({
    CardBytesRenderer? renderer,
    CardFileWriter? fileWriter,
    CardSharer? sharer,
  }) : _render = renderer ?? renderVerificationCardToPng,
       _writeFile = fileWriter ?? writeVerificationCardPngToTempFile,
       _share = sharer ?? _defaultShare;

  static Future<void> _defaultShare(String filePath, String shareText) async {
    await SharePlus.instance.share(
      ShareParams(files: [XFile(filePath)], text: shareText),
    );
  }

  /// [card]'ı render eder, cihazın geçici dizinine
  /// `muhur-dogrulama-<productId>.png` olarak yazar ve paylaşım sayfasını
  /// açar. Herhangi bir adım hata fırlatırsa çağıran taraf yakalar (ekran
  /// SnackBar gösterir) — burada yutulmaz.
  Future<void> shareCard(
    BuildContext context, {
    required VerificationCard card,
    required String productId,
    required String shareText,
  }) async {
    final bytes = await _render(context, card);
    final path = await _writeFile(bytes, productId);
    await _share(path, shareText);
  }
}

/// Gerçek üretim dosya yazımı: [bytes]'ı cihazın geçici dizinine
/// `muhur-dogrulama-<productId>.png` olarak yazar (bkz.
/// `receipt_document_service.dart`daki `downloadToLocalFile` ile aynı
/// geçici dosya deseni — `Directory.systemTemp`, path_provider YOK).
Future<String> writeVerificationCardPngToTempFile(
  Uint8List bytes,
  String productId,
) async {
  final file = File(
    '${Directory.systemTemp.path}/muhur-dogrulama-$productId.png',
  );
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}

/// Gerçek üretim render'ı: [card]'ı [context]'in [Overlay]'ine ekranın ÇOK
/// dışına (kullanıcı hiçbir kare görmeden) yerleştirir, bir kare çizilmesini
/// bekler ve [RenderRepaintBoundary.toImage] ile PNG'ye çevirir.
///
/// [context]'in gerçek widget ağacı üzerinden mount edilmesinin nedeni: kart
/// [AppLocalizations] (marka metinleri) kullanıyor — ağaç DIŞINDA (headless)
/// bir render bunları yeniden kurmayı gerektirirdi. Buradaki [MediaQuery]
/// override'ı `disableAnimations: true` ZORLAR — aksi halde [WarrantyRing]
/// 0'dan hedefe 800ms'lik bir animasyonla dolar ve `toImage()` o
/// animasyonun ortasında (boş/yarım halka) bir kare yakalayabilir;
/// `textScaler: TextScaler.noScaling` de dışa aktarılan görselin cihazın
/// erişilebilirlik ayarından bağımsız, her zaman aynı görünmesini sağlar
/// (paylaşılan görsel başka birinin ekranında/uygulamasında açılacak).
Future<Uint8List> renderVerificationCardToPng(
  BuildContext context,
  VerificationCard card,
) async {
  final overlay = Overlay.of(context);
  final boundaryKey = GlobalKey();
  late final OverlayEntry entry;

  entry = OverlayEntry(
    builder: (overlayContext) => Positioned(
      left: -6000,
      top: 0,
      child: IgnorePointer(
        child: MediaQuery(
          data: MediaQuery.of(overlayContext).copyWith(
            disableAnimations: true,
            textScaler: TextScaler.noScaling,
          ),
          child: RepaintBoundary(key: boundaryKey, child: card),
        ),
      ),
    ),
  );

  overlay.insert(entry);
  try {
    // İlk kare: layout+paint gerçekleşir. Yerel SVG asset'i (mühür logosu)
    // genelde önbellekten anında gelir ama garanti değildir — boş logo
    // riskini almamak için kısa bir gecikme + ikinci kare daha bekleriz.
    await WidgetsBinding.instance.endOfFrame;
    await Future<void>.delayed(const Duration(milliseconds: 60));
    await WidgetsBinding.instance.endOfFrame;

    final renderObject = boundaryKey.currentContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary) {
      throw StateError('Doğrulama kartı render edilemedi.');
    }
    final image = await renderObject.toImage(
      pixelRatio: VerificationCard.exportPixelRatio,
    );
    try {
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw StateError("Doğrulama kartı PNG'ye çevrilemedi.");
      }
      return byteData.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  } finally {
    entry.remove();
  }
}
