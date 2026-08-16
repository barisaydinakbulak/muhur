# Mühür — Durum (14 Ağustos 2026, akşam devri)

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
- Geri bildirim turu (17 Ağu): Tasarım V2 uygulandı (ışık/derinlik/hareket + mühür damgası animasyonu) · model adı kullanıcıdan gizlendi · Pro plan kartları eşit boy + seçim beyaz/büyüme animasyonu · DİL DÜZELTİLDİ (kök neden: çözümleyici 'en' arıyordu; artık listede tr varsa Türkçe) · PDF ilk sayfa önizlemesi (pdfx) onay ekranı + detay kartında. 265/265 test. Kod tarafında bilinen açık hata YOK — oturtma dönemi başlayabilir (gerçek kullanım + testçi listesi bekleniyor).
