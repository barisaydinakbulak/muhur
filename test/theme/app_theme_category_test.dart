import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/theme/app_theme.dart';

void main() {
  group('MuhurColors.categoryBg / categoryFg', () {
    const known = [
      'electronics',
      'appliance',
      'furniture',
      'clothing',
      'jewelry',
      'sports',
      'auto',
      'garden',
      'tools',
      'toys',
    ];

    test('Bilinen her kategori aydınlık/koyu temada birbirinden farklı bir '
        'pastel zemin rengine sahiptir (aynı gri kutuya düşmez)', () {
      const light = MuhurColors(false);
      final bgColors = known.map(light.categoryBg).toSet();
      expect(bgColors.length, known.length);
    });

    test('Zemin ve ikon rengi koyu temada aydınlık temadan farklıdır '
        '(koyulaştırılmış ton)', () {
      const light = MuhurColors(false);
      const dark = MuhurColors(true);
      for (final id in known) {
        expect(
          light.categoryBg(id),
          isNot(dark.categoryBg(id)),
          reason:
              '$id zemin rengi karanlık temada da aydınlıkla aynı kalmamalı',
        );
        expect(
          light.categoryFg(id),
          isNot(dark.categoryFg(id)),
          reason: '$id ikon rengi karanlık temada da aydınlıkla aynı kalmamalı',
        );
      }
    });

    test('Bilinmeyen kategori mevcut nötr ikon kutusu tonuna düşer', () {
      const light = MuhurColors(false);
      const dark = MuhurColors(true);
      expect(light.categoryBg('other'), light.iconBoxBg);
      expect(dark.categoryBg('other'), dark.iconBoxBg);
      expect(light.categoryFg('other'), AppPalette.primary);
      expect(dark.categoryFg('other'), AppPalette.primaryDark);
    });
  });

  group('ringColorFor', () {
    const light = MuhurColors(false);

    test('>90 gün yeşil, 31-90 gün amber, <=30 gün kırmızı', () {
      expect(ringColorFor(200, light), light.ringGreen);
      expect(ringColorFor(91, light), light.ringGreen);
      expect(ringColorFor(90, light), light.ringAmber);
      expect(ringColorFor(31, light), light.ringAmber);
      expect(ringColorFor(30, light), light.ringRed);
      expect(ringColorFor(0, light), light.ringRed);
      expect(ringColorFor(-5, light), light.ringRed);
    });
  });
}
