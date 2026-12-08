#!/usr/bin/env python3
"""Alfa Full: texturas propias que Poly Haven no trae (franjas de peligro gastadas, carteles). Se generan una vez:
python3 tools/alfa_full/make_textures.py  → assets/alfa_full/tex/hazard/diff.png, signs/*.png"""
import numpy as np, pathlib
from PIL import Image, ImageDraw, ImageFont, ImageFilter
ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/alfa_full/tex"
rng = np.random.default_rng(7)

def noise(n, scale):
    small = rng.random((n // scale + 2, n // scale + 2))
    im = Image.fromarray((small * 255).astype(np.uint8)).resize((n + scale, n + scale), Image.BICUBIC)
    return np.asarray(im, dtype=np.float32)[:n, :n] / 255.0

# --- franjas de peligro gastadas (amarillo / negro a 45°), tileables
n = 512
y, x = np.mgrid[0:n, 0:n]
band = ((x + y) // (n // 4)) % 2
yellow = np.array([0.86, 0.64, 0.06]); black = np.array([0.05, 0.05, 0.05])
col = np.where(band[..., None] == 0, yellow, black)
wear = noise(n, 8) * 0.6 + noise(n, 32) * 0.4
chip = (wear > 0.68)[..., None]
metal = np.array([0.42, 0.4, 0.37])
col = np.where(chip, metal * (0.7 + 0.5 * noise(n, 4))[..., None], col)
col *= (0.82 + 0.3 * noise(n, 64))[..., None]
(OUT / "hazard").mkdir(parents=True, exist_ok=True)
Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8)).save(OUT / "hazard/diff.png")

# --- carteles (señalética industrial)
def font(sz):
    for f in ["/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf"]:
        if pathlib.Path(f).exists(): return ImageFont.truetype(f, sz)
    return ImageFont.load_default()
(OUT / "signs").mkdir(parents=True, exist_ok=True)
def sign(name, bg, fg, lines, w=512, h=256, border=None):
    im = Image.new("RGB", (w, h), bg); d = ImageDraw.Draw(im)
    if border: d.rectangle([8, 8, w - 9, h - 9], outline=border, width=10)
    total = sum(font(s).getbbox(t)[3] + 10 for t, s in lines); yy = (h - total) // 2
    for t, s in lines:
        f = font(s); bb = f.getbbox(t); d.text(((w - bb[2]) // 2, yy), t, fill=fg, font=f); yy += bb[3] + 10
    a = np.asarray(im, dtype=np.float32) / 255.0
    a *= (0.85 + 0.2 * noise(max(w, h), 16)[:h, :w])[..., None]
    Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(OUT / f"signs/{name}.png")
sign("salida", (20, 120, 60), (240, 250, 240), [("SALIDA", 110), ("➜", 60)])
sign("extintor", (170, 25, 20), (250, 245, 240), [("EXTINTOR", 90)])
sign("peligro", (230, 180, 20), (15, 15, 15), [("PELIGRO", 96), ("ALTA TENSIÓN", 44)], border=(15, 15, 15))
sign("casco", (25, 70, 150), (245, 245, 250), [("USO OBLIGATORIO", 50), ("DE CASCO", 70)])
sign("hueco", (230, 180, 20), (15, 15, 15), [("ATENCIÓN", 84), ("HUECO EN LOSA", 48)], border=(15, 15, 15))
for i, tag in enumerate(["B0", "B1", "B2", "B3", "B4"]):
    sign("piso_" + tag, (35, 38, 42), (235, 200, 40), [(tag, 150)], w=256, h=256)
print("ok")
