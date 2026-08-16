import 'dart:async';

import 'share_intent_service.dart';

/// Paylaşımla gelen dosyayı oturum durumuna göre yönlendirir.
///
/// Kullanıcı oturum açmışsa (`updateAuthUid` en son non-null uid ile
/// çağrıldıysa) gelen paylaşım hemen [events] akışına eklenir — uygulama
/// zaten açıkken (Kasa ekranındayken) gelen paylaşımlar böyle işlenir.
///
/// Kullanıcı henüz karşılama ekranındaysa (`uid == null`) paylaşım bellekte
/// bekletilir; oturum açılınca [takePending] ile TEK SEFERLİK, senkron olarak
/// alınabilir (Kasa ekranı kurulurken constructor parametresi olarak
/// geçirilmek üzere — asenkron/stream teslimindeki yarış koşulundan kaçınmak
/// için kasıtlı olarak senkron).
///
/// `receive_sharing_intent` platform kanalından tamamen bağımsız test
/// edilebilmesi için [ShareIntentService] enjekte edilir.
class ShareIntakeCoordinator {
  final ShareIntentService shareIntentService;
  final _eventsController = StreamController<ShareIntentResult>.broadcast();

  StreamSubscription<ShareIntentResult>? _sub;
  ShareIntentResult? _pending;
  String? _uid;
  bool _started = false;

  ShareIntakeCoordinator({required this.shareIntentService});

  /// Uygulama başlangıcında bir kez çağrılmalı. Kapalıyken paylaşımla
  /// açıldıysa o dosyayı da (initial) okur.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    _sub = shareIntentService.shareStream().listen(_handle);
    final initial = await shareIntentService.consumeInitialShare();
    if (initial != null) _handle(initial);
  }

  /// Uygulama açıkken (Kasa ekranı zaten kuruluyken) gelen paylaşımlar.
  Stream<ShareIntentResult> get events => _eventsController.stream;

  void _handle(ShareIntentResult result) {
    if (_uid != null) {
      _eventsController.add(result);
    } else {
      // En son gelen paylaşım kazanır — kullanıcı art arda birkaç dosya
      // paylaşıp karşılama ekranında oyalanırsa yalnız sonuncusu işlenir.
      _pending = result;
    }
  }

  /// main.dart'taki auth akışı her değiştiğinde çağrılır.
  void updateAuthUid(String? uid) {
    _uid = uid;
  }

  /// Oturum açıldığında bekleyen paylaşımı tek seferlik, senkron olarak alır
  /// (varsa). İkinci çağrıda `null` döner.
  ShareIntentResult? takePending() {
    final result = _pending;
    _pending = null;
    return result;
  }

  void dispose() {
    _sub?.cancel();
    _eventsController.close();
  }
}
