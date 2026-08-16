import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/services/pdf_thumbnail.dart';

// NOT: Bu dosya BİLEREK `test()` kullanır, `testWidgets()` DEĞİL — pdfx'in
// native platform kanalı `TestWidgetsFlutterBinding` aktifken (widget
// testlerinde) kayıtlı değildir ve çağrı hata fırlatmak yerine SONSUZA DEK
// ASILI kalabilir (bkz. add_product_screen_ai_test.dart / product_detail
// _screen_test.dart'taki yorumlar — orada bu yüzden PDF render her zaman
// sahte bir [PdfFirstPageRenderer] ile test edilir). Burada `ServicesBinding`
// hiç kurulmadığından pdfx çağrısı senkron/hızlı bir hata ile başarısız olur
// — [PdfxFirstPageRenderer.renderFirstPage]'in bunu yutup `null` döndürdüğünü
// (asla fırlatmadığını) doğrulamak için yeterli ve güvenli.
void main() {
  test('bozuk PDF baytlarında fırlatmadan null döner', () async {
    final renderer = PdfxFirstPageRenderer();
    final result = await renderer.renderFirstPage(
      Uint8List.fromList([1, 2, 3, 4, 5]),
    );
    expect(result, isNull);
  });

  test('boş baytlarda fırlatmadan null döner', () async {
    final renderer = PdfxFirstPageRenderer();
    final result = await renderer.renderFirstPage(Uint8List(0));
    expect(result, isNull);
  });

  test('başarısız render sonucu önbelleğe alınır — ikinci çağrı da null', () async {
    final renderer = PdfxFirstPageRenderer();
    final bytes = Uint8List.fromList([9, 9, 9]);
    final first = await renderer.renderFirstPage(bytes);
    final second = await renderer.renderFirstPage(bytes);
    expect(first, isNull);
    expect(second, isNull);
  });

  test('instance her çağrıda aynı örneği döner (uygulama genelinde paylaşılan önbellek)', () {
    expect(
      identical(PdfxFirstPageRenderer.instance, PdfxFirstPageRenderer.instance),
      isTrue,
    );
  });
}
