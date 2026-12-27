"""OBJETOS del juego (granadas, botiquín, jeringas, botín, tarjetas), modelados en Blender a tamaño real → malla liviana + color horneado con rayos (sin render).
  blender -b --factory-startup --python tools/objetos/objetos.py -- <id[,id…]> <carpeta> [malla]          (malla = sólo una vista rápida)
Sale o_<id>.glb, o_<id>_c.png (color con la oclusión) y o_<id>_n.png (R,G relieve · B 0–0,5 pintura/plástico, 0,5–1 metal; dentro de cada mitad, el brillo).
Los dibuja systems/render/objeto.gdshader: el ícono, lo que lleva en la mano y lo que cae al piso son EL MISMO modelo. Ejes: x = izquierda, -y = adelante, z = arriba."""
import bpy, bmesh, sys, math, random, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import costura as K
from costura import *
import numpy as np
ARG = sys.argv[sys.argv.index("--") + 1:]; SAL = ARG[1]; os.makedirs(SAL, exist_ok=True); PI = math.pi; V = Vector
# nombre: (color sRGB, metal, brillo)
C = dict(oliva=((.235, .255, .155), 0, .25), oliva2=((.30, .32, .20), 0, .18), acero=((.62, .63, .64), 1, .7), acero_o=((.36, .365, .375), 1, .60), laton=((.80, .60, .27), 1, .75), cobre=((.78, .42, .25), 1, .7),
    oro=((1.0, .76, .27), 1, .85), plata=((.86, .87, .88), 1, .85), negro=((.105, .108, .115), 0, .38), goma=((.125, .127, .13), 0, .1), gris=((.36, .37, .38), 0, .3), blanco=((.86, .86, .83), 0, .3), rojo=((.66, .07, .06), 0, .35),
    naranja=((.88, .36, .06), 0, .35), amarillo=((.90, .70, .10), 0, .35), azul=((.08, .22, .52), 0, .4), celeste=((.35, .62, .80), 0, .4), verde=((.10, .36, .18), 0, .3), verde_pcb=((.05, .26, .13), 0, .45), violeta=((.36, .16, .50), 0, .3),
    tan=((.50, .41, .28), 0, .06), tan2=((.42, .34, .23), 0, .05), tela_v=((.21, .235, .16), 0, .05), papel=((.80, .74, .62), 0, .08), papel2=((.90, .88, .82), 0, .1), carton=((.55, .41, .26), 0, .06), madera=((.33, .18, .09), 0, .35),
    vidrio=((.10, .16, .20), 0, .95), ambar=((.62, .27, .05), 0, .9), pantalla=((.02, .03, .05), 0, .95), luz=((.45, .85, 1.0), 0, .3), rosa=((.80, .22, .30), 0, .9), tinta=((.09, .09, .10), 0, .1), incend=((.52, .13, .11), 0, .3), pastel=((.72, .52, .34), 0, .2), hueso=((.88, .82, .68), 0, .2))
PAL = {}                                                        # color de las telas de costura.py para cada objeto

def pon(o, mat=None, fina=False):
    if mat is not None: o["mat"] = mat
    if fina: o["fina"] = 1
    return o
def mover(o, M): o.data.transform(M); return o
def cx(c, t, mat, r=.002, rot=(0, 0, 0), seg=1, fina=False): return pon(caja(c, t, mat, r, rot, seg), None, fina)
def torno(perfil, mat, n=24, M=None, fina=False, tapas=True, suave=True):
    """Pieza torneada: perfil [(radio, z), …] de abajo hacia arriba, eje z."""
    bm = bmesh.new(); A = [[bm.verts.new((r * math.cos(2 * PI * i / n), r * math.sin(2 * PI * i / n), z)) for i in range(n)] if r > 1e-6 else [bm.verts.new((0, 0, z))] for r, z in perfil]
    for a, b in zip(A, A[1:]):
        for i in range(n):
            j = (i + 1) % n
            if len(a) == 1 and len(b) == 1: continue
            if len(a) == 1: bm.faces.new((a[0], b[j], b[i]))
            elif len(b) == 1: bm.faces.new((a[i], a[j], b[0]))
            else: bm.faces.new((a[i], a[j], b[j], b[i]))
    if tapas:
        if len(A[0]) > 1: bm.faces.new(A[0][::-1])
        if len(A[-1]) > 1: bm.faces.new(A[-1])
    me = bpy.data.meshes.new("t"); bm.to_mesh(me); bm.free(); o = obj(me, mat)
    if M is not None: o.data.transform(M)
    if fina: o["fina"] = 1
    if suave: o["suave"] = 1
    return o
def cil(p0, p1, r, mat, n=20, bisel=.0015, fina=False, r1=None):
    p0, p1 = V(p0), V(p1); L = (p1 - p0).length; r1 = r if r1 is None else r1; b = min(bisel, L * .3, r * .5); M = Matrix.Translation(p0) @ (p1 - p0).to_track_quat("Z", "Y").to_matrix().to_4x4()
    return torno([(r - b, 0), (r, b), (r1, L - b), (r1 - b, L)] if b > 1e-5 else [(r, 0), (r1, L)], mat, n, M, fina)
def aro(c, R, r, mat, eje=(0, 1, 0), n=20, m=6, fina=False):
    bm = bmesh.new(); Q = V((0, 0, 1)).rotation_difference(V(eje)).to_matrix().to_4x4(); A = [[bm.verts.new(((R + r * math.cos(2 * PI * k / m)) * math.cos(2 * PI * i / n), (R + r * math.cos(2 * PI * k / m)) * math.sin(2 * PI * i / n), r * math.sin(2 * PI * k / m))) for k in range(m)] for i in range(n)]
    for i in range(n):
        for k in range(m): bm.faces.new((A[i][k], A[(i + 1) % n][k], A[(i + 1) % n][(k + 1) % m], A[i][(k + 1) % m]))
    me = bpy.data.meshes.new("a"); bm.to_mesh(me); bm.free(); o = obj(me, mat); o.data.transform(Matrix.Translation(V(c)) @ Q); o["suave"] = 1; return pon(o, None, fina)
def placa(pts, esp, mat, M=None, r=.0, fina=False):
    """Contorno plano (x, z) con espesor en y."""
    bm = bmesh.new(); f = bm.faces.new([bm.verts.new((x, -esp / 2, z)) for x, z in pts]); g = bmesh.ops.extrude_face_region(bm, geom=[f]); bmesh.ops.translate(bm, vec=(0, esp, 0), verts=[v for v in g["geom"] if isinstance(v, bmesh.types.BMVert)])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if r: bmesh.ops.bevel(bm, geom=bm.edges[:], offset=r, segments=1, affect="EDGES")
    me = bpy.data.meshes.new("p"); bm.to_mesh(me); bm.free(); o = obj(me, mat)
    if M is not None: o.data.transform(M)
    return pon(o, None, fina)
def texto(s, alto, M, mat="tinta", R=0.0, esp=.0004, ancho=1.0):
    """Letras apenas en relieve sobre un plano (x, z mirando a -y) o envueltas en un cilindro de radio R (eje z)."""
    cu = bpy.data.curves.new("x", "FONT"); cu.body = s; cu.size = alto * 1.4; cu.align_x = "CENTER"; cu.align_y = "CENTER"; cu.extrude = esp; cu.resolution_u = 2; cu.space_character = 1.05; o = bpy.data.objects.new("x", cu); ESC.collection.objects.link(o)
    d = bpy.context.evaluated_depsgraph_get(); d.update(); me = bpy.data.meshes.new_from_object(o.evaluated_get(d)); bpy.data.objects.remove(o)
    bm = bmesh.new(); bm.from_mesh(me)
    if R: bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if e.calc_length() > alto * .5], cuts=2)
    for v in bm.verts:
        x, z, y = v.co.x * ancho, v.co.y, -v.co.z
        v.co = V(((R - y) * math.sin(x / R), -(R - y) * math.cos(x / R), z)) if R else V((x, y, z))
    bm.to_mesh(me); bm.free(); o = obj(me, mat); o.data.transform(M); o["fina"] = 1; return o
T = lambda x=0, y=0, z=0: Matrix.Translation((x, y, z))
G = lambda a, e="Z": Matrix.Rotation(math.radians(a), 4, e)
def cruz(M, a, mat="rojo", esp=.001): cx((0, 0, 0), (a, esp, a / 3), mat, .0001, fina=True).data.transform(M); cx((0, 0, 0), (a / 3, esp, a), mat, .0001, fina=True).data.transform(M)

# ================================================================================================ GRANADAS (origen = centro del cuerpo)
def espoleta(z, r, largo, gira=0):
    """Espoleta con palanca, argolla y seguro."""
    n = len(ALTAS); torno([(.0125, z - .004), (.0125, z + .002), (.0085, z + .004), (.0085, z + .009)], "acero_o", 16); cx((0, .001, z + .018), (.017, .026, .020), "acero_o", .003)
    cil((-.011, .007, z + .021), (.011, .007, z + .021), .0035, "acero", 10)                                             # eje de la palanca
    banda([(0, .012, z + .029), (0, -.006, z + .031), (0, -.018, z + .025), (0, -r - .0055, z + .004), (0, -r - .007, z - largo * .45), (0, -r - .003, z - largo)], .0145, .0016, "oliva2" if gira == 0 else "acero", (1, 0, 0), pasos=6)
    aro((-.026, -.004, z + .013), .0135, .0011, "acero", (.35, 1, .2)); cil((-.014, -.004, z + .016), (.012, -.004, z + .016), .0014, "acero", 8)
    for o in ALTAS[n:]: o.data.transform(G(gira))
def g_frag():
    R = .0318; torno([(.0001, -R)] + [(R * math.sin(a), -R * math.cos(a)) for a in [PI * k / 14 for k in range(1, 14)]] + [(.012, R - .001)], "oliva", 28); torno([(R - .0004, -.0014), (R + .0011, -.0009), (R + .0011, .0009), (R - .0004, .0014)], "oliva", 28, tapas=False)
    espoleta(R - .001, R, .052)
    for s, z, h in (("GRENADE HAND", .0125, .0042), ("FRAG  M67", .0065, .0042), ("COMP B", -.0075, .0036), ("LOT 12-26", -.013, .0030)): texto(s, h, T(0, 0, z) @ G(58), "amarillo", math.sqrt(R * R - z * z) + .0010)
def lata(color, banda_c, letras, tinta="tinta"):
    R, h = .0302, .057; torno([(.026, -h), (R + .0008, -h + .001), (R + .0008, -h + .004), (R, -h + .005), (R, h - .005), (R + .0008, h - .004), (R + .0008, h - .001), (.026, h), (.025, h - .003), (.0001, h - .003)], color, 28)
    for a in range(4): cil((.017 * math.cos(a * PI / 2 + .8), .017 * math.sin(a * PI / 2 + .8), h - .0045), (.017 * math.cos(a * PI / 2 + .8), .017 * math.sin(a * PI / 2 + .8), h - .0022), .0032, "negro", 10, 0, True)
    torno([(R + .0003, .024), (R + .0005, .0242), (R + .0005, .0338), (R + .0003, .034)], banda_c, 28, tapas=False); espoleta(h - .004, R, .062)
    for i, (s, hh) in enumerate(letras): texto(s, hh, T(0, 0, .013 - i * .0125) @ G(56), tinta, R + .0002)
def g_smoke(): lata("oliva2", "gris", (("SMOKE", .0065), ("GRAY", .0065), ("M18", .0050)), "blanco")
def g_incendiary(): lata("incend", "violeta", (("INCENDIARY", .0052), ("TH3", .0068), ("AN-M14", .0044)), "tinta")
def g_stun():
    n = 6; R = .0225
    for z in (-.050, .050): torno([(R + .001, z - .008), (R + .004, z - .006), (R + .004, z + .006), (R + .001, z + .008)], "acero_o", 6, suave=False)
    torno([(R - .002, -.044), (R - .002, .044)], "acero_o", 20); torno([(.0135, -.044), (.0135, .044)], "negro", 12, fina=True)
    for k in range(6):                                                                                                   # cuerpo perforado
        for z in (-.028, 0, .028): cil((0, 0, 0), (0, 0, .0022), .0072, "negro", 14, .0004, True).data.transform(G(k * 60) @ T(R - .0034, 0, z) @ G(90, "Y"))
        cx((0, 0, 0), (.0035, .0052, .088), "acero_o", .001).data.transform(G(k * 60 + 30) @ T(R - .001, 0, 0))
    torno([(R + .0042, -.053), (R + .0046, -.0525), (R + .0046, -.0475), (R + .0042, -.047)], "celeste", 6, tapas=False, suave=False, fina=True); espoleta(.056, R + .002, .058, 0); texto("STUN M84", .0045, T(0, -R * .90 - .0036, .050), "blanco")
def c4():
    cx((0, 0, 0), (.052, .028, .20), "oliva", .004, seg=2); texto("CHARGE DEMOLITION", .0062, T(0, -.0142, .045) @ G(90, "Y"), "amarillo"); texto("M112  C-4", .0085, T(.012, -.0142, -.045) @ G(90, "Y"), "amarillo")
    cx((0, -.022, .0), (.046, .018, .066), "negro", .003); cx((0, -.0316, .018), (.034, .002, .016), "pantalla", .0006); texto("00:15", .0085, T(0, -.0328, .018), "rojo")
    for i in range(3):
        for j in range(3): cx((-.011 + i * .011, -.0318, .001 - j * .0095), (.008, .0025, .006), "gris", .0008, fina=True)
    for s, m in ((-1, "rojo"), (1, "azul")): tubo([(s * .012, -.022, .034), (s * .014, -.026, .052), (s * .006, -.020, .072), (s * .004, -.010, .080)], .0014, m, res=4)
    for z in (-.052, .055): cx((0, 0, z), (.0545, .0305, .012), "negro", .001)
def mine():
    n = 14; bm = bmesh.new(); A = []
    for i in range(n + 1):
        a = (i / n - .5) * 1.15; r0 = .19; A.append([bm.verts.new(((r0 + d) * math.sin(a), .165 - (r0 + d) * math.cos(a) * 1.0, z)) for d, z in ((0, -.040), (.034, -.040), (.034, .040), (0, .040))])
    for a, b in zip(A, A[1:]):
        for k in range(4): bm.faces.new((a[k], b[k], b[(k + 1) % 4], a[(k + 1) % 4]))
    bm.faces.new(A[0][::-1]); bm.faces.new(A[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); me = bpy.data.meshes.new("m"); bm.to_mesh(me); bm.free(); o = obj(me, "oliva"); o.modifiers.new("b", "BEVEL").width = .003; aplicar(o)
    for s, z in (("FRONT", .020), ("TOWARD ENEMY", -.001)): texto(s, .0135, T(0, .165, z) @ T(0, 0, 0), "amarillo", .2245, .0006)
    texto("M18A1", .007, T(0, .165, -.024), "amarillo", .2245, .0005)
    for s in (-1, 1):
        for q in (-1, 1): cil((s * .055, -.018, -.038), (s * .055 + q * .016, -.018 + q * .02, -.098), .0022, "acero_o", 8)
        cil((s * .055, -.030, .038), (s * .055, -.034, .056), .0055, "negro", 12)
    cx((0, -.034, .045), (.030, .012, .010), "negro", .002)

# ================================================================================================ MEDICINA
def bandage():                                                                                                           # venda israelí: rollo, apósito, barra de presión
    PAL.update({CINTA: "tan"}); R = .032
    pts = [((.006 + (R - .006) * k / 90) * math.cos(k * .42), (.006 + (R - .006) * k / 90) * math.sin(k * .42), 0) for k in range(91)]; fin = V(pts[-1]); torno([(R, -.049), (R + .0006, -.047), (R + .0006, .047), (R, .049)], "tan", 28)
    for z in (-.0495, .0495): tubo([V((p[0], p[1], z)) for p in pts[::2]], .0011, "tan2", res=2)["fina"] = 1
    for k in range(9): torno([(R + .0004, -.044 + k * .0109), (R + .0011, -.0436 + k * .0109), (R + .0011, -.0425 + k * .0109), (R + .0004, -.042 + k * .0109)], "tan2", 28, tapas=False, fina=True)
    M = T(0, -R - .0005, 0); cx((0, -.003, 0), (.046, .007, .074), "blanco", .003, seg=2).data.transform(M); placa([(-.015, -.012), (.015, -.012), (.015, .012), (-.015, .012)], .0012, "blanco", M @ T(0, -.0072, 0)); cruz(M @ T(0, -.0082, 0), .020)
    banda([(R * math.cos(a), R * math.sin(a), 0) for a in (.4, .1, -.2)] + [(R + .012, -.020, 0), (R + .040, -.030, .001), (R + .060, -.026, -.002)], .094, .0022, "tan", (0, 0, 1), pasos=4); aro((R + .062, -.026, 0), .012, .0024, "blanco", (0, 1, 0), 14)
def torniquete():                                                                                                        # CAT: correa, placa, varilla con traba
    P = [(-.085, 0, 0), (-.060, -.020, 0), (0, -.030, 0), (.060, -.020, 0), (.085, 0, 0), (.060, .020, 0), (0, .027, 0), (-.060, .020, 0)]; banda(P, .038, .0045, "negro", (0, 0, 1), True, 5); banda([(-.080, .010, 0), (-.095, .030, .002), (-.075, .048, .004), (-.030, .050, .003)], .038, .003, "negro", (0, 0, 1), pasos=5)
    for z in (-.016, .016): banda([(p[0] * 1.012, p[1] * 1.10, z) for p in P], .002, .0012, "gris", (0, 0, 1), True, 5)["fina"] = 1
    cx((.004, -.0345, 0), (.088, .005, .034), "goma", .002); cil((-.050, -.044, .004), (.058, -.044, -.006), .0052, "negro", 12, .002)
    for k in range(9): aro((-.042 + k * .0105, -.044, .0033 - k * .00095), .0052, .0007, "goma", (1, 0, -.09), 12, 4, True)
    for s in (-1, 1): placa([(-.007, -.019), (.007, -.019), (.007, .019), (.003, .019), (.003, -.010), (-.003, -.010), (-.003, .019), (-.007, .019)], .012, "negro", T(.044, -.040, 0) @ G(0), .001) if s == 1 else None
    cx((.044, -.0485, .0), (.018, .0022, .030), "blanco", .0006); texto("TIME", .0055, T(.044, -.0498, .008), "tinta"); texto("__:__", .0055, T(.044, -.0498, -.004), "tinta"); cx((-.064, -.0225, 0), (.014, .010, .043), "goma", .002, (0, 0, -.42)); placa([(.052, -.004), (.063, 0), (.052, .004)], .008, "rojo", T(0, -.044, -.006))
def bolso_med(t, tela, cinta, chapa):
    PAL.update({TELA: tela, CINTA: cinta, PLAST: "negro", METAL: "acero_o", GOMA: "goma", COLCHON: cinta}); w, d, h = t
    b = bolsa((0, 0, 0), t, .024, .010, .0046); A = arbol([b]); f = lambda x, z, al=.0015: pegar((x, -.4, z), (0, 1, 0), A, al, .8); return b, A, f
def medkit():                                                                                                            # botiquín individual (IFAK)
    w, d, h = .155, .078, .185; b, A, f = bolso_med((w, d, h), "tan", "tan2", 0); K.molle(A, -.060, .060, -.082, -.012)
    cierre([f(q * .070, .062 - .02 * abs(q) ** 5) for q in (-1, -.9, -.5, 0, .5, .9, 1)], f(.045, .058)); p = f(0, .024, .002); cx(p, (.062, .003, .052), "blanco", .001); cruz(T(*p) @ T(0, -.002, 0), .040, esp=.0016)
    banda([(-.030, 0, h / 2 + .004), (-.024, 0, h / 2 + .024), (.024, 0, h / 2 + .024), (.030, 0, h / 2 + .004)], .022, .004, "tan2", (0, 1, 0), pasos=5)
    for s in (-1, 1): cx((s * .034, d / 2 + .004, 0), (.024, .006, .150), "tan2", .002); K.hebilla((s * (w / 2 + .010), -.006, -.03), (s, 0, 0), .9)
def surgical_kit():                                                                                                      # rollo quirúrgico abierto con el instrumental
    PAL.update({TELA: "tela_v", CINTA: "oliva2"}); cx((0, 0, 0), (.250, .150, .005), "tela_v", .002); cil((-.128, -.075, .010), (-.128, .075, .010), .013, "tela_v", 14, .003); cx((.095, 0, .003), (.052, .144, .003), "blanco", .001); cruz(T(.095, 0, .0055) @ G(-90, "X"), .034, esp=.001)
    for y in (-.032, .034): cx((-.020, y, .0065), (.170, .016, .0022), "oliva2", .0006)
    def tijera(x, largo, abre, m="acero", punta=.35):
        for s in (-1, 1): banda([(x + s * .008, -.058, .008), (x + s * .006, -.030, .0085), (x - s * abre * .3, .010, .009), (x - s * abre, .010 + largo * punta, .009), (x - s * abre * .2, .010 + largo * .5, .009)], .0052, .003, m, (1, 0, 0), pasos=4); aro((x + s * .0105, -.062, .008), .0082, .0017, m, (0, 0, 1), 14, 6)
        cil((x, .006, .006), (x, .006, .012), .0032, m, 10)
    tijera(-.088, .10, .003); tijera(-.052, .11, .0012); tijera(-.016, .09, .005)
    cil((.016, -.062, .0085), (.016, .012, .0085), .0036, "acero", 10); placa([(-.0045, 0), (.0045, 0), (.005, .018), (-.002, .040)], .0009, "plata", T(.016, .010, .0085) @ G(-90, "X"))                                                      # bisturí
    for s in (-1, 1): banda([(.043, -.062, .008), (.043 + s * .007, -.030, .0085), (.043 + s * .005, .020, .0085), (.043 + s * .0008, .054, .0085)], .0045, .0014, "plata", (0, 0, 1), pasos=5)                                               # pinza
    cx((.095, .052, .008), (.034, .022, .008), "celeste", .002); aro((.095, -.052, .008), .011, .003, "azul", (0, 0, 1), 16)
def inyector(cuerpo, tapa, franja, letras):
    """Autoinyector: cuerpo de sección redondeada, ventana con el líquido, seguro y punta."""
    R = .0118; torno([(R * .80, -.066), (R, -.063), (R, .046), (R * .92, .050)], cuerpo, 20); torno([(R * .92, .050), (R * 1.06, .052), (R * 1.06, .070), (R * .8, .076), (R * .5, .077)], tapa, 20); torno([(R * .62, -.082), (R * .86, -.080), (R * .92, -.066)], franja, 20)
    for k in range(5): aro((0, 0, .055 + k * .0033), R * 1.05, .0008, tapa, (0, 0, 1), 20, 4, True)
    cx((0, -R * .72, -.040), (.0085, R * .62, .024), "vidrio", .002, seg=2); cx((0, -R * .84, -.041), (.0055, R * .62, .016), "rosa" if franja == "rojo" else "amarillo", .0015, fina=True)
    torno([(R + .0002, -.022), (R + .0004, -.0218), (R + .0004, .0418), (R + .0002, .042)], "blanco", 20, tapas=False, fina=True); torno([(R + .0004, -.0225), (R + .0006, -.0222), (R + .0006, -.0170), (R + .0004, -.0168)], franja, 20, tapas=False, fina=True)
    for s, h, z, m in letras: texto(s, h, T(0, 0, z) @ G(28), m, R + .0006)
    banda([(0, -R - .001, .046), (0, -R - .0045, .030), (0, -R - .0040, .006), (0, -R - .0016, .002)], .0048, .0014, tapa, (1, 0, 0), pasos=4).data.transform(G(-75))
def inj_life(): inyector("gris", "rojo", "rojo", (("MORFINA", .0036, .034, "tinta"), ("10 mg", .0036, -.006, "tinta"), ("+ VIDA", .0036, -.0125, "rojo")))
def inj_adrenaline(): inyector("oliva2", "amarillo", "amarillo", (("ADRENA", .0038, .034, "tinta"), ("LINA", .0042, -.005, "tinta"), ("0,3 mg", .0034, -.0120, "tinta")))
def analgesico():
    torno([(.0205, -.040), (.0215, -.038), (.0215, .020), (.0180, .025), (.0180, .027)], "ambar", 24); torno([(.0225, .026), (.0230, .028), (.0230, .043), (.0215, .045)], "blanco", 24)
    for k in range(28): cx((0, 0, 0), (.0016, .0012, .014), "papel2", .0003, fina=True).data.transform(G(k * 360 / 28) @ T(0, -.0232, .0355))
    torno([(.0216, -.030), (.0219, -.0298), (.0219, .0138), (.0216, .014)], "papel2", 24, tapas=False, fina=True); torno([(.0219, .006), (.0221, .0062), (.0221, .0128), (.0219, .013)], "azul", 24, tapas=False, fina=True)
    texto("ANALGÉSICO", .0040, T(0, 0, .0096), "blanco", .0222); texto("50 mg", .0066, T(0, 0, -.004), "tinta", .0221); texto("24 comprimidos", .0026, T(0, 0, -.014), "tinta", .0221); texto("▬▬▬▬▬▬", .002, T(0, 0, -.021), "tinta", .0221)
def placa_rep():                                                                                                         # placa balística de repuesto
    n = 8; pts = [(-.125, -.150), (.125, -.150), (.125, .075), (.070, .150), (-.070, .150), (-.125, .075)]; bm = bmesh.new(); f = bm.faces.new([bm.verts.new((x, 0, z)) for x, z in pts]); g = bmesh.ops.extrude_face_region(bm, geom=[f]); bmesh.ops.translate(bm, vec=(0, .020, 0), verts=[v for v in g["geom"] if isinstance(v, bmesh.types.BMVert)])
    for k in range(1, n): bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(-.125 + .25 * k / n, 0, 0), plane_no=(1, 0, 0))
    for v in bm.verts: v.co.y += 2.2 * v.co.x ** 2
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); me = bpy.data.meshes.new("q"); bm.to_mesh(me); bm.free(); o = obj(me, "tan"); b = o.modifiers.new("b", "BEVEL"); b.width = .004; b.segments = 2; b.angle_limit = .6; aplicar(o)
    texto("PLACA NIVEL IV", .012, T(0, -.0005, .055), "tinta", 0, .002); texto("CERÁMICA · STRIKE FACE", .0072, T(0, -.0005, .030), "tinta", 0, .002); cx((0, -.0005, -.045), (.10, .003, .060), "negro", .0005, fina=True); texto("7.62×51 AP", .010, T(0, -.0022, -.034), "blanco", 0, .001); texto("SAPI  L  3,2 kg", .0065, T(0, -.0022, -.056), "blanco", 0, .001)
    for s in (-1, 1): cx((s * .118, .032, -.03), (.004, .024, .16), "negro", .001, fina=True)

# ================================================================================================ BOTÍN
def oro_lingote():
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts: k = .5 + (.5 if v.co.z < 0 else .40); v.co = V((v.co.x * (.190 if v.co.z < 0 else .168), v.co.y * (.075 if v.co.z < 0 else .054), v.co.z * .042))
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=.0035, segments=2, affect="EDGES"); me = bpy.data.meshes.new("l"); bm.to_mesh(me); bm.free(); obj(me, "oro"); M = T(0, 0, .0212) @ G(-90, "X")
    cx((0, 0, .0208), (.130, .038, .0014), "oro", .0004, fina=True); texto("FINE GOLD", .0085, M @ T(-.012, 0, .008), "madera", 0, .0009); texto("999.9", .0100, M @ T(-.030, 0, -.007), "madera", 0, .0009); texto("1 KILO", .0070, M @ T(.028, 0, -.007), "madera", 0, .0009); aro((.052, .006, .0216), .0085, .0010, "laton", (0, 0, 1), 18, 5, True)
def oro_monedas():
    random.seed(4)
    for x, y, n in ((0, 0, 9), (.034, .010, 6), (-.028, .022, 4), (.010, -.033, 2)):
        for k in range(n): dx, dy = random.uniform(-.0014, .0014), random.uniform(-.0014, .0014); torno([(.0150, 0), (.0160, .0006), (.0160, .0022), (.0150, .0028), (.0140, .0028), (.0136, .0023), (.0001, .0023)], "oro", 20, T(x + dx, y + dy, k * .0029))
        texto("$", .013, T(x + dx, y + dy, n * .0029 - .0002) @ G(-90, "X"), "laton", 0, .0005)
    torno([(.0150, 0), (.0160, .0006), (.0160, .0022), (.0150, .0028), (.0140, .0028), (.0136, .0023), (.0001, .0023)], "oro", 20, T(-.044, -.018, .012) @ G(62, "Y") @ G(20)); texto("$", .013, T(-.044, -.018, .012) @ G(62, "Y") @ G(20) @ T(0, 0, .0027) @ G(-90, "X"), "laton", 0, .0005)
def joyas():
    PAL.update({TELA: "azul"}); torno([(.052, 0), (.056, .004), (.056, .016), (.050, .021), (.044, .021), (.040, .014), (.0001, .013)], "negro", 28); torno([(.0405, .0142), (.0001, .0148)], "azul", 24)
    P = [(.030 * math.cos(a), .030 * math.sin(a) * .9 - .002, .0185 + .003 * math.sin(3 * a)) for a in [2 * PI * k / 22 for k in range(22)]]
    for i, p in enumerate(P): torno([(.0001, -.0026), (.0022, -.0013), (.0026, 0), (.0022, .0013), (.0001, .0026)], "oro", 8, T(*p))
    aro((0, -.004, .0245), .0100, .0016, "plata", (.25, .85, .5), 20, 8)
    for k, (r, m) in enumerate(((.0056, "luz"),)): torno([(.0001, -.0062), (r, 0), (r * .72, .0028), (.0001, .0030)], m, 8, T(0, -.009, .0335) @ G(-28, "X"), suave=False)
    torno([(.0001, -.0070), (.0072, 0), (.0050, .0034), (.0001, .0036)], "rosa", 8, T(0, -.033, .0225) @ G(-20, "X"), suave=False); aro((0, -.033, .0225), .0076, .0012, "oro", (0, -.3, 1), 16, 5)
def reloj():
    M = G(62, "X"); torno([(.0175, -.0055), (.0200, -.0040), (.0205, .0030), (.0195, .0055), (.0172, .0060), (.0168, .0046), (.0001, .0046)], "oro", 28, M)
    torno([(.0166, .0047), (.0001, .0049)], "verde", 24, M)
    for k in range(12): cx((0, 0, 0), (.0012 if k % 3 else .0022, .0034, .0008), "oro", .0001, fina=True).data.transform(M @ G(k * 30) @ T(0, .0135, .0052))
    for k in range(40): cx((0, 0, 0), (.0009, .0010, .0050), "oro", .0001, fina=True).data.transform(M @ G(k * 9) @ T(0, .0206, .0010))
    cx((0, 0, 0), (.0011, .0098, .0007), "plata", .0001, fina=True).data.transform(M @ G(-55) @ T(0, .0042, .0058)); cx((0, 0, 0), (.0017, .0072, .0007), "plata", .0001, fina=True).data.transform(M @ G(60) @ T(0, .0030, .0056)); cil((.0200, 0, 0), (.0245, 0, 0), .0024, "oro", 10).data.transform(M)
    R = .0245                                                                                                            # malla de eslabones, cerrada como sobre un almohadón
    for k in range(17):
        a = math.radians(28 + k * 19.0); p = M @ V((0, 0, -R)) ; q = M @ T(0, 0, -R) @ Matrix.Rotation(a, 4, "X") @ T(0, 0, R * 1.0)
        for x, m, w in ((-.0068, "oro", .0052), (0, "plata", .0072), (.0068, "oro", .0052)): cx((0, 0, 0), (w, .0078, .0028), m, .0007).data.transform(q @ T(x, 0, 0))
def cuadro():
    w, h = .42, .52
    for x, z, a, b in ((0, h / 2, w + .06, .045), (0, -h / 2, w + .06, .045), (w / 2, 0, .045, h + .05), (-w / 2, 0, .045, h + .05)): cx((x, 0, z), (a, .040, b), "oro", .010, seg=2); cx((x * .90, -.014, z * .915), (a * .87 if b < .1 else .014, .022, .014 if b < .1 else h * .87), "laton", .004)
    cx((0, .004, 0), (w, .010, h), "madera", .001); random.seed(12)                                                        # paisaje al óleo: cielo, sol, montañas y agua
    for i in range(12): cx((0, -.0015 - i * .0001, .22 - i * .020), (w * .94, .002, .022), ("azul", "celeste", "celeste", "papel", "pastel", "naranja", "amarillo", "naranja", "pastel", "violeta", "azul", "azul")[i], .0001, fina=True)
    torno([(.034, 0), (.0001, .001)], "amarillo", 20, T(.06, -.0045, .085) @ G(90, "X"), True)
    cx((0, -.0030, -.130), (w * .94, .002, .205), "azul", .0001, fina=True)
    placa([(-.197, -.02), (-.13, .075), (-.07, .02), (-.01, .105), (.06, .01), (.12, .06), (.197, -.01), (.197, -.03), (-.197, -.03)], .002, "violeta", T(0, -.0050, 0), 0, True); placa([(-.197, -.03), (-.10, .028), (.0, -.012), (.08, .022), (.197, -.03)], .002, "verde", T(0, -.0062, 0), 0, True)
    for i in range(26): x, z = random.uniform(-.18, .18), random.uniform(-.225, -.045); cx((x, -.0060, z), (random.uniform(.03, .09), .002, .0045), random.choice(("azul", "celeste", "amarillo", "azul", "naranja", "celeste")), .0001, fina=True)
    placa([(-.17, -.235), (-.165, -.05), (-.150, .10), (-.135, -.05), (-.12, -.235)], .002, "tinta", T(0, -.0072, 0), 0, True)
def documentos():
    cx((0, 0, 0), (.235, .012, .315), "pastel", .002); cx((.004, -.0075, -.004), (.222, .003, .300), "papel2", .0004); cx((-.004, -.0105, .002), (.235, .002, .312), "carton", .0008); cx((.070, -.0105, .162), (.075, .002, .018), "carton", .0008)
    cx((0, -.0120, .06), (.150, .001, .060), "papel2", .0002, fina=True); texto("EXPEDIENTE 27", .0125, T(0, -.0126, .070), "tinta"); texto("Nº 0419 / NF", .0085, T(0, -.0126, .050), "tinta"); texto("CONFIDENCIAL", .0215, T(0, -.0122, -.045) @ G(16, "Y"), "rojo", 0, .0006)
    for s in (-1, 1): cx((0, 0, 0), (.176, .0010, .0024), "rojo", .0001, fina=True).data.transform(T(0, -.0122, -.045) @ G(16, "Y") @ T(0, 0, s * .021))
    banda([(-.085, -.013, .150), (-.085, -.0135, .125), (-.0815, -.0135, .125), (-.0815, -.012, .160)], .0016, .0016, "acero", (0, 1, 0), pasos=4); aro((.0, -.0125, -.118), .010, .0016, "rojo", (0, 1, 0), 14, 5, True)
def placa_video():
    cx((0, 0, 0), (.268, .038, .112), "negro", .005, seg=2); cx((0, .0215, -.004), (.262, .003, .104), "verde_pcb", .0006); cx((-.020, .012, -.060), (.090, .0016, .010), "laton", .0003)
    for x in (-.068, .066):
        torno([(.047, 0), (.047, .002)], "acero_o", 26, T(x, -.0195, 0) @ G(90, "X")); torno([(.0445, .0), (.0445, .0026)], "goma", 26, T(x, -.0195, 0) @ G(90, "X"), True); torno([(.013, 0), (.0135, .004), (.011, .0055), (.0001, .0058)], "negro", 16, T(x, -.0205, 0) @ G(90, "X"))
        for k in range(11): cx((0, 0, 0), (.0105, .0016, .030), "gris", .0003, fina=True).data.transform(T(x, -.0226, 0) @ G(k * 360 / 11, "Y") @ T(.004, 0, .0275) @ G(18, "Y") @ G(24, "Z"))
    for x0, x1, m in ((-.130, -.118, "acero"), (.118, .130, "acero")): cx(((x0 + x1) / 2, -.0195, 0), (.010, .002, .096), m, .0006)
    cx((0, -.0195, .049), (.232, .002, .005), "luz", .0004); texto("NEXUS  RTX", .0085, T(0, -.0205, 0) @ G(90, "Y"), "blanco"); cx((-.137, .006, .0), (.0022, .044, .118), "acero", .0004)
    for z in (-.025, 0, .025): cx((-.1385, .006, z), (.002, .013, .017), "negro", .0004, fina=True)
def ram():
    for k, y in enumerate((0, .016)):
        cx((k * .014, y, 0), (.133, .0016, .034), "verde_pcb", .0003); cx((k * .014, y, .006), (.129, .0072, .030), "negro", .0015); cx((k * .014, y, .0225), (.110, .0050, .005), "luz" if k == 0 else "rojo", .001); cx((k * .014, y - .0040, .006), (.092, .0010, .013), "gris", .0003, fina=True); texto("DDR5 32GB", .0072, T(k * .014, y - .0047, .006), "blanco")
        for i in range(30): cx((k * .014 - .062 + i * .0043, y, -.0150), (.0028, .0021, .0062), "laton", .0002, fina=True)
def telefono():
    M = G(-14, "X"); cx((0, 0, 0), (.0745, .0082, .158), "acero_o", .0036, seg=2).data.transform(M); cx((0, -.0040, 0), (.0705, .0012, .154), "pantalla", .0004, seg=1).data.transform(M); random.seed(3)
    for i in range(4):
        for j in range(5): cx((-.0245 + i * .0163, -.0048, .040 - j * .0205), (.0118, .0006, .0118), random.choice(("azul", "verde", "naranja", "celeste", "rojo", "amarillo", "blanco", "violeta")), .0002, fina=True).data.transform(M)
    texto("03:27", .0125, M @ T(0, -.0048, .059), "blanco"); torno([(.0022, 0), (.0001, .0004)], "gris", 10, M @ T(0, -.0047, .0725) @ G(90, "X"), True)
def notebook():
    cx((0, 0, 0), (.330, .225, .014), "acero_o", .004, seg=2); cx((0, .012, .0075), (.290, .100, .0012), "negro", .0003)
    for j in range(5):
        for i in range(14): cx((-.1345 + i * .0207, .050 - j * .0190, .0088), (.0178, .0158, .0022), "goma", .0005, fina=True)
    cx((0, -.072, .0074), (.098, .062, .0008), "gris", .0002); M = T(0, .112, .008) @ G(-14, "X"); cx((0, 0, .108), (.330, .0065, .216), "acero_o", .003, seg=2).data.transform(M); cx((0, -.0036, .110), (.310, .0010, .192), "pantalla", .0002).data.transform(M); random.seed(9)
    for i in range(13): a = random.uniform(.04, .16); cx((-.140 + a / 2 + random.choice((0, .012, .024)), -.0044, .188 - i * .0118), (a, .0005, .0042), random.choice(("luz", "verde", "blanco", "luz", "amarillo")), .0001, fina=True).data.transform(M)
    cx((.092, -.0044, .120), (.100, .0005, .092), "azul", .0001, fina=True).data.transform(M); aro((.092, -.0050, .120), .030, .0022, "luz", (0, 1, 0), 22, 4, True).data.transform(M); cil((-.10, .112, .007), (.10, .112, .007), .0055, "negro", 10)
def whisky():
    torno([(.0385, 0), (.0405, .003), (.0405, .118), (.0370, .136), (.0170, .158), (.0145, .168), (.0145, .196)], "ambar", 30); torno([(.0150, .194), (.0175, .196), (.0175, .222), (.0160, .225)], "madera", 18); torno([(.0156, .180), (.0162, .181), (.0162, .195), (.0156, .196)], "negro", 18, tapas=False)
    cx((0, -.0380, .068), (.0310, .0016, .068), "papel", .0003); texto("NIGHTFALL", .0042, T(0, -.0392, .090), "tinta"); texto("27", .0170, T(0, -.0392, .070), "madera"); texto("YEARS OLD", .0030, T(0, -.0392, .054), "tinta"); texto("SINGLE MALT", .0026, T(0, -.0392, .045), "tinta"); cx((0, -.0389, .0985), (.027, .0006, .0008), "oro", .0001, fina=True); cx((0, -.0389, .0375), (.027, .0006, .0008), "oro", .0001, fina=True)
def comida():
    torno([(.0355, 0), (.0375, .001), (.0375, .003), (.0360, .005), (.0360, .098), (.0375, .100), (.0375, .102), (.0350, .102), (.0345, .0995), (.0001, .0995)], "acero", 28)
    for k in range(5): torno([(.0360, .030 + k * .010), (.0367, .032 + k * .010), (.0360, .034 + k * .010)], "acero", 28, tapas=False, fina=True)
    torno([(.0362, .010), (.0366, .0105), (.0366, .0925), (.0362, .093)], "rojo", 28, tapas=False); torno([(.0366, .032), (.0369, .0322), (.0369, .0588), (.0366, .059)], "papel", 28, tapas=False, fina=True); texto("GUISO", .0125, T(0, 0, .0745), "blanco", .0368); texto("DE LENTEJAS", .0055, T(0, 0, .0505), "tinta", .0370); texto("400 g", .0055, T(0, 0, .0395), "tinta", .0370)
    aro((0, -.012, .1012), .0085, .0014, "acero", (0, .1, 1), 16, 5); cx((0, .002, .1008), (.010, .018, .0014), "acero", .0005)
def herramienta():                                                                                                       # llave de impacto a batería
    cil((0, -.095, .070), (0, .050, .070), .0310, "negro", 22, .006); cil((0, -.128, .070), (0, -.094, .070), .0200, "acero_o", 20, .004, r1=.0285); cx((0, -.140, .070), (.0127, .026, .0127), "acero", .0015); cil((0, -.030, .070), (0, .012, .070), .0325, "naranja", 22, .003)
    for z in (.052, .070, .088): cx((0, .051, z), (.040, .004, .006), "goma", .001, fina=True)
    placa([(-.022, .052), (.020, .052), (.024, -.045), (-.014, -.045)], .034, "naranja", T(0, .012, 0) @ G(90), .006); placa([(-.026, .036), (-.010, .036), (-.006, -.040), (-.020, -.040)], .036, "goma", T(0, .012, 0) @ G(90), .004); cx((0, -.022, .030), (.013, .014, .026), "negro", .003)
    cx((0, .016, -.064), (.072, .112, .036), "negro", .006, seg=2); cx((0, .016, -.046), (.074, .100, .010), "naranja", .002); texto("20V", .0120, T(.0365, .020, -.066) @ G(90), "blanco"); texto("20V", .0120, T(-.0365, .020, -.066) @ G(-90), "blanco")
def cobre():
    for k in range(7): aro((0, 0, -.021 + k * .0070), .046 + (k % 2) * .0016, .0038, "cobre", (.02 * (k % 3 - 1), .02, 1), 30, 8); aro((0, 0, -.021 + k * .0070), .0385, .0038, "cobre", (.02, .02 * (k % 2), 1), 28, 8)
    for a in (20, 140, 260): banda([V((r * math.cos(math.radians(a)), r * math.sin(math.radians(a)), z)) for r, z in ((.0335, -.025), (.0520, -.026), (.0535, .024), (.0335, .026))], .007, .0012, "negro", (-math.sin(math.radians(a)), math.cos(math.radians(a)), 0), True, 4)
    tubo([(.050, 0, .022), (.062, -.020, .026), (.066, -.044, .020), (.058, -.062, .012)], .0038, "cobre", res=6)
def cigarros():
    cx((0, 0, .013), (.190, .128, .026), "madera", .002); cx((0, 0, .0225), (.180, .118, .010), "papel", .0005); M = T(0, .064, .026) @ G(-68, "X"); cx((0, .066, .0), (.190, .132, .012), "madera", .002).data.transform(M); cx((0, .066, -.0062), (.176, .116, .001), "papel", .0002).data.transform(M); texto("COHIBA NF", .015, M @ T(0, .066, -.0070) @ G(90, "X") @ G(180, "Y") @ G(0), "madera", 0, .0004)
    for k in range(8): x = -.077 + k * .022; cil((x, -.054, .031), (x, .052, .031), .0098, "madera", 12, .003); torno([(.0099, 0), (.0102, .001), (.0102, .013), (.0099, .014)], "rojo", 12, T(x, -.012, .031) @ G(90, "X"), tapas=False); torno([(.0102, .005), (.0104, .0052), (.0104, .0088), (.0102, .009)], "oro", 12, T(x, -.012, .031) @ G(90, "X"), True, False)
    cx((0, -.0645, .013), (.018, .003, .014), "oro", .001)
def prototipo():                                                                                                         # procesador experimental en su caja
    cx((0, 0, 0), (.150, .118, .026), "negro", .006, seg=2); cx((0, 0, .0125), (.126, .094, .004), "goma", .001); cx((0, 0, .0155), (.062, .062, .004), "verde_pcb", .0005); cx((0, 0, .0190), (.040, .040, .005), "plata", .0012); cx((0, 0, .0222), (.019, .019, .0016), "luz", .0003)
    for s in (-1, 1):
        for k in range(12): cx((s * .0265, -.0245 + k * .00445, .0178), (.0052, .0022, .0012), "oro", .0002, fina=True); cx((-.0245 + k * .00445, s * .0265, .0178), (.0022, .0052, .0012), "oro", .0002, fina=True)
        cil((s * .055, -.036, .013), (s * .055, -.036, .018), .004, "acero", 10); cil((s * .055, .036, .013), (s * .055, .036, .018), .004, "acero", 10)
    for x, y, z in ((-.026, -.040, .0150), (.0, -.040, .0150), (.026, -.040, .0150)): cx((x, y, z), (.014, .005, .002), "luz", .0003, fina=True)
    texto("X-27", .008, T(0, .0385, .0150) @ G(-90, "X"), "blanco"); cx((0, -.0595, .002), (.030, .004, .012), "acero", .001)
def caja_seg():                                                                                                          # caja de seguridad del operador: polímero con traba y teclado
    cx((0, 0, .028), (.236, .176, .056), "tan2", .010, seg=2); cx((0, 0, .066), (.240, .180, .020), "tan", .009, seg=2); cx((0, 0, .0565), (.242, .182, .004), "goma", .001)
    for x in (-.078, -.026, .026, .078): cx((x, 0, .0765), (.026, .150, .004), "tan2", .0015, fina=True)
    for x in (-.084, .084): cx((x, -.093, .050), (.030, .008, .040), "acero_o", .002); cx((x, -.0975, .058), (.020, .004, .014), "acero", .001, fina=True)
    cx((0, -.092, .034), (.072, .008, .034), "negro", .003); cx((-.014, -.0966, .040), (.034, .0016, .012), "pantalla", .0004, fina=True); texto("LOCK", .0070, T(-.014, -.0976, .040), "verde"); cx((.024, -.0966, .034), (.012, .0016, .022), "acero", .0008, fina=True)
    for i in range(4): cx((-.027 + i * .0085, -.0966, .026), (.0062, .0016, .0062), "goma", .0006, fina=True)
    for x in (-.115, .115):
        for y in (-.085, .085): cx((x, y, .030), (.020, .020, .064), "goma", .005)
    tubo([(-.050, .086, .066), (-.044, .108, .070), (.044, .108, .070), (.050, .086, .066)], .0055, "negro", res=6)
def maletin():                                                                                                           # maletín de aluminio abierto, lleno de fajos
    cx((0, 0, .030), (.440, .310, .060), "acero", .008, seg=2); cx((0, 0, .0585), (.412, .282, .006), "goma", .002); M = T(0, .150, .060) @ G(-16, "X"); cx((0, .017, .155), (.440, .034, .310), "acero", .008, seg=2).data.transform(M); cx((0, -.0012, .155), (.412, .004, .282), "goma", .002).data.transform(M); cx((0, -.0040, .200), (.300, .003, .130), "negro", .003).data.transform(M); random.seed(4)
    for f_ in range(3):
        for c_ in range(5):
            x, y = -.160 + c_ * .080, -.090 + f_ * .090; z = .070 + random.uniform(-.003, .004); cx((x, y, z), (.066, .078, .018), "papel2", .001, (0, 0, random.uniform(-2, 2))); cx((x, y, z + .0096), (.060, .072, .0010), "verde", .0002, fina=True); cx((x, y, z + .0008), (.0675, .022, .0205), "papel", .0004); cx((x, y + .026, z + .0104), (.020, .012, .0006), "papel2", .0001, fina=True); cx((x, y - .026, z + .0104), (.020, .012, .0006), "papel2", .0001, fina=True)
    for x in (-.130, .130): cx((x, -.158, .046), (.040, .008, .030), "acero_o", .002); cx((x, -.1625, .050), (.026, .004, .012), "laton", .001, fina=True)
    tubo([(-.060, -.156, .030), (-.052, -.182, .026), (.052, -.182, .026), (.060, -.156, .030)], .0075, "negro", res=6)
    for x in (-.214, .214):
        for y in (-.149, .149): cx((x, y, .030), (.018, .018, .064), "acero_o", .004)
def servidor_nucleo():                                                                                                   # hoja de servidor con la tapa sacada
    cx((0, 0, 0), (.300, .420, .010), "acero_o", .002)
    for x in (-.147, .147): cx((x, 0, .022), (.006, .420, .050), "acero_o", .001)
    cx((0, .206, .022), (.300, .008, .050), "acero_o", .001); cx((0, -.206, .022), (.300, .010, .050), "negro", .002); cx((0, .010, .0065), (.284, .380, .003), "verde_pcb", .0005)
    for x in (-.066, .066):
        cx((x, .030, .024), (.080, .092, .032), "plata", .001)
        for k in range(9): cx((x - .034 + k * .0085, .030, .043), (.0032, .092, .010), "plata", .0003, fina=True)
        for k in range(4): cx((x - .052 - .0, .118 + k * .0, .020), (.004, .120, .030), "negro", .0005) if k == 0 else cx((x - .052 + k * .012, .118, .020), (.004, .110, .030), "verde" if k % 2 else "negro", .0005)
    for k in range(6): cx((-.118 + k * .047, -.120, .022), (.040, .112, .030), "negro", .002); cx((-.118 + k * .047, -.2125, .022), (.040, .004, .032), "goma", .001); cx((-.118 + k * .047, -.2150, .030), (.028, .002, .003), "luz", .0002, fina=True); cx((-.130 + k * .047, -.2150, .012), (.005, .002, .003), "verde" if k != 3 else "rojo", .0002, fina=True)
    cx((0, -.040, .026), (.120, .034, .006), "oro", .001); texto("NF-CORE 01", .0125, T(0, -.040, .0296) @ G(-90, "X"), "tinta"); tubo([(-.110, .080, .012), (-.122, .020, .040), (-.116, -.060, .024)], .0035, "naranja", res=6); tubo([(.110, .080, .012), (.124, .020, .040), (.116, -.060, .024)], .0035, "azul", res=6)
def camara():                                                                                                            # cámara réflex con su lente
    cx((0, 0, .046), (.138, .054, .078), "negro", .010, seg=2); cx((0, .002, .092), (.056, .050, .026), "negro", .008, seg=2); cx((-.058, -.022, .044), (.030, .034, .074), "goma", .010, seg=2)
    M = T(.010, -.026, .044) @ G(90, "X"); torno([(.034, 0), (.036, .002), (.036, .010), (.0345, .012), (.0345, .034), (.0365, .036), (.0365, .052), (.0350, .054), (.0350, .066), (.0375, .068), (.0375, .078), (.0350, .080), (.0310, .080), (.0290, .070), (.0001, .066)], "negro", 30, M); torno([(.0369, .038), (.0372, .0385), (.0372, .0495), (.0369, .050)], "goma", 30, M, tapas=False); torno([(.0352, .0140), (.0356, .0142), (.0356, .0166), (.0352, .0168)], "rojo", 30, M, True, False); torno([(.0285, .0705), (.0200, .0735), (.0001, .0745)], "vidrio", 26, M)
    cil((-.052, .002, .084), (-.052, .002, .096), .0125, "negro", 18); cil((-.056, -.024, .080), (-.056, -.024, .088), .0070, "acero", 14); cil((.048, .002, .084), (.048, .002, .093), .0140, "negro", 18); cx((0, .0010, .1062), (.022, .020, .004), "acero_o", .001); texto("NOCTA", .0090, T(0, -.0238, .095), "blanco"); cx((0, .0278, .044), (.078, .002, .052), "pantalla", .0008)
    for s_ in (-1, 1): aro((s_ * .070, 0, .076), .0055, .0012, "acero", (1, 0, 0), 14, 5)
    tubo([(.072, 0, .078), (.098, .012, .062), (.104, .020, .020), (.070, .044, .004), (.010, .052, .002), (-.060, .046, .004), (-.100, .020, .022), (-.096, .010, .064), (-.072, 0, .078)], .0042, "goma", res=5)
def muestra():                                                                                                           # estuche con ampollas del laboratorio
    cx((0, 0, .014), (.150, .096, .028), "gris", .006, seg=2); cx((0, 0, .0275), (.134, .080, .004), "goma", .001); M = T(0, .044, .028) @ G(-14, "X"); cx((0, .007, .048), (.150, .014, .096), "gris", .005, seg=2).data.transform(M); cx((0, -.0006, .048), (.120, .002, .066), "amarillo", .0005).data.transform(M); texto("RIESGO BIO", .0125, M @ T(0, -.0022, .058), "tinta", 0, .0005); texto("NIVEL 4", .0140, M @ T(0, -.0022, .036), "tinta", 0, .0005)
    for k, m in enumerate(("luz", "luz", "rosa", "luz")):
        x = -.048 + k * .032; torno([(.0105, 0), (.0115, .001), (.0115, .022), (.0105, .023)], m, 18, T(x, -.006, .028)); torno([(.0118, .022), (.0118, .034), (.0070, .040), (.0070, .044)], "celeste", 18, T(x, -.006, .028)); torno([(.0082, .043), (.0086, .044), (.0086, .052), (.0076, .053)], "acero", 16, T(x, -.006, .028)); torno([(.0117, .007), (.0120, .0072), (.0120, .0168), (.0117, .017)], "papel2", 18, T(x, -.006, .028), True, False)
    for x in (-.044, .044): cx((x, -.0495, .022), (.018, .005, .014), "acero", .001)
def billetera():                                                                                                         # billetera fría de criptomonedas con su clave en acero
    M = T(0, 0, .012) @ G(8); cx((0, 0, 0), (.098, .058, .012), "negro", .005, seg=2).data.transform(M); cx((-.010, 0, .0064), (.052, .034, .0012), "pantalla", .0003).data.transform(M); texto("84,2", .0120, M @ T(-.010, .006, .0072) @ G(-90, "X"), "luz"); texto("NFC", .0070, M @ T(-.010, -.008, .0072) @ G(-90, "X"), "blanco"); cil((.034, 0, .005), (.034, 0, .0085), .0110, "acero", 20).data.transform(M); cil((.034, 0, .0085), (.034, 0, .0094), .0050, "naranja", 14, fina=True).data.transform(M); cx((-.052, 0, 0), (.008, .013, .005), "acero", .0008).data.transform(M)
    N = T(.012, .020, .002) @ G(-14); cx((0, 0, 0), (.110, .070, .003), "acero", .001).data.transform(N)
    for f_ in range(4): cx((-.030, .022 - f_ * .014, .0017), (.036, .0050, .0006), "tinta", .0001, fina=True).data.transform(N); cx((.026, .022 - f_ * .014, .0017), (.036, .0050, .0006), "tinta", .0001, fina=True).data.transform(N)
    aro((.078, .036, .003), .0110, .0016, "acero_o", (0, 0, 1), 18, 5)
def tarjeta(fondo, franja, titulo, sub):
    M = G(-20, "X"); cx((0, 0, 0), (.0860, .0016, .0540), fondo, .0006, seg=1).data.transform(M); cx((0, -.0009, .0170), (.0858, .0004, .0110), franja, .0001, fina=True).data.transform(M); texto("NIGHTFALL", .0058, M @ T(-.016, -.0011, .0170), "blanco"); texto(titulo, .0088, M @ T(-.006, -.0010, .0020), "blanco"); texto(sub, .0038, M @ T(-.006, -.0010, -.0070), "blanco")
    cx((-.0305, -.0010, -.0150), (.0120, .0006, .0095), "oro", .0002, fina=True).data.transform(M)
    for k in (-1, 0, 1): cx((-.0305, -.0014, -.0150 + k * .0030), (.0120, .0003, .0004), "tinta", .00005, fina=True).data.transform(M)
    for k in range(18): cx((.0055 + k * .0018, -.0010, -.0170), (.0011 if k % 3 else .0005, .0005, .0090), "blanco", .00005, fina=True).data.transform(M)
    aro((.0305, -.0010, .0040), .0068, .0007, "blanco", (0, 1, 0), 20, 4, True).data.transform(M)
def tarjeta_boveda(): tarjeta("azul", "tinta", "BÓVEDA", "ACCESO NIVEL 4")
def tarjeta_bunker(): tarjeta("rojo", "tinta", "BÚNKER", "ACCESO RESTRINGIDO")

GRANDES = {"notebook": 384, "cuadro": 384, "documentos": 384, "medkit": 384, "surgical_kit": 384, "torniquete": 384, "g_frag": 384, "placa_video": 384}
# ================================================================================================ HORNEADO
def hornear(QUE):
    lado = GRANDES.get(QUE, 320) * 2; VV, F, Q, S, quien = [], [], [], [], []
    for o in ALTAS:
        me = o.data; me.calc_loop_triangles(); n = len(VV); VV += [v.co.copy() for v in me.vertices]; Q += [v.normal.copy() for v in me.vertices]; m = o["mat"]; m = PAL.get(m, "goma") if not isinstance(m, str) else m; su = bool(o.get("suave")) or not isinstance(o["mat"], str) and len(me.polygons) > 60
        for t in me.loop_triangles: F.append([n + i for i in t.vertices]); quien.append(m); S.append(su)
    A = BVHTree.FromPolygons(VV, F); P0 = np.array(VV); tam = float((P0.max(0) - P0.min(0)).max()); eps = max(tam * .012, .0012); dist = tam * .16
    V2, F2, SU = [], [], []
    for q in ALTAS:
        if q.get("fina"): continue
        me = q.data
        if len(me.polygons) > 700: m = q.copy(); m.data = q.data.copy(); ESC.collection.objects.link(m); d = m.modifiers.new("d", "DECIMATE"); d.ratio = 420 / len(me.polygons); aplicar(m); me = m.data; bpy.data.objects.remove(m)
        me.calc_loop_triangles(); k = len(V2); V2 += [v.co.copy() for v in me.vertices]; F2 += [[k + i for i in p.vertices] for p in me.polygons]
    me = bpy.data.meshes.new(QUE); me.from_pydata(V2, [], F2); o = bpy.data.objects.new(QUE, me); ESC.collection.objects.link(o)
    if QUE in PIEZAS and len(F2) and sum(len(f) - 2 for f in F2) > TOPES.get(QUE, 2300): bpy.context.view_layer.objects.active = o; d = o.modifiers.new("d", "DECIMATE"); d.ratio = TOPES.get(QUE, 2300) * .92 / sum(len(f) - 2 for f in F2); aplicar(o)
    bpy.context.view_layer.objects.active = o; bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.ops.object.shade_smooth_by_angle(angle=math.radians(46)); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.uv.smart_project(angle_limit=math.radians(58), island_margin=.006, area_weight=.4); bpy.ops.object.mode_set(mode="OBJECT")
    t_ = o.modifiers.new("t", "TRIANGULATE"); aplicar(o) if False else None; o.modifiers.clear(); me = o.data; bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm, faces=bm.faces); bm.to_mesh(me); bm.free(); me.uv_layers[0].name = "UV"; me.calc_tangents(uvmap="UV"); me.calc_loop_triangles()
    nl = len(me.loops); uv = np.empty(nl * 2, "f"); me.uv_layers["UV"].data.foreach_get("uv", uv); uv = uv.reshape(-1, 2); P = np.array([v.co for v in me.vertices]); LV = np.array([l.vertex_index for l in me.loops]); LN = np.array([l.normal for l in me.loops]); LT = np.array([l.tangent for l in me.loops]); LS = np.array([l.bitangent_sign for l in me.loops])
    D = np.zeros((lado, lado, 3)); N = np.zeros((lado, lado, 3)); N[:] = (.5, .5, .1); lleno = np.zeros((lado, lado), bool); rng = np.random.default_rng(5); hem = rng.normal(size=(16, 3)); hem /= np.linalg.norm(hem, axis=1)[:, None]; hem = [V(h) for h in hem]
    for t in me.loop_triangles:
        L = list(t.loops); q = uv[L] * lado - .5; x0, y0 = np.floor(q.min(0)).astype(int); x1, y1 = np.ceil(q.max(0)).astype(int); x0, y0 = max(x0, 0), max(y0, 0); x1, y1 = min(x1, lado - 1), min(y1, lado - 1); den = (q[1, 1] - q[2, 1]) * (q[0, 0] - q[2, 0]) + (q[2, 0] - q[1, 0]) * (q[0, 1] - q[2, 1])
        if abs(den) < 1e-9: continue
        pv, nv, tv = P[LV[L]], LN[L], LT[L]; sg = LS[L[0]]
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                a = ((q[1, 1] - q[2, 1]) * (x - q[2, 0]) + (q[2, 0] - q[1, 0]) * (y - q[2, 1])) / den; b = ((q[2, 1] - q[0, 1]) * (x - q[2, 0]) + (q[0, 0] - q[2, 0]) * (y - q[2, 1])) / den; c = 1 - a - b
                if min(a, b, c) < -.02 or lleno[y, x]: continue
                p = V(a * pv[0] + b * pv[1] + c * pv[2]); n = V(a * nv[0] + b * nv[1] + c * nv[2]).normalized(); tg = V(a * tv[0] + b * tv[1] + c * tv[2]).normalized(); h = A.ray_cast(p + n * eps, -n, eps * 2.4)
                if h[0] is None: h = A.find_nearest(p)
                if h[0] is None: continue
                f = F[h[2]]; hn = h[1]
                if S[h[2]]:
                    v0, v1, v2 = VV[f[0]], VV[f[1]], VV[f[2]]; e0, e1, e2 = v1 - v0, v2 - v0, h[0] - v0; d00, d01, d11, d20, d21 = e0.dot(e0), e0.dot(e1), e1.dot(e1), e2.dot(e0), e2.dot(e1); dn = d00 * d11 - d01 * d01
                    if abs(dn) > 1e-22:
                        s1 = (d11 * d20 - d01 * d21) / dn; s2 = (d00 * d21 - d01 * d20) / dn; q_ = Q[f[0]] * (1 - s1 - s2) + Q[f[1]] * s1 + Q[f[2]] * s2
                        if q_.length > .5 and abs(q_.normalized().dot(hn)) > .72: hn = q_.normalized()
                if hn.dot(n) < 0: hn = -hn
                o_ = h[0] + hn * tam * .003; oc = 0.0
                for v in hem:
                    v = v if v.dot(hn) > 0 else -v; g = A.ray_cast(o_, v, dist)
                    if g[0] is not None: oc += (1 - g[3] / dist) * v.dot(hn)
                ao = max(0.0, 1.0 - oc / len(hem) * 2.4); col, me_, br = C[quien[h[2]]]; ru = 1.0 + .10 * noise.noise(h[0] * (9 / tam)) + .05 * noise.noise(h[0] * (55 / tam)); k = (.38 + .62 * ao) * (.93 + .09 * hn.z) * ru
                D[y, x] = [c_ * k for c_ in col]; bt = n.cross(tg) * sg; w = V((hn.dot(tg), hn.dot(bt), max(hn.dot(n), .15))).normalized(); N[y, x] = (w.x * .5 + .5, w.y * .5 + .5, (.5 if me_ else 0) + .47 * br * (.5 + .5 * ao)); lleno[y, x] = True
    cub = lleno.mean(); D = np.clip(D, 0, 1)
    for _ in range(10):
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            m = ~lleno & np.roll(lleno, (dy, dx), (0, 1))
            for I in (D, N): I[m] = np.roll(I, (dy, dx), (0, 1))[m]
            lleno |= m
    for n, I in (("c", D), ("n", N)): im = bpy.data.images.new(n, lado, lado); px = np.ones((lado, lado, 4), "f"); px[:, :, :3] = I; im.colorspace_settings.name = "Non-Color"; im.pixels.foreach_set(px.ravel()); im.filepath_raw = os.path.join(SAL, "o_%s_%s.png" % (QUE, n)); im.file_format = "PNG"; im.save()
    for q in list(bpy.data.objects):
        if q is not o: bpy.data.objects.remove(q)
    bpy.context.view_layer.objects.active = o; o.select_set(True); bpy.ops.export_scene.gltf(filepath=os.path.join(SAL, "o_%s.glb" % QUE), export_format="GLB", use_selection=True, export_tangents=True, export_materials="NONE", export_animations=False)
    print("LISTO %s: fina %d → liviana %d triángulos · %.0f mm · dibujo %d² (%.0f %%)" % (QUE, len(F), len(me.loop_triangles), tam * 1000, lado, cub * 100))

def vista(ids):
    """Todos juntos, sin render: para revisar las formas."""
    ESC.render.engine = "BLENDER_WORKBENCH"; ESC.display.shading.light = "STUDIO"; ESC.display.shading.show_cavity = True; ESC.display.shading.color_type = "OBJECT"; W = 7; ESC.render.resolution_x = 1680; H = math.ceil(len(ids) / W); ESC.render.resolution_y = 240 * H; TODO = []
    for i, q in enumerate(ids):
        n = len(ALTAS); PAL.clear(); globals()[q](); mias = ALTAS[n:]; P = np.array([v.co for o in mias for v in o.data.vertices]); c = V((P.max(0) + P.min(0)) / 2); r = float(np.linalg.norm(P - np.array(c), axis=1).max()); M = T((i % W) * 1.0 - (W - 1) / 2, 0, -(i // W) * 1.0 + (H - 1) / 2) @ Matrix.Scale(.47 / r, 4) @ G(26, "X") @ G(-32) @ T(*-c)
        for o in mias:
            o.data.transform(M); m = o["mat"]; m = PAL.get(m, "goma") if not isinstance(m, str) else m; o.color = (*C[m][0], 1)
            if o.get("suave") or not isinstance(o["mat"], str):
                for p in o.data.polygons: p.use_smooth = True
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); ESC.collection.objects.link(cam); cam.data.type = "ORTHO"; cam.data.ortho_scale = W; cam.location = (0, -8, 0); cam.rotation_euler = (PI / 2, 0, 0); ESC.camera = cam; ESC.render.filepath = os.path.join(SAL, "malla.png"); bpy.ops.render.render(write_still=True); print("VISTA", len(ids))

TODOS = "g_frag g_smoke g_stun g_incendiary c4 mine bandage torniquete medkit surgical_kit inj_life inj_adrenaline analgesico placa_rep oro_lingote oro_monedas joyas reloj cuadro documentos placa_video ram telefono notebook whisky comida herramienta cobre cigarros prototipo caja_seg maletin servidor_nucleo camara muestra billetera tarjeta_boveda tarjeta_bunker".split()
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "piezas.py")).read())                                          # miras, silenciadores, cargadores…
ids = TODOS if ARG[0] == "todos" else (PIEZAS if ARG[0] == "piezas" else ARG[0].split(","))
if "malla" in ARG: vista(ids)
else:
    for q in ids:
        for o in list(bpy.data.objects): bpy.data.objects.remove(o)
        ALTAS.clear(); PAL.clear(); random.seed(q); globals()[q](); hornear(q)
