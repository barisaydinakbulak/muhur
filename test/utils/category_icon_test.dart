import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/utils/category_icon.dart';

void main() {
  test('Her kategori kendine özgü DOLU (filled) bir ikon döner', () {
    expect(categoryIcon('electronics'), Icons.devices);
    expect(categoryIcon('appliance'), Icons.kitchen);
    expect(categoryIcon('furniture'), Icons.chair);
    expect(categoryIcon('clothing'), Icons.checkroom);
    expect(categoryIcon('jewelry'), Icons.diamond);
    expect(categoryIcon('sports'), Icons.sports_soccer);
    expect(categoryIcon('auto'), Icons.directions_car);
    expect(categoryIcon('garden'), Icons.yard);
    expect(categoryIcon('tools'), Icons.handyman);
    expect(categoryIcon('toys'), Icons.toys);
  });

  test('Bilinmeyen/other kategori nötr dolu envanter ikonuna düşer', () {
    expect(categoryIcon('other'), Icons.inventory_2);
    expect(categoryIcon('bilinmeyen-kategori'), Icons.inventory_2);
  });

  test('Elektronik/mücevher/diğer artık dış hatlı (outlined) değil, dolu '
      'ikon kullanır (önceki "cansız gri kutu" hatası)', () {
    expect(categoryIcon('electronics'), isNot(Icons.devices_other));
    expect(categoryIcon('jewelry'), isNot(Icons.diamond_outlined));
    expect(categoryIcon('other'), isNot(Icons.inventory_2_outlined));
  });
}
