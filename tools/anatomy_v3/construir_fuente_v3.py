"""Arma la fuente de la anatomía v3: esqueleto y órganos de un paquete comprado (licencia: sólo uso propio, NO se distribuye
suelto) + lo que le falta (corazón, cerebro, ojos de Tripo3D; vasos de Z-Anatomy). El paquete original NO está en el repo.

Uso: blender -b -P tools/anatomy_v3/construir_fuente_v3.py -- <carpeta del paquete descomprimido> <carpeta de salida>
 - la carpeta de salida (fuentes_privadas/) está en .gitignore. Sólo las mallas ya ajustadas a los personajes
   (assets/anatomy/fit_v3/*.scn, hecho por fit_anatomy_v3.gd) van al juego.
Coordenadas de salida: metros, Y arriba, frente = +Z, persona de 1,75 m con la suela en y = 0.
"""
import bpy, bmesh, json, math, sys
import numpy as np

PKG, OUT = sys.argv[-2], sys.argv[-1]
ROOT = "."
ZG = json.load(open(f"{ROOT}/tools/anatomy/anatomy_groups.json"))
V2 = f"{ROOT}/tools/anatomy_v3/fuentes_tripo"
TRIPO = f"{ROOT}/tools/anatomy_v3/fuentes_tripo"   # corazón, cerebro y ojos de Tripo3D (los de assets/anatomy_v2 se sacaron del juego)
bpy.ops.wm.read_factory_settings(use_empty=True)


def obj_groups(path):
    antes = set(bpy.data.objects)
    bpy.ops.wm.obj_import(filepath=path, use_split_objects=True, use_split_groups=True)
    return {o.name.split(".")[0]: o for o in bpy.data.objects if o not in antes and o.type == "MESH"}


def G(o, scale):
    # el importador de OBJ gira el objeto (no la malla): hay que pasar por la matriz del objeto
    mw = o.matrix_world
    V = np.array([(mw @ v.co)[:] for v in o.data.vertices]) * scale
    return np.stack([V[:, 0], V[:, 2], -V[:, 1]], 1)


def faces(o):
    return [list(p.vertices) for p in o.data.polygons]


def components(o):
    n = len(o.data.vertices)
    parent = list(range(n))
    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]; a = parent[a]
        return a
    for f in faces(o):
        for v in f[1:]:
            parent[find(v)] = find(f[0])
    return np.array([find(i) for i in range(n)])


class Out:
    """Un grupo de salida: vértices (Godot, metros), triángulos, UV opcional."""
    def __init__(s, label, system, bone, V, T, uv=None, tex="", rigid=False):
        s.label, s.system, s.bone, s.V, s.T, s.uv, s.tex, s.rigid = label, system, bone, V, T, uv, tex, rigid


def tri_of(o, mask_v=None):
    """Triángulos (índices de vértice) de un objeto, restringidos a un subconjunto de vértices."""
    me = o.data
    me.calc_loop_triangles()
    T = np.array([t.vertices[:] for t in me.loop_triangles]) if len(me.loop_triangles) else np.zeros((0, 3), int)
    uvl = me.uv_layers.active
    uv = np.zeros((len(me.vertices), 2))
    if uvl:
        for t in me.loop_triangles:
            for li, vi in zip(t.loops, t.vertices):
                uv[vi] = uvl.data[li].uv
    if mask_v is not None:
        keep = mask_v[T].all(1)
        T = T[keep]
    return T, uv


def subset(V, T, uv):
    used = np.unique(T.ravel())
    remap = -np.ones(len(V), int); remap[used] = np.arange(len(used))
    return V[used], remap[T], uv[used]


outs = []


def add_obj(o, label, system, bone, scale, k, tex="", rigid=True, mask=None, shift=None):
    V = G(o, scale) * k
    T, uv = tri_of(o, mask)
    if len(T) == 0:
        return
    V2_, T2, uv2 = subset(V, T, uv)
    outs.append(Out(label, system, bone, V2_, T2, uv2, tex, rigid))


# ---------------------------------------------------------------- paquete: esqueleto y órganos
sk = obj_groups(f"{PKG}/[OBJ] elder_male_skeleton/elder_male_skeleton.obj")
og = obj_groups(f"{PKG}/[OBJ] elder_male_organs/elder_male_organs.obj")
ey = obj_groups(f"{PKG}/[OBJ] elder_male_skin_obj/elder_male_skin_obj.obj")
SC = 0.01
allv = np.concatenate([G(o, SC) for o in list(sk.values())])
K = 1.75 / (allv[:, 1].max() - allv[:, 1].min())
y0 = allv[:, 1].min()
print("ALTURA original", round(allv[:, 1].max() - y0, 3), "escala", round(K, 4))
# todo se baja para que la suela quede en y = 0
def lift(V):
    V[:, 1] -= y0 * K
    return V
_G = G
def G(o, scale):                      # noqa: F811 (los grupos de abajo ya salen elevados)
    return _G(o, scale)


def ext(label, system, bone, name, src, tex="", rigid=True, mask_fn=None, split=None):
    o = src[name]
    V = _G(o, SC) * K
    V[:, 1] -= y0 * K
    T, uv = tri_of(o)
    if split is not None:                        # split: función(V) -> máscara por vértice
        m = split(V)
        keep = m[T].all(1)
        T = T[keep]
    if len(T) == 0:
        return
    Vs, Ts, uvs = subset(V, T, uv)
    outs.append(Out(label, system, bone, Vs, Ts, uvs, tex, rigid))


def ext_components(label_fn, system, bone_fn, name, src, tex="", rigid=True, order="y"):
    o = src[name]
    V = _G(o, SC) * K
    V[:, 1] -= y0 * K
    T, uv = tri_of(o)
    comp = components(o)
    ids = np.unique(comp)
    info = []
    for c in ids:
        m = comp == c
        ctr = V[m].mean(0)
        info.append((c, ctr))
    info.sort(key=lambda t: -t[1][1])
    for i, (c, ctr) in enumerate(info):
        m = comp == c
        keep = m[T].all(1)
        if keep.sum() == 0:
            continue
        Vs, Ts, uvs = subset(V, T[keep], uv)
        outs.append(Out(label_fn(i, ctr), system, bone_fn(i, ctr), Vs, Ts, uvs, tex, rigid))


def side(x):
    return "izq" if x > 0 else "der"


LR = lambda p: ("Left" if p == "L" else "Right")
# huesos largos y sueltos
for p, sd in (("L", "izq"), ("R", "der")):
    B = LR(p)
    ext(f"clavícula {sd}", "hueso", f"{B}Shoulder", f"{p}_clavicle", sk, "Clavicle")
    ext(f"escápula {sd}", "hueso", f"{B}Shoulder", f"{p}_scapula", sk, "Scapula")
    ext(f"húmero {sd}", "hueso", f"{B}Arm", f"{p}_humerus", sk)
    ext(f"radio {sd}", "hueso", f"{B}ForeArm", f"{p}_radius", sk)
    ext(f"cúbito {sd}", "hueso", f"{B}ForeArm", f"{p}_ulna", sk)
    ext(f"huesos de la muñeca {sd}", "hueso", f"{B}Hand", f"{p}_wrist", sk, "Hand", rigid=False)
    ext(f"huesos de la mano {sd} metacarpo", "hueso", f"{B}Hand", f"{p}_metacarpal_bones", sk, "Hand", rigid=False)
    ext_components(lambda i, c, sd=sd: f"dedos de la mano {sd} {i+1:02d}", "hueso", lambda i, c, B=B: f"{B}Hand", f"{p}_finger_bones", sk, "Fingers", rigid=False)
    ext(f"fémur {sd}", "hueso", f"{B}UpLeg", f"{p}_femur", sk, "Femur")
    ext(f"rótula {sd}", "hueso", f"{B}Leg", f"{p}_patella", sk)
    ext(f"tibia {sd}", "hueso", f"{B}Leg", f"{p}_tibia", sk)
    ext(f"peroné {sd}", "hueso", f"{B}Leg", f"{p}_fibula" + ("_" if p == "L" else ""), sk)
    ext(f"huesos del pie {sd} astrágalo", "hueso", f"{B}Foot", f"{p}_talus", sk, "Foot")
    ext(f"huesos del pie {sd} calcáneo", "hueso", f"{B}Foot", f"{p}_calcaneum" + ("_" if p == "R" else ""), sk, "Foot")
    ext(f"huesos del pie {sd} tarso", "hueso", f"{B}Foot", f"{p}_tarsal_bones", sk, "Foot")
    ext(f"huesos del pie {sd} metatarso", "hueso", f"{B}Foot", f"{p}_metatarsal_bones", sk, "Foot")
    ext_components(lambda i, c, sd=sd: f"dedos del pie {sd} {i+1:02d}", "hueso", lambda i, c, B=B: f"{B}ToeBase", f"{p}_phalanges", sk, "Foot")
# cabeza y columna
ext("cráneo", "hueso", "Head", "Skull", sk, "Skull")
ext("mandíbula", "hueso", "Head", "Jaw_bone", sk, "Skull")
ext("dientes superiores", "hueso", "Head", "Upper_teeth", sk, "Skull")
ext("dientes inferiores", "hueso", "Head", "Lower_teeth", sk, "Skull")
ext("hioides", "hueso", "Neck", "Hyoid_bone_skeletal", sk)
ext_components(lambda i, c: f"vértebras cervicales {i+1:02d}", "hueso", lambda i, c: "Neck", "Cervical_spine", sk, "Spine")
ext_components(lambda i, c: f"vértebras torácicas {i+1:02d}", "hueso", lambda i, c: "Spine2" if c[1] > 1.20 else "Spine1", "Thoracic_spine", sk, "Spine")
ext_components(lambda i, c: f"vértebras lumbares {i+1:02d}", "hueso", lambda i, c: "Spine", "Lumbar_spine", sk, "Spine")
ext("discos intervertebrales", "hueso", "Spine1", "Intervertebral_disks", sk, "Spine")
ext("pelvis sacro", "hueso", "Hips", "Sacrum", sk, "Sacrum")
ext("pelvis cóccix", "hueso", "Hips", "Coccyx", sk, "Sacrum")
ext("pelvis pubis", "hueso", "Hips", "Pubic_symphysis", sk)
for sd, f in (("izq", lambda V: V[:, 0] > 0), ("der", lambda V: V[:, 0] <= 0)):
    ext(f"pelvis {sd}", "hueso", "Hips", "Ilium", sk, "Ilium", split=f)
# tórax
ext("esternón", "hueso", "Spine2", "Sternum", sk, "Sternum")
ext("cartílago costal", "hueso", "Spine2", "Costal_cartilage", sk, "Thorax")
th = sk["Thorax"]
Vt = _G(th, SC) * K
comp_t = components(th)
ids = np.unique(comp_t)
cinfo = sorted([(c, Vt[comp_t == c].mean(0)) for c in ids], key=lambda t: -t[1][1])
cnt = {"izq": 0, "der": 0}
Tt, uvt = tri_of(th)
Vt[:, 1] -= y0 * K
for c, ctr in sorted(cinfo, key=lambda t: (-t[1][0] > 0, -t[1][1])):
    sd = side(ctr[0])
    cnt[sd] += 1
    keep = (comp_t == c)[Tt].all(1)
    if keep.sum() == 0:
        continue
    Vs, Ts, uvs = subset(Vt, Tt[keep], uvt)
    outs.append(Out(f"costillas {sd} {cnt[sd]:02d}", "hueso", "Spine2" if ctr[1] > 1.12 else "Spine1", Vs, Ts, uvs, "Thorax", True))

# ---------------------------------------------------------------- palmas hacia el cuerpo
# El paquete trae la mano en supinación (palma hacia adelante). Los personajes, con los brazos abajo, tienen la palma
# hacia el muslo: se giran radio, cúbito, muñeca, metacarpo y dedos 90° sobre el eje codo → muñeca.
def rodrigues(P, a0, k, ang):
    k = k / np.linalg.norm(k)
    v = P - a0
    c, s_ = math.cos(ang), math.sin(ang)
    return a0 + v * c + np.cross(k, v) * s_ + np.outer(v @ k, k) * (1 - c)


for sd, sg in (("izq", 1.0), ("der", -1.0)):
    hum = np.concatenate([o.V for o in outs if o.label == f"húmero {sd}"])
    fore = [o for o in outs if o.label.startswith((f"radio {sd}", f"cúbito {sd}", f"huesos de la muñeca {sd}", f"huesos de la mano {sd}", f"dedos de la mano {sd}"))]
    rad = np.concatenate([o.V for o in outs if o.label.startswith((f"radio {sd}", f"cúbito {sd}"))])
    elbow = hum[hum[:, 1].argmin()]
    wrist = rad[rad[:, 1].argmin()]
    for o in fore:
        o.V = rodrigues(o.V, elbow, wrist - elbow, math.radians(90.0 * sg))

# ---------------------------------------------------------------- órganos del paquete
# Órganos que se atan RÍGIDOS a un solo hueso del personaje (el mismo que las costillas / el cráneo / la pelvis): así no
# se salen de la caja torácica cuando el personaje apunta o se agacha (si tomaran los pesos de piel del hombro, sí).
# Los intestinos y los vasos quedan con pesos suaves (cruzan articulaciones).
RIGIDOS = ("pulmón", "corazón", "hígado", "estómago", "bazo", "páncreas", "vesícula", "esófago", "órganos de tórax", "riñón",
           "tiroides", "tráquea", "cerebro", "cerebelo", "ojo", "vejiga", "testículos", "miembro", "órganos de pelvis")


def org(label, bone, name, tex="", split=None, system="organo"):
    ext(label, system, bone, name, og, tex, rigid=label.startswith(RIGIDOS), split=split)

org("tráquea y laringe cricoides", "Neck", "Cricoid_cartilage"); org("tráquea y laringe tiroides cartílago", "Neck", "Thyroid_cartilage")
org("tráquea y laringe epiglotis", "Neck", "Epiglottis"); org("tráquea y laringe aritenoides", "Neck", "Arytenoid_cartilage")
org("tráquea y laringe faringe", "Neck", "Pharynx"); org("tiroides", "Neck", "Thyroid"); org("esófago", "Spine2", "Esophagus")
org("órganos de tórax timo", "Spine2", "Thymus")
for sd, f in (("izq", lambda V: V[:, 0] > 0), ("der", lambda V: V[:, 0] <= 0)):
    org(f"pulmón {sd}", "Spine2", "Lungs", split=f)
    org(f"pulmón {sd} bronquios", "Spine2", "Bronchi", split=f)
    org(f"riñón {sd}", "Spine1", "Kidneys", split=f)
    org(f"riñón {sd} suprarrenal", "Spine1", "Adrenal_glands", split=f)
    org(f"testículos {sd}", "Hips", "Testis", split=f)
    org(f"testículos {sd} epidídimo", "Hips", "Epididymis", split=f)
    org(f"órganos de pelvis {sd} conducto", "Hips", "Vas_deferens", split=f)
    org(f"órganos de pelvis {sd} vesícula seminal", "Hips", "Seminal_vesicle", split=f)
    org(f"órganos de abdomen {sd} uréter", "Spine1", "Ureter", split=f)
org("hígado derecho", "Spine2", "Liver_right"); org("hígado izquierdo", "Spine2", "Liver_left")
org("vesícula", "Spine1", "Gallbladder"); org("estómago", "Spine1", "Stomach"); org("páncreas", "Spine1", "Pancreas")
org("bazo", "Spine1", "Spleen"); org("intestinos delgado", "Spine1", "Small_intestine"); org("intestinos grueso", "Spine1", "Colon")
org("intestinos apéndice", "Spine1", "Appendix"); org("vejiga", "Hips", "Bladder"); org("órganos de pelvis próstata", "Hips", "Prostate")
org("órganos de pelvis uretra", "Hips", "Urethra"); org("órganos de pelvis conducto eyaculador", "Hips", "Ejaculatory_duct")
org("miembro cuerpo cavernoso", "Hips", "Corpus_cavernosum"); org("miembro cuerpo esponjoso", "Hips", "Corpus_spongiosum"); org("miembro glande", "Hips", "Glans_penis")

# ---------------------------------------------------------------- lo que falta: corazón, cerebro, ojos (Tripo3D)
def tripo(name, yaw):
    antes = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=f"{TRIPO}/{name}.glb")
    nuevos = [o for o in bpy.data.objects if o not in antes and o.type == "MESH"]   # ¡la recién importada, no la última de la escena!
    assert len(nuevos) == 1, name
    o = nuevos[0]
    V = np.array([(o.matrix_world @ v.co)[:] for v in o.data.vertices])
    Vg = np.stack([V[:, 0], V[:, 2], -V[:, 1]], 1)
    T, uv = tri_of(o)
    bpy.data.objects.remove(o, do_unlink=True)
    t = math.radians(yaw); c, s = math.cos(t), math.sin(t)
    Vg = np.stack([Vg[:, 0] * c + Vg[:, 2] * s, Vg[:, 1], -Vg[:, 0] * s + Vg[:, 2] * c], 1)
    return Vg, T, uv


def fit_box(Vg, size, ctr, tilt=0.0):
    if tilt:
        t = math.radians(tilt); c, s = math.cos(t), math.sin(t)
        Vg = np.stack([Vg[:, 0] * c - Vg[:, 1] * s, Vg[:, 0] * s + Vg[:, 1] * c, Vg[:, 2]], 1)
    mn, mx = Vg.min(0), Vg.max(0)
    return (Vg - (mn + mx) / 2) * (np.array(size) / (mx - mn)) + np.array(ctr)


def part(label):
    return np.concatenate([o.V for o in outs if o.label.startswith(label)])


lungs = part("pulmón izq"); lungs_r = part("pulmón der")
lall = np.concatenate([lungs, lungs_r])
lc = (lall.min(0) + lall.max(0)) / 2
ls = lall.max(0) - lall.min(0)
V, T, uv = tripo("corazon", 180)
outs.append(Out("corazón", "organo", "Spine2", fit_box(V, (0.10, 0.14, 0.075), (lc[0] + 0.03, lc[1] - 0.05, lc[2] + 0.03), -35), T, uv, "corazon", True))
sku = part("cráneo")
sc_ = (sku.min(0) + sku.max(0)) / 2
V, T, uv = tripo("cerebro", 270)
cut = V[:, 1].min() + 0.30 * (V[:, 1].max() - V[:, 1].min())
Vb = fit_box(V, (0.14, 0.115, 0.17), (sc_[0], sc_[1] + 0.025, sc_[2] - 0.005))
low = Vb[:, 1] < Vb[:, 1].min() + 0.30 * (Vb[:, 1].max() - Vb[:, 1].min())
for nm, m in (("cerebelo y tronco cerebral", low), ("cerebro", ~low)):
    keep = (m[T].all(1)) if nm == "cerebro" else (m[T].all(1))
    if keep.any():
        Vs, Ts, uvs = subset(Vb, T[keep], uv)
        outs.append(Out(nm, "organo", "Head", Vs, Ts, uvs, "cerebro", True))
# ojos: en el lugar exacto de los globos del paquete (cada uno 26 mm)
# (la piel del paquete viene en otra unidad: sólo se usa la separación de los ojos, ±3,3 cm)
sk_front = sku[:, 2].max()
V, T, uv = tripo("ojos", 270)
Vl = V[:, 0] > V[:, 0].mean()
for sgn, nm in ((1, "ojo izq"), (-1, "ojo der")):
    ctr = np.array([sgn * 0.033, sc_[1] - 0.018, sk_front - 0.022])
    m = Vl if sgn > 0 else ~Vl
    keep = m[T].all(1)
    if not keep.any():
        continue
    Vs, Ts, uvs = subset(V, T[keep], uv)
    mn, mx = Vs.min(0), Vs.max(0)
    body = Vs
    f = 0.026 / min((mx - mn)[1], (mx - mn)[2])
    outs.append(Out(nm, "organo", "Head", (Vs - (mn + mx) / 2) * f + ctr, Ts, uvs, "ojos", True))
    print("OJO", nm, ctr.round(3))

# ---------------------------------------------------------------- médula espinal (no es «sistema nervioso» visible: sólo se
# dibuja si la hiere un disparo; hace falta para la parálisis). Tubo de 6 mm por el canal vertebral del paquete, de C1 a L2.
def tubo(pts, r, seg=10):
    pts = np.array(pts)
    V, T = [], []
    for i, p in enumerate(pts):
        t = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]
        t /= np.linalg.norm(t)
        a = np.cross(t, [1.0, 0, 0]); a /= np.linalg.norm(a)
        b = np.cross(t, a)
        for k in range(seg):
            ang = 2 * math.pi * k / seg
            V.append(p + (a * math.cos(ang) + b * math.sin(ang)) * r)
    for i in range(len(pts) - 1):
        for k in range(seg):
            a0, a1 = i * seg + k, i * seg + (k + 1) % seg
            b0, b1 = a0 + seg, a1 + seg
            T += [[a0, b0, a1], [a1, b0, b1]]
    return np.array(V), np.array(T)


canal = []
for prefijo in ("vértebras cervicales", "vértebras torácicas", "vértebras lumbares"):
    for o in sorted([o for o in outs if o.label.startswith(prefijo)], key=lambda o: -o.V[:, 1].mean()):
        v = o.V
        # el canal está detrás del cuerpo vertebral: el centro de la vértebra corrido hacia atrás un 15 % de su fondo
        c = (v.min(0) + v.max(0)) / 2
        c[2] -= 0.15 * (v[:, 2].max() - v[:, 2].min())
        canal.append(c)
canal = canal[:7 + 12 + 2]
Vm, Tm = tubo(canal, 0.006)
outs.append(Out("médula espinal", "nervio", "Spine1", Vm, Tm, np.zeros((len(Vm), 2)), "", False))

# ---------------------------------------------------------------- vasos de Z-Anatomy llevados al cuerpo nuevo
zm = ZG["marks"]
def jt(parts, rx):
    arr = [o.V for o in outs if o.label.startswith(parts)]
    return np.concatenate(arr)
am = {}
for sd, key in (("izq", "Left"), ("der", "Right")):
    hum = jt(f"húmero {sd}", 0); rad = np.concatenate([jt(f"radio {sd}", 0), jt(f"cúbito {sd}", 0)])
    hand = np.concatenate([jt(f"dedos de la mano {sd}", 0), jt(f"huesos de la mano {sd}", 0)])
    fem = jt(f"fémur {sd}", 0); tib = jt(f"tibia {sd}", 0)
    tal = jt(f"huesos del pie {sd} astrágalo", 0)
    ank = (tal.min(0) + tal.max(0)) / 2                 # tobillo: centro del astrágalo (la tibia sólo daba el maléolo)
    ank[1] = tal[:, 1].max()
    toes = jt(f"dedos del pie {sd}", 0)
    toe = toes[toes[:, 2].argmax()]                      # punta del pie (dedo más adelantado)
    am[key] = {"toe": toe, "shoulder": hum[hum[:, 1].argmax()], "elbow": hum[hum[:, 1].argmin()], "wrist": rad[rad[:, 1].argmin()],
               "tip": hand[hand[:, 1].argmin()], "hip": fem[fem[:, 1].argmax()], "knee": fem[fem[:, 1].argmin()], "ankle": ank}
vm = lambda a: np.array(a)
zhip = (vm(zm["Left"]["hip"]) + vm(zm["Right"]["hip"])) / 2; zsh = (vm(zm["Left"]["shoulder"]) + vm(zm["Right"]["shoulder"])) / 2
ahip = (am["Left"]["hip"] + am["Right"]["hip"]) / 2; ash = (am["Left"]["shoulder"] + am["Right"]["shoulder"]) / 2
S_BODY = np.linalg.norm(ash - ahip) / np.linalg.norm(zsh - zhip)


def rot_between(a, b):
    a = a / np.linalg.norm(a); b = b / np.linalg.norm(b)
    v = np.cross(a, b); c = float(a @ b)
    if np.linalg.norm(v) < 1e-9:
        return np.eye(3)
    vx = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + vx + vx @ vx * (1 / (1 + c))


def map_seg(P, a0, a1, k0, k1):
    da, dk = a1 - a0, k1 - k0
    t = ((P - a0) @ da) / (da @ da)
    rad = (P - a0) - np.outer(t, da)
    R = rot_between(da, dk)
    return k0 + np.outer(t, dk) + (rad @ R.T) * S_BODY


def map_point(P, label):
    sd = "izq" if label.endswith("izq") else "der"; key = "Left" if sd == "izq" else "Right"
    z, a = zm[key], am[key]
    zv = {k: vm(v) for k, v in z.items()}
    if "antebrazo" in label:
        return map_seg(P, zv["elbow"], zv["wrist"], a["elbow"], a["wrist"])
    if "brazo" in label:
        return map_seg(P, zv["shoulder"], zv["elbow"], a["shoulder"], a["elbow"])
    if "mano" in label:
        return map_seg(P, zv["wrist"], zv["tip"], a["wrist"], a["tip"])
    if "muslo" in label:
        return map_seg(P, zv["hip"], zv["knee"], a["hip"], a["knee"])
    if "rodilla" in label or "pierna" in label:
        return map_seg(P, zv["knee"], zv["ankle"], a["knee"], a["ankle"])
    if "pie" in label:
        return (P - zv["ankle"]) * S_BODY + a["ankle"]
    return (P - zhip) * S_BODY + ahip


bpy.ops.import_scene.gltf(filepath=f"{ROOT}/tools/anatomy/anatomy_src.glb")
zobjs = {o.name: o for o in bpy.data.objects if o.type == "MESH"}
# sólo arterias y venas principales (aorta, cuello, brazos, muslos, piernas, pelvis): el dueño no quiere la maraña fina
VASOS_PRINCIPALES = ("aorta", "arterias y venas de cuello", "arterias y venas de brazo", "arterias y venas de antebrazo",
                     "arterias y venas de muslo", "arterias y venas de rodilla", "arterias y venas de pierna", "arterias y venas de pelvis")
for g in ZG["groups"]:
    if g["system"] != "vaso" or g["node"] not in zobjs or not g["label"].startswith(VASOS_PRINCIPALES):
        continue
    o = zobjs[g["node"]]
    P = np.array([(o.matrix_world @ v.co)[:] for v in o.data.vertices]); P = np.stack([P[:, 0], P[:, 2], -P[:, 1]], 1)
    Pm = map_point(P, g["label"])
    T, uv = tri_of(o)
    outs.append(Out(g["label"], "vaso", g["bone"].replace("mixamorig_", ""), Pm, T, uv, "", False))

# ---------------------------------------------------------------- salida
import os
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
groups = []
for i, g in enumerate(outs):
    nid = "w%03d" % i
    b = np.stack([g.V[:, 0], -g.V[:, 2], g.V[:, 1]], 1)
    me = bpy.data.meshes.new(nid)
    me.from_pydata(b.tolist(), [], g.T.tolist())
    me.update()
    uvl = me.uv_layers.new(name="UV")
    for li, loop in enumerate(me.loops):
        uvl.data[li].uv = g.uv[loop.vertex_index]
    for p in me.polygons:
        p.use_smooth = True
    o = bpy.data.objects.new(nid, me)
    bpy.context.scene.collection.objects.link(o)
    groups.append({"node": nid, "label": g.label, "system": g.system, "bone": "mixamorig_" + g.bone, "tris": len(g.T),
                   "center": ((g.V.min(0) + g.V.max(0)) / 2).round(4).tolist(), "parts": [g.label], "tex": g.tex, "rigid": bool(g.rigid)})
marks = {k: {n: v.round(4).tolist() for n, v in d.items()} for k, d in am.items()}
json.dump({"source": "paquete propio (sólo uso interno) + Tripo3D + Z-Anatomy", "marks": marks, "groups": groups},
          open(f"{OUT}/anatomy_v3_groups.json", "w"), ensure_ascii=False, indent=1)
bpy.ops.export_scene.gltf(filepath=f"{OUT}/anatomy_v3_src.glb", export_format="GLB", export_normals=False, export_materials="NONE")
print("FUENTE v3 grupos", len(groups), "triángulos", sum(g["tris"] for g in groups))
from collections import Counter
print("POR SISTEMA", dict(Counter(g["system"] for g in groups)))
