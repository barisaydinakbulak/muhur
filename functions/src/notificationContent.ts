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

/**
 * Periyodik bakım bildirimi başlık/gövde metni — [notificationContentFor]
 * ile AYNI üslup (aksiyonlu, ürün adı geçer), ama ayrı fonksiyon: garanti
 * metinlerinin tek satırına dokunmadan eklendi. Kombi bakımı/araç muayenesi
 * gibi hatırlatmalar için — ürün adı geçmeden "bakım zamanı geldi" gibi genel
 * bir ifade kullanıcıyı hangi üründen bahsedildiği konusunda tereddüde
 * düşürür, bu yüzden 60/30/7 garanti metinleriyle aynı desende ürün adı ile
 * başlar.
 */
export function maintenanceNotificationContentFor(
  productName: string,
  days: number,
  reminderName = ""
): { title: string; body: string } {
  const urun = productName.trim() || "Kayıtlı ürünün";
  const ad = reminderName.trim();

  // ADLANDIRILMIŞ hatırlatıcı ("Muayene", "Kombi bakımı"...): başlık adı
  // taşır, gövde ürünle bağlar. Ad YOKSA (eski tek-aralıklı kayıttan taşınan
  // adsız hatırlatıcı) aşağıdaki genel metinler DEĞİŞMEDEN kullanılır —
  // mevcut kullanıcıların bildirimi aynı kalır.
  if (ad) {
    if (days === 7) {
      return {
        title: `${ad} yaklaşıyor`,
        body: `${urun} — ${ad} için tarih bir hafta sonra geliyor.`,
      };
    }
    return {
      title: `${ad} zamanı geldi`,
      body: `${urun} için ${ad} zamanı geldi.`,
    };
  }

  if (days === 7) {
    return {
      title: "Periyodik bakım yaklaşıyor",
      body: `${urun} için periyodik bakım zamanı bir hafta sonra geliyor.`,
    };
  }
  return {
    title: "Periyodik bakım zamanı geldi",
    body: `${urun} için periyodik bakım zamanı geldi.`,
  };
}

/** "maintenance_7" -> 7 gibi bildirim tipinden gün sayısını çıkarır. */
export function daysFromMaintenanceNotificationType(type: string | undefined): number | null {
  const match = type?.match(/^maintenance_(\d+)$/);
  if (!match) return null;
  return Number(match[1]);
}
