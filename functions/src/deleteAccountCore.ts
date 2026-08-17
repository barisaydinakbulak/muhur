/**
 * `deleteAccount` Cloud Function'ının ağ/servis çağrısı içermeyen saf
 * yardımcıları — gerçek Firebase ortamı olmadan test edilebilir (bkz.
 * receiptHelpers.ts, ingestAliasCore.ts).
 */

/** Tek bir silme adımının sonucu — özet yanıt ve loglama için. */
export interface DeleteAccountStepResult {
  step: "storage" | "firestore" | "feedback" | "auth";
  ok: boolean;
  /** Silinen dosya/doküman sayısı (yalnız sayılabilen adımlarda dolu). */
  count?: number;
  /** Adım başarısızsa hata mesajı (loglama/istemci teşhisi için). */
  error?: string;
}

/**
 * Kullanıcının Storage dosyalarının bulunduğu prefix'i üretir. SONDAKİ `/`
 * KASITLIDIR: `bucket.getFiles({ prefix })` bir ÖN EK (prefix) eşleşmesi
 * yapar — `/` olmadan `users/abc` prefix'i `users/abc123/...` gibi BAŞKA bir
 * kullanıcının dosyalarını da yanlışlıkla eşleştirip SİLEBİLİRDİ. Bu yüzden
 * `isPathOwnedByUser` (receiptHelpers.ts) ile aynı `users/{uid}/` biçimini
 * kullanır.
 */
export function buildUserStoragePrefix(uid: string): string {
  return `users/${uid}/`;
}

/** Tüm adımlar başarılıysa true — yanıttaki genel `ok` bayrağı için. */
export function allStepsOk(
  steps: readonly DeleteAccountStepResult[]
): boolean {
  return steps.every((s) => s.ok);
}
