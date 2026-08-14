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

  // Koyu tema
  static const Color primaryDark = Color(0xFF3FA79A);
  static const Color backgroundDark = Color(0xFF0F1716);
  static const Color inkDark = Color(0xFFF7F9F8);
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
