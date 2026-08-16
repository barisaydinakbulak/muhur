#!/usr/bin/env python3
"""Doğruluk kampanyası düzeneği: bir klasördeki fiş/faturaları gerçek üretim
hattından (Storage → parseReceipt → Claude) geçirir, sonuçları tabloya döker.

Kullanım: python3 run_batch.py ~/Downloads/fisler
Çıktı:   aynı klasöre sonuclar.json + rapor.md
"""

import json
import mimetypes
import pathlib
import re
import subprocess
import sys
import time
import urllib.parse
import urllib.request

PROJE = "muhur-kasa"
BUCKET = "muhur-kasa.firebasestorage.app"
FN_URL = "https://europe-west1-muhur-kasa.cloudfunctions.net/parseReceipt"
DESTEKLI = {".jpg", ".jpeg", ".png", ".webp", ".pdf"}


def api_key() -> str:
    gs = pathlib.Path(__file__).resolve().parents[2] / "android/app/google-services.json"
    m = re.search(r'"current_key":\s*"([^"]+)"', gs.read_text())
    if not m:
        sys.exit("google-services.json içinde API anahtarı bulunamadı")
    return m.group(1)


def post_json(url: str, body: dict, headers: dict) -> dict:
    req = urllib.request.Request(
        url,
        data=json.dumps(body).encode(),
        headers={"Content-Type": "application/json", **headers},
    )
    try:
        with urllib.request.urlopen(req, timeout=180) as r:
            return json.loads(r.read())
    except urllib.error.HTTPError as e:
        return {"_http_error": e.code, "_body": e.read().decode()[:400]}


def anon_login(key: str) -> tuple[str, str]:
    r = post_json(
        f"https://identitytoolkit.googleapis.com/v1/accounts:signUp?key={key}",
        {"returnSecureToken": True},
        {},
    )
    return r["idToken"], r["localId"]


def upload(token: str, uid: str, path: pathlib.Path, mime: str) -> str:
    name = urllib.parse.quote(f"users/{uid}/receipts/batch-{path.name}", safe="")
    req = urllib.request.Request(
        f"https://firebasestorage.googleapis.com/v0/b/{BUCKET}/o?uploadType=media&name={name}",
        data=path.read_bytes(),
        headers={"Authorization": f"Firebase {token}", "Content-Type": mime},
    )
    with urllib.request.urlopen(req, timeout=180) as r:
        json.loads(r.read())
    return f"users/{uid}/receipts/batch-{path.name}"


def main() -> None:
    klasor = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "~/Downloads/fisler").expanduser()
    dosyalar = sorted(p for p in klasor.iterdir() if p.suffix.lower() in DESTEKLI)
    if not dosyalar:
        sys.exit(f"{klasor} içinde desteklenen dosya yok ({', '.join(sorted(DESTEKLI))})")

    key = api_key()
    token, uid = anon_login(key)
    print(f"{len(dosyalar)} belge işlenecek (test kullanıcısı: {uid})\n")

    sonuclar = []
    for i, p in enumerate(dosyalar, 1):
        mime = mimetypes.guess_type(p.name)[0] or "application/octet-stream"
        t0 = time.time()
        try:
            yol = upload(token, uid, p, mime)
            cevap = post_json(
                FN_URL,
                {"data": {"storagePath": yol, "mimeType": mime}},
                {"Authorization": f"Bearer {token}"},
            )
            sure = round(time.time() - t0, 1)
            kayit = {"dosya": p.name, "sure_sn": sure}
            if "result" in cevap:
                kayit.update(cevap["result"])
            else:
                kayit["hata"] = cevap.get("error", cevap)
            sonuclar.append(kayit)
            ozet = kayit.get("hata") or (
                f"{kayit.get('store')} | {(kayit.get('product') or {}).get('name')} | "
                f"{kayit.get('purchase_date')} | {kayit.get('total_amount')} {kayit.get('currency')} | "
                f"{kayit.get('model', '?').split('-')[1] if kayit.get('model') else '?'}"
            )
            print(f"[{i}/{len(dosyalar)}] {p.name} ({sure}s) → {ozet}")
        except Exception as e:  # tek dosya hatası kampanyayı durdurmasın
            sonuclar.append({"dosya": p.name, "hata": str(e)})
            print(f"[{i}/{len(dosyalar)}] {p.name} → HATA: {e}")

    (klasor / "sonuclar.json").write_text(json.dumps(sonuclar, ensure_ascii=False, indent=2))

    satirlar = [
        "| # | Dosya | Tür | Mağaza | Ürün | Tarih | Tutar | Garanti | Model | Süre | Düşük güven |",
        "|---|---|---|---|---|---|---|---|---|---|---|",
    ]
    for i, s in enumerate(sonuclar, 1):
        if "hata" in s:
            satirlar.append(f"| {i} | {s['dosya']} | HATA | {json.dumps(s['hata'], ensure_ascii=False)[:80]} | | | | | | {s.get('sure_sn','')} | |")
            continue
        guv = s.get("confidence") or {}
        dusuk = ", ".join(k for k, v in guv.items() if isinstance(v, (int, float)) and v < 0.7) or "-"
        urun = (s.get("product") or {}).get("name") or "-"
        satirlar.append(
            f"| {i} | {s['dosya']} | {s.get('document_type','?')} | {s.get('store') or '-'} | {urun} | "
            f"{s.get('purchase_date') or '-'} | {s.get('total_amount') or '-'} {s.get('currency') or ''} | "
            f"{s.get('warranty_months') or '-'} ay | {s.get('model','?')} | {s.get('sure_sn','')}s | {dusuk} |"
        )
    (klasor / "rapor.md").write_text("\n".join(satirlar) + "\n")
    print(f"\nRapor: {klasor/'rapor.md'} · Ham veri: {klasor/'sonuclar.json'}")


if __name__ == "__main__":
    main()
