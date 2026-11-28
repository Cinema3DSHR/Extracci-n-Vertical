import bpy, sys, math
from mathutils import Vector
OUT=sys.argv[-1]
bpy.ops.wm.read_factory_settings(use_empty=True)
def g2b(p): return Vector((p[0],-p[2],p[1]))     # coordenadas de Godot (x,y arriba,z frente) -> Blender
def mat(name,col,rough=0.5):
    m=bpy.data.materials.new(name); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value=(*col,1); b.inputs['Roughness'].default_value=rough; return m
RED=mat('arteria',(0.62,0.04,0.05),0.35)
def tube(name,pts,r0,r1=None,mt=RED,res=4):
    r1=r0 if r1 is None else r1
    cu=bpy.data.curves.new(name,'CURVE'); cu.dimensions='3D'; cu.bevel_depth=1.0; cu.bevel_resolution=res; cu.resolution_u=4; cu.use_fill_caps=True
    sp=cu.splines.new('BEZIER'); sp.bezier_points.add(len(pts)-1)
    for i,p in enumerate(pts):
        bp=sp.bezier_points[i]; bp.co=g2b(p); bp.handle_left_type=bp.handle_right_type='AUTO'
        bp.radius=(r0+(r1-r0)*i/(len(pts)-1))
    o=bpy.data.objects.new(name,cu); bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active=o; o.select_set(True)
    bpy.ops.object.convert(target='MESH'); o=bpy.context.active_object; o.name=name
    o.data.materials.append(mt); bpy.ops.object.shade_smooth()
    o.select_set(False); return o
# Aorta: raíz (corazón) -> cayado -> descendente -> bifurcación
tube('aorta_ascendente_cayado',[(0.025,1.255,-0.015),(0.02,1.33,-0.025),(0.0,1.385,-0.045),(-0.03,1.375,-0.07),(-0.025,1.33,-0.08)],0.0125,0.011)
tube('aorta_toracica',[(-0.025,1.33,-0.08),(-0.012,1.2,-0.085),(-0.005,1.08,-0.082)],0.011,0.0095)
tube('aorta_abdominal',[(-0.005,1.08,-0.082),(0.0,1.0,-0.075),(0.0,0.955,-0.07)],0.0095,0.008)
for s,n in ((1,'izq'),(-1,'der')):
    tube(f'iliaca_{n}',[(0.0,0.955,-0.07),(0.04*s,0.93,-0.06),(0.075*s,0.9,-0.04)],0.0065,0.0055)
    tube(f'femoral_{n}',[(0.075*s,0.9,-0.04),(0.095*s,0.78,-0.03),(0.105*s,0.64,-0.035),(0.1*s,0.52,-0.06)],0.0055,0.0045)
    tube(f'poplitea_tibial_{n}',[(0.1*s,0.52,-0.06),(0.098*s,0.38,-0.05),(0.095*s,0.2,-0.035),(0.095*s,0.1,-0.03)],0.0045,0.003)
    tube(f'carotida_{n}',[(0.0,1.385,-0.045) if s==1 else (-0.03,1.375,-0.07),(0.018*s,1.44,-0.04),(0.025*s,1.50,-0.03),(0.04*s,1.57,-0.02)],0.0045,0.004)
    tube(f'subclavia_axilar_{n}',[(0.0,1.385,-0.045) if s==1 else (-0.03,1.375,-0.07),(0.06*s,1.4,-0.05),(0.13*s,1.405,-0.045),(0.185*s,1.375,-0.04)],0.0055,0.0045)
    tube(f'braquial_{n}',[(0.185*s,1.375,-0.04),(0.205*s,1.28,-0.03),(0.225*s,1.17,-0.025),(0.235*s,1.12,-0.02)],0.0045,0.0035)
    tube(f'radial_cubital_{n}',[(0.235*s,1.12,-0.02),(0.26*s,1.0,-0.02),(0.285*s,0.88,-0.015)],0.0035,0.0024)
bpy.ops.export_scene.gltf(filepath=OUT,export_format='GLB')
print('TRIS',sum(len(o.data.polygons)*2 for o in bpy.data.objects if o.type=='MESH'))
