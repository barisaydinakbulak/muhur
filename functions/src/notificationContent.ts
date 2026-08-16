/** Garanti bildirimi başlık/gövde metni — saf fonksiyon, test edilebilir. */
export function notificationContentFor(
  productName: string,
  days: number
): { title: string; body: string } {
  return {
    title: "Garanti bitiyor ⏳",
    body: `${productName} garantisi ${days} gün sonra sona eriyor`,
  };
}

/** "warranty_60" -> 60 gibi bildirim tipinden gün sayısını çıkarır. */
export function daysFromNotificationType(type: string | undefined): number | null {
  const match = type?.match(/^warranty_(\d+)$/);
  if (!match) return null;
  return Number(match[1]);
}
