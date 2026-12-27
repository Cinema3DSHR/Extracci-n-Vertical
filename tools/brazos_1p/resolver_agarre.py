"""AGARRE DE 1.ª PERSONA: apoya la mano nueva (guante de crear_brazos.py) en cada arma con COLISIÓN: nada del guante adentro del arma, palma y dedos tocando.
  blender -b --python resolver_agarre.py -- <carpeta de crear_brazos> <carpeta de exportar_armas> <salida.json> [i/n | arma arma …]
Cómo: alrededor de cada empuñadura se arma un campo de distancias (rejilla de 2,5 mm, negativo = adentro del arma) y se busca la mano ENTERA a la vez
(posición, giro y todas las falanges) probando cientos de poses por vuelta y quedándose con las mejores (entropía cruzada, semilla fija: siempre da lo mismo).
Por arma y mano: «xf» = transform del hueso Mano en el espacio del arma (12 números, filas de la base y origen) y «d» = giros por hueso en grados
[flexión (eje X del hueso), costado (eje Z)]. La mano izquierda se resuelve ESPEJADA (el arma se espeja en X y la mano es la derecha): el juego dibuja
el brazo izquierdo como el derecho en un espejo, así que los números se usan tal cual. Lo mismo sirve para el cambio de hombro.
Medidas de control: «palma» = hueco medio entre palma y arma (mm), «mete» = lo más hundido del guante (mm), «toca» = dedos que hacen contacto."""
import sys, json, math, os, time
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
ARG = sys.argv[sys.argv.index("--") + 1:]
BR, AR, SAL = ARG[:3]
AQUI = os.path.dirname(os.path.abspath(__file__))
E = np.load(BR + "/esqueleto.npz"); G = np.load(BR + "/uv_guante.npz")
NOM = [str(x) for x in E["nombres"]]; I = {n: i for i, n in enumerate(NOM)}; PAD = E["padre"]; M0 = E["M"]; W = E["P"]; V = G["V"]
DEDOS = ["Pulgar", "Indice", "Mayor", "Anular", "Menique"]
norm = lambda a: np.asarray(a, float) / max(np.linalg.norm(a), 1e-12)
INV0 = np.linalg.inv(E["MV"] if "MV" in E.files else M0); LOC0 = np.array([M0[i] if PAD[i] < 0 else np.linalg.inv(M0[PAD[i]]) @ M0[i] for i in range(len(NOM))])
MANO = I["Mano"]
VH = np.c_[V, np.ones(len(V))]
dom = W.argmax(1)
rad = math.radians
def rx(a): c, s = math.cos(a), math.sin(a); m = np.eye(4); m[1:3, 1:3] = [[c, -s], [s, c]]; return m
def ry(a): c, s = math.cos(a), math.sin(a); m = np.eye(4); m[0, 0] = c; m[0, 2] = s; m[2, 0] = -s; m[2, 2] = c; return m
def rz(a): c, s = math.cos(a), math.sin(a); m = np.eye(4); m[:2, :2] = [[c, -s], [s, c]]; return m
def rot(eje, a):
    eje = norm(eje); K = np.array([[0, -eje[2], eje[1]], [eje[2], 0, -eje[0]], [-eje[1], eje[0], 0]]); return np.eye(3) + math.sin(a) * K + (1 - math.cos(a)) * K @ K

# ---- lo que hay que saber de la mano, en el espacio del hueso Mano
Rm = M0[MANO][:3, :3]; Om = M0[MANO][:3, 3]; aM = lambda p: (np.asarray(p) - Om) @ Rm
k2, k3, k4, k5 = E["nudillos"]
largo = norm(k3 - Om); lat = k2 - k5; lat = norm(lat - largo * (lat @ largo)); dorso = Rm[:, 2]; dorso = norm(dorso - largo * (dorso @ largo))
Fm, Pm = Rm.T @ largo, Rm.T @ -dorso                                   # dedos y palma, locales
Lm = np.cross(Pm, Fm); Lm = Lm if Lm @ (Rm.T @ lat) > 0 else -Lm        # hacia el índice
VM = (V - Om) @ Rm
palma = (dom == MANO) & (G["DV"] < -0.35) & (G["X"] > 0.12) & (G["X"] < 1.02)
palma_i = np.nonzero(palma)[0][::4]
_t = BVHTree.FromPolygons([tuple(p) for p in V], [tuple(int(i) for i in f) for f in G["F"]])
# horqueta: el fondo del valle de piel entre el pulgar y el índice (medido en el guante: 4 cm detrás de los nudillos, al costado del índice)
_c = (VM - aM(k3)); _f, _p, _l = _c @ Fm, _c @ Pm, _c @ Lm
horq = E["horq"] if "horq" in E.files else V[(_l > 0.045) & (_l < 0.054) & (_p > 0.003) & (_p < 0.020) & (_f > -0.055) & (_f < 0.0)].mean(0)
HORQ = aM(horq)                                                        # horqueta pulgar-índice (apoya arriba y atrás en la empuñadura)
PC = VM[palma_i].mean(0)
cen_p = VM[palma][(G["X"][palma] > 0.45) & (G["X"][palma] < 0.85)].mean(0)

# abducción que junta los dedos (en reposo están abiertos)
JUNTA = {}
for d, ang in (("Indice", 3.0), ("Mayor", 0.0), ("Anular", -2.0), ("Menique", -5.0)):
    b = I[d + "1"]; e = Rm.T @ M0[b][:3, 1]; e = e - Pm * (e @ Pm); act = math.degrees(math.atan2(e @ Lm, e @ Fm))
    mejor = min((abs(ang - math.degrees(math.atan2(v @ Lm, v @ Fm))), a) for a in np.arange(-35, 35.1, 1.0) for v in [(lambda u: u - Pm * (u @ Pm))(Rm.T @ (M0[b][:3, :3] @ rz(rad(a))[:3, 1]))])
    JUNTA[d] = mejor[1]
_dirs = np.random.default_rng(4).normal(size=(14, 3)); _dirs /= np.linalg.norm(_dirs, axis=1, keepdims=True)
def orientar(id, T):
    """Caras hacia afuera y sin las de adentro: varios modelos traen piezas dadas vuelta o tapadas y ahí «adentro / afuera» salía al revés.
    De cada lado de la cara se tiran rayos: el lado de afuera es el que ve más cielo; si ninguno ve nada, la cara está enterrada y no cuenta."""
    f = "%s/%s_ok.npy" % (AR, id)
    if os.path.exists(f): return np.load(f)
    b = BVHTree.FromPolygons([tuple(p) for p in T.reshape(-1, 3)], [(3 * i, 3 * i + 1, 3 * i + 2) for i in range(len(T))])
    n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); a = np.linalg.norm(n, axis=1); T = T[a > 1e-10]; n = n[a > 1e-10] / a[a > 1e-10][:, None]; c = T.mean(1); r = []
    for t, m, q in zip(T, n, c):
        v = [0, 0]
        for k, sg in enumerate((1, -1)):
            o = Vector(q + m * sg * 0.0004)
            for d in _dirs:
                e = d if (d @ m) * sg > 0 else -d
                if b.ray_cast(o, Vector(e), 1.2)[0] is None: v[k] += 1
        if v[0] + v[1] == 0: continue
        r.append(t if v[0] >= v[1] else t[[0, 2, 1]])
    r = np.array(r); np.save(f, r); return r

def _opuesto():
    """Giros del pulgar que lo ponen en C: hacia el lado de la palma y adelante (la empuñadura entra entre el pulgar y la palma)."""
    meta = norm(Pm * 0.80 + Fm * 0.62 + np.cross(Pm, Fm) * 0.0); mej = (9, None)
    for a in range(-40, 61, 4):
        for b in range(-50, 51, 4):
            R1 = LOC0[I["Pulgar1"]] @ rx(rad(a)) @ rz(rad(b)); R2 = R1 @ LOC0[I["Pulgar2"]] @ rx(rad(8)); R3 = R2 @ LOC0[I["Pulgar3"]] @ rx(rad(10))
            c = np.linalg.norm(norm(R2[:3, 1] + R3[:3, 1]) - meta) + 0.0012 * (abs(a) + abs(b))
            if c < mej[0]: mej = (c, (a, b))
    return mej[1]

class Arma:
    def __init__(s, tri):
        s.T = tri; s.b = BVHTree.FromPolygons([tuple(p) for p in tri.reshape(-1, 3)], [(3 * i, 3 * i + 1, 3 * i + 2) for i in range(len(tri))])
        ar = np.linalg.norm(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]), axis=1); rng = np.random.default_rng(0)
        i = rng.choice(len(tri), 50000, p=ar / ar.sum()); r = rng.random((50000, 2)); m = r.sum(1) > 1; r[m] = 1 - r[m]
        s.P = tri[i, 0] + (tri[i, 1] - tri[i, 0]) * r[:, :1] + (tri[i, 2] - tri[i, 0]) * r[:, 1:]
    def corte(s, y, z0, alto=0.003, r=0.075, xm=0.03):
        """Extensión en z del pedazo de arma que contiene z0 a la altura y (separado por huecos de más de 9 mm)."""
        q = s.P[(np.abs(s.P[:, 1] - y) < alto) & (np.abs(s.P[:, 2] - z0) < r) & (np.abs(s.P[:, 0]) < xm)]
        if len(q) < 12: return None
        z = np.sort(q[:, 2]); c = np.split(z, np.nonzero(np.diff(z) > 0.009)[0] + 1); c = min(c, key=lambda k: 0 if k[0] - .004 <= z0 <= k[-1] + .004 else min(abs(k[0] - z0), abs(k[-1] - z0)))
        m = (q[:, 2] >= c[0]) & (q[:, 2] <= c[-1]); return c[0], c[-1], q[m, 0].min(), q[m, 0].max()

def pose(xf, d):
    """Transform de cada hueso (espacio del arma) con la mano en xf y los giros d = {hueso: (flexión, costado)}."""
    M = np.empty_like(M0); M[MANO] = xf
    for i in (I["Antebrazo2"], I["Antebrazo1"], I["Brazo"]): M[i] = xf @ np.linalg.inv(M0[MANO]) @ M0[i]
    for i in range(MANO + 1, len(NOM)):
        a = d.get(NOM[i], (0, 0)); M[i] = M[PAD[i]] @ LOC0[i] @ rx(rad(a[0])) @ rz(rad(a[1]))
    return M
def piel(M, idx):
    S = M @ INV0; return np.einsum("ij,ijk->ik", W[idx], np.einsum("bkl,il->ibk", S, VH[idx])[..., :3])

OPU = _opuesto()
def marco(f, p):
    """Base del hueso Mano con los dedos hacia f y la palma mirando a p."""
    f = norm(f); p = norm(np.asarray(p) - f * (np.asarray(p) @ f)); l = np.cross(p, f); l0 = np.cross(Pm, Fm)
    return np.stack([f, p, l], 1) @ np.stack([Fm, Pm, l0], 1).T
def xf_de(B, local, mundo):
    m = np.eye(4); m[:3, :3] = B; m[:3, 3] = np.asarray(mundo) - B @ local; return m

def gatillo(A, y, z):
    """Dónde está la cola del disparador: una lámina fina y suelta (con aire adelante y atrás) delante de la empuñadura."""
    v = []
    for h in np.arange(y - 0.034, y + 0.026, 0.002):
        q = A.P[(np.abs(A.P[:, 1] - h) < 0.0015) & (A.P[:, 2] < z + 0.01) & (A.P[:, 2] > z - 0.085) & (np.abs(A.P[:, 0]) < 0.03)]
        if len(q) < 6: continue
        o = np.argsort(q[:, 2]); c = np.split(q[o], np.nonzero(np.diff(q[o, 2]) > 0.0045)[0] + 1)
        for k in c[1:-1] if len(c) > 2 else []:
            if np.ptp(k[:, 2]) < 0.017 and np.abs(k[:, 0]).max() < 0.0075: v.append((h, k[:, 2].min()))
    if len(v) < 3: return np.array([0, y - 0.010, z - 0.030])
    v = np.array(v); m = np.median(v[:, 1]); v = v[np.abs(v[:, 1] - m) < 0.012]; return np.array([0, np.median(v[:, 0]), np.median(v[:, 1])])

def recta(A, y0, y1, z0):
    """Empuñadura entre las alturas y0 (arriba) y y1: recta del lomo (z atrás), del frente y medio ancho."""
    q = [(y, A.corte(y, z0 + (y0 - y) * 0.25)) for y in np.linspace(y0, y1, 9)]
    q = [(y, c) for y, c in q if c is not None and c[1] - c[0] < 0.085]
    if len(q) < 3: return None
    y = np.array([a for a, _ in q]); c = np.array([b for _, b in q]); m = slice(1, max(len(q) - 1, 3))
    at = np.polyfit(y[m], c[m, 1], 1); ad = np.polyfit(y[m], c[m, 0], 1); return at, ad, float(np.median(c[:, 3] - c[:, 2]) / 2), y[0], y[-1]

def seccion(A, z, y):
    q = A.P[(np.abs(A.P[:, 2] - z) < 0.022)]
    if len(q) < 40: return None
    # sólo el guardamanos: lo que rodea al marcador, sin miras ni bípode
    q = q[(np.abs(q[:, 0]) < 0.045) & (q[:, 1] < y + 0.07) & (q[:, 1] > y - 0.05)]
    return q[:, 0].min(), q[:, 0].max(), q[:, 1].min(), q[:, 1].max()


# ---- muestras de piel: todo lo que no puede entrar al arma, y las yemas / palma / horqueta que tienen que tocarla
_mano = np.isin(dom, np.arange(MANO, len(NOM))) & (G["X"] > -0.15); _rng = np.random.default_rng(7)
def _parejo(c, paso):
    """Puntos separados al menos «paso» (reparto parejo)."""
    c = _rng.permutation(c); q = []
    for i in c:
        if not q or np.min(np.linalg.norm(V[q] - V[i], axis=1)) > paso: q.append(i)
    return np.array(q)
S_TODO = _parejo(np.nonzero(_mano)[0], 0.0062)
S_PALMA = _parejo(np.nonzero(palma)[0], 0.007); S_HORQ = _parejo(np.nonzero((np.linalg.norm(VM - HORQ, axis=1) < 0.013) & _mano)[0], 0.004)
S_YEMA = {d + str(k): _parejo(np.nonzero((dom == I[d + str(k)]) & (G["DV"] < -0.45))[0], 0.004)[:14] for d in DEDOS for k in (1, 2, 3)}
IDX = np.r_[S_TODO, S_PALMA, S_HORQ, np.concatenate(list(S_YEMA.values()))]; _o = 0; REB = {}
for n_, q_ in [("todo", S_TODO), ("palma", S_PALMA), ("horq", S_HORQ)] + list(S_YEMA.items()): REB[n_] = slice(_o, _o + len(q_)); _o += len(q_)
DE = {d: np.nonzero(np.isin(dom[S_TODO], [I[d + str(k)] for k in (1, 2, 3)]))[0] for d in DEDOS}
top = np.argsort(-W, axis=1)[:, :3]; tw = np.take_along_axis(W, top, 1); tw /= tw.sum(1, keepdims=True)
# centro y radio de cada falange (para que un dedo no se meta en otro)
CEN = {}
for d in DEDOS:
    for k in (1, 2, 3):
        b_ = I[d + str(k)]; v_ = V[dom == b_] @ INV0[b_][:3, :3].T + INV0[b_][:3, 3]; y0_, y1_ = np.percentile(v_[:, 1], [15, 85]); ce = v_[:, [0, 2]].mean(0)
        CEN[d + str(k)] = (b_, np.array([[ce[0], y, ce[1]] for y in (y0_, (y0_ + y1_) / 2, y1_)]), float(np.median(np.linalg.norm(v_[:, [0, 2]] - ce, axis=1))))

PASO = 0.0025; LEJOS = 0.03
class Campo:
    """Distancia con signo del arma en una rejilla. El signo sale de cinco rayos: adentro = la mayoría pega primero en el revés de una cara."""
    def __init__(s, T, lo, hi, id=None):
        s.lo = np.asarray(lo, float); s.n = np.ceil((np.asarray(hi) - s.lo) / PASO).astype(int) + 1
        fn = id and "%s/%s_campo.npz" % (AR, id)
        if fn and os.path.exists(fn):
            z = np.load(fn)
            if (z["lo"] == s.lo).all() and (z["n"] == s.n).all(): s.g = z["g"]; return
        b = BVHTree.FromPolygons([tuple(p) for p in T.reshape(-1, 3)], [(3 * i, 3 * i + 1, 3 * i + 2) for i in range(len(T))])
        g = np.full(s.n, LEJOS, np.float32); dirs = [Vector(norm(q)) for q in ((.3, .9, .2), (-.8, .25, .5), (.75, -.3, -.55), (.1, -.95, .25), (-.2, .15, -.95))]
        # sólo cerca de la malla: bloques de 4 celdas con algo a menos de su diagonal
        K = 4
        for i in range(0, s.n[0], K):
            for j in range(0, s.n[1], K):
                for k in range(0, s.n[2], K):
                    if b.find_nearest(Vector(s.lo + (np.array([i, j, k]) + 1.5) * PASO), LEJOS + 0.007)[0] is None: continue
                    for x in range(i, min(i + K, s.n[0])):
                        for y in range(j, min(j + K, s.n[1])):
                            for z in range(k, min(k + K, s.n[2])):
                                p = Vector((s.lo[0] + x * PASO, s.lo[1] + y * PASO, s.lo[2] + z * PASO)); q, nn, _, dd = b.find_nearest(p, LEJOS)
                                if q is None: continue
                                if (p - q).dot(nn) > 0.75 * dd: g[x, y, z] = dd; continue      # claramente afuera
                                v = 0
                                for r in dirs:
                                    h_ = b.ray_cast(p, r, 0.6)
                                    if h_[0] is not None and h_[1].dot(r) > 0: v += 1
                                g[x, y, z] = -dd if v >= 3 else dd
        s.g = g
        if fn: np.savez_compressed(fn, g=g, lo=s.lo, n=s.n)
    def sd(s, p):
        """Interpolación en la rejilla; p de cualquier forma (…, 3)."""
        q = (p - s.lo) / PASO; q = np.clip(q, 0, s.n - 1.001); i = q.astype(np.int32); f = (q - i).astype(np.float32); g = s.g
        x, y, z = i[..., 0], i[..., 1], i[..., 2]; fx, fy, fz = f[..., 0], f[..., 1], f[..., 2]; r = 0
        fl = g.ravel(); ny, nz = s.n[1], s.n[2]; b = (x * ny + y) * nz + z
        for a, wa in ((0, 1 - fx), (ny * nz, fx)):
            for c, wc in ((0, 1 - fy), (nz, fy)): r = r + wa * wc * (fl[b + a + c] * (1 - fz) + fl[b + a + c + 1] * fz)
        return r
class Dos:
    """El más cercano de dos campos (arma + la otra mano)."""
    def __init__(s, a, b): s.a, s.b = a, b
    def sd(s, p): return np.minimum(s.a.sd(p), s.b.sd(p))

# ---- poses de a cientos
HU = list(range(MANO + 1, len(NOM)))
def poses(B, t, A1, A2):
    """B (n,3,3) y t (n,3) de la mano; A1, A2 (n, huesos) en grados → (n, huesos, 4, 4)."""
    n = len(B); M = np.zeros((n, len(NOM), 4, 4), np.float32); M[..., 3, 3] = 1; M[:, MANO, :3, :3] = B; M[:, MANO, :3, 3] = t
    for i in (I["Antebrazo2"], I["Antebrazo1"], I["Brazo"]): M[:, i] = M[:, MANO] @ (INV0[MANO] @ M0[i]).astype(np.float32)
    for i in HU:
        a, b = np.radians(A1[:, i]), np.radians(A2[:, i]); ca, sa, cb, sb = np.cos(a), np.sin(a), np.cos(b), np.sin(b); o = 0 * a
        R = np.stack([cb, -sb, o, ca * sb, ca * cb, -sa, sa * sb, sa * cb, ca], 1).reshape(-1, 3, 3)
        L = M[:, PAD[i]] @ LOC0[i].astype(np.float32); M[:, i] = L; M[:, i, :3, :3] = L[:, :3, :3] @ R
    return M
def pieles(M, idx):
    S = (M @ INV0.astype(np.float32))[:, :, :3]; v = VH[idx].astype(np.float32); r = 0
    for k in range(3): r = r + np.einsum("nikl,il->nik", S[:, top[idx, k]], v) * tw[idx, k][None, :, None].astype(np.float32)
    return r
def giros(B0, x):
    """x (n,3) grados: sobre el eje de los dedos, de la palma y del costado."""
    n = len(x); R = np.broadcast_to(B0, (n, 3, 3))
    for k, e in ((2, B0 @ Lm), (1, B0 @ Pm), (0, B0 @ Fm)):
        e = norm(e); a = np.radians(x[:, k])[:, None, None]; K = np.array([[0, -e[2], e[1]], [e[2], 0, -e[0]], [-e[1], e[0], 0]]); R = (np.eye(3) + np.sin(a) * K + (1 - np.cos(a)) * (K @ K)) @ R
    return R

MM = 1000.0
def cruce(M, pares):
    """Falanges de dedos distintos metidas una en otra (mm²)."""
    c = 0
    P_ = {k: np.einsum("nij,kj->nki", M[:, b][:, :3, :3], p) + M[:, b][:, None, :3, 3] for k, (b, p, _) in CEN.items()}
    for a, b in pares:
        A_ = np.concatenate([P_[a + str(k)] for k in (1, 2, 3)], 1); B_ = np.concatenate([P_[b + str(k)] for k in (1, 2, 3)], 1); ra = np.repeat([CEN[a + str(k)][2] for k in (1, 2, 3)], 3); rb = np.repeat([CEN[b + str(k)][2] for k in (1, 2, 3)], 3)
        d = np.linalg.norm(A_[:, :, None] - B_[:, None], axis=-1); c = c + (np.maximum((ra[None, :, None] + rb[None, None]) * 0.86 - d, 0) * MM).max((1, 2)) ** 2
    return c

def buscar(F, B0, local, mundo, dedos, ang0, conf, vueltas=46, n=360, semilla=1, x0=None, suave=0.75):
    """Entropía cruzada: x = [3 giros, 3 corrimientos (mm), y por dedo (base, costado, medio, punta)]. Devuelve xf, d, costo."""
    nd = len(dedos); D = 6 + 4 * nd; rng = np.random.default_rng(semilla)
    mu = np.r_[np.zeros(6), np.concatenate([ang0[d] for d in dedos])]; ini = mu.copy()
    if x0 is not None: mu[:len(x0)] = x0
    sg = np.r_[conf["sg"], np.concatenate([[14, 9, 14, 9] if d == "Pulgar" else [14, 2.5, 14, 8] for d in dedos])]
    lo = np.r_[-np.array(conf["lim"]), np.concatenate([[-40, -45, 0, -5] if d == "Pulgar" else [-12, JUNTA[d] - 6, 0, 0] for d in dedos])]
    hi = np.r_[np.array(conf["lim"]), np.concatenate([[60, 45, 62, 75] if d == "Pulgar" else [88, JUNTA[d] + 6, 105, 72] for d in dedos])]
    fijos = conf.get("fijos", {}); mejor = (1e18, None); n_ = [I[d + "1"] for d in dedos]
    if conf.get("quieta"): sg[:6] = 0
    for v in range(vueltas):
        x = np.clip(mu + rng.normal(size=(n, D)) * sg, lo, hi); x[0] = mu
        if mejor[1] is not None: x[1] = mejor[1]
        B = giros(B0, x[:, :3]); t = np.asarray(mundo) + x[:, 3:6] / MM - B @ local
        A1 = np.zeros((n, len(NOM))); A2 = np.zeros_like(A1)
        for k, (a, b) in fijos.items(): A1[:, I[k]] = a; A2[:, I[k]] = b
        for j, d in enumerate(dedos):
            q = x[:, 6 + 4 * j:10 + 4 * j]; A1[:, n_[j]] = q[:, 0]; A2[:, n_[j]] = q[:, 1]; A1[:, n_[j] + 1] = q[:, 2]; A1[:, n_[j] + 2] = q[:, 3]
        M = poses(B, t, A1, A2); P_ = pieles(M, IDX); s = F.sd(P_) * MM
        c = conf["costo"](x, M, P_, s, ini)
        o = np.argsort(c)
        if c[o[0]] < mejor[0]: mejor = (c[o[0]], x[o[0]].copy())
        el = x[o[:n // 10]]; al = suave; mu = al * el.mean(0) + (1 - al) * mu; sg = np.maximum(al * el.std(0) + (1 - al) * sg, 0.02 * (sg > 0))
    x = mejor[1]; B = giros(B0, x[None, :3])[0]; xf = xf_de(B, local, np.asarray(mundo) + x[3:6] / MM); d_ = dict(fijos)
    for j, d in enumerate(dedos): q = x[6 + 4 * j:10 + 4 * j]; d_[d + "1"] = (q[0], q[1]); d_[d + "2"] = (q[2], 0); d_[d + "3"] = (q[3], 0)
    return xf, d_, mejor[0], x

# mm que cede cada zona al apretar: la palma y la base del pulgar son blandas (y ahí el contacto tapa el hundimiento); los dedos, casi nada
_pal = G["DV"][S_TODO] < -0.15; _dt = dom[S_TODO]
CEDE = np.where(_pal & (_dt == MANO), 6.0, np.where(_pal & (_dt == I["Pulgar1"]), 5.0, np.where(_pal & np.isin(_dt, [I[d + "1"] for d in DEDOS[1:]] + [I["Pulgar2"]]), 2.5, np.where(_pal, 1.4, 0.6))))
CEDE = np.where(np.linalg.norm(VM[S_TODO] - HORQ, axis=1) < 0.016, 5.0, CEDE)
def meter(s): q = np.minimum(s[:, REB["todo"]] + CEDE, 0); return (q ** 2).mean(1) * 260 + np.sort(q, 1)[:, :4].mean(1) ** 2 * 5
def tira(q, k=7.0): q = np.maximum(q, 0); return np.where(q < k, q * q, 2 * k * q - k * k)      # de cerca, cuadrático; de lejos sigue tirando
def toque(s, nombres, m=4):
    """Hueco entre la yema de cada falange y el arma: los «m» puntos más cercanos."""
    c = 0
    for k in nombres: c = c + tira(np.sort(s[:, REB[k]], 1)[:, :m]).mean(1)
    return c / len(nombres)
def apoyo(s, n): return tira(s[:, REB[n]] + 2.0).mean(1)                     # apoya apretando 2 mm
def pareja(x, dedos, orden):
    """Dedos vecinos doblados parecido, y la punta acompaña a la del medio."""
    c = 0; j = {d: 6 + 4 * dedos.index(d) for d in orden}
    for a, b in zip(orden, orden[1:]): c = c + ((x[:, j[a]] - x[:, j[b]]) / 14) ** 2 + ((x[:, j[a] + 2] - x[:, j[b] + 2]) / 16) ** 2
    for d in orden: c = c + ((x[:, j[d] + 3] - 0.55 * x[:, j[d] + 2]) / 16) ** 2 + ((x[:, j[d] + 1] - JUNTA[d]) / 4) ** 2 * 0.5
    return c
TECHO = [9.0]            # (pistolas) altura de la línea de mira: ningún dedo la tapa
def techo(M):
    """Castigo por cada falange que asoma sobre la línea de mira (el dedo tiene ~9 mm de radio con el guante)."""
    y = np.stack([M[:, I[d + k], 1, 3] + M[:, I[d + k], 1, 1] * l for d in ("Pulgar", "Indice") for k, l in (("2", 0.0), ("3", 0.0), ("3", 0.026))], 1)
    return (np.maximum(y * MM + 9 - TECHO[0] * MM, 0) ** 2).sum(1) * 0.35
def su_lado(M, x0=0.017):
    """(espejado) el pulgar de apoyo va adelante, por SU costado del arma: nunca cruza por atrás ni por arriba de la corredera."""
    x = np.stack([M[:, I["Pulgar" + k], 0, 3] + M[:, I["Pulgar" + k], 0, 1] * l for k, l in (("2", 0.0), ("3", 0.0), ("3", 0.026))], 1)
    return (np.maximum(x0 * MM - x * MM, 0) ** 2).sum(1) * 0.6
def rumbo(M, hueso, eje): return 1 - M[:, I[hueso], :3, 1] @ norm(eje)

VEC = [("Mayor", "Anular"), ("Anular", "Menique"), ("Pulgar", "Mayor"), ("Pulgar", "Anular")]
def puno(A, F, y0, y1, z0, oblicua, sube, eje_p, indice=False, izq=False):
    """Mano cerrada en una empuñadura: horqueta arriba y atrás, palma al costado derecho, tres dedos por delante, pulgar por la izquierda."""
    r = recta(A, y0, y1, z0)
    if r is None: at, ad, med, ya, yb = np.array([0.0, z0 + 0.02]), np.array([0.0, z0 - 0.02]), 0.012, y0, y1
    else: at, ad, med, ya, yb = r
    pend = np.clip((at[0] + ad[0]) / 2, -1.0, 0.15); ag = norm([0, -1, -pend])
    yh = ya
    while yh < ya + sube:
        c_ = A.corte(yh + 0.002, np.polyval(at, yh) - 0.012, alto=0.002, r=0.11)
        if c_ is None or c_[1] > np.polyval(at, yh) + 0.011: break
        yh += 0.002
    geo = (at, ad, med, yh, yb); yh -= 0.010; zh = np.polyval(at, yh)
    f = norm(np.cross(ag, [1, 0, 0])); f = f if f[2] < 0 else -f; f = rot([1, 0, 0], rad(oblicua)) @ f
    dedos = ["Pulgar", "Mayor", "Anular", "Menique"] + (["Indice"] if indice else []); cad = (["Indice"] if indice else []) + ["Mayor", "Anular", "Menique"]
    ye = [d + k for d in cad for k in "123"]; mejor = None
    pares = VEC + ([("Indice", "Mayor"), ("Pulgar", "Indice")] if indice else [])
    def costo(x, M, P_, s, ini, fin=True):
        c = meter(s) + apoyo(s, "palma") * 0.7 + apoyo(s, "horq") * 0.8
        c = c + toque(s, ["Pulgar3", "Pulgar2"]) * 0.6 + rumbo(M, "Pulgar3", eje_p) * 60 + techo(M) + ((x[:, 8] - 14) / 18) ** 2 * 2 + ((x[:, 9] - 14) / 18) ** 2 * 2
        h_ = M[:, MANO, :3, :3] @ HORQ + M[:, MANO, :3, 3]; dy = (h_[:, 1] - yh) * MM; c = c + np.where(dy > 0, dy / 4, dy / 11) ** 2 + (h_[:, 0] * MM / 9) ** 2
        c = c + ((x[:, :3] / np.array([14, 11, 11])) ** 2).sum(1) * 1.4      # el pulgar abraza por la izquierda
        c = c + (np.maximum(P_[:, REB["Pulgar3"], 0].mean(1) * MM + 9, 0)) ** 2 * 0.6 + (np.maximum(P_[:, REB["Pulgar2"], 0].mean(1) * MM + 4, 0)) ** 2 * 0.6 + (np.maximum(6 - P_[:, REB["palma"], 0].mean(1) * MM, 0)) ** 2 * 0.6
        if not fin: return c
        return c + toque(s, ye) * 1.6 + cruce(M, pares) + pareja(x, dedos, cad) * 0.8
    a0 = {"Pulgar": [OPU[0], OPU[1], 15, 15]}; abre = {d + k: (v, JUNTA[d] if k == "1" else 0) for d in ("Indice", "Mayor", "Anular", "Menique") for k, v in (("1", 14), ("2", 14), ("3", 6))}
    for d in cad: a0[d] = [16, JUNTA[d], 18, 9]
    if not indice: abre["Indice1"] = (0, JUNTA["Indice"])
    ini1 = []
    for k, (ab, zi) in enumerate(((8, 34), (22, 34), (36, 34), (22, 10))):                           # 1) cuánto se abren los nudillos hacia el costado derecho; la palma se apoya con los dedos abiertos
        f2 = norm(f * math.cos(rad(ab)) + np.array([1.0, 0, 0]) * math.sin(rad(ab))); p = norm(np.cross(f2, ag)); p = p if p[0] < 0 else -p; B0 = marco(f2, p)
        r_ = buscar(F, B0, HORQ, np.array([0.004, yh, zh + 0.008]), ["Pulgar"], a0, {"sg": [9, 7, 8, 9, 5, 9], "lim": [34, 24, 28, 24, 16, 45], "costo": lambda *q: costo(*q, fin=False), "fijos": abre}, vueltas=34, n=220, semilla=k + 1, x0=[0, 0, 0, 0, 0, zi], suave=0.45)
        ini1.append((r_[2], k, B0, r_[3]))
    fj = {} if indice else {"Indice1": (6, JUNTA["Indice"]), "Indice2": (8, 0), "Indice3": (5, 0)}
    for c1, k, B0, x1 in sorted(ini1, key=lambda q: q[0])[:3]:         # 2) con las dos mejores palmas, cierran los dedos (la mano todavía se acomoda un poco)
        r_ = buscar(F, B0, HORQ, np.array([0.004, yh, zh + 0.008]), dedos, a0, {"sg": [3, 3, 3, 2, 2, 2], "lim": [34, 24, 28, 24, 16, 45], "costo": costo, "fijos": fj}, vueltas=34, n=300, semilla=k + 1, x0=x1)
        if mejor is None or r_[2] < mejor[2]: mejor = r_
    return mejor[0], mejor[1], ag, geo, mejor[2]

def poner_indice(F, xf, d, punto, metido):
    """Yema del índice en el gatillo (metido) o apoyada en el cajón, por encima del guardamonte, con la mano ya quieta."""
    j3 = I["Indice3"]; fij = {k: v for k, v in d.items() if not k.startswith("Indice")}
    def costo(x, M, P_, s, ini):
        q = np.minimum(s[:, REB["todo"]][:, DE["Indice"]] + 0.6, 0); y = P_[:, REB["Indice3"]].mean(1)
        return (q ** 2).mean(1) * 120 + q.min(1) ** 2 * 2 + (((y - punto) * MM) ** 2).sum(1) * (0.12 if metido else 0.05) + cruce(M, [("Indice", "Mayor"), ("Pulgar", "Indice")]) + ((x[:, 9] - 0.6 * x[:, 8]) / 14) ** 2 + ((x[:, 7] - JUNTA["Indice"]) / 8) ** 2 + (0 if metido else (x[:, 8] / 22) ** 2 * 2)
    a0 = {"Indice": [20, JUNTA["Indice"], 40, 25] if metido else [8, JUNTA["Indice"], 10, 6]}; Bq = xf[:3, :3]
    cf = {"sg": [0] * 6, "lim": [0] * 6, "quieta": True, "costo": costo, "fijos": fij}
    m = min((buscar(F, Bq, np.zeros(3), xf[:3, 3], ["Indice"], a0, cf, vueltas=22, n=260, semilla=k) for k in (1, 2)), key=lambda r: r[2]); return {k: v for k, v in m[1].items() if k.startswith("Indice")}

def debajo(A, F, z, y):
    """(espejado) mano de apoyo en el guardamanos: cruza la palma, los dedos suben por el otro lado y el pulgar va por el costado, hacia adelante."""
    s_ = seccion(A, z, y) or (-.02, .02, y - .02, y + .03); cx = (s_[0] + s_[1]) / 2
    dedos = DEDOS; ye = [d + k for d in dedos[1:] for k in "23"]; mejor = None; xi = s_[0]
    def costo(x, M, P_, s, ini):
        c = meter(s) + apoyo(s, "palma") * 0.6 + toque(s, ye) * 1.4 + toque(s, ["Pulgar3", "Pulgar2"]) * 0.7 + rumbo(M, "Pulgar3", [0.05, 0.10, -1]) * 30
        c = c + cruce(M, VEC + [("Indice", "Mayor"), ("Pulgar", "Indice")]) + ((x[:, :3] / np.array([14, 11, 11])) ** 2).sum(1) * 1.2 + ((x[:, 3:6] / np.array([12, 14, 14])) ** 2).sum(1) + pareja(x, dedos, dedos[1:]) * 0.8
        return c + np.maximum(s_[2] * MM + 2 - P_[:, REB["Pulgar3"], 1].mean(1) * MM, 0) ** 2 * 0.15      # el pulgar sube por el costado, no queda colgando debajo
    a0 = {"Pulgar": [0, 0, 10, 10], "Indice": [30, JUNTA["Indice"], 45, 25], "Mayor": [34, JUNTA["Mayor"], 45, 25], "Anular": [36, JUNTA["Anular"], 45, 25], "Menique": [38, JUNTA["Menique"], 45, 25]}
    for k, (f, p) in enumerate((([-0.62, 0.10, -0.76], [-0.42, 0.88, 0.02]), ([-0.45, 0.18, -0.85], [-0.62, 0.76, 0.02]), ([-0.72, 0.0, -0.65], [-0.2, 0.97, 0.02]))):
        B = marco(f, p); r_ = buscar(F, B, cen_p, np.array([cx, s_[2], z]) - B @ Pm * 0.004, dedos, a0, {"sg": [9, 7, 8, 7, 7, 6], "lim": [30, 22, 24, 26, 24, 24], "costo": costo}, semilla=k + 1)
        if mejor is None or r_[2] < mejor[2]: mejor = r_
    return mejor[0], mejor[1], mejor[2]

ANTEBRAZO_IZQ = [-0.48, 0.24, -0.84]      # del codo a la mano de apoyo con la pistola adelante (espejado)
def envuelve(F, geo, vuelta=0):
    """(espejado) segunda mano de la pistola: la palma tapa el costado libre y los dedos abrazan a los de la mano que dispara; el pulgar, adelante."""
    at, ad, med, ya, yb = geo; ym = ya - 0.034; c0 = np.array([0, ym, (np.polyval(at, ym) + np.polyval(ad, ym)) / 2 - 0.006]); dedos = DEDOS; mejor = None; ye = [d + k for d in dedos[1:] for k in "123"]
    def costo(x, M, P_, s, ini):
        c = meter(s) + apoyo(s, "palma") * 0.5 + toque(s, ye) * 1.4 + toque(s, ["Pulgar3", "Pulgar2"]) * 0.6 + rumbo(M, "Pulgar3", [0.02, 0.10, -1]) * 34
        c = c + np.maximum(rumbo(M, "Mano", ANTEBRAZO_IZQ) - 0.30, 0) * 420 + techo(M) + su_lado(M)                                  # la muñeca acompaña al antebrazo, que sube desde abajo y del costado (hasta 45°)
        return c + cruce(M, VEC + [("Indice", "Mayor"), ("Pulgar", "Indice")]) + ((x[:, :3] / np.array([14, 11, 11])) ** 2).sum(1) * 1.2 + ((x[:, 3:6] / np.array([12, 9, 12])) ** 2).sum(1) + pareja(x, dedos, dedos[1:]) * 0.8
    a0 = {"Pulgar": [0, 0, 8, 8], "Indice": [50, JUNTA["Indice"], 50, 28], "Mayor": [52, JUNTA["Mayor"], 50, 28], "Anular": [54, JUNTA["Anular"], 50, 28], "Menique": [56, JUNTA["Menique"], 50, 28]}
    for k, (f, p) in enumerate((([0.30, -0.42, -0.86], [-0.95, 0.0, -0.33]), ([0.05, -0.45, -0.89], [-1, 0.0, -0.05]), ([0.45, -0.30, -0.84], [-0.88, 0.0, -0.47]))):
        B = marco(f, p); r_ = buscar(F, B, cen_p, c0 + np.array([med + 0.016, 0, 0]), dedos, a0, {"sg": [9, 8, 8, 8, 6, 8], "lim": [32, 28, 26, 30, 22, 28], "costo": costo}, semilla=k + 1)
        if mejor is None or r_[2] < mejor[2]: mejor = r_
    return mejor[0], mejor[1], mejor[2]

def medir(F, xf, d):
    M = pose(xf, d)[None].astype(np.float32); s = F.sd(pieles(M, S_TODO)[0]) * MM + np.where(CEDE >= 5, 6.0, 0.0); sp = F.sd(pieles(M, S_PALMA)[0]) * MM
    toca = "".join(str(sum(int((F.sd(pieles(M, S_YEMA[q + k])[0]) * MM).min() < 1.2) for k in "123")) for q in DEDOS)
    peor = NOM[_dt[int(s.argmin())]]
    return round(float(np.clip(np.sort(sp)[:len(sp) // 2], 0, None).mean()), 1), round(float(max(-s.min(), 0)), 1), toca + " " + peor + " %d" % int((s < -2).sum())
def salida(xf, d, med):
    return {"xf": [round(float(x), 5) for x in xf[:3, :3].ravel()] + [round(float(x), 5) for x in xf[:3, 3]], "d": {k: [round(float(v[0]), 1), round(float(v[1]), 1)] for k, v in d.items()}, "palma": med[0], "mete": med[1], "toca": med[2]}

GIRO_V = 52.0             # grados que se gira la mano alrededor de la empuñadura delantera para que el antebrazo venga del costado y de atrás (con 0 sale de abajo del arma y no se ve)
def vertical(id, TE, B, s, aj):
    """(espejado) mano de apoyo en la empuñadura vertical delantera: el mismo puño de la de pistola, con el arma girada alrededor de esa empuñadura."""
    yy = aj.get("yl"); zl = aj.get("zl", s[2]); g = aj.get("giro", GIRO_V)
    if yy is None:
        fina = lambda y: (lambda c: c is not None and c[1] - c[0] < 0.062)(B.corte(y, zl)); yt = s[1]
        while yt < s[1] + 0.05 and fina(yt + 0.003): yt += 0.003           # hasta donde se junta con el guardamano (el marcador suele estar más abajo)
        ys = [y for y in np.arange(yt, yt - 0.13, -0.004) if fina(y)]
        yy = (max(ys), min(ys)) if len(ys) > 4 else (yt, yt - 0.06)
        if os.environ.get("TIEMPOS"): print("   empuñadura delantera", id, "marcador %.3f  alto %.3f … %.3f" % (s[1], *yy))
    # la empuñadura en el origen: se gira ahí
    q = B.P[(B.P[:, 1] < yy[0] - 0.01) & (B.P[:, 1] > yy[1]) & (np.abs(B.P[:, 2] - zl) < 0.035) & (np.abs(B.P[:, 0]) < 0.03)]
    zc = float((q[:, 2].min() + q[:, 2].max()) / 2) if len(q) > 20 else zl
    R = np.eye(4); c_, s_ = math.cos(rad(g)), math.sin(rad(g)); R[0, 0] = c_; R[0, 2] = -s_; R[2, 0] = s_; R[2, 2] = c_
    X = R @ np.array([[1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, -zc], [0, 0, 0, 1.0]])
    TG = TE @ X[:3, :3].T + X[:3, 3];
    FL = Campo(TG, (-0.085, min(yy[1], yy[0] - 0.09) - 0.03, -0.13), (0.095, yy[0] + 0.08, 0.13), "%s_l%d" % (id, round(g)))
    xf, d, _, _, c = puno(Arma(TG), FL, yy[0], yy[1], 0.0, aj.get("oblicua_l", 8.0), 0.0, aj.get("pulgar_l", [0.0, 0.05, -1]), indice=True)
    class Vuelta:                                    # el mismo campo, preguntado en el espacio del arma
        def sd(q, p): return FL.sd(p @ X[:3, :3].T.astype(np.float32) + X[:3, 3].astype(np.float32))
    return np.linalg.inv(X) @ xf, d, c, Vuelta()

_t0 = [0.0]
def hito(n):
    if os.environ.get("TIEMPOS"): print("   %-10s %5.1f s" % (n, time.time() - _t0[0]), flush=True)
    _t0[0] = time.time()

def sube(id, aj):
    """Cuánto puede trepar la horqueta por el lomo de la empuñadura. En los revólveres el lomo sigue hasta el martillo: se corta antes, o la mano tapa la mira."""
    return aj.get("sube", 0.026 if id.startswith("revolver") else 0.075)
def resolver(id, a):
    hito("")
    T = np.fromfile("%s/%s.bin" % (AR, id), np.float32).reshape(-1, 3, 3).astype(float); T = orientar(id, T); A = Arma(T)
    ag0 = AGA.get(id, {}); emp = ag0.get("empunadura"); g = a["grip"]; aj = AJUSTES.get(id, {}); res = {}
    y0, y1 = aj.get("y") or emp or (g[1] + 0.012, g[1] - 0.055); z = aj.get("z", g[2]); zc = z + 0.01
    TECHO[0] = min(a["sight"][1] - 0.004, a["muzzle"][1] + 0.004) if a["pistola"] or a["clase"] == "pistol" else 9.0      # los pulgares van por el costado, a la altura del caño
    F = Campo(T, (-0.075, min(y1, y0 - 0.09) - 0.03, zc - 0.13), (0.085, y0 + 0.075, zc + 0.13), id + "_r")
    hito("campo der"); xf, d, ag, geo, c = puno(A, F, y0, y1, z, aj.get("oblicua", 13.0), sube(id, aj), aj.get("pulgar", [0.05, -0.22, -1]))
    hito("puño der"); yh = geo[3] - 0.010; tr = np.array(aj["gatillo"]) if "gatillo" in aj else gatillo(A, yh, np.polyval(geo[1], yh))
    gat = poner_indice(F, xf, d, tr + [0.000, -0.001, -0.003], True)
    c_ = A.P[(np.abs(A.P[:, 1] - (tr[1] + 0.022)) < 0.006) & (np.abs(A.P[:, 2] - (tr[2] - 0.02)) < 0.02)]
    d.update(poner_indice(F, xf, d, np.array([(c_[:, 0].max() if len(c_) else 0.015) + 0.0015, min(tr[1] + 0.018, TECHO[0] - 0.016), tr[2] - 0.024]), False))
    res["r"] = salida(xf, d, medir(F, xf, d)); res["r_gatillo"] = {k: [round(float(v[0]), 1), round(float(v[1]), 1)] for k, v in gat.items()}; res["r"]["costo"] = round(float(c), 1)
    hito("índice")
    # ---- izquierda, en el espejo
    E_ = np.array([-1, 1, 1.0]); TE = (T * E_)[:, [0, 2, 1]]; s = a["support"]; B = Arma(TE)
    if a["apoyo"] == "pistol":
        lo, hi = (-0.095, geo[3] - 0.15, zc - 0.13), (0.085, geo[3] + 0.07, zc + 0.13)
        PV = piel(pose(xf, {**d, **gat}), np.arange(len(V))) * E_; Q = G["F"]; tm = np.r_[PV[Q[:, [0, 2, 1]]], PV[Q[:, [0, 3, 2]]]]
        # espejo del campo ya hecho (el arma) + campo de la mano que dispara
        FL = Dos(Campo(TE, lo, hi, id + "_l"), Campo(tm, lo, hi)); x2, d2, c2 = envuelve(FL, geo)
    elif a["apoyo"] == "vgrip":
        x2, d2, c2, FL = vertical(id, TE, B, s, aj)
    else:
        zl, yl = aj.get("zl", s[2]), aj.get("yl", s[1]); FL = Campo(TE, (-0.10, yl - 0.10, zl - 0.14), (0.10, yl + 0.09, zl + 0.14), id + "_l"); x2, d2, c2 = debajo(B, FL, zl, yl)
    hito("izquierda"); res["l"] = salida(x2, d2, medir(FL, x2, d2)); res["l"]["costo"] = round(float(c2), 1)
    return res

AGA = json.load(open(AQUI + "/../../data/agarres.json")); AJUSTES = json.load(open(AQUI + "/ajustes.json")) if os.path.exists(AQUI + "/ajustes.json") else {}
ARMAS = json.load(open(AR + "/armas.json"))
if __name__ == "__main__":
    ids = sorted(ARMAS)
    if len(ARG) > 3 and "/" in ARG[3]: i, n = map(int, ARG[3].split("/")); ids = ids[i::n]
    elif len(ARG) > 3: ids = ARG[3:]
    out = {}
    for id in ids:
        out[id] = resolver(id, ARMAS[id]); r, l = out[id]["r"], out[id]["l"]
        print("AGARRE %-16s der palma %4.1f mete %4.1f %s | izq palma %4.1f mete %4.1f %s" % (id, r["palma"], r["mete"], r["toca"], l["palma"], l["mete"], l["toca"]), flush=True)
    json.dump(out, open(SAL, "w"), indent=0)
