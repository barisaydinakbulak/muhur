import 'package:firebase_analytics/firebase_analytics.dart';

/// Uygulamanın analitik olaylarını tek noktadan gönderen ince sarmalayıcı.
///
/// Ekranlar doğrudan `FirebaseAnalytics.instance`'a dokunmaz — bu servis
/// üzerinden çağırır. Gerçek gönderim [_logEvent] fonksiyonunun arkasına
/// saklanır ve testlerde enjekte edilebilir; ayrıca her çağrı kendi içinde
/// hatayı yutar (analitik asla uygulama akışını bozmamalı — ör. Firebase
/// henüz başlatılmamışken/test ortamında çağrılırsa sessizce yok sayılır).
class AnalyticsService {
  final Future<void> Function(String name, Map<String, Object>? parameters)
  _logEvent;

  AnalyticsService({
    Future<void> Function(String name, Map<String, Object>? parameters)?
    logEvent,
  }) : _logEvent = logEvent ?? _defaultLogEvent;

  static Future<void> _defaultLogEvent(
    String name,
    Map<String, Object>? parameters,
  ) {
    return FirebaseAnalytics.instance.logEvent(
      name: name,
      parameters: parameters,
    );
  }

  Future<void> _safeLog(String name, Map<String, Object>? parameters) async {
    try {
      await _logEvent(name, parameters);
    } catch (_) {
      // Analitik gönderimi başarısız olsa da kullanıcı akışını bozmayalım.
    }
  }

  /// Bir fatura/fiş taraması başladığında — [source]: camera/gallery/pdf/
  /// share/email.
  Future<void> scanStarted({required String source}) =>
      _safeLog('scan_started', {'source': source});

  /// Tarama modelden sonuç aldığında (başarısız/olumsuz olsa bile ayrıştırma
  /// tamamlandıysa) — [lowConfidence]: herhangi bir alan düşük güvenle mi
  /// okundu.
  Future<void> scanSucceeded({
    required String model,
    required bool lowConfidence,
  }) => _safeLog('scan_succeeded', {
    'model': model,
    'low_confidence': lowConfidence,
  });

  /// Tarama (yükleme veya ayrıştırma) hata ile sonuçlandığında — [reason]
  /// PII içermeyen kısa bir kategori (ör. hatanın tipi).
  Future<void> scanFailed({required String reason}) =>
      _safeLog('scan_failed', {'reason': reason});

  /// Ürün kasaya kaydedildiğinde — [source]: ai/manual.
  Future<void> productSaved({required String source}) =>
      _safeLog('product_saved', {'source': source});

  /// Ürün silindiğinde.
  Future<void> productDeleted() => _safeLog('product_deleted', null);

  /// Pro ekranı açıldığında — [trigger]: limit/profile.
  Future<void> proScreenShown({required String trigger}) =>
      _safeLog('pro_screen_shown', {'trigger': trigger});

  /// Kullanıcı "Pro'ya geç" butonuna dokunduğunda.
  Future<void> proInterest() => _safeLog('pro_interest', null);

  /// Kullanıcı limit duvarında "Şimdilik devam et" ile paywall'ı erteleyip
  /// ücretsiz limitin üstünde ürün eklemeye devam ettiğinde. GEÇİCİ —
  /// RevenueCat canlıya alınınca bu olay ve tetikleyen kaçış yolu kaldırılır.
  Future<void> proLimitBypass() => _safeLog('pro_limit_bypass', null);

  /// Bildirim izni akışı sonuçlandığında — [granted]: izin verildi mi.
  Future<void> notificationPermission({required bool granted}) =>
      _safeLog('notification_permission', {'granted': granted});

  /// İkinci El Doğrulama Kartı paylaşıldığında — [showAmount]/
  /// [showSerialNumber]: kullanıcının gizlilik tercihleri, [isPro]:
  /// filigransız mı gönderildi.
  Future<void> verificationCardShared({
    required bool showAmount,
    required bool showSerialNumber,
    required bool isPro,
  }) => _safeLog('verification_card_shared', {
    'show_amount': showAmount,
    'show_serial_number': showSerialNumber,
    'is_pro': isPro,
  });
}
