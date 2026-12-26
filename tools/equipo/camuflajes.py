"""TELAS DE CAMUFLAJE para trajes, chalecos, mochilas, cascos y cinturones (misma idea que Black Veil: manchas de ruido sobre un color de base), con trama ripstop. Cada tela es un dibujo que se repite
(512 px = 60 cm) → assets/equipo/camo_<id>.webp, y data/camuflajes.json (nombre, precio, colores para la muestra).   python3 tools/equipo/camuflajes.py"""
import json, os
import numpy as np
from PIL import Image
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."); L = 512
def ruido(f, sem, est=(1.0, 1.0)):
    """Ruido suave que se repite: frecuencias enteras alrededor de f."""
    g = np.random.default_rng(sem); fy = np.fft.fftfreq(L) * L; fx = np.fft.rfftfreq(L) * L; k = np.hypot(fx[None] * est[0], fy[:, None] * est[1]); a = np.exp(-((k - f) / (f * 0.45)) ** 2); z = np.fft.irfft2(a * np.exp(2j * np.pi * g.random(a.shape)), (L, L)); return (z - z.mean()) / z.std()
def mueve(a, dx, dy):
    y, x = np.mgrid[0:L, 0:L]; return a[(y + dy.astype(int)) % L, (x + dx.astype(int)) % L]
def manchas(c, s):                                                     # bosque: tres capas de manchas de borde irregular y ramas oscuras
    dx, dy = ruido(16, s) * 7, ruido(16, s + 1) * 7; o = np.zeros((L, L), int); o[mueve(ruido(5, s + 2), dx, dy) > 0.15] = 1; o[mueve(ruido(5.5, s + 3), dx, dy) > 0.62] = 2; o[mueve(np.abs(ruido(5, s + 4, (0.75, 1.3))), dx, dy) < 0.16] = 3; return o
def pixel(c, s, q=8):                                                  # digital: las mismas manchas, en cuadraditos y con escalones
    y, x = np.mgrid[0:L, 0:L]; y, x = y // q * q, x // q * q; f = lambda a: a[y, x]; o = np.zeros((L, L), int); g = ruido(38, s + 9) * 0.45; o[f(ruido(6, s, (0.7, 1.25)) + g) > 0.10] = 1; o[f(ruido(7, s + 1, (0.7, 1.25)) + g) > 0.70] = 2; o[f(ruido(8, s + 2, (0.7, 1.25)) + g) > 1.10] = 3; return o
def tigre(c, s):
    dx, dy = ruido(10, s) * 5, ruido(7, s + 1) * 9; a = mueve(ruido(9, s + 2, (3.6, 1.0)), dx, dy); b = mueve(ruido(9, s + 3, (3.2, 1.0)), dx, dy); o = np.zeros((L, L), int); o[a > 0.3] = 1; o[b > 0.7] = 2; o[mueve(ruido(10, s + 4, (4.2, 1.0)), dx, dy) > 0.85] = 3; return o
def multi(c, s):                                                       # multiterreno: base degradada, manchas grandes suaves y ramitas claras y oscuras
    dx, dy = ruido(18, s) * 5, ruido(18, s + 1) * 5; o = np.zeros((L, L), int); o[mueve(ruido(4, s + 2), dx, dy) > 0.2] = 1; o[mueve(ruido(4.5, s + 3), dx, dy) > 0.75] = 2; o[mueve(ruido(15, s + 4, (0.6, 1.7)), dx, dy) > 1.55] = 3; o[mueve(ruido(15, s + 5, (0.6, 1.7)), dx, dy) > 1.7] = 4; return o
def liso(c, s): return np.zeros((L, L), int)
# ---- para adentro de los edificios: líneas rectas, juntas y paños, como las paredes, los pisos y los muebles
def berlin(c, s):                                                      # la de la brigada de Berlín (1980): bloques rectos, pintada para confundirse con las fachadas
    g = np.random.default_rng(s); o = np.zeros((L, L), int); y, x = np.mgrid[0:L, 0:L]
    for k in range(150):
        w, h = g.integers(28, 92), g.integers(16, 58); w, h = (w, h) if g.random() < .6 else (h, w); x0, y0 = g.integers(0, L, 2); a = ((x - x0) % L < w) & ((y - y0) % L < h); b = ((x - x0 - g.integers(-20, w)) % L < w // 2) & ((y - y0 + g.integers(8, 26)) % L < h); o[a | b] = k % len(c)
    return o
def hormigon(c, s):                                                    # cemento manchado: paños de encofrado, humedad y poros
    dx, dy = ruido(22, s) * 6, ruido(22, s + 1) * 6; o = np.zeros((L, L), int); y, x = np.mgrid[0:L, 0:L]; o[mueve(ruido(4, s + 2, (1.0, .6)), dx, dy) > .35] = 1; o[mueve(ruido(6, s + 3, (1.5, .5)), dx, dy) > .95] = 2
    o[(np.abs(((y + 3 * ruido(9, s + 4)) % 171) - 85) < 1.6) | (np.abs((x % 256) - 128 + 2 * ruido(9, s + 5)) < 1.6)] = 3; o[ruido(60, s + 6) > 2.55] = 3; return o
def astilla(c, s):                                                     # astillas: polígonos de punta y rayitas de lluvia
    g = np.random.default_rng(s); y, x = np.mgrid[0:L, 0:L]; p = g.random((46, 2)) * L; t = g.random(46) * np.pi; d1 = np.full((L, L), 1e9); o = np.zeros((L, L), int)
    for k in range(46):
        u = (x - p[k, 0] + L / 2) % L - L / 2; v = (y - p[k, 1] + L / 2) % L - L / 2; a = np.abs(u * np.cos(t[k]) + v * np.sin(t[k])) * .62 + np.abs(-u * np.sin(t[k]) + v * np.cos(t[k])) * 1.25; q = a < d1; d1[q] = a[q]; o[q] = k % 3
    for k in range(150):
        x0, y0 = g.integers(0, L, 2); o[((x - x0) % L < 2) & ((y - y0) % L < g.integers(14, 34))] = 3
    return o
def azulejo(c, s):                                                     # azulejo de cocina, baño y clínica: cuadros de 5 cm con la junta y algunos distintos
    g = np.random.default_rng(s); q = 43; n = L // q + 1; e = L / 12; y, x = np.mgrid[0:L, 0:L]; i, j = (y // e).astype(int) % 12, (x // e).astype(int) % 12; m = g.choice([0, 0, 0, 0, 1, 1, 2], (12, 12)); o = m[i, j]; o[(y % e < 2.4) | (x % e < 2.4)] = 3; o[(ruido(5, s + 2) > .9) & (o < 3)] = 1; return o
def ladrillo(c, s):
    g = np.random.default_rng(s); h = L / 16; w = L / 6; y, x = np.mgrid[0:L, 0:L]; f = (y // h).astype(int) % 16; x2 = (x + (f % 2) * w / 2) % L; k = (x2 // w).astype(int) % 6; m = g.choice([0, 0, 1, 2], (16, 6)); o = m[f, k]; o[(y % h < 3) | (x2 % w < 3)] = 3; o[(ruido(5, s + 2) > 1.15)] = 3; return o
T = {  # id: (nombre, precio, dibujo, semilla, colores)
    "negro": ("NEGRO LISO", 0, liso, 1, ["#24272b"]), "coyote": ("COYOTE", 0, liso, 2, ["#7d674a"]), "oliva": ("OLIVA", 0, liso, 4, ["#4d5237"]),
    "bosque": ("BOSQUE", 600, manchas, 11, ["#6b6a45", "#3e4a2c", "#5a4530", "#1c1d18"]), "desierto": ("DESIERTO", 600, manchas, 21, ["#b39c74", "#8f7650", "#c9b896", "#5f4b35"]),
    "urbano": ("URBANO", 900, pixel, 31, ["#73787c", "#4b5157", "#9ba0a3", "#23272b"]), "digital": ("DIGITAL SELVA", 900, pixel, 41, ["#69704c", "#47553a", "#8a8a63", "#23281f"]),
    "multi": ("MULTITERRENO", 1400, multi, 51, ["#8d8262", "#66694a", "#75593f", "#c3b999", "#352c22"]), "tigre": ("RAYA DE TIGRE", 1800, tigre, 61, ["#5d6a45", "#3a4a34", "#7c6a47", "#12140f"]),
    "nightfall": ("NIGHTFALL", 3500, multi, 71, ["#262d3a", "#171c26", "#36445a", "#5f7fa0", "#0b0d12"]),
    # para edificios
    "gris": ("GRIS CEMENTO", 0, liso, 3, ["#63686b"]), "berlin": ("BERLÍN", 1200, berlin, 81, ["#7b7e7c", "#4c5052", "#5f5246", "#9d9a8f"]), "hormigon": ("HORMIGÓN", 1200, hormigon, 91, ["#80807b", "#696a67", "#94948d", "#474947"]),
    "astilla": ("ASTILLA URBANA", 1600, astilla, 101, ["#7f8587", "#565d63", "#9a9a92", "#2e3337"]), "azulejo": ("AZULEJO", 1600, azulejo, 111, ["#a3a9aa", "#87908f", "#6b777b", "#4f575b"]),
    "ladrillo": ("LADRILLO", 1600, ladrillo, 121, ["#74493b", "#5d3b32", "#83594a", "#8b8378"]), "sombra": ("SOMBRA", 2200, multi, 131, ["#1d2024", "#14161a", "#282c32", "#3a4047", "#0a0b0d"]),
    # de Operación Nexus: la tela ya viene dibujada (assets/equipo/camo_<id>.webp no se rehace)
    "arena_digital": ("ARENA DIGITAL", 1000, None, 0, ["#a58f66", "#c2ac81", "#8f7a56", "#d6c6a2"]), "artico": ("ÁRTICO", 1000, None, 0, ["#dfe3e6", "#848d94", "#b8c0c6", "#dee2e7"])}
# dónde ayuda a que tarden más en verte: a oscuras o en interiores con luz (bot_humano.gd)
DONDE = {"negro": "oscuro", "nightfall": "oscuro", "sombra": "oscuro", "gris": "edificio", "urbano": "edificio", "berlin": "edificio", "hormigon": "edificio", "astilla": "edificio", "azulejo": "edificio", "ladrillo": "edificio"}
AYUDA = {"negro": .10, "nightfall": .20, "sombra": .25, "gris": .06, "urbano": .14, "berlin": .20, "hormigon": .18, "astilla": .16, "azulejo": .16, "ladrillo": .16}
if __name__ == "__main__":
    dst = os.path.join(R, "assets", "equipo"); os.makedirs(dst, exist_ok=True); y, x = np.mgrid[0:L, 0:L]; paso = L / 100                       # ripstop: cuadrícula cada 6 mm
    rip = np.maximum(np.abs(((x / paso) % 1) - 0.5), np.abs(((y / paso) % 1) - 0.5)) > 0.40; hilo = 0.5 * np.sin(x * np.pi) + 0.0; gr = np.random.default_rng(3).normal(size=(L, L)) * 0.018 + rip * 0.055 + ruido(30, 5) * 0.012
    cat = {}
    for i, (n, pr, f, s, cs) in T.items():
        if f is not None: C = np.array([[int(c[k:k + 2], 16) / 255 for k in (1, 3, 5)] for c in cs]); o = f(C, s); im = C[np.minimum(o, len(C) - 1)] * (1 + gr[:, :, None]); Image.fromarray((np.clip(im, 0, 1) * 255).astype("u1")).save(os.path.join(dst, "camo_%s.webp" % i), "WEBP", quality=92, method=6)
        cat[i] = {"nombre": n, "precio": pr, "colores": cs}
        if i in DONDE: cat[i].update(donde=DONDE[i], ayuda=AYUDA[i])
    json.dump({"_doc": "Generado por tools/equipo/camuflajes.py. Telas del traje, el chaleco, el casco, la mochila y el cinturón; precio en créditos (0 = viene con el juego); donde + ayuda = cuánto más tardan en verte ahí.", "orden": list(cat), "telas": cat}, open(os.path.join(R, "data", "camuflajes.json"), "w"), ensure_ascii=False, indent=1); print(len(cat), "telas")
