"""Toma piezas de la anatomía de Z-Anatomy que ya usa el juego (tools/anatomy/anatomy_src.glb) y las acomoda sobre el
esqueleto nuevo (assets/anatomy_v2/esqueleto.glb): vasos, aparato reproductor masculino y algunos órganos que faltan.

Uso: blender -b -P tools/anatomy_v2/importar_anatomia_juego.py -- <anatomy_src.glb> <carpeta de salida>

Las dos anatomías tienen proporciones distintas (las piernas y el torso del esqueleto nuevo son algo más largos y el
tronco está más hacia atrás), así que se deforma cada pieza con una correspondencia lineal por tramos en Y y un
corrimiento en Z que depende de la altura. Todo en coordenadas de Godot: Y arriba, frente = +Z, persona de 1,75 m.
"""
import bpy
import sys

SRC, OUT = sys.argv[-2], sys.argv[-1]
# altura en la anatomía del juego -> altura en el esqueleto nuevo (puntos de referencia: suela, tobillo, rodilla, cadera,
# base y tope de las costillas, tope del cráneo)
Y_MAP = [(0.003, 0.0), (0.10, 0.10), (0.44, 0.52), (0.88, 0.94), (1.056, 1.116), (1.446, 1.471), (1.705, 1.75)]
# corrimiento en Z según la altura (el esqueleto nuevo tiene el tronco más atrás que la anatomía del juego)
Z_MAP = [(0.0, -0.010), (0.44, -0.015), (0.88, -0.070), (1.056, -0.080), (1.446, -0.080), (1.705, -0.040)]


def interp(table, v):
    if v <= table[0][0]:
        return table[0][1]
    for (a, fa), (b, fb) in zip(table, table[1:]):
        if v <= b:
            return fa + (fb - fa) * (v - a) / (b - a)
    return table[-1][1] + (v - table[-1][0])


def deform(co):
    x, y, z = co.x, co.z, -co.y                     # Blender (x, y, z) -> Godot (x, y arriba, z frente)
    ny = interp(Y_MAP, y)
    nz = z + interp(Z_MAP, y)
    return (x, -nz, ny)


def mat(name, col, rough=0.5):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Roughness"].default_value = rough
    return m


GRUPOS = {
    "vasos_juego": (["g108", "g116", "g113", "g114", "g111", "g112", "g119", "g120", "g126", "g127", "g124", "g125", "g121"], (0.55, 0.05, 0.07), 0.35),
    "reproductor_juego": (["g098", "g101", "g106"], (0.78, 0.50, 0.46), 0.45),
    "extras_juego": (["g099", "g089"], (0.70, 0.35, 0.30), 0.5),
}
# piezas con color y simplificación propios: nodo -> (nombre, color, proporción de triángulos que se conserva)
DIGESTIVO = {
    "g090": ("higado", (0.45, 0.13, 0.10), 0.30),
    "g088": ("estomago", (0.80, 0.45, 0.42), 0.55),
    "g095": ("pancreas", (0.88, 0.68, 0.32), 0.35),
    "g102": ("vesicula", (0.35, 0.50, 0.10), 1.0),
}
for salida, (nodos, col, rough) in GRUPOS.items():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=SRC)
    m = mat(salida, col, rough)
    for o in list(bpy.data.objects):
        if o.type != "MESH":
            continue
        if o.name not in nodos:
            bpy.data.objects.remove(o, do_unlink=True)
            continue
        me = o.data
        for v in me.vertices:
            v.co = deform(v.co)
        me.materials.clear()
        me.materials.append(m)
        for p in me.polygons:
            p.use_smooth = True
        me.update()
    tris = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
    print("SALIDA", salida, "objetos", len([o for o in bpy.data.objects if o.type == "MESH"]), "triangulos", tris)
    bpy.ops.export_scene.gltf(filepath=f"{OUT}/{salida}.glb", export_format="GLB")

# --- aparato digestivo alto, cada órgano como pieza separada y con su nombre
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
for o in list(bpy.data.objects):
    if o.type != "MESH":
        continue
    if o.name not in DIGESTIVO:
        bpy.data.objects.remove(o, do_unlink=True)
        continue
    nombre, col, ratio = DIGESTIVO[o.name]
    for v in o.data.vertices:
        v.co = deform(v.co)
    o.data.materials.clear()
    o.data.materials.append(mat(nombre, col, 0.4))
    for p in o.data.polygons:
        p.use_smooth = True
    if ratio < 1.0:
        md = o.modifiers.new("simplificar", "DECIMATE")
        md.ratio = ratio
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.modifier_apply(modifier="simplificar")
    o.name = nombre
    o.data.name = nombre
tris = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
print("SALIDA digestivo_juego objetos", len(bpy.data.objects), "triangulos", tris)
bpy.ops.export_scene.gltf(filepath=f"{OUT}/digestivo_juego.glb", export_format="GLB")
