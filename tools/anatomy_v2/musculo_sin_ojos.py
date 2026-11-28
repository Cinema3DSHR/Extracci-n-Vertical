import bpy,sys,bmesh
from mathutils import Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=sys.argv[-2])
o=[o for o in bpy.data.objects if o.type=='MESH'][0]
bm=bmesh.new(); bm.from_mesh(o.data)
K=1.75; R=0.0155
centers=[Vector((sx*0.032/K,-0.07/K,1.625/K)) for sx in (-1,1)]   # Godot (x,y,z)->Blender (x,-z,y)
kill=[f for f in bm.faces if any((f.calc_center_median()-c).length*K<R for c in centers)]
print('caras borradas',len(kill),'de',len(bm.faces))
bmesh.ops.delete(bm,geom=kill,context='FACES')
# huérfanos
bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
bm.to_mesh(o.data); bm.free()
bpy.ops.export_scene.gltf(filepath=sys.argv[-1],export_format='GLB')
