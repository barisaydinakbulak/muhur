import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/firestore_product_repository.dart';
import '../l10n/generated/app_localizations.dart';
import '../models/product.dart';
import '../screens/product_detail_screen.dart';
import 'analytics_service.dart';

const _askedPrefKey = 'muhur_notif_permission_asked';
const _firstProductPrefKey = 'muhur_first_product_saved';

/// Garanti bildirimleri için izin akışı + FCM token kaydı + bildirime
/// dokununca ilgili ürüne yönlendirme.
///
/// Firebase/SharedPreferences çağrıları enjekte edilebilir fonksiyonlar
/// arkasına sarılmıştır — testler gerçek Firebase'e dokunmadan izin akışını
/// doğrulayabilir (bkz. test/services/notification_service_test.dart).
class NotificationService {
  final Future<AuthorizationStatus> Function() _requestPermission;
  final Future<String?> Function() _getToken;
  final Future<void> Function(String uid, String token) _registerToken;
  final Future<bool> Function() _hasAskedBefore;
  final Future<void> Function() _markAsked;
  final Future<bool> Function() _hasSavedFirstProduct;
  final Future<void> Function() _markFirstProductSaved;
  final Stream<String> Function() _onTokenRefresh;
  final AnalyticsService _analytics;

  NotificationService({
    Future<AuthorizationStatus> Function()? requestPermission,
    Future<String?> Function()? getToken,
    Future<void> Function(String uid, String token)? registerToken,
    Future<bool> Function()? hasAskedBefore,
    Future<void> Function()? markAsked,
    Future<bool> Function()? hasSavedFirstProduct,
    Future<void> Function()? markFirstProductSaved,
    Stream<String> Function()? onTokenRefresh,
    AnalyticsService? analyticsService,
  }) : _requestPermission = requestPermission ?? _defaultRequestPermission,
       _getToken = getToken ?? FirebaseMessaging.instance.getToken,
       _registerToken = registerToken ?? _defaultRegisterToken,
       _hasAskedBefore = hasAskedBefore ?? (() => _readFlag(_askedPrefKey)),
       _markAsked = markAsked ?? (() => _writeFlag(_askedPrefKey)),
       _hasSavedFirstProduct =
           hasSavedFirstProduct ?? (() => _readFlag(_firstProductPrefKey)),
       _markFirstProductSaved =
           markFirstProductSaved ?? (() => _writeFlag(_firstProductPrefKey)),
       _onTokenRefresh =
           onTokenRefresh ?? (() => FirebaseMessaging.instance.onTokenRefresh),
       _analytics = analyticsService ?? AnalyticsService();

  static Future<AuthorizationStatus> _defaultRequestPermission() async {
    final settings = await FirebaseMessaging.instance.requestPermission();
    return settings.authorizationStatus;
  }

  static Future<void> _defaultRegisterToken(String uid, String token) {
    return FirebaseFirestore.instance.collection('users').doc(uid).set({
      'fcmTokens': FieldValue.arrayUnion([token]),
    }, SetOptions(merge: true));
  }

  static Future<bool> _readFlag(String key) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(key) ?? false;
  }

  static Future<void> _writeFlag(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, true);
  }

  /// İlk ürün kaydedildikten sonra çağrılır. Yalnızca uygulama ömründe bir
  /// kez (kullanıcının ilk ürününden sonra) gerekçeli izin dialoğunu tetikler
  /// — sonraki ürün kayıtlarında hiçbir şey yapmaz.
  Future<void> onProductSaved(
    BuildContext context, {
    required String uid,
  }) async {
    if (await _hasSavedFirstProduct()) return;
    await _markFirstProductSaved();
    if (!context.mounted) return;
    await maybeRequestPermission(context, uid: uid);
  }

  /// Daha önce sorulmadıysa gerekçeli bir dialog gösterir; kabul edilirse
  /// izin ister ve token'ı kaydeder. Reddedilirse ya da daha önce
  /// sorulduysa bir daha zorlamaz (SharedPreferences işareti).
  Future<void> maybeRequestPermission(
    BuildContext context, {
    required String uid,
  }) async {
    if (await _hasAskedBefore()) return;
    if (!context.mounted) return;

    final proceed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.of(context).notifPermissionTitle),
        content: Text(AppLocalizations.of(context).notifPermissionBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(AppLocalizations.of(context).notNow),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(AppLocalizations.of(context).allowPermission),
          ),
        ],
      ),
    );

    await _markAsked();
    if (proceed != true) return;
    await requestPermissionAndRegister(uid: uid);
  }

  /// Sistem izin diyaloğunu gösterir; verilirse FCM token'ı alır ve
  /// `users/{uid}.fcmTokens`'a ekler. Token yenilenirse de güncel tutar.
  Future<void> requestPermissionAndRegister({required String uid}) async {
    final status = await _requestPermission();
    final granted =
        status == AuthorizationStatus.authorized ||
        status == AuthorizationStatus.provisional;
    unawaited(_analytics.notificationPermission(granted: granted));
    if (status == AuthorizationStatus.denied ||
        status == AuthorizationStatus.notDetermined) {
      return;
    }
    final token = await _getToken();
    if (token != null) {
      await _registerToken(uid, token);
    }
    _onTokenRefresh().listen((newToken) {
      _registerToken(uid, newToken);
    });
  }

  /// Bildirime dokununca (arka planda veya kapalıyken) ilgili ürünün detay
  /// sayfasına gider. Uygulama açılışında bir kez çağrılır.
  static void configureTapHandling(GlobalKey<NavigatorState> navigatorKey) {
    FirebaseMessaging.onMessageOpenedApp.listen(
      (message) => _openProductFromMessage(message, navigatorKey),
    );
    FirebaseMessaging.instance.getInitialMessage().then((message) {
      if (message != null) _openProductFromMessage(message, navigatorKey);
    });
  }

  static Future<void> _openProductFromMessage(
    RemoteMessage message,
    GlobalKey<NavigatorState> navigatorKey,
  ) async {
    final productId = message.data['productId'] as String?;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (productId == null || productId.isEmpty || uid == null) return;

    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('products')
        .doc(productId)
        .get();
    final data = doc.data();
    if (data == null) return;

    final navState = navigatorKey.currentState;
    if (navState == null) return;
    navState.push(
      MaterialPageRoute(
        builder: (_) => ProductDetailScreen(
          product: Product.fromMap(data),
          repository: FirestoreProductRepository(uid: uid),
        ),
      ),
    );
  }
}
