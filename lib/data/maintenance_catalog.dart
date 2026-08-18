import '../models/product.dart';

/// Ev eşyası bakım kataloğu — kategori/ürün adından tanınan, önceden
/// tanımlı bakım şablonları. Ürün eklenirken eşleşen şablonlar kullanıcıya
/// "bakım hatırlatıcısı kuralım mı?" önerisi olarak sunulur; kullanıcı
/// SEÇERSE ürünün `maintenanceReminders` listesine adlandırılmış kayıt
/// olarak eklenir (asla kendiliğinden eklenmez).
///
/// Adlar [Category] modelindeki yerleşik desenle aynı şekilde TR+EN alan
/// çifti olarak tutulur (l10n arb'ına değil koda gömülü VERİ — kategori
/// adlarıyla aynı bilinçli istisna); hatırlatıcıya yazılan ad, ekleme
/// anındaki cihaz diline göre seçilir ve sonrasında kullanıcı verisi gibi
/// davranır.
class MaintenanceTemplate {
  /// Kalıcı şablon anahtarı — üründe `tpl_<id>` hatırlatıcı id'sine dönüşür;
  /// aynı şablonun bir ürüne iki kez eklenmesini engellemekte kullanılır.
  final String id;
  final String nameTr;
  final String nameEn;
  final int intervalMonths;

  /// Kullanıcıya sunulan aralık SEÇENEKLERİ (ay). [intervalMonths] bunların
  /// içinde ve varsayılan/ilk değer olarak kalır — geriye uyumluluk için.
  /// Verilmezse yalnız [intervalMonths] tek seçenek olur.
  final List<int> intervalOptions;

  /// Dolu ise bu kategorideki HER ürün için önerilir (ör. `auto` → araç
  /// muayenesi). `null` ise yalnız [keywords] eşleşmesiyle önerilir.
  final String? categoryKey;

  /// Ürün adında aranan, [normalizeForCatalogMatch] ile normalize edilmiş
  /// (küçük harf + Türkçe aksan sadeleştirilmiş) parçalar. Kategoriden
  /// bağımsız çalışır — AI kombiyi `other` olarak sınıflasa bile addaki
  /// "kombi" kelimesi öneriyi tetikler.
  final List<String> keywords;

  const MaintenanceTemplate({
    required this.id,
    required this.nameTr,
    required this.nameEn,
    required this.intervalMonths,
    List<int>? intervalOptions,
    this.categoryKey,
    this.keywords = const [],
  }) : intervalOptions = intervalOptions ?? const [];

  /// Kullanıcıya sunulacak seçenek listesi — [intervalOptions] boşsa
  /// yalnız [intervalMonths] içeren tek elemanlı liste döner.
  List<int> get effectiveIntervalOptions =>
      intervalOptions.isEmpty ? [intervalMonths] : intervalOptions;

  String nameForLanguage(String languageCode) =>
      languageCode == 'tr' ? nameTr : nameEn;

  /// Bu şablondan üretilen hatırlatıcının sabit id'si.
  String get reminderId => 'tpl_$id';

  /// Şablonu adlandırılmış hatırlatıcıya çevirir (henüz hiç yapılmamış
  /// kabul edilir — sonraki tarih satın alma tarihinden hesaplanır).
  /// [intervalMonthsOverride] verilirse (kullanıcı öneri kartında aralığı
  /// değiştirdiyse) şablonun varsayılanı yerine o kullanılır.
  MaintenanceReminder toReminder({
    required String languageCode,
    int? intervalMonthsOverride,
  }) {
    return MaintenanceReminder(
      id: reminderId,
      name: nameForLanguage(languageCode),
      intervalMonths: intervalMonthsOverride ?? intervalMonths,
    );
  }
}

/// Öntanımlı bakım şablonları (kullanıcı kararı, DURUM.md P3 madde 9):
/// kombi yıllık · klima yıllık · su arıtma filtresi 6 ay · davlumbaz
/// filtresi 6 ay · çamaşır/bulaşık makinesi kireç temizliği yıllık ·
/// yangın tüpü yıllık · araç muayenesi 2 yıl.
const List<MaintenanceTemplate> maintenanceCatalog = [
  MaintenanceTemplate(
    id: 'boiler',
    nameTr: 'Kombi bakımı',
    nameEn: 'Boiler service',
    intervalMonths: 12,
    intervalOptions: [6, 12],
    keywords: ['kombi'],
  ),
  MaintenanceTemplate(
    id: 'ac',
    nameTr: 'Klima bakımı',
    nameEn: 'AC service',
    intervalMonths: 12,
    intervalOptions: [6, 12],
    keywords: ['klima'],
  ),
  MaintenanceTemplate(
    id: 'water_filter',
    nameTr: 'Su arıtma filtresi değişimi',
    nameEn: 'Water filter replacement',
    intervalMonths: 6,
    intervalOptions: [3, 6, 12],
    keywords: ['aritma'],
  ),
  MaintenanceTemplate(
    id: 'hood_filter',
    nameTr: 'Davlumbaz filtresi temizliği',
    nameEn: 'Hood filter cleaning',
    intervalMonths: 6,
    intervalOptions: [3, 6, 12],
    keywords: ['davlumbaz'],
  ),
  MaintenanceTemplate(
    id: 'descale',
    nameTr: 'Kireç temizliği',
    nameEn: 'Descaling',
    intervalMonths: 12,
    intervalOptions: [6, 12],
    // "makine" kökü şart: yalın "çamaşır" sarf ürünlerini (çamaşır suyu)
    // yanlış yakalamasın.
    keywords: ['camasir makine', 'bulasik makine'],
  ),
  MaintenanceTemplate(
    id: 'fire_extinguisher',
    nameTr: 'Yangın tüpü kontrolü',
    nameEn: 'Fire extinguisher check',
    intervalMonths: 12,
    intervalOptions: [12, 24],
    keywords: ['yangin tup', 'yangin sondur'],
  ),
  MaintenanceTemplate(
    id: 'car_inspection',
    nameTr: 'Araç muayenesi',
    nameEn: 'Vehicle inspection',
    intervalMonths: 24,
    intervalOptions: [12, 24],
    categoryKey: 'auto',
  ),
];

/// Katalog eşleştirmesi için ürün adını normalize eder: Türkçe'ye duyarlı
/// küçük harfe çevirir ve aksanlı karakterleri sadeleştirir (ç→c, ş→s,
/// ı→i, ğ→g, ö→o, ü→u; İ→i, I→i). Böylece "KOMBİ", "Kombi", "kombi"
/// hepsi aynı anahtara düşer.
String normalizeForCatalogMatch(String input) {
  const replacements = {
    'İ': 'i',
    'I': 'i',
    'ı': 'i',
    'Ç': 'c',
    'ç': 'c',
    'Ş': 's',
    'ş': 's',
    'Ğ': 'g',
    'ğ': 'g',
    'Ö': 'o',
    'ö': 'o',
    'Ü': 'u',
    'ü': 'u',
  };
  final buffer = StringBuffer();
  for (final rune in input.runes) {
    final ch = String.fromCharCode(rune);
    buffer.write(replacements[ch] ?? ch);
  }
  return buffer.toString().toLowerCase();
}

/// [categoryId] ve [productName]'e göre önerilecek şablonlar. Eşleşme:
/// - şablonun [MaintenanceTemplate.categoryKey]'i ürün kategorisine eşitse, VEYA
/// - normalize edilmiş ürün adı şablon anahtar kelimelerinden birini içeriyorsa.
/// [existingReminderIds] verilirse o id'lere sahip şablonlar elenir (ürüne
/// zaten eklenmiş bir öneri tekrar sorulmaz).
List<MaintenanceTemplate> suggestMaintenanceTemplates({
  required String categoryId,
  required String productName,
  Set<String> existingReminderIds = const {},
}) {
  final normalizedName = normalizeForCatalogMatch(productName);
  return maintenanceCatalog.where((template) {
    if (existingReminderIds.contains(template.reminderId)) return false;
    final byCategory =
        template.categoryKey != null && template.categoryKey == categoryId;
    final byKeyword =
        normalizedName.isNotEmpty &&
        template.keywords.any(normalizedName.contains);
    return byCategory || byKeyword;
  }).toList();
}
