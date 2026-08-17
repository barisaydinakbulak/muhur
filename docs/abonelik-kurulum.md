# Mühür: Google Play Aboneliği + RevenueCat Kurulum Kontrol Listesi

**Son güncelleme:** 2026-08-17  
**Proje:** Mühür (com.kirpictures.muhur)  
**Hedef:** Aylık ₺39,99 · Yıllık ₺299  
**Abonelik Limiti:** Ücretsiz 15 ürün, Pro sınırsız

---

## 1. Play Console'da Abonelik Ürünü Oluşturma

### 1.1 APK/AAB Yükleme
**KULLANICI YAPAR**
- Play Console → Mühür uygulamasını seç
- Kapalı test veya iç test track'ine (henüz produksiyona çıkmadığı için) AAB yükle
  - *Not: Play Billing ürün oluşturmak için bundle gerekli*
  - Hedefleme: API Level 24+, minSdkVersion 24 (Billing Library 8 uyumlu)
  
**Kaynak:**
- https://support.google.com/googleplay/android-developer/answer/140504 (2026-08-17)

### 1.2 Ürün Kimliğini Belirle
**KULLANICI YAPAR**
- Ürün kimliği adlandırması önerisi:
  - Aylık: `muhur_pro_monthly` (40 char sınırı içinde)
  - Yıllık: `muhur_pro_yearly`
- Kimlik kuralları: başı harf/sayı, altçizgi/nokta içerebilir, sonra değiştirilmez
- Ürün türü: **Subscription** seç

**Kaynak:**
- https://developer.android.com/google/play/billing/subscriptions (2026-08-17)

### 1.3 Base Plan ve Offer Oluştur
**KULLANICI YAPAR**
- Play Console → Para Kazanma → Abonelikler → Ürün Oluştur
- **Aylık plan:**
  - Billing period: 1 ay
  - Deneme süresi: 7 gün (isteğe bağlı, tavsiye edilir)
  - Fiyat: ₺39,99
  - Bölge seçimi: Türkiye (TR)
- **Yıllık plan:** aynı adımlar, period 1 yıl, fiyat ₺299
- Teklif (Offer): "Early Subscriber" gibi promosyon kodu veya ilk ay indirim eklenebilir ama
  temel konfigürasyon için şimdilik gerekli değil

**Kaynak:**
- https://support.google.com/googleplay/android-developer/answer/12154973 (2026-08-17)
- https://www.revenuecat.com/docs/getting-started/entitlements/android-products (2026-08-17)

---

## 2. Google Cloud Service Account Oluşturma ve Yapılandırma

### 2.1 Google Cloud Proje Oluştur veya Mevcut Projeyi Seç
**KULLANICI YAPAR**
- Google Cloud Console: https://console.cloud.google.com
- Play Console hesabıyla giriş yap
- Proje seç (veya yeni proje oluştur)
- Aynı proje Play Console'daki uygulamayla linked olmalı

**Kaynak:**
- https://www.revenuecat.com/docs/service-credentials/creating-play-service-credentials (2026-08-17)

### 2.2 API'leri Etkinleştir
**KULLANICI YAPAR**
- Google Cloud Console → APIs & Services → Enable APIs
- Etkinleştir:
  1. **Google Play Developer API** (RevenueCat'e abonelik bilgisi almak için)
  2. **Cloud Pub/Sub API** (real-time sunucu bildirimleri; Pub/Sub Editor rolü gerekli)
  3. **Cloud Monitoring API** (queue metrikleri için)
- Uyarı: API'ler etkinleştirildikten sonra erişim 5-15 dakika sürebilir

**Kaynak:**
- https://www.revenuecat.com/docs/service-credentials/creating-play-service-credentials (2026-08-17)

### 2.3 Service Account Oluştur
**KULLANICI YAPAR**
- Google Cloud Console → IAM & Admin → Service Accounts
- **Create Service Account** tıkla
- Doldur:
  - Servis hesabı adı: `muhur-revenuecat-sa` (açıklayıcı)
  - Açıklama: "RevenueCat integration for Mühür subscriptions"
- **Create and Continue** tıkla

**Kaynak:**
- https://www.revenuecat.com/docs/service-credentials/creating-play-service-credentials (2026-08-17)

### 2.4 Rol Ataması
**KULLANICI YAPAR**
- Service Account seçme ekranında atanması gereken roller:
  1. **Pub/Sub Editor** (ZORUNLU: real-time subscription event bildirimleri)
  2. **Monitoring Viewer** (isteğe bağlı: queue metrics)
- **Continue** → **Done**

**Önemli:** En az yetki ilkesi: başka roller (Billing Account Administrator vb.) ekleme

**Kaynak:**
- https://www.revenuecat.com/docs/service-credentials/creating-play-service-credentials (2026-08-17)

### 2.5 JSON Anahtar Oluştur
**KULLANICI YAPAR**
- Google Cloud Console → Service Account seçip tıkla
- **Keys** sekmesi → **Add Key** → **Create new key**
- Format: **JSON** seç
- Anahtar otomatik download olacak (örn. `muhur-revenuecat-sa-12345.json`)
- Dosyayı güvenli sakla (credentials içerir!)

**Kaynak:**
- https://www.revenuecat.com/docs/service-credentials/creating-play-service-credentials (2026-08-17)

---

## 3. Play Console → RevenueCat Bağlantısı

### 3.1 Play Console'da Google Play Developer API Erişim Ver
**KULLANICI YAPAR**
- Play Console → Ayarlar → API Erişimi
- Google Cloud Project seç ve bağla (kullanıcının Play Console hesabıyla linked Cloud Project)
- Service account'u API erişim listesine ekle (varsa otomatik görünebilir)

**Kaynak:**
- https://support.google.com/googleplay/android-developer/answer/6062777 (2026-08-17)

### 3.2 JSON Anahtarı RevenueCat'e Yükle
**KULLANICI YAPAR**
1. RevenueCat Dashboard: https://dashboard.revenuecat.com
2. Mühür uygulamasını seç (veya yeni oluştur)
3. **App Settings** → **Products** → **Android** → **Service Credentials**
4. JSON anahtar dosyasını upload et (2.5'te indirilen)
5. **Save** tıkla
6. RevenueCat erişim onaylansa, yeşil ✓ göreceksin

**Uyarı:** Service account yetkisinin (IAM) yayılması 5-15 dakika sürebilir; upload
sonrası hemen "erişim reddedildi" hatasıysa biraz bekle ve yeniden dene.

**Kaynak:**
- https://www.revenuecat.com/docs/service-credentials/creating-play-service-credentials (2026-08-17)

---

## 4. RevenueCat Dashboard Konfigürasyonu

### 4.1 Android Ürünlerini RevenueCat'e Bağla
**KULLANICI YAPAR**
1. RevenueCat Dashboard → Mühür App
2. **Products** → **Android** sekmesi
3. Play Console'dan oluşturduğun ürün kimliklerini ekle:
   - `muhur_pro_monthly`
   - `muhur_pro_yearly`
4. **Save**

**Not:** RevenueCat otomatik Play Console'dan sorgulayabilirse ürünler görünebilir

**Kaynak:**
- https://www.revenuecat.com/docs/getting-started/entitlements/android-products (2026-08-17)

### 4.2 Entitlement Oluştur
**CLAUDE YAPAR** (veya KULLANICI tarafından danışmanlık + onay)
- RevenueCat Dashboard → **Entitlements**
- Yeni entitlement: `pro` (ya da `premium`)
- Açıklama: "Unlimited products and features"
- **Create**

**Kaynak:**
- https://www.revenuecat.com/docs/getting-started/entitlements (2026-08-17)

### 4.3 Offering Oluştur
**CLAUDE YAPAR** (veya KULLANICI + CLAUDE ortaklığı)
1. RevenueCat Dashboard → **Offerings**
2. Yeni Offering: `default` (veya `pro_plans`)
3. Paketler ekle:
   - **Package 1:**
     - Kimlik: `monthly`
     - Ürün: `muhur_pro_monthly` (Android)
     - Entitlement: `pro`
     - Görüntü adı: "Aylık Pro"
   - **Package 2:**
     - Kimlik: `yearly`
     - Ürün: `muhur_pro_yearly` (Android)
     - Entitlement: `pro`
     - Görüntü adı: "Yıllık Pro (En İyi Değer)"
4. **Save**

**Kaynak:**
- https://www.revenuecat.com/docs/offerings/overview (2026-08-17)

---

## 5. Flutter SDK Entegrasyonu

### 5.1 purchases_flutter Paketini Ekle
**CLAUDE YAPAR** (veya KULLANICI danışma + onay)
1. `pubspec.yaml` dosyasını aç
2. Bağımlılık ekle:
   ```yaml
   dependencies:
     purchases_flutter: ^9.0.0  # Billing Library 8 uyumlu
   ```
3. Minimum SDK versiyonu `android/app/build.gradle` kontrol et:
   ```gradle
   android {
     compileSdkVersion 34
     minSdkVersion 24  # Billing Library 8 gerekli
   }
   ```
4. `flutter pub get`

**Not:** Ağustos 31, 2026 deadline'ında Billing Library 7+ ZORUNLU; Library 8 tavsiye

**Kaynak:**
- https://www.revenuecat.com/docs/getting-started/installation/flutter (2026-08-17)
- https://developer.android.com/google/play/billing (2026-08-17)

### 5.2 RevenueCat SDK Başlat
**CLAUDE YAPAR** (veya KULLANICI + CLAUDE)
- `main.dart` veya `app_main.dart`'da app başlatma sırasında:
  ```dart
  import 'package:purchases_flutter/purchases_flutter.dart';

  void main() async {
    await Purchases.configure(
      PurchasesConfiguration('your-android-api-key')  // RevenueCat Dashboard'dan
    );
    runApp(MyApp());
  }
  ```
- API anahtarı: RevenueCat Dashboard → App Settings → Android API Key
- Başlatma uygulamanın en erken noktasında yapılmalı (splash screen öncesi tavsiye edilir)

**Kaynak:**
- https://www.revenuecat.com/docs/getting-started/configuring-sdk (2026-08-17)

### 5.3 Satın Alma Akışı Uygula
**CLAUDE YAPAR**
- `lib/screens/pro_screen.dart` (zaten var) güncellenecek:
  1. Offerings yükle: `Purchases.getOfferings()`
  2. Paketleri görüntüle
  3. Satın alma: `Purchases.purchasePackage(package)`
  4. Entitlement kontrolü: `Purchases.getCustomerInfo()` → `entitlements['pro']?.isActive`
  5. Hata yönetimi ve kullanıcı geri bildirimi

**Kaynak:**
- https://revenuecat.github.io/codelabs/flutter.html (2026-08-17)

### 5.4 Satın Alma Geri Yükleme (Restore)
**CLAUDE YAPAR**
- Kullanıcı başlatma veya Ayarlar sayfasında "Satın Almayı Geri Yükle" butonu ekle
- Uygula: `await Purchases.restorePurchases()`
- Bilinen sorun: Billing Library 8'de consumed products restore edilmez; abonelik restore edilir
- Mühür (abonelik-only) için bu sorun yok

**Kaynak:**
- https://developer.android.com/google/play/billing/manage-purchases (2026-08-17)

---

## 6. Kapalı Testte Satın Alma Testi

### 6.1 Test Hesaplarını Ekle (License Testers)
**KULLANICI YAPAR**
1. Play Console → Ayarlar → Lisans Test Hesapları
2. Google hesapları ekle (Gmail veya Google Groups):
   - `barisaydinak@gmail.com` (kullanıcı)
   - Test cihazı/emülatörü için geçerli hesaplar
3. **Save**

**Not:** Emülatörde Google Play Services gerekli; ARM64 emülatörü test cihaz olarak kullan

**Kaynak:**
- https://support.google.com/googleplay/android-developer/answer/6062777 (2026-08-17)
- https://developer.android.com/google/play/billing/test (2026-08-17)

### 6.2 Test Cihazına Uygulama Yükle
**KULLANICI YAPAR**
- APK/AAB kapalı test track'inden indir veya `flutter run` ile test cihazına deploy
- Lisans test hesabıyla (6.1) Play Store'dan giriş yap
- Uygulama Play Store'dan indirilirse test ödemi kullanabilir

### 6.3 Abonelik Testi
**KULLANICI YAPAR**
1. Mühür'ü test cihazında aç
2. **Pro Ekranı** → Aylık veya Yıllık abonelik tıkla
3. Play Billing diyaloğu açılmalı (real cihazda veya ARM64 emülatörde)
4. Test ödeme yöntemi ile satın al (ücret almaz)
5. RevenueCat dashboard'da satın alma kaydedilip kaydedilmediğini kontrol et
6. Uygulama `entitlements['pro']?.isActive` kontrol et; Pro özellikler açılmalı

**Test Aboneliği Süreleri (Sandbox):**
- Aylık (1 ay) = 5 dakika (sandbox'da)
- Yıllık (1 yıl) = 30 dakika (sandbox'da)
- Maksimum 6 yenileme sonra otomatik iptal

**Kaynak:**
- https://www.revenuecat.com/blog/engineering/the-ultimate-guide-to-android-subscription-testing (2026-08-17)

### 6.4 Kapalı Test Gereksinimi
**KULLANICI YAPAR** (Play'e yayın öncesi)
- Minimum 12 test cihazı/hesap, 14 gün (2026 kuralı)
- Testçiler uygulamayı etkin açmalı (2+ hafta; boş bir şekilde kurulu olması yeterli değil)
- Kapalı test track başarılıysa prodüksiyona geçilir

**Kaynak:**
- https://support.google.com/googleplay/android-developer/answer/9845334 (2026-08-17)

---

## 7. Play Billing Policy Kuralları

### 7.1 Google Play Billing ZORUNLU
**TÜZÜK:** Dijital abonelik hizmetleri Google Play Billing'ten YAPILMALIDIR. Harici ödeme (stripe,
paypal vb.) yasaktır.

**Mühür'de:** Tüm aylık/yıllık abonelik Google Play Billing → RevenueCat üzerinden olmalı

**Kaynak:**
- https://support.google.com/googleplay/android-developer/answer/10281818 (2026-08-17)

### 7.2 Abonelik Koşullarının Açık Olması
**TÜZÜK:** Uygulamada açıkça görüntülenmelidir:
- Abonelik adı ve fiyat
- Fatura dönemü (aylık/yıllık)
- Otomatik yenileme terimi
- İptal yolu (bkz. 7.3)

**Mühür'de:** `pro_screen.dart` ve abonelik onay ekranında tam bilgi gösterilmeli

**Kaynak:**
- https://developer.android.com/google/play/billing/subscriptions (2026-08-17)

### 7.3 İptal Yolu (2026 Kuralı)
**TÜZÜK:** Aboneliğin iptali **uygulama içinden azami 2 dokunuşta** yapılabilmeli.
- Ana menü → Abonelik Yönetimi → İptal (≤ 2 tap)
- Play Store'a yönlendirme veya web sitesine gönderme yasak

**Mühür'de:** Kullanıcı ayarlarında "Aboneliği İptal Et" kolay erişilebilir olmalı

**Kaynak:**
- https://support.google.com/googleplay/android-developer/answer/12154973 (2026-08-17)
- https://appbot.co/blog/google-play-app-store-changes/ (2026-08-17)

### 7.4 Otomat Yenileme Onayı
**TÜZÜK:** Abonelik satın alırken açık onay gerekli; hileli veya gizli bilgiler yasak

**Mühür'de:** Play Billing dialogu zaten bu gereksinimleri karşılar (Google tarafından)

---

## Bilinen Tuzaklar

### Tuzak 1: Service Account Yetkisinin Yayılması
**Sorun:** JSON anahtar RevenueCat'e yüklendikten hemen sonra "Access Denied" hatası
**Çözüm:** 5-15 dakika bekle. Google Cloud IAM değişiklikleri yayılması zaman alır.
**Kaynağa Erişim:** https://www.revenuecat.com/docs/service-credentials/creating-play-service-credentials

### Tuzak 2: Emülatör ARM64 Sorunu
**Sorun:** x86 emülatörde Google Play Billing çalışmaz
**Çözüm:** ARM64 emülatör kullan veya gerçek cihaz ile test et
**Referans:** iOS enablement dalı notları (simu ARM64-sim engeli vardı; Android da benzer)

### Tuzak 3: Billing Library Versiyonu
**Sorun:** Ağustos 31, 2026 sonrası Billing Library 7 reddedilir
**Çözüm:** purchases_flutter ≥ 9.0.0 kullan (Library 8 ile gelir)
**Kaynak:** https://developer.android.com/google/play/billing

### Tuzak 4: Lisans Test Hesabı Hatırlanması
**Sorun:** Kapalı test track'te satın alma test edilen hesap farklıysa (Play'den giriş hatalı),
test ödemi uygulanmaz
**Çözüm:** Play Store'da lisans test hesabıyla kütüphanede giriş yap; cihaz reboot et

### Tuzak 5: Sandbox Timeframe Bilmemek
**Sorun:** Test edilen aylık aboneliğin 5 dakikada sona ereceğini bilmemek → beklemeler
**Çözüm:** Kurulum kontrol listesi (6.3) sandbox sürelerini belirtiyor; hızlı test için yıllık (30 dk)
kullan

### Tuzak 6: Consumed Products (Satın Almayı Geri Yükle)
**Sorun:** Billing Library 8'de consumed products'lar restore edilemez
**Durum Mühür için:** Mühür abonelik-only olduğu için sorun yok (consumed = one-time purchase)
**Kaynak:** https://developer.android.com/google/play/billing/manage-purchases

---

## Doğrulanamayan Noktalar

1. **Play Console Web Tarayıcısı vs Mobil Uygulama UI Farkı**
   - Araştırma kaynakları Play Console web arayüzünü varsayıyor; mobil uygulamada adımlar
     biraz farklı olabilir (menü konumları)
   - **Çözüm:** Sabah canlı walkthrough'da kontrol et

2. **Mühür Pro_screen.dart'ın Tam Yapısı**
   - Yalnızca dosya adı biliniyor; mevcut satın alma lojikinin ne kadar entegre edildiği bilinmiyor
   - **Çözüm:** CLAUDE tarafından dosya incelenmesi gerekli

3. **RevenueCat API Anahtarı (Android vs iOS Farkı)**
   - Takiply için kullanılan RevenueCat hesabında zaten iOS API anahtarı varsa, Android ayrı mı,
     aynı mı? Bilinen: "proje eklenecek" ama alt detaylar belirsiz
   - **Çözüm:** Kullanıcıdan RevenueCat Dashboard'ı birlikte kontrol et

4. **Kapalı Test 12 Testçisi + Mühür Team Size**
   - Kullanıcı kapalı test'te kaç gerçek testçisi mobilize edebilecek bilinmiyor
   - **Çözüm:** Sabah planlanacak; gerekirse TestFlight (iOS) model halkalar vb.

5. **Play Console API Erişim Onayı (Zaman)**
   - Play Console → API Erişimi bölümünde service account görünüp görünmeyeceği, manuel mı
     otomatik mı doğrulanacağı açık değil
   - **Çözüm:** Adımları izle; boş kalırsa revize edilecek

---

## Özet Kontrol Listesi (Hızlı Referans)

- [ ] 1.1 AAB Play Console kapalı testte yüklendi
- [ ] 1.2-1.3 Abonelik ürünleri oluşturuldu (`muhur_pro_monthly`, `muhur_pro_yearly`)
- [ ] 2.1-2.5 Google Cloud service account + JSON anahtar oluşturuldu
- [ ] 3.1-3.2 JSON anahtar RevenueCat'e yüklendi; yeşil ✓ görüldü
- [ ] 4.1-4.3 RevenueCat: ürünler, entitlement (`pro`), offering (`default`) bağlandı
- [ ] 5.1-5.4 Flutter purchases_flutter paketi, başlatma, satın alma + restore kodu yazıldı
- [ ] 6.1-6.4 Test cihazında kapalı test satın alması başarıyla yapılıp doğrulandı
- [ ] 7.1-7.4 Play Billing politikası kuralları (zorunlu billing, koşullar, iptal) uygulandı
- [ ] Bilinen tuzaklar gözden geçirildi; mitigation plan hazır

---

**Rapor:** 7 ana adım, 16 alt-adım. **Kullanıcı yapması gereken:** Play Console abonelik + test
kurulumu + test cihazı seçimi (≈1-2 saat). **CLAUDE yapması gereken:** purchases_flutter entegrasyonu
+ Rev anuecat dashboard konfigürasyonu (≈1-2 saat). **Doğrulanamayan:** pro_screen.dart yapısı, test
testçi sayısı, RevenueCat multi-app handling. Sabah kullanıcıyla canlı walkthrough öneriliyor.

