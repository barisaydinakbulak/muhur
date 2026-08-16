import 'package:flutter/material.dart';

/// Kategori anahtarına göre liste/ikon kutusunda gösterilecek DOLU ikonu
/// döner — kategori kutusunun pastel zemin/ikon rengi için bkz.
/// `MuhurColors.categoryBg`/`categoryFg` (lib/theme/app_theme.dart).
IconData categoryIcon(String categoryId) {
  switch (categoryId) {
    case 'electronics':
      return Icons.devices;
    case 'appliance':
      return Icons.kitchen;
    case 'furniture':
      return Icons.chair;
    case 'clothing':
      return Icons.checkroom;
    case 'jewelry':
      return Icons.diamond;
    case 'sports':
      return Icons.sports_soccer;
    case 'auto':
      return Icons.directions_car;
    case 'garden':
      return Icons.yard;
    case 'tools':
      return Icons.handyman;
    case 'toys':
      return Icons.toys;
    default:
      return Icons.inventory_2;
  }
}
