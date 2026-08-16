/**
 * E-posta gövdesini (link'ten PDF çıkmadığı durumda) modele göndermek için
 * düz metne indirger. Bağımlılık eklemeden basit tag-strip + entity-decode —
 * tam bir HTML parser DEĞİL, yalnızca modele okunabilir metin üretmek için
 * yeterli bir yaklaşıklama.
 */

/** Modele gönderilecek gövde metninin üst sınırı (karakter). */
export const MAX_BODY_TEXT_LENGTH = 15_000;

const NAMED_ENTITIES: Record<string, string> = {
  amp: "&",
  lt: "<",
  gt: ">",
  quot: '"',
  apos: "'",
  nbsp: " ",
  ndash: "–",
  mdash: "—",
  hellip: "…",
  copy: "©",
};

function decodeEntities(text: string): string {
  return text.replace(/&(#x?[0-9a-fA-F]+|[a-zA-Z]+);/g, (match, entity: string) => {
    if (entity[0] === "#") {
      const codePoint = entity[1] === "x" || entity[1] === "X"
        ? parseInt(entity.slice(2), 16)
        : parseInt(entity.slice(1), 10);
      if (Number.isNaN(codePoint)) return match;
      try {
        return String.fromCodePoint(codePoint);
      } catch {
        return match;
      }
    }
    return NAMED_ENTITIES[entity] ?? match;
  });
}

/**
 * HTML gövdesini kaba düz metne indirger: `<script>`/`<style>` içeriğini
 * tamamen atar, kalan etiketleri satır sonuna çevirir, HTML entity'lerini
 * çözer, fazla boşluğu sadeleştirir.
 */
export function htmlToPlainText(html: string): string {
  const withoutScriptsAndStyles = html
    .replace(/<script[\s\S]*?<\/script>/gi, " ")
    .replace(/<style[\s\S]*?<\/style>/gi, " ")
    .replace(/<!--[\s\S]*?-->/g, " ");

  const withLineBreaks = withoutScriptsAndStyles
    .replace(/<(br|\/p|\/div|\/tr|\/li|\/h[1-6])\s*\/?>/gi, "\n")
    .replace(/<[^>]+>/g, " ");

  const decoded = decodeEntities(withLineBreaks);

  return decoded
    .split("\n")
    .map((line) => line.replace(/[ \t]+/g, " ").trim())
    .filter((line) => line.length > 0)
    .join("\n")
    .trim();
}

/**
 * Mailgun `body-plain`/`body-html` alanlarından modele gönderilecek düz metni
 * üretir: `bodyPlain` varsa ve boş değilse tercih edilir (zaten düz metin —
 * strip gerekmez), yoksa `bodyHtml` [htmlToPlainText] ile indirgenir.
 * Sonuç [MAX_BODY_TEXT_LENGTH] karakterle sınırlanır. İkisi de yoksa/boşsa
 * `null`.
 */
export function extractEmailBodyText(
  bodyHtml: string | undefined | null,
  bodyPlain: string | undefined | null
): string | null {
  const plain = typeof bodyPlain === "string" ? bodyPlain.trim() : "";
  if (plain.length > 0) {
    return plain.slice(0, MAX_BODY_TEXT_LENGTH);
  }

  const html = typeof bodyHtml === "string" ? bodyHtml : "";
  if (html.trim().length === 0) return null;

  const text = htmlToPlainText(html);
  if (text.length === 0) return null;
  return text.slice(0, MAX_BODY_TEXT_LENGTH);
}
