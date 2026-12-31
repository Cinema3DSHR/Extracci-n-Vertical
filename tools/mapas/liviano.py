#!/usr/bin/env python3
"""liviano.py <módulo…> [--contar] [--fuente <carpeta con nf_*.tar>] [--ppm 47] — MERIDIANO LIVIANO: el mismo módulo (mismo plano, choques, caminos y botín) hecho de caras planas.
  · la forma: cada mueble es una caja o un prisma de pocos lados; lo que sobresale menos de 4 cm de una cara (cajones, manijas, cuadros, teclas, papeles, zócalos, llaves de luz) no
    tiene triángulos: queda en la foto. Las filas de cosas (libros, botellas) son una sola caja. Paredes, pisos y techos del mismo plano se juntan en una sola cara.
  · la foto: cada cara se fotografía de frente contra lo horneado en Blender (luz de Cycles): un rayo por píxel desde 6 cm afuera hacia adentro; se copia el color de lo primero que mira al rayo.
  · lo que no se ve desde ningún lugar donde se camina no se hace.
Sale en assets/mapas/nightfall/<módulo>/h/ (lo lee systems/torre/modulo.gd). El horneado completo del que se parte ya no está en el juego: va en out/completo/<módulo>/h/ y se saca
    del historial con   mkdir -p out/completo && git archive 007ad06 assets/mapas/nightfall | tar -x --strip-components=3 -C out/completo
Necesita: pip install embreex shapely mapbox_earcut fast_simplification."""
import glob, gzip, json, math, os, struct, sys, tarfile, io, time
import numpy as np
from PIL import Image
from scipy.spatial import cKDTree
from scipy.ndimage import binary_dilation, binary_erosion, distance_transform_edt, maximum_filter1d
import shapely, shapely.geometry as sg
from shapely.ops import unary_union
import mapbox_earcut as earcut
from embreex import rtcore_scene as rtcs
from embreex.mesh_construction import TriangleMesh
AQUI = os.path.dirname(os.path.abspath(__file__)); JUEGO = os.path.abspath(os.path.join(AQUI, "..", "..")); BASE = os.path.join(JUEGO, "assets/mapas"); COMPLETO = os.environ.get("COMPLETO", os.path.join(JUEGO, "out/completo")); sys.path.insert(0, AQUI)
import alcance
CASCO = {"pared", "dintel", "losa", "techo_losa", "piso"}
SALE = 0.06                                                              # el rayo arranca a 6 cm de la cara
OSCURO = 7.0                                                             # más oscuro que esto = tapado en el horno: se pinta con lo de al lado
SOMBRAS = False                                                          # True: las sombras del mapa son de verdad y no se tocan (el tren, con pasarelas que dan sombra a la pared)
OTRA = None                                                              # (sale, alcance): segundo intento, desde más lejos y más hondo, para lo que el primer rayo no encontró
HONDO = 0.40                                                             # y busca hasta 40 cm para adentro (el hueco de un estante)

# ------------------------------------------------------------------ marcos y formas (coordenadas de Godot)
def giro(p):
    """Columnas: ancho, alto, fondo de la pieza en el mundo (lo mismo que rot3 de hornear.py, pasado a Godot)."""
    r = math.radians(-p.get("rot", 0)); c, s = math.cos(r), math.sin(r); M = np.array([[c, -s, 0], [s, c, 0], [0, 0, 1.0]])
    if p.get("r3"):
        a, b = (math.radians(q) for q in p["r3"][:2]); M = M @ np.array([[1, 0, 0], [0, math.cos(a), -math.sin(a)], [0, math.sin(a), math.cos(a)]]) @ np.array([[math.cos(b), 0, math.sin(b)], [0, 1, 0], [-math.sin(b), 0, math.cos(b)]])
    G = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0.0]]); return G @ M @ G.T
DIB = ("dib", "cartel")                                                  # lo que se lee: carteles, pantallas, láminas
def se_lee(o): t = np.sort(o.h * 2); return o.s in DIB and t[1] * t[2] > 0.02
class Pz:                                                                # una pieza: caja orientada (centro, ejes, medios) y cómo se dibuja
    __slots__ = ("c", "E", "h", "s", "tag", "g", "m", "p", "perfil", "viva", "fino")
    def __init__(o, c, E, h, s, p): o.c, o.E, o.h, o.s, o.p = np.asarray(c, float), np.asarray(E, float), np.asarray(h, float), s, p; o.tag = p.get("tag", ""); o.g = p.get("g"); o.m = p.get("m", ""); o.perfil = None; o.viva = True; o.fino = set()
    def puntos(o): return o.c + (np.array([(i, j, k) for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)]) * o.h) @ o.E.T
def pieza(p):
    s = p["s"]
    if s in ("box", "cyl", "sph", "dib", "cartel"):
        t = np.maximum(np.array(p["t"], float), 0.003); E = giro(p); c = np.array([p["c"][0], p["y0"] + t[1] / 2, p["c"][1]])
        if s == "dib":                                                   # la cara de adelante mira al fondo + (sur)
            if p.get("cara", "f") == "f": c = c + E[:, 2] * t[2] / 2; t[2] = 0.0
            else: c = c + E[:, 1] * t[1] / 2; t[1] = 0.0
        return Pz(c, E, t / 2, s, p)
    if s == "pintado": return None
    if s == "seg":
        a, b = np.array(p["a"], float), np.array(p["b"], float); u = b - a; L = np.linalg.norm(u)
        if L < 1e-4: return None
        u /= L; r = np.array([0, 1.0, 0]) if abs(u[1]) < 0.95 else np.array([1.0, 0, 0]); q = np.cross(u, r); q /= np.linalg.norm(q); w = np.cross(q, u); return Pz((a + b) / 2, np.stack([q, u, w], 1), [p["d"] / 2, L / 2, p["d"] / 2], "seg", p)
    if s == "torno":
        g = math.radians(-p.get("giro", 0)); Rg = np.array([[math.cos(g), 0, math.sin(g)], [0, 1, 0], [-math.sin(g), 0, math.cos(g)]])
        u = np.array(p["dir"], float) if p.get("dir") else {"y": np.array([0, 1.0, 0]), "x": np.array([1.0, 0, 0]), "z": np.array([0, 0, 1.0])}[p.get("eje", "y")]
        u = Rg @ (u / np.linalg.norm(u)); r = np.array([0, 1.0, 0]) if abs(u[1]) < 0.9 else np.array([1.0, 0, 0]); q = np.cross(u, r); q /= np.linalg.norm(q); w = np.cross(q, u); pf = np.array(p["perfil"], float); h0, h1 = pf[:, 1].min(), pf[:, 1].max()
        c = np.array([p["c"][0], p["y0"], p["c"][1]]) + u * (h0 + h1) / 2; o = Pz(c, np.stack([q, u, w], 1), [pf[:, 0].max(), max((h1 - h0) / 2, 0.0015), pf[:, 0].max()], "torno", p); o.perfil = pf - [0, (h0 + h1) / 2]; return o
    if s in ("malla", "prisma"):
        V = np.array(p["v"], float) if s == "malla" else np.array([[x, p["y0"] + h, z] for h in (0, p["h"]) for x, z in p["pts"]]); return Pz((V.min(0) + V.max(0)) / 2, np.eye(3), np.maximum((V.max(0) - V.min(0)) / 2, 0.0015), s, p)
    return None

CARAS = [(2, 1), (2, -1), (0, 1), (0, -1), (1, 1), (1, -1)]
def caras_caja(o, quita=()):
    r = []
    for e, s in CARAS:
        if (e, s) in quita: continue
        a, b = [(1, 2), (2, 0), (0, 1)][e]; n = o.E[:, e] * s; c = o.c + n * o.h[e]; u, v = o.E[:, a] * o.h[a], o.E[:, b] * o.h[b]; q = [c - u - v, c + u - v, c + u + v, c - u + v]; r.append(np.array(q if s > 0 else q[::-1]))
    return r
def anillo(o, r, h, n, fase): t = fase + np.arange(n) * 2 * math.pi / n; return o.c + o.E[:, 1] * h + np.outer(np.cos(t) * r[0], o.E[:, 0]) + np.outer(np.sin(t) * r[1], o.E[:, 2])
def tubo_caras(o, aros, n, tapas=(True, True)):
    """aros: [(rx, rz, h)] de abajo a arriba."""
    fase = math.pi / n; k = 1 / math.cos(math.pi / n) if n <= 4 else (1 + (1 / math.cos(math.pi / n) - 1) * 0.5); k = 1.25 if n <= 4 else k; A = [anillo(o, (rx * k, rz * k), h, n, fase) for rx, rz, h in aros]; r = []
    for j in range(len(A) - 1):
        for i in range(n):
            i2 = (i + 1) % n; q = [A[j][i], A[j + 1][i], A[j + 1][i2], A[j][i2]]
            if aros[j][0] < 1e-4: q = [q[0], q[1], q[2]]
            elif aros[j + 1][0] < 1e-4: q = [q[0], q[1], q[3]]
            r.append(np.array(q))
    if tapas[1] and aros[-1][0] > 0.004: r.append(A[-1][::-1])
    if tapas[0] and aros[0][0] > 0.004: r.append(A[0])
    return r
def rdp(P, e):
    if len(P) < 3: return P
    a, b = P[0], P[-1]; d = b - a; L = np.linalg.norm(d); q = np.abs(d[0] * (P[:, 1] - a[1]) - d[1] * (P[:, 0] - a[0])) / L if L > 1e-9 else np.linalg.norm(P - a, axis=1); i = int(np.argmax(q))
    return np.vstack([rdp(P[:i + 1], e)[:-1], rdp(P[i:], e)]) if q[i] > e else np.array([a, b])
def afuera(pf, y):
    """El radio de afuera de un perfil a la altura y."""
    a, b = pf[:-1], pf[1:]; q = (np.minimum(a[:, 1], b[:, 1]) <= y + 1e-6) & (np.maximum(a[:, 1], b[:, 1]) >= y - 1e-6); a, b = a[q], b[q]
    if not len(a): return float(pf[np.argmin(np.abs(pf[:, 1] - y)), 0])
    d = b[:, 1] - a[:, 1]; t = np.where(np.abs(d) < 1e-6, 0, (y - a[:, 1]) / np.where(np.abs(d) < 1e-6, 1, d)); return float(np.where(np.abs(d) < 1e-6, np.maximum(a[:, 0], b[:, 0]), a[:, 0] + (b[:, 0] - a[:, 0]) * np.clip(t, 0, 1)).max())
def formas(o, redondo=False):
    """Las caras de la pieza, con los lados justos."""
    s, h = o.s, o.h
    if s == "box" or s == "cartel": return caras_caja(o)
    if s == "dib":
        e, n = (2, 1) if o.p.get("cara", "f") == "f" else (1, 1); return [caras_caja(o, [q for q in CARAS if q != (e, n)])[0]]
    if s == "cyl":
        g = max(h[0], h[2]) * 2; n = 4 if g < 0.05 else 6 if g < 0.2 else 8 if g < 0.9 else 12 if g < 2.5 else 18; return tubo_caras(o, [(h[0], h[2], -h[1]), (h[0], h[2], h[1])], n)
    if s == "seg":
        d = h[0] * 2; n = 3 if d < 0.03 else 4 if d < 0.10 or o.p.get("q") else 6 if d < 0.4 else 10; return tubo_caras(o, [(h[0], h[0], -h[1]), (h[0], h[0], h[1])], n, (d > 0.05,) * 2)
    if s == "sph":
        g = max(h) * 2
        if g < 0.07: return tubo_caras(o, [(h[0] * .8, h[2] * .8, -h[1] * .8), (h[0] * .8, h[2] * .8, h[1] * .8)], 4)
        nu, A = (6, (-.55, .55)) if g < 0.2 or not redondo and g < 0.5 else (8, (-.7, 0, .7)); nu = 10 if redondo else nu; return tubo_caras(o, [(0, 0, -h[1])] + [(h[0] * math.sqrt(1 - a * a) * 1.06, h[2] * math.sqrt(1 - a * a) * 1.06, h[1] * a) for a in A] + [(0, 0, h[1])], nu)
    if s == "torno":
        R = h[0]; pf = o.perfil if o.perfil[0, 1] <= o.perfil[-1, 1] else o.perfil[::-1]; ab = np.ptp(pf[:, 1]) > 1e-3 and np.linalg.norm(pf[0] - pf[-1]) > 1e-3
        q = rdp(pf, max(0.006, min(R * 0.10, np.ptp(pf[:, 1]) * 0.15, 0.03))) if ab else pf; n = 4 if R < 0.05 else 6 if R < 0.12 else 8 if R < 0.45 else 12 if R < 1.3 else 18
        if redondo: n = max(n, 8)
        ri = float(pf[:, 0].min())
        if h[1] < .04 and R > .12 and ri > .5 * R and .012 < R - ri < .05: return tubo_caras(o, [(R, R, 0), (ri, ri, h[1]), (ri, ri, -h[1]), (R, R, 0)], n, (False, False))          # aro fino (el apoyapiés de una banqueta): hueco, no un plato
        fl = np.nonzero(pf[:, 0] < .4 * R)[0]
        if ab and R < .07 and len(fl) and 0 < fl[0] and fl[-1] < len(pf) - 1 and pf[0, 0] > .5 * R:                     # copa: base, pie fino y copa
            a, b = pf[fl[0]], pf[fl[-1]]; return [anillo(o, (pf[0, 0],) * 2, a[1], 4, 0)[::-1]] + tubo_caras(o, [(a[0], a[0], a[1]), (b[0], b[0], b[1])], 3, (False, False)) + tubo_caras(o, [(x, x, y) for x, y in pf[fl[-1]:]], 5, (False, True))
        lim = 3 if R < 0.05 else 5 if R < .2 else 6
        if not ab: q = np.array([[R, -h[1]], [R, h[1]]])
        elif h[1] < .04 and ((np.diff(q[:, 1]) < -0.004).any() or len(q) > lim): q = np.array([[R, -h[1]], [R, h[1]]])
        elif (np.diff(q[:, 1]) < -0.004).any() or len(q) > lim:                   # copas, postes, inodoros: por fuera, sin el hueco, con las alturas que más forma dan (un poste con su base chata, no un cono)
            q = np.array([[max(afuera(pf, y), 1e-5), y] for y in np.unique(pf[:, 1].round(4))]); e = max(0.006, min(R * 0.10, np.ptp(pf[:, 1]) * 0.15, 0.03)); en = q
            while len(q) > lim or e < .007: q = rdp(en, e); e *= 1.25
        return tubo_caras(o, [(r, r, y) for r, y in q], n)
    if s == "prisma":
        P = o.p["pts"]; n = len(P); ar = sum(P[k][0] * P[(k + 1) % n][1] - P[(k + 1) % n][0] * P[k][1] for k in range(n)); P = P if ar < 0 else P[::-1]; y = o.p["y0"]; a = np.array([[x, y, z] for x, z in P]); b = a + [0, o.p["h"], 0]
        return [np.array([a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]]) for k in range(n)] + [b, a[::-1]]
    if s == "malla":
        V = np.array(o.p["v"], float); F = o.p["f"]
        if o.tag == "planta" and o.m.startswith("hoja") and len(F) > 40: return hojas(V, F)
        return [V[f] for f in F]
    return []
def hojas(V, F):
    """Cada hoja, un rombo de dos triángulos por lado; de las plantas muy tupidas quedan menos hojas, más anchas."""
    par = np.arange(len(V))
    def r(i):
        while par[i] != i: par[i] = par[par[i]]; i = par[i]
        return i
    for f in F:
        for a in f[1:]: par[r(a)] = r(f[0])
    G = {}
    for i in {i for f in F for i in f}: G.setdefault(r(i), []).append(i)
    G = [V[q] for q in G.values()]; cada = 1 if len(G) < 60 else 2 if len(G) < 170 else 3; R = []
    for q in G[::cada]:
        c = q.mean(0); u, s, vt = np.linalg.svd(q - c, full_matrices=False); t = (q - c) @ vt[0]; a, b = q[np.argmin(t)], q[np.argmax(t)]; w = (q - c) @ vt[1]; an = min(np.ptp(w) / 2 * (1.0, 1.1, 1.25)[cada - 1], np.ptp(t) * .25); m = a + (b - a) * 0.45 + (c - (a + b) / 2)
        k = np.array([a, m - vt[1] * an, b, m + vt[1] * an]); R += [k, k[::-1]]
    return R

# ------------------------------------------------------------------ qué piezas quedan
def hosts(L):
    """Todas las caras de caja que pueden llevar algo pintado: centro, normal, dos ejes, medios."""
    C, N, U, W, Hu, Hw, I, G, K = [], [], [], [], [], [], [], [], []
    for i, o in enumerate(L):
        if not (o.s in ("box", "cyl") or o.s == "torno" and o.h[1] < 0.03) or not o.viva: continue
        for e, s in CARAS:
            a, b = [(1, 2), (2, 0), (0, 1)][e]
            if o.s != "box" and e != 1 or o.h[a] < 0.03 or o.h[b] < 0.03: continue
            n = o.E[:, e] * s; C.append(o.c + n * o.h[e]); N.append(n); U.append(o.E[:, a]); W.append(o.E[:, b]); Hu.append(o.h[a]); Hw.append(o.h[b]); I.append(i); G.append(o.h[e] * 2); K.append((e, s))
    return [np.array(q) for q in (C, N, U, W, Hu, Hw, I, G, K)]
def al_casco(L, redondas, R):
    """Lo apoyado en una pared, un piso o un techo (cuadros, zócalos, llaves, alfombras, plafones): a la foto de esa cara. Y lo chico que toca el piso (ruedas de las sillas)."""
    from shapely.prepared import prep
    PL = {}
    for e, s, c, p in R: PL.setdefault((e, s), []).append((c, p))
    n = 0
    for (e, s), l in PL.items():
        a, b = [(1, 2), (2, 0), (0, 1)][e]; C = np.array([c for c, _ in l]); G = [p.buffer(0.03, join_style=2) for _, p in l]; X = np.array([q.bounds for q in G]); piso = e == 1 and s > 0
        for i, o in enumerate(L):
            if not o.viva or i in redondas or o.tag in CASCO or o.s == "malla" and len(o.p["f"]) > 40 or piso and o.m == "goma" and o.h.min() * 2 > .055 and o.h[1] * 2 > .08: continue      # (las ruedas de un carrito quedan: sin ellas flota)
            P = o.puntos(); q = (P[:, e, None] - C[None]) * s; t = np.sort(np.ptp(P, 0)); tope = (0.05 if t[2] > 0.5 else 0.035) if piso else 0.05 + (0.02 if t[1] < 0.08 or o.tag == "luminaria" else 0.0); tope = 0.10 if piso and t[2] < 0.10 else tope
            k = np.nonzero((q.max(0) <= tope) & (q.max(0) > -0.002) & (q.min(0) < 0.025) & (q.min(0) > -0.60))[0]
            if not len(k): continue
            u0, w0, u1, w1 = P[:, a].min(), P[:, b].min(), P[:, a].max(), P[:, b].max(); f = sg.box(u0, w0, u1, w1); ar = max(f.area, 1e-9)
            for j in k:
                if X[j][0] <= u0 + .01 and X[j][2] >= u1 - .01 and X[j][1] <= w0 + .01 and X[j][3] >= w1 - .01 and G[j].intersection(f).area > 0.97 * ar:
                    if q[:, j].min() < -0.03 and not any(0.02 < (l[j][0] - c2) * s < 0.5 and (c2 - (P[:, e].min() if s > 0 else P[:, e].max())) * s <= tope and p2.buffer(.03).intersection(f).area > .9 * ar for c2, p2 in PL.get((e, -s), [])): continue
                    if se_lee(o) and not piso: o.fino.add("todo"); break
                    o.viva = False; n += 1; break
    return n
def pegadas(L, redondas):
    """Lo que sobresale poco de una cara más grande se va a la foto. Empieza por lo más chico: lo que queda sigue sirviendo de cara para lo demás."""
    orden = sorted(range(len(L)), key=lambda i: float(np.prod(np.maximum(L[i].h, 0.002)))); n = 0
    H = hosts(L)
    if not len(H[0]): return 0
    vivo = np.ones(len(L), bool); arb = cKDTree(H[0]); rmax = float(np.hypot(H[4], H[5]).max())
    grande = np.hypot(H[4], H[5]); big = np.nonzero(grande > 1.2)[0]
    for i in orden:
        o = L[i]
        if o.tag in CASCO or i in redondas or o.s == "malla" and len(o.p["f"]) > 40: continue
        P = o.puntos(); vol = np.prod(np.maximum(o.h, 0.002)); cand = np.union1d(np.array(arb.query_ball_point(o.c, 1.2 + np.linalg.norm(o.h)), int), big); cand = cand[(H[6][cand] != i) & vivo[H[6][cand]]]
        if not len(cand): continue
        d = P[None] - H[0][cand][:, None]; nn = (d * H[1][cand][:, None]).sum(2); a = np.abs((d * H[2][cand][:, None]).sum(2)).max(1) - H[4][cand]; b = np.abs((d * H[3][cand][:, None]).sum(2)).max(1) - H[5][cand]
        tam = np.sort(o.h * 2)[::-1]; piso = H[1][cand][:, 1] > 0.9; tope = np.where(piso, 0.035, 0.045) + (0.015 if tam[1] < 0.06 else 0.0); tope = np.where(piso & (tam[0] > 0.9), 0.05, tope)
        ok = (nn.max(1) <= tope) & (nn.max(1) >= -0.002) & (nn.min(1) < 0.02) & (nn.min(1) > -H[7][cand] - 0.012) & (a < 0.012) & (b < 0.012)
        mayor = np.array([np.prod(np.maximum(L[k].h, .002)) for k in H[6][cand]]) >= vol
        k = np.nonzero(ok & mayor)[0]
        if not len(k): continue
        if se_lee(o):                                                    # sobre algo mucho más grande queda como lámina propia; si no, su cara va con más detalle
            q = cand[k[np.argmin((H[4] * H[5])[cand[k]])]]; t = np.sort(o.h * 2)
            if 4 * H[4][q] * H[5][q] > 3 * t[1] * t[2] and H[1][q][1] < .9: o.fino.add("todo"); continue
            L[H[6][q]].fino.add(tuple(H[8][q]))
        o.viva = False; vivo[i] = False; n += 1
    return n
def hundidas(L):
    """Lo que está entero adentro de una caja maciza."""
    B = [(i, o) for i, o in enumerate(L) if o.viva and o.s == "box" and min(o.h) > 0.02]
    if not B: return 0
    C = np.array([o.c for _, o in B]); E = np.array([o.E for _, o in B]); H = np.array([o.h for _, o in B]); I = np.array([i for i, _ in B]); n = 0
    for i, o in enumerate(L):
        if not o.viva or o.tag in CASCO: continue
        k = np.nonzero((np.abs(np.einsum("nji,nj->ni", E, o.c - C)) < H + 1e-3).all(1) & (I != i))[0]
        if not len(k): continue
        P = o.puntos()
        for q in k:
            if (np.abs((P - C[q]) @ E[q]) < H[q] + 0.002).all() and L[I[q]].viva: o.viva = False; n += 1; break
    return n
def filas(L, redondas):
    """Cosas seguidas del mismo mueble con el mismo giro: una caja sola, mientras el envoltorio no agregue mucho aire."""
    G = {}
    for i, o in enumerate(L):
        if o.viva and o.s in ("box", "cyl", "torno", "sph", "cartel") and o.g is not None and i not in redondas and o.tag not in CASCO and not (o.s in ("cyl", "torno", "sph") and max(o.h[0], o.h[2]) > .07) and not o.p.get("r3") and abs(abs(o.E[1, 1]) - 1) < 1e-3: G.setdefault((o.g, round(math.degrees(math.atan2(o.E[2, 0], o.E[0, 0])) % 90, 1)), []).append(i)
    n = 0
    for (g, a), I in G.items():
        r = math.radians(a); R = np.array([[math.cos(r), 0, -math.sin(r)], [0, 1, 0], [math.sin(r), 0, math.cos(r)]]); B = {}
        for i in I: q = L[i].puntos() @ R; B[i] = (q.min(0), q.max(0), float(np.prod(np.maximum(np.ptp(q, 0), .004))), float(np.ptp(q, 0).max()), 1)
        while len(B) > 1:
            K = list(B); lo = np.array([B[k][0] for k in K]); hi = np.array([B[k][1] for k in K]); vol = np.array([B[k][2] for k in K]); mx = np.array([B[k][3] for k in K]); mejor = None
            u = np.maximum(np.maximum(hi[:, None], hi[None]) - np.minimum(lo[:, None], lo[None]), .004); W = u.prod(2) / (vol[:, None] + vol[None]); gap = (np.maximum(lo[:, None], lo[None]) - np.minimum(hi[:, None], hi[None])).max(2); ch = np.maximum(mx[:, None], mx[None]); np.fill_diagonal(W, 9)
            tope = np.where(ch < 0.16, 1.9, np.where(ch < 0.45, 1.45, 1.12)); W = np.where((gap < np.where(ch < .3, 0.045, 0.012)) & (u.max(2) < 1.6), W / tope, 9); i, j = np.unravel_index(np.argmin(W), W.shape)
            if W[i, j] > 1: break
            a_, b_ = K[i], K[j]; l, h = np.minimum(lo[i], lo[j]), np.maximum(hi[i], hi[j]); B.pop(b_); B[a_] = (l, h, float(vol[i] + vol[j]), float((h - l).max()) if (h - l).max() < .16 else max(mx[i], mx[j], .16 if (h - l).max() < .45 else .3), 2); L[b_].viva = False; n += 1
        for i, b in B.items():
            if b[4] > 1: o = L[i]; o.s = "box"; o.E = R.copy(); o.c = R @ ((b[0] + b[1]) / 2); o.h = (b[1] - b[0]) / 2; o.perfil = "fila"
    return n

# ------------------------------------------------------------------ casco: paredes, pisos y techos juntos por plano
def casco(L, pisos):
    B = []
    for o in L:
        if o.tag not in CASCO or not o.viva or o.s != "box": continue
        q = o.puntos()
        if np.abs(np.sort(np.abs(o.E), 0)[1]).max() < 1e-3: B.append((q.min(0), q.max(0))); o.viva = False
    for f in pisos:
        if not f.get("invis"): B.append((np.array([f["x"], f["y"] - 0.012, f["z"]]), np.array([f["x"] + f["w"], f["y"], f["z"] + f["d"]])))
    lo, hi = np.array([b[0] for b in B]), np.array([b[1] for b in B]); R = []
    for e in range(3):
        a, b = [(1, 2), (2, 0), (0, 1)][e]
        for s in (1, -1):
            co = np.round(hi[:, e] if s > 0 else lo[:, e], 3)
            for c in np.unique(co):
                k = co == c; F = unary_union(shapely.box(lo[k, a], lo[k, b], hi[k, a], hi[k, b])); y = c + s * 0.004; t = (lo[:, e] < y) & (hi[:, e] > y)
                if t.any(): F = F.difference(unary_union(shapely.box(lo[t, a], lo[t, b], hi[t, a], hi[t, b])))
                F = F.buffer(-0.003, join_style=2).buffer(0.003, join_style=2)
                for p in getattr(F, "geoms", [F]):
                    if p.area > 4e-4: R.append((e, s, float(c), p))
    return R
def partir(R, Z, A):
    """Cada cara del casco, por zona de carga y por ambiente (su luz se apaga sola)."""
    out = []
    for e, s, c, p in R:
        a, b = [(1, 2), (2, 0), (0, 1)][e]; f = c + s * 0.10
        def caja3(r, y0, y1, mas):
            q = [[r[0] - mas, r[2] + mas], [y0, y1], [r[1] - mas, r[3] + mas]]; return q
        resto = p; trozos = []
        for z in Z:
            q = caja3(z["rect"], z["y0"], z["y1"], 0)
            if not q[e][0] <= c + s * 0.05 < q[e][1]: continue
            t = resto.intersection(sg.box(q[a][0], q[b][0], q[a][1], q[b][1]))
            if t.area > 1e-4: trozos.append((z["id"], t)); resto = resto.difference(t.buffer(1e-4))
        if resto.area > 0.01: trozos.append((None, resto))
        for zid, t in trozos:
            for mas in (0.0, 0.16, 0.6):
                for i, m in enumerate(A):
                    if t.is_empty: break
                    q = caja3(m["rect"], m["y"] - 0.6, m["y"] + m.get("alto", 3.0) + 0.65, mas)
                    if not q[e][0] <= f <= q[e][1]: continue
                    k = t.intersection(sg.box(q[a][0], q[b][0], q[a][1], q[b][1]))
                    if k.area > 4e-4: out.append((e, s, c, k, zid, i)); t = t.difference(k.buffer(1e-4))
            if t.area > 4e-4: out.append((e, s, c, t, zid, -1))
    return out
def a_3d(e, s, c, p):
    """Polígono del plano (con huecos) → triángulos 3D y su contorno."""
    a, b = [(1, 2), (2, 0), (0, 1)][e]; R = []
    for q in getattr(p, "geoms", [p]):
        if q.geom_type != "Polygon" or q.area < 2e-4: continue
        q = q.simplify(0.002); an = [np.array(r.coords)[:-1] for r in [q.exterior, *q.interiors]]; P = np.vstack(an); fin = np.cumsum([len(r) for r in an]).astype(np.uint32); t = earcut.triangulate_float64(P, fin).reshape(-1, 3); V = np.zeros((len(P), 3)); V[:, e] = c; V[:, a] = P[:, 0]; V[:, b] = P[:, 1]
        T = V[t]; n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])[:, e]; T[n * s < 0] = T[n * s < 0][:, ::-1]; R.append(T[np.abs(n) > 1e-7])
    return R

# ------------------------------------------------------------------ rayos y foto
class Rayos:
    def __init__(o, T): o.T = T.astype("f4"); o.s = rtcs.EmbreeScene(); o.m = TriangleMesh(o.s, o.T); o.N = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); o.N /= np.maximum(np.linalg.norm(o.N, axis=1), 1e-12)[:, None]
    def tapa(o, O, D, L): return o.s.run(O.astype("f4"), D.astype("f4"), dists=L.astype("f4"), query="OCCLUDED") != -1
    def primera(o, O, D, L):
        """Lo primero que MIRA al rayo (las caras de espaldas se atraviesan): triángulo o −1, y dónde."""
        n = len(O); tri = np.full(n, -1); dist = np.full(n, np.inf); O = O.astype(float).copy(); D = D.astype(float); falta = L.astype(float).copy(); hecho = np.zeros(n); v = np.arange(n)
        for _ in range(24):
            if not len(v): break
            r = o.s.run(O[v].astype("f4"), D[v].astype("f4"), dists=falta[v].astype("f4"), output=1); k = r["primID"]; t = r["tfar"].astype(float); h = k >= 0; v, k, t = v[h], k[h], t[h]; f = (o.N[k] * D[v]).sum(1) < -1e-3; w = v[f]; tri[w] = k[f]; dist[w] = hecho[w] + t[f]; v, t = v[~f], t[~f] + 2e-4; O[v] += D[v] * t[:, None]; hecho[v] += t; falta[v] -= t; v = v[falta[v] > 0]
        return tri, dist
def bari(T, P):
    a, b, c = T[:, 0], T[:, 1], T[:, 2]; v0, v1, v2 = b - a, c - a, P - a; d00, d01, d11, d20, d21 = (v0 * v0).sum(1), (v0 * v1).sum(1), (v1 * v1).sum(1), (v2 * v0).sum(1), (v2 * v1).sum(1); q = np.maximum(d00 * d11 - d01 * d01, 1e-14); v = (d11 * d20 - d01 * d21) / q; w = (d00 * d21 - d01 * d20) / q; r = np.clip(np.stack([1 - v - w, v, w], 1), 0, 1); return r / r.sum(1, keepdims=True)
def leer_img(a, uv):
    h, w = a.shape[:2]; x = np.clip(uv[:, 0] * w - .5, 0, w - 1.001); y = np.clip(uv[:, 1] * h - .5, 0, h - 1.001); i, j = x.astype(int), y.astype(int); fx, fy = (x - i)[:, None], (y - j)[:, None]; i2, j2 = np.minimum(i + 1, w - 1), np.minimum(j + 1, h - 1)
    return (a[j, i] * (1 - fx) + a[j, i2] * fx) * (1 - fy) + (a[j2, i] * (1 - fx) + a[j2, i2] * fx) * fy
def acomodar(s, W):
    orden = np.lexsort((-s[:, 0], -s[:, 1])); pos = np.zeros((len(s), 2), int); H = np.zeros(W, int)
    for i in orden: w, h = s[i]; m = maximum_filter1d(H, w, origin=-(w // 2))[:W - w + 1] if w > 1 else H; x = int(np.argmin(m)); y = m[x]; pos[i] = x, y; H[x:x + w] = y + h
    return pos, int(H.max())
def var(t, d, k): return struct.pack("<II", t, len(d) // k) + np.asarray(d, "<f4").tobytes()

_src = open(os.path.join(AQUI, "preparar.py")).read(); exec(_src[_src.index("IMP = "):_src.index("if sys.argv[1]")])          # plantilla .import e importar()
def hornear(mod, TR, ZF, AF, ID, HO, DE, nor, cen, ar, Zs, A, IX, T, U, Zt, IMG, ray, ppm, chapa, RES=None, VT=None, EM=None, dst=None):
    propio = dst is not None; dst = dst or os.path.join(BASE, "nightfall", mod, "h"); [os.remove(f) for f in glob.glob(dst + "/*") if not f.endswith(".import")]; n = len(TR); ids = [z["id"] for z in Zs]
    # zona de carga y ambiente de cada cara
    q = cen + nor * 0.05; d = np.array([np.maximum(np.maximum(z["rect"][0] - q[:, 0], q[:, 0] - z["rect"][2]), 0) + np.maximum(np.maximum(z["rect"][1] - q[:, 2], q[:, 2] - z["rect"][3]), 0) + 2 * np.maximum(np.maximum(z["y0"] - q[:, 1], q[:, 1] - z["y1"]), 0) for z in Zs]).T; zn = np.array([ids.index(ZF[i]) if ZF[i] in ids else int(d[i].argmin()) for i in range(n)])
    q = cen + nor * 0.10; d = np.array([np.hypot(np.maximum(np.maximum(a["rect"][0] - q[:, 0], q[:, 0] - a["rect"][2]), 0), np.maximum(np.maximum(a["rect"][1] - q[:, 2], q[:, 2] - a["rect"][3]), 0)) + (3.0 if a.get("ext") else 0) + np.maximum(a["y"] - 0.6 - q[:, 1], 0) * 2 + np.maximum(q[:, 1] - a["y"] - a.get("alto", 3.0) - 0.65, 0) * 2 for a in A]).T; am = np.array([AF[i] if AF[i] is not None and AF[i] >= 0 else int(d[i].argmin()) for i in range(n)])
    # muestras de lo horneado, para las caras que el rayo no encuentra (hojas, bordes)
    a_ = np.linalg.norm(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]), axis=1) / 2; kt = np.repeat(np.arange(len(T)), np.clip((a_ * 500).astype(int), 1, 400)); rn = np.random.default_rng(2).random((len(kt), 2)); fl = rn.sum(1) > 1; rn[fl] = 1 - rn[fl]; w3 = np.stack([1 - rn.sum(1), rn[:, 0], rn[:, 1]], 1); SP = (T[kt] * w3[..., None]).sum(1); arb = cKDTree(SP)
    def color(tri, w, T=T, U=U, Zt=Zt, IMG=IMG):
        r = np.zeros((len(tri), 2, 3), np.float32); uv = (U[tri] * w[..., None]).sum(1)
        for z in np.unique(Zt[tri]):
            m = Zt[tri] == z; r[m, 0] = leer_img(IMG[z][0], uv[m]); r[m, 1] = leer_img(IMG[z][1], uv[m]) if IMG[z][1] is not None else r[m, 0]
        return r
    luz = np.nonzero(EM)[0] if EM is not None else []; rluz = Rayos(T[luz]) if len(luz) else None; VT = np.zeros(len(T), bool) if VT is None else VT
    # cada cara, un rectángulo
    ux = np.zeros((n, 3)); vx = np.zeros((n, 3)); o0 = np.zeros((n, 3)); tam = np.zeros((n, 2)); P2 = []
    for i, t in enumerate(TR):
        p = t.reshape(-1, 3); nn = nor[i]
        if max(abs(nn)) > 0.9999: u = np.array([1.0, 0, 0]) if abs(nn[0]) < .5 else np.array([0, 0, 1.0]); 
        if max(abs(nn)) <= 0.9999 or ID[i] != "casco" and len(p) <= 6:
            u = t[0, 1] - t[0, 0]
        u = u - nn * (u @ nn); u /= np.linalg.norm(u); v = np.cross(nn, u); x = np.stack([p @ u, p @ v], 1); lo = x.min(0); ux[i], vx[i], o0[i] = u, v, u * lo[0] + v * lo[1] + nn * float(np.mean(p @ nn)); tam[i] = np.ptp(x, axis=0); P2.append((x - lo).reshape(-1, 3, 2))
    px = np.maximum(np.ceil(tam * (dens := ppm * DE)[:, None]).astype(int), 2); mg = np.where(px.min(1) > 60, 4, 2); caja = (px + 2 * mg[:, None] + 3) // 4 * 4; tot = 0; idx = {}; tri_t = 0
    for z, zid in enumerate(ids):
        K = np.nonzero(zn == z)[0]
        if not len(K): continue
        s = caja[K]; gira = s[:, 1] > s[:, 0]; s2 = np.where(gira[:, None], s[:, ::-1], s); S_ = s2.prod(1).sum(); mejor = None
        for k in (.9, 1.0, 1.1, 1.25, 1.5):
            W = int(np.ceil(max(np.sqrt(S_ * 1.04) * k, s2[:, 0].max(), 64) / 64) * 64)
            if W > 4096: continue
            P, H = acomodar(s2, W); H = max(64, (H + 15) // 16 * 16)
            if H <= 4096 and (mejor is None or W * H < mejor[1] * mejor[2]): mejor = P, W, H
        P, W, H = mejor; B = np.zeros((H, W, 2, 3), np.float32); ok = np.zeros((H, W), bool); O, D, L, XY, II = [], [], [], [], []
        for j, i in enumerate(K):
            w, h = caja[i]; X, Y = np.meshgrid((np.arange(w) - mg[i] + .5) / px[i, 0] * tam[i, 0], (np.arange(h) - mg[i] + .5) / px[i, 1] * tam[i, 1]); m = np.zeros(X.shape, bool); tol = .75 * tam[i].max() / max(px[i].max(), 1)
            for t in P2[i]:
                a = [(t[(e + 1) % 3, 0] - t[e, 0]) * (Y - t[e, 1]) - (t[(e + 1) % 3, 1] - t[e, 1]) * (X - t[e, 0]) for e in range(3)]; g = np.sign(sum(a).mean() + 1e-12); le = [np.hypot(*(t[(e + 1) % 3] - t[e])) + 1e-9 for e in range(3)]; m |= (a[0] * g > -tol * le[0]) & (a[1] * g > -tol * le[1]) & (a[2] * g > -tol * le[2])
            m &= (X > -tol) & (Y > -tol) & (X < tam[i, 0] + tol) & (Y < tam[i, 1] + tol); y_, x_ = np.nonzero(m)
            if not len(y_): y_, x_ = np.array([h // 2]), np.array([w // 2])
            eps = np.minimum(.004, tam[i] * .2); x3 = np.clip(X[y_, x_], eps[0], tam[i, 0] - eps[0]); y3 = np.clip(Y[y_, x_], eps[1], tam[i, 1] - eps[1]); O.append(o0[i] + x3[:, None] * ux[i] + y3[:, None] * vx[i]); II.append(np.full(len(y_), i)); a_, b_ = P[j]; XY.append(np.stack([a_ + (y_ if gira[j] else x_), b_ + (x_ if gira[j] else y_)], 1))
        O, II, XY = np.concatenate(O), np.concatenate(II), np.concatenate(XY); C = np.zeros((len(O), 2, 3), np.float32); val = np.zeros(len(O)); sale = np.full(len(O), -9.0); hoja_ = np.array([HO[i] <= 0 for i in range(n)])[II]
        paso = (1 / dens[II] * .25)[:, None]; esc = np.array([q == "casco" for q in ID])[II]
        for sx, sy in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
            for q in range(0, len(O), 2000000):
                r = slice(q, q + 2000000); i = II[r]; o = O[r] + (ux[i] * sx + vx[i] * sy) * paso[r]; tr, di = ray.primera(o + nor[i] * SALE, -nor[i], SALE + np.array(HO)[i]); g = (tr >= 0) & ~hoja_[r]
                g &= ~(esc[r] & VT[tr] & (SALE - di > .004))           # delante de la pared está un mueble que se dibuja aparte: su foto no va en la pared
                if OTRA:
                    f_ = np.nonzero((tr < 0) & ~hoja_[r])[0]
                    if len(f_):
                        t4, d4 = ray.primera(o[f_] + nor[i[f_]] * OTRA[0], -nor[i[f_]], OTRA[0] + np.array(HO)[i[f_]] + OTRA[1]); k = (t4 >= 0) & ((ray.N[t4] * nor[i[f_]]).sum(1) > .5); tr[f_[k]] = t4[k]; di[f_[k]] = d4[k] - OTRA[0] + SALE; g[f_[k]] = True
                if not g.any(): continue
                p = o[g] + nor[i][g] * (SALE - di[g][:, None]); cc = color(tr[g], bari(T[tr[g]], p)); ne = np.nonzero(cc[:, 0].max(1) < 14)[0]
                if len(ne):                                              # negro porque ahí se tocan dos caras: vale la otra
                    sin = np.ones(len(T), bool); sin[tr[g][ne]] = False; so = np.nonzero(sin)[0]; t2, d2 = Rayos(T[so]).primera(o[g][ne] + nor[i][g][ne] * SALE, -nor[i][g][ne], np.full(len(ne), SALE) + np.array(HO)[i][g][ne]); k = (t2 >= 0) & (np.abs(d2 - di[g][ne]) < .006)
                    if k.any(): c2 = color(so[t2[k]], bari(T[so[t2[k]]], p[ne[k]])); m2 = c2[:, 0].max(1) > cc[ne[k], 0].max(1); cc[ne[k][m2]] = c2[m2]
                if OTRA:                                                 # negro porque el rayo nació atrás de un cartel colgado: se mira desde más afuera
                    ne = np.nonzero(cc[:, 0].max(1) < 14)[0]; ig = i[g][ne]
                    if len(ne):
                        t5, d5 = ray.primera(o[g][ne] + nor[ig] * OTRA[0], -nor[ig], np.full(len(ne), OTRA[0]) + .01); k = np.nonzero((t5 >= 0) & ((ray.N[t5] * nor[ig]).sum(1) > .5))[0]
                        if len(k): c5 = color(t5[k], bari(T[t5[k]], o[g][ne[k]] + nor[ig[k]] * (OTRA[0] - d5[k][:, None]))); m5 = c5[:, 0].max(1) > cc[ne[k], 0].max(1); cc[ne[k[m5]]] = c5[m5]
                if len(luz):                                             # un cartel encendido al ras de su caja: el horno nuevo lo hunde atrás de la chapa y se apagaba
                    t3, d3 = rluz.primera(o[g] + nor[i][g] * SALE, -nor[i][g], SALE + np.array(HO)[i][g]); k = (t3 >= 0) & (np.abs(d3 - di[g]) < .006)
                    if k.any(): cc[k] = color(luz[t3[k]], bari(T[luz[t3[k]]], p[k]))
                C[r][g] += cc; val[r][g] += 1; sale[np.nonzero(g)[0] + q] = np.maximum(sale[np.nonzero(g)[0] + q], SALE - di[g])
        g = val > 0; C[g] /= val[g][:, None, None]
        if RES:                                                          # casi negro en el horneado nuevo (se tocan dos piezas) y pintado en el mapa de siempre: vale el de siempre, con su borde
            nb = np.zeros((H, W), bool); m = g & (C[:, 0].max(1) < 14); nb[XY[m, 1], XY[m, 0]] = True; ent = (np.bincount(II, m, n) > .15 * np.maximum(np.bincount(II, g, n), 1))[II]; m = np.nonzero(g & (ent | binary_dilation(nb, np.ones((3, 3)), 3)[XY[:, 1], XY[:, 0]] & (C[:, 0].max(1) < 150)))[0]
            if len(m): t2, d2 = RES[0].primera(O[m] + nor[II[m]] * SALE, -nor[II[m]], SALE + np.minimum(np.array(HO)[II[m]], .03)); k = t2 >= 0; m = m[k]; c2 = color(t2[k], bari(RES[1][t2[k]], O[m] + nor[II[m]] * (SALE - d2[k][:, None])), *RES[1:]); b2 = c2[:, 0].max(1); k = np.where(ent[m], b2 > 14, (b2 > 30) & (b2 > C[m, 0].max(1) * 1.25)); C[m[k]] = c2[k]          # (si la mancha es más de un sexto de la cara, la cara entera: a parches se nota)
        # pared o techo que el horno dio por tapado (entre dos muebles arrimados) y quedó en negro, o con un agujero que muestra lo de atrás: se pinta con lo que sigue al costado
        lu = C[:, 0].max(1); esc &= nor[II][:, 1] < .5; ne = np.nonzero((not SOMBRAS) & g & esc & (lu < 14) & (sale < .004))[0]
        if len(ne):
            med_ = np.zeros(n); cu = np.unique(II[ne]); cl = np.nonzero(g & (lu >= 14) & np.isin(II, cu))[0]; cl = cl[np.argsort(II[cl], kind="stable")]; co = np.searchsorted(II[cl], cu); cf = np.searchsorted(II[cl], cu, "right")
            for i, a_, b_ in zip(cu, co, cf): med_[i] = np.median(lu[cl[a_:b_]]) if b_ > a_ else 0
            ne = ne[med_[II[ne]] > 45]; nb = np.zeros((H, W), bool); nb[XY[ne, 1], XY[ne, 0]] = True; nb = binary_dilation(binary_erosion(nb, np.ones((7, 7))), np.ones((3, 3)), 7)
            g &= ~(esc & nb[XY[:, 1], XY[:, 0]] & (sale < .004) & (lu < .6 * med_[II]))
        osc = g & (C[:, 0].max(1) < OSCURO); fr = np.bincount(II, osc, n) / np.maximum(np.bincount(II, minlength=n), 1); g &= ~(osc & (fr[II] < .7)); B[XY[g, 1], XY[g, 0]] = C[g]; ok[XY[g, 1], XY[g, 0]] = True; bien = np.bincount(II, g, n) / np.maximum(np.bincount(II, minlength=n), 1)
        m = ~g & (bien[II] < 0.12)
        if m.any():
            _, c = arb.query(O[m] + nor[II[m]] * .01, k=8); c = c.reshape(-1, 8)
            pr = (ray.N[kt[c]] * nor[II[m]][:, None]).sum(2); e = np.argmax(np.where(pr > .25, 10 - np.arange(8), pr), 1); c = c[np.arange(len(c)), e]; B[XY[m, 1], XY[m, 0]] = color(kt[c], w3[c]); ok[XY[m, 1], XY[m, 0]] = True
        for j, i in enumerate(K):                                        # lo que faltó y el borde: el punto bueno más cercano de la misma cara
            a_, b_ = P[j]; w, h = s2[j]; q = ok[b_:b_ + h, a_:a_ + w]
            if q.all() or not q.any(): continue
            y_, x_ = distance_transform_edt(~q, sampling=((1, 1) if abs(nor[i][1]) > .5 else (1, 8) if gira[j] else (8, 1)), return_distances=False, return_indices=True); R = B[b_:b_ + h, a_:a_ + w]; B[b_:b_ + h, a_:a_ + w] = R[y_, x_]
        # malla
        V, UV, CO = [], [], []; ch = []
        for j, i in enumerate(K):
            t = P2[i].reshape(-1, 2); q = t / np.maximum(tam[i], 1e-9) * px[i] + mg[i]; q = q[:, ::-1] if gira[j] else q; q = ((q + P[j]) / [W, H]).reshape(-1, 3, 2)[:, ::-1].reshape(-1, 2); p3 = TR[i][:, ::-1].reshape(-1, 3);        # al revés: el orden que Godot toma como cara de adelante
            c = np.zeros((len(p3), 4)); c[:, 0] = am[i] / 255; c[:, 3] = 1; V.append(p3); UV.append(q); CO.append(c); ch.append(np.full(len(p3) // 3, chapa is not None and (p3 >= np.array(chapa[:3]) - .06).all() and (p3 <= np.array(chapa[3:]) + .06).all()))
        V, UV, CO, ch = np.concatenate(V), np.concatenate(UV), np.concatenate(CO), np.concatenate(ch); cab = {a: b for a, b in IX[zid].items() if a not in ("hoja", "fuera", "amb")}
        if ch.any(): o = np.argsort(ch, kind="stable"); V, UV, CO = (q.reshape(-1, 3, q.shape[1])[o].reshape(-1, q.shape[1]) for q in (V, UV, CO)); cab["hoja"] = int(ch.sum())
        pt = [var(36, V.reshape(-1), 3), var(35, UV.reshape(-1), 2), var(37, CO.reshape(-1), 4)]; raw = b"".join(pt); open(f"{dst}/{zid}.bin", "wb").write(gzip.compress(raw, 9, mtime=0)); cab.update(bytes=len(raw), cortes=[len(q) for q in pt], tri=len(V) // 3, atlas=max(W, H), lados=[W, H], px_m=ppm, una_cara=1); idx[zid] = cab; tri_t += len(V) // 3; tot += W * H
        med = B[ok].mean(0); B[(B[:, :, 0].sum(2) == 0) & ~ok] = med
        for e, suf, sub, red in ((0, "", 1, 8), (1, "_x", 2, 4)):
            if e and IMG[ids.index(zid)][1] is None: continue
            im = Image.fromarray(np.clip(B[:, :, e] + .5, 0, 255).astype("u1")); im = im.resize((W // 2, H // 2), Image.BOX) if e else im; o = f"{dst}/{zid}{suf}.webp"; im.save(o, "WEBP", quality=93, method=4); importar(o, 2); q = f"{dst}/{zid}{'_xb' if e else '_b'}.webp"; im.resize((max(64, im.width // red), max(64, im.height // red)), Image.LANCZOS).save(q, "WEBP", quality=88, method=6); importar(q, 1)
    idx["tonos"] = IX.get("tonos", {}); json.dump(idx, open(dst + "/indice.json", "w"), separators=(",", ":"), ensure_ascii=False); propio or alcance.modulo(mod, os.path.join(BASE, "nightfall")); print("   %d triángulos · %.1f Mpx ≈ %.1f MB en la placa" % (tri_t, tot / 1e6, tot * 1.25 * .667 / 1e6), flush=True)

def tanda(tar, cajas=()):
    """Un nf_<módulo>.tar recién horneado, con los mismos arreglos (caras encimadas en un plano) y las mismas curvas de luz que preparar_torre.py: zona → (triángulos, uv, prendida, apagada)."""
    import coplanares, preparar_torre as pt
    R = {}; Z = {}; t = tarfile.open(tar); F = {os.path.basename(q.name): q for q in t.getmembers() if q.isfile()}; ab = lambda n: Image.open(io.BytesIO(t.extractfile(F[n]).read())).convert("RGB")
    for n in sorted(F):
        if not n.endswith(".json.gz"): continue
        d = json.loads(gzip.decompress(t.extractfile(F[n]).read())); z = n[:-8]
        if not d.get("vacia"): Z[z] = (np.array(d["malla"]["v"], float).reshape(-1, 3), np.array(d["malla"]["uv"], float).reshape(-1, 2), np.array(ab(z + ".webp")))
    coplanares.TOL, coplanares.HUNDE = .0025, .004; V = coplanares.corregir(Z, cajas, 0)[0]      # (el horneado nuevo separa hasta 1,5 mm las caras encimadas)
    for z, (_, uv, im) in Z.items():
        im = pt.pie(Image.fromarray(im).point(pt.LUT), 15); ix = None
        if z + "_x.webp" in F: ix = pt.pie(ab(z + "_x.webp").point(pt.LUTX), 7); b = np.asarray(im.resize(ix.size, Image.BOX), float).min(2); ix = np.asarray(ix, np.float32) * (1 - 0.62 * np.clip((b - 236) / 16, 0, 1))[..., None].astype("f4")
        R[z] = (np.asarray(V[z], "f4").reshape(-1, 3, 3), uv.astype("f4").reshape(-1, 3, 2), np.asarray(im, np.float32), ix)
    return R
def modulo(mod, contar=False, ppm=47.0, fuente=None):
    t0 = time.time(); src = os.path.join(BASE, "nightfall", mod); J = json.load(open(src + "/modulo.json")); A = J["ambientes"]; M = json.load(open(f"{BASE}/nf_{mod}/mapa.json")); com = os.path.join(COMPLETO, mod); IX = json.load(open(com + "/h/indice.json")); ZI = [z for z in IX if z != "tonos"]
    # lo horneado
    T, U, Zt, IMG = [], [], [], {}
    TA = {}; RES = None
    for q in (fuente or "").split(","): TA.update(tanda(f"{q}/nf_{mod}.tar", [p for p in M["partes"] if p["s"] == "box" and not p.get("invis")]) if q and os.path.exists(f"{q}/nf_{mod}.tar") else {})      # varias tandas: vale la última
    for k, zid in enumerate(ZI):
        if zid in TA: q = TA.pop(zid); T.append(q[0]); U.append(q[1]); Zt.append(np.full(len(q[0]), k)); IMG[k] = [q[2], q[3]]; continue
        r = alcance.leer(f"{com}/h/{zid}.bin", IX[zid]["cortes"]); T.append(r[0].reshape(-1, 3, 3)); U.append(r[1].reshape(-1, 3, 2)); Zt.append(np.full(len(T[-1]), k))
        if not contar: IMG[k] = [np.asarray(Image.open(f"{com}/h/{zid}{q}.webp").convert("RGB"), np.float32) if os.path.exists(f"{com}/h/{zid}{q}.webp") else None for q in ("", "_x")]
    T, U, Zt = np.concatenate(T).astype(float), np.concatenate(U).astype(float), np.concatenate(Zt); ray = Rayos(T); antes = len(T)
    if fuente and not contar:                                            # el mapa de siempre, de respaldo
        q = [(alcance.leer(f"{com}/h/{z}.bin", IX[z]["cortes"]), k, z) for k, z in enumerate(ZI)]; t = np.concatenate([a[0].reshape(-1, 3, 3) for a, _, _ in q]).astype(float); RES = (Rayos(t), t, np.concatenate([a[1].reshape(-1, 3, 2) for a, _, _ in q]).astype(float), np.concatenate([np.full(a[0].size // 9, k) for a, k, _ in q]),
            {k: [np.asarray(Image.open(p).convert("RGB"), np.float32) if os.path.exists(p) else None for p in (f"{com}/h/{z}.webp", f"{com}/h/{z}_x.webp")] for _, k, z in q})
    # piezas
    L = [q for q in (pieza(p) for p in M["partes"] if not p.get("invis") and p["s"] != "glb" and p.get("m") not in ("vidrio_ext", "vidrio_lab", "agua", "vidrio_pano")) if q is not None]; todas = len(L); OB = [(o.c.copy(), o.E.copy(), o.h.copy()) for o in L]
    red = {i for i, o in enumerate(L) if mod == "m_bolera" and (o.s == "sph" and 0.18 < o.h.max() * 2 < 0.26 or o.m == "goma")}
    ncas = casco(L, M["pisos"]); np_ = al_casco(L, red, ncas) + pegadas(L, red); nh = hundidas(L); nf = filas(L, red); nh += hundidas(L); np2 = al_casco(L, red, ncas) + pegadas(L, red)
    # caras: [triángulos, pieza]
    TR, ID, ZF, AF, HO, FI = [], [], [], [], [], {}; Zs = [z for z in M["zonas"] if z["id"] in IX]
    for e, s, c, p, zid, amb in partir(ncas, Zs, A):
        for t in a_3d(e, s, c, p.buffer(.001, join_style=2)): TR.append(t); ID.append("casco"); ZF.append(zid); AF.append(amb); HO.append(0.05)
    for i, o in enumerate(L):
        if not o.viva: continue
        for kf, f in enumerate(formas(o, i in red)):
            if len(f) < 3: continue
            if "todo" in o.fino or o.s == "box" and CARAS[kf] in o.fino: FI[len(TR)] = 1
            t = np.array([[f[0], f[k], f[k + 1]] for k in range(1, len(f) - 1)]); nn = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]); L_ = np.linalg.norm(nn, axis=1); t = t[L_ > 1e-8]
            if len(t): TR.append(t); ID.append(o.tag or o.s); ZF.append(None); AF.append(None); HO.append(0.0 if o.s == "malla" and o.tag == "planta" else min(HONDO, max(0.02, .16 if isinstance(o.perfil, str) else 0, (2.4 if isinstance(o.perfil, str) else 1.7) * float(np.abs(o.h * (o.E.T @ (nn[0] / L_[0]))).sum()))) if o.s in ("box", "cartel") else max(.02, float(min(o.h[0], .3)) * 1.1))
    # lo que no sale de ninguna pieza (modelos reales, autos): se queda como está
    c = T.mean(1); suelta = np.ones(len(T), bool)
    firme = suelta.copy()                                                    # sin contar las plantas: su caja envuelve también lo que tienen al lado (una estatua)
    for o, (cc, E, h) in zip(L, OB):
        q = (np.abs((c - cc) @ E) < h + 0.015).all(1); suelta &= ~q
        if o.s != "malla": firme &= ~q
    for b in ncas: a, d = [(1, 2), (2, 0), (0, 1)][b[0]]; q = suelta & (np.abs(c[:, b[0]] - b[2]) < 0.015); suelta[q] &= ~shapely.contains_xy(b[3].buffer(0.05), c[q][:, a], c[q][:, d])
    VT = suelta.copy(); EM = np.zeros(len(T), bool)                          # lo que se dibuja aparte (no es pared) y lo que da luz
    for o in L:
        if o.viva: VT |= (np.abs((c - o.c) @ o.E) < o.h + .002).all(1)
    for p in M["partes"]:
        if p["s"] == "box" and not p.get("invis") and max(p["t"]) > .15 and p.get("m", "").startswith(("neon", "pantalla", "panel_luz", "luz_", "cartel", "vidrio_luz")): o = pieza(p); q = np.nonzero((np.abs((c - o.c) @ o.E) < o.h + .006).all(1))[0]; EM[q[(np.abs((T[q].reshape(-1, 3) - o.c) @ o.E) < o.h + .006).all(1).reshape(-1, 3).all(1)]] = True
    for p in M["partes"]:                                                   # modelos bajados: la caja o el tambor de su tamaño, con su foto; las estatuas quedan
        if p["s"] != "glb" or p.get("invis"): continue
        q = np.nonzero(suelta)[0]; q = q[(np.hypot(c[q, 0] - p["c"][0], c[q, 2] - p["c"][1]) < 1.5) & (c[q, 1] > p["y0"] - .05) & (c[q, 1] < p["y0"] + 2.2)]
        if len(q) > 40 and ("arrel" in p["modelo"] or p["modelo"] in ("medical_box", "metal_tool_chest", "portable_generator")):
            E = giro(p); X = ((T[q].reshape(-1, 3) - [p["c"][0], p["y0"], p["c"][1]]) @ E).reshape(-1, 3, 3)[:, :, ::2]; me = np.array(p["t"])[::2] / 2          # sólo lo suyo: los tambores van de a dos o tres, pegados
            q = q[(np.linalg.norm(X, axis=2) < me.max() * 1.05 + .02).all(1) if "arrel" in p["modelo"] else (np.abs(X) < me + .05).all((1, 2))]
            if not len(q): continue
            X = (T[q].reshape(-1, 3) - [p["c"][0], p["y0"], p["c"][1]]) @ E; lo, hi = X.min(0), X.max(0); o = Pz(E @ ((lo + hi) / 2) + [p["c"][0], p["y0"], p["c"][1]], E, (hi - lo) / 2, "cyl" if "arrel" in p["modelo"] else "box", {"tag": "modelo"}); suelta[q] = False
            for f in formas(o): f = f[:]; TR.append(np.array([[f[0], f[k], f[k + 1]] for k in range(1, len(f) - 1)])); ID.append("modelo"); ZF.append(None); AF.append(None); HO.append(0.2 if o.s == "cyl" else HONDO)
        elif len(q) > 400 or "statue" in p["modelo"] or "bust" in p["modelo"]:                                               # una estatua: la misma silueta con unos 900 triángulos; sólo ella, no la planta de al lado
            import fast_simplification
            q = np.nonzero(firme & (np.hypot(c[:, 0] - p["c"][0], c[:, 2] - p["c"][1]) < 1.5) & (c[:, 1] > p["y0"] - .02) & (c[:, 1] < p["y0"] + p["t"][1] + .05))[0]
            X = (T[q].reshape(-1, 3) - [p["c"][0], p["y0"], p["c"][1]]) @ giro(p); q = q[(np.hypot(X[:, 0], X[:, 2]).reshape(-1, 3) < np.hypot(p["t"][0], p["t"][2]) / 2 + .2).all(1)]
            ho = [np.array(o.p["v"], float) for o in L if o.s == "malla" and np.hypot(o.c[0] - p["c"][0], o.c[2] - p["c"][1]) < 2.5 and len(o.p["v"])]
            if ho and len(q): q = q[~(cKDTree(np.concatenate(ho)).query(T[q].reshape(-1, 3))[0].reshape(-1, 3) < .003).all(1)]
            if len(q) < 100: continue
            vs, ix = np.unique(np.round(T[q].reshape(-1, 3), 4), axis=0, return_inverse=True); fc = ix.reshape(-1, 3); fc = fc[(fc[:, 0] != fc[:, 1]) & (fc[:, 1] != fc[:, 2]) & (fc[:, 0] != fc[:, 2])]; v2, f2 = fast_simplification.simplify(vs.astype("f4"), fc.astype("i4"), target_count=min(900, len(fc))); t = v2[f2].astype(float); t = t[np.linalg.norm(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), axis=1) > 1e-7]; suelta[q] = False
            for k in t: TR.append(k[None]); ID.append("modelo"); ZF.append(None); AF.append(None); HO.append(0.06)
    nsu = int(suelta.sum())
    for t in T[suelta & (np.linalg.norm(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]), axis=1) > 1e-7)]: TR.append(t[None]); ID.append("modelo"); ZF.append(None); AF.append(None); HO.append(0.02)
    # ¿se ve? desde donde se camina
    N = json.load(open(src + "/nav.json")); P = np.array(N["p"], float).reshape(-1, 3); OJ = np.concatenate([P + [0, y, 0] for y in (0.9, 1.7, 2.6)] + ([np.array(M["ojos_extra"], float).reshape(-1, 3)] if M.get("ojos_extra") else [])); nor = np.array([np.cross(t[0, 1] - t[0, 0], t[0, 2] - t[0, 0]) for t in TR]); nor /= np.linalg.norm(nor, axis=1)[:, None]
    rng = np.random.default_rng(5); cen = np.array([t.mean((0, 1)) for t in TR]); ar = np.array([np.linalg.norm(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), axis=1).sum() / 2 for t in TR]); ve = np.zeros(len(TR), bool); O, D, I = [], [], []
    for i, t in enumerate(TR):
        k = min(24, 4 + int(ar[i] * 8)); w = np.linalg.norm(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), axis=1); q = rng.choice(len(t), k, p=w / w.sum()); r = rng.random((k, 2)); f = r.sum(1) > 1; r[f] = 1 - r[f]; p = t[q, 0] + (t[q, 1] - t[q, 0]) * r[:, :1] * .96 + (t[q, 2] - t[q, 0]) * r[:, 1:] * .96; O.append(p); I.append(np.full(k, i))
    O, I = np.concatenate(O), np.concatenate(I); PX = np.concatenate(TR); solo = Rayos(PX); arb = cKDTree(OJ)
    for ronda, (kk, radio) in enumerate(((1, 0), (24, 0), (0, 5), (0, 12), (0, 25))):
        q = ~ve[I]; 
        if not q.any(): break
        o, i = O[q], I[q]
        if kk: _, j = arb.query(o, k=kk); j = j.reshape(len(o), -1)
        else: j = np.stack([np.array([rng.choice(v) if v else 0 for v in arb.query_ball_point(o + nor[i] * radio * .7, radio)]) for _ in range(6 if len(o) < 60000 else 3)], 1)
        for m in range(j.shape[1]):
            d = OJ[j[:, m]] - o; l = np.linalg.norm(d, axis=1); d /= np.maximum(l, 1e-6)[:, None]; f = ((d * nor[i]).sum(1) > 0.02) & ~ve[i]
            if not f.any(): continue
            lib = ~solo.tapa(o[f] + nor[i][f] * 0.004, d[f], l[f] - 0.02); ve[i[f][lib]] = True
    q = np.nonzero(~ve[I] & np.array([k == "casco" for k in ID])[I])[0]          # una pared que Blender sí horneó (se la ve por una puerta o desde otro sector) se queda
    if len(q): tr, _ = ray.primera(O[q] + nor[I[q]] * .01, -nor[I[q]], np.full(len(q), .02)); ve[I[q][tr >= 0]] = True
    # detalle de cada cara (× --ppm): lo que se lee, 1,8 · muebles a la altura de los ojos, 1,4 · paredes 1,1 · pisos 1 · techos 0,7
    _, j = cKDTree(P * [1, .02, 1]).query(cen * [1, .02, 1], k=6); y = cen[:, 1][:, None] - P[j, 1]; y = np.where(y > -.2, y, 99).min(1); ca = np.array([k == "casco" for k in ID])
    DE = np.where(ca, np.where(nor[:, 1] < -.9, .7, np.where(nor[:, 1] > .9, 1.0, 1.1)), np.where((y > .5) & (y < 2.0), 1.4, np.where(y < 2.6, 1.0, .8))); DE[list(FI)] = 1.8
    ocul = int(sum(len(t) for t, v in zip(TR, ve) if not v)); K = np.nonzero(ve)[0]; tri = int(sum(len(TR[i]) for i in K)); cu = {}
    for i in K: cu[ID[i]] = cu.get(ID[i], 0) + len(TR[i])
    print("%-16s %6d → %5d triángulos (−%d ocultos) · piezas %d: %d a la foto, %d adentro, %d en filas · sueltos %d · %.0f s · %s" % (mod, antes, tri, ocul, todas, np_ + np2, nh, nf, nsu, time.time() - t0, " ".join("%s %d" % q for q in sorted(cu.items(), key=lambda q: -q[1])[:9])), flush=True)
    if contar: return antes, tri
    hornear(mod, [TR[i] for i in K], [ZF[i] for i in K], [AF[i] for i in K], [ID[i] for i in K], [HO[i] for i in K], DE[K], nor[K], cen[K], ar[K], [next(z for z in Zs if z["id"] == q) for q in ZI], A, IX, T, U, Zt, IMG, ray, ppm, (M.get("salida") or {}).get("hoja"), RES, VT, EM); print("   listo · %.0f s" % (time.time() - t0), flush=True); return antes, tri
if __name__ == "__main__":
    a = sys.argv[1:]; con = "--contar" in a; arg = lambda k, d: a[a.index(k) + 1] if k in a else d; fu, pm = arg("--fuente", None), float(arg("--ppm", 47)); a = [q for i, q in enumerate(a) if not q.startswith("--") and (i == 0 or a[i - 1] not in ("--fuente", "--ppm"))]; S = [modulo(m, con, pm, fu) for m in a]; print("TOTAL %d → %d" % (sum(q[0] for q in S), sum(q[1] for q in S)))
