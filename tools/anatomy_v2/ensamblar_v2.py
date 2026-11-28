"""Ensambla la anatomía v2: ubica cada pieza en el cuerpo y corrige el esqueleto contra el volumen del músculo.

Uso: blender -b -P tools/anatomy_v2/ensamblar_v2.py -- assets/anatomy_v2/fuentes assets/anatomy_v2

Entrada: las piezas tal como salen de Tripo (corazón, cerebro, ojos, pulmones, intestinos, riñones: sin ubicar) y las ya
ubicadas (esqueleto, vasos, reproductor, digestivo, tiroides/esófago). Salida: las mismas piezas, todas en metros y en coordenadas finales del
cuerpo (Godot: Y arriba, frente = +Z, persona de 1,75 m de pie), listas para pegar a un personaje. El músculo no se toca:
es la referencia del volumen del cuerpo.

La corrección D (ver `deform`) sale de medir, altura por altura, cuánto sobresale el esqueleto del músculo (ver
docs/ANATOMIA_V2.md, «Ajuste contra el músculo»).
"""
import bpy
import math
import sys
import numpy as np

SRC, OUT = sys.argv[-2], sys.argv[-1]
K = 1.75
# las piezas de Tripo vienen normalizadas a 1 m de alto (hay que llevarlas a 1,75 m); las de Z-Anatomy ya están en metros
UNIDAD = {"esqueleto": K, "musculo": K, "pulmones": K, "intestinos": K, "rinones": K, "corazon": K, "cerebro": K, "ojos": K,
          "vasos": 1.0, "reproductor": 1.0, "digestivo": 1.0, "tiroides_esofago": 1.0}


def sstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


# ---- corrección del esqueleto (y -> (a, b): z' = a·z + b)
Z_KNOTS = [(0.0, 1.0, 0.0), (0.70, 1.0, 0.0), (0.85, 1.0, 0.02), (0.90, 1.0, 0.026), (1.0, 1.0, 0.03), (1.1, 1.0, 0.05),
           (1.2, 0.86, 0.045), (1.3, 0.92, 0.030), (1.4, 1.0, 0.024), (1.5, 0.80, 0.012), (1.56, 0.75, 0.034), (1.75, 0.75, 0.034)]
PELVIS_X = 0.88          # ancho de la cadera respecto al músculo
FOREARM_Z = -0.02        # el antebrazo y la mano quedan algo más atrás
SKULL_X = 0.14           # cráneo más angosto (las órbitas quedan a ±0,04 m, como los ojos del músculo)
SKULL_Y = 0.017          # y más bajo


def deform(g):
    x, y, z = g[:, 0].copy(), g[:, 1].copy(), g[:, 2].copy()
    ys = [k[0] for k in Z_KNOTS]
    a = np.interp(y, ys, [k[1] for k in Z_KNOTS])
    b = np.interp(y, ys, [k[2] for k in Z_KNOTS])
    wt = 1.0 - sstep(0.17, 0.22, np.abs(x))            # los brazos no siguen al tronco
    z = z + wt * ((a - 1.0) * z + b)
    pel = (sstep(0.78, 0.88, y) * (1.0 - sstep(1.02, 1.12, y))) * wt
    x = x * (1.0 - (1.0 - PELVIS_X) * pel)
    lift = 0.012 * sstep(0.08, 0.14, np.abs(x)) * (1.0 - sstep(0.23, 0.28, np.abs(x))) * sstep(1.38, 1.43, y) * (1.0 - sstep(1.50, 1.56, y))
    y = y - lift
    ws = sstep(1.50, 1.55, y) * (np.abs(x) < 0.12)
    x = x * (1.0 - SKULL_X * ws)
    y = y - SKULL_Y * sstep(1.50, 1.55, y)
    wa = sstep(0.19, 0.24, np.abs(x)) * (1.0 - sstep(1.12, 1.20, y))
    z = z + FOREARM_Z * wa
    return np.stack([x, y, z], 1)


MUSCULO = None


def volumen_musculo():
    """Extensión x,z del músculo por altura y lado, en brazos y piernas (para meter los vasos adentro)."""
    global MUSCULO
    if MUSCULO is not None:
        return MUSCULO
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=f"{SRC}/musculo.glb")
    o = [o for o in bpy.data.objects if o.type == "MESH"][0]
    a = np.array([(o.matrix_world @ v.co)[:] for v in o.data.vertices])
    M = np.stack([a[:, 0], a[:, 2], -a[:, 1]], 1) * K
    MUSCULO = M
    return M


def dentro_del_musculo(g, margen=0.007):
    M = volumen_musculo()
    out = g.copy()
    for i, p in enumerate(g):
        x, y, z = p
        side = 1.0 if x >= 0 else -1.0
        if abs(x) > 0.17 and y > 0.80:                       # brazo
            m = M[(np.abs(M[:, 1] - y) < 0.02) & (M[:, 0] * side > 0.17)]
        elif y < 0.90 and abs(x) < 0.2:                      # pierna
            m = M[(np.abs(M[:, 1] - y) < 0.02) & (M[:, 0] * side > 0.0) & (np.abs(M[:, 0]) < 0.2)]
        else:
            continue
        if len(m) < 20:
            continue
        lo, hi = np.percentile(m[:, 0] * side, [2, 98])
        out[i, 0] = side * min(max(x * side, lo + margen), hi - margen)
        zlo, zhi = np.percentile(m[:, 2], [2, 98])
        out[i, 2] = min(max(z, zlo + margen), zhi - margen)
    return out


def rot_y(g, deg):
    t = math.radians(deg); c, s = math.cos(t), math.sin(t)
    return np.stack([g[:, 0] * c + g[:, 2] * s, g[:, 1], -g[:, 0] * s + g[:, 2] * c], 1)


def rot_z(g, deg):
    t = math.radians(deg); c, s = math.cos(t), math.sin(t)
    return np.stack([g[:, 0] * c - g[:, 1] * s, g[:, 0] * s + g[:, 1] * c, g[:, 2]], 1)


# nombre del archivo -> ubicación de las piezas de Tripo: (yaw, tamaño x,y,z, centro, inclinación z); None = ya ubicada
PLACE = {
    "pulmones": (270.0, (0.27, 0.36, 0.18), (0.0, 1.30, -0.055), 0.0),
    "intestinos": (270.0, (0.27, 0.24, 0.14), (0.0, 0.975, -0.02), 0.0),
    "rinones": (270.0, (0.19, 0.28, 0.05), (0.0, 1.02, -0.10), 0.0),
    "corazon": (180.0, (0.10, 0.14, 0.075), (0.03, 1.25, 0.005), -35.0),
    "cerebro": (270.0, (0.14, 0.115, 0.17), (0.0, 1.675, -0.045), 0.0),
    "ojos": (270.0, (0.075, 0.026, 0.026), (0.0, 1.615, 0.05), 0.0),
}
SKIP_D = {"musculo"}          # referencia
EXTRA = {"reproductor": {"g098": (0.0, 0.0, 0.025)}}   # genitales externos: más hacia adelante, fuera de la pelvis


EYE_CENTER = (0.036, 1.617, 0.064)    # centro de cada globo ocular (órbitas del cráneo ya corregido, ojos del músculo)
EYE_DIAMETER = 0.026


def place_eyes(allv, obj):
    """Cada globo ocular (con su nervio) es un componente conectado: se escala a 26 mm y se centra en su órbita."""
    g = rot_y(allv[0], 270.0)
    me = obj.data
    pos = {}
    parent = list(range(len(g)))

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a
    for i, p in enumerate(g):
        k = (round(p[0], 4), round(p[1], 4), round(p[2], 4))
        if k in pos:
            parent[find(i)] = find(pos[k])
        else:
            pos[k] = i
    for poly in me.polygons:
        vs = list(poly.vertices)
        for v in vs[1:]:
            parent[find(v)] = find(vs[0])
    labels = np.array([find(i) for i in range(len(g))])
    uniq, counts = np.unique(labels, return_counts=True)
    big = uniq[np.argsort(-counts)][:2]
    cen = {u: g[labels == u].mean(0) for u in big}
    group = np.zeros(len(g), dtype=int)
    for i in range(len(g)):
        if labels[i] in cen:
            group[i] = 1 if labels[i] == (big[0] if cen[big[0]][0] > cen[big[1]][0] else big[1]) else 0
        else:   # hilos sueltos: al globo más cercano
            d0 = np.linalg.norm(g[i] - cen[big[0]]); d1 = np.linalg.norm(g[i] - cen[big[1]])
            group[i] = (1 if cen[big[0]][0] > cen[big[1]][0] else 0) if d0 < d1 else (0 if cen[big[0]][0] > cen[big[1]][0] else 1)
    out = g.copy()
    f = None
    for gi, sx in ((1, 1.0), (0, -1.0)):
        m = group == gi
        body = g[labels == (big[0] if (gi == 1) == (cen[big[0]][0] > cen[big[1]][0]) else big[1])]
        ext = body.max(0) - body.min(0)
        if f is None:
            f = EYE_DIAMETER / min(ext[1], ext[2])     # el globo: alto y fondo (el eje x incluye el nervio)
        c = (body.min(0) + body.max(0)) / 2
        out[m] = (g[m] - c) * f + np.array([sx * EYE_CENTER[0], EYE_CENTER[1], EYE_CENTER[2]])
    print("OJOS componentes", len(uniq), "tamaños", sorted(counts)[-3:])
    return [out]


def process(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=f"{SRC}/{name}.glb")
    objs = [o for o in bpy.data.objects if o.type == "MESH"]
    allv = []
    for o in objs:
        a = np.array([(o.matrix_world @ v.co)[:] for v in o.data.vertices])
        allv.append(np.stack([a[:, 0], a[:, 2], -a[:, 1]], 1) * UNIDAD[name])   # Blender -> Godot, metros del cuerpo
    for o in objs:
        o.matrix_world.identity()
    if name == "ojos":
        allv = place_eyes(allv, objs[0])
    elif name in PLACE:
        yaw, size, ctr, tilt = PLACE[name]
        allv = [rot_y(rot_z(g, tilt), yaw) for g in allv]
        cat = np.concatenate(allv)
        mn, mx = cat.min(0), cat.max(0)
        sc = np.array(size) / (mx - mn)
        c0 = (mn + mx) / 2
        allv = [(g - c0) * sc + np.array(ctr) for g in allv]
    for o, g in zip(objs, allv):
        g = g.copy()
        if name in EXTRA and o.name in EXTRA[name]:
            g = g + np.array(EXTRA[name][o.name])
        if name not in SKIP_D and name != "ojos":
            g = deform(g)
        if name == "vasos":
            g = dentro_del_musculo(g)
        b = np.stack([g[:, 0], -g[:, 2], g[:, 1]], 1)               # Godot -> Blender (se exporta en metros)
        for v, p in zip(o.data.vertices, b):
            v.co = p
        o.data.update()
    bpy.ops.export_scene.gltf(filepath=f"{OUT}/{name}.glb", export_format="GLB")
    print("LISTO", name, len(objs), "objetos")


volumen_musculo()          # se lee una vez, antes de empezar (cada pieza reinicia la escena)
for n in ["esqueleto", "musculo", "pulmones", "intestinos", "rinones", "corazon", "cerebro", "ojos", "vasos", "reproductor", "digestivo", "tiroides_esofago"]:
    process(n)
