import 'package:flutter/material.dart';

import '../services/locale_service.dart';

/// Yayındaki gizlilik politikası (Firebase Hosting — bkz. `hosting/`), dil
/// bazında iki ayrı sayfa: Play Console'daki gizlilik URL'i TR sürümle AYNI
/// (mağaza formunda tek adres var), uygulama içi bağlantı ise EFEKTİF dile
/// göre TR/EN arasında seçim yapar — İngilizce kullanan birine Türkçe yasal
/// metin göstermek/dinlemek kullanıcı güveni sorunu.
final Uri privacyPolicyUriTr = Uri.parse(
  'https://muhur-kasa.web.app/gizlilik.html',
);
final Uri privacyPolicyUriEn = Uri.parse(
  'https://muhur-kasa.web.app/privacy.html',
);

/// Apple'ın standart EULA'sı — kendi kullanım şartlarımızı yazmıyoruz,
/// App Store Connect'te de bu standart sözleşme seçili. Guideline 3.1.2(c)
/// abonelik sunan uygulamalarda bu linkin UYGULAMA İÇİNDE görünmesini
/// zorunlu tutuyor (App Store metadata'da ayrıca App Description'a da
/// eklenir — bkz. DURUM.md).
final Uri termsOfUseUri = Uri.parse(
  'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/',
);

/// Gizlilik/kullanım şartları bağlantıları için EFEKTİF dil kodu: önce
/// [LocaleService.localeNotifier] (profilden elle seçim — `null` ise "cihaz
/// dili" demektir), o `null` ise `Localizations.localeOf(context)` üzerinden
/// [MuhurApp]'in zaten çözdüğü dil. Uygulama yalnız tr/en destekliyor;
/// `tr` DIŞINDAKİ her kod İngilizce sayılır.
String effectiveLegalLanguageCode(BuildContext context) {
  return (LocaleService.localeNotifier.value ?? Localizations.localeOf(context))
      .languageCode;
}

/// [effectiveLegalLanguageCode]'a göre gösterilecek gizlilik politikası
/// adresi.
Uri effectivePrivacyPolicyUri(BuildContext context) {
  return effectiveLegalLanguageCode(context) == 'tr'
      ? privacyPolicyUriTr
      : privacyPolicyUriEn;
}
