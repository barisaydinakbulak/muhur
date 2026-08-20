# Mühür — Durum (20 Ağustos 2026, akşam devri — canlı kullanıcı testi + tam UX denetimi)

## ✅ 20 AĞUSTOS OTURUMU — canlı test bulguları + 22 maddelik UX denetimi + mağaza materyalleri

19 Ağustos gece programı bittikten sonra kullanıcı uygulamayı GERÇEK cihazda (Pro hesapla)
test etti, çıkan her sorunu canlı bildirdi. main'de son commit **`36aeba3`** (c2ec094'ten
bu yana ~30 commit). Tüm commit'lerde `flutter analyze` temiz + `flutter test` yeşil.

### Güvenlik/para akışı düzeltmeleri (canlı testte bulundu)
- **Misafir satın alma kapısı** (`01828b0`): misafir (anonim) kullanıcı gerçek parayla Pro
  satın alabiliyordu, kasa verisi cihaza kilitli kalıyordu. Artık satın alma öncesi Google
  girişi zorunlu; RevenueCat kimliği Firebase'e senkronlanıyor (`syncIdentity`).
- **Misafir asla Pro değil — merkezi kural** (`8d45113`): `PlanService.isPro` artık hem
  entitlement aktif HEM hesap Google'a bağlı (`!isAnonymous`) şartını arıyor, tek karar
  noktası `plan_service.dart:106`.
- **Sunucu tarafı Pro doğrulama + e-posta ortak limit** (`739b97a`): RevenueCat webhook'u
  (`revenueCatWebhook`) `users/{uid}.isProActive`'i Firestore'a yazıyor; e-posta ile gelen
  faturalar da artık aynı ücretsiz limite sayılıyor (önceden sınırsız bypass'tı). **Kullanıcı
  RevenueCat panelinde webhook'u ekledi (Authorization secret ile), doğrulandı.**
- **Ücretsiz ürün limiti 15→2** (`5ad67b2`, kullanıcı kararı: "bedavaya 2 ürün, gerisi Pro").
- **Pro aktifken tekrar satın alma kapatıldı + aylık→yıllık güvenli geçiş** (`6c00477`):
  paywall artık Pro'ysa satın alma göstermiyor. Yükseltme `WITH_TIME_PRORATION` ile
  `DEVELOPER_ERROR` veriyordu (Play, aynı ürünün planları arası bu modu reddediyor) —
  `WITHOUT_PRORATION`'a geçirildi, canlı doğrulandı (`d126bfb`).
- **Paywall bypass'ı ("Şimdilik devam et") kaldırıldı** (`623ac68`) — RevenueCat canlı olduğu
  için artık gerekmiyordu, ücretsiz-geçiş deliğiydi.
- **Gizlilik**: gizlilik.html'deki veri sorumlusu isminden kişisel ad kaldırıldı, "Kirpictures
  Studio" yazıldı (kullanıcı talebi). İngilizce gizlilik sayfası (`privacy.html`) eklendi,
  uygulama dile göre doğru sayfayı açıyor (`9531397`). Mağaza ekran görüntüsü hazırlarken
  bir ekranda kullanıcının GERÇEK kasa e-posta adresi görünüyordu — yer tutucuyla maskelendi.

### UX/arayüz düzeltmeleri (canlı test + tasarım ajanının 28 ekranlık gezintisi)
- Çıkış sonrası ~4sn süren "Google ile giriş yap" ekranı kaldırıldı, nötr yükleniyor
  göstergesi + "Çıkış yapıldı" bildirimi eklendi (`f897ef4`).
- FAB (ürün ekle) yalnızca Profil'de de görünüyordu → yalnız Kasa sekmesinde (`894a218`).
- Kasa'da arama açıkken avatar ile arama-kapat düğmesi boşluksuz üst üste biniyordu →
  düzeltildi (`0aa6c57`).
- Dil seçimi (Sistem/TR/EN) + gizlilik linki + Görünüm/Dil kartları yeniden tasarlandı
  (`23a4303`).
- **"Pro etkin" ekranı baştan tasarlandı** — mühür vurma temalı amber darbe animasyonu
  (`cd7b763`).
- **22 maddelik kullanılabilirlik denetimi**: bir tasarım ajanı telefonda 28 ekran gezip
  öncelik sıralı rapor çıkardı, 5 ekran grubuna (Kasa/Ürün ekleme/Ürün detayı/Profil-Pro/
  Geri bildirim) bölünüp paralel düzeltildi (`a439320`, `2310b33`, `7fb7c20`, `8b78fc3`,
  `2755a26`). Öne çıkanlar: boş kasa illüstrasyonu hiç render olmuyordu (pubspec assets'te
  eksikmiş), arama açıkken FAB sonuçların üstüne biniyordu, Pro kilitli satırlar habersizdi,
  "731g" birim hatası ("731 gün" yerine gram gibi okunuyordu), tutar alanı biçimlenmiyordu
  (yan bulgu: ondalık nokta hatası tutarı 100 katına çıkarıyordu — düzeltildi), ikon seti
  Material/Phosphor karışıktı → hepsi Phosphor Fill'e geçti, yıkıcı eylemler artık kırmızı.

### Yayın materyalleri
- Sürüm **1.0.0+7** (`2ba6506`), yeni AAB kullanıcıya teslim edildi.
- Play Store ekran görüntüleri (TR+EN) yeniden çekildi — ama ilk turda ÇIPLAK (şablonsuz)
  çekilmişti; kullanıcı Play Console'daki ESKİ 17 Ağustos görsellerinin (koyu petrol gradyan
  + telefon çerçevesi + başlık) hâlâ kullanıldığını fark etti. Şablon `store/gorseller/
  ekran-1..5.png`'den piksel ölçümüyle geri çözülüp `tools/store/vitrin_uret.py` betiğine
  kodlandı (sadakat testi: ortalama piksel farkı 0.96/255). Güncel 10 görsel (`play-
  screenshots-{tr,en}-styled/`) üretildi (`4674f66`). **Kullanıcı Play Console'da eski 3
  fazla görseli silip bu 5'i (her dil) yükleyecek.**
- Mağaza uzun açıklaması hatalıydı: "15 ürün, Pro yakında" yazıyordu — gerçek durum 2 ürün
  + Pro zaten canlı. TR+EN düzeltildi, sürüm notları güncellendi, İngilizce feature graphic
  üretildi (`2fc0209`).
- **Kirpictures Studio tasarım standardı** belgesi hazırlandı (`~/Downloads/
  kirpictures-studio-tasarim-standardi.md`, muhur reposunda DEĞİL) — Mühür'de oturan
  tasarım dili + güvenlik/gizlilik kalıpları + yayın kontrol listesi, stüdyonun diğer
  uygulamalarında (Takiply, sonrakiler) da kullanılacak.

### Açık / kullanıcının yapması gerekenler
- Play Console: eski 3 mağaza görselini sil, yeni 5×2 dil görseli yükle.
- Play Console: 19 Ağustos'ta çıkarılan kontrol listesindeki maddeler (Konum→EVET veri
  güvenliği formu, testçi e-posta listesi, App Check enforcement açma) hâlâ bekliyor —
  bu oturumda dokunulmadı.
- AAB 1.0.0+7 yüklenip kapalı/açık teste alınmadı, kullanıcıda duruyor.

---

# Mühür — Durum (19 Ağustos 2026, gece devri — GECE PROGRAMI TAMAMLANDI)

## ✅ 19 AĞUSTOS GECE OTURUMU — 9 maddelik liste, hepsi bitti ve push edildi

Kullanıcı "bypassa aldım, 9'a kadar hepsini yap, soru sorma, tam yetki sende" dedi; 5 ajan
(hizli×2, kodci×5, denetci×1) art arda/paralel çalıştırıldı. Commit sırası (main):
`3026b3e`(geri tuşu) → `b545b04`(onboarding) → `3cd370a`(Pro paketi) → `8a08124`(ikon geçişi)
→ `e035bbb`(rozet ikon tutarlılığı, denetim bulgusu düzeltmesi). Tümünde `flutter analyze`
temiz + `flutter test` yeşil (son sayaç: 626 test) + `npm --prefix functions test` yeşil.

1. **Play Console üretim hazırlığı** — KOD DEĞİŞMEDİ, kontrol listesi çıkarıldı (aşağıda).
2. ✅ **"Neler kazandın" ekranı** — `pro_unlocked_screen.dart` (yeni), satın alma başarısında
   açılıyor; restore purchases akışında AÇILMIYOR (bilinçli ayrım, denetçi doğruladı).
3. ✅ **Geri tuşu düzeltmesi** — kök ekranda (`home_screen.dart`) çift-basışta-çık + SnackBar.
   Denetim notu: alt sekmeler arasında ayrı bir back-stack yok, Profil sekmesindeyken de
   doğrudan çıkış akışına giriyor (regresyon değil, kaçırılmış iyileştirme — backlog'a alındı,
   aşağıya bkz).
4. ✅ **Pro-tekrar-paywall bug'ı + rozet** — profilde `isPro` iken artık "Pro aktif" satırı
   (bitiş tarihi + "Yönet"→Play abonelikleri); rozet hem profilde hem ana ekranda logo yanında.
5. ✅ **Paywall özellik listesi** zenginleştirildi (toplu tarama + harcama raporu eklendi);
   kod tabanında karşılığı olmayan "aile paylaşımı" l10n anahtarı tamamen silindi (grep ile
   referans kalmadığı doğrulandı — DURUM.md'deki eski risk notu artık geçersiz).
6. ✅ **Onboarding 3→6 sayfa** — eski hali AI toplu tarama, yetkili servis+THH dilekçe,
   Doğrulama Kartı, bakım hatırlatıcılarından hiç bahsetmiyordu (17-18 Ağu'da eklenen
   özellikler, onboarding'den sonra gelmişti) — artık hepsi anlatılıyor.
7. ✅ **Ürün ekleme ikonları** — `receipt_scan_sheet.dart` (kamera/galeri/PDF/elle ekle)
   Material'dan Phosphor Fill'e geçti, kategori ikonlarıyla tutarlı. Kapsam dışı bırakılan
   (ayrı akış): `vault_export_sheet.dart`, `product_detail_screen.dart`.
8. ✅ **Pro rozeti ana ekranda logo yanında** — madde 4 ile birlikte yapıldı.
9. **Rakip analizi** — yapıldı ama sonuç ZAYIF: bulunan "eksikler" (QuickBooks/Xero entegrasyonu,
   kilometre takibi, SMS ile fiş gönderme) muhasebe/masraf uygulamalarından (Expensify, Wave,
   Smart Receipts) geliyor, Mühür'ün "AI belge kasası" konumlamasıyla örtüşmüyor — UYGULANMADI,
   bilgi notu olarak aşağıda duruyor.

### 🔍 Denetim (gece sonu, e41a305..8a08124 diff'i tarandı)
Güvenlik/yetki temiz (Pro durumu client-only UI kozmetiği, sunucu tarafında hiçbir Cloud
Function isPro'ya dayanmıyor), l10n parity temiz, ölü kod yok. 2 küçük bulgu:
- Rozet ikon tutarsızlığı (workspace_premium_rounded vs Phosphor) → **düzeltildi** (e035bbb).
- Sekme geçişlerinde geri tuşu davranışı (madde 3'teki not) → **backlog**, kritik değil.

### 📋 Play Console üretim hazırlık kontrol listesi (madde 1 çıktısı, kod değişmedi)
Eksik/kontrol edilecek: (1) Play Console'da 5-6 anahtar kelime girilmesi, (2) feature graphic
1024×500 son hali doğrulanmalı, (3) 5 mağaza ekran görüntüsü telefonda çekilip final onaylı
mı, (4) **sürüm kodu 4'e çıkarılmalı** (pubspec.yaml'da bekleyen `1.0.0+5→+6` diff'i var,
commit'lenmedi — yayıncı kararı bekliyor), (5) **Data Safety formunda Konum→EVET** (hâlâ elle
yapılmamış), (6) testçi e-posta listesi (kullanıcıdan 5-10 adres) toplanmalı, (7) Play App
Signing SHA'sı ilk üretim yüklemesinden SONRA Firebase'e eklenmeli, (8) IAP beyanı formda
kontrol edilmeli (RevenueCat artık canlı), (9) Pricing sayfasında TR + abonelik fiyatı
girilmeli, (10) gizlilik URL'i formda doğru mu kontrol, (11) İngilizce mağaza metinleri
karakter limitine uygunluk kontrolü, (12) App Check enforcement üretim öncesi açılmalı
(şu an yaptırımsız).

### Backlog (bu gece kapsam dışı bırakılan/ertelenen)
- Alt sekmeler arası geri tuşu davranışı (Profil sekmesindeyken geri → önce Kasa'ya dönmeli).
- `pubspec.yaml` 1.0.0+5→+6 bekleyen sürüm bump'ı — commit'lenmedi, yayıncı/kullanıcı kararı.
- Rakip analizinden gerçekten uygun bir fikir çıkmadı; istenirse "AI belge kasası" kategorisine
  daha yakın rakiplerle (garanti takip uygulamaları, TR pazarı) yeniden denenebilir.

## ✅ 18 AĞUSTOS OTURUMU — P0-P3 yol haritası + ek özellikler, HEPSİ TAMAMLANDI VE PUSH EDİLDİ

Sabahki onaylı yol haritasının tamamı (P0-P3) bitti, üstüne kullanıcı "sen geliştir, tam kontrol
sende" dedi ve oturum devam etti. main'de son commit: **26a270f**. Commit sırası:
`4796fbb`(P0) → `7d5bb62`(P1) → `c9fce71`(P2 konum) → `8504ef9`(gizlilik) → `1f26417`(P3+aralık
seçimi+Pro özellikleri+arama) → `26a270f`(denetci düzeltmeleri).

**Deploy edilenler (üretimde):** `onProductWritten`, `sendDueNotifications` (çoklu bakım
hatırlatıcısı), `nearbyServices` (konum + log düzeltmesi), hosting `gizlilik.html`.

### P0 ✅
1. Pro çıkmazı → paywall'a "Şimdilik devam et" eklendi (GEÇİCİ, RevenueCat canlıya alınınca
   kaldırılacak — `pro_screen.dart`). Sonradan belirgin bir ikincil butona çevrildi (küçük altı
   çizili metin linkiydi, kullanıcı fark etmiyordu).
2. Yaklaşan garanti kartları artık tıklanabilir → ürün detayına açılıyor.

### P1 ✅
3. Tema seçimi (Sistem/Açık/Koyu, profilde, `ThemeService` ile cihazda kalıcı).
4. Bakım "yapıldı" tarihi elle seçilebiliyor (ürün detayında "Farklı tarih seç").
5. İstanbul Anadolu/Avrupa ilçe ayrımı (`service_directory_screen.dart`).

### P2 ✅ (konum)
6. "Konumuma göre sırala" — izin yalnız düğmeye basınca istenir, yoksa il/ilçe merkezi referans;
   `turkey_districts.json` (81 il, ilçe koordinatları) ilk kez Dart tarafında kullanılmaya başladı.
7. Gizlilik politikası + veri güvenliği formu güncellendi, `muhur-kasa.web.app/gizlilik.html`
   yeniden yayınlandı. Bonus: daha önce hiç beyan edilmemiş bir sağlayıcı (Google Places API,
   nearbyServices zaten kullanıyordu) da üçüncü taraf tablosuna eklendi.
   **KALAN ELLE İŞ (yalnız kullanıcı yapabilir): Play Console → Data Safety formunda Konum
   satırını EVET'e çekmek.** Metin `legal/veri-guvenligi-formu.md`'de hazır kopya kâğıdı.

### P3 ✅ (bakım ekosistemi)
8-9. Ürüne çoklu adlandırılmış bakım hatırlatıcısı (`maintenanceReminders` dizisi, eski
   tek-aralıklı ürünler migration'sız geriye uyumlu okunuyor) + kategori/ad tabanlı bakım
   kataloğu (`lib/data/maintenance_catalog.dart`: kombi/klima/su arıtma/davlumbaz/kireç/yangın
   tüpü/araç muayenesi) opt-in öneri olarak ürün eklerken sunuluyor. Sonradan her şablona
   anlamlı aralık SEÇENEKLERİ eklendi (örn. araç muayenesi 12/24 ay, filtreler 3/6/12 ay) —
   önceden sabitti, artık kullanıcı seçiyor.

### Ek özellikler (bugün, kullanıcı "tam kontrol sende" dedikten sonra)
- Kasayı dışa aktarma (PDF/CSV) — PDF'te Türkçe karakter/₺ sorunu vardı, **Noto Sans (OFL) gömülü
  font** ile çözüldü (`assets/fonts/`), tamamen offline çalışıyor.
- Kategori/tarih bazlı harcama raporu.
- Toplu taramada ücretsiz kullanıcı için 5 dosya sınırı (Pro sınırsız).
- Kasada arama (ad/mağaza/marka/model) + kategori/garanti-durumu filtresi.
- Hepsi Pro paywall arkasında (`isPro` RevenueCat bağlanana kadar hep `false` — mevcut ürün
  limiti deseniyle aynı, "Şimdilik devam et" ile şimdilik denenebiliyor).

### 🔍 Denetci taraması (18 Ağu, oturum sonunda — ilk kez tüm günün diff'i tarandı)
6 commit'lik birikmiş değişiklik hiç denetim geçmemişti, taratıldı. 3 gerçek bulgu, hepsi
**düzeltildi ve deploy edildi**:
1. **Gizlilik çelişkisi**: `nearbyServices.ts` log satırlarında uid + konum-içerikli `cacheKey`
   birlikte yazılıyordu (Cloud Logging'de kullanıcı↔yaklaşık-konum eşleşmesi, ~30 gün) — az önce
   yayınlanan "konum kaydedilmez" beyanıyla çelişiyordu. Log'dan uid çıkarıldı, deploy edildi.
2. **Ölü kod**: dışa aktarma + harcama raporu hiçbir kullanıcı tarafından açılamıyordu (kaçış
   butonu yalnız `trigger:'limit'`de vardı). Tüm geçici-kaçış tetikleyicilerinde (`limit`,
   `batch_limit`, `export`, `report`) artık çalışıyor.
3. **Etkisiz bypass**: toplu taramada "devam et" seçilse bile allowance hesabı limitten bağımsız
   sıfıra düşüyordu, hiçbir dosya işlenmiyordu — düzeltildi.
Küçük: hatırlatıcı listesi artık istemci tarafında da yazımdan önce 10 ile sınırlanıyor.

### Hâlâ açık / sıradaki adımlar
- **RevenueCat + Play abonelik entegrasyonu** — asıl blokaj, Pro hâlâ satın alınamıyor. Kullanıcının
  Play Console'da abonelik ürünü açması + RevenueCat'te Mühür projesi/API key oluşturması lazım
  (dış hesap işi, Claude yapamaz), ondan sonra SDK bağlanır.
- Play Console Data Safety formunda Konum → EVET (yukarıda, P2 kalan iş).
- Kapalı test artıkları: mağaza ekran görüntüleri (tasarımcı ajanla, telefon lazım), bir sonraki
  Play yüklemesi sürüm kodu 4 (kullanıcı yükler).
- Ana ekran widget'ı — kullanıcıya "Pro'ya kilitleme, günlük görünürlük/alışkanlık aracı, ücretsiz
  kalsın" önerisi yapıldı, henüz karar/başlanmadı.
- "Aile paylaşımı" — paywall metninde vaat ediliyor ama kod tabanında YOK. Ya inşa edilmeli ya da
  paywall'dan çıkarılmalı (RevenueCat canlıya alınmadan önce karar verilmeli, yoksa boş vaat olur).

## Eski devir notu (17 Ağustos 2026 — KAPALI TEST HAZIRLIĞI)

## ✅ ÇÖZÜLDÜ (17 Ağu 10:15) — Play sürümünde Google girişi
Belirti: mağazadan inen sürümde hesap seçiliyor, sonra sessizce boş dönüyordu (hata YOK).
Yan yüklenen APK'da çalışıyordu. Sebep: Play, AAB'yi kendi anahtarıyla yeniden imzalıyor; o parmak izi
Firebase'de kayıtlı değildi.

**KALICI DERS — parmak izini konsoldan OKUMA, dağıtılan paketten ÖLÇ.** Play Console'un imzalama
sayfasında birden fazla sertifika bloğu var ve yanlış olanı kopyalamak kolay (bir tur böyle kaybedildi).
Kesin yöntem:
```
adb pull $(adb shell pm path com.kirpictures.muhur | sed 's/package://' | tr -d '\r') /tmp/p.apk
export JAVA_HOME="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
$HOME/Library/Android/sdk/build-tools/36.0.0/apksigner verify --print-certs /tmp/p.apk
```
Gerçek Play imzası: SHA-1 `147faa45d6e97f0bacac726d30beadf855a14024`,
SHA-256 `6a2bea0c2fd4e2bc350f811078ac58c74c9161ce82f494a24131fafdb176497f` — Firebase'e eklendi,
giriş doğrulandı. (Konsoldan gelen `d240dd0e...`/`0cb9a31e...` de duruyor; anahtar dönerse hazır.)
NOT: `keytool -printcert -jarfile` v2/v3 imzalı APK'da "Not a signed jar file" der — apksigner kullan.

## ✅ KAPALI TEST İNCELEMEYE GÖNDERİLDİ (17 Ağu 02:35)
Play Console'da tamamlananlar: oturum açma bilgileri (kısıtlama yok) · içerik derecelendirme
(dijital ürün satışı EVET) · hedef kitle 18+ · veri güvenliği formu (toplama EVET, paylaşım YOK,
şifreli aktarım EVET, silme EVET) · reklam kimliği beyanı (EVET — yalnız Analiz amaçlı, Firebase
Analytics'ten geliyor) · kategori **Verimlilik** (Finans DEĞİL — ek politika incelemesi çekmesin)
· mağaza girişi TR (başlık "Mühür: Fatura & Garanti Kasası") + görseller · AAB **sürüm kodu 3**.
Sürüm koduları 1 ve 2 Play arşivinde yandı (1: eski izinli paket, 2: silinen taslakta kaldı) —
bir sonraki yükleme **4** olacak.

Yol boyu çözülen iki tuzak (tekrarlarsa):
- `open_filex` eklentisi READ_MEDIA_IMAGES/VIDEO/AUDIO izinlerini sızdırıyordu → AndroidManifest'te
  `tools:node="remove"` ile kaldırıldı (Play Fotoğraf/Video İzinleri Politikası hatası veriyordu)
- `com.google.android.gms.permission.AD_ID` Analytics'ten geliyor → forma "Evet, yalnız Analiz" beyanı

## ⚡ GECE PROGRAMI (17 Ağu, kullanıcı uyurken)
1. ✅ **Uygulama içi hesap silme** — `deleteAccount` fonksiyonu (Storage→Firestore recursive→kök
   feedback→Auth) + profil ekranında iki aşamalı onay ("SİL" yazdırma). uid yalnız `request.auth`'tan;
   `request.data` hiç okunmuyor. Alias token'ı kullanıcı belgesinin içinde olduğu için ayrı silme
   gerekmiyor (doğrulandı). **DEPLOY EDİLDİ ve üretimde uçtan uca doğrulandı** (anonim kullanıcı →
   sahte ürün → silme → ürün 404, auth kaydı yok).
2. ✅ **Aksiyonlu bildirimler** — 60/30/7 için ayrı metinler (60: garanti sürerken ücretsiz onarım
   hakkı, 30: yetkili servise başvur, 7: son hafta). Bildirime tıklayınca ürün detayı zaten açılıyor.
3. ✅ **Yetkili servis verisi** — `assets/data/service_links.json`, 17 marka doğrulanmış.
   EKSİK: Arçelik, Beko, Philips, Xiaomi, Grundig, Profilo, Fakir, Lenovo, HP, Sony, Tchibo, Electrolux,
   Acer bot korumasına takıldı — uydurulmadı. Bilinmeyen markada arayüz web aramasına düşecek;
   kullanıcı isterse bu linkleri kendi tarayıcısından 2 dakikada ekler.
4. ✅ **İkinci el Doğrulama Kartı** — ürün detayından paylaşılabilir görsel; tutar açık/seri no
   maskeli varsayılan, ücretsiz katmanda filigran (Pro'da yok). Ajan iki gerçek hata da yakaladı:
   her build'de yeni stream açan sonsuz döngü + geniş yazı tipinde taşan marka satırı. 300 test.
5. ✅ **THH dilekçesi — sunucu** (`thhPetition`): ürün SUNUCUDA `users/{auth.uid}/products/{id}`'den
   okunur; kimlik verisi (ad/TCKN/adres/telefon) sunucuya ve AI'a ASLA gitmez, metinde yer tutucu kalır.
   Günlük 5 taslak kotası (her çağrı Sonnet). **DEPLOY EDİLDİ**, üretimde denendi — çıktı kalitesi iyi,
   tarih GG.AA.YYYY ve tutar TL biçimine düzeltildi (ham ISO/TRY basıyordu).
6. ✅ **Arayüz**: yetkili servis satırı (eşleşmeyen markada web aramasına düşer) + dilekçe ekranı
   (kimlik alanları cihazda kalır, hiç kaydedilmez; testte payload'ın yalnız
   `{productId, faultDescription, remedy}` olduğu sabitlendi)
7. ✅ **Periyodik bakım hatırlatıcıları**: ürüne opsiyonel bakım aralığı (6/12/24 ay) + "bakımı
   bugün yaptırdım"; sunucu 7 gün kala ve gününde bildirir. Garanti akışına TEK SATIR dokunulmadı
   (diff'te `computeScheduledNotifications`/`notificationContentFor` gövdeleri 0 satır değişik;
   bakım kapalıyken hiçbir kayıt üretilmiyor; eski ürün kayıtları alan olmadan sorunsuz okunuyor).
8. ✅ **Denetçi**: kritik/önemli bulgu YOK. Tek notu maliyet açığıydı → kota sayaçlarına istemci
   yazması `firestore.rules`'ta kapatıldı (üretimde doğrulandı: ürün/bildirim/inbox 200, sayaçlar 403).
   NOT: Firestore kuralları BİRLEŞİM mantığıyla çalışır — "deny" kuralı eklemek işe yaramaz,
   geniş kuralın kendisi daraltılmalı.
9. ✅ **Testçi**: 355 Flutter + 196 functions testi yeşil, release APK derleniyor. Bir gerçek hata
   buldu: Doğrulama Kartı garantisi DOLMUŞ üründe "-365g" gösteriyordu (ikinci elin en tipik
   senaryosu) → "Garanti sona erdi" yapıldı. **Cihaz duman testi YAPILAMADI** (telefon USB'de yoktu)
   — sabah `adb install -r` ile tekrarlanmalı.

## 17 Ağu akşam — tasarım turu + yetkili servis
- **Kategori ikonları**: Material → **Phosphor Fill** (`phosphoricons_flutter`, MIT, doğrulanmış
  yayıncı; paket içeriği denetlendi — yalnız ikon sabitleri + fontlar, ağ/sistem çağrısı yok).
- **Boş kasa illüstrasyonu**: `assets/brand/empty_vault.svg` — mühür geometrisini tekrarlayan içi boş
  halka + "+". Eski %7 filigran KALDIRILDI (iki mühür üst üste biniyordu).
  `SvgTheme(currentColor:)` ile boyanır, `colorFilter` DEĞİL — filtre amber vurguyu da öldürür.
- **Fatura önizlemesi**: `cover` → `contain`. A4 sayfa kırpılıp ortadan şerit gösteriliyordu
  (kullanıcı bildirdi). Yükseklik 160→220, kâğıt beyazı zemin.
- **Yetkili servis ekranı** (`service_directory_screen.dart`): marka destek hattı + ARA;
  WhatsApp YALNIZ `whatsappVerified: true` ise (LG, Arçelik, Beko, Dyson — kullanıcı wa.me
  işletme profilinden doğruladı); 81 il seçimi (**KONUM İZNİ YOK** — Play beyanı bozulmasın);
  `nearbyServices` ile yakındaki servisler + "Mühür doğrulamaz, yetkisiz servis garantiyi
  düşürebilir" uyarısı + "Powered by Google".
- **Places**: 29 marka (28'inde telefon). Üretimde doğrulandı. Kota 30/gün, önbellek 30 gün.
  **Anahtar tuzağı**: sırra yanlışlıkla komut satırı yapıştırılmıştı (73 karakter, "fire" ile
  başlıyordu) → Google "API key not valid" (400 INVALID_ARGUMENT) diyordu. Doğru anahtar 39
  karakter, `AIza` ile başlar. Sır biçimini değeri görmeden doğrulamak için uzunluk+önek bak.
- **Veri hatası**: "Bosch Profesyonel" anahtarı boşluksuz yazılmıştı; gerçek normalize edici
  boşluğu KORUR (`bosch profesyonel`) — o marka hiç eşleşmezdi. Tüm kayıtlar yeniden üretildi.
- Kullanıcının kasasına **10 test ürünü** eklendi (geçici `seedTestProducts` fonksiyonuyla,
  kullanımdan HEMEN SONRA silindi). Kapsam: WhatsApp'lı/telefonlu/eşleşmeyen marka, dolmuş garanti,
  7/27 gün kalan, bakım gerektiren kombi, farklı kategoriler.
- 390 Flutter + 232 functions testi yeşil. APK: `~/Downloads/muhur-servis-ekrani.apk`
  (telefon USB'de değildi, kurulamadı — `adb install -r` ile kurulacak).

## 📦 SABAH: hazır duran paket
- **AAB sürüm kodu 4**: `~/Downloads/muhur-surum4.aab` (ve build/app/outputs/bundle/release/)
- Sürüm notları: `store/play/tr/surum-notlari.txt` (485/500) · `store/play/en/release-notes.txt` (474/500)
- Deploy EDİLDİ (üretimde): `deleteAccount`, `thhPetition`, `sendDueNotifications`, `onProductWritten`,
  firestore kuralları, gizlilik politikası. E-posta ve tarama fonksiyonlarına dokunulmadı.
- 19 commit push edildi (main).

## Kapalı test artıkları (görev #16) — kalanlar
Karar: kullanıcı "kapalı teste çıkalım direkt" dedi; abonelik de test edilecek (görev #17), mağaza görselleri görev #18.

TAMAMLANAN (17 Ağu gecesi):
- Release imza zinciri: keystore `~/anahtarlar/muhur-release.keystore` (bilgiler yanındaki BILGILERI.txt'te,
  şifreler repoya GİRMEZ), `android/key.properties` (gitignore'da), signing config, sürüm 1.0.0+1
- **Release AAB HAZIR**: `build/app/outputs/bundle/release/app-release.aab` (64MB)
- Release SHA-1/256 → Firebase'e eklendi, google-services.json tazelendi (oauth_client 2→3;
  release imzada Google girişi çalışır). NOT: keytool sistemde YOK — JBR kullan:
  `/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/keytool`
- Gizlilik politikası YAYINDA: **https://muhur-kasa.web.app/gizlilik.html** (hosting/ dizini, firebase.json'a hosting eklendi)
- Mağaza metinleri hazır (pazarlama ajanı): `store/play/tr|en/` (başlık 30/30, kısa 73/80 vb.),
  `store/ekran-basliklari.txt` (5 ekran TR+EN), `legal/veri-guvenligi-formu.md` (Play formu kopya kâğıdı)
- Başlık kararı (kullanıcı onayı + SEO teyidi): **"Mühür: Fatura & Garanti Kasası"** — "fiş" kelimesi kısa açıklamada
- **Release APK HAZIR**: `build/app/outputs/flutter-apk/app-release.apk` (64MB, 17 Ağu 01:32).
  Telefona kurulamadı — cihaz USB'den düşmüştü; kablo takılınca: `adb install -r <apk yolu>`

SIRADAKİLER (öncelik sırasıyla):
1. Release APK'yı telefona kur (`adb install -r` — flutter install YASAK, veri siler) → duman testi:
   Google girişi + AI tarama + bildirim izni. Telefon: R5GL506KBEE, kablo oynak (çıkarsa yeniden tak).
2. Telefondan 5 mağaza ekran görüntüsü çek (adb screencap; TR arayüz, V2 tasarım; başlıklar ekran-basliklari.txt)
3. tasarimci ajanla görev #18: 512×512 ikon + 1024×500 öne çıkan görsel + vitrin ekranları → `store/`
4. Muhur repo commit+push (imza config + store/ + legal/ + hosting/ — key.properties HARİÇ, zaten ignore'da).
   Push biçimi: `git -C /Users/alenasavitskaya/Downloads/muhur push origin main` (kirpictures hook'una takılmaz)
5. Play Console rehberli oturum (kullanıcıyla): AAB yükle, içerik derecelendirme, veri güvenliği formu
   (cevaplar veri-guvenligi-formu.md'de), gizlilik URL'i gir, testçi e-posta listesi (kullanıcıdan 5-10 adres!)
6. İlk yüklemeden SONRA: Play App Signing SHA'sını Firebase'e ekle (unutma — Google girişi mağaza kurulumunda kırılır)
7. Görev #17: RevenueCat + Play abonelik (aylık ₺39,99 / yıllık ₺299; kullanıcının Takiply'den RC hesabı var)

## Eski durum (14 Ağustos 2026, akşam devri)

## Ne çalışıyor (telefonda doğrulandı)
- Kasa ekranı: konsepte birebir (halkalı geri sayım, uyarı şeridi, gün çipleri), Firestore canlı akış
- Manuel ürün ekleme + detay sayfası (sil dahil)
- **AI tarama uçtan uca ÇALIŞIYOR**: kamera/galeri/PDF → Storage → parseReceipt (Haiku→Sonnet) → onay ekranı → kasa
- Anonim auth, owner-only Firestore/Storage kuralları yayında

## Altyapı
- Firebase: `muhur-kasa` (Blaze, europe-west1; Firestore + Storage + Functions)
- Secret: ANTHROPIC_API_KEY v2 (v1 bozuktu — 401; yenilendi, imha edildi)
- Cihaz kurulumu: `flutter install --debug -d R5GL506KBEE` (adb: ~/Library/Android/sdk/platform-tools)
- Depo: 6 commit, push YOK (uzak depo henüz açılmadı)

## Sıradaki adımlar (öncelik sırasıyla)
1. Bildirimler: garanti bitimine 60/30/7 gün kala (FCM + scheduled function + notifications alt koleksiyonu — şema plandaki gibi)
2. Paylaşım akışı: Android intent-filter + iOS share extension (e-posta PDF'i doğrudan uygulamaya)
3. Google/Apple Sign-In (anonim hesabı bağlama/link ile — veri kaybolmasın)
4. Onboarding (3 sayfa) + l10n TR/EN taraması
5. Belge görüntüleme cilası + kategori ikonları gözden geçirme

## Notlar
- UI konsepti: https://claude.ai/code/artifact/e1ddd4d1-ec0c-48be-8a23-5df5440130b9
- Pazar raporu: https://claude.ai/code/artifact/a645d101-b1e6-46fb-81aa-a719ab18509c
- Kararlar (isim, fiyat, konumlama) ana oturum hafızasında: `muhur-uygulamasi.md`
- Storage'da test artıkları var (anon kullanıcılar altında 3 adet test.jpg) — önemsiz, ilk temizlikte silinebilir

## 16 Ağustos — "ağır mimari gün" özeti
Tamamlanan: GitHub push (origin/main) · Bildirimler 60/30/7 (FCM + günlük 09:00 zamanlayıcı, deploy'da) · Google Sign-In + anonim hesap bağlama + karşılama ekranı · Android paylaşım akışı (PDF/görsel → AI tarama) · Pro paywall (konsept 04) + 15 ürün limiti · Marka garanti tablosu (8 marka, kaynaklı, JSON asset) · App Check (yaptırımsız) · E-posta içe aktarma iskeleti (uyku modunda deploy'lu).

### Bekleyen kararlar / sonraki adımlar
- Domain (muhur.app?) + Mailgun hesabı → e-posta aktifleştirme (4 adım: functions/APP_CHECK_DEBUG_TOKEN.md yanındaki inbound listesine bak; MAILGUN_SIGNING_KEY secret + INGEST_DOMAIN + MX/route + uçtan uca test)
- RevenueCat/Play faturalandırma → Pro satın alma gerçek olacak (ekran hazır)
- App Check debug token'ı konsola ekle + yayın öncesi enforcement aç (functions/APP_CHECK_DEBUG_TOKEN.md)
- Kompresör/motor parça garantileri (7-20 yıl): yalnız bilgi notu olarak gösterilecek, warrantyMonths'a ASLA yazılmayacak (mimar kararı)
- iOS günü: APNs, share extension, Apple Sign-In, App Attest
- Telefonda gerçek Gmail paylaşımıyla content:// akışı teyidi
- 16 Ağu akşam: hesap-geçiş hatası düzeltildi (güncel credential + taze bilet yeniden deneme + karşılama çakışma akışı); telefonda doğrulandı. Cila fikri: çıkış sonrası boş kasada "Misafir moddasın — kasan Google hesabında" bilgi şeridi.
- Faz 1 TAMAM (16 Ağu): onboarding + l10n TR/EN + misafir şeridi + belge görüntüleyici + K1 "Mum Mühür" logosu (adaptive icon/iOS/splash/uygulama içi). Denetçi incelemesi temiz. Logo raporu: https://claude.ai/code/artifact/5b030331-449f-407d-be94-1b548d0b0acf
- KARAR (16 Ağu): Pro/RevenueCat, uygulama "oturana" kadar ERTELENDİ. Oturtma programı: ① doğruluk kampanyası (15-20 gerçek fiş, ölçüm→kalibrasyon) ② Crashlytics+Analytics ③ 1-2 hafta sahibinin gerçek kullanımı ④ mini kapalı test + uygulama içi feedback kanalı (Takiply saha düzeni). Pro ancak bu döngü sonrası.
- E-POSTA CANLI (16 Ağu): Mailgun (EU) + fatura.kirpictures.com MX + imza doğrulama + uçtan uca test BAŞARILI. Cila borçları: ① işlenemeyen e-postalar (failed_no_attachment/failed_parse) kullanıcıya görünür olsun + bilgi push'u ② e-posta adresi yalnız Google bağlıyken önerilsin (misafir adresi hesap geçişinde sahipsiz kalıyor) ③ hesap geçişinde adres değişim uyarısı.
- Zincir tamam (17 Ağu): ① Toplu okutma (çoklu seçim + sıralı kuyruk + art arda onay + limit uyumu) ② Doğruluk kalibrasyonu (ISO para birimi, sarf reddi, tools kategorisi, tarih sertleştirme — yeniden koşuyla KANITLI: rapor2.md) ③ Cila (e-posta adresi yalnız Google bağlıyken, "Belge ekle" işlevsel, okunamayan e-postalar görünür+temizlenebilir). Akıllı e-posta (link takibi + gövdeden belgesiz taslak) de canlıda doğrulandı. SIRADA: tasarım güncellemeleri turu (kullanıcıyla ekran ekran) + dil düzeltmesi (kullanıcı talimatıyla EN SONA) + telefonda toplu kurulum/duman.
- Fikir havuzu (17 Ağu, kullanıcı önerisi — kapalı test SONRASI değerlendirilecek):
  ① İkinci el "Doğrulama Kartı" (fatura+kalan garanti → şık PDF/görsel; viral potansiyel — EN GÜÇLÜ ADAY)
  ② Aksiyonlu bildirimler (60/30 gün: yalnız uyarı değil, yetkili servis linki/randevu önerisi)
  ③ THH başvuru dilekçesi şablonu (TR'ye özgü fark yaratıcı)
  ④ Periyodik bakım/sigorta hatırlatıcıları (kombi bakımı, muayene, kasko — kullanım sıklığını aya yayar)
  ⑤ Yetkili servis rehberi (markadan servis sorgulama linki)
  — ML Kit + regex hibrit ÖNERİLMEDİ: maliyet zaten ~10-20 krş/belge, amiral özellik "hatasız" doğruluk;
    ücretsiz katmanda kalite düşürmek markayı zedeler. Maliyet artarsa ücretsize aylık tarama kotası yeterli.
- Geri bildirim turu (17 Ağu): Tasarım V2 uygulandı (ışık/derinlik/hareket + mühür damgası animasyonu) · model adı kullanıcıdan gizlendi · Pro plan kartları eşit boy + seçim beyaz/büyüme animasyonu · DİL DÜZELTİLDİ (kök neden: çözümleyici 'en' arıyordu; artık listede tr varsa Türkçe) · PDF ilk sayfa önizlemesi (pdfx) onay ekranı + detay kartında. 265/265 test. Kod tarafında bilinen açık hata YOK — oturtma dönemi başlayabilir (gerçek kullanım + testçi listesi bekleniyor).
