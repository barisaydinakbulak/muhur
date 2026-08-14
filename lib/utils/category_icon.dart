import 'package:flutter/material.dart';

/// Kategori anahtarına göre liste/ikon kutusunda gösterilecek ikonu döner.
IconData categoryIcon(String categoryId) {
  switch (categoryId) {
    case 'electronics':
      return Icons.devices_other;
    case 'appliance':
      return Icons.kitchen;
    case 'furniture':
      return Icons.chair;
    case 'clothing':
      return Icons.checkroom;
    case 'jewelry':
      return Icons.diamond_outlined;
    case 'sports':
      return Icons.sports_soccer;
    case 'auto':
      return Icons.directions_car;
    case 'garden':
      return Icons.yard;
    case 'toys':
      return Icons.toys;
    default:
      return Icons.inventory_2_outlined;
  }
}
