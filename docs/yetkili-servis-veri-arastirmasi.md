# Yetkili Servis Rehberi — Veri Kaynağı Araştırması

**Erişim Tarihi**: 2026-08-17

---

## 1. Resmî Açık Veri

### 1.1 SERBİS (Servis Bilgi Sistemi) — servis.gov.tr

**Durum**: Var, ancak API yok.

- **Operatör**: T.C. Ticaret Bakanlığı
- **Başlangıç**: 01.07.2020 itibariyle halka açık
- **Sorgulama**: Web arayüzünde marka/bölge/ilçe ile sorgu yapılabiliyor
- **Veri İndirme**: Doğrulanamadı. Toplu export veya API erişimi yok gibi görünüyor
- **Yasal Şart**: 6502 (Tüketici Koruma) ve 6698 (Kişisel Veri Koruma) kanunlarına tabidir

**Sorun**: Şekilde ürün emarında/marka adında hızlı arama vs yok; sadece form aracılığıyla sorgu. Mobil uygulamada **entegre etmek pratik değil**.

**Kaynak**: 
- https://www.servis.gov.tr/
- https://www.turkiye.gov.tr/ticaret-servis-bilgi-sistemi-serbis-4791

---

### 1.2 data.gov.tr (Ulusal Açık Veri Portalı)

**Durum**: Yetkili servis veri seti **YOK**.

- Tarama: Parklar, otobüs durağı, hava kalitesi vb vardı
- Aranan anahtar: "yetkili servis", "teknik servis" — sonuç yok

**Kaynak**:
- https://www.data.gov.tr/

---

### 1.3 Ticaret Bakanlığı Alternatifler

**Durum**: Doğrulanamadı. Ayrı bir veritabanı veya API yok gibi.

---

## 2. Marka Siteleri (Samsung, Arçelik, LG, Bosch)

**Durum**: Yapısal veri döndürmeyen basit web arayüzü.

### Bulgu:
- Samsung, Arçelik, LG hepsinin "Yetkili Servis Bulun" sayfası var
- Sadece **HTML formlar** → user input → statik liste/harita
- **JSON/XML API yok** — veri çekmeye uygun değil
- ToS taramada doğrudan yasaklayan madde bulunamadı, ama ticari bot davranışı için gizli bağlantı yapabilirler

**Pratiklik**: Veri çekmek için web scraping → bakımı zor, yasal risiko, taze olmayan veri.

**Kaynaklar**:
- https://www.samsung.com/tr/support/service-center/
- https://www.arcacakbakkalari.com/ (Arçelik resmi servis bulma yok, sadece ürün desteği)

---

## 3. Google Places API

**Durum**: Uygulanabilir, ücretli ama makul.

### 3.1 Maliyet Modeli (2026)
- **Tarih**: Mart 2025'te yeniden fiyatlandırıldı
- **Essentials Tier (önerilen)**: 
  - 10,000 sorgu/ay **ücretsiz**
  - Fazlası: ~$25 per 1,000 calls
  - **Aylık tahmini**: 1–5 dolar (orta ölçek uygulama için)
  
- **Pro Tier**: 5,000 ücretsiz/ay + ~$35 per 1,000
- Kredi kartı zorunlu (ücretsiz sınırda kalsa da)

### 3.2 Dönen Veriler
- ✓ Adres, telefon numarası (ne varsa OSM'de)
- ✓ Şehir/bölge koordinatları
- ✓ Açık saatler, website
- ✓ Kullanıcı puanları

### 3.3 Lisans Şartları
- **Uygulamada gösterme**: Gerekli ("Powered by Google" crediti)
- **ToS**: Ticari kullanım izinli (uygulama dağıtımı tamam)
- **Veri Tazeliği**: Google, işletmeler ve OSM'den çiziyor; orta iyi

### 3.4 Sınırlar
- Arama sorgusu için "Türkçe marka + şehir" kombini → genelde bulur
- Sabit hat numaraları: Bazı "0850" hattı tutuyor, ama garantili değil
- Çekik servislerin tamamı olmayabilir

**Kaynaklar**:
- https://www.woosmap.com/blog/google-places-api-pricing
- https://www.safegraph.com/guides/google-places-api-pricing/
- https://developers.google.com/maps/documentation/places/web-service/overview

---

## 4. OpenStreetMap / Overpass API

**Durum**: Tamamen ücretsiz, veri tazeliği değişken.

### 4.1 Teknik
- **Protokol**: Overpass QL (Query Language)
- **Web UI**: https://overpass-turbo.eu/ (tarayıcıda test edebilirsiniz)
- **Telefon Numarası**: `contact:phone` etiketi çekilebiliyor
- **İndir**: GeoJSON, JSON, XML formatlarında

### 4.2 Maliyet
- **0 dolar** — tamamen açık veri

### 4.3 Veri Tazeliği & Kalite
- OSM gönüllüler tarafından edit ediliyor
- Bazı bölgeler güncel, bazıları 1+ yıl eski
- Mobil servisler her zaman tamam olmayabilir
- Sabit hattı (0850 vb) daha az ihtimal

### 4.4 Lisans
- **ODbL (Open Data Commons Open Database License)**
- Gerek: Uygulamada "veriler OpenStreetMap'ten" kredisini gösterme
- Ticari kullanım: Evet, şart üzere

### 4.5 Veri Örneği
```
[bbox:40.5, 29.0, 41.5, 29.5];
(
  node["shop"="repair"](bbox);
  way["shop"="repair"](bbox);
  relation["shop"="repair"](bbox);
);
out center;
```
→ Tamir dükkanlarını ve telefon numarası ETİKETLERİNİ çeker

**Kaynak**:
- https://wiki.openstreetmap.org/wiki/Overpass_API
- https://overpass-turbo.eu/
- https://medium.com/@cakirefekann/geojson-türündeki-openstreetmap-verilerini-overpass-ile-elde-etme-231713e3bd8f

---

## 5. WhatsApp Entegrasyonu

### 5.1 wa.me Protokolü
- **Format**: `https://wa.me/[ülke_kodu][telefon]`
- Örnek: `https://wa.me/905551234567`
- **Dinamik Telefon**: ✓ Tam desteklenmiş (parametreye doğrudan koy)

### 5.2 ToS & Lisans
- **wa.me linki**: Doğrudan ToS kısıtlaması **bulunamadı**
- Uygulamada göstermek serbest
- Not: Ticari chatbot için WhatsApp Business API tavsiye edilir

### 5.3 Sabit Hat Problemi
- WhatsApp mobil numaraya (0536, 0505 vb) atıyor
- **Sabit hat (0850, coğrafi no)**: Telekomünikasyon operatörü aracılığıyla "çağrı yönlendirmesi" ile mümkün (Verimor, Netgsm, İstanbul Telekom)
- Kullanıcı deneyimi: Yetkili servisin sabit hattı yok ise `ARA` düğmesi (tel:// link) kullan

### 5.4 Tavsiye
- İşletmenin WhatsApp numarası varsa → wa.me
- Sabit hat yalnızca → ARA (tel: link), WHATSAPP gösterme

**Kaynaklar**:
- https://dealism.ai/blog/wa.me-link-tutorial-how-to-create-a-whatsapp-link-(step-by-step-guide)
- https://www.verimor.com.tr/makaleler/whatsapp-business-0850-numara-kullanimi/

---

## 6. Alternatif Çözümler (İncelenmedi)

Araştırma kapsamı dışı ama not:
- **Bireysel Taşınırlı**: Yetkili servis bilgilerini Mühür kullanıcılarından crowdsourcing
- **İşletmeler için Form**: Mühür'de "servis bilgi" bölümü; markalar kendileri dolduracak
- **API Ortaklaşması**: Samsung/Arçelik'e direk temas

---

## 7. Tüm Seçenekleri Karşılaştırma

| **Seçenek** | **Maliyet** | **Veri Tazeliği** | **Telefon Numarası** | **Yasal Risk** | **Bakım Çalışması** |
|--|--|--|--|--|--|
| **SERBİS** | Ücretsiz | 2020+ | Var (resmî) | Düşük | Çok (web scraping) |
| **Google Places** | ~2-5 $/ay | İyi | Kısmen | Çok Düşük | Az (API) |
| **OpenStreetMap** | Ücretsiz | Değişken | Azlı çoğulu | Düşük (ODbL kredi gerekli) | Orta |
| **Marka Siteleri** | Ücretsiz | Resmî | Var | Orta-Yüksek (ToS) | Çok (scrape) |

---

## 8. Öneriler

### **Seçenek A — Google Places API (Önerilen)**
- ✓ En güvenilir, en az bakım
- ✓ Lisans şeffaf, ToS açık
- ✓ Telefon ve konum garantili
- ✓ Aylık maliyet: ~3 dolar (büyüme var)
- ✓ Sabit hattı çekme oranı düşük ama altnöner (tel: link) ile çözülür
- **Karar**: Başta G. Places + sporlar için fallback olarak harici (user feedback) kullan

### **Seçenek B — Hibrid (Google Places + Crowdsourcing)**
- Mühür'de "bu servise numara ekle" formu
- Kullanıcı tarafından doğrulanmış veri tabanı inşa et
- Zamanla Google'ı tamamlayıcı veri olur
- **Maliyet**: Minimal API + server maliyeti
- **Riski**: Yanlış bilgi risk (doğrulama mekanizması gerekli)

### **Seçenek C — OpenStreetMap (Bağışçı + Gönüllü)**
- Tamamen ücretsiz
- Ama veri tazeliği değişken, sorular için katkıda bulunma gerekebilir
- **Uygun**: Kâr amacı olmayan yapı için; ticari uygulamada risk

---

## Sonuç

**Resmî açık veri**: **Sınırlı** (SERBİS var ama API yok).

**En Uygulanabilir Seçenek**: **Google Places API** + opsiyonel crowdsourcing fallback.
- Maliyet: Aylık 1-10 dolar
- Çalışma: 1-2 sprint (API entegre + UI)
- Risik: Minimum (Google yasal altyapısı yeterli)
- Veri Tazeliği: İyi

**Alternatif (Bağışçı/Açık Kaynak)**  
Hibrid model: Places + kullanıcı feedback formu (6+ ay sonra iyileşir).

