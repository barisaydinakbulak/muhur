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

  /// Koyu zemin: nötr/soğuk siyah DEĞİL — markanın "deri ciltli defter"
  /// kimliğine yakın, hafif sıcak petrol tonlu bir siyah (R kanalı bilinçli
  /// olarak yükseltildi; eski `0xFF0F1716` sahada saf siyah gibi okunuyordu).
  static const Color backgroundDark = Color(0xFF141C19);
  static const Color inkDark = Color(0xFFF7F9F8);

  // Koyu — kasa ekranı için yumuşak/kart tonları
  static const Color cardDark = Color(0xFF1C2724);
  static const Color cardBorderDark = Color(0xFF2B3936);
  static const Color sectionLabelDark = Color(0xFF8FA39D);

  /// İkon kutucuğunun koyu zemini — kartın ÜSTÜNDE durur, o yüzden
  /// [cardDark]'tan belirgin biçimde açık olmalı. Eski `0xFF1E2B28` kart
  /// zeminine çok yakındı ve kutucuklar kaybolmuş görünüyordu.
  static const Color iconBoxBgDark = Color(0xFF294541);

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

  // Pro "etkin" kutlama ekranı (`pro_unlocked_screen.dart`) — koyu petrol
  // zeminin üstündeki cam katmanlar. Beyaz/amber alfa değerleri ekranlara
  // gömülmesin diye token: hex'in tek kaynağı bu dosya.
  static const Color proCardBg = Color(0x14FFFFFF);
  static const Color proCardBorder = Color(0x24FFFFFF);
  static const Color proMedallionBg = Color(0x1AFFFFFF);
  static const Color proRingTrack = Color(0x1FFFFFFF);

  /// Perk ikon kutusunun amber zemini (accent'in düşük alfalı hali).
  static const Color proAccentSoft = Color(0x2EEFA53C);

  /// Mühür medalyonunun arkasındaki amber ışıma (radyal degradenin merkezi).
  static const Color proGlow = Color(0x33EFA53C);

  // Kasa hero kartı — sabit koyu petrol degrade, Pro ekranıyla aynı aileden
  // ama kasada her zaman görünen imza öğe olduğu için ayrı token'lar.
  static const Color heroBackgroundTop = Color(0xFF0D3A36);
  static const Color heroBackgroundBottom = Color(0xFF0D5C55);
  static const Color heroInk = Color(0xFFEAF4F2);
  static const Color heroSubtitleInk = Color(0xFFBCD6D1);

  // Kategori kutuları — pastel zemin + kategoriye özgü dolu renk. Aydınlık/
  // koyu çift olarak tanımlanır (koyu temada koyulaştırılmış tonlar).
  static const Color catElectronicsBgLight = Color(0xFFE3EAFB);
  static const Color catElectronicsFgLight = Color(0xFF3E63C2);
  static const Color catElectronicsBgDark = Color(0xFF1E2740);
  static const Color catElectronicsFgDark = Color(0xFF8FA8EC);

  static const Color catApplianceBgLight = Color(0xFFDCF3EF);
  static const Color catApplianceFgLight = Color(0xFF1E8F7F);
  static const Color catApplianceBgDark = Color(0xFF15302B);
  static const Color catApplianceFgDark = Color(0xFF5FC9B4);

  static const Color catFurnitureBgLight = Color(0xFFF3E7D8);
  static const Color catFurnitureFgLight = Color(0xFFA1723A);
  static const Color catFurnitureBgDark = Color(0xFF362718);
  static const Color catFurnitureFgDark = Color(0xFFD9AB74);

  static const Color catClothingBgLight = Color(0xFFFBE4EC);
  static const Color catClothingFgLight = Color(0xFFC15C87);
  static const Color catClothingBgDark = Color(0xFF3A222B);
  static const Color catClothingFgDark = Color(0xFFE993B4);

  static const Color catJewelryBgLight = Color(0xFFEFE3FB);
  static const Color catJewelryFgLight = Color(0xFF7C4DC4);
  static const Color catJewelryBgDark = Color(0xFF2C2140);
  static const Color catJewelryFgDark = Color(0xFFB794E8);

  static const Color catSportsBgLight = Color(0xFFE1F3DD);
  static const Color catSportsFgLight = Color(0xFF3F9142);
  static const Color catSportsBgDark = Color(0xFF1C3020);
  static const Color catSportsFgDark = Color(0xFF7FC988);

  static const Color catAutoBgLight = Color(0xFFE6E9EE);
  static const Color catAutoFgLight = Color(0xFF57687D);
  static const Color catAutoBgDark = Color(0xFF262B33);
  static const Color catAutoFgDark = Color(0xFF9DACC0);

  static const Color catGardenBgLight = Color(0xFFE3F1D9);
  static const Color catGardenFgLight = Color(0xFF548A34);
  static const Color catGardenBgDark = Color(0xFF232F1B);
  static const Color catGardenFgDark = Color(0xFF92C471);

  static const Color catToysBgLight = Color(0xFFFCE8D6);
  static const Color catToysFgLight = Color(0xFFC97A2C);
  static const Color catToysBgDark = Color(0xFF3A2A17);
  static const Color catToysFgDark = Color(0xFFE8A868);

  static const Color catToolsBgLight = Color(0xFFEAEAEC);
  static const Color catToolsFgLight = Color(0xFF6B6F76);
  static const Color catToolsBgDark = Color(0xFF2A2B2E);
  static const Color catToolsFgDark = Color(0xFFAEB2BA);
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

  /// [iconBoxBg] üstündeki ikonun rengi. Koyu temada AÇIK petrol şart —
  /// koyu petrol (`AppPalette.primary`) koyu kutucuk zemininde ~1.3
  /// kontrastla kayboluyordu (bkz. `app_theme_dark_surface_test.dart`).
  Color get iconBoxFg => isDark ? AppPalette.primaryDark : AppPalette.primary;

  Color get warningBg =>
      isDark ? AppPalette.warningBgDark : AppPalette.warningBg;
  Color get warningBorder =>
      isDark ? AppPalette.warningBorderDark : AppPalette.warningBorder;
  Color get warningText =>
      isDark ? AppPalette.warningTextDark : AppPalette.warningText;

  /// Kart zemini için dikey ince degrade (üstten alta) — tasarım v2 "ışık +
  /// derinlik" katmanı. Ürün satırı, güven kartı, detay bilgi kartı, belge
  /// kartı bunu kullanır; ham [Color] gömme.
  List<Color> get cardGradient => isDark
      ? const [Color(0xFF202B28), Color(0xFF1A2522)]
      : const [Colors.white, Color(0xFFF7FAF9)];

  /// [cardGradient] ile eşleşen yumuşak kart gölgesi.
  List<BoxShadow> get cardShadow => isDark
      ? [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ]
      : [
          BoxShadow(
            color: AppPalette.primary.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ];

  /// Ayarlardaki segmentli seçim (Profil'deki "GÖRÜNÜM" ve "DİL" kartları)
  /// için seçili seçeneğin mürekkebi. Açık temada koyu petrol, koyu temada
  /// açık petrol — ikisinde de kendi zemininde okunur kalır. Seçiliyi DOLU
  /// petrolle boyamak koyu temada beyaz yazıyla düşük kontrast veriyordu;
  /// bu yüzden "tonlu zemin + renkli kenarlık + renkli mürekkep" düzeni.
  Color get selectionInk =>
      isDark ? AppPalette.primaryDark : AppPalette.primary;

  Color get selectionBg => selectionInk.withValues(alpha: isDark ? 0.18 : 0.10);

  Color get selectionBorder =>
      selectionInk.withValues(alpha: isDark ? 0.55 : 0.45);

  /// Hero kartının sağ-üst köşesinden yayılan radyal ışıma rengi — koyu
  /// temada belirgin, açıkta hafif.
  Color get heroGlow => isDark
      ? AppPalette.primaryDark.withValues(alpha: 0.35)
      : AppPalette.primaryDark.withValues(alpha: 0.15);

  /// Üst bardaki "Mühür" marka yazısı — açık temada petrol, koyu temada
  /// yüksek kontrastlı mürekkep (petrol koyu zeminde kayboluyordu).
  Color get brandInk => isDark ? AppPalette.inkDark : AppPalette.primary;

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

  /// Kategori kutusunun pastel zemin rengi — bilinmeyen/`other` kategori
  /// mevcut nötr ikon kutusu tonuna düşer.
  Color categoryBg(String categoryId) => switch (categoryId) {
    'electronics' =>
      isDark
          ? AppPalette.catElectronicsBgDark
          : AppPalette.catElectronicsBgLight,
    'appliance' =>
      isDark ? AppPalette.catApplianceBgDark : AppPalette.catApplianceBgLight,
    'furniture' =>
      isDark ? AppPalette.catFurnitureBgDark : AppPalette.catFurnitureBgLight,
    'clothing' =>
      isDark ? AppPalette.catClothingBgDark : AppPalette.catClothingBgLight,
    'jewelry' =>
      isDark ? AppPalette.catJewelryBgDark : AppPalette.catJewelryBgLight,
    'sports' =>
      isDark ? AppPalette.catSportsBgDark : AppPalette.catSportsBgLight,
    'auto' => isDark ? AppPalette.catAutoBgDark : AppPalette.catAutoBgLight,
    'garden' =>
      isDark ? AppPalette.catGardenBgDark : AppPalette.catGardenBgLight,
    'toys' => isDark ? AppPalette.catToysBgDark : AppPalette.catToysBgLight,
    'tools' => isDark ? AppPalette.catToolsBgDark : AppPalette.catToolsBgLight,
    _ => iconBoxBg,
  };

  /// Kategori kutusu için ÇİFT-TON degrade zemin (üstten alta) — [categoryBg]
  /// tek rengini kategoriye özgü hue'dan türetilmiş iki tona genişletir.
  /// Açıkta üst ton beyaza yaklaşır (hafif ışık), koyuda üst ton kendi
  /// [categoryFg] rengine yaklaşır (hafif parlama).
  List<Color> categoryGradient(String categoryId) {
    final bg = categoryBg(categoryId);
    final fg = categoryFg(categoryId);
    final top = isDark
        ? Color.lerp(bg, fg, 0.16)!
        : Color.lerp(bg, Colors.white, 0.55)!;
    return [top, bg];
  }

  /// Kategori kutusundaki dolu ikonun rengi — [categoryBg] ile eşleşen çift.
  Color categoryFg(String categoryId) => switch (categoryId) {
    'electronics' =>
      isDark
          ? AppPalette.catElectronicsFgDark
          : AppPalette.catElectronicsFgLight,
    'appliance' =>
      isDark ? AppPalette.catApplianceFgDark : AppPalette.catApplianceFgLight,
    'furniture' =>
      isDark ? AppPalette.catFurnitureFgDark : AppPalette.catFurnitureFgLight,
    'clothing' =>
      isDark ? AppPalette.catClothingFgDark : AppPalette.catClothingFgLight,
    'jewelry' =>
      isDark ? AppPalette.catJewelryFgDark : AppPalette.catJewelryFgLight,
    'sports' =>
      isDark ? AppPalette.catSportsFgDark : AppPalette.catSportsFgLight,
    'auto' => isDark ? AppPalette.catAutoFgDark : AppPalette.catAutoFgLight,
    'garden' =>
      isDark ? AppPalette.catGardenFgDark : AppPalette.catGardenFgLight,
    'toys' => isDark ? AppPalette.catToysFgDark : AppPalette.catToysFgLight,
    'tools' => isDark ? AppPalette.catToolsFgDark : AppPalette.catToolsFgLight,
    _ => isDark ? AppPalette.primaryDark : AppPalette.primary,
  };
}

/// [remainingDays] için gün bucket'ına göre halka rengini döner — hero kartı
/// ve ürün detayındaki büyük halkalarda ortak kademe (>90 yeşil, 31-90 amber,
/// ≤30 kırmızı; bkz. [dayBucketFor]).
Color ringColorFor(int remainingDays, MuhurColors colors) {
  return switch (dayBucketFor(remainingDays)) {
    DayBucket.green => colors.ringGreen,
    DayBucket.amber => colors.ringAmber,
    DayBucket.red => colors.ringRed,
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
