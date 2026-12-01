"""Piel de armas (35 % de los polígonos): lee /tmp/sw/<arma>_full.obj (una malla por superficie) y escribe /tmp/sw/<arma>_skin.obj.
Uso: blender-python (bpy):  python3 tools/weapon_skin/decimar.py m4a1 [ratio]"""
import sys
import bpy
ratio = 0.35
ids = [a for a in sys.argv[1:] if not a.replace(".", "").isdigit()] or ["m4a1"]
for a in sys.argv[1:]:
    if a.replace(".", "").isdigit():
        ratio = float(a)
for wid in ids:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.wm.obj_import(filepath=f"/tmp/sw/{wid}_full.obj", forward_axis='NEGATIVE_Z', up_axis='Y')
    for o in list(bpy.context.scene.objects):
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.select_all(action='DESELECT'); o.select_set(True)
        n = len(o.data.polygons)
        if n > 60:
            m = o.modifiers.new("d", 'DECIMATE'); m.ratio = ratio
            bpy.ops.object.modifier_apply(modifier="d")
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.wm.obj_export(filepath=f"/tmp/sw/{wid}_skin.obj", export_selected_objects=True, export_normals=False, export_uv=False,
                          export_materials=False, export_triangulated_mesh=True, forward_axis='NEGATIVE_Z', up_axis='Y', export_object_groups=True)
    print("SKIN", wid, sum(len(o.data.polygons) for o in bpy.context.scene.objects))
