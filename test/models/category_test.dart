import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/models/category.dart';

void main() {
  group('tools kategorisi (el aletleri)', () {
    test('defaultCategories içinde TR/EN adlarıyla ve 24 ay varsayılan '
        'garantiyle yer alır (TR\'de elektrikli el aletleri 2 yıl)', () {
      final tools = defaultCategories.firstWhere((c) => c.key == 'tools');
      expect(tools.nameTr, 'El Aletleri');
      expect(tools.nameEn, 'Tools');
      expect(tools.defaultWarrantyMonths, 24);
    });

    test('categoryByKey("tools") doğru kategoriyi döner', () {
      expect(categoryByKey('tools').key, 'tools');
    });
  });

  group('categoryHasAuthorizedService', () {
    test('beş dayanıklı mal kategorisinde true döner', () {
      for (final id in [
        'electronics',
        'appliance',
        'tools',
        'auto',
        'garden',
      ]) {
        expect(
          categoryHasAuthorizedService(id),
          isTrue,
          reason: '$id dayanıklı mal — servis satırı görünmeli',
        );
      }
    });

    test('sarf/tüketim malı kategorilerinde false döner', () {
      for (final id in [
        'clothing',
        'jewelry',
        'sports',
        'toys',
        'furniture',
        'other',
      ]) {
        expect(
          categoryHasAuthorizedService(id),
          isFalse,
          reason: '$id sarf malzemesi/dayanıksız — servis satırı gizli kalmalı',
        );
      }
    });

    test(
      'bilinmeyen kategori id\'sinde de false döner (varsayılan güvenli)',
      () {
        expect(categoryHasAuthorizedService('gecersiz-kategori'), isFalse);
      },
    );
  });
}
