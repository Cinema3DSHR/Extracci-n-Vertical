"""Caras del horneado que quedaron DENTRO de una pieza maciza (dos paredes pegadas, un dintel sobre otro): nadie las puede ver, salieron negras y
asoman como una línea de puntitos por la unión de las piezas (0.99.1). Se busca en una rejilla fina sobre toda la cara, no en unos pocos puntos."""
import math
import numpy as np
M = 0.0025
DELANTE = 0.0055             # más que M y los 2 mm que coplanares.py hunde una cara: si no, una pared hundida parecía escondida adentro de sí misma y se borraba (0.99.10)

def _dentro(P, B):
    """Qué puntos caen adentro de alguna caja, con M de más: el horneado estira cada pieza 1 mm por lado (el punto se mira DELANTE de la cara)."""
    r = np.zeros(len(P), bool)
    if not len(P): return r
    lo, hi = P.min(0), P.max(0)
    for cx, y0, cz, w, h, d, cs, sn, rad in B:
        if cx + rad < lo[0] or cx - rad > hi[0] or cz + rad < lo[2] or cz - rad > hi[2] or y0 > hi[1] or y0 + h < lo[1]: continue
        k = np.nonzero(~r & (np.abs(P[:, 0] - cx) < rad + M) & (np.abs(P[:, 2] - cz) < rad + M) & (P[:, 1] > y0 - M) & (P[:, 1] < y0 + h + M))[0]
        if not len(k): continue
        x, z = P[k, 0] - cx, P[k, 2] - cz; u, v = x * cs + z * sn, z * cs - x * sn
        r[k[(np.abs(u) < w / 2 + M) & (np.abs(v) < d / 2 + M)]] = True
    return r

def buscar(V, partes):
    """V = (n, 3, 3) triángulos en metros del juego. Devuelve la máscara de los enterrados."""
    B = []
    for p in partes:
        if p["s"] != "box" or p.get("invis") or p.get("r3") or "vidrio" in p["m"] or min(p["t"]) < 0.02: continue
        w, h, d = p["t"]; a = math.radians(p.get("rot", 0)); B.append((p["c"][0], p["y0"], p["c"][1], w, h, d, math.cos(a), math.sin(a), math.hypot(w, d) / 2))
    n = np.cross(V[:, 1] - V[:, 0], V[:, 2] - V[:, 0]); n /= np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]; c = V.mean(1); vivo = np.arange(len(V))
    for q in (c, *(c * 0.08 + V[:, k] * 0.92 for k in range(3))):                    # primero lo barato: centro y puntas
        vivo = vivo[_dentro(q[vivo] + n[vivo] * DELANTE, B)] if len(vivo) else vivo
    fuera = np.zeros(len(V), bool)
    for i in vivo:                                                                     # y después toda la cara, cada 3 cm
        l = max(np.linalg.norm(V[i][k] - V[i][k - 1]) for k in range(3)); m = int(min(max(math.ceil(l / 0.03), 4), 90)); a, b = np.meshgrid(np.arange(m + 1), np.arange(m + 1)); k = a + b <= m; a, b = a[k] / m, b[k] / m
        P = V[i][0] * (1 - a - b)[:, None] + V[i][1] * a[:, None] + V[i][2] * b[:, None]; P = c[i] + (P - c[i]) * 0.985 + n[i] * DELANTE; fuera[i] = bool(_dentro(P, B).all())
    return fuera
