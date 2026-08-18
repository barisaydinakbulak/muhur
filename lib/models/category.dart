/// Ürün kategorisi tanımı — anahtar, TR/EN ad ve varsayılan garanti süresi (ay).
class Category {
  final String key;
  final String nameTr;
  final String nameEn;
  final int defaultWarrantyMonths;

  const Category({
    required this.key,
    required this.nameTr,
    required this.nameEn,
    required this.defaultWarrantyMonths,
  });

  /// [languageCode] için görüntülenecek ad — `MaintenanceTemplate.nameForLanguage`
  /// ile aynı desen (bkz. `lib/data/maintenance_catalog.dart`).
  String nameForLanguage(String languageCode) =>
      languageCode == 'tr' ? nameTr : nameEn;
}

/// Öntanımlı kategori listesi. Elektronik ve beyaz eşyada TR varsayılanı 24 ay,
/// diğer kategorilerde 12 aydır.
const List<Category> defaultCategories = [
  Category(
    key: 'electronics',
    nameTr: 'Elektronik',
    nameEn: 'Electronics',
    defaultWarrantyMonths: 24,
  ),
  Category(
    key: 'appliance',
    nameTr: 'Beyaz Eşya',
    nameEn: 'Appliance',
    defaultWarrantyMonths: 24,
  ),
  Category(
    key: 'furniture',
    nameTr: 'Mobilya',
    nameEn: 'Furniture',
    defaultWarrantyMonths: 12,
  ),
  Category(
    key: 'clothing',
    nameTr: 'Giyim',
    nameEn: 'Clothing',
    defaultWarrantyMonths: 12,
  ),
  Category(
    key: 'jewelry',
    nameTr: 'Mücevher',
    nameEn: 'Jewelry',
    defaultWarrantyMonths: 12,
  ),
  Category(
    key: 'sports',
    nameTr: 'Spor',
    nameEn: 'Sports',
    defaultWarrantyMonths: 12,
  ),
  Category(
    key: 'auto',
    nameTr: 'Otomotiv',
    nameEn: 'Auto',
    defaultWarrantyMonths: 12,
  ),
  Category(
    key: 'garden',
    nameTr: 'Bahçe',
    nameEn: 'Garden',
    defaultWarrantyMonths: 12,
  ),
  Category(
    key: 'tools',
    nameTr: 'El Aletleri',
    nameEn: 'Tools',
    // TR'de elektrikli el aletlerinde yasal garanti süresi 2 yıldır.
    defaultWarrantyMonths: 24,
  ),
  Category(
    key: 'toys',
    nameTr: 'Oyuncak',
    nameEn: 'Toys',
    defaultWarrantyMonths: 12,
  ),
  Category(
    key: 'other',
    nameTr: 'Diğer',
    nameEn: 'Other',
    defaultWarrantyMonths: 12,
  ),
];

/// Anahtara göre kategori bulur; bulunamazsa `other` döner.
Category categoryByKey(String key) {
  return defaultCategories.firstWhere(
    (c) => c.key == key,
    orElse: () => defaultCategories.last,
  );
}

/// "Yetkili servis" kavramının anlamlı olduğu — yani markanın resmî bir
/// bakım/onarım ağı bulundurduğu — dayanıklı mal kategorileri. Giyim,
/// mücevher, oyuncak, mobilya, spor ve "diğer" gibi kategorilerde ürün
/// ya sarf malzemesidir ya da tipik olarak markaya bağlı bir yetkili
/// servis ağı yoktur (ör. "Domestos Çamaşır Suyu" için "yetkili servis"
/// göstermek anlamsızdır) — bu kategorilerde servis satırı GİZLENİR.
const Set<String> categoriesWithAuthorizedService = {
  'electronics',
  'appliance',
  'tools',
  'auto',
  'garden',
};

/// [categoryId] için "yetkili servis" satırı gösterilmeli mi? Yalnız
/// [categoriesWithAuthorizedService] içindeki dayanıklı mal kategorilerinde
/// `true` döner.
bool categoryHasAuthorizedService(String categoryId) =>
    categoriesWithAuthorizedService.contains(categoryId);
