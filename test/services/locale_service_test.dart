import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/services/locale_service.dart';

void main() {
  // [LocaleService.localeNotifier] BİLEREK statik (bkz. sınıf dokümanı) — her
  // testten önce sıfırlanmazsa önceki testin bıraktığı değer sızar.
  setUp(() {
    LocaleService.localeNotifier.value = null;
  });

  group('LocaleService', () {
    test('kayıt yoksa (ilk açılış) cihaz dilinde (null) kalır', () async {
      final service = LocaleService(
        loadLanguageCode: () async => null,
        persistLanguageCode: (_) async {},
      );

      await service.loadAndApply();

      expect(LocaleService.localeNotifier.value, isNull);
    });

    test('kayıtlı tercih varsa açılışta notifier\'a uygulanır', () async {
      final service = LocaleService(
        loadLanguageCode: () async => 'en',
        persistLanguageCode: (_) async {},
      );

      await service.loadAndApply();

      expect(LocaleService.localeNotifier.value, const Locale('en'));
    });

    test('desteklenmeyen dil kodu kayıtlıysa cihaz diline düşer '
        '(ör. eski sürümden kalma ya da bozuk kayıt)', () async {
      final service = LocaleService(
        loadLanguageCode: () async => 'de',
        persistLanguageCode: (_) async {},
      );

      await service.loadAndApply();

      expect(LocaleService.localeNotifier.value, isNull);
    });

    test('setLocale hem kaydeder hem notifier\'ı anında günceller', () async {
      final persisted = <String?>[];
      final service = LocaleService(
        loadLanguageCode: () async => null,
        persistLanguageCode: (code) async => persisted.add(code),
      );

      await service.setLocale(const Locale('tr'));

      expect(LocaleService.localeNotifier.value, const Locale('tr'));
      expect(persisted, ['tr']);
    });

    test('"cihaz dili"ne dönünce notifier null olur ve kayda null yazılır '
        '(kalıcı depoda anahtar silinir)', () async {
      final persisted = <String?>[];
      final service = LocaleService(
        loadLanguageCode: () async => 'tr',
        persistLanguageCode: (code) async => persisted.add(code),
      );

      await service.loadAndApply();
      expect(LocaleService.localeNotifier.value, const Locale('tr'));

      await service.setLocale(null);

      expect(LocaleService.localeNotifier.value, isNull);
      expect(persisted, [null]);
    });

    test('kalıcı depoya yazma tamamlanmadan ÖNCE bile notifier güncellenir '
        '(anında uygulama — kaydetme yavaş olsa da arayüz beklemez)', () async {
      final service = LocaleService(
        loadLanguageCode: () async => null,
        persistLanguageCode: (_) =>
            Future.delayed(const Duration(milliseconds: 50)),
      );

      final future = service.setLocale(const Locale('en'));
      expect(LocaleService.localeNotifier.value, const Locale('en'));
      await future;
    });

    test('elle seçilebilen diller supportedLocales ile aynı kümedir', () {
      expect(LocaleService.supportedLanguageCodes, {'tr', 'en'});
    });
  });
}
