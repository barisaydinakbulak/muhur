import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/services/analytics_service.dart';

void main() {
  group('AnalyticsService', () {
    test(
      'scanStarted, doğru olay adı ve source parametresiyle gönderir',
      () async {
        String? loggedName;
        Map<String, Object?>? loggedParams;
        final service = AnalyticsService(
          logEvent: (name, parameters) async {
            loggedName = name;
            loggedParams = parameters;
          },
        );

        await service.scanStarted(source: 'camera');

        expect(loggedName, 'scan_started');
        expect(loggedParams, {'source': 'camera'});
      },
    );

    test('scanSucceeded, model ve low_confidence gönderir', () async {
      String? loggedName;
      Map<String, Object?>? loggedParams;
      final service = AnalyticsService(
        logEvent: (name, parameters) async {
          loggedName = name;
          loggedParams = parameters;
        },
      );

      await service.scanSucceeded(model: 'claude-haiku', lowConfidence: true);

      expect(loggedName, 'scan_succeeded');
      expect(loggedParams, {'model': 'claude-haiku', 'low_confidence': true});
    });

    test('scanFailed, reason gönderir', () async {
      String? loggedName;
      Map<String, Object?>? loggedParams;
      final service = AnalyticsService(
        logEvent: (name, parameters) async {
          loggedName = name;
          loggedParams = parameters;
        },
      );

      await service.scanFailed(reason: 'FirebaseException');

      expect(loggedName, 'scan_failed');
      expect(loggedParams, {'reason': 'FirebaseException'});
    });

    test('productSaved, source gönderir', () async {
      final names = <String>[];
      final params = <Map<String, Object?>?>[];
      final service = AnalyticsService(
        logEvent: (name, parameters) async {
          names.add(name);
          params.add(parameters);
        },
      );

      await service.productSaved(source: 'ai');
      await service.productSaved(source: 'manual');

      expect(names, ['product_saved', 'product_saved']);
      expect(params[0], {'source': 'ai'});
      expect(params[1], {'source': 'manual'});
    });

    test('productDeleted, parametresiz gönderir', () async {
      String? loggedName;
      Map<String, Object?>? loggedParams = const {'unset': true};
      final service = AnalyticsService(
        logEvent: (name, parameters) async {
          loggedName = name;
          loggedParams = parameters;
        },
      );

      await service.productDeleted();

      expect(loggedName, 'product_deleted');
      expect(loggedParams, isNull);
    });

    test('proScreenShown, trigger gönderir', () async {
      String? loggedName;
      Map<String, Object?>? loggedParams;
      final service = AnalyticsService(
        logEvent: (name, parameters) async {
          loggedName = name;
          loggedParams = parameters;
        },
      );

      await service.proScreenShown(trigger: 'limit');

      expect(loggedName, 'pro_screen_shown');
      expect(loggedParams, {'trigger': 'limit'});
    });

    test('proInterest, parametresiz gönderir', () async {
      String? loggedName;
      final service = AnalyticsService(
        logEvent: (name, parameters) async {
          loggedName = name;
        },
      );

      await service.proInterest();

      expect(loggedName, 'pro_interest');
    });

    test('notificationPermission, granted gönderir', () async {
      final names = <String>[];
      final params = <Map<String, Object?>?>[];
      final service = AnalyticsService(
        logEvent: (name, parameters) async {
          names.add(name);
          params.add(parameters);
        },
      );

      await service.notificationPermission(granted: true);
      await service.notificationPermission(granted: false);

      expect(names, ['notification_permission', 'notification_permission']);
      expect(params[0], {'granted': true});
      expect(params[1], {'granted': false});
    });

    test('logEvent hata fırlatırsa yutulur, çağırana ulaşmaz', () async {
      final service = AnalyticsService(
        logEvent: (name, parameters) async {
          throw StateError('ağ hatası');
        },
      );

      await expectLater(service.scanStarted(source: 'camera'), completes);
    });
  });
}
