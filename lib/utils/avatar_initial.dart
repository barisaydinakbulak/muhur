import '../services/auth_service.dart';

/// Avatar rozetinde gösterilecek baş harfi döner: önce ad, yoksa e-posta,
/// o da yoksa (anonim/oturumsuz) misafir simgesi olarak "?".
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
