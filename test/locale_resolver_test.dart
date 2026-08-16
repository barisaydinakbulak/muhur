import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muhur/utils/locale_resolver.dart';

void main() {
  group('resolveAppLocale', () {
    test('[tr_TR] -> tr', () {
      expect(
        resolveAppLocale([const Locale('tr', 'TR')]),
        const Locale('tr'),
      );
    });

    test('[tr] -> tr', () {
      expect(resolveAppLocale([const Locale('tr')]), const Locale('tr'));
    });

    test('[en_US] -> en', () {
      expect(
        resolveAppLocale([const Locale('en', 'US')]),
        const Locale('en'),
      );
    });

    test('[de_DE] -> en (desteklenmeyen dil İngilizce\'ye düşer)', () {
      expect(
        resolveAppLocale([const Locale('de', 'DE')]),
        const Locale('en'),
      );
    });

    test('[de_DE, tr_TR] -> tr (tr listede herhangi bir yerde olsa yeter)', () {
      expect(
        resolveAppLocale([const Locale('de', 'DE'), const Locale('tr', 'TR')]),
        const Locale('tr'),
      );
    });

    test('[en_US, tr_TR] -> tr (en birincil olsa da tr varsa TR seçilir)', () {
      expect(
        resolveAppLocale([const Locale('en', 'US'), const Locale('tr', 'TR')]),
        const Locale('tr'),
      );
    });

    test('boş liste -> en', () {
      expect(resolveAppLocale(const []), const Locale('en'));
    });

    test('null -> en', () {
      expect(resolveAppLocale(null), const Locale('en'));
    });
  });
}
