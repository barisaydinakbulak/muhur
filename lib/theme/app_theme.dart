import 'package:flutter/material.dart';

/// Mühür uygulamasının renk paleti — hex değerlerinin tek kaynağı burasıdır.
class AppPalette {
  AppPalette._();

  // Aydınlık tema
  static const Color primary = Color(0xFF0D5C55);
  static const Color accent = Color(0xFFEFA53C);
  static const Color danger = Color(0xFFE05B4E);
  static const Color success = Color(0xFF2FA274);
  static const Color background = Color(0xFFF7F9F8);
  static const Color ink = Color(0xFF122421);

  // Aydınlık — kasa ekranı için yumuşak/kart tonları
  static const Color card = Colors.white;
  static const Color cardBorder = Color(0xFFE3E9E7);
  static const Color sectionLabel = Color(0xFF7B8B86);
  static const Color iconBoxBg = Color(0xFFE2EEEC);

  static const Color warningBg = Color(0xFFFCF1DD);
  static const Color warningBorder = Color(0xFFF2D9AC);
  static const Color warningText = Color(0xFF7A5210);

  static const Color chipGreenBg = Color(0xFFE1F1E9);
  static const Color chipGreenText = Color(0xFF1E7A54);
  static const Color chipAmberBg = Color(0xFFFCEED6);
  static const Color chipAmberText = Color(0xFF9A6A10);
  static const Color chipRedBg = Color(0xFFF9E2DF);
  static const Color chipRedText = Color(0xFFB03A2E);

  // Koyu tema
  static const Color primaryDark = Color(0xFF3FA79A);
  static const Color backgroundDark = Color(0xFF0F1716);
  static const Color inkDark = Color(0xFFF7F9F8);

  // Koyu — kasa ekranı için yumuşak/kart tonları
  static const Color cardDark = Color(0xFF17211F);
  static const Color cardBorderDark = Color(0xFF243330);
  static const Color sectionLabelDark = Color(0xFF8FA39D);
  static const Color iconBoxBgDark = Color(0xFF1E2B28);

  static const Color warningBgDark = Color(0xFF2B2412);
  static const Color warningBorderDark = Color(0xFF4A3B1A);
  static const Color warningTextDark = Color(0xFFE9C27A);

  static const Color chipGreenBgDark = Color(0xFF163326);
  static const Color chipGreenTextDark = Color(0xFF6FCB9F);
  static const Color chipAmberBgDark = Color(0xFF3A2C12);
  static const Color chipAmberTextDark = Color(0xFFE8B565);
  static const Color chipRedBgDark = Color(0xFF3A1E1A);
  static const Color chipRedTextDark = Color(0xFFF29188);

  // Pro ekranı (konsept 04) — sabit koyu petrol degrade, aydınlık/karanlık
  // temadan bağımsız (paywall her zaman aynı görünür).
  static const Color proBackgroundTop = Color(0xFF0D3A36);
  static const Color proBackgroundBottom = Color(0xFF0D5C55);
  static const Color proInk = Color(0xFFEAF4F2);
  static const Color proSubtitle = Color(0xFFBCD6D1);
  static const Color proCheck = Color(0xFF7FD6B7);
}

/// Aydınlık/koyu temaya göre kasa ekranı token'larını çözer — ham [Color]
/// yazmak yerine ekranlarda bunu kullan.
class MuhurColors {
  final bool isDark;
  const MuhurColors(this.isDark);

  factory MuhurColors.of(BuildContext context) =>
      MuhurColors(Theme.of(context).brightness == Brightness.dark);

  Color get card => isDark ? AppPalette.cardDark : AppPalette.card;
  Color get cardBorder =>
      isDark ? AppPalette.cardBorderDark : AppPalette.cardBorder;
  Color get sectionLabel =>
      isDark ? AppPalette.sectionLabelDark : AppPalette.sectionLabel;
  Color get iconBoxBg =>
      isDark ? AppPalette.iconBoxBgDark : AppPalette.iconBoxBg;

  Color get warningBg =>
      isDark ? AppPalette.warningBgDark : AppPalette.warningBg;
  Color get warningBorder =>
      isDark ? AppPalette.warningBorderDark : AppPalette.warningBorder;
  Color get warningText =>
      isDark ? AppPalette.warningTextDark : AppPalette.warningText;

  Color get ringRed => AppPalette.danger;
  Color get ringAmber => AppPalette.accent;
  Color get ringGreen => isDark ? AppPalette.primaryDark : AppPalette.success;

  Color chipBg(DayBucket bucket) => switch (bucket) {
    DayBucket.green =>
      isDark ? AppPalette.chipGreenBgDark : AppPalette.chipGreenBg,
    DayBucket.amber =>
      isDark ? AppPalette.chipAmberBgDark : AppPalette.chipAmberBg,
    DayBucket.red => isDark ? AppPalette.chipRedBgDark : AppPalette.chipRedBg,
  };

  Color chipText(DayBucket bucket) => switch (bucket) {
    DayBucket.green =>
      isDark ? AppPalette.chipGreenTextDark : AppPalette.chipGreenText,
    DayBucket.amber =>
      isDark ? AppPalette.chipAmberTextDark : AppPalette.chipAmberText,
    DayBucket.red =>
      isDark ? AppPalette.chipRedTextDark : AppPalette.chipRedText,
  };
}

/// Gün çipi renk kovası: >90 yeşil, 31-90 amber, <=30 kırmızı.
enum DayBucket { green, amber, red }

/// [remainingDays] için gün çipi kovasını döner — kart listelerinde kullanılır.
DayBucket dayBucketFor(int remainingDays) {
  if (remainingDays <= 30) return DayBucket.red;
  if (remainingDays <= 90) return DayBucket.amber;
  return DayBucket.green;
}

/// Mühür uygulamasının Material 3 temaları.
class AppTheme {
  AppTheme._();

  static ThemeData get light {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppPalette.primary,
      brightness: Brightness.light,
      primary: AppPalette.primary,
      secondary: AppPalette.accent,
      error: AppPalette.danger,
      surface: AppPalette.background,
      onSurface: AppPalette.ink,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppPalette.background,
      appBarTheme: AppBarTheme(
        backgroundColor: AppPalette.background,
        foregroundColor: AppPalette.ink,
        elevation: 0,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppPalette.accent,
        foregroundColor: AppPalette.ink,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppPalette.ink,
        contentTextStyle: const TextStyle(color: AppPalette.background),
      ),
    );
  }

  static ThemeData get dark {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppPalette.primaryDark,
      brightness: Brightness.dark,
      primary: AppPalette.primaryDark,
      secondary: AppPalette.accent,
      error: AppPalette.danger,
      surface: AppPalette.backgroundDark,
      onSurface: AppPalette.inkDark,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppPalette.backgroundDark,
      appBarTheme: AppBarTheme(
        backgroundColor: AppPalette.backgroundDark,
        foregroundColor: AppPalette.inkDark,
        elevation: 0,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppPalette.accent,
        foregroundColor: AppPalette.inkDark,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppPalette.primaryDark,
        contentTextStyle: const TextStyle(color: AppPalette.backgroundDark),
      ),
    );
  }
}
