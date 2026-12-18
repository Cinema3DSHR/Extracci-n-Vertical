"""Valida las REGLAS DEL DUEÑO (14/12/2026, mapas para combate por equipos) sobre data/maps/laboratorio.json (LAB-02),
que tiene TRES NIVELES (subsuelo −4,6 · planta baja 0 · planta 1 +4,6) unidos por escaleras (rampas en el JSON):
 1. Nada tapa una puerta o un paso salvo que sea a propósito (piezas con "a_proposito": true).
 2. Escala del operador (cápsula 0,28 × 1,74 m): puertas de 1,0 m o más de ancho y 2,05 m o más de alto.
 3. Cupo: ambientes grandes (≥ 24 m²) ≥ 6 operadores, medianos (≥ 9 m²) ≥ 4, chicos ≥ 2 (círculo de 0,8 m con el fusil).
 4. Se llega caminando a todos los ambientes de los tres niveles desde las dos bases (equipos A y B).
 5. Ningún rincón libre (≥ 1 m²) encerrado por muebles.
Cómo: una capa por cada altura de piso y una por cada tramo de escalera (altura variable). En cada capa, el centro del
operador cabe donde no hay pieza sólida entre piso + 0,30 y piso + 1,74 a menos de 0,30 m. Dos capas se unen en la
misma celda si sus pisos difieren ≤ 0,35 m (un escalón).
Uso: python3 tools/laboratorio/validar.py [--imagen carpeta]     Sale con código 1 si alguna regla falla."""
import json, math, os, sys
from collections import deque
import numpy as np, warnings
warnings.filterwarnings("ignore", category=RuntimeWarning)

RAIZ = os.path.join(os.path.dirname(__file__), "..", "..")
S = json.load(open(os.path.join(RAIZ, "data", "maps", "laboratorio.json")))
ALTO, PIE = 1.74, 0.30
HOLGURA, PASO, CIRC, ESCALON = 0.30, 0.1, 0.8, 0.35
rx, rz, rw, rd = S["rect"]
NX, NZ = int(round(rw / PASO)), int(round(rd / PASO))
PAREDES = {"pared", "dintel", "vidrio", "baranda", "marco_mina", "losa", "descanso"}
XS = rx + (np.arange(NX) + 0.5) * PASO
ZS = rz + (np.arange(NZ) + 0.5) * PASO

def huella(p, pad=0.0):
    """(j0, i0, máscara) de la planta de la pieza p, o None."""
    cx, cz = p["c"]; w, _, d = p["t"]; r = math.radians(p.get("rot", 0)); cs, sn = math.cos(r), math.sin(r)
    hw, hd = w / 2 + pad, d / 2 + pad
    ex, ez = abs(hw * cs) + abs(hd * sn), abs(hw * sn) + abs(hd * cs)
    i0, i1 = max(0, int((cx - ex - rx) / PASO)), min(NX - 1, int((cx + ex - rx) / PASO) + 1)
    j0, j1 = max(0, int((cz - ez - rz) / PASO)), min(NZ - 1, int((cz + ez - rz) / PASO) + 1)
    if i0 > i1 or j0 > j1: return None
    X, Z = np.meshgrid(XS[i0:i1 + 1] - cx, ZS[j0:j1 + 1] - cz)
    lx, lz = X * cs + Z * sn, -X * sn + Z * cs
    m = ((lx / hw) ** 2 + (lz / hd) ** 2 <= 1.0) if p["s"] in ("cyl", "sph") else (np.abs(lx) <= hw) & (np.abs(lz) <= hd)
    return j0, i0, m

def rect_mask(x0, z0, x1, z1):
    g = np.zeros((NZ, NX), bool)
    g[np.ix_((ZS >= z0) & (ZS <= z1), (XS >= x0) & (XS <= x1))] = True
    return g

# --- capas: altura de piso por celda (NaN = no hay piso)
capas = []
for y in sorted({round(f["y"], 2) for f in S["pisos"] if f.get("nivel") != "exterior"}):
    ym = np.full((NZ, NX), np.nan)
    for f in S["pisos"]:
        if f.get("nivel") != "exterior" and round(f["y"], 2) == y:
            ym[rect_mask(f["x"], f["z"], f["x"] + f["w"], f["z"] + f["d"])] = y
    capas.append({"n": f"piso {y:+.1f}", "y": ym})
for r in S["rampas"]:
    x0, z0, x1, z1 = r["rect"]; (za, ya), (zb, yb) = r["desde"], r["hasta"]
    ym = np.full((NZ, NX), np.nan); g = rect_mask(x0, z0, x1, z1)
    yz = ya + (ZS - za) / (zb - za) * (yb - ya)
    ym[g] = np.broadcast_to(yz[:, None], (NZ, NX))[g]
    capas.append({"n": r["n"], "y": ym, "rampa": True})

solidos = [(k, p) for k, p in enumerate(S["partes"]) if p.get("solid")]
huellas = {k: huella(p, HOLGURA) for k, p in solidos}
for c in capas:
    ym = c["y"]; libre = ~np.isnan(ym)
    for k, p in solidos:
        h = huellas[k]
        if h is None: continue
        j0, i0, m = h; sub = ym[j0:j0 + m.shape[0], i0:i0 + m.shape[1]]
        if np.isnan(sub).all(): continue
        y0, y1 = p["y0"], p["y0"] + p["t"][1]
        choca = m & (y0 < sub + ALTO) & (y1 > sub + PIE)
        if choca.any(): libre[j0:j0 + m.shape[0], i0:i0 + m.shape[1]] &= ~choca
    c["libre"] = libre

def celda(x, z): return int((z - rz) / PASO), int((x - rx) / PASO)
def capa_de(x, z, y):
    j, i = celda(x, z)
    for n, c in enumerate(capas):
        if c["libre"][j, i] and abs(c["y"][j, i] - y) <= ESCALON: return n, j, i
    return None

def flood(semillas):
    vis = [np.zeros((NZ, NX), bool) for _ in capas]; q = deque()
    for s in semillas:
        if s and not vis[s[0]][s[1], s[2]]: vis[s[0]][s[1], s[2]] = True; q.append(s)
    while q:
        n, j, i = q.popleft(); y = capas[n]["y"][j, i]
        for dj, di in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
            a, b = j + dj, i + di
            if not (0 <= a < NZ and 0 <= b < NX): continue
            for m, c in enumerate(capas):           # misma capa o la de al lado (escalón ≤ 0,35 m)
                if c["libre"][a, b] and not vis[m][a, b] and abs(c["y"][a, b] - y) <= ESCALON:
                    vis[m][a, b] = True; q.append((m, a, b))
    return vis

fallas = []
eq = S["equipos"]; semi = {}
for t, e in eq.items():
    y = S["niveles"][e["nivel"]] if isinstance(S.get("niveles"), dict) else 0.0
    semi[t] = []
    for (x, z) in e["puntos"]:
        s = capa_de(x, z, y)
        if not s: fallas.append(f"base {t}: el punto ({x:.1f}, {z:.1f}) está pegado a un obstáculo")
        semi[t].append(s)
llA, llB = flood(semi["A"]), flood(semi["B"])
ambas = [a & b for a, b in zip(llA, llB)]

# --- 1 y 2. puertas y pasos
# delante de una puerta no vale NADA a la altura del cuerpo: ni coberturas «a propósito» ni cosas colgadas sin colisión (trajes, pizarras)
ESTRUCTURA = {"pared", "dintel", "vidrio", "losa", "techo_losa", "cielorraso", "luminaria", "escalon", "zanca", "baranda", "descanso",
              "marco", "marco_mina", "parante", "techo", "rociador", "detector", "camara", "franja", "puerta", "hoja", "lector", "piso_pintado",
              "linea", "riel", "durmiente", "zocalo", "franja_equipo", "poste", "farol"}
muebles = [(k, p) for k, p in enumerate(S["partes"]) if p.get("tag") not in ESTRUCTURA and p["s"] != "cartel"
           and p["y0"] + p["t"][1] > S["niveles"].get(p.get("nivel"), -99) + 0.25]
for a in S["accesos"]:
    x, z = a["c"]; w = a["w"]; ori = a["ori"]; y = S["niveles"][a["nivel"]]
    if w < 1.0: fallas.append(f"{a['nivel']} puerta ({x:.1f},{z:.1f}): ancho {w} m (mínimo 1,0)")
    if a.get("alto", 9) < 2.05: fallas.append(f"{a['nivel']} puerta ({x:.1f},{z:.1f}): alto {a['alto']} m (mínimo 2,05)")
    libre, fondo = max(0.7, w - 0.15), 1.2
    for lado in (-1, 1):
        zona = {"s": "box", "c": [x, z + lado * (0.15 + fondo / 2)] if ori == "h" else [x + lado * (0.15 + fondo / 2), z],
                "t": [libre, 1, fondo] if ori == "h" else [fondo, 1, libre], "rot": 0}
        hz = huella(zona); tapan = []
        for k, p in muebles:
            if p["y0"] >= y + ALTO or p["y0"] + p["t"][1] <= y + PIE: continue
            hp = huella(p)
            if hp is None: continue
            g1 = np.zeros((NZ, NX), bool); g1[hz[0]:hz[0] + hz[2].shape[0], hz[1]:hz[1] + hz[2].shape[1]] = hz[2]
            if g1[hp[0]:hp[0] + hp[2].shape[0], hp[1]:hp[1] + hp[2].shape[1]][hp[2]].any(): tapan.append(p)
        if tapan:
            fallas.append(f"{a['nivel']} puerta ({x:.1f},{z:.1f}) lado {lado:+d}: la tapa " +
                          ", ".join(sorted({f"{p['m']}@({p['c'][0]:.1f},{p['c'][1]:.1f})" for p in tapan})))
    s = capa_de(x, z, y)
    if not s or not (llA[s[0]][s[1], s[2]] or llB[s[0]][s[1], s[2]]):
        fallas.append(f"{a['nivel']} puerta ({x:.1f},{z:.1f}): no se puede pasar caminando")

# --- 3, 4 y 5. por ambiente
def cupo(region):
    puestos, paso = [], int(round(CIRC / PASO))
    for (j, i) in zip(*np.nonzero(region)):
        if j % 2 or i % 2: continue
        if all((j - a) ** 2 + (i - b) ** 2 >= paso * paso for (a, b) in puestos): puestos.append((j, i))
    return len(puestos)
# --- 6. PASOS ANGOSTOS (dueño 18/12: «que no me quede trabado entre 2 objetos»): entre muebles, o mueble y pared, o hay paso cómodo
# (≥ 0,9 m libres) o no entra el cuerpo. Una franja por la que el centro del operador pasa pero con menos de 0,9 m es una trampa.
def _erosion(m):
    r = m.copy()
    r[1:, :] &= m[:-1, :]; r[:-1, :] &= m[1:, :]; r[:, 1:] &= m[:, :-1]; r[:, :-1] &= m[:, 1:]
    return r
def _dilatar(m):
    r = m.copy()
    r[1:, :] |= m[:-1, :]; r[:-1, :] |= m[1:, :]; r[:, 1:] |= m[:, :-1]; r[:, :-1] |= m[:, 1:]
    return r
angostos = []
for n, c in enumerate(capas):
    if c.get("rampa"): continue
    L = c["libre"] & (llA[n] | llB[n])
    ancho = _dilatar(_dilatar(_erosion(_erosion(L))))       # lo que tiene ≥ 0,5 m de centro libre (≈ 1,1 m de paso)
    fino = L & ~ancho
    # sólo cuenta si es un pasaje entre dos zonas anchas (no el borde de una sala): celdas finas con ancho a los dos lados opuestos
    pas = fino & ((np.roll(ancho, 3, 0) & np.roll(ancho, -3, 0)) | (np.roll(ancho, 3, 1) & np.roll(ancho, -3, 1)))
    for (j, i) in zip(*np.nonzero(pas)):
        angostos.append((c["n"], XS[i], ZS[j]))
if angostos:
    vistos = []
    for (cn, x, z) in angostos:
        if all(abs(x - a) > 1.0 or abs(z - b) > 1.0 or cn != q for (q, a, b) in vistos): vistos.append((cn, x, z))
    for (cn, x, z) in vistos:
        fallas.append(f"{cn}: paso angosto (menos de ~1 m entre obstáculos) en ({x:.1f}, {z:.1f})")

informe = []
for amb in S["ambientes"]:
    x0, z0, x1, z1 = amb["rect"]; y = amb["y"]; g = rect_mask(x0 + 0.05, z0 + 0.05, x1 - 0.05, z1 - 0.05)
    n = next((n for n, c in enumerate(capas) if not c.get("rampa") and abs(np.nanmax(np.where(g, c["y"], np.nan)) - y) < 0.01
              if (g & ~np.isnan(c["y"])).any()), None)
    if n is None: fallas.append(f"{amb['n']}: no tiene piso"); continue
    reg = g & (capas[n]["y"] == y)
    alcA, alcB = reg & llA[n], reg & llB[n]
    area = (x1 - x0) * (z1 - z0)
    cat = "grande" if area >= 24 else ("mediano" if area >= 9 else "chico")
    pide = 2 if amb["n"].startswith(("Escalera", "Pasillo", "Galería")) else {"grande": 6, "mediano": 4, "chico": 2}[cat]
    c = cupo(alcA | alcB)
    ok = alcA.any() and alcB.any() and c >= pide
    if not alcA.any(): fallas.append(f"{amb['nivel']} {amb['n']}: no se llega desde la base A")
    if not alcB.any(): fallas.append(f"{amb['nivel']} {amb['n']}: no se llega desde la base B")
    if c < pide: fallas.append(f"{amb['nivel']} {amb['n']} ({cat}, {area:.0f} m²): entran {c}, pide {pide}")
    suelto = reg & capas[n]["libre"] & ~(llA[n] | llB[n])
    if suelto.sum() * PASO * PASO >= 1.0:
        fallas.append(f"{amb['nivel']} {amb['n']}: {suelto.sum() * PASO * PASO:.1f} m² libres a los que no se llega (rincón encerrado)")
    informe.append((amb["nivel"], amb["n"], area, cat, c, pide, ok))
for (niv, nombre, area, cat, c, pide, ok) in sorted(informe, key=lambda r: (r[0], -r[2])):
    print(f"{'OK ' if ok else 'MAL'} {niv:3s} {nombre:34s} {area:6.1f} m²  {cat:8s} entran {c:3d} (pide {pide})")
print()
for x in fallas: print("FALLA:", x)
print(f"\n{len(fallas)} fallas · {len(S['accesos'])} accesos · {len(informe)} ambientes · {len(capas)} capas (pisos + tramos de escalera)")
if "--imagen" in sys.argv:
    from PIL import Image
    sal = sys.argv[sys.argv.index("--imagen") + 1]; os.makedirs(sal, exist_ok=True)
    for niv, y in S["niveles"].items():
        n = next(n for n, c in enumerate(capas) if not c.get("rampa") and np.nanmax(c["y"]) == y)
        im = np.zeros((NZ, NX, 3), np.uint8); im[:] = (30, 30, 30)
        L = capas[n]["libre"]; im[~np.isnan(capas[n]["y"])] = (70, 40, 40); im[L] = (90, 90, 90)
        im[L & llA[n]] = (60, 150, 80); im[L & llB[n]] = (60, 110, 170); im[L & ambas[n]] = (190, 190, 120)
        Image.fromarray(im[::-1] if False else im).resize((NX * 2, NZ * 2), Image.NEAREST).save(os.path.join(sal, f"validar_{niv}.png"))
sys.exit(1 if fallas else 0)
