import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Geri bildirim formundaki kategori seçenekleri.
enum FeedbackCategory { bug, suggestion, other }

extension FeedbackCategoryKey on FeedbackCategory {
  /// Firestore'a yazılan sabit anahtar (l10n metninden bağımsız).
  String get key => switch (this) {
    FeedbackCategory.bug => 'bug',
    FeedbackCategory.suggestion => 'suggestion',
    FeedbackCategory.other => 'other',
  };
}

/// Kullanıcı hiç oturum açmamışken (teorik olarak anonim auth her zaman
/// aktif olduğu için pratikte olmaz) gönderim denenirse fırlatılır.
class FeedbackNoUserException implements Exception {}

/// Uygulama içi geri bildirimi KÖK `feedback` koleksiyonuna yazar (users
/// altında değil — saha triyajını kolaylaştırmak için bilinçli tasarım
/// kararı). `firestore.rules`: yalnız kimlikli kullanıcı kendi uid'siyle
/// CREATE edebilir; okuma/güncelleme/silme istemciye kapalı.
///
/// Gerçek Firestore/paket-bilgisi/uid çağrıları enjekte edilebilir
/// fonksiyonların arkasına sarılmıştır — testler gerçek Firebase'e
/// dokunmadan doğrulanabilir.
class FeedbackService {
  final Future<void> Function(Map<String, dynamic> data) _submit;
  final String? Function() _currentUid;
  final Future<({String version, String buildNumber})> Function()
  _getPackageInfo;

  FeedbackService({
    Future<void> Function(Map<String, dynamic> data)? submit,
    String? Function()? currentUid,
    Future<({String version, String buildNumber})> Function()? getPackageInfo,
  }) : _submit = submit ?? _defaultSubmit,
       _currentUid =
           currentUid ?? (() => FirebaseAuth.instance.currentUser?.uid),
       _getPackageInfo = getPackageInfo ?? _defaultPackageInfo;

  static Future<void> _defaultSubmit(Map<String, dynamic> data) {
    return FirebaseFirestore.instance.collection('feedback').add(data);
  }

  static Future<({String version, String buildNumber})>
  _defaultPackageInfo() async {
    final info = await PackageInfo.fromPlatform();
    return (version: info.version, buildNumber: info.buildNumber);
  }

  /// Formu Firestore'a yazar. [email] yalnız [contactOk] `true` ve boş
  /// değilse dahil edilir — aksi halde alan hiç yazılmaz.
  Future<void> submitFeedback({
    required FeedbackCategory category,
    required String message,
    required bool contactOk,
    String? email,
  }) async {
    final uid = _currentUid();
    if (uid == null) throw FeedbackNoUserException();

    final packageInfo = await _getPackageInfo();
    final trimmedEmail = email?.trim();

    await _submit({
      'uid': uid,
      'category': category.key,
      'message': message.trim(),
      'contactOk': contactOk,
      if (contactOk && trimmedEmail != null && trimmedEmail.isNotEmpty)
        'email': trimmedEmail,
      'appVersion': '${packageInfo.version}+${packageInfo.buildNumber}',
      'platform': defaultTargetPlatform.name,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
