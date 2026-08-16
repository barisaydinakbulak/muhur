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
}
