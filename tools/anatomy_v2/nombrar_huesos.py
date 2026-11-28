"""Pone nombre a cada hueso del esqueleto nuevo y separa lo que Tripo dejó pegado.

Uso: blender -b -P tools/anatomy_v2/nombrar_huesos.py -- assets/anatomy_v2/esqueleto.glb <salida.glb> <salida.json>

* Clasifica cada una de las 98 piezas (cráneo, vértebras, costillas, clavículas, brazos, manos, pelvis, piernas, pies) por
  posición y forma, y le pone el nombre que ya entiende el sistema de daño (`data/anatomy_damage.json` busca por el comienzo
  del nombre: «costillas», «húmero», «fémur»…).
* Dos bloques de costillas (`tripo_part_6` y `tripo_part_8`) salieron pegados: se cortan las zonas de la columna y del esternón,
  cada costilla queda como un componente y el resto de las caras se reparte entre ellas por cercanía.
* Húmero y escápula salieron en una sola pieza (`tripo_part_1` y `_3`): se separan por posición (la escápula está atrás).
* Las vértebras vienen en tramos de varias: se cortan en los valles de la sección (entre vértebra y vértebra).
Todo en coordenadas del cuerpo (metros, Y arriba, frente +Z; la izquierda del cuerpo es +X).
"""
import bpy
import bmesh
import json
import sys
import numpy as np

SRC, DST, JSON = sys.argv[-3], sys.argv[-2], sys.argv[-1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)


def geom(o):
    me = o.data
    V = np.array([(o.matrix_world @ v.co)[:] for v in me.vertices])
    G = np.stack([V[:, 0], V[:, 2], -V[:, 1]], 1)
    F = np.array([list(p.vertices) for p in me.polygons])
    uv = None
    return G, F


def side(x):
    return "izq" if x > 0 else "der"


def classify(name, G, F):
    """-> (etiqueta base, hueso Mixamo)"""
    mn, mx = G.min(0), G.max(0)
    c = (mn + mx) / 2
    s = mx - mn
    n = len(F)
    cx, cy, cz = c
    sd = side(cx)
    L = "Left" if cx > 0 else "Right"
    if cy > 1.50 and n > 3000:
        return "cráneo", "Head"
    if cy > 1.45 and abs(cx) < 0.04:
        return "vértebras cervicales", "Neck"
    if abs(cx) < 0.035 and cz > 0.02 and 1.25 < cy < 1.45:
        return "esternón", "Spine2"
    if 1.42 < cy < 1.46 and s[0] > 0.12 and s[1] < 0.06 and n < 400:
        return "clavícula " + sd, L + "Shoulder"
    if 1.40 < cy < 1.46 and 400 < n < 600 and abs(cx) > 0.05:
        return "clavícula " + sd, L + "Shoulder"
    if name in ("tripo_part_1", "tripo_part_3"):
        return "BRAZO+ESCAPULA", L + "Arm"
    if name in ("tripo_part_6", "tripo_part_8"):
        return "BLOQUE DE COSTILLAS", "Spine2"
    if abs(cx) < 0.035 and cy > 1.17:
        return ("vértebras cervicales", "Neck") if cy > 1.46 else ("vértebras torácicas", "Spine2")
    if abs(cx) < 0.035 and cy > 0.99 and n > 100 and cy < 1.17:
        return "vértebras lumbares", "Spine"
    if abs(cx) < 0.035 and 0.90 < cy < 1.05 and n > 1000:
        return "pelvis sacro", "Hips"
    if 0.85 < cy < 1.08 and abs(cx) < 0.12 and n > 1000:
        return "pelvis " + sd, "Hips"
    if abs(cx) < 0.035 and cy < 1.17:
        return "vértebras lumbares", "Spine"
    # brazos
    if 0.9 < cy < 1.20 and abs(cx) > 0.2 and s[1] > 0.19:
        return ("radio " if abs(cx) > 0.25 else "cúbito ") + sd, L + "ForeArm"
    if cy <= 0.90 and abs(cx) > 0.2:
        return "huesos de la mano " + sd, L + "Hand"
    if 0.95 < cy < 1.20 and abs(cx) > 0.2:
        return "huesos de la mano " + sd, L + "Hand"
    # piernas y pies
    if cy < 0.17:
        return "huesos del pie " + sd, L + "Foot"
    if 0.45 < cy < 0.62 and cz > 0.0 and s[1] < 0.07:
        return "rótula " + sd, L + "Leg"
    if cy > 0.6 and s[1] > 0.3:
        return "fémur " + sd, L + "UpLeg"
    if 0.17 <= cy <= 0.5 and s[1] > 0.3:
        return ("peroné " if abs(cx) > 0.11 and n < 600 else "tibia ") + sd, L + "Leg"
    # costillas sueltas: zona del tórax, lejos de la línea media
    if 1.08 < cy < 1.50 and abs(cx) > 0.03:
        return "costillas " + sd, "Spine2"
    return "OTRO", "Spine"


def face_adjacency(G, F):
    pos = {}
    ids = np.zeros(len(G), dtype=int)
    for i, p in enumerate(G):
        k = tuple(np.round(p, 4))
        ids[i] = pos.setdefault(k, i)
    edge = {}
    adj = [[] for _ in range(len(F))]
    for fi, f in enumerate(F):
        for a in range(len(f)):
            e = tuple(sorted((ids[f[a]], ids[f[(a + 1) % len(f)]])))
            if e in edge:
                adj[fi].append(edge[e]); adj[edge[e]].append(fi)
            else:
                edge[e] = fi
    return adj


def comps(adj, keep):
    lab = -np.ones(len(adj), dtype=int)
    k = 0
    for s in range(len(adj)):
        if not keep[s] or lab[s] >= 0:
            continue
        st = [s]; lab[s] = k
        while st:
            a = st.pop()
            for b in adj[a]:
                if keep[b] and lab[b] < 0:
                    lab[b] = k; st.append(b)
        k += 1
    return lab, k


def voronoi_faces(adj, lab, C):
    """Reparte las caras sin etiqueta entre las componentes por recorrido de a una (multi-origen)."""
    from collections import deque
    out = lab.copy()
    q = deque([i for i in range(len(out)) if out[i] >= 0])
    while q:
        a = q.popleft()
        for b in adj[a]:
            if out[b] < 0:
                out[b] = out[a]; q.append(b)
    return out


def split_ribs(G, F):
    C = G[F].mean(1)
    adj = face_adjacency(G, F)
    sp = (np.abs(C[:, 0]) < 0.04) & (C[:, 2] < -0.07)
    st = (np.abs(C[:, 0]) < 0.11) & (C[:, 2] > 0.04)
    keep = ~(sp | st)
    lab, k = comps(adj, keep)
    sizes = np.bincount(lab[lab >= 0])
    big = [i for i in range(k) if sizes[i] >= 40]
    remap = -np.ones(k, dtype=int)
    for j, i in enumerate(big):
        remap[i] = j
    lab2 = np.array([remap[l] if l >= 0 else -1 for l in lab])
    lab3 = voronoi_faces(adj, lab2, C)
    lab3[lab3 < 0] = 0
    return lab3, len(big)


def split_arm_scapula(G, F, left):
    C = G[F].mean(1)
    s = 1.0 if left else -1.0
    scap = ((C[:, 1] > 1.28) & (s * C[:, 0] < 0.17)) | ((C[:, 1] > 1.415) & (s * C[:, 0] < 0.225))
    return scap


def split_stack(G, F, minlen=0.012):
    """Corta una pila de vértebras en los valles de la sección (por altura)."""
    C = G[F].mean(1)
    y0, y1 = C[:, 1].min(), C[:, 1].max()
    bins = np.arange(y0, y1 + 0.004, 0.004)
    cnt, _ = np.histogram(C[:, 1], bins)
    k = np.ones(3) / 3
    sm = np.convolve(cnt, k, mode="same")
    cuts = []
    for i in range(2, len(sm) - 2):
        if sm[i] < sm[i - 1] and sm[i] <= sm[i + 1] and sm[i] < 0.6 * max(sm[max(0, i - 5):i + 6]):
            y = bins[i] + 0.002
            if not cuts or y - cuts[-1] > 0.02:
                cuts.append(y)
    lab = np.digitize(C[:, 1], cuts)
    return lab


def make_object(name, G, F, faces, src_obj):
    """Crea un objeto con las caras elegidas (conserva material y UV)."""
    me = src_obj.data
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.faces.ensure_lookup_table()
    drop = [bm.faces[i] for i in range(len(F)) if i not in faces]
    bmesh.ops.delete(bm, geom=drop, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    nm = bpy.data.meshes.new(name)
    bm.to_mesh(nm)
    bm.free()
    o = bpy.data.objects.new(name, nm)
    bpy.context.scene.collection.objects.link(o)
    o.matrix_world = src_obj.matrix_world.copy()
    return o


res = []      # (objeto, etiqueta, hueso)
src_objs = [o for o in bpy.data.objects if o.type == "MESH"]
counters = {}
for o in src_objs:
    G, F = geom(o)
    label, bone = classify(o.name, G, F)
    parts = []
    if label == "BLOQUE DE COSTILLAS":
        lab, k = split_ribs(G, F)
        cx = G[:, 0].mean()
        for j in range(k):
            fs = set(np.where(lab == j)[0].tolist())
            if fs:
                parts.append(("costillas " + side(G[F[list(fs)]].mean((0, 1))[0]), "Spine2", fs))
    elif label == "BRAZO+ESCAPULA":
        left = G[:, 0].mean() > 0
        sc = split_arm_scapula(G, F, left)
        sd = "izq" if left else "der"
        L = "Left" if left else "Right"
        parts.append(("escápula " + sd, L + "Shoulder", set(np.where(sc)[0].tolist())))
        parts.append(("húmero " + sd, L + "Arm", set(np.where(~sc)[0].tolist())))
    elif label.startswith("vértebras") and len(F) > 700:
        lab = split_stack(G, F)
        for j in np.unique(lab):
            fs = set(np.where(lab == j)[0].tolist())
            if len(fs) > 20:
                parts.append((label, bone, fs))
    else:
        parts.append((label, bone, set(range(len(F)))))
    for lb, bn, fs in parts:
        res.append((make_object("tmp", G, F, fs, o), lb, bn, o.name))

def datos(ob):
    return np.array([(ob.matrix_world @ v.co)[:] for v in ob.data.vertices])


def unir(a, b):
    """Pega el objeto b dentro de a (mismo material) y borra b."""
    bm = bmesh.new()
    bm.from_mesh(a.data)
    for o in (b,):
        bm2 = bmesh.new()
        bm2.from_mesh(o.data)
        tmp = bpy.data.meshes.new("t")
        bm2.to_mesh(tmp)
        bm.from_mesh(tmp)
        bm2.free()
        bpy.data.meshes.remove(tmp)
    bm.to_mesh(a.data)
    bm.free()
    bpy.data.objects.remove(b, do_unlink=True)


MIN_TRAMO = {"costillas": 115, "vértebras": 0}
changed = True
while changed:
    changed = False
    for lb in sorted(set(r[1] for r in res)):
        base = lb.split(" ")[0]
        lim = MIN_TRAMO.get(base, 0)
        if not lim:
            continue
        grp = [r for r in res if r[1] == lb]
        for r in sorted(grp, key=lambda r: len(r[0].data.polygons)):
            if len(r[0].data.polygons) >= lim or len(grp) <= 12:
                continue
            A = datos(r[0])
            best, bd = None, 9.0
            for q in grp:
                if q is r:
                    continue
                B = datos(q[0])
                d = np.sqrt(((A[::2, None, :] - B[None, ::2, :]) ** 2).sum(2)).min()
                if d < bd:
                    bd, best = d, q
            if best is not None and bd < 0.02:
                unir(best[0], r[0])
                res.remove(r)
                changed = True
                break
        if changed:
            break

# numerar dentro de cada etiqueta (ordenadas de arriba hacia abajo)
by = {}
for ob, lb, bn, origen in res:
    G = np.array([(ob.matrix_world @ v.co)[:] for v in ob.data.vertices])
    cy = (G[:, 2].max() + G[:, 2].min()) / 2 if len(G) else 0
    by.setdefault(lb, []).append((-cy, ob, bn, origen))
meta = []
for lb, lst in by.items():
    lst.sort(key=lambda t: t[0])
    for i, (_, ob, bn, origen) in enumerate(lst):
        nm = lb if len(lst) == 1 else "%s %02d" % (lb, i + 1)
        ob.name = nm
        ob.data.name = nm
        meta.append({"node": nm, "label": nm, "system": "hueso", "bone": "mixamorig_" + bn, "origen": origen, "tris": len(ob.data.polygons)})
for o in src_objs:
    bpy.data.objects.remove(o, do_unlink=True)
for lb, lst in sorted(by.items()):
    print("HUESO", lb, len(lst))
json.dump(meta, open(JSON, "w"), ensure_ascii=False, indent=1)
bpy.ops.export_scene.gltf(filepath=DST, export_format="GLB")
print("TOTAL objetos", len(meta), "triángulos", sum(m["tris"] for m in meta))
