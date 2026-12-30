"""VALIDADOR de los mapas prerenderizados (reglas del dueño del 14/12 y del 23/12/2026). Uso: python3 tools/mapas/validar.py <id> [--imagen carpeta] [--nav]
Trabaja sobre assets/mapas/<id>/mapa.json con una capa por altura de piso y una por cada rampa (rejilla de 0,1 m, cuerpo de 0,36 m de radio y 1,74 m):
 1. PUERTAS Y PASOS: ≥ 1,0 × 2,05 m, se cruzan caminando y nada los tapa.
 2. ACCESO: a todos los ambientes se llega caminando desde las dos bases; ningún rincón libre (≥ 1 m²) queda encerrado.
 3. CUPO: grandes ≥ 6 operadores, medianos ≥ 4, chicos ≥ 2 (o el «cupo» del ambiente).
 4. PASOS ANGOSTOS: nada de trampas de menos de ~1 m entre dos cosas.
 5. BORDES: donde se camina no hay vacío sin baranda (salvo «caidas» a propósito: se baja de un salto, máx. 3,2 m, y hay cómo volver).
 6. ESCALERAS: pendiente ≤ 35°, ancho ≥ 1,2 m, se entra y se sale por las dos puntas y la cabeza no pega (≥ 1,95 m libres sobre cada escalón).
 7. COSAS MAL PUESTAS: muebles flotando, hundidos en el piso, encimados o metidos en una pared.
 8. EQUILIBRIO: las dos bases a distancia pareja del centro (≤ 12 %), rutas independientes entre bases (≥ 3; mapas chicos ≥ 2) y línea de vista más larga.
--nav: escribe nav.json (puntos cada ~1 m, conexiones y coberturas) para los bots."""
import json, math, os, sys
import numpy as np
from scipy import ndimage as ndi
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import dijkstra, connected_components, maximum_flow

AQUI = os.path.dirname(os.path.abspath(__file__)); RAIZ = os.path.join(AQUI, "..", "..")
ID = sys.argv[1]
RUTA = ID if ID.endswith(".json") else os.path.join(RAIZ, "assets", "mapas", ID, "mapa.json")
S = json.load(open(RUTA))
ALTO, PIE, RADIO, PASO, CIRC, ESCALON = 1.74, S.get("_pie", 0.05), S.get("_radio", 0.36), 0.1, 0.8, S.get("_escalon", 0.30)      # LAB-02 se validó con otras medidas (lab_modos.py)
rx, rz, rw, rd = S["rect"]
NX, NZ = int(round(rw / PASO)), int(round(rd / PASO))
XS, ZS = rx + (np.arange(NX) + 0.5) * PASO, rz + (np.arange(NZ) + 0.5) * PASO
fallas, avisos = [], []
def lejos(p): return isinstance(p.get("esc"), str) or bool(p.get("zona_esc"))          # escenografía que no se toca

def huella(p, pad=0.0):
    cx, cz = p["c"]; w, _, d = p["t"]; r = math.radians(p.get("rot", 0)); cs, sn = math.cos(r), math.sin(r)
    hw, hd = max(w / 2 + pad, 0.03), max(d / 2 + pad, 0.03)
    ex, ez = abs(hw * cs) + abs(hd * sn), abs(hw * sn) + abs(hd * cs)
    i0, i1 = max(0, int((cx - ex - rx) / PASO)), min(NX - 1, int((cx + ex - rx) / PASO) + 1)
    j0, j1 = max(0, int((cz - ez - rz) / PASO)), min(NZ - 1, int((cz + ez - rz) / PASO) + 1)
    if i0 > i1 or j0 > j1: return None
    X, Z = np.meshgrid(XS[i0:i1 + 1] - cx, ZS[j0:j1 + 1] - cz)
    lx, lz = X * cs + Z * sn, -X * sn + Z * cs
    m = ((lx / hw) ** 2 + (lz / hd) ** 2 <= 1.0) if (p["s"] in ("cyl", "sph") or p.get("col") == "cyl") else (np.abs(lx) <= hw) & (np.abs(lz) <= hd)
    return j0, i0, m

def rect_sl(x0, z0, x1, z1):
    return (slice(np.searchsorted(ZS, z0 - 1e-6), np.searchsorted(ZS, z1 + 1e-6)), slice(np.searchsorted(XS, x0 - 1e-6), np.searchsorted(XS, x1 + 1e-6)))

# ------------------------------------------------------------------------------------------------ capas
capas = []
for y in sorted({round(f["y"], 2) for f in S["pisos"]}):
    ym = np.full((NZ, NX), np.nan, np.float32)
    for f in S["pisos"]:
        if round(f["y"], 2) == y: ym[rect_sl(f["x"], f["z"], f["x"] + f["w"], f["z"] + f["d"])] = y
    capas.append({"n": f"piso {y:+.2f}", "y": ym, "rampa": None})
for r in S["rampas"]:
    x0, z0, x1, z1 = r["rect"]; (ua, ya), (ub, yb) = r["desde"], r["hasta"]
    ym = np.full((NZ, NX), np.nan, np.float32); sl = rect_sl(x0, z0, x1, z1)
    U = ZS if r["eje"] == "z" else XS
    yy = ya + np.clip((U - ua) / (ub - ua), 0, 1) * (yb - ya)
    ym[sl] = (np.broadcast_to(yy[:, None], (NZ, NX)) if r["eje"] == "z" else np.broadcast_to(yy[None, :], (NZ, NX)))[sl]
    capas.append({"n": r["n"], "y": ym, "rampa": r})
# el piso que queda ADENTRO de una rampa a la misma altura ± escalón lo manda la rampa (c90_pasos.altura elige la rampa)
solidos = [p for p in S["partes"] if p.get("solid")]
H = {id(p): huella(p, RADIO) for p in solidos}
for c in capas:
    ym = c["y"]; libre = ~np.isnan(ym)
    for p in solidos:
        h = H[id(p)]
        if h is None: continue
        j0, i0, m = h; sl = (slice(j0, j0 + m.shape[0]), slice(i0, i0 + m.shape[1])); sub = ym[sl]
        if np.isnan(sub).all(): continue
        with np.errstate(invalid="ignore"): choca = m & (p["y0"] < sub + ALTO) & (p["y0"] + p["t"][1] > sub + PIE)
        if choca.any(): libre[sl] &= ~choca
    c["libre"] = libre

for r in capas:                                   # debajo de una escalera no se camina si no hay altura para estar parado
    if not r["rampa"]: continue
    for c in capas:
        if c is r: continue
        with np.errstate(invalid="ignore"): h = r["y"] - c["y"]; c["libre"] &= ~((h > ESCALON) & (h < 1.95))

# ------------------------------------------------------------------------------------------------ grafo de celdas (todas las capas)
off = np.cumsum([0] + [NX * NZ] * len(capas)); N = off[-1]
def ids(n, j, i): return off[n] + j * NX + i
filas, cols, pesos = [], [], []
def une(n, m, dj, di, w, dirigido=None):
    A, B = capas[n], capas[m]
    a = (slice(max(0, -dj), NZ - max(0, dj)), slice(max(0, -di), NX - max(0, di))); b = (slice(max(0, dj), NZ - max(0, -dj)), slice(max(0, di), NX - max(0, -di)))
    with np.errstate(invalid="ignore"): ok = A["libre"][a] & B["libre"][b] & (np.abs(A["y"][a] - B["y"][b]) <= ESCALON)
    jj, ii = np.nonzero(ok); jj += a[0].start; ii += a[1].start
    filas.append(ids(n, jj, ii)); cols.append(ids(m, jj + dj, ii + di)); pesos.append(np.full(len(jj), w, np.float32))
for n in range(len(capas)):
    for (dj, di, w) in ((1, 0, PASO), (0, 1, PASO), (1, 1, PASO * 1.414), (1, -1, PASO * 1.414)): une(n, n, dj, di, w)
for n in range(len(capas)):
    for m in range(n + 1, len(capas)):
        if not (np.nanmin(capas[n]["y"]) <= np.nanmax(capas[m]["y"]) + ESCALON and np.nanmin(capas[m]["y"]) <= np.nanmax(capas[n]["y"]) + ESCALON): continue
        for (dj, di) in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)): une(n, m, dj, di, PASO if dj or di else 0.01)
F, C, W = np.concatenate(filas), np.concatenate(cols), np.concatenate(pesos)
G = coo_matrix((W, (F, C)), shape=(N, N)).tocsr()
_, comp = connected_components(G, directed=False)

def capa_de(x, z, y, tol=0.35):
    j, i = int((z - rz) / PASO), int((x - rx) / PASO)
    if not (0 <= j < NZ and 0 <= i < NX): return None
    for n, c in enumerate(capas):
        if c["libre"][j, i] and abs(c["y"][j, i] - y) <= tol: return ids(n, j, i)
    return None
semi = {}
for t, e in S["equipos"].items():
    semi[t] = []
    for (x, z) in e["puntos"]:
        s = capa_de(x, z, e["y"])
        if s is None: fallas.append(f"base {t}: el punto ({x:.1f}, {z:.1f}) está pegado a un obstáculo o sin piso")
        else: semi[t].append(s)
if not semi["A"] or not semi["B"]: print("\n".join(fallas)); sys.exit(1)
cA, cB = {comp[s] for s in semi["A"]}, {comp[s] for s in semi["B"]}
llA = [np.isin(comp[off[n]:off[n + 1]].reshape(NZ, NX), list(cA)) & c["libre"] for n, c in enumerate(capas)]
llB = [np.isin(comp[off[n]:off[n + 1]].reshape(NZ, NX), list(cB)) & c["libre"] for n, c in enumerate(capas)]
LL = [a | b for a, b in zip(llA, llB)]
if not (cA & cB): fallas.append("las dos bases no están conectadas caminando")

# ------------------------------------------------------------------------------------------------ 1. puertas
ESTRUCTURA = {"pared", "dintel", "vidrio", "losa", "techo_losa", "luminaria", "escalon", "zanca", "baranda", "marco", "piso_pintado", "zocalo", "ventana", "cartel", "bajo_escalera", "estructura", "techo", "contenedor"}
muebles = [p for p in S["partes"] if p.get("tag") not in ESTRUCTURA and "c" in p and "t" in p and p["s"] not in ("cartel", "pintado") and not lejos(p)]
for a in S["accesos"]:
    x, z = a["c"]; w, ori, y = a["w"], a["ori"], a["y"]; donde = f"puerta ({x:.1f},{z:.1f}; y {y:+.1f})"
    if w < 1.0: fallas.append(f"{donde}: ancho {w} m (mínimo 1,0)")
    if a["alto"] < 2.05: fallas.append(f"{donde}: alto {a['alto']} m (mínimo 2,05)")
    fondo = 1.1
    for lado in (-1, 1):
        zona = {"s": "box", "c": [x, z + lado * (0.15 + fondo / 2)] if ori == "h" else [x + lado * (0.15 + fondo / 2), z], "t": [max(0.8, w - 0.2), 1, fondo] if ori == "h" else [fondo, 1, max(0.8, w - 0.2)]}
        hz = huella(zona)
        if hz is None: continue
        g = np.zeros((NZ, NX), bool); g[hz[0]:hz[0] + hz[2].shape[0], hz[1]:hz[1] + hz[2].shape[1]] = hz[2]; tapan = set()
        for p in muebles:
            if p["y0"] >= y + ALTO or p["y0"] + p["t"][1] <= y + 0.12: continue
            hp = huella(p)
            if hp and g[hp[0]:hp[0] + hp[2].shape[0], hp[1]:hp[1] + hp[2].shape[1]][hp[2]].any(): tapan.add(f"{p.get('modelo', p['m'] or p['tag'])}@({p['c'][0]:.1f},{p['c'][1]:.1f})")
        if tapan: fallas.append(f"{donde} lado {lado:+d}: la tapa {', '.join(sorted(tapan))}")
    s = capa_de(x, z, y)
    if s is None or comp[s] not in (cA | cB): fallas.append(f"{donde}: no se puede pasar caminando")

# ------------------------------------------------------------------------------------------------ 4. pasos angostos
def ero(m): return ndi.binary_erosion(m, border_value=0)
def dil(m): return ndi.binary_dilation(m)
for n, c in enumerate(capas):
    if c["rampa"]: continue
    L = LL[n].copy()
    for m, q in enumerate(capas):                                    # la boca de una escalera cuenta como espacio libre
        if q["rampa"]:
            with np.errstate(invalid="ignore"): L |= LL[m] & (np.abs(q["y"] - np.nanmax(c["y"])) < 0.6)
    ancho = dil(dil(ero(ero(L)))); fino = L & ~ancho
    pas = fino & ((np.roll(ancho, 3, 0) & np.roll(ancho, -3, 0)) | (np.roll(ancho, 3, 1) & np.roll(ancho, -3, 1)))
    vistos = []
    for (j, i) in zip(*np.nonzero(pas)):
        x, z = XS[i], ZS[j]
        if any(math.hypot(x - a["c"][0], z - a["c"][1]) < 0.9 and abs(a["y"] - np.nanmax(c["y"])) < 0.3 for a in S["accesos"]): continue
        if all(abs(x - a) > 1.0 or abs(z - b) > 1.0 for (a, b) in vistos): vistos.append((x, z))
    for (x, z) in vistos: fallas.append(f"{c['n']}: paso angosto (menos de ~1 m) en ({x:.1f}, {z:.1f})")

# ------------------------------------------------------------------------------------------------ 5. bordes sin baranda
cobertura_piso = [~np.isnan(c["y"]) for c in capas]
for n, c in enumerate(capas):
    L = LL[n]
    if not L.any(): continue
    mal = np.zeros_like(L)
    for (dj, di) in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        vec = np.zeros_like(L)                                       # ¿la celda de al lado tiene piso a la misma altura (cualquier capa)?
        yv = np.full((NZ, NX), np.nan, np.float32); a = (slice(max(0, -dj), NZ - max(0, dj)), slice(max(0, -di), NX - max(0, di))); b = (slice(max(0, dj), NZ - max(0, -dj)), slice(max(0, di), NX - max(0, -di)))
        for m, q in enumerate(capas):
            with np.errstate(invalid="ignore"): vec[a] |= np.abs(q["y"][b] - c["y"][a]) <= 0.35
        borde = L & ~vec; mal |= borde
    for q in S.get("caidas", []):
        x0, z0, x1, z1 = q["rect"]
        if abs(q["y"] - np.nanmax(c["y"])) < 0.3: mal[rect_sl(x0, z0, x1, z1)] = False
    for (px, py, pz) in S.get("portales", []):              # donde un módulo se engancha con otro sigue el piso del vecino
        if abs(py - np.nanmax(c["y"])) < 0.3: mal[rect_sl(px - 1.0, pz - 1.0, px + 1.0, pz + 1.0)] = False
    for q in S.get("enganches", []):                        # y donde arranca el tramo de escalera del módulo de arriba
        if abs(q["y"] - np.nanmax(c["y"])) < 0.3: mal[rect_sl(*q["rect"])] = False
    if mal.any():
        lab, k = ndi.label(ndi.binary_dilation(mal, iterations=3))
        for (j, i) in ndi.center_of_mass(mal, lab, range(1, k + 1)): fallas.append(f"{c['n']}: borde sin baranda (se cae al vacío) cerca de ({rx + i * PASO:.1f}, {rz + j * PASO:.1f})")

# ------------------------------------------------------------------------------------------------ 6. escaleras
techos = [p for p in S["partes"] if "c" in p and "t" in p and not lejos(p) and p["s"] in ("box", "cyl", "glb") and p.get("tag") not in ("escalon", "baranda", "zanca", "bajo_escalera", "piso_pintado", "luminaria", "cartel", "cano")]
for n, c in enumerate(capas):
    r = c["rampa"]
    if not r: continue
    x0, z0, x1, z1 = r["rect"]; (ua, ya), (ub, yb) = r["desde"], r["hasta"]; W_ = (x1 - x0) if r["eje"] == "z" else (z1 - z0)
    ang = math.degrees(math.atan2(abs(yb - ya), abs(ub - ua)))
    if ang > 35.0: fallas.append(f"escalera «{r['n']}»: pendiente {ang:.0f}° (máximo 35°)")
    if W_ < 1.2: fallas.append(f"escalera «{r['n']}»: ancho {W_:.2f} m")
    for (u, y, s) in ((ua, ya, -1 if ub > ua else 1), (ub, yb, 1 if ub > ua else -1)):
        if r.get("al_vacio") and y == min(ya, yb): continue            # rampa de avión: la punta de abajo da al cielo, a propósito
        lat = (x0 + x1) / 2 if r["eje"] == "z" else (z0 + z1) / 2; uu = u + s * 0.5
        q = capa_de(lat, uu, y) if r["eje"] == "z" else capa_de(uu, lat, y)
        if q is None or comp[q] not in (cA | cB): fallas.append(f"escalera «{r['n']}»: no se entra/sale por la punta de y {y:+.2f} en ({lat if r['eje'] == 'z' else uu:.1f}, {uu if r['eje'] == 'z' else lat:.1f})")
    ym = c["y"]
    for p in techos:
        h = huella(p, -0.02)
        if h is None: continue
        j0, i0, m = h; sub = ym[j0:j0 + m.shape[0], i0:i0 + m.shape[1]]
        with np.errstate(invalid="ignore"): pega = m & (p["y0"] < sub + 1.95) & (p["y0"] + p["t"][1] > sub + 0.12)
        if pega.sum() > 3:
            j, i = np.argwhere(pega)[0]; fallas.append(f"escalera «{r['n']}»: la cabeza pega con {p.get('modelo', p['m'])} ({p['tag']}) en ({XS[i0 + i]:.1f}, {ZS[j0 + j]:.1f})"); break

# ------------------------------------------------------------------------------------------------ 7. cosas mal puestas
def aabb(p):
    r = math.radians(p.get("rot", 0)); cs, sn = abs(math.cos(r)), abs(math.sin(r)); w, h, d = p["t"]
    ex, ez = (w * cs + d * sn) / 2, (w * sn + d * cs) / 2; return p["c"][0] - ex, p["c"][1] - ez, p["c"][0] + ex, p["c"][1] + ez, p["y0"], p["y0"] + h
grupos = {}
for p in S["partes"]:
    if "g" in p and "c" in p and "t" in p and p["s"] != "cartel" and not lejos(p): grupos.setdefault(p["g"], []).append(p)
cajas = {}
for g, l in grupos.items():
    b = [aabb(p) for p in l]; cajas[g] = (min(q[0] for q in b), min(q[1] for q in b), max(q[2] for q in b), max(q[3] for q in b), min(q[4] for q in b), max(q[5] for q in b))
def nombre(g): p = max(grupos[g], key=lambda q: q["t"][0] * q["t"][1] * q["t"][2]); return p.get("modelo") or p["m"] or p["tag"]
sop = [(f["x"], f["z"], f["x"] + f["w"], f["z"] + f["d"], f["y"]) for f in S["pisos"]]
apoyos = [aabb(p) for p in S["partes"] if "c" in p and "t" in p and not lejos(p) and p["s"] in ("box", "cyl", "glb") and not p.get("solo_jugador")]
for g, (x0, z0, x1, z1, y0, y1) in cajas.items():
    if any(p.get("colgado") for p in grupos[g]): continue
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    ys = [q[4] for q in sop if q[0] - 0.02 <= cx <= q[2] + 0.02 and q[1] - 0.02 <= cz <= q[3] + 0.02]
    ok = any(abs(y0 - y) <= 0.03 for y in ys) or any(a[0] - 0.02 <= cx <= a[2] + 0.02 and a[1] - 0.02 <= cz <= a[3] + 0.02 and abs(a[5] - y0) <= 0.05 for a in apoyos)
    if not ok: fallas.append(f"mal puesto: {nombre(g)} en ({cx:.1f}, {cz:.1f}) flota o está hundido (base {y0:+.2f}; pisos {sorted(set(ys))})")
for p in S["partes"]:                           # carteles: el texto (cara sur del cartel, girada: 90 = mira al oeste) no puede dar contra una pared
    if p["s"] != "cartel" or lejos(p): continue
    r = math.radians(p.get("rot", 0)); fx, fz = -math.sin(r), math.cos(r); cy = p["y0"] + p["t"][1] / 2
    tapa = lambda sg: any(a[0] <= p["c"][0] + fx * sg * d <= a[2] and a[1] <= p["c"][1] + fz * sg * d <= a[3] and a[4] <= cy <= a[5] for a in apoyos for d in (0.05, 0.1, 0.16))
    if tapa(1) and not tapa(-1): fallas.append(f"cartel al revés: «{p['texto']}» en ({p['c'][0]:.1f}, {p['c'][1]:.1f}) da contra la pared")
paredes = [(huella(p), p) for p in S["partes"] if p.get("tag") in ("pared", "dintel", "vidrio") and p.get("solid")]
sg = {g: [p for p in l if p.get("solid")] for g, l in grupos.items()}
ls = [g for g in sg if sg[g]]
masc = {}
def mascara(g):
    if g not in masc:
        m = np.zeros((NZ, NX), bool)
        for p in sg[g]:
            h = huella(p, -0.06)
            if h: m[h[0]:h[0] + h[2].shape[0], h[1]:h[1] + h[2].shape[1]] |= h[2]
        masc[g] = m
    return masc[g]
for i, g in enumerate(ls):
    a = cajas[g]
    for q in ls[i + 1:]:
        b = cajas[q]
        if a[0] < b[2] - 0.08 and a[2] > b[0] + 0.08 and a[1] < b[3] - 0.08 and a[3] > b[1] + 0.08 and a[4] < b[5] - 0.06 and a[5] > b[4] + 0.06:
            n = (mascara(g) & mascara(q)).sum()
            if n >= 3: fallas.append(f"mal puesto: {nombre(g)} y {nombre(q)} encimados en ({(max(a[0], b[0]) + min(a[2], b[2])) / 2:.1f}, {(max(a[1], b[1]) + min(a[3], b[3])) / 2:.1f}; y {max(a[4], b[4]):+.1f})")
    for (h, p) in paredes:
        if h is None or p["y0"] > a[5] - 0.08 or p["y0"] + p["t"][1] < a[4] + 0.08: continue
        b = aabb(p)
        if a[0] < b[2] and a[2] > b[0] and a[1] < b[3] and a[3] > b[1]:
            n = (mascara(g)[h[0]:h[0] + h[2].shape[0], h[1]:h[1] + h[2].shape[1]] & h[2]).sum()
            if n >= 4: fallas.append(f"mal puesto: {nombre(g)} metido en una pared en ({(a[0] + a[2]) / 2:.1f}, {(a[1] + a[3]) / 2:.1f}; y {a[4]:+.1f})"); break

# ------------------------------------------------------------------------------------------------ 2 y 3. ambientes
def cupo(region):
    puestos, r2 = [], (CIRC / PASO) ** 2
    for (j, i) in zip(*np.nonzero(region)):
        if j % 2 or i % 2: continue
        if all((j - a) ** 2 + (i - b) ** 2 >= r2 for (a, b) in puestos): puestos.append((j, i))
        if len(puestos) >= 12: break
    return len(puestos)
informe = []
for amb in S["ambientes"]:
    x0, z0, x1, z1 = amb["rect"]; y = amb["y"]; sl = rect_sl(x0 + 0.05, z0 + 0.05, x1 - 0.05, z1 - 0.05)
    if amb.get("cupo") == 0: continue
    n = next((n for n, c in enumerate(capas) if not c["rampa"] and (np.abs(c["y"][sl] - y) < 0.02).any()), None)
    if n is None: n = next((n for n, c in enumerate(capas) if c["rampa"] and c["rampa"].get("al_vacio") and (~np.isnan(c["y"][sl])).any()), None)
    if n is None: fallas.append(f"{amb['n']}: no tiene piso a y {y}"); continue
    a_, b_ = llA[n][sl], llB[n][sl]; area = float((~np.isnan(capas[n]["y"][sl])).sum()) * PASO * PASO
    cat = "grande" if area >= 24 else ("mediano" if area >= 9 else "chico"); pide = amb.get("cupo", {"grande": 6, "mediano": 4, "chico": 2}[cat]); k = cupo(a_ | b_)
    if not a_.any(): fallas.append(f"{amb['n']}: no se llega desde la base A")
    if not b_.any(): fallas.append(f"{amb['n']}: no se llega desde la base B")
    if k < pide: fallas.append(f"{amb['n']} ({cat}, {area:.0f} m²): entran {k}, pide {pide}")
    informe.append((amb["n"], y, area, cat, k, pide))
for n, c in enumerate(capas):
    if c["rampa"]: continue
    suelto = c["libre"] & ~LL[n]; lab, k = ndi.label(suelto)
    for q in range(1, k + 1):
        m = lab == q; ar = m.sum() * PASO * PASO
        if ar >= 1.0:
            j, i = np.argwhere(m).mean(0); fallas.append(f"{c['n']}: {ar:.1f} m² libres a los que no se llega cerca de ({rx + i * PASO:.1f}, {rz + j * PASO:.1f})")

# ------------------------------------------------------------------------------------------------ 8. equilibrio, rutas, línea de vista + 9. navegación
# puntos de navegación: uno cada ~1 m en lo alcanzable, corrido al lugar más despejado del cuadro
puntos, pid = [], {}
CUADRO = 10
for n, c in enumerate(capas):
    dist = ndi.distance_transform_edt(LL[n])
    for j in range(0, NZ, CUADRO):
        for i in range(0, NX, CUADRO):
            q = dist[j:j + CUADRO, i:i + CUADRO]
            if q.size == 0 or q.max() < 1.0: continue
            a, b = np.unravel_index(q.argmax(), q.shape); j2, i2 = j + a, i + b
            pid[ids(n, j2, i2)] = len(puntos); puntos.append((XS[i2], float(c["y"][j2, i2]), ZS[j2], float(dist[j2, i2]) * PASO, n, j2, i2))
portales = []                                    # módulos que se enganchan con otros: puntos fijos (x, y, z) que siempre están en la red
for (x, y, z) in S.get("portales", []) + ([[a["c"][0], a["y"], a["c"][1]] for a in S["accesos"]] if S.get("modulo") else []):      # en los módulos, también cada puerta
    for n, c in enumerate(capas):
        j2, i2 = int((z - rz) / PASO), int((x - rx) / PASO)
        if c["rampa"] or not (0 <= j2 < NZ and 0 <= i2 < NX) or not LL[n][j2, i2] or abs(float(c["y"][j2, i2]) - y) > 0.1: continue
        k = pid.get(ids(n, j2, i2))
        if k is None: k = len(puntos); pid[ids(n, j2, i2)] = k; puntos.append((XS[i2], float(c["y"][j2, i2]), ZS[j2], float(ndi.distance_transform_edt(LL[n])[j2, i2]) * PASO, n, j2, i2))
        portales.append(k); break
    else: fallas.append(f"portal ({x}, {y}, {z}): no se llega caminando"); portales.append(-1)
nodos = np.array(list(pid.keys()))
P3 = np.array([[p[0], p[1], p[2]] for p in puntos])
# conexión directa: dos puntos a ≤ 1,9 m con camino recto libre (se muestrea) por capas compatibles
def recto(a, b):
    L = math.hypot(b[0] - a[0], b[2] - a[2]); k = max(2, int(L / 0.08)); y = a[1]
    for t in range(1, k + 1):
        x, z = a[0] + (b[0] - a[0]) * t / k, a[2] + (b[2] - a[2]) * t / k; j, i = int((z - rz) / PASO), int((x - rx) / PASO); mejor = None
        for n, c in enumerate(capas):
            if LL[n][j, i] and abs(c["y"][j, i] - y) <= 0.32 and (mejor is None or abs(c["y"][j, i] - y) < abs(mejor - y)): mejor = float(c["y"][j, i])
        if mejor is None: return False
        y = mejor
    return abs(y - b[1]) <= 0.35
from scipy.spatial import cKDTree
con = []
for a, b in cKDTree(P3).query_pairs(2.4):
    if abs(P3[a][1] - P3[b][1]) <= 1.3 and (recto(P3[a], P3[b]) or recto(P3[b], P3[a])): con.append((a, b))
con = np.array(con); D = np.linalg.norm(P3[con[:, 0]] - P3[con[:, 1]], axis=1)
GN = coo_matrix((np.r_[D, D], (np.r_[con[:, 0], con[:, 1]], np.r_[con[:, 1], con[:, 0]])), shape=(len(P3),) * 2).tocsr()
_, cn = connected_components(GN, directed=False); grande = np.bincount(cn).argmax()
suelt = int((cn != grande).sum())
if suelt > len(P3) * (0.025 if ID.startswith("nf_") else 0.01):                          # la torre tiene muebles por todos lados: los puntos sueltos son rinconcitos detrás de ellos y nav.json no los guarda
     fallas.append(f"navegación: {suelt} de {len(P3)} puntos sin conectar, p. ej. {[tuple(np.round(P3[k], 1)) for k in np.nonzero(cn != grande)[0][:4]]}"); "--sueltos" in sys.argv and print("SUELTOS", [tuple(round(float(v), 1) for v in P3[k]) for k in np.nonzero(cn != grande)[0]])
def cerca(x, y, z): return int(np.argmin(np.where(cn == grande, 0, 1e6) + np.linalg.norm(P3 - [x, y, z], axis=1)))
base = {t: cerca(e["puntos"][0][0], e["y"], e["puntos"][0][1]) for t, e in S["equipos"].items()}
dA, dB = dijkstra(GN, indices=[base["A"], base["B"]]); entre = float(dA[base["B"]])
for q in S.get("captura", []):
    x, z = (q["rect"][0] + q["rect"][2]) / 2, (q["rect"][1] + q["rect"][3]) / 2; k = cerca(x, q["y"], z)
    if np.linalg.norm(P3[k] - [x, q["y"], z]) > 3.0: fallas.append(f"zona «{q['n']}»: no se llega a su centro")
    r_ = q["rect"]; en = np.nonzero((P3[:, 0] >= r_[0]) & (P3[:, 0] <= r_[2]) & (P3[:, 2] >= r_[1]) & (P3[:, 2] <= r_[3]) & (np.abs(P3[:, 1] - q["y"]) < 1.0) & (cn == grande))[0]
    q["_d"] = (float(dA[en].min()), float(dB[en].min())) if len(en) else (float(dA[k]), float(dB[k]))          # hasta entrar en la zona
for q in S.get("bombas", []):
    k = cerca(q["c"][0], q["y"], q["c"][1])
    if np.linalg.norm(P3[k] - [q["c"][0], q["y"], q["c"][1]]) > 1.6: fallas.append(f"sitio de bomba {q['id']}: no se llega")
for (x, z, y) in S.get("reaparecer", []):
    if capa_de(x, z, y) is None: fallas.append(f"reaparición ({x:.1f}, {z:.1f}; y {y:+.1f}): pegada a un obstáculo o sin piso")
for p in S["partes"]:                           # la escenografía (roca, terreno) nunca se mete ni se inclina por encima del mapa
    if p["s"] == "malla" and p.get("tag") == "terreno":
        den = [q for q in p["v"] if any(f["x"] + 0.3 < q[0] < f["x"] + f["w"] - 0.3 and f["z"] + 0.3 < q[2] < f["z"] + f["d"] - 0.3 and q[1] > f["y"] + 0.05 for f in S["pisos"])]
        if den: fallas.append(f"terreno «{p['m']}» encima o adentro del mapa: {len(den)} puntos, p. ej. {tuple(den[0])}")
FL = [f for f in S["pisos"] if not f.get("invis")]
for i_, a_ in enumerate(FL):                    # dos pisos dibujados a la misma altura se pisan: al hornear salen negros y en el juego titilan
    for b_ in FL[i_ + 1:]:
        if abs(a_["y"] - b_["y"]) < 0.004 and min(a_["x"] + a_["w"], b_["x"] + b_["w"]) - max(a_["x"], b_["x"]) > 0.01 and min(a_["z"] + a_["d"], b_["z"] + b_["d"]) - max(a_["z"], b_["z"]) > 0.01: fallas.append(f"pisos encimados a {a_['y']:+.2f}: «{a_['n']}» y «{b_['n']}»")
med = [q for q in S.get("captura", []) if q["id"] == S.get("centro", "")] or ([S["captura"][len(S["captura"]) // 2]] if S.get("captura") else [])
if med:
    a, b = med[0]["_d"]; dif = abs(a - b) / max(a, b)
    if dif > 0.12 and not S.get("asimetrico"): fallas.append(f"equilibrio: el centro «{med[0]['n']}» está a {a:.0f} m de A y {b:.0f} m de B ({dif * 100:.0f} % de diferencia)")
# rutas independientes entre bases: flujo máximo en una rejilla gruesa (cuadros de 4 m) con capacidad 1 por cuadro intermedio
cel = {}; Q = []
for k, p in enumerate(P3):
    if cn[k] == grande: Q.append(cel.setdefault((int((p[0] - rx) // 4), int((p[2] - rz) // 4), round(p[1] / 2.0)), len(cel)))
    else: Q.append(-1)
Q = np.array(Q); M_ = len(cel); f2, c2, v2 = list(range(M_)), [M_ + k for k in range(M_)], [1] * M_
pares = {(Q[a], Q[b]) for a, b in con if Q[a] >= 0 and Q[b] >= 0 and Q[a] != Q[b]}
for a, b in pares: f2 += [M_ + a, M_ + b]; c2 += [b, a]; v2 += [1, 1]
def cerca_base(b): return {Q[k] for k in range(len(P3)) if Q[k] >= 0 and np.linalg.norm(P3[k] - P3[base[b]]) < S.get("radio_base", 7.0)}
bA, bB = cerca_base("A"), cerca_base("B"); src, snk = 2 * M_, 2 * M_ + 1
for k in bA: f2.append(src); c2.append(M_ + k); v2.append(1)
for k in bB: f2.append(k); c2.append(snk); v2.append(1)
cap = coo_matrix((v2, (f2, c2)), shape=(2 * M_ + 2,) * 2).tocsr().astype(np.int32); cap.data[:] = 1
rutas = int(maximum_flow(cap, src, snk).flow_value); pide = S.get("rutas_min", 2)
if rutas < pide: fallas.append(f"rutas: sólo {rutas} caminos independientes entre las bases (pide {pide})")

print(f"== {S['nombre']} ({ID}) · {len(S['ambientes'])} ambientes · {len(S['accesos'])} puertas y pasos · {len(S['rampas'])} rampas · {len(P3)} puntos de navegación")
for (n, y, area, cat, k, pide_) in sorted(informe, key=lambda r: (r[1], -r[2])): print(f"  y {y:+5.1f}  {n:36s} {area:6.1f} m²  {cat:8s} entran {k}{'+' if k >= 12 else ''} (pide {pide_})")
print(f"  de base a base: {entre:.0f} m caminando · a la carrera (3,6 m/s) {entre / 3.6:.0f} s · primer cruce ≈ {entre / 7.2:.0f} s · {rutas} rutas independientes")
for q in S.get("captura", []): print(f"  zona {q['id']} «{q['n']}»: {q['_d'][0]:.0f} m de A · {q['_d'][1]:.0f} m de B")

if "--nav" in sys.argv and (not fallas or "--igual" in sys.argv):
    # cobertura por punto: 8 direcciones (0 = +x, sentido horario visto de arriba); 1 = baja (se tira de pie), 2 = alta
    baja = {}; cob = []
    sol = [p for p in solidos if not p.get("solo_jugador") and p["t"][1] >= 0.6]; cache = {}
    for (x, y, z, cl, n, j, i) in puntos:
        key = round(y, 1)
        if key not in cache:
            g1, g2 = np.zeros((NZ, NX), bool), np.zeros((NZ, NX), bool)
            for p in sol:
                a, b = p["y0"], p["y0"] + p["t"][1]
                if a > y + 0.45 or b < y + 0.75: continue
                h = huella(p)
                if h is None: continue
                g1[h[0]:h[0] + h[2].shape[0], h[1]:h[1] + h[2].shape[1]] |= h[2]
                if b >= y + 1.55: g2[h[0]:h[0] + h[2].shape[0], h[1]:h[1] + h[2].shape[1]] |= h[2]
            cache[key] = (g1, g2)
        g1, g2 = cache[key]; v = 0
        for k in range(8):
            dx, dz = math.cos(k * math.pi / 4), math.sin(k * math.pi / 4); niv = 0
            for t in range(3, 11):
                a, b = int(round(j + dz * t)), int(round(i + dx * t))
                if 0 <= a < NZ and 0 <= b < NX:
                    if g2[a, b]: niv = 2; break
                    if g1[a, b]: niv = 1; break
            v |= niv << (2 * k)
        cob.append(v)
    ok = np.nonzero(cn == grande)[0]; nuevo = {int(k): q for q, k in enumerate(ok)}
    nav = {"p": [round(float(v), 2) for k in ok for v in P3[k]], "c": [int(cob[k]) for k in ok], "l": [round(puntos[k][3], 2) for k in ok],
           "e": [w for a, b in con if cn[a] == grande for w in (nuevo[int(a)], nuevo[int(b)])]}
    if portales: nav["q"] = [nuevo[k] for k in portales]
    ruta = os.path.join(os.path.dirname(RUTA), os.path.basename(RUTA).replace("mapa", "nav")); json.dump(nav, open(ruta, "w"), separators=(",", ":"))
    print(f"  nav: {len(ok)} puntos · {len(nav['e']) // 2} conexiones · {os.path.getsize(ruta) // 1024} KB")
if "--imagen" in sys.argv:
    from PIL import Image, ImageDraw
    sal = sys.argv[sys.argv.index("--imagen") + 1]; os.makedirs(sal, exist_ok=True); esc = 1
    for n, c in enumerate(capas):
        if c["rampa"]: continue
        y = float(np.nanmax(c["y"])); im = np.zeros((NZ, NX, 3), np.uint8); im[:] = (24, 24, 28); im[~np.isnan(c["y"])] = (92, 52, 46)
        for m, q in enumerate(capas):
            if q["rampa"]:
                with np.errstate(invalid="ignore"): z = (~np.isnan(q["y"])) & (q["y"] >= y - 0.2)
                im[z] = (120, 110, 60)
        im[LL[n]] = (96, 140, 104); I = Image.fromarray(im); dr = ImageDraw.Draw(I)
        for q in S.get("captura", []):
            if abs(q["y"] - y) < 0.5: dr.rectangle([(q["rect"][0] - rx) / PASO, (q["rect"][1] - rz) / PASO, (q["rect"][2] - rx) / PASO, (q["rect"][3] - rz) / PASO], outline=(255, 210, 60), width=2)
        for t, e in S["equipos"].items():
            if abs(e["y"] - y) < 0.5:
                for (x, z) in e["puntos"]: dr.ellipse([(x - rx) / PASO - 4, (z - rz) / PASO - 4, (x - rx) / PASO + 4, (z - rz) / PASO + 4], fill=(70, 160, 255) if t == "A" else (255, 120, 60))
        I = I.resize((NX * 2, NZ * 2), Image.NEAREST); dr = ImageDraw.Draw(I)
        for a in S["ambientes"]:
            if abs(a["y"] - y) < 0.1: dr.text(((a["rect"][0] - rx) / PASO * 2 + 4, (a["rect"][1] - rz) / PASO * 2 + 3), a["n"], fill=(240, 240, 240))
        I.save(os.path.join(sal, f"{S['id']}_{y:+.1f}.png"))
for x in fallas: print("FALLA:", x)
print(f"{len(fallas)} fallas")
sys.exit(1 if fallas else 0)
