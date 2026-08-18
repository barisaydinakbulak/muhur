# Play Console — Veri Güvenliği Formu Kopya Kâğıdı (Mühür)

Bu doküman Play Console'daki "App content" → "Data safety" formunun soru-cevap
karşılığıdır. Yalnızca uygulamanın gerçek davranışını yansıtır; abartılmamıştır.
Formu doldururken bu sırayla ilerle.

## 1. Veri Toplama ve Paylaşım — genel sorular

- **Uygulamanız veri topluyor mu?** → **EVET**
- **Toplanan tüm veriler şifrelenmiş şekilde mi aktarılıyor?** → **EVET** (HTTPS/TLS,
  Firebase + Anthropic API + Mailgun tüm çağrılarda)
- **Kullanıcı, verilerin silinmesini talep edebiliyor mu?** → **EVET** (uygulama içinden
  hesap silme + barisaydinak@gmail.com üzerinden talep)
- **Veriler bağımsız güvenlik incelemesinden geçti mi?** → **HAYIR** (işaretleme;
  yapılmadıysa boş/hayır bırak)

## 2. Toplanan Veri Türleri (kategori bazında işaretle)

| Play kategorisi | Alt tür | Topluyor mu? | Amaç |
|---|---|---|---|
| Kişisel bilgiler | E-posta adresi | EVET | Hesap yönetimi |
| Kişisel bilgiler | Ad soyad | EVET | Hesap yönetimi |
| Fotoğraflar ve videolar | Fotoğraflar | EVET | Uygulama işlevi (fatura tarama) |
| Dosyalar ve belgeler | Diğer dosya türleri (PDF) | EVET | Uygulama işlevi (fatura tarama) |
| Finansal bilgiler | Satın alma geçmişi | EVET | Uygulama işlevi (tutar/tarih çıkarımı, garanti takibi) |
| Uygulama etkinliği | Uygulama içi arama geçmişi / etkileşimler | HAYIR | — |
| Tanılama (Diagnostics) | Çökme günlükleri | EVET | Analitik / hata giderme |
| Tanılama (Diagnostics) | Performans verileri | EVET | Analitik / hata giderme |
| Cihaz veya diğer kimlikler | Cihaz kimliği (bildirim token'ı) | EVET | Uygulama işlevi (bildirim gönderimi) |
| Konum | Yaklaşık konum (approximate location) | EVET, OPSİYONEL | Uygulama işlevi (yetkili servis rehberinde sonuçları konuma göre sıralamak) |
| Mesajlar | — | HAYIR (e-posta ileten kullanıcı e-postanın kendisini gönderir; SMS/mesajlaşma verisi toplanmaz) | — |

**Konum — ayrıntı (18 Ağu eklendi):** Yalnızca `ACCESS_COARSE_LOCATION` (Fine/hassas
DEĞİL) kullanılır. İzin **yalnızca** kullanıcı Yetkili Servis ekranında "Konumuma göre
sırala" düğmesine basınca istenir — uygulama açılışında veya arka planda ASLA istenmez.
İzin verilmezse özellik yine çalışır: seçili il/ilçenin önceden tanımlı merkez
koordinatı referans alınır (cihaz konumu okunmaz). Konum, yalnızca tek bir sunucu
çağrısında (`nearbyServices` callable) mesafe hesaplamak için kullanılır; Firestore'a
veya başka bir veritabanına KAYDEDİLMEZ, kullanıcı hesabıyla ilişkilendirilip
saklanmaz — istek bazında, geçici (ephemeral) işlenir.

## 3. Veri Paylaşımı ("Shared with third parties")

Play'in tanımına göre "paylaşım", veriyi bir üçüncü tarafa KENDİ amaçları için
aktarmak demektir. Mühür'ün kullandığı sağlayıcılar (Google Firebase, Anthropic Claude
API, Mailgun, **Google Maps Platform / Places API**) veriyi yalnızca Mühür adına,
sözleşmesel işleyici sıfatıyla işler — kendi amaçları için kullanmaz.

**Not (18 Ağu düzeltmesi):** Yetkili servis rehberi özelliği, marka + il/ilçe (ve artık
opsiyonel olarak yaklaşık konum) bilgisini sunucu üzerinden Google Places API'ye
göndererek yakındaki/ilgili servisleri arar. Bu, önceki formda eksik unutulmuş — Places
API anahtarı yalnızca sunucuda (Secret Manager) tutulur, istemciye gömülmez.

- **Bu formdaki anlamda "veri paylaşımı" var mı?** → **HAYIR** olarak işaretlenebilir
  (yalnızca hizmet sağlayıcı/işleyici aktarımı var; bunlar "service provider" istisnası
  kapsamındadır). Play'in güncel yönergesini son kez teyit etmeden göndermeden önce
  kontrol et — yorum farkı varsa "EVET, hizmet sağlayıcıyla" seçeneğini işaretle.

## 4. Kullanım Amaçları (her veri türü için işaretlenecek amaçlar)

- **Uygulama işlevselliği (App functionality):** fotoğraf/PDF, finansal bilgiler, cihaz
  kimliği
- **Analitik (Analytics):** çökme günlükleri, performans verileri
- **Hesap yönetimi (Account management):** e-posta, ad soyad
- **Reklam veya pazarlama:** işaretleme — Mühür reklam/pazarlama amacıyla veri kullanmaz

## 5. Kritik 3 Cevap (özet)

1. Veri toplanıyor mu? → **EVET**, kategoriler: kişisel bilgiler (e-posta/ad), fotoğraf/
   PDF içeriği, finansal bilgiler (satın alma verisi), tanılama, cihaz kimliği.
2. Şifreli aktarım var mı? → **EVET**, tüm veri yolları TLS/HTTPS.
3. Kullanıcı silme talep edebiliyor mu? → **EVET**, uygulama içi hesap silme +
   e-posta talebi.
