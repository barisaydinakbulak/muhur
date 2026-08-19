import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// Kategori ikon seti: **Phosphor Icons**, `Fill` stili
/// (`package:phosphoricons_flutter`, sürüm ^1.0.0).
///
/// Neden: Material'ın hazır ikonları (`Icons.devices`, `Icons.kitchen` vb.)
/// her uygulamada aynı — markaya ait bir görsel dil kurmuyor. Phosphor Fill
/// TEK bir ailenin TEK bir kalınlığından geliyor, bu yüzden 11 kategori
/// arasında optik ağırlık (çizgi kalınlığı/doluluk oranı) tutarlı; Material'da
/// farklı tasarımcılardan gelen ikonları karıştırmanın verdiği düzensiz görünüm
/// yok. Lisans: MIT (hem sarmalayıcı paket hem `lib/fonts/*.ttf` altındaki
/// Phosphor yazı tipleri) — atıf zorunlu değil. Bakım: pub.dev'de aktif
/// (son yayın günceldi), Dart 3 uyumlu. Kapsam: 1500+ ikon, 11 kategorimizin
/// hepsi için karşılık var. Boyut: yazı tipi dosyaları paket içinde ayrı ayrı
/// (~430-570 KB/stil) ama yalnız `Fill` stilinden sabit (const) referans
/// veriyoruz — release derlemesinde Flutter'ın ikon "tree shaking"i yalnız
/// kullanılan ~11 glifi bırakır, kullanılmayan 5 stil neredeyse sıfıra iner.
///
/// Kategori kutusunun pastel zemin/ikon rengi için bkz.
/// `MuhurColors.categoryBg`/`categoryFg` (lib/theme/app_theme.dart) — bu
/// dosya yalnız ÇİZİMİ (glyph) seçer, renk KORUNUR (tek renkli/monokrom ikon
/// üstüne uygulanır).
IconData categoryIcon(String categoryId) {
  switch (categoryId) {
    case 'electronics':
      return PhosphorIconsFill.devices;
    case 'appliance':
      // NOT `washingMachine`: Phosphor Fill'in çamaşır makinesi glifi dolu
      // gövde + içinde eğik çizgili daire (tambur) — 15-18 px'te "yasak"
      // işaretine benziyor (saha denetimi, 2026-08-20). `oven` aynı ailede,
      // aynı optik ağırlıkta ve küçük boyutta okunur kalıyor.
      return PhosphorIconsFill.oven;
    case 'furniture':
      return PhosphorIconsFill.armchair;
    case 'clothing':
      return PhosphorIconsFill.tShirt;
    case 'jewelry':
      return PhosphorIconsFill.diamond;
    case 'sports':
      return PhosphorIconsFill.soccerBall;
    case 'auto':
      return PhosphorIconsFill.car;
    case 'garden':
      return PhosphorIconsFill.pottedPlant;
    case 'tools':
      return PhosphorIconsFill.wrench;
    case 'toys':
      return PhosphorIconsFill.puzzlePiece;
    default:
      return PhosphorIconsFill.package;
  }
}
