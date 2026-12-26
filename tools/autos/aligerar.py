"""AUTOS PARA ESCAPAR: carrocería liviana hecha de nuevo a partir de la FORMA de un modelo pesado del dueño (Blender, sólo geometría; no renderiza).
   blender -b --factory-startup -P tools/autos/aligerar.py -- <modelo.glb> <id> <carpeta de salida>
Se tiran rayos desde afuera hacia el eje del auto en una grilla de (largo × vuelta): la malla sale de unos 10.000 triángulos parejos, sin interior ni motor, y
la imagen (2048 × 1024) se pinta con NUESTRA paleta según qué hay en cada punto: pintura, vidrio, plástico, faro. Escudos, patentes y letras se tapan con pintura.
Ni la malla ni las texturas originales entran al juego ni a ningún repositorio."""
import bpy, sys, os, json, math, re
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
src, ID, out = sys.argv[sys.argv.index("--") + 1:][:3]
P = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "autos.json")))[ID]          # largo real, colores, qué se saltea
NU, NA, TU, TA = 104, 48, 2048, 1024; BAJO = 24.0      # grados por debajo del eje que baja la chapa al costado (en las puntas da la vuelta entera)
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=src)
fuera = re.compile(r"(?i)_dam|wheel|hub_|disk|llanta|LTD\+|f_steer|" + P.get("fuera", "zzz")); mal = re.compile(r"(?i)badg|znach|logo|marca|patente|merco|carplate|carpback|plass|tsarap|" + P.get("tapa", "zzz"))
def corre(o):
    while o:
        if fuera.search(o.name): return True
        o = o.parent
    return False
obs = [o for o in bpy.data.objects if o.type == "MESH"]; ruedas = [o for o in obs if re.search(r"(?i)wheel", o.name) or (o.parent and re.search(r"(?i)^wheel", o.parent.name))]
V, F, FM, FUV, FN, mats = [], [], [], [], [], []
def leer(o):
    me = o.data; mw = o.matrix_world; b = len(V); V.extend((mw @ v.co) for v in me.vertices); me.calc_loop_triangles(); uv = me.uv_layers.active.data if me.uv_layers else None
    for t in me.loop_triangles:
        F.append([b + i for i in t.vertices]); m = me.materials[t.material_index] if me.materials else None
        if m not in mats: mats.append(m)
        FN.append(o.name); FM.append(mats.index(m)); FUV.append([tuple(uv[l].uv) for l in t.loops] if uv else None)
[leer(o) for o in obs if not corre(o)]
W = np.array([v[:] for v in V]); lo, hi = np.percentile(W, 0.02, 0), np.percentile(W, 99.98, 0)          # Blender: trompa hacia −y, z arriba
esc = P["largo"] / (hi[1] - lo[1]); cy, cx = (hi[1] + lo[1]) / 2, (hi[0] + lo[0]) / 2
def loc(p): return (-(p[1] - cy) * esc, (p[2] - z0) * esc, (p[0] - cx) * esc * P.get("ancho", 1.0) * SG)
ce = []                                                          # ruedas: centro y radio, medidos o dados
z0 = lo[2]; SG = 1.0
for o in obs:
    if re.search(r"(?i)^wheel (FL|FR|RL|RR)", o.name) or (o.parent and re.search(r"(?i)^wheel (FL|FR|RL|RR)", o.parent.name)): c = np.array([(o.matrix_world @ v.co)[:] for v in o.data.vertices]); ce.append((c.min(0), c.max(0)))
if ce: z0 = min(q[0][2] for q in ce)
if P.get("suelo") is not None: z0 = lo[2] - P["suelo"] / esc
VL = [Vector(loc(v)) for v in V]; bvh = BVHTree.FromPolygons(VL, F); L = P["largo"]; WR = []
for a, b in ce: p, q = loc(a), loc(b); WR.append((round((p[0] + q[0]) / 2, 3), round((q[1] - p[1]) / 2, 3)))
xs = P["ejes"] if P.get("ejes") else sorted({round(sum(w[0] for w in WR if (w[0] > 0) == s) / max(1, sum(1 for w in WR if (w[0] > 0) == s)), 3) for s in (True, False)}) if len({w[0] > 0 for w in WR}) == 2 else [-1.35, 1.35]
if P.get("ejes"): xs = P["ejes"]
rr = P.get("rueda") or round(sum(w[1] for w in WR) / max(1, len(WR)), 3); print("RUEDAS", xs, rr, "medidas", WR)
# ---- colores
IM = {}
def imagen(m):
    if m is None or not m.use_nodes: return None
    for n in m.node_tree.nodes:
        if n.type == "BSDF_PRINCIPLED":
            k = n.inputs["Base Color"]; pend = [l.from_node for l in k.links]
            while pend:
                q = pend.pop()
                if q.type == "TEX_IMAGE" and q.image: return q.image
                pend += [l.from_node for i in q.inputs for l in i.links]
    return None
def info(m):
    if m in IM: return IM[m]
    im = imagen(m); c = (0.5, 0.5, 0.5, 1.0); n = m.name if m else ""
    if m and m.use_nodes:
        b = next((q for q in m.node_tree.nodes if q.type == "BSDF_PRINCIPLED"), None)
        if b:
            c = list(b.inputs["Base Color"].default_value); c[3] = b.inputs["Alpha"].default_value
            for q in m.node_tree.nodes:
                if q.type in ("MIX", "MIX_RGB", "MATH"):
                    for i in q.inputs:
                        if i.type == "RGBA" and not i.links: c[:3] = list(i.default_value)[:3]
                        if q.type == "MATH" and i.type == "VALUE" and not i.links: c[3] = i.default_value
    a = None
    if im: w, h = im.size; a = np.empty(w * h * 4, np.float32); im.pixels.foreach_get(a); a = a.reshape(h, w, 4)
    s = lambda v: 12.92 * v if v < 0.0031308 else 1.055 * v ** (1 / 2.4) - 0.055
    IM[m] = (n, [s(max(0, v)) for v in c[:3]], c[3], a); return IM[m]
PIN, NEG = P["color"], [22, 23, 26]; VID = [30, 38, 46]
pintura = re.compile(r"(?i)remap|3CFF00|" + P.get("pintura", "zzz")); vidrio = re.compile(r"(?i)glass|stecklo|shatter|" + P.get("vidrio", "zzz")); luz = re.compile(r"(?i)light|faro|lamp|fari|svet|" + P.get("luz", "zzz")); negro = re.compile(r"(?i)" + P.get("negro", "zzz")); croma = re.compile(r"(?i)chrome|gress|A3A3A3|" + P.get("cromo", "zzz"))
def color(fi, p, n):
    nom, c, al, a = info(mats[FM[fi]])
    if negro.search(nom) and P.get("tapa_negra") and re.search(P["tapa_negra"], nom): return NEG, "n"
    if (al < 0.8 and re.search(r"(?i)glass|stecklo|windsc", FN[fi])) or re.search(P.get("vidrio_nodo", "zzz"), FN[fi]): return VID, "v"
    if mal.search(nom): return PIN, "t"
    if pintura.search(nom): return PIN, "p"
    if a is not None and FUV[fi]:
        t = [VL[i] for i in F[fi]]; e0, e1, e2 = t[1] - t[0], t[2] - t[0], p - t[0]; d00, d01, d11, d20, d21 = e0.dot(e0), e0.dot(e1), e1.dot(e1), e2.dot(e0), e2.dot(e1); de = d00 * d11 - d01 * d01
        if abs(de) > 1e-14:
            v = (d11 * d20 - d01 * d21) / de; w = (d00 * d21 - d01 * d20) / de; U = FUV[fi]; uu = (1 - v - w) * U[0][0] + v * U[1][0] + w * U[2][0]; vv = (1 - v - w) * U[0][1] + v * U[1][1] + w * U[2][1]; h_, w_ = a.shape[:2]
            q = a[int(vv * h_) % h_, int(uu * w_) % w_]; c = [float(q[k]) * (1.0 if luz.search(nom) else min(1.0, c[k] * 1.1)) for k in range(3)]; al = al * float(q[3])
    if vidrio.search(nom) or (al < 0.8 and a is None and max(c) < 0.3): return VID, "v"
    if al < 0.35: return None, ""
    if negro.search(nom) and not luz.search(nom): return NEG, "n"
    if croma.search(nom): return [176, 180, 186], "c"
    m = max(c); 
    if luz.search(nom):
        if p.x < -0.3 * L and abs(n.x) > 0.25: return ([150, 14, 14] if c[0] > 0.18 or m < 0.5 else [190, 170, 160]), "l"
        k = 70 + 175 * min(1.0, m); return ([k, k * 0.98, k * 0.93] if m > 0.16 else [40, 42, 46]), "l"
    if c[0] > 0.35 and c[0] > 2.2 * c[1] and c[0] > 2.2 * c[2]: return [150, 16, 16], "l"
    if c[0] > 0.5 and c[1] > 0.25 and c[2] < 0.35 * c[0]: return [214, 120, 26], "l"
    g = 0.3 * c[0] + 0.55 * c[1] + 0.15 * c[2]; k = next(q for lim, q in ((0.10, 20), (0.2, 32), (0.34, 52), (0.5, 84), (0.7, 128), (9, 176)) if g < lim); return [k, k * 1.01, k * 1.04], "n"
# ---- rayos
YC = P.get("yc", 0.52); R0 = P.get("punta", 0.62)
def rayo(u, a):
    """u 0…1 de cola a trompa, a = vuelta: origen lejos, hacia el eje; en las puntas los rayos se abren en cuarto de esfera."""
    T = L - 2 * R0; arco = 0.95; tot = T + 2 * arco; s = u * tot; q = max(0.0, 1 - s / arco, (s - arco - T) / arco); b = BAJO + (89.0 - BAJO) * min(1.0, q * 1.6) ** 0.8; g = math.radians(-b + (180 + 2 * b) * a); r = Vector((0, math.sin(g), math.cos(g)))
    if s < arco: t = (1 - s / arco) * math.radians(86); c = Vector((-T / 2, YC, 0)); d = r * math.cos(t) + Vector((-1, 0, 0)) * math.sin(t)
    elif s > arco + T: t = (s - arco - T) / arco * math.radians(86); c = Vector((T / 2, YC, 0)); d = r * math.cos(t) + Vector((1, 0, 0)) * math.sin(t)
    else: c = Vector((-T / 2 + s - arco, YC, 0)); d = r
    return c, d
ANM = P.get("medio", 0.95); ALE = P.get("aleron")
VEN = P.get("ventanas", []); FR = P.get("franja")
def dentro(x, y):
    for g in VEN:
        c = False
        for (x0, y0), (x1, y1) in zip(g, g[1:] + g[:1]):
            if (y0 > y) != (y1 > y) and x < (x1 - x0) * (y - y0) / (y1 - y0) + x0: c = not c
        if c: return True
    return False
def tiro(u, a, con_color=True):
    c, d = rayo(u, a); o = c + d * 4.0; k = 0; prim = None; fino = 0
    while k < 14:
        p, n, fi, _ = bvh.ray_cast(o, -d, 4.0)
        if p is None: break
        k += 1; o = p - d * 0.0015
        if abs(p.z) > ANM and p.y > 0.62 and abs(p.x) < 0.3 * L: continue                       # espejos: van aparte
        if ALE and p.x < ALE[0] and p.y > ALE[1] + ALE[2] * (ALE[0] - p.x): continue             # alerón: va aparte
        if n.dot(d) < 0: n = -n
        if not con_color: return p, n, None, ""
        q, cl = color(fi, p, n)
        if q is None: continue
        if (cl == "v" or info(mats[FM[fi]])[2] < 0.8 and cl != "t") and p.y < P.get("farol_y", 0.93) and (p.x > 0.33 * L or p.x < -0.4 * L): k += 3; continue      # la tulipa del farol es transparente: se ve lo de adentro
        if VEN and abs(d.z) > 0.3 and abs(p.z) > 0.4 and dentro(p.x, p.y): q, cl = VID, "v"
        e_ = next((b for b in P.get("escudos", []) if b[0] <= p.x <= b[1] and b[2] <= p.y <= b[3] and b[4] <= p.z <= b[5]), None)
        if e_: return p, d, NEG if len(e_) > 6 else PIN, "t"
        return p, n, q, cl
    return None, None, None, ""
def rad(p, u, a): c, d = rayo(u, a); return (p - c).dot(d)
def en_arco(p): return p.y < rr * 2 + 0.12 and any(math.hypot(p.x - x, p.y - rr) < rr + P.get("arco", 0.05) for x in xs)
US = np.linspace(0, 1, NU); AS = np.linspace(0, 1, NA); R = np.full((NU, NA), np.nan)
for i, u in enumerate(US):
    for j, a in enumerate(AS):
        l = [rad(p, u, a) for p in [tiro(u + du, a + da, False)[0] for du, da in ((0, 0), (0.004, 0), (-0.004, 0), (0, 0.006), (0, -0.006))] if p is not None]
        if l: R[i, j] = np.median(l)
        c, d = rayo(u, a)
        if not np.isnan(R[i, j]) and en_arco(c + d * R[i, j]) and abs((c + d * R[i, j]).z) > 0.3: R[i, j] = np.nan
R = (R + R[:, ::-1]) / 2 if False else np.where(np.isnan(R), R[:, ::-1], np.where(np.isnan(R[:, ::-1]), R, (R + R[:, ::-1]) / 2))                    # simétrico
for j in range(NA):                                              # sobre las ruedas: la chapa sigue de largo
    b = ~np.isnan(R[:, j]); 
    if b.sum() > 3: R[:, j] = np.interp(US, US[b], R[b, j])
for i in range(NU):
    b = ~np.isnan(R[i]); R[i] = np.interp(AS, AS[b], R[i][b]) if b.sum() > 2 else 0.3
Rm = R.copy()                                                    # picos sueltos (antenas, manijas)
for i in range(1, NU - 1):
    for j in range(1, NA - 1):
        m = np.median(R[i - 1:i + 2, j - 1:j + 2]); 
        if abs(R[i, j] - m) > 0.09: Rm[i, j] = m
R = Rm; FO = P.get("fondo", 0.19)
for i, u in enumerate(US):                                       # por debajo: fondo parejo, sin flecos
    for j, a in enumerate(AS):
        c, d = rayo(u, a)
        if d.y < -0.05:
            t = (FO - c.y) / d.y; p = c + d * t
            if R[i, j] > t: R[i, j] = t
            elif d.y < -0.3 or p.y < FO + 0.1:
                t = min(t, (L / 2 - 0.10 - abs(c.x)) / max(1e-3, abs(d.x)), 0.76 / max(1e-3, abs(d.z)))
                if R[i, j] < t: R[i, j] = t
for j in range(NA):                                              # y el borde de abajo de los paragolpes, suavizado a lo largo
    if j < 9 or j >= NA - 9:
        o_ = R[:, j].copy()
        for i in range(1, NU - 1):
            if US[i] < 0.16 or US[i] > 0.84: R[i, j] = 0.25 * o_[i - 1] + 0.5 * o_[i] + 0.25 * o_[i + 1]
def vent(m, k, f): q = np.pad(m, k, mode="edge"); return f(np.lib.stride_tricks.sliding_window_view(q, (2 * k + 1, 2 * k + 1)), axis=(2, 3))
ce_ = vent(vent(R, 4, np.max), 4, np.min); ce_ = np.minimum(ce_, vent(R, 1, np.median) + 0.16)          # trompa y cola: los huecos de parrillas y tomas se rellenan (van pintados), la forma queda tersa
for _ in range(3): q = np.pad(ce_, 1, mode="edge"); ce_ = (q[:-2, 1:-1] + q[2:, 1:-1] + q[1:-1, :-2] + q[1:-1, 2:]) / 8 + (q[:-2, :-2] + q[2:, 2:] + q[:-2, 2:] + q[2:, :-2]) / 16 + ce_ / 4
pu_ = np.clip((np.abs(US - 0.5) - 0.5 + P.get("punta_lisa", 0.17)) / 0.05, 0, 1)[:, None]; R = R * (1 - pu_) + ce_ * pu_
for _ in range(2):                                              # la chapa, pareja: saca el temblor de los rayos y deja los quiebres grandes
    q = np.pad(R, 1, mode="edge"); g = (q[:-2, 1:-1] + q[2:, 1:-1] + q[1:-1, :-2] + q[1:-1, 2:]) / 8 + (q[:-2, :-2] + q[2:, 2:] + q[:-2, 2:] + q[2:, :-2]) / 16 + R / 4; R = np.where(np.abs(g - R) < 0.016, g, R)
vs, uvs = [], []; LC = P.get("lona")
if LC:                                                           # caja de la camioneta: lona tirante a la altura del borde
    for i, u in enumerate(US):
        for j, a in enumerate(AS):
            c, d = rayo(u, a); p = c + d * float(R[i, j])
            if p.x < LC[0] and p.y > LC[1] and d.y > 0.05: R[i, j] = (LC[1] - c.y) / d.y
for i, u in enumerate(US):
    for j, a in enumerate(AS): c, d = rayo(u, a); p = c + d * float(R[i, j]); vs.append([round(q, 4) for q in p]); uvs.append([round(float(u), 5), round(j / (NA - 1), 5)])
fs = [[i * NA + j, i * NA + j + 1, (i + 1) * NA + j + 1, (i + 1) * NA + j] for i in range(NU - 1) for j in range(NA - 1)]
f = fs[len(fs) // 2]; a, b, c = (Vector(vs[k]) for k in f[:3]); 
if (b - a).cross(c - a).dot(a - Vector((a.x, YC, 0))) < 0: fs = [q[::-1] for q in fs]
fs += [[(0 if e == 0 else (NU - 1) * NA) + j for j in range(NA)][::1 if e == 0 else -1] for e in (0, 1)]                   # tapa las puntas
def tubo_(u, a): i = min(NU - 2, int(u * (NU - 1))); fu = u * (NU - 1) - i; k = a * (NA - 1); j = min(NA - 2, max(0, int(k))); fa = k - j; return (R[i, j] * (1 - fu) + R[i + 1, j] * fu) * (1 - fa) + (R[i, j + 1] * (1 - fu) + R[i + 1, j + 1] * fu) * fa
PA = P.get("parrilla"); CL = {"": 0, "p": 1, "v": 2, "n": 3, "c": 4, "l": 5, "t": 6}
def fila(y):
    """Una fila de la imagen: color, clase, hundimiento y cara (normal) de lo que se ve en cada punto."""
    a = (y + 0.5) / TA; o = np.zeros((TU, 8), np.float32); o[:, 7] = 0
    for x in range(TU):
        u = (x + 0.5) / TU; p, n, q, cl = tiro(u, a); ro = tubo_(u, a); c, d = rayo(u, a); pe = c + d * ro; r_ = ro; nn = d
        if LC and pe.x < LC[0] and pe.y > LC[1] - 0.012 and abs(pe.z) < LC[2]: q, cl = [26, 27, 30] if int((pe.x + 9) / 0.33) % 2 else [30, 31, 35], "t"
        elif en_arco(pe) and abs(pe.z) > 0.35 * P.get("medio", 0.95) and pe.y < rr * 2 + 0.1: q, cl = [9, 9, 10], ""
        elif pe.y < FO + 0.035: q, cl = [14, 14, 15], ""
        elif p is None: q, cl = [12, 12, 13], ""
        else: r_ = (p - c).dot(d); nn = n
        if PA and pe.x > 0.38 * L and abs(pe.z) < PA[0] and PA[1] < pe.y < PA[2]:                # parrilla propia (la de la marca se tapa)
            h_ = (pe.y - PA[1]) / (PA[2] - PA[1]); b_ = min(PA[0] - abs(pe.z), pe.y - PA[1], PA[2] - pe.y); k_ = (h_ * PA[3]) % 1.0
            q, cl = ([150, 154, 160] if b_ < 0.022 else [58, 61, 66] if k_ < 0.30 else [12, 12, 13]), ""; r_ = ro
        if FR and cl in ("p", "t") and FR[0] < abs(pe.z) < FR[1] and n is not None and n.y > 0.35 and pe.y > 0.62: q = FR[2]
        o[x] = (*q, CL[cl], r_ - ro, *nn)
    return o
NP = 4; hijos = []                                               # en cuatro procesos (cada uno, una de cada cuatro filas)
for k in range(NP):
    pid = os.fork()
    if pid == 0:
        try: np.save(os.path.join(out, "_%s_%d.npy" % (ID, k)), np.stack([fila(y) for y in range(k, TA, NP)])); os._exit(0)
        except BaseException as e: print("FALLA", repr(e), flush=True); os._exit(1)
    hijos.append(pid)
assert all(os.waitpid(h, 0)[1] == 0 for h in hijos); D = np.zeros((TA, TU, 8), np.float32)
for k in range(NP): f_ = os.path.join(out, "_%s_%d.npy" % (ID, k)); D[k::NP] = np.load(f_); os.remove(f_)
img, cls, prof, nor = D[..., :3].copy(), D[..., 3].astype(np.uint8), D[..., 4], D[..., 5:]
from numpy.lib.stride_tricks import sliding_window_view as sw
def caja_(m, k): p_ = np.pad(m, k, mode="edge"); return sw(p_, (2 * k + 1, 2 * k + 1)).mean((2, 3))
def suave(m, k):
    """Promedio liviano k veces (3 × 3): saca los dientes de los bordes."""
    for _ in range(k):
        q = np.pad(m, ((1, 1), (1, 1)) + ((0, 0),) * (m.ndim - 2), mode="edge"); q = (q[:-2] + 2 * q[1:-1] + q[2:]) / 4; m = (q[:, :-2] + 2 * q[:, 1:-1] + q[:, 2:]) / 4
    return m
def mayoria(c, k=2):
    """Cada punto toma la clase que más hay alrededor: borra las motas sueltas y deja el contorno redondo."""
    t = [suave((c == v).astype(np.float32), k) for v in range(7)]; return np.argmax(t, 0).astype(np.uint8)
c2 = mayoria(cls, 3); cam = c2 != cls
for v in range(7):                                               # donde cambió la clase, el color sale de los vecinos de la clase que quedó
    m = (cls == v).astype(np.float32); 
    if (cam & (c2 == v)).any(): pe_ = suave(m, 3)[..., None]; co = suave(img * m[..., None], 3) / np.maximum(pe_, 1e-4); img = np.where((cam & (c2 == v))[..., None], co, img)
cls = c2; su = caja_(prof, 7); hu = np.clip((su - prof - 0.0025) / 0.014, 0, 1) * (cls != 0) * (cls != 6)                  # ranuras de puertas, capó y baúl
# la luz de los pliegues: cuánto más clara u oscura es la chapa de verdad que la forma lisa que la reemplaza
XY = np.zeros((TA // 4, TU // 4, 3), np.float32)
for y in range(TA // 4):
    for x in range(TU // 4): u, a = (x + 0.5) * 4 / TU, (y + 0.5) * 4 / TA; c, d = rayo(u, a); XY[y, x] = c + d * tubo_(u, a)
gu, ga = np.gradient(XY, axis=1), np.gradient(XY, axis=0); nl = np.cross(ga, gu); nl /= np.maximum(np.linalg.norm(nl, axis=2, keepdims=True), 1e-6)
eje = XY - np.array([0, YC, 0], np.float32); eje[..., 0] = 0; nl *= np.sign((nl * eje).sum(2, keepdims=True) + 1e-6); nl = suave(nl, 2).repeat(4, 0).repeat(4, 1)
def luz_(n):
    n = n / np.maximum(np.linalg.norm(n, axis=2, keepdims=True), 1e-6); y = n[..., 1]; h = np.abs(n[..., 2]); return 0.42 + 0.44 * (0.5 + 0.5 * y) + 0.16 * np.clip(y, 0, 1) ** 3 + 0.10 * h * np.clip(0.4 + y, 0, 1)
nr = suave(nor, 2); K = np.clip(luz_(nr) / luz_(nl), 0.5, 1.5) ** 1.25; tp = np.clip(suave((cls == 6).astype(np.float32), 6) * 6, 0, 1); K = np.where((cls == 0) | (cls == 2), 1.0, K); K = K * (1 - tp) + tp; hu *= 1 - tp          # donde se tapó un escudo no queda ni el relieve
filo = np.clip((prof - su - 0.004) / 0.02, 0, 1) * (cls == 1)          # cantos que sobresalen: un filo de luz
img *= ((1 - 0.80 * hu) * K * (1 + 0.22 * filo))[..., None]
v_ = cls == 2; al_ = np.zeros((TA, TU), np.float32); al_[:] = XY[..., 1].repeat(4, 0).repeat(4, 1); lg = XY[..., 0].repeat(4, 0).repeat(4, 1)          # vidrio: oscuro abajo, cielo arriba y dos franjas de reflejo inclinadas
t_ = np.clip((al_ - 0.85) / 0.55, 0, 1); fr = np.clip(1 - np.abs(((lg * 1.0 + al_ * 0.9) % 1.15) - 0.30) / 0.10, 0, 1) + 0.6 * np.clip(1 - np.abs(((lg * 1.0 + al_ * 0.9) % 1.15) - 0.50) / 0.035, 0, 1)
vid_ = np.array([13, 17, 22], np.float32) * (1 - t_[..., None]) + np.array([40, 52, 64], np.float32) * t_[..., None] + fr[..., None] * np.array([20, 25, 30], np.float32); borde_ = np.clip(suave((~v_).astype(np.float32), 8) * 2.2, 0, 1)[..., None]
img = np.where(v_[..., None], vid_ * (1 - 0.75 * borde_) + 7 * borde_, img); img = suave(img, 1)
os.makedirs(out, exist_ok=True); PAL = [PIN, NEG, VID, [186, 190, 196], [236, 236, 228], [168, 18, 16], [30, 31, 34], [220, 130, 30], [16, 16, 17], [226, 226, 218], P.get("detalle", PIN)]          # muestrario para las piezas sueltas
tira = np.zeros((64, TU, 3), np.float32)
for k in range(16): tira[:, k * 128:k * 128 + 128] = PAL[min(k, len(PAL) - 1)]
img = np.concatenate([img, tira]); TT = TA + 64; uvs = [[a, round(b * TA / TT, 5)] for a, b in uvs]
I = bpy.data.images.new("i", TU, TT); o_ = np.ones((TT, TU, 4), np.float32); o_[..., :3] = np.clip(img / 255.0, 0, 1); I.pixels.foreach_set(o_.ravel()); I.filepath_raw = os.path.join(out, "auto_%s.png" % ID); I.file_format = "PNG"; I.save()
al = max(v[1] for v in vs); an = max(abs(v[2]) for v in vs); zr = []                                # dónde va la cara de cada rueda
for x in xs: zr.append(round(max(abs(v[2]) for v in vs if abs(v[0] - x) < 0.35 and v[1] < 0.75), 3))
json.dump({"id": ID, "v": vs, "f": fs, "uv": uvs, "ejes": xs, "rueda": rr, "zr": zr, "alto": round(al, 3), "ancho": round(2 * an, 3), "largo": L, **{k: P[k] for k in ("nombre", "patente", "piezas", "llanta") if k in P}}, open(os.path.join(out, "auto_%s.json" % ID), "w"), separators=(",", ":"))
print("LISTO", ID, len(vs), "vértices", sum(len(f) - 2 for f in fs), "triángulos · alto %.2f ancho %.2f" % (al, 2 * an), {k: int((cls == v).sum() * 100 / cls.size) for k, v in CL.items()})
