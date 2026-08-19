import 'dart:async';

/// [source] üzerinde art arda hızlı gelen olayları [duration] kadar
/// "sakinleşme" bekleyip yalnız SONUNCUSUNU dışarı verir — ara değerler hiç
/// sızmaz. Saf bir Stream dönüşümü, hiçbir dış bağımlılık gerekmez.
///
/// Kullanım amacı: `main.dart`'taki `_AppBootstrap`, oturum durumuna göre
/// [WelcomeScreen]/[HomeScreen] arasında geçiş yapıyor. `AuthService.signOut()`
/// çıkışta ÖNCE oturumu kapatıp (`null`) HEMEN ARDINDAN yeni bir anonim
/// oturum açıyor (uygulama her zaman çalışır kalsın diye) — bu iki olay
/// debounce edilmeden dinlenirse ekran bir anda Karşılama'ya geçip hemen
/// ardından tekrar Kasa'ya döner: kullanıcı bunu "tak diye çıkıyor" gibi
/// algılar. Debounce, bu geçici ara durumu (ve StreamBuilder'ın gereksiz
/// yeniden kurulumunu) yutar; yalnızca son (kalıcı) durum ekrana yansır.
Stream<T> debounceStream<T>(Stream<T> source, Duration duration) {
  late final StreamController<T> controller;
  Timer? timer;
  StreamSubscription<T>? subscription;

  controller = StreamController<T>(
    onListen: () {
      subscription = source.listen(
        (event) {
          timer?.cancel();
          timer = Timer(duration, () {
            if (!controller.isClosed) controller.add(event);
          });
        },
        onError: (Object error, StackTrace stackTrace) {
          timer?.cancel();
          if (!controller.isClosed) controller.addError(error, stackTrace);
        },
        onDone: () {
          timer?.cancel();
          if (!controller.isClosed) controller.close();
        },
      );
    },
    onCancel: () {
      timer?.cancel();
      return subscription?.cancel();
    },
  );
  return controller.stream;
}
