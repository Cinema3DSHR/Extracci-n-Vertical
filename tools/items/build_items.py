"""Objetos del equipo en Blender (bpy): inyecciones, consumibles, mochilas, chalecos y cinturones.
Genera, para cada objeto, un GLB (assets/props/items/<id>.glb) y un icono PNG con contorno (assets/icons/<id>.png).
Uso:  python3 tools/items/build_items.py [id ...]     (sin argumentos: todos)"""
import bpy, math, sys, os
from mathutils import Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
GLB = os.path.join(ROOT, "assets/props/items")
ICON = os.path.join(ROOT, "assets/icons")
os.makedirs(GLB, exist_ok=True)

def rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))

_mats = {}
def mat(color):
    if color not in _mats:
        m = bpy.data.materials.new(color)
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*rgb(color), 1)
        b.inputs["Roughness"].default_value = 0.9
        _mats[color] = m
    return _mats[color]

def finish(o, color, bevel=0.0):
    o.data.materials.append(mat(color))
    if bevel > 0:
        bv = o.modifiers.new("b", "BEVEL")
        bv.width = bevel
        bv.segments = 2
    bpy.ops.object.shade_smooth() if False else None
    return o

def box(size, loc, color, rot=(0, 0, 0), bevel=0.02):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    return finish(o, color, bevel)

def cyl(r, d, loc, color, rot=(0, 0, 0), v=24, r2=None):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=d, location=loc, rotation=rot, vertices=v)
    else:
        bpy.ops.mesh.primitive_cone_add(radius1=r, radius2=r2, depth=d, location=loc, rotation=rot, vertices=v)
    return finish(bpy.context.active_object, color)

def sph(r, loc, color, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=loc, segments=24, ring_count=12)
    o = bpy.context.active_object
    o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    return finish(o, color)

X90 = (0, math.pi / 2, 0)     # eje del cilindro → X

# ------------------------------------------------------------------ objetos
def syringe(liquid):
    cyl(0.14, 1.0, (0, 0, 0), "#dfe8ee", X90)                       # cuerpo
    cyl(0.147, 0.62, (0.08, 0, 0), liquid, X90)                      # líquido (se ve a través del cuerpo)
    cyl(0.06, 0.9, (-0.7, 0, 0), "#9aa4ad", X90)                     # émbolo
    cyl(0.17, 0.05, (-0.52, 0, 0), "#2b3138", X90)                   # tope
    cyl(0.2, 0.04, (-1.12, 0, 0), "#2b3138", X90)                    # pulgar
    box((0.04, 0.46, 0.08), (0.46, 0, 0), "#2b3138", bevel=0.01)     # aletas
    cyl(0.045, 0.14, (0.57, 0, 0), "#aab4bd", X90, r2=0.03)
    cyl(0.012, 0.55, (0.9, 0, 0), "#c9d1d8", X90, v=8)               # aguja
    for k in (-0.3, -0.1, 0.1, 0.3):                                 # marcas de dosis
        box((0.012, 0.3, 0.012), (k, 0, 0.145), "#1d242b", bevel=0)

def bandage():
    cyl(0.5, 0.5, (0, 0, 0), "#f4f1ea", (math.pi / 2, 0, 0), v=32)
    cyl(0.505, 0.14, (0, 0, 0), "#d8453b", (math.pi / 2, 0, 0), v=32)
    cyl(0.18, 0.52, (0, 0, 0), "#b9b2a4", (math.pi / 2, 0, 0), v=20)
    box((0.62, 0.02, 0.46), (0.52, -0.2, -0.3), "#f4f1ea", rot=(0.2, 0, -0.3), bevel=0)   # punta suelta

def medkit():
    box((1.3, 0.55, 0.95), (0, 0, 0), "#d8453b", bevel=0.09)
    box((1.34, 0.04, 0.12), (0, -0.27, 0.0), "#9e2c25", bevel=0.01)
    box((0.62, 0.04, 0.2), (0, -0.29, 0), "#ffffff", bevel=0.0)
    box((0.2, 0.04, 0.62), (0, -0.295, 0), "#ffffff", bevel=0.0)
    box((0.7, 0.1, 0.1), (0, 0, 0.52), "#2b3138", bevel=0.04)
    for sx in (-0.38, 0.38):
        box((0.1, 0.06, 0.16), (sx, -0.29, 0.2), "#c9d1d8", bevel=0.02)

def surgical():
    box((1.4, 0.6, 1.0), (0, 0, 0), "#2f6f8f", bevel=0.09)
    box((1.46, 0.05, 0.1), (0, -0.3, 0.0), "#1d4a60", bevel=0.01)
    for sx in (-0.45, 0.45):
        box((0.16, 0.07, 0.24), (sx, -0.32, 0.0), "#d5dde3", bevel=0.03)
    box((0.7, 0.1, 0.1), (0, 0, 0.56), "#1d242b", bevel=0.04)
    box((0.34, 0.04, 0.34), (0, -0.32, -0.28), "#ffffff", bevel=0)       # cruz azul
    box((0.26, 0.04, 0.08), (0, -0.345, -0.28), "#2f6f8f", bevel=0)
    box((0.08, 0.04, 0.26), (0, -0.35, -0.28), "#2f6f8f", bevel=0)
    box((0.9, 0.05, 0.08), (0.05, -0.33, 0.28), "#d5dde3", rot=(0, -0.35, 0), bevel=0)  # bisturí
    box((0.3, 0.06, 0.1), (-0.5, -0.33, 0.36), "#1d242b", rot=(0, -0.35, 0), bevel=0.02)

PACKS = {   # nivel → (ancho, alto, fondo, color, color2, bolsillos laterales, bolsillo frontal, rollo superior)
    1: (0.9, 0.9, 0.5, "#c9a56a", "#8a6a3a", 0, 1, False),
    2: (1.1, 1.3, 0.62, "#6f8f4f", "#41562d", 1, 2, False),
    3: (1.3, 1.6, 0.75, "#4d6a94", "#2d4062", 2, 2, True),
    4: (1.6, 2.0, 0.9, "#d9822b", "#2b3138", 2, 3, True)}
def backpack(lv):
    w, h, d, c, c2, side, front, roll = PACKS[lv]
    box((w, d, h), (0, 0, 0), c, bevel=0.1)                                    # cuerpo
    box((w * 1.0, d * 0.55, h * 0.3), (0, -d * 0.18, h * 0.38), c2, bevel=0.08)  # tapa
    for i in range(front):                                                      # bolsillos frontales
        zh = h * (0.5 / front) if front else 0
        box((w * 0.8, d * 0.35, zh), (0, -d * 0.5, -h * 0.28 + i * (h * 0.5 / front) * 0.9), c2, bevel=0.06)
    for s in ([-1, 1] if side else []):
        for k in range(side):
            box((d * 0.4, d * 0.5, h * 0.3), (s * (w * 0.5 + d * 0.15), 0, -h * 0.2 + k * h * 0.34), c2, bevel=0.05)
    for sx in (-0.25, 0.25):                                                    # tirantes
        box((0.12, 0.08, h * 0.85), (sx * w * 1.2, d * 0.5, 0), "#2b3138", bevel=0.02)
    box((0.3, 0.12, 0.18), (0, 0, h * 0.5 + 0.1), "#2b3138", bevel=0.05)        # manija
    if roll:
        cyl(h * 0.14, w * 0.9, (0, -d * 0.1, h * 0.5 + h * 0.12), "#8f969c", (0, math.pi / 2, 0))
    for sx in (-0.3, 0.3):                                                      # hebillas
        box((0.1, 0.05, 0.1), (sx * w, -d * 0.55, h * 0.12), "#e8e3d6", bevel=0.01)

VESTS = {1: ("#7d8b6a", 0), 2: ("#5f6f4d", 2), 3: ("#3d4a35", 4)}
def vest(lv):
    c, pouches = VESTS[lv]
    box((1.2, 0.35, 1.5), (0, 0, 0), c, bevel=0.12)                              # placa frontal
    box((0.34, 0.4, 0.5), (-0.4, 0.0, 0.85), c, rot=(0, 0.3, 0), bevel=0.06)     # hombros
    box((0.34, 0.4, 0.5), (0.4, 0.0, 0.85), c, rot=(0, -0.3, 0), bevel=0.06)
    box((1.3, 0.4, 0.18), (0, 0, -0.45), "#2b3138", bevel=0.03)                  # faja
    for i in range(pouches):
        px = -0.38 + (i % 2) * 0.76
        pz = 0.15 - (i // 2) * 0.35 if pouches > 2 else -0.05
        box((0.3, 0.2, 0.3), (px, -0.28, pz), "#2b3138", bevel=0.04)
    if lv >= 1:
        box((0.5, 0.04, 0.28), (0, -0.2, 0.3), "#cfd6d9", bevel=0.01)             # placa
    if lv >= 3:
        cyl(0.08, 0.3, (0, -0.3, -0.25), "#d9822b", (math.pi / 2, 0, 0))

BELTS = {1: 1, 2: 2, 3: 3}
def belt(lv):
    bpy.ops.mesh.primitive_torus_add(major_radius=0.9, minor_radius=0.12, major_segments=40, minor_segments=10)
    t = bpy.context.active_object
    t.scale = (1, 1, 1.4)
    bpy.ops.object.transform_apply(scale=True)
    finish(t, "#3b3f45")
    box((0.2, 0.1, 0.26), (0, -0.9, 0), "#c9d1d8", bevel=0.02)                  # hebilla
    for i in range(BELTS[lv]):
        a = math.radians(40 + i * 45)
        box((0.42, 0.3, 0.5), (math.sin(a) * 1.0, -math.cos(a) * 1.0, 0.05), "#6f8f4f" if i != 1 else "#d9822b", rot=(0, 0, -a), bevel=0.06)

ITEMS = {
    "inj_life": lambda: syringe("#e0384d"), "inj_adrenaline": lambda: syringe("#f2b21a"),
    "bandage": bandage, "medkit": medkit, "surgical_kit": surgical,
    "pack_1": lambda: backpack(1), "pack_2": lambda: backpack(2), "pack_3": lambda: backpack(3), "pack_4": lambda: backpack(4),
    "vest_1": lambda: vest(1), "vest_2": lambda: vest(2), "vest_3": lambda: vest(3),
    "belt_1": lambda: belt(1), "belt_2": lambda: belt(2), "belt_3": lambda: belt(3)}
VIEW = {"inj_life": (0.0, 0.0), "inj_adrenaline": (0.0, 0.0), "belt_1": (0, 0), "belt_2": (0, 0), "belt_3": (0, 0)}

def setup_scene(px):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _mats.clear()
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 24
    sc.cycles.use_denoising = False
    sc.render.resolution_x = sc.render.resolution_y = px
    sc.render.film_transparent = True
    sc.render.use_freestyle = True
    sc.view_settings.view_transform = "Standard"
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    bg = w.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (1, 1, 1, 1)
    bg.inputs[1].default_value = 0.75
    sc.world = w
    fs = sc.view_layers[0].freestyle_settings
    ls = fs.linesets.new("l") if len(fs.linesets) == 0 else fs.linesets[0]
    if ls.linestyle is None:
        ls.linestyle = bpy.data.linestyles.new("ls")
    ls.linestyle.color = (0.07, 0.07, 0.09)
    ls.linestyle.thickness = 2.2
    sc.render.line_thickness_mode = "ABSOLUTE"
    sc.render.line_thickness = 2.2
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = 2.2
    so = bpy.data.objects.new("sun", sun)
    so.rotation_euler = (math.radians(50), math.radians(10), math.radians(-35))
    sc.collection.objects.link(so)
    cam = bpy.data.cameras.new("cam")
    cam.type = "ORTHO"
    co = bpy.data.objects.new("cam", cam)
    sc.collection.objects.link(co)
    sc.camera = co
    return sc, co

def build(id_, px=256):
    sc, co = setup_scene(px)
    ITEMS[id_]()
    objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in objs:
        for m in list(o.modifiers):
            bpy.context.view_layer.objects.active = o
            bpy.ops.object.modifier_apply(modifier=m.name)
    if id_.startswith("inj"):
        for o in objs:
            o.select_set(True)
        bpy.ops.transform.rotate(value=math.radians(-28), orient_axis="Y")
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    ctr = (lo + hi) / 2
    size = {"pack": 2.9, "vest": 2.5, "belt": 2.4}.get(id_.split("_")[0], max((hi - lo).length * 0.8, 0.5))
    co.data.ortho_scale = size * 1.12
    az = math.radians(-35 if id_.startswith(("pack", "vest", "inj")) is False else -30)
    el = math.radians(48 if id_.startswith('belt') else 26)
    dist = 10
    co.location = ctr + Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el))) * dist
    d = ctr - co.location
    co.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(ICON, id_ + ".png")
    bpy.ops.render.render(write_still=True)
    # GLB (sin la cámara ni la luz)
    for o in list(bpy.context.scene.objects):
        o.select_set(o.type == "MESH")
    bpy.ops.export_scene.gltf(filepath=os.path.join(GLB, id_ + ".glb"), use_selection=True, export_format="GLB")
    print("OK", id_)

if __name__ == "__main__":
    ids = [a for a in sys.argv[1:] if a in ITEMS] or list(ITEMS)
    for i in ids:
        build(i)
