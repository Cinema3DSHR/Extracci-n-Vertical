#!/usr/bin/env python3
"""LA LÁMINA DEL CORTE: junta las fotos de tests/corte.tscn (una por sector, todas a la misma escala) en el edificio entero, con el cielo, la tierra y los nombres.
   python3 tools/mundo/corte.py <carpeta de fotos> <px por metro> <salida.jpg> [ancho final]"""
import json, math, os, random, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont
RAIZ = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); D = json.load(open(os.path.join(RAIZ, "data", "mundo.json"))); P = 3.6
fotos, ppm, sal = sys.argv[1], float(sys.argv[2]), sys.argv[3]; S = D["sectores"]; X0, X1, Y0, Y1 = -92.0, 92.0, -18.5, 122.0
W, H = round((X1 - X0) * ppm), round((Y1 - Y0) * ppm); px = lambda x: round((x - X0) * ppm); py = lambda y: round((Y1 - y) * ppm); r = random.Random(4)
F = lambda t, n="600": ImageFont.truetype(os.path.join(RAIZ, "systems", "ui", "fuentes", "barlow_%s.woff2" % n), round(t * ppm))
# cielo: de azul noche a la luz de la ciudad en el horizonte
cielo = Image.new("RGB", (1, H))
for j in range(H):
    y = Y1 - j / ppm; k = max(0.0, min(1.0, y / 120)); g = (1 - k) ** 2.4; cielo.putpixel((0, j), (int(9 + 62 * g), int(13 + 40 * g), int(27 + 34 * g)) if y > 0 else (24, 19, 17))
im = cielo.resize((W, H)); d = ImageDraw.Draw(im)
for _ in range(420): x, y = r.uniform(X0, X1), r.uniform(45, Y1); v = r.randint(70, 170); d.point((px(x), py(y)), (v, v, min(255, v + 18)))
for capa, col, luz, hh in ((0, (20, 24, 38), 0.16, (30, 74)), (1, (13, 16, 27), 0.24, (16, 48))):                         # la ciudad de atrás
    x = X0 - 3
    while x < X1:
        w, h = r.uniform(8, 17), r.uniform(*hh); d.rectangle([px(x), py(h), px(x + w), py(0)], col)
        for a in range(int(w / 1.7)):
            for b in range(int(h / 2.6) - 1):
                if r.random() < luz: c = r.choice(((206, 164, 96), (170, 140, 92), (120, 150, 190))); d.rectangle([px(x + 0.6 + a * 1.7), py(2.2 + b * 2.6 + 1.1), px(x + 0.6 + a * 1.7 + 0.8), py(2.2 + b * 2.6)], tuple(int(q * (0.42 + 0.3 * capa)) for q in c))
        x += w + r.uniform(-1.5, 3.5)
im = im.filter(ImageFilter.GaussianBlur(ppm * 0.05)); d = ImageDraw.Draw(im)
for y, c in ((-3.0, (30, 24, 21)), (-8.5, (35, 28, 24)), (-13.0, (29, 25, 24))): d.rectangle([0, py(y), W, py(y - 2.4)], c)      # tierra
for _ in range(900): x, y, t = r.uniform(X0, X1), r.uniform(Y0, -1.2), r.uniform(0.1, 0.45); v = r.randint(-6, 12); d.ellipse([px(x), py(y), px(x + t), py(y - t * 0.6)], (34 + v, 28 + v, 25 + v))
d.rectangle([0, py(0.0), W, py(-0.9)], (46, 47, 52)); d.rectangle([0, py(0.12), W, py(0.0)], (92, 92, 96))                       # la calle
for x in list(range(-88, -62, 9)) + list(range(66, 92, 9)):
    d.line([px(x), py(0), px(x), py(7)], (52, 55, 62), max(2, round(ppm * 0.14))); d.line([px(x), py(7), px(x + 1.6), py(7.2)], (52, 55, 62), max(2, round(ppm * 0.12)))
    h = Image.new("RGBA", (W, H), 0) if False else None; d.ellipse([px(x + 1.2), py(7.25), px(x + 2.0), py(6.95)], (255, 224, 170))
# el cuerpo del edificio (losas y paredes cortadas) y cada sector encima
cuerpo = (15, 17, 22)
def caja(x0, y0, x1, y1): d.rectangle([px(x0), py(y1), px(x1), py(y0)], cuerpo)
caja(-60.7, -4.4, 60.7, 7.2); caja(-44.7, -11.7, 44.7, -3.6); caja(-30.7, 7.0, 30.7, 27 * P - 0.3)
hay = 0
for s in sorted(S, key=lambda s: (s["rect"][1] > 0, s["nivel"])):
    f = os.path.join(fotos, s["id"] + ".png")
    if not os.path.exists(f): continue
    a = Image.open(f).convert("RGBA"); hay += 1; y = s["nivel"] * P - 0.3 + a.height / ppm; q = (px(s["rect"][0]), py(y))
    if s["id"] not in ("terraza", "azotea"): fondo = Image.new("RGBA", a.size, cuerpo + (255,)); fondo.alpha_composite(a); im.paste(fondo.convert("RGB"), q)
    else: im.paste(a, q, a)
d = ImageDraw.Draw(im)
# brillo alrededor de lo prendido: el edificio ilumina la noche
b = im.resize((W // 8, H // 8)).filter(ImageFilter.GaussianBlur(ppm * 0.22)).resize((W, H)); im = Image.blend(im, Image.composite(im, b, Image.new("L", (W, H), 150)), 0.35); d = ImageDraw.Draw(im)
# nombres
AMB, BLA, GRI = (255, 176, 66), (236, 238, 242), (150, 156, 168)
def nota(x, y, t, sub, lado, hasta):
    """Un nombre al costado con su línea hasta el borde del sector."""
    f1, f2 = F(1.75), F(1.15, "500"); xt = px(x); d.line([px(hasta), py(y), px(x + (0.6 if lado < 0 else -0.6)), py(y)], (120, 100, 66), max(1, round(ppm * 0.05))); d.ellipse([px(hasta) - 4, py(y) - 4, px(hasta) + 4, py(y) + 4], AMB)
    an = "rs" if lado < 0 else "ls"; d.text((xt, py(y + 0.0)), t, BLA, f1, an); d.text((xt, py(y - 1.45)), sub, GRI, f2, an)
for n, a, b_ in D["barrios"]:
    y = (a + b_ + 1) / 2 * P; x = 31.6; d.line([px(x), py(a * P + 0.5), px(x), py((b_ + 1) * P - 0.8)], AMB, max(2, round(ppm * 0.09))); d.text((px(x + 1.2), py(y + 0.35)), n.upper(), BLA, F(2.5), "lm"); d.text((px(x + 1.2), py(y - 1.75)), "PISOS %d A %d" % (a, b_) if a != b_ else "PISO %d" % a, AMB, F(1.35), "lm")
nota(62.0, 5.2, "LABORATORIO · ELECTRÓNICA", "Primer piso", 1, 60.4); nota(62.0, 1.6, "BANCO · BOWLING", "Planta baja", 1, 60.4); nota(62.0, -2.2, "MUELLES · ARMERÍA", "Subsuelo", 1, 60.4)
nota(-62.0, 5.2, "CINE · GIMNASIO", "Primer piso", -1, -60.4); nota(-62.0, 1.6, "SUPERMERCADO · PILETA", "Planta baja", -1, -60.4); nota(-62.0, -2.2, "CÁMARAS FRÍAS · MÁQUINAS", "Subsuelo", -1, -60.4)
nota(-46.0, -8.2, "ESTACIÓN EXPRESO 47", "Tres pisos bajo la calle", -1, -44.4); nota(46.0, -8.2, "EL TREN QUE PASA", "Si le das paso, te lleva", 1, 44.4); nota(-33.0, 11.6, "TERRAZA JARDÍN", "Tirolesa a la calle", -1, -31.0); nota(-33.0, 98.4, "AZOTEA", "Helicóptero", -1, -30.4)
x = -88.0; d.text((px(x), py(116.0)), "MERIDIANO", BLA, F(11.5, "800"), "lt"); d.text((px(x), py(103.4)), "Un solo edificio: centro comercial, torre y una estación de tren bajo tierra.", GRI, F(1.7, "500"), "lt")
yy = 97.0
for t, s_ in (("30", "niveles y azotea"), ("103", "sectores conectados"), ("6", "maneras de salir"), ("17", "partidas rápidas adentro"), ("82", "cajas fuertes")): d.text((px(x), py(yy)), t, AMB, F(4.6, "800"), "lt"); d.text((px(x + 8.2), py(yy - 1.35)), s_, BLA, F(2.0), "lt"); yy -= 5.6
if len(sys.argv) > 4: w = int(sys.argv[4]); im = im.resize((w, round(H * w / W)), Image.LANCZOS)
im.save(sal, quality=92); print("corte: %d sectores · %d × %d · %s" % (hay, *im.size, sal))
