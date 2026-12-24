"""BRAZO DE 1.ª PERSONA (guante táctico + manga de combate), armado desde la mano humana libre de MakeHuman (brazo_base.npz).
  blender -b --python crear_brazos.py -- <carpeta de salida>
Escribe brazo.glb (malla «guante» + malla «manga» + esqueleto con los nombres de abajo) y uv_guante.npz / uv_manga.npz para pintar_brazos.py.
Sólo se arma el brazo DERECHO; el izquierdo es el mismo espejado (lo hace importar_brazos.gd).

Guante: la mano sin uñas, engordada 1,3 mm (tela), con relieves DE VERDAD en la malla: protector de nudillos, protectores de falange, solapa de la
muñeca y borde del puño. Las costuras, la trama y las ranuras finas van en la textura (pintar_brazos.py).
Manga: tubo de tela simulado (Cloth) alrededor del brazo, más largo que el brazo para que haga pliegues; la malla del juego es una muestra de la fina
y la diferencia queda en el mapa de normales."""
import bpy, bmesh, sys, os, math
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
AQUI = os.path.dirname(os.path.abspath(__file__))
ARG = sys.argv[sys.argv.index("--") + 1:]
OUT = ARG[0]; PARTE = ARG[1] if len(ARG) > 1 else "todo"          # guante | manga | todo (la manga simula tela: ~1 min)
os.makedirs(OUT, exist_ok=True)
D = np.load(AQUI + "/brazo_base.npz")
V = D["V"].astype(np.float64); F = D["F"]; P = D["P"].astype(np.float64); J = D["J"].astype(np.float64)
HU = [str(x) for x in D["huesos"]]; IH = {n: i for i, n in enumerate(HU)}
norm = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9)
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))

# ---------------------------------------------------------------- mano: marco local (dorso, a lo largo, hacia el pulgar)
muneca = J[IH["wrist"]][0]
k2, k3, k4, k5 = (J[IH["finger%d-1" % d]][0] for d in (2, 3, 4, 5))
largo = norm(k3 - muneca)
lat = k2 - k5; lat = norm(lat - largo * lat.dot(largo))            # hacia el índice / pulgar
dorso = norm(np.cross(largo, lat))
if dorso[0] > 0:                                                     # el dorso de la mano derecha mira hacia afuera del cuerpo (−X)
    dorso = -dorso
MANO = np.linalg.norm(k3 - muneca)

def malla(nombre, v, caras):
    me = bpy.data.meshes.new(nombre)
    me.from_pydata([tuple(p) for p in v], [], [tuple(f) if f[2] != f[3] else tuple(f[:3]) for f in caras])
    me.validate(); me.update(); return me

def vecinos(n, caras):
    ar = set()
    for f in caras:
        f = list(dict.fromkeys(f))
        for a, b in zip(f, f[1:] + f[:1]):
            ar.add((min(a, b), max(a, b)))
    return np.array(sorted(ar))

def suavizar(v, ar, peso, pasos, lam=0.5):
    n = len(v); g = np.zeros(n); np.add.at(g, ar[:, 0], 1); np.add.at(g, ar[:, 1], 1)
    for i in range(pasos):
        for l in (lam, -lam * 1.04):
            s = np.zeros_like(v); np.add.at(s, ar[:, 0], v[ar[:, 1]]); np.add.at(s, ar[:, 1], v[ar[:, 0]])
            v = v + (s / np.maximum(g, 1)[:, None] - v) * (l * peso)[:, None]
    return v

def normales(v, caras):
    a, b, c, d = (v[caras[:, i]] for i in range(4))
    n = np.cross(c - a, d - b); r = np.zeros_like(v)
    for i in range(4):
        np.add.at(r, caras[:, i], n)
    return norm(r)

def hacia(v, w, p, d):
    return (v - p) @ d

# ---------------------------------------------------------------- 1. mano sin uñas
bpy.ops.wm.read_factory_settings(use_empty=True)
P0 = P.copy()
ar = vecinos(len(V), F)
N = normales(V, F)
unia = np.zeros(len(V))
for d in range(1, 6):                                                 # la última falange pasa a ser una yema redonda (sin uña): cilindro + casquete
    h, t = J[IH["finger%d-3" % d]]
    eje = norm(t - h)
    w = P[:, IH["finger%d-3" % d]] > 0.5
    s = (V - h) @ eje; smax = s[w].max(); u = s / smax
    pl = J[IH["finger%d-1" % d]][0]; lt = norm(np.cross(eje, norm(np.cross(eje, h - pl) + 1e-9)))
    q = V - h - eje * s[:, None]; b1 = norm(np.cross(eje, dorso)); b2 = np.cross(eje, b1)
    x, y = q @ b1, q @ b2
    anillo = w & (u > 0.18) & (u < 0.5)
    cx, cy = (x[anillo].max() + x[anillo].min()) / 2, (y[anillo].max() + y[anillo].min()) / 2
    rx, ry = (x[anillo].max() - x[anillo].min()) / 2, (y[anillo].max() - y[anillo].min()) / 2
    r0 = max(rx, ry); an = np.arctan2((y - cy) / ry, (x - cx) / rx)
    s1 = smax - r0 * 0.95                                             # donde arranca el casquete
    prof = np.where(s < s1, 1 - 0.07 * np.clip(s / s1, 0, 1), 0.93 * np.sqrt(np.clip(1 - ((s - s1) / (smax + 0.0006 - s1)) ** 2, 0.0, 1)))
    nuevo = h + eje * s[:, None] + b1 * (cx + rx * prof * np.cos(an))[:, None] + b2 * (cy + ry * prof * np.sin(an))[:, None]
    k = (ss(0.12, 0.4, u) * w)[:, None]
    V = V * (1 - k) + nuevo * k
    unia = np.maximum(unia, k[:, 0])
V = suavizar(V, ar, unia, 14, 0.5)

V0, F0 = V.copy(), F.copy()
# ---------------------------------------------------------------- 2. un nivel de subdivisión con pesos
me = malla("guante", V, F)
o = bpy.data.objects.new("guante", me); bpy.context.scene.collection.objects.link(o)
for h, n in enumerate(HU):
    vg = o.vertex_groups.new(name=n)
    for i in np.nonzero(P[:, h] > 1e-4)[0]:
        vg.add([int(i)], float(P[i, h]), "REPLACE")
m = o.modifiers.new("s", "SUBSURF"); m.levels = 1
dg = bpy.context.evaluated_depsgraph_get()
me2 = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
V = np.array([v.co[:] for v in me2.vertices]); F = np.array([list(p.vertices) for p in me2.polygons])
P = np.zeros((len(V), len(HU)))
for v in me2.vertices:
    for g in v.groups:
        P[v.index, g.group] = g.weight
P /= P.sum(1, keepdims=True)
BRAZO_V, BRAZO_F, BRAZO_P = V.copy(), F.copy(), P.copy()

# ---------------------------------------------------------------- 3. atributos por vértice de la mano
cod = J[IH["lowerarm01"]][0]; ante = norm(muneca - cod); LA = np.linalg.norm(muneca - cod)
s_ante = (V - cod) @ ante                                            # m desde el codo a lo largo del antebrazo
PUNO = 0.062                                                         # el guante termina 6,2 cm antes de la muñeca (debajo de la manga)
dedos = np.zeros(len(V), int); 
for d in range(1, 6):
    w = sum(P[:, IH["finger%d-%d" % (d, f)]] for f in (1, 2, 3))
    dedos[w > 0.5] = d
enm = P[:, [IH[n] for n in HU if n.startswith(("wrist", "metacarpal", "finger"))]].sum(1)
usar = (enm > 0.5) | (s_ante > LA - PUNO)
usar &= s_ante > LA - PUNO
cs = [f for f in F if all(usar[i] for i in f)]
us = sorted({i for f in cs for i in f}); mp = {a: b for b, a in enumerate(us)}
V = V[us]; P = P[us]; dedos = dedos[us]; F = np.array([[mp[i] for i in f] for f in cs])
ar = vecinos(len(V), F); N = normales(V, F)
if (N[dedos == 0] @ dorso)[((V[dedos == 0] - muneca) @ dorso) > 0.01].mean() < 0:
    F = F[:, ::-1]; N = -N

UNA_PULGAR = norm(np.array([-0.30, 0.86, 0.42]))                       # hacia dónde mira la uña del pulgar en la pose de reposo (medido sobre la malla)
def coord_dedo(d):
    """t continuo a lo largo del dedo (0 nudillo, 1 primera articulación, 2 segunda, 3 punta) y dorsal (−1 yema … +1 dorso)."""
    j = [J[IH["finger%d-1" % d]][0], J[IH["finger%d-2" % d]][0], J[IH["finger%d-3" % d]][0], J[IH["finger%d-3" % d]][1]]
    best = np.full(len(V), 9.0); t = np.zeros(len(V)); dv = np.zeros(len(V)); rad = np.zeros(len(V)); lt = np.zeros(len(V))
    # eje de flexión del dedo: perpendicular al plano de las articulaciones
    pl = norm(np.cross(j[1] - j[0], j[3] - j[1]))
    for k in range(3):
        e = norm(j[k + 1] - j[k]); L = np.linalg.norm(j[k + 1] - j[k])
        s = (V - j[k]) @ e
        if k == 0: sc = np.minimum(s, L)
        elif k == 2: sc = np.maximum(s, 0)
        else: sc = np.clip(s, 0, L)
        q = V - (j[k] + e * sc[:, None]); r = np.linalg.norm(q, axis=1)
        up = np.cross(pl, e)
        if d == 1: up = norm(UNA_PULGAR - e * (UNA_PULGAR @ e))
        elif up @ dorso < 0: up = -up
        m = r < best
        best = np.where(m, r, best); t = np.where(m, k + s / L, t); rad = np.where(m, r, rad)
        dv = np.where(m, (N @ up), dv); lt = np.where(m, ((V - j[k]) @ np.cross(up, e)), lt)
    return t, dv, rad, lt

T = np.zeros(len(V)); DV = N @ dorso; LT = np.zeros(len(V))
for d in range(1, 6):
    t, dv, rad, lt = coord_dedo(d); m = dedos == d
    T[m] = t[m]; LT[m] = lt[m]
    w = ss(0.05, 0.95, sum(P[:, IH["finger%d-%d" % (d, f)]] for f in (1, 2, 3)))      # el dorso de la mano pasa de a poco al del dedo: costuras sin serrucho
    DV = DV * (1 - w) + dv * w
X = ((V - muneca) @ largo) / MANO                                    # 0 muñeca … 1 nudillo del mayor
Y = (V - muneca) @ lat                                               # m, + hacia el pulgar
# distancia CON SIGNO a la línea de nudillos (m, + hacia los dedos), medida a lo largo de la mano con la línea quebrada k5-k4-k3-k2
kk = np.array([[(k - muneca) @ lat, (k - muneca) @ largo] for k in (k5, k4, k3, k2)])
KN = (V - muneca) @ largo - np.interp(Y, kk[:, 0], kk[:, 1])
S_A = (V - cod) @ ante - LA                                          # m respecto de la muñeca a lo largo del antebrazo (− hacia el codo)

# ---------------------------------------------------------------- 4. relieves de verdad
alto = np.where(dedos > 0, 0.0017, 0.0015)          # espesor de la tela: el guante es más gordo que la mano
mano = dedos == 0
# protector de nudillos: una pieza moldeada con cuatro cúpulas
dom = np.zeros(len(V))
for (yk, xk) in kk:
    r = np.hypot((Y - yk) / 0.0125, ((V - muneca) @ largo - xk + 0.004) / 0.018)
    dom = np.maximum(dom, np.cos(np.clip(r, 0, 1) * math.pi / 2) ** 1.3)
base = ss(-0.026, -0.021, KN) * (1 - ss(0.007, 0.011, KN)) * ss(kk[0, 0] - 0.012, kk[0, 0] - 0.008, Y) * (1 - ss(kk[3, 0] + 0.008, kk[3, 0] + 0.012, Y))
cara = ss(0.35, 0.62, N @ dorso)
arriba = np.where((dedos == 0) | ((dedos > 1) & (T < 0.45)), 1.0, 0.0) * cara
alto += arriba * (0.0017 * base + 0.0019 * dom)
# protectores de falange (dorso): 1.ª y 2.ª, y el pulgar en la suya
for d in range(1, 6):
    m = dedos == d
    for a, b, h in (((0.42, 0.86, 0.0017), (1.2, 1.82, 0.0014)) if d > 1 else ((1.12, 1.85, 0.0017),)):
        alto += np.where(m, h * ss(a - 0.03, a + 0.09, T) * (1 - ss(b - 0.09, b + 0.03, T)) * ss(0.42, 0.66, DV), 0)
# puntas: capuchón apenas más grueso; articulaciones: la tela junta un poco
alto += np.where(dedos > 0, 0.0004 * ss(2.25, 2.35, T), 0)
# palma: almohadillas (base de los dedos, talón) finas
pal = ss(0.35, 0.7, -(N @ dorso)) * (dedos == 0)
alto += pal * 0.0008 * (ss(-0.028, -0.022, KN) * (1 - ss(-0.006, 0.0, KN)) + ss(0.08, 0.14, X) * (1 - ss(0.42, 0.5, X)) * (1 - ss(0.0, 0.012, Y)))
# muñeca: solapa de abrojo que da la vuelta + reborde del puño
alto += 0.0018 * ss(-0.036, -0.0335, S_A) * (1 - ss(-0.0085, -0.006, S_A)) * (dedos == 0)
alto += 0.0009 * (dedos == 0) * (1 - ss(-0.005, 0.02, S_A))
V2 = V + N * alto[:, None]
V2 = suavizar(V2, ar, np.where(dedos > 0, 0.25, 0.35), 1, 0.4)

# ---------------------------------------------------------------- 5. UV del guante: costura por el costado de los dedos (dorso / palma)
me = malla("guante", V2, F)
bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table(); bm.faces.ensure_lookup_table()
lado = np.zeros(len(F), bool)
for i, f in enumerate(F):
    lado[i] = DV[f].mean() > -0.12
# limpieza: islitas sueltas de caras del otro lado
for _ in range(6):
    cambio = 0
    for f in bm.faces:
        q = [lado[g.index] for e in f.edges for g in e.link_faces if g is not f]
        if q and sum(q) * 2 > len(q) and not lado[f.index] and sum(q) >= 3: lado[f.index] = True; cambio += 1
        elif q and sum(q) * 2 < len(q) and lado[f.index] and len(q) - sum(q) >= 3: lado[f.index] = False; cambio += 1
    if not cambio: break
for e in bm.edges:
    if len(e.link_faces) == 2 and lado[e.link_faces[0].index] != lado[e.link_faces[1].index]:
        e.seam = True
bm.to_mesh(me); bm.free()
me.shade_smooth()
g = bpy.data.objects.new("guante_ok", me); bpy.context.scene.collection.objects.link(g)
bpy.context.view_layer.objects.active = g; g.select_set(True); o.select_set(False)
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
me_uv = bpy.ops.uv.unwrap(method="ANGLE_BASED", margin=0.006)
bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(margin=0.006, rotate=True)
bpy.ops.object.mode_set(mode="OBJECT")
uv = np.array([l.uv[:] for l in me.uv_layers.active.data])
print("GUANTE vértices", len(V2), "triángulos", len(F) * 2, "uv", uv.min(0), uv.max(0))
caras_uv = np.array([list(p.loop_indices) for p in me.polygons]); caras_v = np.array([list(p.vertices) for p in me.polygons])
np.savez_compressed(OUT + "/uv_guante.npz", V=V2, F=caras_v, UV=uv[caras_uv], N=normales(V2, F), dedo=dedos, T=T, DV=DV, LT=LT, X=X, Y=Y, KN=KN, SA=S_A,
    dom=dom, base=base, cara=arriba, kk=kk, lado=lado)
np.savez_compressed(OUT + "/brazo_nu.npz", V=BRAZO_V, F=BRAZO_F, P=BRAZO_P, P_guante=P)
if PARTE == "guante":
    sys.exit(0)

# ---------------------------------------------------------------- 6. manga: tubo de tela simulado
hombro = J[IH["upperarm01"]][0]
def eje_brazo(n):
    """Línea central suave hombro → muñeca (curva del codo redondeada) con marcos."""
    pts = np.array([hombro + (cod - hombro) * 0.12, cod, muneca - ante * 0.026])                     # el puño de la manga tapa el borde del guante
    a, b, c = pts; r = 0.09
    p1 = b + norm(a - b) * r; p2 = b + norm(c - b) * r
    fino = [a + (p1 - a) * t for t in np.linspace(0, 1, 60, endpoint=False)] + \
        [(1 - t) ** 2 * p1 + 2 * t * (1 - t) * b + t * t * p2 for t in np.linspace(0, 1, 60, endpoint=False)] + [p2 + (c - p2) * t for t in np.linspace(0, 1, 60)]
    fino = np.array(fino); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(fino, axis=0), axis=1))]
    s = np.linspace(0, L[-1], n)
    q = np.stack([np.interp(s, L, fino[:, i]) for i in range(3)], 1)
    return q, s, L[-1]

NU, NV = 72, 132
eje, s_e, LT_ = eje_brazo(NV)
tang = norm(np.gradient(eje, axis=0))
ref = norm(np.cross(hombro - cod, muneca - cod))
u0 = norm(ref - tang * (tang @ ref)[:, None]); u1 = np.cross(tang, u0)
bvh = BVHTree.FromPolygons([tuple(p) for p in BRAZO_V], [tuple(f) for f in BRAZO_F])
ang = np.linspace(0, 2 * math.pi, NU, endpoint=False)
R = np.zeros((NV, NU))
for i in range(NV):
    for j in range(NU):
        d = u0[i] * math.cos(ang[j]) + u1[i] * math.sin(ang[j])
        h = bvh.ray_cast(Vector(eje[i] + d * 0.11), Vector(-d), 0.11)
        R[i, j] = 0.11 - h[3] if h[0] is not None else np.nan
for i in range(NV):                                                    # huecos (axila): el promedio del anillo
    f = R[i]; f[np.isnan(f)] = np.nanmedian(f) if np.isfinite(f).any() else 0.05
for i in range(1, NV): 
    R[i] = np.minimum(R[i], 0.075)
from numpy.fft import rfft, irfft
R = np.stack([irfft(np.where(np.arange(NU // 2 + 1) < 6, rfft(r), 0), NU) for r in R])
s_m = s_e / LT_
flojo = 0.0052 + 0.0075 * ss(0.05, 0.22, 1 - s_m)                       # holgura: chica en el puño (entra el guante), grande arriba
RT = R + flojo[:, None]
# semilla de pliegues anchos (≈3 cm, en diagonal): sin esto la tela se arruga en dientecitos del tamaño de la grilla
rng = np.random.default_rng(5); sem = np.zeros((NV, NU))
for _ in range(14):
    f_v = rng.uniform(22, 42); f_u = rng.integers(-2, 3); sem += np.sin(2 * math.pi * f_v * s_e[:, None] * 1.0 + f_u * ang[None, :] + rng.uniform(0, 6.3)) / 14
RT = RT + 0.006 * sem * ss(0.045, 0.12, 1 - s_m)[:, None]
TUBO = eje[:, None, :] + (u0[:, None, :] * np.cos(ang)[None, :, None] + u1[:, None, :] * np.sin(ang)[None, :, None]) * RT[..., None]
np.savez_compressed(OUT + "/manga_ini.npz", TUBO=TUBO, eje=eje, u0=u0, u1=u1, s=s_e)

caras = [[i * NU + j, i * NU + (j + 1) % NU, (i + 1) * NU + (j + 1) % NU, (i + 1) * NU + j] for i in range(NV - 1) for j in range(NU)]
tm = malla("tela", TUBO.reshape(-1, 3), caras)
to = bpy.data.objects.new("tela", tm); bpy.context.scene.collection.objects.link(to)
fijo = to.vertex_groups.new(name="fijo")
for i in range(NV):
    w = max(1.0 if i >= NV - 6 else 0.0, 1.0 if i < 3 else 0.0)
    if w: fijo.add([i * NU + j for j in range(NU)], w, "REPLACE")
co = bpy.data.objects.new("cuerpo", malla("cuerpo", V0, F0)); bpy.context.scene.collection.objects.link(co)
cm = co.modifiers.new("c", "COLLISION"); co.collision.thickness_outer = 0.0022; co.collision.cloth_friction = 12
c = to.modifiers.new("cloth", "CLOTH"); cs_ = c.settings
cs_.quality = 5; cs_.mass = 0.18; cs_.tension_stiffness = 25; cs_.compression_stiffness = 25; cs_.shear_stiffness = 9; cs_.bending_stiffness = 6.0
cs_.tension_damping = cs_.compression_damping = 12; cs_.bending_damping = 0.6; cs_.air_damping = 2.5
cs_.vertex_group_mass = "fijo"; cs_.pin_stiffness = 1.0
cs_.use_dynamic_mesh = False
cs_.shrink_min = -0.06; cs_.shrink_max = -0.06                    # la tela es 6 % más grande que el tubo: hace pliegues
c.collision_settings.use_self_collision = False; c.collision_settings.distance_min = 0.0018
c.collision_settings.collision_quality = 2
bpy.context.scene.gravity = (0, -0.6, 0)
bpy.context.scene.frame_start = 1; bpy.context.scene.frame_end = 45; c.point_cache.frame_end = 45
for fr in range(1, 46):
    bpy.context.scene.frame_set(fr)
dg = bpy.context.evaluated_depsgraph_get()
tv = to.evaluated_get(dg).to_mesh()
TF = np.array([v.co[:] for v in tv.vertices]).reshape(NV, NU, 3)
for _ in range(3):
    m_ = (np.roll(TF, 1, 1) + np.roll(TF, -1, 1)) / 2; v_ = TF.copy(); v_[1:-1] = (TF[:-2] + TF[2:]) / 2
    TF = TF * 0.5 + m_ * 0.25 + v_ * 0.25
print("MANGA movimiento medio (mm)", np.linalg.norm(TF - TUBO, axis=2).mean() * 1000, "máx", np.linalg.norm(TF - TUBO, axis=2).max() * 1000)
np.savez_compressed(OUT + "/manga_fina.npz", T=TF)

# ---------------------------------------------------------------- 7. manga del juego: 1 de cada 2 anillos y columnas + puño (banda) con el borde dado vuelta
def arm_pesos(q):
    r = np.zeros((len(q), len(HU)))
    b2 = BVHTree.FromPolygons([tuple(p) for p in V0], [tuple(f) for f in F0])
    for i, p in enumerate(q):
        l, n_, fi, d_ = b2.find_nearest(Vector(p))
        vs = F0[fi]; w = 1 / (np.linalg.norm(V0[vs] - np.array(l), axis=1) + 1e-4)
        r[i] = (P0[vs] * w[:, None]).sum(0) / w.sum()
    for n in HU:                                                     # la manga no se dobla con la muñeca
        if n.startswith(("wrist", "metacarpal", "finger")):
            r[:, IH["lowerarm02"]] += r[:, IH[n]]; r[:, IH[n]] = 0
    return r / r.sum(1, keepdims=True)
filas = list(range(0, NV - 7, 2)) + [NV - 7, NV - 6, NV - 1]
BJ = TF[filas][:, ::2].copy()
PJ = arm_pesos(BJ.reshape(-1, 3)).reshape(len(filas), NU // 2, -1)
for _ in range(4):
    PJ[1:-1] = PJ[1:-1] * 0.5 + (PJ[:-2] + PJ[2:]) * 0.25
cen = lambda a: a.mean(1, keepdims=True)
rad = lambda a: norm(a - cen(a))
v_de = [f / (NV - 1) * 0.93 for f in filas]
# banda del puño: escalón de 1,3 mm en los últimos 7 anillos y dobladillo hacia adentro
BJ[-2:] += rad(BJ[-2:]) * 0.0014
bor = BJ[-1:] - rad(BJ[-1:]) * 0.0016 + ante * 0.0006
ade = BJ[-1:] - rad(BJ[-1:]) * 0.0030 - ante * 0.014
BJ = np.concatenate([BJ, bor, ade]); PJ = np.concatenate([PJ, PJ[-1:], PJ[-1:]]); v_de += [0.945, 0.99]
nv, nu = BJ.shape[:2]
mv = np.concatenate([BJ, BJ[:, :1]], 1).reshape(-1, 3); mp_ = np.concatenate([PJ, PJ[:, :1]], 1).reshape(-1, len(HU))
nc = nu + 1
mf = [[i * nc + j, i * nc + j + 1, (i + 1) * nc + j + 1, (i + 1) * nc + j] for i in range(nv - 1) for j in range(nu)]
muv = np.array([[j / nu, 1 - v_de[i]] for i in range(nv) for j in range(nc)])
Nm = np.zeros((nv, nc, 3)); g_ = BJ
du = np.roll(g_, -1, 1) - np.roll(g_, 1, 1); dv_ = np.gradient(g_, axis=0)
nn = norm(np.cross(dv_, du)); 
if (nn * rad(BJ)).sum(2).mean() < 0: nn = -nn
Nm[:, :nu] = nn; Nm[:, nu] = nn[:, 0]
print("MANGA vértices", len(mv), "triángulos", len(mf) * 2)
np.savez_compressed(OUT + "/uv_manga.npz", V=mv, F=np.array(mf), UV=muv, N=Nm.reshape(-1, 3), v_de=np.array(v_de), filas=np.array(filas))

# ---------------------------------------------------------------- 8. esqueleto y exportación
GR = {"Brazo": ["upperarm01", "upperarm02"], "Antebrazo1": ["lowerarm01"], "Antebrazo2": ["lowerarm02"], "Mano": ["wrist", "metacarpal1", "metacarpal2", "metacarpal3", "metacarpal4"]}
for d, n in enumerate(["Pulgar", "Indice", "Mayor", "Anular", "Menique"], 1):
    for f in (1, 2, 3): GR["%s%d" % (n, f)] = ["finger%d-%d" % (d, f)]
cab = {k: J[IH[v[0]]][0] for k, v in GR.items()}; col = {k: J[IH[v[-1]]][1] for k, v in GR.items()}
col["Brazo"] = cod; col["Antebrazo1"] = cab["Antebrazo2"]; col["Antebrazo2"] = muneca; col["Mano"] = k3
for ob in list(bpy.data.objects): bpy.data.objects.remove(ob)
arm = bpy.data.armatures.new("Esqueleto"); ao = bpy.data.objects.new("Esqueleto", arm); bpy.context.scene.collection.objects.link(ao)
bpy.context.view_layer.objects.active = ao; bpy.ops.object.mode_set(mode="EDIT")
def plano(dedo):
    n = ["Pulgar", "Indice", "Mayor", "Anular", "Menique"][dedo - 1]
    a, b, c, d_ = cab[n + "1"], cab[n + "2"], cab[n + "3"], col[n + "3"]
    if dedo == 1: return norm(np.cross(norm(d_ - b), -UNA_PULGAR))
    return norm(np.cross(b - a, d_ - b))
for k in GR:
    b = arm.edit_bones.new(k); b.head = cab[k]; b.tail = col[k]
    if k[:-1] in ("Pulgar", "Indice", "Mayor", "Anular", "Menique"):
        n = ["Pulgar", "Indice", "Mayor", "Anular", "Menique"].index(k[:-1]) + 1
        ej = plano(n)                                                 # eje X del hueso = eje de flexión (+ = cerrar)
        b.align_roll(Vector(np.cross(ej, norm(col[k] - cab[k]))))
    else:
        b.align_roll(Vector(dorso))
padre = {"Antebrazo1": "Brazo", "Antebrazo2": "Antebrazo1", "Mano": "Antebrazo2"}
for k in GR:
    p_ = padre.get(k) or (None if k == "Brazo" else ("Mano" if k.endswith("1") else k[:-1] + str(int(k[-1]) - 1)))
    if p_: arm.edit_bones[k].parent = arm.edit_bones[p_]
bpy.ops.object.mode_set(mode="OBJECT")
GK = list(GR)
def sumar(p): return np.stack([p[:, [IH[x] for x in GR[k]]].sum(1) for k in GK], 1)
def obj(nombre, v, f, uv_l, pes, nor=None):
    me = malla(nombre, v, f); me.shade_smooth()
    u = me.uv_layers.new(name="UV")
    u.data.foreach_set("uv", np.asarray(uv_l, np.float32).ravel())
    if nor is not None: me.normals_split_custom_set_from_vertices([tuple(x) for x in nor])
    ob = bpy.data.objects.new(nombre, me); bpy.context.scene.collection.objects.link(ob)
    q = np.argsort(-pes, 1)[:, :4]
    vg = [ob.vertex_groups.new(name=k) for k in GK]
    for i in range(len(v)):
        t_ = pes[i, q[i]].sum()
        for h_ in q[i]:
            if pes[i, h_] > 0.004: vg[h_].add([i], float(pes[i, h_] / t_), "REPLACE")
    ob.parent = ao; mo = ob.modifiers.new("a", "ARMATURE"); mo.object = ao
    mt = bpy.data.materials.new(nombre); me.materials.append(mt)
obj("guante", V2, F, uv[caras_uv].reshape(-1, 2), sumar(P))
obj("manga", mv, np.array(mf), muv[np.array(mf)].reshape(-1, 2), sumar(mp_), Nm.reshape(-1, 3))
np.savez_compressed(OUT + "/esqueleto.npz", nombres=np.array(GK), padre=np.array([GK.index(arm.bones[k].parent.name) if arm.bones[k].parent else -1 for k in GK]),
    M=np.array([np.array(arm.bones[k].matrix_local) for k in GK]), P=sumar(P), largo=np.array([arm.bones[k].length for k in GK]), nudillos=np.array([k2, k3, k4, k5]))
bpy.ops.export_scene.gltf(filepath=OUT + "/brazo.glb", export_yup=False, export_tangents=True, export_skins=True, export_animations=False, export_influence_nb=4)
