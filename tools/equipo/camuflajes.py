"""TELAS DE CAMUFLAJE para mochilas y cascos (misma idea que Black Veil: manchas de ruido sobre un color de base), con trama ripstop. Cada tela es un dibujo que se repite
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
T = {  # id: (nombre, precio, dibujo, semilla, colores)
    "negro": ("NEGRO LISO", 0, liso, 1, ["#24272b"]), "coyote": ("COYOTE", 0, liso, 2, ["#7d674a"]),
    "bosque": ("BOSQUE", 600, manchas, 11, ["#6b6a45", "#3e4a2c", "#5a4530", "#1c1d18"]), "desierto": ("DESIERTO", 600, manchas, 21, ["#b39c74", "#8f7650", "#c9b896", "#5f4b35"]),
    "urbano": ("URBANO", 900, pixel, 31, ["#73787c", "#4b5157", "#9ba0a3", "#23272b"]), "digital": ("DIGITAL SELVA", 900, pixel, 41, ["#69704c", "#47553a", "#8a8a63", "#23281f"]),
    "multi": ("MULTITERRENO", 1400, multi, 51, ["#8d8262", "#66694a", "#75593f", "#c3b999", "#352c22"]), "tigre": ("RAYA DE TIGRE", 1800, tigre, 61, ["#5d6a45", "#3a4a34", "#7c6a47", "#12140f"]),
    "nightfall": ("NIGHTFALL", 3500, multi, 71, ["#262d3a", "#171c26", "#36445a", "#5f7fa0", "#0b0d12"])}
if __name__ == "__main__":
    dst = os.path.join(R, "assets", "equipo"); os.makedirs(dst, exist_ok=True); y, x = np.mgrid[0:L, 0:L]; paso = L / 100                       # ripstop: cuadrícula cada 6 mm
    rip = np.maximum(np.abs(((x / paso) % 1) - 0.5), np.abs(((y / paso) % 1) - 0.5)) > 0.40; hilo = 0.5 * np.sin(x * np.pi) + 0.0; gr = np.random.default_rng(3).normal(size=(L, L)) * 0.018 + rip * 0.055 + ruido(30, 5) * 0.012
    cat = {}
    for i, (n, pr, f, s, cs) in T.items():
        C = np.array([[int(c[k:k + 2], 16) / 255 for k in (1, 3, 5)] for c in cs]); o = f(C, s); im = C[np.minimum(o, len(C) - 1)] * (1 + gr[:, :, None]); Image.fromarray((np.clip(im, 0, 1) * 255).astype("u1")).save(os.path.join(dst, "camo_%s.webp" % i), "WEBP", quality=92, method=6)
        cat[i] = {"nombre": n, "precio": pr, "colores": cs}
    json.dump({"_doc": "Generado por tools/equipo/camuflajes.py. Tela de la mochila y del casco; precio en créditos (0 = viene con el juego).", "orden": list(cat), "telas": cat}, open(os.path.join(R, "data", "camuflajes.json"), "w"), ensure_ascii=False, indent=1); print(len(cat), "telas")
