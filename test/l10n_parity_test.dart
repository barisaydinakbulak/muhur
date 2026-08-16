import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// TR (şablon) ve EN arb dosyalarının anahtar kümelerinin (mesaj id'leri)
/// birebir eşit olduğunu doğrular. `@`-önekli girdiler (metadata, `@@locale`)
/// mesaj değildir — karşılaştırmadan hariç tutulur.
///
/// Bu test kırmızıysa: bir dilde çeviri eklenmiş ama diğerinde unutulmuş
/// demektir — `flutter gen-l10n` da farklı nedenlerle patlayabilir, ama bu
/// test doğrudan "hangi anahtar eksik" bilgisini verir.
Set<String> _messageKeys(Map<String, dynamic> arb) {
  return arb.keys.where((k) => !k.startsWith('@')).toSet();
}

void main() {
  test('app_tr.arb ve app_en.arb aynı mesaj anahtarlarına sahip', () {
    final trFile = File('lib/l10n/app_tr.arb');
    final enFile = File('lib/l10n/app_en.arb');

    expect(trFile.existsSync(), isTrue, reason: 'app_tr.arb bulunamadı');
    expect(enFile.existsSync(), isTrue, reason: 'app_en.arb bulunamadı');

    final tr = jsonDecode(trFile.readAsStringSync()) as Map<String, dynamic>;
    final en = jsonDecode(enFile.readAsStringSync()) as Map<String, dynamic>;

    final trKeys = _messageKeys(tr);
    final enKeys = _messageKeys(en);

    final onlyInTr = trKeys.difference(enKeys);
    final onlyInEn = enKeys.difference(trKeys);

    expect(
      onlyInTr,
      isEmpty,
      reason: 'app_en.arb\'de eksik anahtarlar: $onlyInTr',
    );
    expect(
      onlyInEn,
      isEmpty,
      reason: 'app_tr.arb\'de eksik anahtarlar: $onlyInEn',
    );
    expect(trKeys, isNotEmpty);
  });
}
