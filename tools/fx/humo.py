#!/usr/bin/env python3
"""HUMO DE LOS IMPACTOS (dueño 25/12/2026: «en vez de fuego, un humo fino como en Black Veil»): simula en 3D la bocanada que sale de la pared cuando pega una bala (chorro + polvo que se abre
a ras, frenado por el aire y con remolinos) y la guarda como una sola lámina gris de 8×8 cuadros de 128 px: 16 momentos vistos de FRENTE (dos distintas), a 45° y de COSTADO.
La lee systems/render/humo.gdshader: un solo cuadrado por impacto. En las vistas de costado y a 45° la pared queda abajo y el chorro sale hacia arriba.
Con `sangre` hace la otra lámina, misma disposición: NIEBLA de un balazo en un cuerpo («como fumigación… lo mismo que humo pero rojo, que la bala pulveriza y levanta el polvo de sangre»):
un cono de gotitas finísimas que sale rápido, lo frena el aire y queda flotando, con motas más gruesas que llegan más lejos.
Con `nube` hace la de la granada de humo: cuatro copos en una lámina de 2×2 (rojo = cuánto tapa, verde = cuánta luz le llega de arriba). La lee systems/render/nube.gdshader.
Uso: python3 tools/fx/humo.py [humo|sangre|nube] [salida.png]      (necesita numpy, scipy y Pillow; ~1 min cada una)"""
import os, sys
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
C, T, N = 128, 16, 260000                       # lado del cuadro, momentos, partículas
def remolinos(rng, n=48):
    """Campo sin divergencia (rotor de un ruido suave de dos tamaños): gira el humo sin inflarlo."""
    p = [sum(a * gaussian_filter(rng.standard_normal((n, n, n)), s, mode="wrap") * s ** 1.5 for s, a in ((3.0, 0.75), (1.35, 0.80), (0.8, 0.50))) for _ in range(3)]
    g = lambda f, e: (np.roll(f, -1, e) - np.roll(f, 1, e)) * 0.5
    v = np.stack([g(p[2], 1) - g(p[1], 2), g(p[0], 2) - g(p[2], 0), g(p[1], 0) - g(p[0], 1)])
    return v / np.sqrt((v ** 2).sum(0).mean())
def simular(semilla, sangre=False):
    rng = np.random.default_rng(semilla); V = remolinos(rng); n = V.shape[1]
    a = rng.uniform(0, 2 * np.pi, N); chorro = rng.random(N) < 0.62
    ab = np.where(chorro, np.abs(rng.normal(0, 0.30, N)), rng.normal(1.25, 0.16, N))        # abertura desde la normal: chorro angosto y corona a ras
    lob = 1 + 0.45 * np.sin(a * 3 + rng.uniform(0, 6)) * np.sin(a * 5 + rng.uniform(0, 6))   # la corona no es redonda: sale a lenguas
    vel = np.where(chorro, rng.gamma(3.2, 0.62, N), rng.gamma(3.0, 0.30, N) * lob)
    freno, sube = 6.5, 0.035
    if sangre:
        gorda = rng.random(N) < 0.012                                                       # motas: pesan más, el aire las frena menos
        ab = np.abs(rng.normal(0, 0.54, N)) * (1 + 0.35 * np.sin(a * 2 + rng.uniform(0, 6)) * np.sin(a * 5 + rng.uniform(0, 6)))
        ab = np.where(gorda, ab * 0.55, ab); vel = np.where(gorda, rng.gamma(4.0, 0.50, N), rng.gamma(2.2, 1.05, N) * np.exp(-ab * 0.7)); freno, sube = np.where(gorda, 5.2, 7.5), np.where(gorda, -0.16, -0.02)
    d = np.stack([np.sin(ab) * np.cos(a), np.cos(ab), np.sin(ab) * np.sin(a)]); v = d * vel; v[1] = np.maximum(v[1], 0.02)
    p = d * 0.012 + rng.normal(0, 0.007, (3, N)); p[1] = np.abs(p[1]); q = []; t = 0.0
    momentos = np.linspace(0, 1, T + 1)[1:] ** 1.35                                          # más cuadros al principio, que es cuando se abre
    for m in momentos:
        while t < m - 1e-6:
            h = min(0.012, m - t); f = np.exp(-freno * h)
            c = np.stack([map_coordinates(V[k], (p * 34.0 + n / 2) % n, order=1, mode="wrap") for k in range(3)])
            v = v * f; p = p + v * h + c * h * (0.12 + 0.26 * min(t * 3, 1)) + np.stack([np.zeros(N), np.broadcast_to(sube, N) * (1 if not sangre else t), np.zeros(N)]) * h
            if not sangre: p[1] = np.where(p[1] < 0, -p[1] * 0.3, p[1])
            t += h
        q.append(p.copy())
    return (q, gorda) if sangre else q
def cuadro(p, ang, k, gorda=None):
    """Densidad vista desde un ángulo (0 = de frente, 90 = de costado)."""
    s, c = np.sin(np.radians(ang)), np.cos(np.radians(ang)); x = p[0]; y = p[1] * s + p[2] * c
    if ang < 10: X, Y = x, y
    else: X, Y = x, y - (0.40 if ang > 60 else 0.24)
    E = 0.50; G = 256; H, _, _ = np.histogram2d(-Y, X, bins=G, range=[[-E, E], [-E, E]])
    u = (k + 1) / T; H = 0.66 * gaussian_filter(H, 1.0 + 1.6 * u) + 0.34 * gaussian_filter(H, 4.0 + 6 * u)
    A = 1 - np.exp(-H * (G / 256) ** 2 * (0.030 + 0.030 * u))
    if gorda is not None:                                                                    # niebla pareja con grano: cada mota se ve un instante
        F, _, _ = np.histogram2d(-Y[~gorda], X[~gorda], bins=G, range=[[-E, E], [-E, E]]); M, _, _ = np.histogram2d(-Y[gorda], X[gorda], bins=G, range=[[-E, E], [-E, E]])
        H = 0.42 * gaussian_filter(F, 1.2 + 1.2 * u) + 0.58 * gaussian_filter(F, 4.5 + 7 * u); grano = gaussian_filter(M, 0.95)
        A = 1 - np.exp(-H * (0.017 + 0.030 * u) - grano * 1.1 * (1 - 0.7 * u))
    g = np.linspace(-1, 1, G); r = np.maximum(np.abs(g[None]), np.abs(g[:, None])); A *= np.clip((1 - r) / 0.12, 0, 1)      # los bordes del cuadro, siempre limpios
    return np.asarray(Image.fromarray((A * 255).astype("u1")).resize((C, C), Image.LANCZOS))
def copo(semilla, n=96):
    """Un copo de humo espeso: ruido de varios tamaños que le come el borde a una bola; la luz entra de arriba y el propio humo la va tapando."""
    rng = np.random.default_rng(semilla); z = np.zeros((n, n, n))
    for s, a in ((14, 1.0), (7, 0.62), (3.5, 0.40), (1.7, 0.22)):
        f = gaussian_filter(rng.standard_normal((n, n, n)), s, mode="wrap"); z += a * f / f.std()
    z /= 1.27; g = np.linspace(-1, 1, n); y, x, w = np.meshgrid(g, g, g, indexing="ij"); r = np.sqrt(x ** 2 + y ** 2 + w ** 2)
    d = np.clip((0.70 + 0.17 * z - r) / 0.16, 0, 1) * (0.75 + 0.25 * np.clip(z, -1, 1)); paso = 2.0 / n
    arriba = np.exp(-2.6 * np.cumsum(d, 0) * paso); luz = 0.30 + 0.70 * arriba                 # y = 0 es arriba
    T = np.exp(-5.5 * np.cumsum(d, 2) * paso); peso = d * T; tot = peso.sum(2)
    a = 1 - T[:, :, -1]; l = (peso * luz).sum(2) / np.maximum(tot, 1e-6); l = np.where(tot > 1e-3, l, l[tot > 1e-3].mean())
    l = gaussian_filter(l, 0.8); a = gaussian_filter(a, 0.7) * np.clip((1 - np.maximum(np.abs(g)[None], np.abs(g)[:, None])) / 0.06, 0, 1)
    q = np.dstack([a, l, np.zeros_like(a)]); return np.asarray(Image.fromarray((np.clip(q, 0, 1) * 255).astype("u1")).resize((C, C), Image.LANCZOS))
def main():
    if "nube" in sys.argv:
        L = np.zeros((C * 2, C * 2, 3), "u1")
        for i in range(4): y, x = i // 2 * C, i % 2 * C; L[y:y + C, x:x + C] = copo(5 + i * 7)
        d = [x for x in sys.argv[1:] if x != "nube"]; d = d[0] if d else os.path.join(R, "assets", "piezas", "nube.png"); Image.fromarray(L).save(d, optimize=True); return print(d, os.path.getsize(d) // 1024, "KB")
    ar = sys.argv[1:]; roja = "sangre" in ar; ar = [x for x in ar if x not in ("humo", "sangre")]; g = [None, None]
    L = np.zeros((C * 8, C * 8), "u1"); A, B = simular(3, roja), simular(11, roja)
    if roja: (A, g[0]), (B, g[1]) = A, B
    for f, (s, ang, i) in enumerate(((A, 0, 0), (B, 0, 1), (A, 45, 0), (B, 90, 1))):
        for k in range(T): y, x = (f * 2 + k // 8) * C, k % 8 * C; L[y:y + C, x:x + C] = cuadro(s[k], ang, k, g[i])
    d = ar[0] if ar else os.path.join(R, "assets", "piezas", "niebla.png" if roja else "humo.png")
    Image.fromarray(L).save(d, optimize=True); print(d, os.path.getsize(d) // 1024, "KB")
if __name__ == "__main__": main()
