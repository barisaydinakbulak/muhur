/// Satıcı adının kısaltılmış GÖRÜNÜM biçimi — veri katmanına dokunmaz.
///
/// E-posta/pazaryeri faturalarında `store` alanı bazen
/// "Hepsiburada / D-MARKET ELEKTRONİK SANAYİ VE TİCARET A.Ş." gibi " / "
/// ile ayrılmış birden çok parça içerir ve dar satırlarda taşar. Burada
/// yalnızca İLK parça gösterilir; [Product.store] olduğu gibi saklanır.
String displayStoreName(String store) {
  final idx = store.indexOf(' / ');
  if (idx == -1) return store;
  final first = store.substring(0, idx).trim();
  return first.isEmpty ? store : first;
}
