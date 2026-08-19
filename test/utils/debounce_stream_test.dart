import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/utils/debounce_stream.dart';

void main() {
  group('debounceStream', () {
    test(
      'hızlı art arda gelen olaylarda yalnız SONUNCUSU bir kez yayınlanır '
      '(ör. signOut() -> null hemen ardından yeni anonim kullanıcı)',
      () async {
        final controller = StreamController<int>();
        final emitted = <int>[];
        final sub = debounceStream(
          controller.stream,
          const Duration(milliseconds: 30),
        ).listen(emitted.add);

        controller.add(1);
        controller.add(2);
        controller.add(3);

        // Sakinleşme penceresi henüz dolmadı — hiçbir şey yayınlanmamalı.
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(emitted, isEmpty);

        // Pencere dolsun.
        await Future<void>.delayed(const Duration(milliseconds: 40));
        expect(emitted, [3]);

        await sub.cancel();
        await controller.close();
      },
    );

    test('pencereden daha seyrek gelen olayların HEPSİ yayınlanır', () async {
      final controller = StreamController<int>();
      final emitted = <int>[];
      final sub = debounceStream(
        controller.stream,
        const Duration(milliseconds: 20),
      ).listen(emitted.add);

      controller.add(1);
      await Future<void>.delayed(const Duration(milliseconds: 40));
      controller.add(2);
      await Future<void>.delayed(const Duration(milliseconds: 40));

      expect(emitted, [1, 2]);

      await sub.cancel();
      await controller.close();
    });

    test(
      'kaynak stream kapanınca debounce edilmiş stream de kapanır',
      () async {
        final controller = StreamController<int>();
        var done = false;
        final sub = debounceStream(
          controller.stream,
          const Duration(milliseconds: 10),
        ).listen((_) {}, onDone: () => done = true);

        await controller.close();
        await Future<void>.delayed(const Duration(milliseconds: 20));

        expect(done, isTrue);
        await sub.cancel();
      },
    );

    test('kaynaktaki hata debounce edilmiş stream\'e iletilir', () async {
      final controller = StreamController<int>();
      Object? caughtError;
      final sub = debounceStream(
        controller.stream,
        const Duration(milliseconds: 10),
      ).listen((_) {}, onError: (Object e) => caughtError = e);

      controller.addError(Exception('boom'));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(caughtError, isNotNull);

      await sub.cancel();
      await controller.close();
    });
  });
}
