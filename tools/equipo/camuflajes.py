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
def astilla(c, s):                                                     # astillas: polígonos de punta y rayitas de lluvia
    g = np.random.default_rng(s); y, x = np.mgrid[0:L, 0:L]; p = g.random((46, 2)) * L; t = g.random(46) * np.pi; d1 = np.full((L, L), 1e9); o = np.zeros((L, L), int)
    for k in range(46):
        u = (x - p[k, 0] + L / 2) % L - L / 2; v = (y - p[k, 1] + L / 2) % L - L / 2; a = np.abs(u * np.cos(t[k]) + v * np.sin(t[k])) * .62 + np.abs(-u * np.sin(t[k]) + v * np.cos(t[k])) * 1.25; q = a < d1; d1[q] = a[q]; o[q] = k % 3
    for k in range(150):
        x0, y0 = g.integers(0, L, 2); o[((x - x0) % L < 2) & ((y - y0) % L < g.integers(14, 34))] = 3
    return o
# ---- los de la 0.99.12 (dueño: «mezclá colores y tonos, nada de ladrillos»): devuelven la imagen ya pintada, no un índice
def _col(c): return c
def vertice(c, s):                                                     # facetas: red de triángulos torcidos; el tono va por manchas grandes y cada cara toma un poco más o menos de luz
    from PIL import ImageDraw
    g = np.random.default_rng(s); n, m = 7, 11; K = 3; h = Image.new("RGB", (L * K, L * K)); d = ImageDraw.Draw(h); p = np.stack(np.meshgrid(np.arange(n) * 1.0, np.arange(m) * 1.0), -1) + g.uniform(-.34, .34, (m, n, 2)); r = ruido(4.6, s + 2)
    def P(i, j): q = p[i % m, j % n]; return ((q[0] + (j // n) * n + .5 * (i % 2)) * L * K / n, (q[1] + (i // m) * m) * L * K / m)
    m = m - 1; p = p[:m]; luz = g.uniform(-.05, .05, (m, n, 2)); az = g.normal(size=(m, n, 2)) * .38
    for i in range(-2, m + 2):
        for j in range(-2, n + 2):
            t = ([(i, j), (i, j + 1), (i + 1, j)], [(i, j + 1), (i + 1, j + 1), (i + 1, j)]) if i % 2 == 0 else ([(i, j), (i + 1, j + 1), (i + 1, j)], [(i, j), (i, j + 1), (i + 1, j + 1)])
            for k in (0, 1): v = r[int((i % m + .4) * L / m) % L, int((j % n + .5) * L / n) % L] + az[i % m, j % n, k]; q = c[int(np.digitize(v, [-.9, -.2, .45, 1.1]))] + luz[i % m, j % n, k]; d.polygon([P(*z) for z in t[k]], fill=tuple(int(np.clip(z, 0, 1) * 255) for z in q))
    return np.asarray(h.resize((L, L), Image.LANCZOS)) / 255.0
def asfalto(c, s):                                                     # digital ancho: tres tamaños de cuadradito, tonos fríos y unos pocos acentos cálidos
    C = _col(c); o = np.zeros((L, L), int); y, x = np.mgrid[0:L, 0:L]
    for k, (q, f, t, h) in enumerate([(16, 4.5, .15, 1), (16, 6, .55, 2), (8, 7, .85, 3), (8, 11, 1.55, 4), (4, 15, 2.0, 5)]): a = ruido(f, s + k, (.55, 1.0)); a = a[y // q * q + q // 2 - 1, x // q * q + q // 2 - 1] + .55 * ruido(30, s + 20 + k)[y // q * q, x // q * q]; o[a > t] = h
    return C[o]
def niebla(c, s):                                                      # tonos claros que se funden unos con otros, con ramitas oscuras y claras finitas
    C = _col(c); dx, dy = ruido(14, s) * 9, ruido(14, s + 1) * 9; o = np.tile(C[0], (L, L, 1))
    for k in (1, 2, 3): a = np.clip((mueve(ruido(3.4 + k * .5, s + 2 * k), dx, dy) - .25) * 2.6, 0, 1); o = o * (1 - a[..., None]) + C[k] * a[..., None]
    for k, t in ((4, 1.45), (5, 1.75)): o[(mueve(ruido(11, s + 30 + k, (2.6, .8)), dx * .7, dy * .7) > t)] = C[k]
    return o
def penumbra(c, s):                                                    # pasillo sin luz: pinceladas verticales rotas que se apagan hacia abajo, casi negras
    C = _col(c); dx, dy = ruido(20, s) * 3, ruido(6, s + 1) * 14; o = np.tile(C[0], (L, L, 1)); g = ruido(60, s + 9) * .28
    for k in range(1, 5): a = mueve(ruido(7 + k, s + 3 * k, (.75, 2.7)), dx, dy) + g; o[a > .35 + .33 * k] = C[k]
    return o
def escama(c, s):                                                      # escamas: rombos con degradé, agrupados por manchas grandes
    C = _col(c); g = np.random.default_rng(s); y, x = np.mgrid[0:L, 0:L].astype(float); nx, ny = 16, 18; hx, hy = L / nx, L / ny; b = None
    for f in (0, 1):
        i = np.floor(y / (2 * hy) + (.5 if f else 0) ); cy = i * 2 * hy - (hy if f else 0) + (hy if not f else hy); j = np.floor((x - (hx / 2 if f else 0)) / hx); cx = j * hx + hx / 2 + (hx / 2 if f else 0); u, v = np.abs(x - cx), np.abs(y - cy); d = np.maximum(u / (hx / 2), (u * .5 / (hx / 2) + v * .75 / (hy * .75 * 1.333))); e = (cx % L, cy % L, d, (y - cy) / hy)
        b = e if b is None else tuple(np.where(e[2] < b[2], p, q) for p, q in zip(e, b))
    cx, cy, d, v = b; m = ruido(4.2, s + 2) + .35 * ruido(9, s + 3); r = g.normal(size=(64, 64)) * .28; iy, ix = np.minimum(cy.astype(int), L - 1), np.minimum(cx.astype(int), L - 1); t = m[iy, ix] + r[iy // 8 % 64, ix // 8 % 64]
    o = C[np.digitize(t, [-.6, .15, .85])] * (1 - .16 * v)[..., None]; return np.where((d > .90)[..., None], C[-1], o)
def nogal(c, s):                                                       # madera, alfombra y cuero: pinceladas acostadas cálidas cortadas por grises
    C = _col(c); dx, dy = ruido(6, s) * 12, ruido(18, s + 1) * 4; o = np.tile(C[0], (L, L, 1)); g = ruido(50, s + 9) * .2
    for k in range(1, 6): a = mueve(ruido(6 + k, s + 3 * k, (2.5, .72)), dx, dy) + g; o[a > .30 + .27 * k] = C[k]
    return o
T = {  # id: (nombre, precio, dibujo, semilla, colores)
    "negro": ("NEGRO LISO", 0, liso, 1, ["#24272b"]), "coyote": ("COYOTE", 0, liso, 2, ["#7d674a"]), "oliva": ("OLIVA", 0, liso, 4, ["#4d5237"]),
    "bosque": ("BOSQUE", 600, manchas, 11, ["#6b6a45", "#3e4a2c", "#5a4530", "#1c1d18"]), "desierto": ("DESIERTO", 600, manchas, 21, ["#b39c74", "#8f7650", "#c9b896", "#5f4b35"]),
    "urbano": ("URBANO", 900, pixel, 31, ["#73787c", "#4b5157", "#9ba0a3", "#23272b"]), "digital": ("DIGITAL SELVA", 900, pixel, 41, ["#69704c", "#47553a", "#8a8a63", "#23281f"]),
    "multi": ("MULTITERRENO", 1400, multi, 51, ["#8d8262", "#66694a", "#75593f", "#c3b999", "#352c22"]), "tigre": ("RAYA DE TIGRE", 1800, tigre, 61, ["#5d6a45", "#3a4a34", "#7c6a47", "#12140f"]),
    "nightfall": ("NIGHTFALL", 3500, multi, 71, ["#262d3a", "#171c26", "#36445a", "#5f7fa0", "#0b0d12"]),
    # para edificios
    "gris": ("GRIS CEMENTO", 0, liso, 3, ["#63686b"]), "berlin": ("BERLÍN", 1200, berlin, 81, ["#7b7e7c", "#4c5052", "#5f5246", "#9d9a8f"]),
    "astilla": ("ASTILLA URBANA", 1600, astilla, 101, ["#7f8587", "#565d63", "#9a9a92", "#2e3337"]),
    "sombra": ("SOMBRA", 2200, multi, 131, ["#1d2024", "#14161a", "#282c32", "#3a4047", "#0a0b0d"]),
    "vertice": ("VÉRTICE", 1600, vertice, 141, ["#33393f", "#555d64", "#767e83", "#979d9f", "#b9bcba"]), "asfalto": ("ASFALTO DIGITAL", 1200, asfalto, 151, ["#5b6065", "#74797d", "#43484d", "#8f9294", "#2b2f33", "#a08457"]),
    "niebla": ("NIEBLA", 1400, niebla, 161, ["#9c9d99", "#b7b5ac", "#7e8486", "#c9c6bb", "#474b4f", "#dcd9cf"]), "penumbra": ("PENUMBRA", 2400, penumbra, 171, ["#1c222b", "#262f3a", "#12161c", "#344250", "#080a0d"]),
    "escama": ("ESCAMA", 2800, escama, 181, ["#3a444c", "#53616a", "#6f7f88", "#8d9aa0", "#22282d"]), "nogal": ("NOGAL", 1400, nogal, 191, ["#6d5b4a", "#4e4238", "#8a7660", "#38322d", "#77787a", "#a2947e"]),
    # de Operación Nexus: la tela ya viene dibujada (assets/equipo/camo_<id>.webp no se rehace)
    "arena_digital": ("ARENA DIGITAL", 1000, None, 0, ["#a58f66", "#c2ac81", "#8f7a56", "#d6c6a2"]), "artico": ("ÁRTICO", 1000, None, 0, ["#dfe3e6", "#848d94", "#b8c0c6", "#dee2e7"])}
# dónde ayuda a que tarden más en verte: a oscuras o en interiores con luz (bot_humano.gd)
DONDE = {"negro": "oscuro", "nightfall": "oscuro", "sombra": "oscuro", "gris": "edificio", "urbano": "edificio", "berlin": "edificio", "astilla": "edificio", "vertice": "edificio", "asfalto": "edificio", "niebla": "edificio", "escama": "edificio", "nogal": "edificio", "penumbra": "oscuro"}
AYUDA = {"negro": .10, "nightfall": .20, "sombra": .25, "gris": .06, "urbano": .14, "berlin": .20, "astilla": .16, "vertice": .20, "asfalto": .18, "niebla": .18, "escama": .22, "nogal": .16, "penumbra": .26}
if __name__ == "__main__":
    dst = os.path.join(R, "assets", "equipo"); os.makedirs(dst, exist_ok=True); y, x = np.mgrid[0:L, 0:L]; paso = L / 100                       # ripstop: cuadrícula cada 6 mm
    rip = np.maximum(np.abs(((x / paso) % 1) - 0.5), np.abs(((y / paso) % 1) - 0.5)) > 0.40; hilo = 0.5 * np.sin(x * np.pi) + 0.0; gr = np.random.default_rng(3).normal(size=(L, L)) * 0.018 + rip * 0.055 + ruido(30, 5) * 0.012
    cat = {}
    for i, (n, pr, f, s, cs) in T.items():
        if f is not None: C = np.array([[int(c[k:k + 2], 16) / 255 for k in (1, 3, 5)] for c in cs]); o = f(C, s); im = (o if o.ndim == 3 else C[np.minimum(o, len(C) - 1)]) * (1 + gr[:, :, None]); Image.fromarray((np.clip(im, 0, 1) * 255).astype("u1")).save(os.path.join(dst, "camo_%s.webp" % i), "WEBP", quality=92, method=6)
        cat[i] = {"nombre": n, "precio": pr, "colores": cs}
        if i in DONDE: cat[i].update(donde=DONDE[i], ayuda=AYUDA[i])
    json.dump({"_doc": "Generado por tools/equipo/camuflajes.py. Telas del traje, el chaleco, el casco, la mochila y el cinturón; precio en créditos (0 = viene con el juego); donde + ayuda = cuánto más tardan en verte ahí.", "orden": list(cat), "telas": cat}, open(os.path.join(R, "data", "camuflajes.json"), "w"), ensure_ascii=False, indent=1); print(len(cat), "telas")
