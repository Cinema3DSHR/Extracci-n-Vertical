"""Piel de armas con MEJOR FORMA y la misma cantidad de triángulos que la piel anterior.
La piel anterior (decimar.py) reducía cada pieza sin unir antes los vértices repetidos de las aristas vivas: Blender separaba las caras
y quedaban picos, agujeros y piezas deformadas. Acá cada pieza:
  1) une los vértices por distancia (0,1 mm) para que la malla sea continua;
  2) disuelve lo plano (Decimate «Planar», 1°): caras coplanares fuera sin cambiar la forma;
  3) si todavía hace falta, colapsa (Decimate «Collapse», triangulado) hasta su parte del presupuesto.
Las piezas chicas (< pieza_chica triángulos: miras, alza, guion, punto rojo, gatillo) quedan enteras para poder apuntar por ellas.
Escribe DOS versiones: <id>_real_near.obj (pasos 1–2: la forma completa, sin pérdida; es la que se ve cerca y por la mira) y
<id>_real_skin.obj (paso 3: la de lejos, LOD).
Lee /tmp/sw/<id>_real.obj + _real.json (los escribe color_real.gd export) y escribe /tmp/sw/<id>_real_skin.obj.
Uso: python3 tools/weapon_skin/decimar_real.py id [id ...]   (módulo bpy; sólo geometría, nada de render)"""
import sys, json
import bpy, bmesh

def tris(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)

for wid in sys.argv[1:]:
    meta = json.load(open(f"/tmp/sw/{wid}_real.json"))
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.wm.obj_import(filepath=f"/tmp/sw/{wid}_real.obj", forward_axis='NEGATIVE_Z', up_axis='Y')
    objs = list(bpy.context.scene.objects)
    for o in objs:
        bm = bmesh.new(); bm.from_mesh(o.data)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0001)
        bm.to_mesh(o.data); bm.free()
    chica = meta["pieza_chica"]
    while chica > 16 and sum(tris(o) for o in objs if tris(o) < chica) > meta["budget"] * 0.6:
        chica //= 2                                      # arma hecha sólo de piezas chicas: si no, la de lejos se pasa del presupuesto
    small = [o for o in objs if tris(o) < chica]
    big = [o for o in objs if tris(o) >= chica]
    budget = meta["budget"] - sum(tris(o) for o in small)
    def act(o):
        bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
    for o in big:
        act(o)
        m = o.modifiers.new("p", 'DECIMATE'); m.decimate_type = 'DISSOLVE'; m.angle_limit = 0.0175; m.delimit = {'NORMAL'}
        bpy.ops.object.modifier_apply(modifier="p")
        bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.triangulate(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free()
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.wm.obj_export(filepath=f"/tmp/sw/{wid}_real_near.obj", export_selected_objects=True, export_normals=False, export_uv=False,
                          export_materials=False, export_triangulated_mesh=True, forward_axis='NEGATIVE_Z', up_axis='Y', export_object_groups=True)
    near = sum(tris(o) for o in objs)
    total = sum(tris(o) for o in big)
    if total > budget > 0:
        r = budget / total
        for o in big:
            act(o)
            m = o.modifiers.new("d", 'DECIMATE'); m.decimate_type = 'COLLAPSE'; m.ratio = r; m.use_collapse_triangulate = True
            bpy.ops.object.modifier_apply(modifier="d")
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.wm.obj_export(filepath=f"/tmp/sw/{wid}_real_skin.obj", export_selected_objects=True, export_normals=False, export_uv=False,
                          export_materials=False, export_triangulated_mesh=True, forward_axis='NEGATIVE_Z', up_axis='Y', export_object_groups=True)
    print("DECIMADO", wid, "completa", sum(meta["sizes"]), "cerca", near, "lejos", sum(tris(o) for o in objs), "presupuesto", meta["budget"])
