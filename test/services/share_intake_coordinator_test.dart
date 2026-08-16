import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/services/share_intake_coordinator.dart';
import 'package:muhur/services/share_intent_service.dart';

class _FakeShareIntentService implements ShareIntentService {
  ShareIntentResult? initial;
  final _streamController = StreamController<ShareIntentResult>.broadcast();

  void emit(ShareIntentResult result) => _streamController.add(result);

  @override
  Future<ShareIntentResult?> consumeInitialShare() async => initial;

  @override
  Stream<ShareIntentResult> shareStream() => _streamController.stream;
}

const _pdf = ShareIntentResult(
  files: [SharedFile(path: '/tmp/fatura.pdf', mimeType: 'application/pdf')],
);

void main() {
  test(
    'oturum açıkken (uid dolu) gelen paylaşım hemen events akışına düşer',
    () async {
      final fake = _FakeShareIntentService();
      final coordinator = ShareIntakeCoordinator(shareIntentService: fake);
      await coordinator.start();
      coordinator.updateAuthUid('u1');

      final results = <ShareIntentResult>[];
      coordinator.events.listen(results.add);

      fake.emit(_pdf);
      await Future<void>.delayed(Duration.zero);

      expect(results, hasLength(1));
      expect(results.single.file?.path, '/tmp/fatura.pdf');
      // Zaten uid varken bekletme YOK — takePending boş kalmalı.
      expect(coordinator.takePending(), isNull);
    },
  );

  test('karşılama ekranındayken (uid null) gelen paylaşım bekletilir, oturum '
      'açılınca takePending ile senkron alınabilir', () async {
    final fake = _FakeShareIntentService();
    final coordinator = ShareIntakeCoordinator(shareIntentService: fake);
    await coordinator.start();
    // updateAuthUid hiç çağrılmadı -> uid null, henüz karşılama ekranı.

    final results = <ShareIntentResult>[];
    coordinator.events.listen(results.add);

    fake.emit(_pdf);
    await Future<void>.delayed(Duration.zero);

    // Henüz oturum yok: events akışına DÜŞMEMELİ.
    expect(results, isEmpty);

    coordinator.updateAuthUid('u1');
    // Senkron alınabilmeli — mikrotask/stream beklemeye gerek yok.
    final pending = coordinator.takePending();
    expect(pending?.file?.path, '/tmp/fatura.pdf');
    // Tek seferlik: ikinci çağrıda null.
    expect(coordinator.takePending(), isNull);
  });

  test(
    'cold start: uygulama kapalıyken gelen initial paylaşım da bekletilir',
    () async {
      final fake = _FakeShareIntentService()..initial = _pdf;
      final coordinator = ShareIntakeCoordinator(shareIntentService: fake);
      await coordinator.start();

      coordinator.updateAuthUid('u1');
      expect(coordinator.takePending()?.file?.path, '/tmp/fatura.pdf');
    },
  );

  test(
    'karşılama ekranında art arda paylaşım gelirse yalnız sonuncusu tutulur',
    () async {
      final fake = _FakeShareIntentService();
      final coordinator = ShareIntakeCoordinator(shareIntentService: fake);
      await coordinator.start();

      fake.emit(_pdf);
      await Future<void>.delayed(Duration.zero);
      const second = ShareIntentResult(
        files: [SharedFile(path: '/tmp/ikinci.jpg', mimeType: 'image/jpeg')],
      );
      fake.emit(second);
      await Future<void>.delayed(Duration.zero);

      coordinator.updateAuthUid('u1');
      expect(coordinator.takePending()?.file?.path, '/tmp/ikinci.jpg');
    },
  );

  test(
    'desteklenmeyen tür de aynı bekletme/iletme mantığından geçer',
    () async {
      final fake = _FakeShareIntentService();
      final coordinator = ShareIntakeCoordinator(shareIntentService: fake);
      await coordinator.start();
      coordinator.updateAuthUid('u1');

      final results = <ShareIntentResult>[];
      coordinator.events.listen(results.add);

      fake.emit(const ShareIntentResult(unsupported: true));
      await Future<void>.delayed(Duration.zero);

      expect(results.single.unsupported, isTrue);
      expect(results.single.file, isNull);
    },
  );
}
