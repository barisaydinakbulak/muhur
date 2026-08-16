# Mühür — Claude çalışma kuralları

## Önce oku
**DURUM.md** — canlı devir notu. Her yeni oturumda ilk iş odur; en tepesinde "sabah ilk iş" maddesi olabilir.

## Ürün
Fatura/fiş kasası + garanti takibi. Amiral özellik: belgeyi yapay zekânın **hatasız** okuması.
Doğruluk pahasına ucuzlatma yapılmaz (cihaz içi OCR + regex hibriti bilinçli olarak REDDEDİLDİ —
maliyet zaten ~10-20 krş/belge). Maliyet sorun olursa çözüm kota, kalite düşürmek değil.

## Ortam
- Flutter: `/Users/alenasavitskaya/Downloads/flutter/bin/flutter` (PATH'te olmayabilir, tam yol kullan)
- adb: `~/Library/Android/sdk/platform-tools/adb`
- keytool: `/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/keytool` (sistemde Java YOK)
- Firebase: proje `muhur-kasa`, bölge `europe-west1`, Android app id
  `1:819096797194:android:d79dcc8918aa5d7acb9ff3`

## Değişmez kurallar
- **`flutter install` YASAK** — uygulama verisini siler, kullanıcı oturumu düşer. Her zaman
  `adb install -r <apk>`. İmza değişmişse önce `adb uninstall com.kirpictures.muhur`.
- **`flutter build ... | tail` kullanma** — `> /tmp/log 2>&1; echo $?` ile logla, sonra grep'le.
- Push biçimi: `git -C /Users/alenasavitskaya/Downloads/muhur push origin main`
  (Takiply'nin push öncesi kancası bu oturumlarda yanlış tetikleniyor; Mühür'ün kendi
  analyze+test'i yeşilse sorun yok — kullanıcı onayladı 2026-08-16).
- Commit mesajı Türkçe, sonunda `Co-Authored-By: Claude Fable 5 <noreply@anthropic.com>`.
- `flutter analyze` + `flutter test` + `npm --prefix functions test` push öncesi YEŞİL olmalı.

## Güvenlik (her teslimatın parçası, kullanıcı sormadan)
- Cloud Function'larda kullanıcı kimliği **yalnız `request.auth.uid`**'den alınır. Parametreyle gelen
  uid asla kabul edilmez — başkasının verisine dokunma yolu açılmamalı.
- Firestore/Storage: `users/{uid}/**` sahibi dışına kapalı. Yeni koleksiyon eklerken kuralı da ekle.
- Sırlar (API anahtarı, imza anahtarı, keystore şifresi) repoya, log'a, rapora YAZILMAZ.
  Anahtar deposu: `~/anahtarlar/` (gitignore dışı, repo dışında).

## l10n
`lib/l10n/app_tr.arb` + `app_en.arb` — parity testi var, ikisi birlikte güncellenir. Kullanıcıya
görünen hiçbir metin koda gömülmez. Cihaz dil listesinde `tr` varsa Türkçe (bkz. `lib/utils/locale_resolver.dart`).

## Yayın
- Sürüm: `pubspec.yaml` → `1.0.0+N`. **Play arşivinde 1, 2, 3 yanmış durumda — sıradaki yükleme +4.**
- Release AAB: `flutter build appbundle --release` → `build/app/outputs/bundle/release/app-release.aab`
- Play Console'a yüklemeyi **kullanıcı** yapar; Claude yüklemez.
- Mağaza metinleri `store/play/{tr,en}/`, görseller `store/gorseller/`, gizlilik `hosting/`
  (yayında: https://muhur-kasa.web.app/gizlilik.html · hesap silme sayfası /hesap-silme.html).

## Alt-ajanlar
Ana oturumun modelini Claude değiştirmez; iş alt-ajanlara dağıtılır (kodci/testci/denetci/hizli/
pazarlama/tasarimci/mimar — tanımlar kirpictures projesindeki `.claude/` altında). Ajan kendi
alt-ajanını AÇMASIN (aynı dosyada çakışma yaşandı, 2026-08-16). Aynı dosyaya dokunacak ajanlar
paralel değil sırayla çalıştırılır.

## İletişim
Yanıtlar kısa: soruya cevap + gerekiyorsa tek öneri. Süreç anlatımı ve seçenek envanteri yok.
