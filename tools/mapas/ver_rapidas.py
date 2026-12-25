"""QUÉ SE VE DESDE DÓNDE en los mapas de partidas rápidas (represa, petrolera, tren, barco, hospital, contenedores y «lab» = LAB-02).

Son mapas quietos: qué piezas se pueden ver desde cada lugar no cambia nunca, así que se calcula una vez acá y el juego sólo lo consulta
(systems/map/ver_celdas.gd). Se tiran rayos (Embree) contra la misma geometría que arma el juego (geometria.gd) desde todos los lugares donde puede
estar la cámara: a hasta 3,2 m de cada punto pisable, sin atravesar lo que la frena, a cualquier altura y mirando a todos lados.

  1. contar y recortar: los triángulos que NO se ven desde ningún lado (caras apoyadas en el piso, espaldas de muebles, atrás del paisaje…) se sacan del .bin.
  2. celdas: por cada celda (0,5 × 0,5 × 1 m) donde puede estar la cámara, la lista de piezas que se ven → h/ve<variante>[_<tamaño>].bin.

  pip install --target <dir> embreex ; PYTHONPATH=<dir> python3 tools/mapas/ver_rapidas.py <id|lab> [contar] [recortar] [celdas] [--trabajo carpeta]
Después de hornear de nuevo un mapa (preparar.py) hay que volver a correr las dos cosas, en ese orden. Prueba: tests/visibles_rapidas.tscn."""
import gzip, json, os, struct, subprocess, sys, time
import numpy as np
from concurrent.futures import ProcessPoolExecutor
from embreex import rtcore_scene as rs
from embreex.mesh_construction import TriangleMesh

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
LARGO = 120.0                       # m que se repite el paisaje del tren (mapa.json «marcha.largo»)
RADIO = 3.2                         # hasta dónde se aleja la cámara del operador (2,4 m más el hombro, la inclinación y el paso lateral)
CELDA = np.array([float(x) for x in os.environ.get("CELDA", "0.5,1,0.5").split(",")])   # m
MARGEN = float(os.environ.get("MARGEN", "0.1"))   # la lista de una celda vale también este poco por fuera
NR = 1500                           # rayos por lugar de cámara
PROC = int(os.environ.get("PROC", "3"))


def dir_h(id): return f"{RAIZ}/assets/laboratorio/horneado/" if id == "lab" else f"{RAIZ}/assets/mapas/{id}/h/"


def variantes(id): return ["_5", "_7", "_9", "_11"] if id == "tren" else [""]


def nav_de(id, var): return json.load(open(f"{RAIZ}/data/maps/lab_nav.json" if id == "lab" else f"{RAIZ}/assets/mapas/{id}/nav{var}.json"))


def mapa_de(id, var): return json.load(open(f"{RAIZ}/data/maps/laboratorio.json" if id == "lab" else f"{RAIZ}/assets/mapas/{id}/mapa{var}.json"))


def malla_de(nom): return nom[5:] if nom.startswith("Zona_") else nom[2:].rsplit("_", 1)[0]


def sacar(id, var, tam, trab):
    out = f"{trab}/{id}{var}_{tam or 'todo'}"
    r = subprocess.run(["godot", "--headless", "--path", RAIZ, "-s", "tools/mapas/geometria.gd", "--", id, var or "-", tam or "-", out], capture_output=True, text=True, timeout=120)
    assert "LISTO" in r.stdout, r.stdout[-800:] + r.stderr[-800:]
    return out


def escena(t):
    s = rs.EmbreeScene(); TriangleMesh(s, t.astype(np.float32)); return s


class Mapa:
    """la geometría de una variante: S0 lo quieto, S1 el paisaje que se mueve (tren), CC lo que frena a la cámara"""
    def __init__(s, base, id, var, tam):
        J = json.load(open(base + ".json")); B = np.fromfile(base + ".bin", "<f4").reshape(-1, 3); o = 0
        s.nom = []; T = []; pi = []; mov = []; C = []; s.partes = []
        for e in J:
            v = B[o:o + e["v"]].reshape(-1, 3, 3); o += e["v"]
            if e["t"] == "choque":
                if e["capa"] in (1, 16): C.append(v)
            elif e["nom"] != "Cielo" and not e["trans"]:
                if e["nom"] not in s.nom: s.nom.append(e["nom"])
                T.append(v); pi.append(np.full(len(v), s.nom.index(e["nom"]))); mov.append(np.full(len(v), e["padre"] == "Paisaje"))
        s.T = np.concatenate(T); s.pi = np.concatenate(pi); mov = np.concatenate(mov); s.NP = len(s.nom)
        s.q = np.flatnonzero(~mov); s.m = np.flatnonzero(mov); s.mov = mov
        s.S0 = escena(s.T[s.q]); s.S1 = escena(s.T[s.m]) if len(s.m) else None; s.CC = escena(np.concatenate(C))
        s.N = np.cross(s.T[:, 1] - s.T[:, 0], s.T[:, 2] - s.T[:, 0]); s.N /= np.linalg.norm(s.N, axis=1)[:, None] + 1e-12
        P = np.array(nav_de(id, var)["p"], float).reshape(-1, 3); d = mapa_de(id, var)
        if tam:
            r = d["tamanos"][tam]["rect"]; P = P[(P[:, 0] > r[0] - 1) & (P[:, 0] < r[2] + 1) & (P[:, 2] > r[1] - 1) & (P[:, 2] < r[3] + 1)]
        X = [P]
        for c in d.get("caidas", []):                          # por el aire, cayendo de un borde
            a = c["rect"]; g = np.random.default_rng(3); X.append(np.c_[g.uniform(a[0], a[2], 60), g.uniform(0, c["y"], 60), g.uniform(a[1], a[3], 60)])
        s.P = np.concatenate(X)

    def camaras(s, rg, p):
        n = len(p); z = np.zeros(n); a = p + np.c_[z, rg.uniform(.3, 1.8, n), z]
        def corta(a, b, m):
            d = b - a; l = np.linalg.norm(d, axis=1) + 1e-6; u = (d / l[:, None]).astype(np.float32)
            t = s.CC.run(a.astype(np.float32), u, query="DISTANCE"); return a + u * np.minimum(l, np.maximum(t - m, 0))[:, None]
        b = corta(a, a + np.c_[rg.uniform(-.45, .45, n), z, rg.uniform(-.45, .45, n)], .2)
        d = rg.normal(size=(n, 3)); d /= np.linalg.norm(d, axis=1)[:, None]; d[:, 1] *= .8
        return corta(b, b + d * (RADIO * rg.random(n) ** .8)[:, None], .1).astype(np.float32)

    def ver(s, o, d, off=None):
        """el triángulo que se ve (−1 = cielo) y a qué distancia; `off` = cuánto corrió el paisaje"""
        a = s.S0.run(o, d, query="INTERSECT", output=1); pa = a["primID"]; ta = np.where(pa >= 0, a["tfar"], 1e9)
        r = np.where(pa >= 0, s.q[pa], -1)
        if s.S1 is None: return r, ta
        o2 = o.copy(); o2[:, 0] += off; b = s.S1.run(o2, d, query="INTERSECT", output=1); pb = b["primID"]; tb = np.where(pb >= 0, b["tfar"], 1e9)
        return np.where(ta <= tb, r, np.where(pb >= 0, s.m[pb], -1)), np.minimum(ta, tb)

    def panorama(s, rg, c):
        """todo lo que se ve alrededor de cada cámara: índice de cámara y triángulo de cada rayo"""
        o = np.repeat(c, NR, 0); d = rg.normal(size=(len(o), 3)); d = (d / np.linalg.norm(d, axis=1)[:, None]).astype(np.float32)
        return s.ver(o, d, rg.uniform(0, LARGO, len(o)).astype(np.float32))[0]

    def hacia(s, rg, c, tri):
        """¿desde c se ve un punto al azar de ese triángulo? (o el de otra cara pegada a la suya, en el mismo plano)"""
        u = rg.random((len(tri), 2)); f = u.sum(1) > 1; u[f] = 1 - u[f]; t = s.T[tri]
        q = t[:, 0] + (t[:, 1] - t[:, 0]) * u[:, :1] + (t[:, 2] - t[:, 0]) * u[:, 1:]
        off = rg.uniform(0, LARGO, len(tri)); mv = s.mov[tri]; q[mv, 0] -= off[mv]
        d = q - c; l = np.linalg.norm(d, axis=1) + 1e-6
        r, h = s.ver(c.astype(np.float32), (d / l[:, None]).astype(np.float32), off.astype(np.float32))
        w = q - s.T[r, 0]; w[mv, 0] += off[mv]; pl = np.abs((s.N[r] * w).sum(1)) < .002                        # otra cara en el mismo plano
        return (r == tri) | ((r >= 0) & (h >= l - 0.003 - l * 1e-5) & (np.abs((s.N[r] * s.N[tri]).sum(1)) > .999) & pl)


_M = None
def _abre(*a):
    global _M
    _M = Mapa(*a)


def _t_vistos(sem):
    M = _M; rg = np.random.default_rng(sem); v = np.zeros(len(M.T), bool)
    for _ in range(12):
        c = M.camaras(rg, M.P)
        for k in range(0, len(c), 1000):
            t = M.panorama(rg, c[k:k + 1000]); v[t[t >= 0]] = True
    return v


def _t_dirigidos(a):
    """los que nadie vio al azar: 2.400 intentos por triángulo, la mitad desde los lugares más cercanos"""
    tri, sem = a; M = _M; rg = np.random.default_rng(sem); pool = np.concatenate([M.camaras(rg, M.P) for _ in range(8)]); v = np.zeros(len(tri), int); cen = M.T[tri].mean(1)
    for ronda in range(24):
        f = np.flatnonzero(v < 4)
        if not len(f): break
        for k in range(0, len(f), 500):
            g = f[k:k + 500]
            if ronda % 2:
                sub = pool[rg.integers(len(pool), size=6000)]; dd = ((cen[g][:, None] - sub[None]) ** 2).sum(2); ce = sub[np.argpartition(dd, 100, 1)[:, :100]].reshape(-1, 3)
            else: ce = pool[rg.integers(len(pool), size=len(g) * 100)]
            v[g] += M.hacia(rg, ce, np.repeat(tri[g], 100)).reshape(-1, 100).sum(1)
    return v


def contar(id, trab):
    """qué triángulos no se ven nunca → <trabajo>/<id>_marcas.json; no toca nada"""
    marcas = {}; area = {}
    for var in variantes(id):
        a = (sacar(id, var, "", trab), id, var, "")
        with ProcessPoolExecutor(PROC, initializer=_abre, initargs=a) as ex:
            v = np.any(list(ex.map(_t_vistos, range(PROC))), axis=0); n0 = (~v).sum()
            tri = np.flatnonzero(~v); tr = np.array_split(tri, PROC); w = np.concatenate(list(ex.map(_t_dirigidos, [(x, 50 + i) for i, x in enumerate(tr)]))); v[tri] = w > 0; print("aciertos 0/1/2/3/4+:", np.bincount(np.minimum(w, 4), minlength=5))
        _abre(*a); M = _M; ar = np.linalg.norm(np.cross(M.T[:, 1] - M.T[:, 0], M.T[:, 2] - M.T[:, 0]), axis=1) / 2
        print(f"{id}{var}: {len(v)} triángulos, nunca se ven {(~v).sum()} (al azar quedaban {n0})", flush=True)
        for i, n in enumerate(M.nom):
            if n.startswith(("P_", "Zona_")):
                q = v[M.pi == i]; m = malla_de(n); marcas[m] = marcas[m] | q if m in marcas else q; area[m] = ar[M.pi == i]
    print("m² horneados %.0f, de los que nunca se ven %.0f" % (sum(a.sum() for a in area.values()), sum(a[~marcas[m]].sum() for m, a in area.items())))
    json.dump({m: "".join("1" if x else "0" for x in q) for m, q in marcas.items()}, open(f"{trab}/{id}_marcas.json", "w"))
    np.savez(f"{trab}/{id}_areas.npz", **{m: np.c_[area[m], marcas[m]] for m in area})


def recortar(id, trab):
    marcas = json.load(open(f"{trab}/{id}_marcas.json"))
    r = subprocess.run(["godot", "--headless", "--path", RAIZ, "-s", "tools/mapas/geometria.gd", "--", "recortar", dir_h(id), f"{trab}/{id}_marcas.json", f"{trab}/{id}_cambia.json"], capture_output=True, text=True, timeout=300)
    cam = json.load(open(f"{trab}/{id}_cambia.json")); f = dir_h(id) + "indice.json"; I = json.load(open(f))
    assert set(cam) == set(marcas), r.stdout[-500:] + r.stderr[-500:]
    print("mallas: %d → %d triángulos" % (sum(len(q) for q in marcas.values()), sum(q.count("1") for q in marcas.values())))
    for m, c in cam.items():
        I[m]["bytes"] = int(c["bytes"]); I[m]["tri"] = int(c["tri"])
        if "cortes" in I[m]: I[m]["cortes"] = [int(x) for x in c["cortes"]]
    json.dump(I, open(f, "w"), ensure_ascii=False, separators=(",", ":"))


def _c_azar(a):
    """vistas desde lugares al azar → (celda, pieza)"""
    sem, o, dim, n = a; M = _M; rg = np.random.default_rng(1000 + sem); W = M.NP + 1; V = np.zeros((int(np.prod(dim)), W), bool); G = []; ex = [0, 0, 0]
    ntri = np.append(np.bincount(M.pi, minlength=M.NP), 0)
    for _ in range(n):
        c = M.camaras(rg, M.P); c = c[rg.permutation(len(c))]
        for k in range(0, len(c), 1000):
            cc = c[k:k + 1000]; t = M.panorama(rg, cc); q = np.where(t >= 0, M.pi[t], M.NP); U = np.zeros((len(cc), W), bool); U[np.repeat(np.arange(len(cc)), NR), q] = True
            ex[0] += len(cc); ex[1] += U[:, :-1].sum(); ex[2] += (U @ ntri).sum()
            for dx in (-MARGEN, MARGEN):
                for dy in (-MARGEN, MARGEN):
                    for dz in (-MARGEN, MARGEN):
                        i = celda(cc + np.array([dx, dy, dz]), o, dim); np.logical_or.at(V, i, U)
        G.append(c)
    return V, np.concatenate(G), ex


def celda(c, o, dim):
    q = np.clip(np.floor((c - o) / CELDA).astype(int), 0, np.array(dim) - 1); return q[:, 0] + dim[0] * (q[:, 1] + dim[1] * q[:, 2])


def _c_dirigido(a):
    """las piezas que una celda todavía no tiene: 400 rayos apuntados a cada una"""
    cel, V, c, o, dim, vivos, sem = a; M = _M; rg = np.random.default_rng(5000 + sem); ar = np.linalg.norm(np.cross(M.T[:, 1] - M.T[:, 0], M.T[:, 2] - M.T[:, 0]), axis=1)
    i = celda(c, o, dim); orden = np.argsort(i); i = i[orden]; c = c[orden]; ini = np.searchsorted(i, cel); fin = np.searchsorted(i, cel, "right"); V = V.copy()
    porp = [np.flatnonzero(M.pi == p) for p in range(M.NP)]; acum = [np.cumsum(np.sqrt(ar[x])) for x in porp]
    for ronda in range(4):
        for p in range(M.NP):
            f = np.flatnonzero(~V[:, p] & (fin > ini)); N = 100
            for k in range(0, len(f), 3000):
                g = f[k:k + 3000]; a_, b_ = np.repeat(ini[g], N), np.repeat(fin[g], N); cc = c[a_ + (rg.random(len(a_)) * (b_ - a_)).astype(int)]
                t = porp[p][np.minimum(np.searchsorted(acum[p], rg.random(len(cc)) * acum[p][-1]), len(porp[p]) - 1)]
                V[g, p] |= M.hacia(rg, cc, t).reshape(-1, N).any(1)
    return V


def celdas(id, trab):
    for var in variantes(id):
        for tam in [""] + (list(mapa_de(id, var).get("tamanos", {})) if id != "lab" else []):
            t0 = time.time(); a = (sacar(id, var, tam, trab), id, var, tam); _abre(*a); M = _M
            o = np.floor(M.P.min(0) - [4, 1, 4]); dim = [int(x) for x in np.ceil((np.ceil(M.P.max(0) + [4, 5, 4]) - o) / CELDA)]
            with ProcessPoolExecutor(PROC, initializer=_abre, initargs=a) as ex:
                n = int(max(90, 300000 / len(M.P)) / PROC); R = list(ex.map(_c_azar, [(i, o, dim, n) for i in range(PROC)])); V = np.any([r[0] for r in R], axis=0); c = np.concatenate([r[1] for r in R]); e = np.sum([r[2] for r in R], axis=0)
                cel = np.flatnonzero(V.any(1)); c = c[::2]; tr = np.array_split(cel, PROC * 4)
                V2 = np.concatenate(list(ex.map(_c_dirigido, [(x, V[x], c, o, dim, None, i) for i, x in enumerate(tr)])))
            ntri = np.append(np.bincount(M.pi, minlength=M.NP), 0); peso = np.bincount(celda(c, o, dim), minlength=len(V))[cel]
            js, inv = np.unique(V2, axis=0, return_inverse=True); G = np.zeros(len(V), "<u2"); G[cel] = inv.reshape(-1) + 1; assert len(js) < 65535
            cab = json.dumps({"n": M.nom + ["Cielo"], "o": o.tolist(), "c": CELDA.tolist(), "d": dim, "j": len(js)}).encode(); cab += b" " * (-len(cab) % 4)
            raw = struct.pack("<I", len(cab)) + cab + G.tobytes() + np.packbits(js, axis=1, bitorder="little").tobytes()
            f = dir_h(id) + f"ve{var}{'_' + tam if tam else ''}.bin"; open(f, "wb").write(struct.pack("<I", len(raw)) + gzip.compress(raw, 9, mtime=0))
            print(f"{id}{var} {tam or 'completo'}: {len(M.T)} triángulos en {M.NP} piezas · desde un lugar se ven {e[1] / e[0]:.1f} piezas ({e[2] / e[0]:.0f} tri); la celda dibuja {(V2[:, :-1].sum(1) * peso).sum() / peso.sum():.1f} ({((V2 @ ntri) * peso).sum() / peso.sum():.0f} tri) · {len(cel)} celdas, {len(js)} listas, los rayos apuntados sumaron {(V2.sum() - V[cel].sum()) / len(cel):.2f} por celda · {os.path.getsize(f) // 1024} KB · {time.time() - t0:.0f} s", flush=True)
            if var == variantes(id)[-1] and not tam: pass


if __name__ == "__main__":
    ar = sys.argv[1:]; trab = ar[ar.index("--trabajo") + 1] if "--trabajo" in ar else "/tmp/ver_rapidas"; os.makedirs(trab, exist_ok=True)
    if "contar" in ar: contar(ar[0], trab)
    if "recortar" in ar: recortar(ar[0], trab)
    if "celdas" in ar: celdas(ar[0], trab)
