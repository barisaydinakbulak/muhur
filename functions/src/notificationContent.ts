/** Garanti bildirimi başlık/gövde metni — saf fonksiyon, test edilebilir.
 *
 * Metinler kilometre taşına göre değişir: yalnız "bitiyor" demek kullanıcıyı harekete
 * geçirmiyor; 60/30/7 gün eşiklerinde ne YAPILABİLECEĞİ söylenir. "Ücretsiz onarım"
 * ifadesi 6502 sayılı Kanun md.11 seçimlik haklarına dayanır (garanti süresi içinde
 * ayıplı mal için ücretsiz onarım) — abartılı vaat değil, yasal hakkın hatırlatması.
 */
export function notificationContentFor(
  productName: string,
  days: number
): { title: string; body: string } {
  const urun = productName.trim() || "Kayıtlı ürünün";

  if (days === 60) {
    return {
      title: "Garantiye 60 gün kaldı",
      body: `${urun} — aksayan bir şey varsa garanti sürerken ücretsiz onarım hakkını kullan.`,
    };
  }
  if (days === 30) {
    return {
      title: "Garantiye 30 gün kaldı",
      body: `${urun} için son ay. Şüphelendiğin bir sorun varsa yetkili servise şimdi başvur.`,
    };
  }
  if (days === 7) {
    return {
      title: "Garantiye 7 gün kaldı ⏳",
      body: `${urun} — bu hafta doluyor. Son kontrol için yetkili servisi aramanın tam zamanı.`,
    };
  }
  return {
    title: "Garanti bitiyor ⏳",
    body: `${urun} garantisi ${days} gün sonra sona eriyor`,
  };
}

/** "warranty_60" -> 60 gibi bildirim tipinden gün sayısını çıkarır. */
export function daysFromNotificationType(type: string | undefined): number | null {
  const match = type?.match(/^warranty_(\d+)$/);
  if (!match) return null;
  return Number(match[1]);
}
