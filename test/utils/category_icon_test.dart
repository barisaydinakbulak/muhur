import 'package:flutter_test/flutter_test.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import 'package:muhur/models/category.dart';
import 'package:muhur/utils/category_icon.dart';

void main() {
  test(
    'Her kategori kendine özgü, Phosphor Fill ailesinden bir ikon döner',
    () {
      expect(categoryIcon('electronics'), PhosphorIconsFill.devices);
      expect(categoryIcon('appliance'), PhosphorIconsFill.oven);
      expect(categoryIcon('furniture'), PhosphorIconsFill.armchair);
      expect(categoryIcon('clothing'), PhosphorIconsFill.tShirt);
      expect(categoryIcon('jewelry'), PhosphorIconsFill.diamond);
      expect(categoryIcon('sports'), PhosphorIconsFill.soccerBall);
      expect(categoryIcon('auto'), PhosphorIconsFill.car);
      expect(categoryIcon('garden'), PhosphorIconsFill.pottedPlant);
      expect(categoryIcon('tools'), PhosphorIconsFill.wrench);
      expect(categoryIcon('toys'), PhosphorIconsFill.puzzlePiece);
    },
  );

  test('Bilinmeyen/other kategori nötr Phosphor "package" ikonuna düşer', () {
    expect(categoryIcon('other'), PhosphorIconsFill.package);
    expect(categoryIcon('bilinmeyen-kategori'), PhosphorIconsFill.package);
    expect(categoryIcon(''), PhosphorIconsFill.package);
  });

  test('defaultCategories listesindeki HER anahtar için bir ikon üretilir '
      've hiçbiri boş/varsayılana yanlışlıkla düşmez (jewelry/other hariç, '
      'ikisi de gerçek eşleşme)', () {
    for (final category in defaultCategories) {
      final icon = categoryIcon(category.key);
      expect(icon, isNotNull, reason: '${category.key} için ikon dönmedi');
    }
    // 'other' zaten package'a eşleniyor; geri kalan 10 kategori birbirinden
    // ve package'dan FARKLI birer ikona sahip olmalı (aynı gri kutuya
    // yığılma riski yok).
    final namedIcons = defaultCategories
        .where((c) => c.key != 'other')
        .map((c) => categoryIcon(c.key))
        .toSet();
    expect(namedIcons.length, defaultCategories.length - 1);
    expect(namedIcons.contains(PhosphorIconsFill.package), isFalse);
  });

  test(
    'Beyaz eşya ikonu ARTIK washingMachine DEĞİL — o glif küçük boyutta '
    'eğik çizgili daire (tambur) yüzünden "yasak" işareti gibi okunuyordu',
    () {
      expect(
        categoryIcon('appliance'),
        isNot(PhosphorIconsFill.washingMachine),
      );
    },
  );

  test('Artık Material\'ın hazır ikon setini kullanmıyor (Phosphor\'a geçiş '
      'geri alınmamış) — fontFamily Phosphor ailesinden', () {
    for (final category in defaultCategories) {
      expect(categoryIcon(category.key).fontFamily, 'PhosphorFill');
      expect(categoryIcon(category.key).fontPackage, 'phosphoricons_flutter');
    }
  });
}
