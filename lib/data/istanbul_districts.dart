/// İstanbul'un 39 ilçesi, yaka (Anadolu/Avrupa) bilgisiyle birlikte.
///
/// `assets/data/turkey_districts.json`'daki İstanbul girdisinin 39 ilçesiyle
/// BİREBİR aynı isim kümesi (çapraz kontrol edildi) — o JSON dosyası bugün
/// hiçbir kod tarafından okunmuyor (muhtemelen ileride bir GPS/yakınlık
/// özelliği için hazırlanmış lat/lng verisi taşıyor). [ServiceDirectoryScreen]
/// il seçimi için zaten düz bir Dart listesi kullanıyor
/// (`turkish_provinces.dart`, asset yükleme YOK) — burada da aynı desen
/// izlendi, ekstra asset okuma/parse etme karmaşıklığı eklenmedi.
///
/// Yaka ataması TÜİK/resmî idari bölünmeye göre yapıldı; sınır durumlar:
/// Adalar coğrafi olarak Marmara Denizi'nde ama idari/PTT kodu olarak
/// Anadolu yakasına bağlıdır. Bayrampaşa ve Sultangazi Avrupa yakasındadır.
enum IstanbulSide { anadolu, avrupa }

class IstanbulDistrict {
  final String name;
  final IstanbulSide side;

  const IstanbulDistrict(this.name, this.side);
}

const List<IstanbulDistrict> istanbulDistricts = [
  IstanbulDistrict('Adalar', IstanbulSide.anadolu),
  IstanbulDistrict('Arnavutköy', IstanbulSide.avrupa),
  IstanbulDistrict('Ataşehir', IstanbulSide.anadolu),
  IstanbulDistrict('Avcılar', IstanbulSide.avrupa),
  IstanbulDistrict('Bağcılar', IstanbulSide.avrupa),
  IstanbulDistrict('Bahçelievler', IstanbulSide.avrupa),
  IstanbulDistrict('Bakırköy', IstanbulSide.avrupa),
  IstanbulDistrict('Başakşehir', IstanbulSide.avrupa),
  IstanbulDistrict('Bayrampaşa', IstanbulSide.avrupa),
  IstanbulDistrict('Beşiktaş', IstanbulSide.avrupa),
  IstanbulDistrict('Beykoz', IstanbulSide.anadolu),
  IstanbulDistrict('Beylikdüzü', IstanbulSide.avrupa),
  IstanbulDistrict('Beyoğlu', IstanbulSide.avrupa),
  IstanbulDistrict('Büyükçekmece', IstanbulSide.avrupa),
  IstanbulDistrict('Çatalca', IstanbulSide.avrupa),
  IstanbulDistrict('Çekmeköy', IstanbulSide.anadolu),
  IstanbulDistrict('Esenler', IstanbulSide.avrupa),
  IstanbulDistrict('Esenyurt', IstanbulSide.avrupa),
  IstanbulDistrict('Eyüpsultan', IstanbulSide.avrupa),
  IstanbulDistrict('Fatih', IstanbulSide.avrupa),
  IstanbulDistrict('Gaziosmanpaşa', IstanbulSide.avrupa),
  IstanbulDistrict('Güngören', IstanbulSide.avrupa),
  IstanbulDistrict('Kadıköy', IstanbulSide.anadolu),
  IstanbulDistrict('Kağıthane', IstanbulSide.avrupa),
  IstanbulDistrict('Kartal', IstanbulSide.anadolu),
  IstanbulDistrict('Küçükçekmece', IstanbulSide.avrupa),
  IstanbulDistrict('Maltepe', IstanbulSide.anadolu),
  IstanbulDistrict('Pendik', IstanbulSide.anadolu),
  IstanbulDistrict('Sancaktepe', IstanbulSide.anadolu),
  IstanbulDistrict('Sarıyer', IstanbulSide.avrupa),
  IstanbulDistrict('Silivri', IstanbulSide.avrupa),
  IstanbulDistrict('Sultanbeyli', IstanbulSide.anadolu),
  IstanbulDistrict('Sultangazi', IstanbulSide.avrupa),
  IstanbulDistrict('Şile', IstanbulSide.anadolu),
  IstanbulDistrict('Şişli', IstanbulSide.avrupa),
  IstanbulDistrict('Tuzla', IstanbulSide.anadolu),
  IstanbulDistrict('Ümraniye', IstanbulSide.anadolu),
  IstanbulDistrict('Üsküdar', IstanbulSide.anadolu),
  IstanbulDistrict('Zeytinburnu', IstanbulSide.avrupa),
];
