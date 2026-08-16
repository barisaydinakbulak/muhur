import 'package:flutter/widgets.dart';

/// Uygulama yalnız iki dili destekler: `tr` ve `en`. Cihaz dil listesinde
/// (öncelik sırası ne olursa olsun) `languageCode == 'tr'` olan HERHANGİ bir
/// giriş varsa Türkçe seçilir; yoksa (liste boş/null dahil) İngilizce'ye
/// düşülür.
///
/// Not: `en` girişi arayıp bulunca İngilizce'ye geçen ("any en") yaklaşım
/// YANLIŞ — bazı cihazlarda birincil dil `tr` olsa da listede ikincil/yedek
/// olarak `en` de bulunabiliyor; bu durumda "any en" testi hatalı biçimde
/// İngilizce'yi seçer. Doğrusu `tr` varlığını aramak.
Locale resolveAppLocale(List<Locale>? deviceLocales) {
  final wantsTurkish =
      deviceLocales?.any((locale) => locale.languageCode == 'tr') ?? false;
  return wantsTurkish ? const Locale('tr') : const Locale('en');
}
