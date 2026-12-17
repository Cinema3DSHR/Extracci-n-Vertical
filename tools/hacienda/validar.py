"""Valida las REGLAS DEL DUEÑO (14/12/2026) sobre data/maps/hacienda.json — el mapa tiene que servir para combate por equipos:
 1. Nada tapa una puerta o un paso salvo que sea a propósito (piezas con "a_proposito": true).
 2. Todo a escala del operador (cápsula del juego: radio 0,28 m, alto 1,74 m): puertas 0,9–2,4 m de ancho y 2,05 m de alto.
 3. Cupo: ambientes grandes ≥ 6 operadores, medianos ≥ 4 (mínimo 3), chicos ≥ 2 — parados con el fusil, sin tocarse (círculo de 0,8 m).
 4. Se llega a todos los ambientes desde las dos bases (equipos A y B) caminando.
 5. (v2) Ningún ambiente angosto: lado mínimo 2,2 m (pasillos 1,8 m). 6. Nada de árboles adentro.
 Las puertas vivas giran para los dos lados: la zona libre a cada lado es al menos el radio de la hoja.
Uso: python3 tools/hacienda/validar.py [--imagen salida.png]     Sale con código 1 si alguna regla falla."""
import json, math, os, sys
from collections import deque
import numpy as np
sys.path.insert(0, os.path.dirname(__file__))
from rejilla import Rejilla

RAIZ = os.path.join(os.path.dirname(__file__), "..", "..")
S = json.load(open(os.path.join(RAIZ, "data", "maps", "hacienda.json")))
RADIO, ALTO = 0.28, 1.74            # cápsula del operador (systems/actor/actor.gd)
HOLGURA = 0.30                      # distancia libre que necesita el centro del operador
PASO = 0.1
CIRC = 0.8                          # un operador parado con el fusil
rx, rz, rw, rd = S["rect"]
NX, NZ = int(rw / PASO), int(rd / PASO)
PAREDES = {"pared", "antepecho", "zocalo"}

def huella(p, g, val=True, pad=0.0):
    """Marca en g la huella (planta) de la pieza p."""
    cx, cz = p["c"]; w, h, d = p["t"]; r = math.radians(p.get("rot", 0)); cs, sn = math.cos(r), math.sin(r)
    hw, hd = w / 2 + pad, d / 2 + pad
    ext = abs(hw * cs) + abs(hd * sn), abs(hw * sn) + abs(hd * cs)
    i0, i1 = max(0, int((cx - ext[0] - rx) / PASO)), min(NX - 1, int((cx + ext[0] - rx) / PASO) + 1)
    j0, j1 = max(0, int((cz - ext[1] - rz) / PASO)), min(NZ - 1, int((cz + ext[1] - rz) / PASO) + 1)
    if i0 > i1 or j0 > j1: return
    xs = rx + (np.arange(i0, i1 + 1) + 0.5) * PASO; zs = rz + (np.arange(j0, j1 + 1) + 0.5) * PASO
    X, Z = np.meshgrid(xs - cx, zs - cz)
    lx, lz = X * cs + Z * sn, -X * sn + Z * cs
    if p["s"] in ("cyl", "sph"): m = (lx / hw) ** 2 + (lz / hd) ** 2 <= 1.0
    else: m = (np.abs(lx) <= hw) & (np.abs(lz) <= hd)
    g[j0:j1 + 1, i0:i1 + 1] |= m

def bloquea(p):
    if not p.get("solid") or p["s"] == "roca": return False
    return p["y0"] < ALTO and p["y0"] + p["t"][1] > 0.25          # a la altura del cuerpo (lo que está a ras del piso o arriba no corta el paso)

obst = np.zeros((NZ, NX), bool); mueble = np.zeros((NZ, NX), bool); quien = {}
for k, p in enumerate(S["partes"]):
    if not bloquea(p): continue
    huella(p, obst)
    if p.get("tag") not in PAREDES and p.get("tag") != "roca_col" and not p.get("a_proposito"):
        g = np.zeros((NZ, NX), bool); huella(p, g)
        mueble |= g; quien[k] = g

# celdas donde puede estar el CENTRO del operador: obstáculos engordados por la holgura
n = int(math.ceil(HOLGURA / PASO)); camin = ~obst.copy()
for dj in range(-n, n + 1):
    for di in range(-n, n + 1):
        if di * di + dj * dj > n * n: continue
        sh = np.roll(np.roll(obst, dj, 0), di, 1); camin &= ~sh

def celda(x, z): return int((z - rz) / PASO), int((x - rx) / PASO)
def flood(semillas):
    vis = np.zeros_like(camin); q = deque()
    for (x, z) in semillas:
        j, i = celda(x, z)
        if 0 <= j < NZ and 0 <= i < NX and camin[j, i] and not vis[j, i]: vis[j, i] = True; q.append((j, i))
    while q:
        j, i = q.popleft()
        for dj, di in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            a, b = j + dj, i + di
            if 0 <= a < NZ and 0 <= b < NX and camin[a, b] and not vis[a, b]: vis[a, b] = True; q.append((a, b))
    return vis

fallas = []
# --- 4. bases y alcance
eq = S["equipos"]
for t, e in eq.items():
    for (x, z) in e["puntos"]:
        j, i = celda(x, z)
        if not camin[j, i]: fallas.append(f"base {t}: el punto ({x:.1f}, {z:.1f}) está pegado a un obstáculo")
llegaA = flood(eq["A"]["puntos"]); llegaB = flood(eq["B"]["puntos"])
if not (llegaA & llegaB).any(): fallas.append("las bases A y B no están conectadas caminando")

# --- objetivo (v3): carga y extracciones en suelo caminable y alcanzables desde las dos bases
ob = S.get("objetivo")
if ob:
    for nom, (x, z) in [("carga", ob["carga"][:2])] + [(f"extracción {k}", v[:2]) for k, v in ob["extraccion"].items()]:
        j, i = celda(x, z)
        if not camin[j, i]: fallas.append(f"objetivo: {nom} ({x:.1f},{z:.1f}) está sobre un obstáculo")
        elif not (llegaA[j, i] and llegaB[j, i]): fallas.append(f"objetivo: {nom} ({x:.1f},{z:.1f}) no se alcanza desde las dos bases")

# --- 1 y 2. puertas
for a in S["accesos"]:
    x, z = a["c"]; w = a["w"]; ori = a["ori"]
    if a["tipo"] != "arco" and not (0.9 <= w <= 2.4): fallas.append(f"puerta ({x:.1f},{z:.1f}): ancho {w} m fuera de 0,9–2,4")
    libre = max(0.7, w - 0.15)
    fondo = max(1.2, w / (2 if a["tipo"] == "puerta2" else 1)) if a["tipo"].startswith("puerta") else 1.2     # la hoja viva gira para los dos lados
    for lado in (-1, 1):
        zona = {"s": "box", "c": [x, z + lado * (0.15 + fondo / 2)] if ori == "h" else [x + lado * (0.15 + fondo / 2), z],
                "t": [libre, 1, fondo] if ori == "h" else [fondo, 1, libre], "rot": 0}
        g = np.zeros((NZ, NX), bool); huella(zona, g)
        tapan = [k for k, q in quien.items() if (q & g).any()]
        if tapan:
            nom = ", ".join(sorted({f'{S["partes"][k]["m"]}@({S["partes"][k]["c"][0]:.1f},{S["partes"][k]["c"][1]:.1f})' for k in tapan}))
            fallas.append(f"puerta ({x:.1f},{z:.1f}) lado {lado:+d}: la tapa {nom}")
    j, i = celda(x, z)
    if not (llegaA[j, i] or llegaB[j, i]):
        fallas.append(f"puerta ({x:.1f},{z:.1f}): no se puede pasar caminando (falta holgura o algo la cierra)")
# hojas de puerta abiertas que chocan con muebles
for k, p in enumerate(S["partes"]):
    if p.get("tag") != "puerta": continue
    g = np.zeros((NZ, NX), bool); huella(p, g)
    if (g & mueble).any(): fallas.append(f"hoja de puerta en ({p['c'][0]:.1f},{p['c'][1]:.1f}) choca con un mueble al abrirse")

# --- 5. sin habitaciones angostas (v2, pedido del dueño: «habitaciones súper finas, el operador entra directo y sale»)
for f in S["pisos"]:
    if not f.get("n"): continue
    corredor = f["n"].startswith(("Pasillo", "Corredor", "Entrada", "Antesala"))
    minimo = 1.8 if corredor else 2.2
    if min(f["w"], f["d"]) < minimo - 1e-6:
        fallas.append(f"{f['n']}: un tramo mide {min(f['w'], f['d']):.2f} m de ancho (mínimo {minimo} m)")
# --- 6. nada de árboles ni arbustos adentro de la casa
for p in S["partes"]:
    if p["m"] not in ("corteza", "follaje"): continue
    for f in S["pisos"]:
        if f.get("n") and f["x"] <= p["c"][0] <= f["x"] + f["w"] and f["z"] <= p["c"][1] <= f["z"] + f["d"]:
            fallas.append(f"árbol/arbusto adentro de {f['n']} en ({p['c'][0]:.1f},{p['c'][1]:.1f})"); break

# --- rincones encerrados: lugar libre (≥ 1 m²) dentro de un ambiente o de una galería al que no se llega
for nombre_, fs_ in [(f["n"], [f]) for f in S["pisos"] if f.get("n")]:
    g = np.zeros_like(camin)
    for f in fs_: huella({"s": "box", "c": [f["x"] + f["w"] / 2, f["z"] + f["d"] / 2], "t": [f["w"], 1, f["d"]], "rot": 0}, g)
    suelto = g & camin & ~(llegaA | llegaB)
    if suelto.sum() * PASO * PASO >= 1.0:
        fallas.append(f"{nombre_}: {suelto.sum() * PASO * PASO:.1f} m² libres a los que no se llega (muebles que encierran un rincón)")
for gal in S["mina"]["galerias"]:
    for (x, z) in gal["p"]:
        j, i = celda(min(max(x, 0.2), rw - 0.2), min(max(z, 0.2), rd - 0.2))
        if camin[j, i] and not (llegaA[j, i] or llegaB[j, i]): fallas.append(f"mina «{gal['n']}»: el punto ({x:.1f},{z:.1f}) no se alcanza")

# --- 3. cupo por ambiente
def cupo(region):
    libres = list(zip(*np.nonzero(region)))
    puestos = []
    paso = int(round(CIRC / PASO))
    for (j, i) in libres:
        if j % 2 or i % 2: continue
        if all((j - a) ** 2 + (i - b) ** 2 >= paso * paso for (a, b) in puestos): puestos.append((j, i))
    return len(puestos)
informe = []
cats = {}
for f in S["pisos"]:
    if not f.get("n"): continue
    cats.setdefault(f["n"], []).append(f)
for nombre, fs in cats.items():
    reg = np.zeros_like(camin); area = 0.0
    for f in fs:
        g = np.zeros_like(camin); huella({"s": "box", "c": [f["x"] + f["w"] / 2, f["z"] + f["d"] / 2], "t": [f["w"], 1, f["d"]], "rot": 0}, g); reg |= g
        area += f["w"] * f["d"]
    alc = reg & camin & (llegaA | llegaB)
    pasillo = nombre.lower().startswith(("pasillo", "corredor"))
    cat = "grande" if area >= 24 else ("mediano" if area >= 9 else "chico")
    pide = {"grande": 6, "mediano": 4, "chico": 2}[cat]
    c = cupo(alc)
    ok = c >= (2 if pasillo else pide) and alc.any()
    informe.append((nombre, area, cat, c, pide, ok))
    if not alc.any(): fallas.append(f"{nombre}: no se llega caminando")
    elif not ok: fallas.append(f"{nombre} ({cat}, {area:.0f} m²): entran {c}, pide {pide}")
for (nombre, area, cat, c, pide, ok) in sorted(informe, key=lambda r: -r[1]):
    print(f"{'OK ' if ok else 'MAL'} {nombre:26s} {area:6.1f} m²  {cat:8s} entran {c:3d} (pide {pide})")
print()
for x in fallas: print("FALLA:", x)
print(f"\n{len(fallas)} fallas · {len(S['accesos'])} accesos · {len(informe)} ambientes")
if "--imagen" in sys.argv:
    from PIL import Image
    im = np.zeros((NZ, NX, 3), np.uint8); im[:] = (40, 40, 40)
    im[camin] = (90, 90, 90); im[llegaA & camin] = (60, 150, 80); im[llegaB & camin] = (60, 110, 170); im[llegaA & llegaB] = (190, 190, 120)
    im[obst] = (10, 10, 10); im[mueble] = (170, 60, 50)
    Image.fromarray(im[:, :, :]).resize((NX * 2, NZ * 2), 0).save(sys.argv[sys.argv.index("--imagen") + 1])
sys.exit(1 if fallas else 0)
