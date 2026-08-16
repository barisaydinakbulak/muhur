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

  group('Tasarım v2 — ışık/derinlik token\'ları', () {
    const light = MuhurColors(false);
    const dark = MuhurColors(true);

    test('cardGradient iki farklı tondan oluşur ve tema başına farklıdır', () {
      expect(light.cardGradient.length, 2);
      expect(dark.cardGradient.length, 2);
      expect(light.cardGradient[0], isNot(light.cardGradient[1]));
      expect(dark.cardGradient[0], isNot(dark.cardGradient[1]));
      expect(light.cardGradient, isNot(dark.cardGradient));
    });

    test('cardShadow her temada en az bir gölge tanımlar', () {
      expect(light.cardShadow, isNotEmpty);
      expect(dark.cardShadow, isNotEmpty);
    });

    test('heroGlow koyu temada daha belirgindir (yüksek alfa)', () {
      expect(dark.heroGlow.a, greaterThan(light.heroGlow.a));
    });

    test('categoryGradient her kategori için iki farklı, kategoriye özgü ton '
        'döner (düz renk değil)', () {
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
      for (final id in known) {
        final lightGradient = light.categoryGradient(id);
        final darkGradient = dark.categoryGradient(id);
        expect(lightGradient.length, 2);
        expect(darkGradient.length, 2);
        expect(lightGradient[0], isNot(lightGradient[1]));
        expect(darkGradient[0], isNot(darkGradient[1]));
        // Alt ton her zaman mevcut categoryBg ile aynı kalır — geriye
        // dönük uyum (kartın "ana" rengi değişmiyor, yalnız üstüne ton
        // ekleniyor).
        expect(lightGradient[1], light.categoryBg(id));
        expect(darkGradient[1], dark.categoryBg(id));
      }
    });
  });
}
