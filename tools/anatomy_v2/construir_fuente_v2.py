"""Arma la «fuente» de la anatomía v2 para el ajuste automático a los personajes (`fit_anatomy_v2.gd`).

Uso: blender -b -P tools/anatomy_v2/construir_fuente_v2.py -- assets/anatomy_v2 <huesos.glb> <huesos.json> <salida_dir>
Salida: <salida_dir>/anatomy_v2_src.glb (un nodo por grupo) y anatomy_v2_groups.json (etiqueta, sistema, hueso Mixamo, textura,
puntos de referencia de las articulaciones). Mismo formato que tools/anatomy/anatomy_src.glb de Z-Anatomy.

* Huesos: los ya nombrados por `nombrar_huesos.py`.
* Órganos de Tripo (pulmones, intestinos, riñones, corazón, cerebro, ojos) cortados por lado / por región: cada uno es un
  grupo con su etiqueta (las que ya entiende `data/anatomy_damage.json`) y conserva su UV y su textura (`tex`).
* Hígado, estómago, páncreas, vesícula, tiroides, esófago, testículos/miembro, vejiga y vasos: de Z-Anatomy, ya ubicados.
* El esqueleto nuevo tiene las palmas hacia adelante: antebrazos, manos y los vasos de antebrazo se giran 90° sobre su eje para
  que queden con las palmas hacia el cuerpo, como el esqueleto de los personajes.
"""
import bpy
import bmesh
import json
import math
import sys
import numpy as np

DIR, HUESOS, HJSON, OUT = sys.argv[-4], sys.argv[-3], sys.argv[-2], sys.argv[-1]
ZG = json.load(open("tools/anatomy/anatomy_groups.json"))["groups"]
ZMAP = {g["node"]: g for g in ZG}
TEX = "res://assets/anatomy_v2/tex/"
bpy.ops.wm.read_factory_settings(use_empty=True)


def importar(path):
    antes = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    return [o for o in bpy.data.objects if o not in antes and o.type == "MESH"]


def gverts(o):
    V = np.array([(o.matrix_world @ v.co)[:] for v in o.data.vertices])
    return np.stack([V[:, 0], V[:, 2], -V[:, 1]], 1)


def set_g(o, g):
    b = np.stack([g[:, 0], -g[:, 2], g[:, 1]], 1)
    o.matrix_world.identity()
    for v, p in zip(o.data.vertices, b):
        v.co = p
    o.data.update()


def centros_cara(o):
    g = gverts(o)
    F = np.array([list(p.vertices) for p in o.data.polygons])
    return g[F].mean(1)


def cortar(o, mask, nombre):
    """Nuevo objeto con las caras donde mask es True (conserva UV)."""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bm.faces.ensure_lookup_table()
    drop = [bm.faces[i] for i in range(len(bm.faces)) if not mask[i]]
    bmesh.ops.delete(bm, geom=drop, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    me = bpy.data.meshes.new(nombre)
    bm.to_mesh(me)
    bm.free()
    n = bpy.data.objects.new(nombre, me)
    bpy.context.scene.collection.objects.link(n)
    n.matrix_world = o.matrix_world.copy()
    return n


grupos = []        # dict(obj, label, system, bone, tex)


def add(o, label, system, bone, tex=""):
    grupos.append({"obj": o, "label": label, "system": system, "bone": "mixamorig_" + bone, "tex": tex})


# --- huesos
hmeta = {m["node"]: m for m in json.load(open(HJSON))}
for o in importar(HUESOS):
    m = hmeta[o.name]
    add(o, m["label"], "hueso", m["bone"].replace("mixamorig_", ""))

# --- órganos de Tripo
for o in importar(f"{DIR}/pulmones.glb"):
    C = centros_cara(o)
    tr = (np.abs(C[:, 0]) < 0.014) & (C[:, 1] > 1.33)
    add(cortar(o, tr, "traq"), "tráquea y laringe", "organo", "Neck", TEX + "pulmones.jpg")
    add(cortar(o, (~tr) & (C[:, 0] > 0), "pizq"), "pulmón izq", "organo", "Spine2", TEX + "pulmones.jpg")
    add(cortar(o, (~tr) & (C[:, 0] <= 0), "pder"), "pulmón der", "organo", "Spine2", TEX + "pulmones.jpg")
    bpy.data.objects.remove(o, do_unlink=True)
for o in importar(f"{DIR}/intestinos.glb"):
    add(o, "intestinos", "organo", "Spine1", TEX + "intestinos.jpg")
for o in importar(f"{DIR}/rinones.glb"):
    C = centros_cara(o)
    add(cortar(o, C[:, 0] > 0, "rizq"), "riñón izq", "organo", "Spine1", TEX + "rinones.jpg")
    add(cortar(o, C[:, 0] <= 0, "rder"), "riñón der", "organo", "Spine1", TEX + "rinones.jpg")
    bpy.data.objects.remove(o, do_unlink=True)
for o in importar(f"{DIR}/corazon.glb"):
    add(o, "corazón", "organo", "Spine2", TEX + "corazon.jpg")
for o in importar(f"{DIR}/cerebro.glb"):
    C = centros_cara(o)
    lo = C[:, 1] < C[:, 1].min() + 0.30 * (C[:, 1].max() - C[:, 1].min())
    add(cortar(o, lo, "cbll"), "cerebelo y tronco cerebral", "organo", "Head", TEX + "cerebro.jpg")
    add(cortar(o, ~lo, "cbro"), "cerebro", "organo", "Head", TEX + "cerebro.jpg")
    bpy.data.objects.remove(o, do_unlink=True)
for o in importar(f"{DIR}/ojos.glb"):
    C = centros_cara(o)
    add(cortar(o, C[:, 0] > 0, "oizq"), "ojo izq", "organo", "Head", TEX + "ojos.jpg")
    add(cortar(o, C[:, 0] <= 0, "oder"), "ojo der", "organo", "Head", TEX + "ojos.jpg")
    bpy.data.objects.remove(o, do_unlink=True)

# --- de Z-Anatomy (ya ubicados): se conserva su etiqueta y su sistema
ETIQ = {"higado": "hígado", "estomago": "estómago", "pancreas": "páncreas", "vesicula": "vesícula"}
BONE_ORG = {"hígado": "Spine2", "estómago": "Spine1", "páncreas": "Spine1", "vesícula": "Spine1"}
for o in importar(f"{DIR}/digestivo.glb"):
    lb = ETIQ.get(o.name.split(".")[0], o.name)
    add(o, lb, "organo", BONE_ORG[lb])
for arch in ("reproductor", "tiroides_esofago", "vasos"):
    for o in importar(f"{DIR}/{arch}.glb"):
        z = ZMAP[o.name.split(".")[0]]
        add(o, z["label"], z["system"], z["bone"].replace("mixamorig_", ""))

# --- palmas hacia el cuerpo: gira antebrazo, mano y vasos de antebrazo sobre su eje (codo -> muñeca)
def verts_de(prefijo):
    arr = [gverts(g["obj"]) for g in grupos if g["label"].startswith(prefijo)]
    return np.concatenate(arr) if arr else np.zeros((0, 3))


def rot_eje(P, a0, eje, ang):
    k = eje / np.linalg.norm(eje)
    v = P - a0
    c, s = math.cos(ang), math.sin(ang)
    return a0 + v * c + np.cross(k, v) * s + np.outer(v @ k, k) * (1 - c)


for lado, sg in (("izq", 1.0), ("der", -1.0)):
    hum = verts_de("húmero " + lado)
    rad = np.concatenate([verts_de("radio " + lado), verts_de("cúbito " + lado)])
    elbow = hum[hum[:, 1].argmin()]
    wrist = rad[rad[:, 1].argmin()]
    arriba = elbow - wrist
    ang = math.radians(-90.0 * sg)
    for g in grupos:
        lb = g["label"]
        if lb.startswith("radio " + lado) or lb.startswith("cúbito " + lado) or lb.startswith("huesos de la mano " + lado) or lb == "arterias y venas de antebrazo " + lado:
            set_g(g["obj"], rot_eje(gverts(g["obj"]), elbow, arriba, ang))

# el tobillo: la tibia izquierda de Tripo incluye parte del astrágalo; se usa la altura de la más limpia para los dos lados
ANKLE_Y = max(verts_de("tibia izq")[:, 1].min(), verts_de("tibia der")[:, 1].min())

# --- puntos de referencia para el ajuste (mismas definiciones que tools/anatomy/build_anatomy.py)
marks = {}
for lado, key in (("izq", "Left"), ("der", "Right")):
    hum, fem, tib = verts_de("húmero " + lado), verts_de("fémur " + lado), verts_de("tibia " + lado)
    rad = np.concatenate([verts_de("radio " + lado), verts_de("cúbito " + lado)])
    mano = verts_de("huesos de la mano " + lado)
    wrist = rad[rad[:, 1].argmin()]
    marks[key] = {"shoulder": hum[hum[:, 1].argmax()].round(4).tolist(), "elbow": hum[hum[:, 1].argmin()].round(4).tolist(),
                  "wrist": wrist.round(4).tolist(), "tip": mano[mano[:, 1].argmin()].round(4).tolist(),
                  "hip": fem[fem[:, 1].argmax()].round(4).tolist(), "knee": fem[fem[:, 1].argmin()].round(4).tolist(),
                  "ankle": tib[tib[:, 1] < ANKLE_Y + 0.006].mean(0).round(4).tolist()}

# --- nombres de nodo cortos y salida
out_groups = []
for i, g in enumerate(grupos):
    nid = "v%03d" % i
    g["obj"].name = nid
    g["obj"].data.name = nid
    V = gverts(g["obj"])
    out_groups.append({"node": nid, "label": g["label"], "system": g["system"], "bone": g["bone"], "tris": len(g["obj"].data.polygons),
                       "center": ((V.min(0) + V.max(0)) / 2).round(4).tolist(), "parts": [g["label"]], "tex": g["tex"]})
for o in list(bpy.data.objects):
    if o.type == "MESH" and o.name not in {g["node"] for g in out_groups}:
        bpy.data.objects.remove(o, do_unlink=True)
json.dump({"source": "Tripo3D + Z-Anatomy (CC BY-SA 4.0), ver docs/ANATOMIA_V2.md", "marks": marks, "groups": out_groups},
          open(f"{OUT}/anatomy_v2_groups.json", "w"), ensure_ascii=False, indent=1)
bpy.ops.export_scene.gltf(filepath=f"{OUT}/anatomy_v2_src.glb", export_format="GLB", export_normals=False, export_materials="NONE")
print("FUENTE grupos", len(out_groups), "triángulos", sum(g["tris"] for g in out_groups))
for k, v in marks.items():
    print("MARCAS", k, v)
