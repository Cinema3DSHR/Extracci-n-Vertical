"""Equipo del operador en Blender (bpy), estilo casi realista con línea fina: cascos, chalecos, cinturones, mochilas e
inyectores/consumibles. Genera por objeto un GLB (assets/props/items/<id>.glb) y un icono PNG (assets/icons/<id>.png).
Uso:  python3 tools/items/build_items.py [id ...]   (sin argumentos: todos)"""
import bpy, bmesh, math, sys, os
from mathutils import Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
GLB = os.path.join(ROOT, "assets/props/items")
ICON = os.path.join(ROOT, "assets/icons")
os.makedirs(GLB, exist_ok=True)

# Paleta apagada y realista (nailon, polímero, metal)
TAN, COY, OLV, RNG, BLK, GRY, STL, WEB = "#8c7b5b", "#9a8660", "#59603f", "#4a5239", "#1f2226", "#4c5157", "#9aa2a8", "#2b2d27"
RED, WHT = "#9b2b25", "#d9d6cb"

def rgb(h):
    h = h.lstrip("#")
    if len(h) == 3:
        h = "".join(c * 2 for c in h)
    return tuple((int(h[i:i + 2], 16) / 255.0) ** 2.2 for i in (0, 2, 4))   # a lineal

_mats = {}
def mat(color, rough=0.85, metal=0.0):
    k = (color, rough, metal)
    if k not in _mats:
        m = bpy.data.materials.new(color)
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*rgb(color), 1)
        b.inputs["Roughness"].default_value = rough
        b.inputs["Metallic"].default_value = metal
        _mats[k] = m
    return _mats[k]

def fin(o, color, bevel=0.0, seg=3, rough=0.85, metal=0.0, smooth=True):
    o.data.materials.append(mat(color, rough, metal))
    if bevel > 0:
        bv = o.modifiers.new("b", "BEVEL")
        bv.width = bevel
        bv.segments = seg
        bv.limit_method = "ANGLE"
    if smooth:
        for p in o.data.polygons:
            p.use_smooth = True
    return o

def box(size, loc, color, rot=(0, 0, 0), bevel=0.015, **k):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    return fin(o, color, bevel, **k)

def cyl(r, d, loc, color, rot=(0, 0, 0), v=32, r2=None, bevel=0.0, **k):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=d, location=loc, rotation=rot, vertices=v)
    else:
        bpy.ops.mesh.primitive_cone_add(radius1=r, radius2=r2, depth=d, location=loc, rotation=rot, vertices=v)
    return fin(bpy.context.active_object, color, bevel, **k)

def sph(r, loc, color, scale=(1, 1, 1), **k):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=loc, segments=40, ring_count=20)
    o = bpy.context.active_object
    o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    return fin(o, color, 0, **k)

def tor(R, r, loc, color, rot=(0, 0, 0), scale=(1, 1, 1), **k):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, major_segments=48, minor_segments=10, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    return fin(o, color, 0, **k)

X90 = (0, math.pi / 2, 0)
Y90 = (math.pi / 2, 0, 0)

def molle(x0, x1, z0, z1, y, rows, color=WEB, cols=None):
    """Tiras de trabillas MOLLE (barritas horizontales cosidas) sobre una cara."""
    for i in range(rows):
        z = z0 + (z1 - z0) * (i + 0.5) / rows
        box((x1 - x0, 0.012, 0.022), ((x0 + x1) / 2, y, z), color, bevel=0.004, seg=1)

def stitched(x0, x1, z, y, color=BLK):
    n = int((x1 - x0) / 0.06)
    for i in range(n):
        box((0.03, 0.006, 0.006), (x0 + 0.03 + i * 0.06, y, z), color, bevel=0, seg=1)

def buckle(loc, color=STL):
    box((0.07, 0.025, 0.05), loc, color, bevel=0.006, seg=1, metal=0.8, rough=0.35)

def pouch(w, h, d, loc, color, flap=True, zip_=False):
    box((w, d, h), loc, color, bevel=0.025)
    if flap:
        box((w * 1.02, d * 1.08, h * 0.38), (loc[0], loc[1] - d * 0.02, loc[2] + h * 0.32), color, bevel=0.02)
        box((w * 0.18, d * 0.12, h * 0.16), (loc[0], loc[1] - d * 0.58, loc[2] + h * 0.24), BLK, bevel=0.01, seg=1)
    if zip_:
        box((w * 0.9, 0.012, 0.012), (loc[0], loc[1] - d * 0.5, loc[2] + h * 0.3), STL, bevel=0, seg=1, metal=0.6)

# ------------------------------------------------------------------ consumibles
def autoinjector(band):
    cyl(0.1, 0.85, (0, 0, 0), "#cfd3d6", X90, bevel=0.01, rough=0.3)                       # cuerpo (polímero claro)
    cyl(0.088, 0.46, (0.02, 0, 0.0), band, X90, v=32, rough=0.15)                           # ventana con el fármaco
    cyl(0.106, 0.12, (-0.34, 0, 0), BLK, X90, bevel=0.01)                                   # tapa trasera
    cyl(0.108, 0.06, (0.3, 0, 0), BLK, X90)
    cyl(0.085, 0.22, (0.5, 0, 0), band, X90, r2=0.06, rough=0.35)                           # tapa de la aguja (de color)
    cyl(0.018, 0.12, (0.64, 0, 0), BLK, X90, v=12)
    box((0.14, 0.215, 0.012), (0.17, 0, 0.0), BLK, bevel=0.003, seg=1)                      # banda de agarre
    for k in range(5):
        box((0.008, 0.2, 0.008), (-0.12 + k * 0.05, 0, 0.1), "#222", bevel=0, seg=1)       # graduación
    box((0.12, 0.2, 0.012), (-0.2, 0, 0.0), WHT, bevel=0.003, seg=1)                        # etiqueta

def bandage():
    # vendaje tipo israelí: rollo elástico oliva con almohadilla y barra roja
    cyl(0.42, 0.34, (0, 0, 0), OLV, Y90, v=40, rough=0.95)
    cyl(0.425, 0.12, (0, 0, 0), "#6d7550", Y90, v=40, rough=0.95)
    cyl(0.16, 0.36, (0, 0, 0), "#3b3a33", Y90, v=24)
    box((0.5, 0.08, 0.32), (0, -0.2, 0.03), WHT, bevel=0.02, rough=0.95)                    # almohadilla
    box((0.52, 0.06, 0.1), (0, -0.25, 0.1), RED, bevel=0.015, rough=0.5)                   # barra de presión
    box((0.7, 0.012, 0.22), (0.55, -0.1, -0.28), OLV, rot=(0.15, 0, -0.35), bevel=0.003, seg=1, rough=0.95)

def medkit():
    # IFAK: bolsa de nailon coyote con cierre, cruz parcheada y trabillas
    box((1.1, 0.42, 0.8), (0, 0, 0), COY, bevel=0.07, rough=0.95)
    box((1.1, 0.43, 0.04), (0, 0, 0.16), "#6e5f43", bevel=0.005, seg=1, rough=0.9)          # costura del cierre
    box((0.05, 0.05, 0.1), (0.45, -0.24, 0.16), STL, bevel=0.01, seg=1, metal=0.8, rough=0.35)  # tirador del cierre
    box((0.36, 0.015, 0.36), (0, -0.215, -0.1), WHT, bevel=0.01, seg=1)                     # parche blanco
    box((0.26, 0.018, 0.09), (0, -0.222, -0.1), RED, bevel=0, seg=1)
    box((0.09, 0.018, 0.26), (0, -0.223, -0.1), RED, bevel=0, seg=1)
    molle(-0.5, 0.5, -0.36, 0.0, -0.22, 3, "#5d5039")
    box((0.5, 0.1, 0.08), (0, 0.0, 0.42), "#4a4030", bevel=0.03, rough=0.9)                # asa
    stitched(-0.5, 0.5, -0.37, -0.215, "#3c3324")

def surgical():
    # maletín rígido negro con trabas, asa y parche de cruz
    box((1.25, 0.5, 0.86), (0, 0, 0), BLK, bevel=0.05, rough=0.55)
    box((1.27, 0.51, 0.05), (0, 0, 0.0), "#101214", bevel=0.005, seg=1, rough=0.5)         # unión tapa/base
    for sx in (-0.42, 0.0, 0.42):
        box((0.12, 0.05, 0.16), (sx, -0.27, 0.0), STL, bevel=0.012, seg=2, metal=0.85, rough=0.3)
    box((0.5, 0.1, 0.07), (0, 0.0, 0.46), "#15171a", bevel=0.03, rough=0.5)
    box((0.3, 0.012, 0.3), (-0.4, -0.256, 0.25), WHT, bevel=0, seg=1)
    box((0.22, 0.014, 0.07), (-0.4, -0.262, 0.25), RED, bevel=0, seg=1)
    box((0.07, 0.014, 0.22), (-0.4, -0.263, 0.25), RED, bevel=0, seg=1)
    box((0.42, 0.012, 0.1), (0.3, -0.256, 0.27), "#2a2d31", bevel=0, seg=1)                 # placa de datos
    for c in range(3):
        box((0.04, 0.012, 0.04), (0.18 + c * 0.12, -0.26, 0.27), "#c0a23a" if c == 0 else "#555", bevel=0, seg=1)

# ------------------------------------------------------------------ cascos
def helmet(lv):
    col = {1: COY, 2: OLV, 3: BLK, 4: "#3a3d40"}[lv]
    rough = 0.6 if lv >= 3 else 0.8
    # casco: casquete (media esfera) + borde + almohadillas
    s = sph(0.62, (0, 0, 0), col, (0.98, 1.16, 0.95), rough=rough)
    me = s.data
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, -0.2), plane_no=(0, 0, 1), clear_inner=True)
    bm.to_mesh(me)
    bm.free()
    tor(0.605, 0.032, (0, 0, -0.2), "#15171a", scale=(0.99, 1.17, 1.0), rough=0.6)               # borde
    box((0.55, 0.22, 0.05), (0, -0.7, -0.14), col, rot=(0.3, 0, 0), bevel=0.02, rough=rough)       # visera frontal corta
    if lv >= 2:
        box((0.06, 0.9, 0.04), (0.0, 0.0, 0.5), "#17191b", bevel=0.01, seg=1)                  # costura central
        for sx in (-1, 1):                                                                       # rieles laterales
            box((0.05, 0.5, 0.08), (sx * 0.6, 0.05, 0.12), "#202327", bevel=0.01, seg=1, metal=0.5, rough=0.4)
        box((0.26, 0.08, 0.2), (0, -0.66, 0.18), "#202327", bevel=0.02, seg=1, metal=0.5, rough=0.4)  # base de visor nocturno
    if lv >= 3:
        for sx in (-1, 1):                                                                       # protectores de oído
            box((0.08, 0.34, 0.3), (sx * 0.64, 0.12, -0.18), "#15171a", rot=(0, 0, sx * 0.1), bevel=0.04)
        box((0.5, 0.3, 0.14), (0, 0.58, 0.04), "#15171a", bevel=0.04)                            # contrapeso trasero
    if lv >= 4:
        box((0.8, 0.12, 0.34), (0, -0.7, 0.04), "#2a2d30", rot=(0.1, 0, 0), bevel=0.04, metal=0.3, rough=0.4)  # visera balística
        box((0.62, 0.05, 0.22), (0, -0.78, 0.04), "#1c1e20", bevel=0.02, rough=0.3)
        for sx in (-1, 1):
            box((0.2, 0.3, 0.22), (sx * 0.58, -0.3, -0.25), "#3a3d40", bevel=0.03)               # carrilleras
    # mentonera
    tor(0.46, 0.012, (0, 0, -0.26), "#2a2218", rot=(0, 0, 0), scale=(1, 1.1, 0.9), rough=0.9)

# ------------------------------------------------------------------ chalecos
VEST = {1: (COY, False, 0), 2: (OLV, True, 3), 3: (TAN, True, 6), 4: (BLK, True, 8)}
def vest(lv):
    col, plates, pouches = VEST[lv]
    D = 0.5        # distancia entre el panel frontal y el trasero (el chaleco rodea el torso)
    # panel frontal y trasero con hombros
    for sy in (0.0, D):
        box((1.12, 0.2, 1.3), (0, sy, 0), col, bevel=0.1, seg=4, rough=0.95)
        for sx in (-1, 1):
            box((0.3, 0.2, 0.46), (sx * 0.38, sy, 0.8), col, rot=(0, sx * 0.25, 0), bevel=0.06, seg=3, rough=0.95)
        box((0.46, 0.21, 0.1), (0, sy, 0.74), "#16181a", bevel=0.04)
    for sx in (-1, 1):                                                                  # hombreras que unen frente y espalda
        box((0.3, D + 0.2, 0.12), (sx * 0.38, D / 2, 0.98), col, bevel=0.04, seg=3, rough=0.95)
        box((0.12, D + 0.22, 0.05), (sx * 0.38, D / 2, 1.05), "#1f2124", bevel=0.015)
    # cummerbund: faja que rodea el torso por los costados
    box((1.3, D + 0.24, 0.3), (0, D / 2, -0.46), "#2b2d27", bevel=0.05, rough=0.95)
    box((1.34, D + 0.28, 0.14), (0, D / 2, -0.46), col, bevel=0.03, rough=0.95)
    for sx in (-1, 1):                                                                  # laterales abiertos con elástico
        box((0.12, D, 1.0), (sx * 0.58, D / 2, 0.05), "#2b2d27", bevel=0.03, rough=0.95)
    buckle((0.62, -0.14, -0.46))
    buckle((-0.62, -0.14, -0.46))
    molle(-0.5, 0.5, -0.4, 0.5, -0.108, 6, "#23251f")
    molle(-0.5, 0.5, -0.4, 0.5, D + 0.108, 6, "#23251f")
    if plates:
        box((0.82, 0.05, 0.9), (0, -0.14, 0.12), "#2c2e30", bevel=0.05, seg=3, rough=0.7)
        box((0.82, 0.05, 0.9), (0, D + 0.14, 0.12), "#2c2e30", bevel=0.05, seg=3, rough=0.7)
        box((0.5, 0.012, 0.28), (0, -0.17, 0.0), "#d9d6cb", bevel=0, seg=1)
    for i in range(min(pouches, 3)):
        pouch(0.26, 0.3, 0.1, (-0.3 + i * 0.3, -0.18, -0.2), col)
    if pouches > 3:
        for i in range(pouches - 3):
            pouch(0.22, 0.2, 0.1, (-0.34 + i * 0.17, -0.18, 0.4), col, flap=False)
    if lv >= 3:
        for sx in (-1, 1):
            box((0.1, 0.18, 0.6), (sx * 0.62, D / 2, 0.1), "#2c2e30", bevel=0.03, rough=0.7)
    if lv >= 4:
        box((0.8, 0.12, 0.3), (0, -0.04, 1.0), "#15171a", bevel=0.05)
        for sx in (-1, 1):
            box((0.3, 0.26, 0.2), (sx * 0.52, D / 2, 0.98), "#15171a", bevel=0.05)

# ------------------------------------------------------------------ cinturones
def belt(lv):
    """Cinturón táctico en anillo abierto: correa con trabillas, hebilla y estuches (cargadores, utilidades, funda)."""
    col = {1: WEB, 2: OLV, 3: BLK}[lv]
    R = 0.95
    t = tor(R, 0.05, (0, 0, 0), col, scale=(1, 1, 2.4), rough=0.95)                       # correa continua
    bm = bmesh.new()
    bm.from_mesh(t.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0.78, 0), plane_no=(0, 1, 0), clear_outer=True)
    bm.to_mesh(t.data)
    bm.free()
    tor(R, 0.052, (0, 0, 0.06), "#16171a", scale=(1, 1, 0.5), rough=0.95)                    # franja interior oscura
    xe = math.sqrt(R * R - 0.78 * 0.78)
    for sgn in (-1, 1):                                                                       # hebilla en los extremos
        box((0.16, 0.1, 0.27), (sgn * xe, 0.78, 0), STL, rot=(0, 0, sgn * 0.9), bevel=0.012, seg=2, metal=0.85, rough=0.3)
    kinds = [("mag", 0.26, 0.42), ("util", 0.34, 0.32), ("mag", 0.26, 0.42), ("holster", 0.38, 0.66), ("util", 0.3, 0.32)][:{1: 2, 2: 3, 3: 5}[lv]]
    angs = [-38, 28, -12, 62, -64][:len(kinds)]
    for (kd, w, h), ang in zip(kinds, angs):
        a = math.radians(ang)
        r = R + 0.13
        loc = (math.sin(a) * r, -math.cos(a) * r, -h * 0.2)
        pouch(w, h, 0.18, loc, col, flap=(kd != "holster"))
        o = bpy.context.active_object
        for ob in [x for x in bpy.context.scene.objects if x.type == "MESH" and (x.location - Vector(loc)).length < 0.45 and x is not None][-4:]:
            pass

# ------------------------------------------------------------------ mochilas
PACKS = {  # nivel: (ancho, alto, fondo, color, color2, bolsillos laterales, frontales, rollo, molle filas) — colores opacos y apagados
    1: (0.78, 0.92, 0.38, "#7d7258", "#5c5340", 0, 1, False, 0),
    2: (0.95, 1.2, 0.5, "#565a44", "#3a3d2e", 1, 2, False, 3),
    3: (1.1, 1.55, 0.6, "#3b3e40", "#26282a", 2, 2, False, 4),
    4: (1.3, 1.95, 0.72, "#474d3a", "#2d3223", 2, 3, True, 5)}
def backpack(lv):
    w, h, d, c, c2, side, front, roll, mrows = PACKS[lv]
    box((w, d, h), (0, 0, 0), c, bevel=0.11, seg=5, rough=0.95)                               # cuerpo
    box((w * 0.98, d * 0.5, h * 0.3), (0, -d * 0.18, h * 0.4), c, bevel=0.1, seg=4, rough=0.95) # tapa
    box((w * 0.96, 0.02, 0.02), (0, -d * 0.5, h * 0.24), "#1a1b17", bevel=0, seg=1)           # cierre
    if mrows:
        molle(-w * 0.4, w * 0.4, -h * 0.34, h * 0.18, -d * 0.52, mrows, c2)
    for i in range(front):                                                                      # bolsillos frontales
        hh = h * 0.42 / front
        pouch(w * 0.8, hh * 0.9, d * 0.34, (0, -d * 0.62, -h * 0.34 + i * (hh * 1.05) + hh * 0.5), c2, flap=False, zip_=True)
    for s in ([-1, 1] if side else []):
        for k in range(side):
            box((d * 0.34, d * 0.55, h * 0.36), (s * (w * 0.5 + d * 0.12), -d * 0.02, -h * 0.2 + k * h * 0.4), c2, bevel=0.05, seg=3, rough=0.95)
        for z in (-0.28, 0.2):                                                                   # correas de compresión
            box((0.06, d * 1.05, 0.02), (s * (w * 0.5 - 0.02), 0, h * z), "#1c1d18", bevel=0, seg=1)
            buckle((s * (w * 0.5 - 0.02), -d * 0.52, h * z))
    for sx in (-0.26, 0.26):                                                                    # tirantes con relleno
        box((0.14, 0.09, h * 0.8), (sx * w * 1.1, d * 0.5, -h * 0.02), "#1d1f1c", bevel=0.04, seg=3, rough=0.95)
    box((0.3, 0.08, 0.16), (0, 0.0, h * 0.52), "#1d1f1c", bevel=0.04, seg=3)                  # asa
    if roll:
        cyl(h * 0.13, w * 0.95, (0, -d * 0.2, h * 0.5 + h * 0.1), "#6e7a6a", (0, math.pi / 2, 0), v=28)
        for sx in (-0.3, 0.3):
            box((0.05, d * 0.5, h * 0.3), (sx * w, -d * 0.2, h * 0.52), "#1c1d18", bevel=0, seg=1)

def backpack_lp(lv):
    """Mochila liviana para la partida (unos cientos de triángulos): cuerpo, tapa, bolsillos y tirantes; sin costuras ni hebillas."""
    w, h, d, c, c2, side, front, roll, mrows = PACKS[lv]
    box((w, d, h), (0, 0, 0), c, bevel=0.07, seg=1, rough=1.0)
    box((w * 0.98, d * 0.5, h * 0.28), (0, -d * 0.2, h * 0.4), c2, bevel=0.06, seg=1, rough=1.0)
    for i in range(front):
        hh = h * 0.42 / front
        box((w * 0.78, d * 0.3, hh * 0.9), (0, -d * 0.6, -h * 0.34 + i * hh * 1.05 + hh * 0.5), c2, bevel=0.04, seg=1, rough=1.0)
    for s_ in ([-1, 1]):
        # correas laterales donde cuelgan las armas (dos tiras verticales por lado)
        for z in (-0.25, 0.15):
            box((0.05, d * 1.02, 0.06), (s_ * (w * 0.5 + 0.01), 0, h * z), "#1c1d1a", bevel=0, seg=1, rough=1.0)
        if side:
            box((d * 0.3, d * 0.5, h * 0.34), (s_ * (w * 0.5 + d * 0.1), -d * 0.02, -h * 0.25), c2, bevel=0.04, seg=1, rough=1.0)
    for sx in (-0.26, 0.26):
        box((0.12, 0.08, h * 0.8), (sx * w * 1.1, d * 0.5, -h * 0.02), "#1d1f1c", bevel=0.03, seg=1, rough=1.0)
    if roll:
        cyl(h * 0.13, w * 0.95, (0, -d * 0.2, h * 0.5 + h * 0.1), "#5c6657", (0, math.pi / 2, 0), v=12, rough=1.0)

ITEMS = {"inj_life": lambda: autoinjector("#b3322d"), "inj_adrenaline": lambda: autoinjector("#d3a21c"),
    "bandage": bandage, "medkit": medkit, "surgical_kit": surgical}
for _l in (1, 2, 3, 4):
    ITEMS["pack_%d_lp" % _l] = (lambda l: lambda: backpack_lp(l))(_l)
    ITEMS["pack_%d" % _l] = (lambda l: lambda: backpack(l))(_l)
    ITEMS["helmet_%d" % _l] = (lambda l: lambda: helmet(l))(_l)
    ITEMS["vest_%d" % _l] = (lambda l: lambda: vest(l))(_l)
for _l in (1, 2, 3):
    ITEMS["belt_%d" % _l] = (lambda l: lambda: belt(l))(_l)
SIZE = {"pack": 2.7, "vest": 3.0, "belt": 2.5, "helmet": 2.0}

def setup_scene(px):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _mats.clear()
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 40
    sc.cycles.use_denoising = False
    sc.render.resolution_x = sc.render.resolution_y = px
    sc.render.film_transparent = True
    sc.render.use_freestyle = True
    sc.view_settings.view_transform = "Standard"
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.92, 0.94, 1.0, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.55
    sc.world = w
    fs = sc.view_layers[0].freestyle_settings
    ls = fs.linesets.new("l") if len(fs.linesets) == 0 else fs.linesets[0]
    if ls.linestyle is None:
        ls.linestyle = bpy.data.linestyles.new("ls")
    ls.linestyle.color = (0.05, 0.05, 0.06)
    ls.linestyle.thickness = 1.25
    ls.select_crease = True
    fs.crease_angle = math.radians(120)
    sc.render.line_thickness_mode = "ABSOLUTE"
    sc.render.line_thickness = 1.25
    for name, en, rot, loc in (("key", 3.0, (50, 10, -35), (0, 0, 0)), ("fill", 0.8, (60, 0, 140), (0, 0, 0))):
        sun = bpy.data.lights.new(name, "SUN")
        sun.energy = en
        so = bpy.data.objects.new(name, sun)
        so.rotation_euler = tuple(math.radians(a) for a in rot)
        sc.collection.objects.link(so)
    cam = bpy.data.cameras.new("cam")
    cam.type = "ORTHO"
    co = bpy.data.objects.new("cam", cam)
    sc.collection.objects.link(co)
    sc.camera = co
    return sc, co

def build(id_, px=320):
    sc, co = setup_scene(px)
    ITEMS[id_]()
    objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in objs:
        bpy.context.view_layer.objects.active = o
        for m in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=m.name)
    if id_.startswith("inj"):
        for o in objs:
            o.select_set(True)
        bpy.ops.transform.rotate(value=math.radians(-30), orient_axis="Y")
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    ctr = (lo + hi) / 2
    kind = id_.split("_")[0]
    size = SIZE.get(kind, max((hi - lo).length * 0.85, 0.5))
    co.data.ortho_scale = size
    az = math.radians(-20 if kind == "belt" else -32)
    el = math.radians(46 if kind == "belt" else 22)
    co.location = ctr + Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el))) * 12
    co.rotation_euler = (ctr - co.location).to_track_quat("-Z", "Y").to_euler()
    if not id_.endswith("_lp"):
        sc.render.filepath = os.path.join(ICON, id_ + ".png")
        bpy.ops.render.render(write_still=True)
    for o in list(bpy.context.scene.objects):
        o.select_set(o.type == "MESH")
    bpy.ops.export_scene.gltf(filepath=os.path.join(GLB, id_ + ".glb"), use_selection=True, export_format="GLB")
    print("OK", id_)

if __name__ == "__main__":
    ids = [a for a in sys.argv[1:] if a in ITEMS] or list(ITEMS)
    for i in ids:
        build(i)
