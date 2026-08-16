# App Check debug token (yalnız yerel geliştirme)

Uygulama debug build'de açıldığında Android/iOS App Check SDK'sı bir kerelik
bir "debug secret token" üretir ve bunu **logcat'e** basar (satır şöyle
başlar): `Enter this debug secret token in the Firebase console`.

Bu değer gizlidir — oturum kayıtlarına, commit mesajlarına veya rapora
YAZILMAZ, yalnız cihazdan/emülatörden bakan kişi görür.

## Nasıl bulunur
```
adb logcat | grep -i "debug secret token"
```
(iOS için Xcode konsol çıktısında aynı satır görünür.)

## Konsola nasıl eklenir
1. Firebase Console → proje `muhur-kasa` → App Check → Apps.
2. İlgili Android/iOS app kaydına tıkla → "Manage debug tokens".
3. Yukarıdaki adımla logcat'ten alınan token'ı yapıştır, kaydet.
4. Token eklenmeden de uygulama çalışır (yaptırım kapalı) — bu adım yalnız
   ileride enforcement açıldığında debug cihazların engellenmemesi içindir.

Her yeni debug cihaz/emülatör kurulumunda farklı bir token üretilir; her biri
ayrı ayrı eklenmelidir.
