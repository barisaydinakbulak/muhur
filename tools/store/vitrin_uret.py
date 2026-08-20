#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Mühür — Play Store vitrin ekranı üretici.

17 Ağustos'ta elle hazırlanan `store/gorseller/ekran-1..5.png` şablonu piksel
ölçümüyle geri çözüldü; bu betik AYNI kompozisyonu yeniden üretir, yalnız
çerçeve içindeki ham ekran görüntüsü değişir.

Ölçülen şablon (1080×1920):
  arka plan : dikey doğrusal gradyan #0D3A36 → #0D5C55
              (= AppTheme.proBackgroundTop → proBackgroundBottom,
               lib/theme/app_theme.dart:64-65 — hex'in tek kaynağı orası)
  telefon   : dış dikdörtgen x188..890, y400..1839 (703×1440), köşe yarıçapı 64
              2 px kenar çizgisi rgb(70,110,104), 14 px bezel dolgusu rgb(7,26,24)
              iç ekran x204..874, y416..1823 (671×1408), köşe yarıçapı 48
  gölge     : yumuşak siyah, offset (0,+24), Gauss bulanıklık 30, opaklık 0.40
  başlık    : Arial Bold 60 px, beyaz, x=540'ta ortalanmış,
              tek satırda büyük-harf tepesi y=207, satır adımı 77 px
  ham görüntü: 1440×3120 telefon yakalaması, üstten 100 px durum çubuğu kırpılır
              (kalan 1440×3020 → 671×1408 oranı %0.06 sapmayla birebir)
"""

import os
import sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))

# --- ölçülen şablon sabitleri -------------------------------------------------
W, H = 1080, 1920
GRAD_TOP = (0x0D, 0x3A, 0x36)      # AppTheme.proBackgroundTop
GRAD_BOTTOM = (0x0D, 0x5C, 0x55)   # AppTheme.proBackgroundBottom

FRAME = (188, 400, 891, 1840)      # sol, üst, sağ(dışlayan), alt(dışlayan)
FRAME_RADIUS = 64
EDGE_COLOR = (70, 110, 104)        # ince dış çizgi
EDGE_WIDTH = 2
BEZEL_COLOR = (7, 26, 24)
BEZEL_WIDTH = 14                   # çizgi dahil toplam kenar = 16 px
SCREEN_RADIUS = 48

SHADOW_OFFSET = (0, 24)
SHADOW_BLUR = 30
SHADOW_ALPHA = 0.40

TITLE_FONT = "/System/Library/Fonts/Supplemental/Arial Bold.ttf"
TITLE_SIZE = 60
TITLE_CAP_TOP = 207                # tek satırda büyük-harf tepesinin y'si
TITLE_LINE_STEP = 77
TITLE_CENTER_X = 540
TITLE_WRAP_MAX = 820               # bu genişliği aşan başlık iki satıra iner

STATUS_BAR_CROP = 100              # ham yakalamada durum çubuğu yüksekliği

# --- ham görüntüde maskelenecek gerçek kişisel veri ---------------------------
# Profil ekranındaki "E-posta ile ekle" satırı kullanıcının KENDİ kasa alım
# adresini gösteriyor; yayımlanırsa herkes o kasaya belge gönderebilir.
# Alan adı (fatura.kirpictures.com) altyapı, gizli değil — yalnız jeton değişir.
MASKS = {
    "eposta.png": dict(box=(315, 2553, 1104, 2597),
                       text="kasa-9QX4TbKmZp@fatura.kirpictu…"),
    "email.png": dict(box=(315, 1841, 1104, 1885),
                      text="kasa-9QX4TbKmZp@fatura.kirpictu…"),
}
MASK_TEXT_COLOR = (123, 139, 134)  # AppTheme.sectionLabel #7B8B86
MASK_FONT = "/System/Library/Fonts/Supplemental/Arial.ttf"

# --- ekran → başlık eşlemesi --------------------------------------------------
# 1-4: store/ekran-basliklari.txt (pazarlama yazdı).
# 5  : uygulamanın kendi l10n metni `proGateReportSubtitle` — bu ekran için
#      yazılmış başlık yok, metin uydurmak tasarımcının işi değil.
SHOTS = {
    "tr": [
        ("tara.png", "Çek, Mühür okusun"),
        ("kasa.png", "Tüm faturaların tek yerde"),
        ("eposta.png", "Gmail'den paylaş, otomatik işlensin"),
        ("belge-dogrulama-karti.png", "Tek dokunuşla bul, tek dokunuşla paylaş"),
        ("bonus-harcama-raporu.png", "Kategori ve yıl bazında ne harcadığını gör"),
    ],
    "en": [
        ("scan.png", "Snap it, Mühür reads it"),
        ("vault.png", "All your invoices, one place"),
        ("email.png", "Share from Gmail, done automatically"),
        ("document-verification-card.png", "Find it, share it, one tap"),
        ("bonus-spending-report.png", "See what you spent by category and year"),
    ],
}


def gradient():
    img = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(img)
    for y in range(H):
        t = y / (H - 1)
        d.line(
            [(0, y), (W, y)],
            fill=tuple(round(GRAD_TOP[i] + (GRAD_BOTTOM[i] - GRAD_TOP[i]) * t)
                       for i in range(3)),
        )
    return img


def drop_shadow(base):
    mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        [FRAME[0] + SHADOW_OFFSET[0], FRAME[1] + SHADOW_OFFSET[1],
         FRAME[2] - 1 + SHADOW_OFFSET[0], FRAME[3] - 1 + SHADOW_OFFSET[1]],
        radius=FRAME_RADIUS, fill=255,
    )
    mask = mask.filter(ImageFilter.GaussianBlur(SHADOW_BLUR))
    mask = mask.point(lambda v: int(v * SHADOW_ALPHA))
    base.paste(Image.new("RGB", (W, H), (0, 0, 0)), (0, 0), mask)


def rounded(img, radius):
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, img.width - 1, img.height - 1],
                                           radius=radius, fill=255)
    out = img.convert("RGBA")
    out.putalpha(mask)
    return out


def mask_personal_data(shot, filename):
    """Ham yakalamadaki gerçek kişisel veriyi yer tutucuyla değiştirir."""
    spec = MASKS.get(filename)
    if not spec:
        return shot
    x0, y0, x1, y1 = spec["box"]
    d = ImageDraw.Draw(shot)
    d.rectangle([x0 - 4, y0 - 6, x1 + 4, y1 + 6], fill=(255, 255, 255))
    target_w = x1 - x0
    size, font = 47, None
    for s in range(40, 56):
        f = ImageFont.truetype(MASK_FONT, s)
        b = f.getbbox(spec["text"])
        if b[2] - b[0] <= target_w:
            size, font = s, f
    font = font or ImageFont.truetype(MASK_FONT, size)
    b = font.getbbox(spec["text"])
    d.text((x0 - b[0], y0 - b[1]), spec["text"], font=font, fill=MASK_TEXT_COLOR)
    return shot


def screen_image(path, filename):
    shot = Image.open(path).convert("RGB")
    if shot.size != (1440, 3120):
        raise SystemExit(f"beklenmeyen ham boyut {shot.size}: {path}")
    shot = mask_personal_data(shot, filename)
    shot = shot.crop((0, STATUS_BAR_CROP, 1440, 3120))
    inner_w = FRAME[2] - FRAME[0] - 2 * BEZEL_WIDTH - 2 * EDGE_WIDTH
    inner_h = FRAME[3] - FRAME[1] - 2 * BEZEL_WIDTH - 2 * EDGE_WIDTH
    # kapla-ve-kırp: oran farkı %0.1'in altında, kırpma pratikte 1-2 piksel
    scale = max(inner_w / shot.width, inner_h / shot.height)
    shot = shot.resize((round(shot.width * scale), round(shot.height * scale)),
                       Image.LANCZOS)
    left = (shot.width - inner_w) // 2
    top = (shot.height - inner_h) // 2
    return shot.crop((left, top, left + inner_w, top + inner_h))


def draw_phone(base, screen):
    frame = Image.new("RGBA", (FRAME[2] - FRAME[0], FRAME[3] - FRAME[1]), (0, 0, 0, 0))
    d = ImageDraw.Draw(frame)
    d.rounded_rectangle([0, 0, frame.width - 1, frame.height - 1],
                        radius=FRAME_RADIUS, fill=BEZEL_COLOR + (255,),
                        outline=EDGE_COLOR + (255,), width=EDGE_WIDTH)
    inset = EDGE_WIDTH + BEZEL_WIDTH
    frame.alpha_composite(rounded(screen, SCREEN_RADIUS), (inset, inset))
    frame = rounded(frame, FRAME_RADIUS)
    base.paste(frame, (FRAME[0], FRAME[1]), frame)


def wrap(text, font):
    if font.getbbox(text)[2] - font.getbbox(text)[0] <= TITLE_WRAP_MAX:
        return [text]
    words = text.split(" ")
    best, best_score = None, None
    for i in range(1, len(words)):
        a, b = " ".join(words[:i]), " ".join(words[i:])
        wa = font.getbbox(a)[2] - font.getbbox(a)[0]
        wb = font.getbbox(b)[2] - font.getbbox(b)[0]
        score = max(wa, wb)
        if best_score is None or score < best_score:
            best, best_score = (a, b), score
    if best_score and best_score > TITLE_WRAP_MAX:
        print(f"  UYARI: başlık {best_score}px, sınır {TITLE_WRAP_MAX}px — taşabilir")
    return list(best)


def draw_title(base, text):
    font = ImageFont.truetype(TITLE_FONT, TITLE_SIZE)
    lines = wrap(text, font)
    cap_offset = font.getbbox("H")[1]  # metin kutusundan büyük-harf tepesine
    first_top = TITLE_CAP_TOP - (len(lines) - 1) * TITLE_LINE_STEP / 2
    d = ImageDraw.Draw(base)
    for i, line in enumerate(lines):
        b = font.getbbox(line)
        x = TITLE_CENTER_X - (b[0] + b[2]) / 2
        y = first_top + i * TITLE_LINE_STEP - cap_offset
        d.text((x, y), line, font=font, fill=(255, 255, 255))


def build(raw_path, filename, title, out_path):
    base = gradient()
    drop_shadow(base)
    draw_phone(base, screen_image(raw_path, filename))
    draw_title(base, title)
    base.save(out_path, "PNG", optimize=True)
    return out_path


def main():
    if len(sys.argv) > 1 and sys.argv[1] == "--dogrula":
        # Şablon sadakat testi: 17 Ağustos'un HAM görüntüsünü yeniden geçir,
        # çıktı o günün elle yapılmış ekran-1.png'sine benzemeli.
        out = os.path.join(ROOT, "tools/store/_dogrulama-ekran1.png")
        build(os.path.join(ROOT, "store/ekranlar/02-tara.png"), "02-tara.png",
              "Çek, Mühür okusun", out)
        print("doğrulama çıktısı:", out)
        return

    for lang, items in SHOTS.items():
        src = os.path.join(ROOT, f"store/gorseller/play-screenshots-{lang}")
        dst = os.path.join(ROOT, f"store/gorseller/play-screenshots-{lang}-styled")
        os.makedirs(dst, exist_ok=True)
        for i, (fn, title) in enumerate(items, start=1):
            stem = os.path.splitext(fn)[0]
            out = os.path.join(dst, f"{i:02d}-{stem}.png")
            build(os.path.join(src, fn), fn, title, out)
            print(f"{lang} {i}: {title}  ->  {out}")


if __name__ == "__main__":
    main()
