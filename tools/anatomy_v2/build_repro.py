import bpy, sys, math
from mathutils import Vector
OUT=sys.argv[-1]
bpy.ops.wm.read_factory_settings(use_empty=True)
def g2b(p): return Vector((p[0],-p[2],p[1]))
def mat(name,col,rough=0.45):
    m=bpy.data.materials.new(name); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value=(*col,1); b.inputs['Roughness'].default_value=rough; return m
TEST=mat('testiculo',(0.80,0.62,0.55),0.4); EPI=mat('epididimo',(0.65,0.38,0.34),0.5)
SHAFT=mat('miembro',(0.72,0.34,0.30),0.5); GLANS=mat('glande',(0.78,0.30,0.30),0.4); CORD=mat('cordon',(0.85,0.75,0.65),0.5)
def ell(name,c,s,m,rot=(0,0,0),seg=24):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg,ring_count=seg//2,radius=1,location=g2b(c))
    o=bpy.context.active_object; o.name=name; o.scale=(s[0],s[2],s[1]); o.rotation_euler=rot
    bpy.ops.object.transform_apply(scale=True,rotation=True); o.data.materials.append(m); bpy.ops.object.shade_smooth(); return o
def cyl(name,a,b,r,m,seg=16):
    a=g2b(a); b=g2b(b); d=b-a; bpy.ops.mesh.primitive_cylinder_add(vertices=seg,radius=r,depth=d.length,location=(a+b)/2)
    o=bpy.context.active_object; o.name=name; o.rotation_mode='QUATERNION'; o.rotation_quaternion=Vector((0,0,1)).rotation_difference(d.normalized())
    bpy.ops.object.transform_apply(rotation=True); o.data.materials.append(m); bpy.ops.object.shade_smooth(); return o
for s,n in ((1,'izq'),(-1,'der')):
    ell(f'testiculo_{n}',(0.021*s,0.805,-0.03),(0.0145,0.024,0.0125),TEST,rot=(0,0,math.radians(-8*s)))
    ell(f'epididimo_{n}',(0.026*s,0.808,-0.043),(0.0055,0.020,0.0055),EPI,rot=(0,0,math.radians(-8*s)),seg=12)
    cyl(f'cordon_espermatico_{n}',(0.028*s,0.83,-0.043),(0.032*s,0.885,-0.06),0.004,CORD,seg=8)
# miembro: cuerpo + glande (flácido, hacia abajo y adelante)
cyl('miembro_cuerpo',(0.0,0.9,-0.052),(0.0,0.80,-0.02),0.0165,SHAFT)
ell('glande',(0.0,0.79,-0.014),(0.0175,0.016,0.0175),GLANS)
bpy.ops.export_scene.gltf(filepath=OUT,export_format='GLB')
print('TRIS',sum(len(o.data.polygons)*(2 if len(o.data.polygons[0].vertices)==4 else 1) for o in bpy.data.objects if o.type=='MESH'))
