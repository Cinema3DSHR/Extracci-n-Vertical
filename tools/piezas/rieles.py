"""LOS RIELES DE CADA ARMA LARGA (dueño 29/12/2026: «primero me hace elegir rieles arriba, abajo y a los costados, y luego qué cosa quiero meter en cada riel»). Mide sobre la malla dónde hay
apoyo de verdad para atornillar un tramo de riel y lo anota en data/montajes.json, campo  rl:
  arr [z de adelante, z de atrás]                    todo lo que se puede correr una mira por el riel de arriba, a la altura de riel[0]
  der · izq [y, z del primer lugar, [x, x, null…], 1 = ese costado ya trae dientes de riel]   un lugar por centímetro, de adelante hacia atrás; null = ahí no apoya o algo del arma taparía el haz
  aba [z del primer lugar, [y, y, null…]]
  mano  z de la mano de apoyo sin manopla: lo que va a los costados o abajo tiene que quedar por delante
Con la conversión VEIL el guardamanos es otro: se mide de nuevo y va en kit.rl.
  python3 tools/piezas/rieles.py <carpeta de exportar_armas.tscn>          (montajes.py lo corre solo al terminar)
Qué va en cada riel y con qué reglas: systems/actor/rieles.gd."""
import json, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from laser import rayos
F = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "data", "montajes.json")
PASO, LARGO, ANCHO, HAZ = .010, .040, .014, .024                                   # un lugar por cm · pie del tramo · altura del haz sobre la cara
DZ, DA = [q.ravel() for q in np.meshgrid(np.linspace(-LARGO / 2, LARGO / 2, 7), np.linspace(-ANCHO / 2, ANCHO / 2, 5))]
def apoyo(T, eje, a, z):
    """Dónde apoya el tramo (coordenada hacia afuera, negativa: mira desde ese lado) o None."""
    h = rayos(T, 0, a + DA, z + DZ) if eje == 0 else rayos(T, 1, a + DA, z + DZ); ok = np.isfinite(h)
    if ok.mean() < .85: return None
    s = np.percentile(h[ok], 10); aire = np.mean(np.where(ok, np.clip(h - s, 0, .03), .03))
    return None if aire > .0042 or (h[ok] < s - .006).any() else float(s)
def libre(T, x, y, z):          # nada del arma delante del haz
    q = np.array([0, -.005, .005]); return not (rayos(T, 2, x + np.r_[q, 0, 0], y + np.r_[0, 0, 0, .005, -.005]) < z - LARGO / 2 - .004).any()
def costado(T, s, my, zs):
    """El mejor renglón (altura) de ese costado: el que más lugares tiene, cerca del eje del caño."""
    U = T * [-s, 1, 1]; mejor = None          # ahora ese costado mira hacia −x: los rayos van hacia +x
    for y in np.arange(my - .034, my + .0121, .004):
        L = []
        for z in zs:
            x = apoyo(U, 0, y, z); L.append(None if x is None or -x < .009 or not libre(U, x - HAZ, y, z) else round(-x * s, 4))
        n = sum(v is not None for v in L); v = n - abs(y - my) * 120
        if n and (mejor is None or v > mejor[0]): mejor = (v, float(y), L)
    return mejor
def dientes(U, y, z0, z1):          # ¿el costado ya es un riel? (más de un subibaja de 1 mm por centímetro)
    if z1 - z0 < .03: return 0
    Z = np.arange(z0, z1, .001); h = rayos(U, 0, np.full(len(Z), y), Z); h = h[np.isfinite(h)]; k = 0; ref = h[0]; s = 0
    for v in h:
        if abs(v - ref) > .001: n = 1 if v > ref else -1; k += n != s; s = n; ref = v
    return int(k > (z1 - z0) * 100 * 1.2)
def recorte(L, zs, cerca, minimo):
    """Sólo el tramo seguido que es guardamanos (el más cercano a `cerca`): no el caño pelado, ni el cargador, ni un escalón de más de 5 mm."""
    G = []; ult = None
    for i, v in enumerate(L):
        if v is None or abs(v) < minimo: continue
        if ult is None or i - ult > 2 or abs(L[ult] - v) > .005: G.append([])
        G[-1].append(i); ult = i
    G = [g for g in G if len(g) > 1]
    if not G: return 0, []
    g = min(G, key=lambda g: min(abs(zs[i] - cerca) for i in g) - len(g) * .002); L = [v if i in g else None for i, v in enumerate(L)]; return round(float(zs[g[0]]), 4), L[g[0]:g[-1] + 1]
def medir(T, r, a):
    gz, mz, my = a["grip"][2], a["muzzle"][2], r["boca"][0]; o = {}; cerca = r["lado"][2] if "lado" in r else a["support"][2] - .06
    fin = r["pozo"][2] - r["pozo"][4] - .024 if "pozo" in r and r["pozo"][2] < gz else gz - .13          # hasta el brocal del cargador
    zs = np.arange(mz + LARGO / 2 + .006, max(fin, mz + .05), PASO)
    for q, s in (("der", 1), ("izq", -1)):
        m = costado(T, s, my, zs)
        if m: z0, L = recorte(m[2], zs, cerca, .0125)
        if m and L: o[q] = [round(m[1], 4), z0, L, dientes(T * [-s, 1, 1], m[1], z0, z0 + PASO * (len(L) - 1))]
    L = [apoyo(T, 1, 0.0, z) for z in zs]; L = [None if y is None or y > my - .004 or not libre(T, 0.0, y - HAZ, z) else round(y, 4) for y, z in zip(L, zs)]; z0, L = recorte(L, zs, r["abajo"][1] if "abajo" in r else cerca, -1)
    if L: o["aba"] = [z0, L]
    # arriba: hasta dónde sigue el riel a la misma altura (una mira no se apoya en el aire)
    y = r["riel"][0]; Z = np.arange(mz + .03, r["riel"][2] + .0301, .004); X = np.array([-.006, 0, .006]); h = -rayos(T * [1, -1, 1], 1, np.repeat(X, len(Z)), np.tile(Z, 3)).reshape(3, -1); h = np.where(np.isfinite(h), h, -9).max(0)
    bien = (np.abs(h - y) < .0045) | (h > y + .0045); bien = np.array([bien[max(i - 2, 0):i + 3].any() for i in range(len(bien))])          # los dientes dejan huecos; lo que sobresale es la mira de fábrica, que se va
    c = int(np.argmin(abs(Z - r["mira_z"]))); i = j = c
    while i > 0 and bien[i - 1] and h[i - 1] < y + .05: i -= 1
    while j < len(Z) - 1 and bien[j + 1]: j += 1
    o["arr"] = [round(float(min(Z[i], r["riel"][1])) if r["riel"][3] == 0 else float(Z[i]), 4), round(float(max(Z[j], r["riel"][2])), 4)]
    return o
def pieza(nom, y, z):          # malla de una pieza de assets/piezas puesta en (y, z): triángulos
    import struct
    b = open(os.path.join(os.path.dirname(F), "..", "assets", "piezas", "o_%s.glb" % nom), "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); B = b[28 + n:]; p = j["meshes"][0]["primitives"][0]
    def acc(i, k, t): a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; return np.frombuffer(B, t, a["count"] * k, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, k)
    return acc(p["attributes"]["POSITION"], 3, "<f4").astype(float)[acc(p["indices"], 1, {5123: "<u2", 5125: "<u4"}[j["accessors"][p["indices"]]["componentType"]]).ravel()].reshape(-1, 3, 3) + [0, y, z]
def una(q):
    i, r, a, src = q; T = np.fromfile(os.path.join(src, i + ".bin"), "<f4").reshape(-1, 3, 3).astype(float); o = medir(T, r, a); o["mano"] = round(a["support"][2], 4); k = None
    if "kit" in r:
        c = T.mean(1); fuera = np.zeros(len(T), bool)
        for x in r["kit"].get("saca", []): fuera |= ((c >= x[:3]) & (c <= x[3:])).all(1)
        k = medir(np.concatenate([T[~fuera], pieza("kit_veil", *r["kit"]["va"])]), {**r, **r["kit"]}, a); k["mano"] = o["mano"]; k["arr"] = r["kit"]["riel"][1:3]
    return i, o, k
def todas(R, src):
    from multiprocessing import Pool
    A = json.load(open(os.path.join(src, "armas.json"))); L = [(i, r, A[i], src) for i, r in R.items() if i in A and not (A[i]["pistola"] or A[i]["clase"] == "pistol" or i.startswith("revolver"))]
    with Pool(4) as p:
        for i, o, k in p.imap_unordered(una, L):
            R[i]["rl"] = o; n = lambda q: sum(v is not None for v in o[q][2 if q != "aba" else 1]) if q in o else 0
            if k: R[i]["kit"]["rl"] = k; print("   con la conversión:", {q: (v if q in ("arr", "mano") else [v[0], v[1], len(v[-2] if q != "aba" else v[-1])]) for q, v in k.items()})
            print("%-15s %-8s der %2d%s izq %2d%s abajo %2d  arriba %4.0f mm (%+.3f…%+.3f, mira %+.3f)  mano %+.3f" % (i, A[i]["clase"], n("der"), "r" if "der" in o and o["der"][3] else " ", n("izq"), "r" if "izq" in o and o["izq"][3] else " ", n("aba"), (o["arr"][1] - o["arr"][0]) * 1000, *o["arr"], R[i]["mira_z"], o["mano"]))
if __name__ == "__main__": R = json.load(open(F)); todas(R, sys.argv[1]); json.dump(R, open(sys.argv[2] if len(sys.argv) > 2 else F, "w"), separators=(",", ":"))
