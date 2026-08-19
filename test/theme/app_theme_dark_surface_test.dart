import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muhur/theme/app_theme.dart';

/// Koyu temanın YÜZEY tonları — telefonda yapılan kullanılabilirlik
/// denetiminin iki bulgusu:
/// 1. "Dışa aktar"/"Harcama raporu" ikon kutucukları kart zemininde
///    kayboluyordu (kutucuk ile kart neredeyse aynı tondaydı),
/// 2. koyu zemin markanın "deri ciltli defter" sıcaklığından uzak, soğuk/
///    nötr bir siyah gibi okunuyordu.
///
/// Bu test ton SEÇİMİNİ değil, seçimin sağlaması gereken İLİŞKİLERİ kilitler
/// — palet ileride ince ayar görürse bu ilişkiler korunmalı.
double _contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = la > lb ? la : lb;
  final darker = la > lb ? lb : la;
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  test('koyu temada ikon kutucuğu kart zemininden ayırt edilebilir', () {
    final ratio = _contrastRatio(AppPalette.iconBoxBgDark, AppPalette.cardDark);
    expect(
      ratio,
      greaterThanOrEqualTo(1.35),
      reason:
          'İkon kutucuğu kart zeminine çok yakın — kutucuklar kayboluyor '
          '(ölçülen kontrast: $ratio)',
    );
  });

  test('koyu temada ikon kutucuğundaki ikon okunur kalır', () {
    final dark = MuhurColors(true);
    final ratio = _contrastRatio(dark.iconBoxFg, dark.iconBoxBg);
    expect(
      ratio,
      greaterThanOrEqualTo(3.0),
      reason:
          'Koyu petrol ikon koyu kutucuk zemininde kayboluyor '
          '(ölçülen kontrast: $ratio)',
    );

    // Aydınlıkta da aynı ilişki korunmalı.
    final light = MuhurColors(false);
    expect(
      _contrastRatio(light.iconBoxFg, light.iconBoxBg),
      greaterThanOrEqualTo(3.0),
    );
  });

  test('koyu temada kart zemini sayfa zemininden ayrışır', () {
    expect(
      _contrastRatio(AppPalette.cardDark, AppPalette.backgroundDark),
      greaterThan(1.1),
    );
  });

  test('koyu zemin nötr/soğuk siyah değil, petrol tonlu', () {
    final bg = AppPalette.backgroundDark;
    final r = (bg.r * 255).round();
    final g = (bg.g * 255).round();
    final b = (bg.b * 255).round();

    // Nötr gri/siyah OLMAMALI (üç kanal eşit değil).
    expect(r == g && g == b, isFalse, reason: 'Koyu zemin nötr siyaha düşmüş');
    // Petrol: yeşil kanal baskın, mavi kanal ondan geride — maviye çalan
    // "soğuk" siyah bu koşulu geçemez.
    expect(g, greaterThan(b), reason: 'Zemin maviye çalıyor (soğuk)');
    expect(g, greaterThan(r));
    expect(b, greaterThanOrEqualTo(r));

    // Saf siyaha yapışmamalı — sahada "neredeyse siyah" olarak raporlandı.
    expect(bg.computeLuminance(), greaterThan(0.009));
  });

  test('koyu tema ThemeData yeni zemini kullanır', () {
    expect(AppTheme.dark.scaffoldBackgroundColor, AppPalette.backgroundDark);
    expect(MuhurColors(true).iconBoxBg, AppPalette.iconBoxBgDark);
  });
}
