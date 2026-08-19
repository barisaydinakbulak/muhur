import '../services/auth_service.dart';

/// Avatar rozetinde gösterilecek baş harfi döner: önce ad, yoksa e-posta,
/// o da yoksa (anonim/oturumsuz) misafir simgesi olarak "?".
/// Kullanıcının gösterilebilir bir baş harfi var mı (ad ya da e-posta) —
/// yoksa arayüz "?" harfi yerine kişi silueti ikonu göstermelidir: koyu daire
/// içindeki "?" saha denetiminde yardım/SSS düğmesi sanıldı (bkz.
/// `home_screen.dart` `_Avatar`).
bool avatarHasInitialFor(AuthUserInfo? user) {
  final name = user?.displayName?.trim();
  if (name != null && name.isNotEmpty) return true;
  final email = user?.email?.trim();
  return email != null && email.isNotEmpty;
}

String avatarInitialFor(AuthUserInfo? user) {
  final name = user?.displayName?.trim();
  if (name != null && name.isNotEmpty) {
    return name[0].toUpperCase();
  }
  final email = user?.email?.trim();
  if (email != null && email.isNotEmpty) {
    return email[0].toUpperCase();
  }
  return '?';
}
