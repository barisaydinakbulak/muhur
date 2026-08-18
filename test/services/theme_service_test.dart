import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/services/theme_service.dart';

void main() {
  // [ThemeService.modeNotifier] BİLEREK statik (bkz. sınıf dokümanı) — her
  // testten önce sıfırlanmazsa önceki testin bıraktığı değer sızar.
  setUp(() {
    ThemeService.modeNotifier.value = ThemeMode.system;
  });

  group('ThemeService', () {
    test('kayıt yoksa (ilk açılış) Sistem\'de kalır', () async {
      final service = ThemeService(
        loadThemeMode: () async => null,
        persistThemeMode: (_) async {},
      );

      await service.loadAndApply();

      expect(ThemeService.modeNotifier.value, ThemeMode.system);
    });

    test('kayıtlı tercih varsa açılışta notifier\'a uygulanır', () async {
      final service = ThemeService(
        loadThemeMode: () async => ThemeMode.dark,
        persistThemeMode: (_) async {},
      );

      await service.loadAndApply();

      expect(ThemeService.modeNotifier.value, ThemeMode.dark);
    });

    test(
      'setThemeMode hem kaydeder hem notifier\'ı anında günceller',
      () async {
        ThemeMode? persisted;
        final service = ThemeService(
          loadThemeMode: () async => null,
          persistThemeMode: (mode) async => persisted = mode,
        );

        await service.setThemeMode(ThemeMode.light);

        expect(ThemeService.modeNotifier.value, ThemeMode.light);
        expect(persisted, ThemeMode.light);
      },
    );

    test('kalıcı depoya yazma tamamlanmadan ÖNCE bile notifier güncellenir '
        '(anında uygulama — kaydetme yavaş olsa da arayüz beklemez)', () async {
      final service = ThemeService(
        loadThemeMode: () async => null,
        persistThemeMode: (_) =>
            Future.delayed(const Duration(milliseconds: 50)),
      );

      final future = service.setThemeMode(ThemeMode.dark);
      expect(ThemeService.modeNotifier.value, ThemeMode.dark);
      await future;
    });
  });
}
