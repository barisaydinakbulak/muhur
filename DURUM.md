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
