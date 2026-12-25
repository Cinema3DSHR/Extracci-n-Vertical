"""Costura en Blender: bolsas de tela, cintas, hebillas, cierres y MOLLE. Lo usan equipo.py (mochilas, cascos, cinturones, chalecos) y objetos.py (botiquines y cosas)."""
import bpy, bmesh, math
from mathutils import Vector, Matrix, noise
from mathutils.bvhtree import BVHTree
TELA, CINTA, PLAST, METAL, GOMA, COLCHON, VIDRIO, ROJO, BLANCO = range(9)
# material: (tono, es tela, brillo)
MAT = {TELA: (0.50, 1.0, 0.05), CINTA: (0.43, 1.0, 0.08), PLAST: (0.42, 0.0, 0.45), METAL: (0.72, 0.0, 0.85), GOMA: (0.30, 0.0, 0.18), COLCHON: (0.62, 0.35, 0.06), VIDRIO: (0.20, 0.0, 1.0), ROJO: (0.5, 0.0, 0.15), BLANCO: (0.5, 1.0, 0.05)}     # rojo y blanco: la cruz del botiquín (van con la transparencia en 0)
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
ESC = bpy.context.scene; ALTAS = []

def obj(me, mat, n="p"):
    o = bpy.data.objects.new(n, me); ESC.collection.objects.link(o); o["mat"] = mat; ALTAS.append(o); return o
def aplicar(o):
    d = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(o.evaluated_get(d)); o.modifiers.clear(); o.data = me; return o
def caja(c, t, mat, r=0.004, rot=(0, 0, 0), seg=2):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0); bmesh.ops.scale(bm, vec=t, verts=bm.verts)
    bmesh.ops.bevel(bm, geom=bm.edges[:] + bm.verts[:], offset=min(r, min(t) * 0.45), segments=seg, affect="EDGES", profile=0.7)
    me = bpy.data.meshes.new("c"); bm.to_mesh(me); bm.free(); o = obj(me, mat); o.location = c; o.rotation_euler = rot; bpy.context.view_layer.update(); o.data.transform(o.matrix_world); o.matrix_world = Matrix(); return o
def tubo(pts, r, mat, cierra=False, res=10):
    """Tubo que sigue los puntos."""
    cu = bpy.data.curves.new("t", "CURVE"); cu.dimensions = "3D"; cu.resolution_u = res; s = cu.splines.new("BEZIER"); s.bezier_points.add(len(pts) - 1)
    for b, p in zip(s.bezier_points, pts): b.co = p; b.handle_left_type = b.handle_right_type = "AUTO"
    s.use_cyclic_u = cierra
    cu.bevel_depth = r; cu.bevel_resolution = 3
    cu.use_fill_caps = True; o = bpy.data.objects.new("t", cu); ESC.collection.objects.link(o); d = bpy.context.evaluated_depsgraph_get(); d.update(); me = bpy.data.meshes.new_from_object(o.evaluated_get(d)); bpy.data.objects.remove(o); return obj(me, mat)

def bolsa(c, t, r=0.035, bombe=0.02, lado=0.0052, forma=None, aprieta=(), arruga=1.0, mat=TELA):
    """Una bolsa de tela llena: caja redondeada que se abomba, cede abajo y se arruga: pliegues finos que nacen en las costuras, dobleces de tensión y hundimientos donde aprieta una cinta."""
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    for eje in range(3):
        n = max(4, int(t[eje] / lado))
        for k in range(1, n): co = [0, 0, 0]; no = [0, 0, 0]; co[eje] = -0.5 + k / n; no[eje] = 1; bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=co, plane_no=no)
    sem = Vector((c[0] * 7 + 3, c[1] * 5 + 9, c[2] * 11 + t[2] * 20))
    for v in bm.verts:
        u = v.co.copy(); p = Vector((u.x * t[0], u.y * t[1], u.z * t[2])); q = Vector([max(-t[i] / 2 + r, min(t[i] / 2 - r, p[i])) for i in range(3)]); d = p - q; n = d.normalized() if d.length > 1e-7 else Vector((0, 0, 1)); p = q + n * min(r, d.length)
        eje = max(range(3), key=lambda i: abs(u[i])); o1, o2 = [i for i in range(3) if i != eje]; e1 = (0.5 - abs(u[o1])) * t[o1]; e2 = (0.5 - abs(u[o2])) * t[o2]; e = min(e1, e2)                    # metros hasta la costura más cercana
        lleno = math.cos(math.pi * u[o1]) ** 0.6 * math.cos(math.pi * u[o2]) ** 0.6 if e > 1e-6 else 0.0; cae = 1.0 + 0.35 * max(0.0, -u.z * 2) if eje != 2 else 0.6
        al = bombe * lleno * cae * (0.35 if (eje == 1 and u.y > 0) else 1.0)
        largo = p[o2] if e1 < e2 else p[o1]; m = p + sem                                       # a lo largo de la costura: fruncido
        fr = noise.noise(Vector((largo * 62, e * 9, eje * 5.0 + sem.x))) * 0.0030 * math.exp(-e / 0.026) * min(e / 0.004, 1.0)
        w = m + Vector((0, 0, 0.02 * noise.noise(m * 9))); dob = 1.0 - abs(noise.noise(Vector((w.x * 13 + w.z * 7, w.y * 13, w.z * 16 - w.x * 6)))) * 2.0; dob = max(0.0, dob - 0.62) / 0.38; dob2 = 1.0 - abs(noise.noise(Vector((w.x * 24 - w.z * 15, w.y * 24 + 7, w.z * 26 + w.x * 9)))) * 2.0; dob2 = max(0.0, dob2 - 0.66) / 0.34
        arr = (0.0040 * dob ** 1.6 + 0.0011 * dob2 ** 1.5 + 0.0016 * noise.noise(m * 14)) * min(1.0, e / 0.012 + 0.25)
        for z0 in aprieta: dz = p.z + c[2] - z0; g = math.exp(-(dz / 0.018) ** 2); al -= 0.010 * g * min(1.0, e / 0.03); arr += 0.0022 * noise.noise(Vector((p.x * 70 + p.y * 70, dz * 12, 4.0))) * math.exp(-(dz / 0.045) ** 2)
        p = p + n * (al + (fr + arr) * arruga) if d.length > 1e-7 else p
        if forma: p = Vector(forma(p, t))
        v.co = p + Vector(c)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); me = bpy.data.meshes.new("b"); bm.to_mesh(me); bm.free(); return obj(me, mat)

def banda(pts, ancho, esp, mat, lat, cierra=False, pasos=8):
    """Cinta plana que sigue los puntos (curva suave) con el ancho hacia `lat`."""
    P = [Vector(p) for p in pts]; n = len(P); C = []
    for i in range(n if cierra else n - 1):
        p0, p1, p2, p3 = (P[(i + k) % n] if cierra else P[max(0, min(n - 1, i + k))] for k in (-1, 0, 1, 2))
        for k in range(pasos): u = k / pasos; C.append(0.5 * ((2 * p1) + (p2 - p0) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u * u + (3 * p1 - p0 - 3 * p2 + p3) * u ** 3))
    if not cierra: C.append(P[-1])
    bm = bmesh.new(); S = []; m = len(C); l0 = Vector(lat)
    for i in range(m):
        tg = (C[(i + 1) % m] - C[i - 1]) if cierra else (C[min(i + 1, m - 1)] - C[max(i - 1, 0)]); tg.normalize(); l = (l0 - tg * l0.dot(tg)).normalized(); no = tg.cross(l)
        S.append([bm.verts.new(C[i] + l * ancho * a + no * esp * b) for a, b in ((-0.5, -0.5), (-0.42, 0.5), (0.42, 0.5), (0.5, -0.5))])
    for i in range(m if cierra else m - 1):
        for k in range(4): a, b = S[i], S[(i + 1) % m]; bm.faces.new((a[k], b[k], b[(k + 1) % 4], a[(k + 1) % 4]))
    if not cierra: bm.faces.new(S[0]); bm.faces.new(S[-1][::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); me = bpy.data.meshes.new("c"); bm.to_mesh(me); bm.free(); return obj(me, mat)

def arbol(objs):
    V, F = [], []
    for o in objs:
        n = len(V); V += [o.matrix_world @ v.co for v in o.data.vertices]; F += [[n + i for i in p.vertices] for p in o.data.polygons]
    return BVHTree.FromPolygons(V, F)
def pegar(p, d, A, alto=0.0, lejos=0.4):
    """Baja el punto p sobre la superficie A en la dirección d y lo deja a `alto` metros."""
    h = A.ray_cast(Vector(p) - Vector(d) * lejos * 0.5, Vector(d), lejos); return (h[0] - Vector(d) * alto) if h[0] is not None else Vector(p)

def molle(A, x0, x1, z0, z1, d=(0, 1, 0), y=-0.4, paso=0.044, ancho=0.026):
    """Filas de cinta cosida cada 38 mm: entre costura y costura la cinta se separa un poco."""
    z = z0 + ancho / 2
    while z + ancho / 2 <= z1 + 1e-4:
        n = int((x1 - x0) / 0.0048); bm = bmesh.new(); filas = []
        for i in range(n + 1):
            x = x0 + (x1 - x0) * i / n; u = ((x - x0) / 0.038) % 1.0; al = 0.0018 + 0.0032 * math.sin(math.pi * u) ** 0.5; col = []
            for k in range(5): w = z - ancho / 2 + ancho * k / 4; p = pegar((x, y, w), d, A, al, 0.8); col.append(p)
            filas.append(col)
        vs = [[bm.verts.new(p) for p in f] for f in filas]
        for i in range(n):
            for k in range(4): bm.faces.new((vs[i][k], vs[i + 1][k], vs[i + 1][k + 1], vs[i][k + 1]))
        me = bpy.data.meshes.new("m"); bm.to_mesh(me); bm.free(); o = obj(me, CINTA); s = o.modifiers.new("s", "SOLIDIFY"); s.thickness = 0.0028; s.offset = 0; aplicar(o); z += paso

def hebilla(p, d=(0, -1, 0), e=1.0, rot=0.0):
    """Hebilla de clip: hembra, macho y la cinta que entra."""
    M = Matrix.Translation(p) @ Vector((0, -1, 0)).rotation_difference(Vector(d)).to_matrix().to_4x4() @ Matrix.Rotation(rot, 4, "Y")
    for c, t, m in (((0, -0.006, 0.010), (0.030, 0.010, 0.026), PLAST), ((0, -0.006, -0.014), (0.026, 0.008, 0.018), PLAST), ((0.014, -0.006, -0.002), (0.005, 0.009, 0.014), PLAST), ((-0.014, -0.006, -0.002), (0.005, 0.009, 0.014), PLAST)):
        o = caja([q * e for q in c], [q * e for q in t], m, 0.003 * e); o.data.transform(M)
def cierre(pts, tira=None):
    """Cierre relámpago: vaina de tela, dientes y el tirador con cordón."""
    tubo(pts, 0.0045, CINTA); 
    if tira is not None: p = Vector(tira); caja(p + Vector((0, -0.006, 0)), (0.010, 0.006, 0.014), METAL, 0.002); tubo([p + Vector((0, -0.008, -0.006)), p + Vector((0.004, -0.012, -0.022)), p + Vector((-0.002, -0.010, -0.038))], 0.0024, PLAST)
def faja(A, z, x=0.5, y=0.5, ancho=0.025, alto=0.003, c=(0, 0), desde=0.0, hasta=1.0, n=72):
    """Cinta que abraza la mochila a la altura z."""
    bm = bmesh.new(); filas = []
    for i in range(n + 1):
        a = (desde + (hasta - desde) * i / n) * 2 * math.pi; d = Vector((-math.cos(a), -math.sin(a), 0)); o = Vector((c[0], c[1], 0)) - d * x; col = []
        for k in range(4): zz = z - ancho / 2 + ancho * k / 3; h = A.ray_cast(o + Vector((0, 0, zz)), d, 1.2); col.append((h[0] - d * alto) if h[0] is not None else None)
        filas.append(col)
    for i in range(n):
        if None in filas[i] or None in filas[i + 1] or (filas[i][1] - filas[i + 1][1]).length > 0.045: continue
        for k in range(3): bm.faces.new([bm.verts.new(q) for q in (filas[i][k], filas[i + 1][k], filas[i + 1][k + 1], filas[i][k + 1])])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); me = bpy.data.meshes.new("f"); bm.to_mesh(me); bm.free(); o = obj(me, CINTA); s = o.modifiers.new("s", "SOLIDIFY"); s.thickness = 0.003; s.offset = 0; aplicar(o)
