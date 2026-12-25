"""MOCHILAS, CASCOS, CINTURONES Y PLACAS del operador, hechos en Blender: tela simulada (se infla y se arruga entre costuras), cintas MOLLE, hebillas, cierres → malla liviana + dibujo
de detalle y relieve. Sin render: el detalle se hornea con rayos sobre la malla fina (BVH), en segundos.
  blender -b --factory-startup --python tools/equipo/equipo.py -- <pack_1…4 | helmet_1…4 | belt_1…3 | placa_1…4 | vest_1…4 | funda_1> <carpeta de salida> [malla]
Sale <id>.glb (una superficie; UV = detalle, UV2 = tela en metros), <id>_d.png (R tono, 0,5 = neutro · G qué es tela de camuflaje · B brillo) y <id>_n.png (relieve).
La tela la pinta el juego (systems/actor/equipo.gd + tela.gdshader) con el camuflaje elegido. Ejes de Blender: x = izquierda-derecha, -y = adelante, z = arriba."""
import bpy, bmesh, sys, math, random, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from costura import *
import numpy as np
from mathutils import Vector, Matrix, noise
from mathutils.bvhtree import BVHTree
QUE, SAL = sys.argv[sys.argv.index("--") + 1:][:2]; random.seed(QUE); os.makedirs(SAL, exist_ok=True)

def hombreras(z1, w=0.105):
    """Tirantes: del borde de arriba pasan por el hombro y bajan al pecho (medido sobre los operadores; el origen es la espalda a 1,22 m del piso)."""
    for s in (-1, 1): banda([(s * w * 0.8, 0.03, z1 - 0.05), (s * w, -0.0 + 0.012, z1 + 0.02), (s * w * 1.06, -0.075, 0.300), (s * w * 1.10, -0.165, 0.285), (s * w * 1.10, -0.255, 0.225), (s * w * 1.06, -0.315, 0.135), (s * w * 1.12, -0.318, 0.045)], 0.052, 0.013, CINTA, (1, 0, 0))

# ================================================================================================ MOCHILAS   (y = 0 es la espalda; el cuerpo de la mochila va hacia +y)
def mochila(n):
    D = {1: (0.25, 0.13, 0.38), 2: (0.29, 0.165, 0.46), 3: (0.32, 0.19, 0.52), 4: (0.35, 0.22, 0.60)}[n]; w, d, h = D; cz = {1: 0.02, 2: 0.0, 3: -0.01, 4: 0.0}[n]; z0, z1 = cz - h / 2, cz + h / 2
    # Las piezas se arman mirando a -y (así «apoyo atrás» = la espalda) y al final se gira todo.
    arr = lambda p, t: (p[0] * (1.0 - 0.10 * max(0, p[2] / t[2]) ** 2 * 2), p[1] * (1.0 - 0.18 * max(0, p[2] / t[2] + 0.1)) , p[2])
    ap = {1: (), 2: (cz - 0.10, cz + 0.07), 3: (cz - 0.10, cz + 0.08), 4: (cz - 0.18, cz - 0.03, cz + 0.12)}[n]; cuerpo = bolsa((0, -d / 2, cz), D, 0.045, 0.024, forma=arr, aprieta=ap); A = arbol([cuerpo]); partes = [cuerpo]
    if n == 1:
        b = bolsa((0, -d - 0.018, cz - 0.075), (0.205, 0.055, 0.19), 0.022, 0.012); partes.append(b); A = arbol(partes)
        molle(A, -0.085, 0.085, cz - 0.15, cz - 0.02)
        cierre([pegar((x, -0.5, z), (0, 1, 0), A, 0.002, 0.9) for x, z in ((-0.095, cz + 0.0), (-0.085, cz + 0.022), (0, cz + 0.027), (0.085, cz + 0.022), (0.095, cz + 0.0))], pegar((0.06, -0.5, cz + 0.025), (0, 1, 0), A, 0.002, 0.9))
        for k in range(3):                                             # cordón elástico en zigzag
            z = cz + 0.045 + k * 0.036; tubo([pegar((x, -0.5, z + dz), (0, 1, 0), A, 0.004, 0.9) for x, dz in ((-0.075, 0), (-0.03, 0.016), (0.03, 0.020), (0.075, 0.036))], 0.0028, GOMA); tubo([pegar((x, -0.5, z + dz), (0, 1, 0), A, 0.004, 0.9) for x, dz in ((0.075, 0), (0.03, 0.016), (-0.03, 0.020), (-0.075, 0.036))], 0.0028, GOMA)
    else:
        bw = w * 0.80; alto_b = {2: 0.195, 3: 0.215, 4: 0.25}[n]; zb = z0 + alto_b / 2 + 0.018; b1 = bolsa((0, -d - 0.024, zb), (bw, 0.075, alto_b), 0.026, 0.014)
        za = zb + alto_b / 2 + {2: 0.082, 3: 0.088, 4: 0.095}[n]; hb = {2: 0.135, 3: 0.150, 4: 0.165}[n]; b2 = bolsa((0, -d * 0.93 - 0.016, za), (bw * 0.92, 0.055, hb), 0.022, 0.012); partes += [b1, b2]
        if n >= 3:
            for s in (-1, 1):
                hs = {3: 0.24, 4: 0.40}[n]; q = bolsa((s * (w / 2 + 0.030), -d * 0.52, z0 + hs / 2 + 0.03), (0.075, 0.115, hs), 0.026, 0.012); partes.append(q)
        if n == 4: tapa = bolsa((0, -d * 0.52, z1 + 0.022), (w * 1.02, d * 1.18, 0.085), 0.034, 0.016); partes.append(tapa)
        A = arbol(partes)
        molle(A, -bw / 2 + 0.022, bw / 2 - 0.022, zb - alto_b / 2 + 0.028, zb + alto_b / 2 - 0.040); molle(A, -bw * 0.46 + 0.02, bw * 0.46 - 0.02, za - hb / 2 + 0.018, za + hb / 2 - 0.045)
        for z, x, hh in ((zb, bw / 2, alto_b), (za, bw * 0.46, hb)):
            zc = z + hh / 2 - 0.022; cierre([pegar((q * x, -0.6, zc - 0.03 * abs(q) ** 6), (0, 1, 0), A, 0.0015, 1.0) for q in (-1.0, -0.9, -0.5, 0, 0.5, 0.9, 1.0)], pegar((x * 0.55, -0.6, zc), (0, 1, 0), A, 0.002, 1.0))
        for z in ({2: (zb + 0.01, za + 0.01), 3: (zb + 0.03, za + 0.02), 4: (zb - 0.02, zb + 0.12, za + 0.045)}[n]):
            for s0, s1 in ((0.56, 0.735), (0.765, 0.94)): faja(A, z, 0.6, c=(0, -d * 0.5), desde=s0, hasta=s1, alto=0.004)
            for s in (-1, 1): hebilla(pegar((s * bw * 0.40, -0.6, z), (0, 1, 0), A, 0.004, 1.0), (0, -1, 0), 1.0, math.pi / 2)
        if n >= 3: caja(pegar((0, -0.6, za + 0.012), (0, 1, 0), A, 0.003, 1.0), (0.085, 0.005, 0.048), GOMA, 0.002)                 # parche de velcro
        if n == 3:
            tubo([(0.09, -0.05, z1 - 0.03), (0.10, -0.04, z1 + 0.06), (0.103, -0.035, z1 + 0.17)], 0.006, GOMA); caja((0.103, -0.035, z1 + 0.175), (0.014, 0.014, 0.03), GOMA, 0.005)                         # antena de radio
        if n == 4:
            for s in (-1, 1):                                          # cintas de la tapa hasta el bolsillo
                banda([pegar((s * 0.085, -0.6, z), (0, 1, 0), A, 0.005, 1.0) for z in (z1 + 0.045, z1 + 0.01, z1 - 0.045, za + 0.055)], 0.025, 0.003, CINTA, (1, 0, 0)); hebilla(pegar((s * 0.085, -0.6, z1 - 0.035), (0, 1, 0), A, 0.007, 1.0))
            cil = [(x, -d * 0.55, z0 - 0.058) for x in (-w * 0.56, 0, w * 0.56)]; tubo(cil, 0.062, COLCHON, res=24)                                    # colchoneta enrollada
            for s in (-1, 1): banda([(s * 0.10, -d * 0.55 + 0.066 * math.cos(a), z0 - 0.058 + 0.066 * math.sin(a)) for a in [k / 10 * 2 * math.pi for k in range(10)]], 0.025, 0.004, CINTA, (1, 0, 0), True)
            for s in (-1, 1): tubo([(s * w * 0.566, -d * 0.55 + (0.012 + 0.0036 * k) * math.cos(k * 0.55), z0 - 0.058 + (0.012 + 0.0036 * k) * math.sin(k * 0.55)) for k in range(14)], 0.003, GOMA)
    # costuras del cuerpo, manija de arriba y panel de la espalda
    for s in (-1, 1): tubo([pegar((s * 0.5, y, z), (-s, 0, 0), A, 0.0, 1.0) for y, z in ((-d * 0.80, z0 + 0.05), (-d * 0.84, cz - h * 0.2), (-d * 0.80, cz + h * 0.12), (-d * 0.66, z1 - 0.075))], 0.0034, CINTA)
    zt = z1 + (0.075 if n == 4 else 0.006); banda([(-0.045, -0.030, zt - 0.012), (-0.036, -0.030, zt + 0.026), (0, -0.030, zt + 0.036), (0.036, -0.030, zt + 0.026), (0.045, -0.030, zt - 0.012)], 0.024, 0.006, CINTA, (0, 1, 0))
    caja((0, 0.004, cz), (w * 0.86, 0.016, h * 0.88), GOMA, 0.007)
    for o in ALTAS: o.data.transform(Matrix.Rotation(math.pi, 4, "Z"))                                        # ahora la mochila queda detrás (+y) y la espalda en y = 0
    hombreras(min(z1, 0.255))

# ================================================================================================ CASCOS   (origen = hueso de la cabeza; -y = adelante). Entran por encima del casco que ya trae cada operador.
CX, CY, CZ = 0.134, 0.158, 0.158; OY, OZ = -0.026, 0.066                                                 # medio ancho, medio largo, alto de la cúpula; centro
def cupula(p):
    """¿Dónde está la cáscara en la dirección p? (elipsoide apenas cuadrado)"""
    k = (abs(p.x / CX) ** 2.25 + abs(p.y / CY) ** 2.25 + abs(max(p.z, 0) / CZ) ** 2.35 + abs(min(p.z, 0) / (CZ * 1.1)) ** 2.25); return p / max(k ** (1 / 2.25), 1e-6)
def sobre(az, el, alto=0.0):
    """Punto sobre la cáscara: az 0 = adelante, 90 = izquierda; el = altura en grados."""
    a, e = math.radians(az), math.radians(el); d = Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e))); p = cupula(d); return p + d * alto + Vector((0, OY, OZ)), d
def cascara(borde, mat=TELA, arruga=0.0018, alto=0.0, seg=150):
    """Cúpula recortada por `borde(az)` (grados de altura) con la funda de tela: gajos cosidos y arrugas."""
    bm = bmesh.new(); nr = 56; V = []
    for i in range(seg):
        az = i / seg * 360; e0 = borde(az); col = []
        for j in range(nr + 1):
            e = e0 + (90 - e0) * (j / nr) ** 0.92; p, d = sobre(az, e, 0)
            q = p * 26; z = noise.multi_fractal(Vector((q.x, q.y, q.z * 0.8)), 0.9, 2.1, 4) - 0.9; tir = noise.noise(Vector((az * 0.16, e * 0.03, 3.0)))
            f = min(1.0, (e - e0) / 9.0); g = min(abs(((az + 45) % 90) - 45) / 2.2, 1.0) if e < 74 else 1.0                          # cuatro gajos: la costura hunde la tela
            col.append(bm.verts.new(p + d * (alto + arruga * (z * 0.9 + tir * 1.6 * (1 - f * 0.6)) - 0.0016 * (1 - g))))
        V.append(col)
    for i in range(seg):
        for j in range(nr): a = V[i]; b = V[(i + 1) % seg]; bm.faces.new((a[j], b[j], b[j + 1], a[j + 1]))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-4); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); me = bpy.data.meshes.new("k"); bm.to_mesh(me); bm.free(); o = obj(me, mat); o["cascara"] = 1; return o
def puesto(o_c, o_t, mat, az, el, alto, r=0.003, gira=0.0):
    p, d = sobre(az, el, alto); M = Matrix.Translation(p) @ d.to_track_quat("-Y", "Z").to_matrix().to_4x4() @ Matrix.Rotation(math.radians(gira), 4, "Y"); o = caja(o_c, o_t, mat, r); o.data.transform(M); return o
def borde_goma(borde, r=0.0052, mat=GOMA): tubo([sobre(az, borde(az), 0.001)[0] for az in range(0, 360, 6)], r, mat, True, res=4)
def rampa(a, b, x): x = max(0.0, min(1.0, (x - a) / (b - a))); return x * x * (3 - 2 * x)
def casco(n):
    lejos = lambda az: min(az % 360, 360 - az % 360)                                                    # 0 = frente, 180 = nuca
    pasgt = lambda az: -9 - 13 * rampa(48, 78, lejos(az)) - 4 * rampa(110, 160, lejos(az)) + 8 * rampa(30, 0, lejos(az)) * 0.3        # cubre orejas (PASGT/ACH)
    alto_ = lambda az: -7 + 13 * rampa(45, 72, lejos(az)) - 27 * rampa(112, 146, lejos(az))                                            # corte alto (FAST): deja libres las orejas
    b = pasgt if n in (1, 2, 4) else alto_; cascara(b, arruga={1: 0.0026, 2: 0.0022, 3: 0.0016, 4: 0.0020}[n]); borde_goma(b, 0.0055 if n != 4 else 0.008)
    cinta = lambda e0, ancho, m, al=0.003: banda([sobre(az, e0 - 3 * rampa(60, 150, lejos(az)), al)[0] for az in range(0, 360, 10)], ancho, 0.004, m, (0, 0, 1), True, 4)
    if n == 1:
        cinta(4, 0.026, CINTA)                                                                           # banda elástica con presillas
        for az in range(15, 360, 30): puesto((0, 0, 0), (0.012, 0.004, 0.027), CINTA, az, 4 - 3 * rampa(60, 150, lejos(az)), 0.006, 0.001)
        for az, el in ((38, 34), (-38, 34), (90, 40), (-90, 40), (150, 30), (-150, 30)): puesto((0, 0, 0), (0.030, 0.003, 0.010), CINTA, az, el, 0.002, 0.001, 20)
    if n == 2:
        cinta(3, 0.028, GOMA)
        for az in (-9, 9): puesto((0, 0, 0), (0.014, 0.005, 0.030), PLAST, az, 3, 0.006, 0.002)
        for s in (-1, 1): puesto((0, -0.018, 0.002), (0.070, 0.036, 0.050), VIDRIO, s * 17, 17, 0.004, 0.014)                       # antiparras subidas
        for s in (-1, 1): puesto((0, -0.012, 0.002), (0.082, 0.030, 0.062), GOMA, s * 17, 17, 0.002, 0.012)
        puesto((0, 0, 0), (0.060, 0.004, 0.040), GOMA, 180, 32, 0.002, 0.001); puesto((0, 0, 0), (0.036, 0.010, 0.022), PLAST, 180, 6, 0.004, 0.003)
    if n in (3, 4):                                                                                      # soporte de visión nocturna
        puesto((0, 0, 0), (0.052, 0.009, 0.050), PLAST, 0, 14, 0.004, 0.004); puesto((0, -0.006, 0), (0.026, 0.012, 0.030), METAL, 0, 14, 0.004, 0.002)
        for x in (-0.019, 0.019):
            for z in (-0.018, 0.018): puesto((x, -0.005, z), (0.007, 0.004, 0.007), METAL, 0, 14, 0.004, 0.003)
    if n == 3:
        for s in (-1, 1):
            banda([sobre(s * az, e, 0.007)[0] for az, e in ((44, 10), (62, 12), (82, 13), (102, 11), (116, 5))], 0.022, 0.011, PLAST, (0, 0, 1))      # riel lateral
            for az in range(50, 112, 9): puesto((0, 0, 0), (0.006, 0.006, 0.020), PLAST, s * az, 11.5 if az < 100 else 9, 0.013, 0.001)
            puesto((0, 0, -0.056), (0.072, 0.040, 0.086), PLAST, s * 90, 6, 0.000, 0.022); puesto((0, -0.022, -0.056), (0.050, 0.010, 0.060), GOMA, s * 90, 6, 0.000, 0.010)                 # auricular
            banda([sobre(s * 90, e, 0.010)[0] for e in (-6, 6, 18, 27)], 0.016, 0.005, PLAST, (0, 1, 0))
            puesto((0, 0, 0), (0.044, 0.004, 0.052), GOMA, s * 60, 44, 0.001, 0.002, 18 * s); puesto((0, 0, 0), (0.040, 0.004, 0.060), GOMA, s * 128, 40, 0.001, 0.002, -14 * s)      # velcros
        p, _ = sobre(-90, -26, 0.02); tubo([p + Vector((0, -0.012, -0.02)), p + Vector((0.004, -0.060, -0.048)), p + Vector((0.030, -0.108, -0.060)), p + Vector((0.062, -0.128, -0.060))], 0.0032, GOMA); caja(p + Vector((0.068, -0.129, -0.060)), (0.024, 0.014, 0.014), GOMA, 0.005)       # micrófono
        puesto((0, -0.012, 0), (0.090, 0.028, 0.046), TELA, 180, 10, 0.003, 0.008); puesto((0, -0.028, 0.004), (0.094, 0.004, 0.018), CINTA, 180, 10, 0.003, 0.001)                 # bolsillo de contrapeso
        puesto((0, -0.008, 0), (0.026, 0.016, 0.044), PLAST, 180, 58, 0.002, 0.006); puesto((0, -0.017, 0.008), (0.014, 0.006, 0.014), VIDRIO, 180, 58, 0.002, 0.003)                # baliza
        tubo([sobre(180, 46, 0.004)[0], sobre(200, 30, 0.004)[0], sobre(235, 18, 0.005)[0], sobre(262, 8, 0.008)[0]], 0.0026, GOMA)
    if n == 4:
        cinta(-2, 0.030, CINTA)
        for s in (-1, 1):
            puesto((0, 0, -0.070), (0.115, 0.022, 0.110), TELA, s * 100, -10, 0.004, 0.012); puesto((0, -0.012, -0.070), (0.090, 0.006, 0.080), CINTA, s * 100, -10, 0.004, 0.004)       # orejeras blindadas
            puesto((0, -0.004, 0), (0.030, 0.020, 0.030), METAL, s * 74, 6, 0.006, 0.009); puesto((0, 0, 0), (0.044, 0.004, 0.056), GOMA, s * 58, 46, 0.001, 0.002, 18 * s)
        # visera blindada levantada: marco y vidrio curvo
        def vis(al, e0, e1, gr, m, amp):
            bm = bmesh.new(); N = 30; V = [[bm.verts.new(sobre(-amp + 2 * amp * i / N, e0 + (e1 - e0) * j / 6, al)[0]) for j in range(7)] for i in range(N + 1)]
            for i in range(N):
                for j in range(6): bm.faces.new((V[i][j], V[i + 1][j], V[i + 1][j + 1], V[i][j + 1]))
            me = bpy.data.meshes.new("v"); bm.to_mesh(me); bm.free(); o = obj(me, m); s = o.modifiers.new("s", "SOLIDIFY"); s.thickness = gr; aplicar(o)
        vis(0.034, 16, 50, 0.010, VIDRIO, 50)
        for e in (14, 52): banda([sobre(az, e, 0.034)[0] for az in range(-56, 57, 8)], 0.014, 0.018, PLAST, (0, 0, 1), False, 4)
        for s in (-1, 1): banda([sobre(s * 56, e, 0.034)[0] for e in (14, 28, 40, 52)], 0.014, 0.018, PLAST, (s, 1, 0), False, 4); banda([sobre(s * 74, 6, 0.016)[0], sobre(s * 66, 14, 0.030)[0], sobre(s * 56, 24, 0.036)[0]], 0.018, 0.008, PLAST, (0, 0, 1))

# ================================================================================================ CINTURONES   (origen = el eje del cuerpo a la altura del cinturón, 0,99 m; -y = adelante, +x = su izquierda)
BA, BB = 0.190, 0.148                                                     # medio ancho y medio fondo de la cintura (el juego la ajusta a cada operador)
def cint(a, al=0.0, z=0.0):
    """Punto del contorno en el ángulo a (0 = frente, + = su izquierda) y hacia dónde mira."""
    r = math.radians(a); s, c = math.sin(r), math.cos(r); e = 2 / 2.25; p = Vector((BA * math.copysign(abs(s) ** e, s), -BB * math.copysign(abs(c) ** e, c), z)); n = Vector((p.x / BA ** 2, p.y / BB ** 2, 0)).normalized(); return p + n * al, n
def grupo(hacer, a, al, z, gira=0.0):
    """Arma algo mirando a -y (espalda en y = 0) y lo cose al cinturón en el ángulo a."""
    k = len(ALTAS); hacer(); p, n = cint(a, al, z); M = Matrix.Translation(p) @ Matrix.Rotation(math.atan2(n.x, -n.y), 4, "Z") @ Matrix.Rotation(gira, 4, "Y")
    for o in ALTAS[k:]: o.data.transform(M)
def cruz(p, t):
    x, y, z = p; caja((x, y, z), (t * 1.5, 0.003, t * 1.5), BLANCO, 0.001); caja((x, y - 0.002, z), (t * 1.15, 0.003, t * 0.38), ROJO, 0.0005); caja((x, y - 0.002, z), (t * 0.38, 0.003, t * 1.15), ROJO, 0.0005)
def botiquin():
    w, d, h = 0.128, 0.062, 0.138; b = bolsa((0, -d / 2, -0.012), (w, d, h), 0.020, 0.010, 0.0042); A = arbol([b]); cierre([pegar((q * w * 0.47, -0.3, 0.040 - 0.022 * abs(q) ** 5), (0, 1, 0), A, 0.001, 0.6) for q in (-1, -.9, -.5, 0, .5, .9, 1)], pegar((w * 0.30, -0.3, 0.040), (0, 1, 0), A, 0.002, 0.6))
    p = pegar((0, -0.3, -0.012), (0, 1, 0), A, 0.0015, 0.6); cruz(p, 0.040); faja(A, -0.056, 0.4, c=(0, -d / 2), ancho=0.022, alto=0.003); hebilla(pegar((0, -0.3, -0.056), (0, 1, 0), A, 0.004, 0.6), (0, -1, 0), 0.8, math.pi / 2); banda([(-0.020, -0.014, 0.056), (-0.016, -0.014, 0.076), (0.016, -0.014, 0.076), (0.020, -0.014, 0.056)], 0.018, 0.004, CINTA, (0, 1, 0))
def torniquete():                                                        # parado a lo ancho: correa doblada, varilla con su traba y la punta roja para tirar
    caja((0, -0.014, 0), (0.145, 0.022, 0.040), GOMA, 0.007); caja((0.004, -0.028, 0), (0.082, 0.006, 0.034), PLAST, 0.002); tubo([(-0.052, -0.035, 0.005), (0.054, -0.035, -0.005)], 0.0062, PLAST); caja((0.046, -0.034, -0.004), (0.014, 0.012, 0.036), PLAST, 0.003); caja((-0.080, -0.013, 0), (0.024, 0.014, 0.034), ROJO, 0.003); caja((0.046, -0.041, -0.004), (0.014, 0.003, 0.026), BLANCO, 0.001)
    for x in (-0.040, 0.028): banda([(x, 0.002, 0.024), (x, -0.020, 0.026), (x, -0.042, 0.015), (x, -0.043, -0.015), (x, -0.020, -0.026), (x, 0.002, -0.024)], 0.024, 0.0035, CINTA, (1, 0, 0))
def cargador(dos=False):                                                 # portacargador abierto arriba: se ve el cargador y el elástico que lo retiene
    w, d, h = 0.074, 0.036, 0.112; b = bolsa((0, -d / 2 - 0.002, -0.022), (w, d, h), 0.009, 0.004, 0.0042); caja((0, -d / 2 - 0.002, 0.046), (0.060, 0.022, 0.050), PLAST, 0.005, (0.05, 0, 0)); caja((0, -d / 2 - 0.002, 0.072), (0.064, 0.026, 0.008), GOMA, 0.003, (0.05, 0, 0)); A = arbol([b]); molle(A, -0.030, 0.030, -0.070, -0.008)
    tubo([(-0.026, -d - 0.001, 0.020), (-0.012, -d - 0.004, 0.050), (0.0, -d - 0.002, 0.082), (0.012, -d - 0.004, 0.050), (0.026, -d - 0.001, 0.020)], 0.0026, GOMA); caja((0, -d - 0.003, 0.080), (0.016, 0.006, 0.020), CINTA, 0.002)
def granada():
    b = bolsa((0, -0.034, -0.022), (0.072, 0.064, 0.090), 0.024, 0.006, 0.0042); tubo([(0, -0.034, 0.010), (0, -0.034, 0.034)], 0.0235, PLAST, res=6); tubo([(0, -0.034, 0.030), (0, -0.034, 0.052)], 0.012, METAL); banda([(0.004, -0.036, 0.055), (0.024, -0.040, 0.050), (0.031, -0.044, 0.020), (0.031, -0.046, 0.000)], 0.016, 0.003, METAL, (0, 1, 0)); tubo([(-0.030 + 0.012 * math.cos(q), -0.034, 0.044 + 0.012 * math.sin(q)) for q in [k * math.pi / 6 for k in range(12)]], 0.0016, METAL, True)
    A = arbol([b]); banda([(0, -0.068, -0.030), (0, -0.070, 0.004), (0, -0.056, 0.036), (0, -0.034, 0.060), (0, -0.006, 0.040)], 0.024, 0.0035, CINTA, (1, 0, 0)); caja((0, -0.072, -0.012), (0.016, 0.004, 0.016), METAL, 0.005)
def radio():
    bolsa((0, -0.022, -0.020), (0.068, 0.042, 0.110), 0.010, 0.003, 0.0042); caja((0, -0.022, 0.044), (0.056, 0.030, 0.040), PLAST, 0.004); tubo([(-0.017, -0.022, 0.060), (-0.017, -0.022, 0.150)], 0.0048, GOMA); tubo([(0.015, -0.022, 0.060), (0.015, -0.022, 0.074)], 0.007, PLAST); banda([(-0.036, -0.022, 0.012), (-0.030, -0.046, 0.030), (0.030, -0.046, 0.030), (0.036, -0.022, 0.012)], 0.018, 0.003, CINTA, (0, 0, 1))
def cinturon(n):
    vuelta = lambda ancho, esp, al, m, z=0.0, paso=8: banda([cint(a, al, z)[0] for a in range(0, 360, paso)], ancho, esp, m, (0, 0, 1), True, 3)
    def filas(zs, ancho, al, a0=24, a1=336):                             # MOLLE en redondo: la cinta se separa entre costura y costura
        for z in zs: banda([cint(a, al + 0.003 * abs(math.sin(math.pi * k / 4)) ** 0.6, z)[0] for k, a in enumerate([a0 + (a1 - a0) * q / 112 for q in range(113)])], ancho, 0.003, CINTA, (0, 0, 1), False, 1)
    e = {1: 0.007, 2: 0.012, 3: 0.018}[n]
    vuelta({1: 0.046, 2: 0.058, 3: 0.086}[n], e, e / 2, TELA if n > 1 else CINTA)
    if n == 1: vuelta(0.026, 0.003, e + 0.001, CINTA)
    if n == 2: vuelta(0.040, 0.005, e + 0.002, CINTA); filas((0.0,), 0.026, e + 0.004)
    if n == 3:
        vuelta(0.042, 0.006, e + 0.003, CINTA)
        for z in (-0.041, 0.041): tubo([cint(a, e * 0.55, z)[0] for a in range(0, 360, 8)], 0.0055, CINTA, True, 3)
        filas((-0.024, 0.024), 0.022, e + 0.005)
    al = e + 0.006                                                       # hebilla de combate: placa, dos trabas y el pasador
    for c, t, m, r in (((0, -0.005, 0), (0.062, 0.010, 0.044), METAL, 0.005), ((0, -0.011, 0), (0.034, 0.005, 0.030), PLAST, 0.003), ((-0.028, -0.010, 0), (0.010, 0.007, 0.026), PLAST, 0.003), ((0.028, -0.010, 0), (0.010, 0.007, 0.026), PLAST, 0.003)): grupo(lambda: caja(c, t, m, r), 0, al, 0)
    for s in (-1, 1): grupo(lambda: caja((0, -0.002, 0), (0.012, 0.006, 0.054 if n < 3 else 0.060), CINTA, 0.002), s * 24, al, 0)
    grupo(botiquin, -128, e + 0.004, 0.0); grupo(torniquete, 180, e + 0.006, 0.0)
    if n == 2: grupo(cargador, -84, e + 0.006, 0.0); grupo(granada, 142, e + 0.006, 0.0)
    if n == 3: grupo(cargador, -72, e + 0.008, 0.0); grupo(cargador, -95, e + 0.008, 0.0); grupo(granada, 128, e + 0.008, 0.0); grupo(granada, 151, e + 0.008, 0.0); grupo(radio, 104, e + 0.008, 0.012)

# ================================================================================================ PISTOLERA de muslo   (origen = la articulación de la cadera derecha; z = hacia la cadera a lo largo del muslo, -x = afuera, -y = adelante)
RM = (0.0985, 0.1040)                                                      # radio del muslo a 12,5 y a 21,5 cm (el juego la ajusta a cada operador)
def funda():
    X = -0.140; W, F0, F1, Z0, Z1 = 0.046, -0.036, 0.042, -0.262, -0.088; e = 0.0065; cy = (F0 + F1) / 2; ff = F1 - F0; cz = (Z0 + Z1) / 2; h = Z1 - Z0
    for c, t in (((X - W / 2 + e / 2, cy, cz), (e, ff, h)), ((X + W / 2 - e / 2, cy, cz + 0.006), (e, ff, h + 0.012)), ((X, F0 + e / 2, cz - 0.010), (W, e, h - 0.020)), ((X, F1 - e / 2, cz - 0.004), (W, e, h - 0.008)), ((X, cy, Z0 + e / 2), (W, ff, e))): caja(c, t, PLAST, 0.0032)   # paredes: queda abierta arriba, la pistola entra de verdad
    caja((X - W / 2 - 0.0012, cy, cz - 0.010), (0.004, ff - 0.014, h - 0.050), TELA, 0.0018)                       # paño de cordura sobre el polímero
    for z in (cz - 0.052, cz + 0.030): caja((X - W / 2 - 0.0036, cy, z), (0.004, ff - 0.010, 0.020), CINTA, 0.001)
    for y in (F0 + 0.010, F1 - 0.010):
        for z in (Z0 + 0.012, Z1 - 0.014): tubo([(X - W / 2 - 0.0005, y, z), (X - W / 2 - 0.0036, y, z)], 0.0042, METAL, res=3)
    caja((X + 0.004, F1 - 0.004, Z1 + 0.010), (0.034, 0.008, 0.030), PLAST, 0.003); caja((X - W / 2 + 0.001, F1 - 0.012, Z1 + 0.004), (0.008, 0.018, 0.024), PLAST, 0.003)              # traba de seguridad
    # placa que apoya en el muslo
    def f(u, v): a = math.radians(-46 + 92 * u); z = -0.094 - 0.150 * v; r = 0.103 + 0.007 * v; return Vector((-r * math.cos(a), -r * math.sin(a), z)), Vector((-math.cos(a), -math.sin(a), 0))
    k = cascaron(f, 30, 40, 0.007, PLAST, 0.0); caja((-0.114, 0.0, cz), (0.014, 0.046, 0.110), PLAST, 0.003); tubo([f(u, v)[0] for u, v in [(q / 10, 0) for q in range(10)] + [(1, q / 10) for q in range(10)] + [(1 - q / 10, 1) for q in range(10)] + [(0, 1 - q / 10) for q in range(10)]], 0.0042, CINTA, True, 3)
    # correa que la cuelga del cinturón: baja por la cadera, da la vuelta al cinturón y tiene su hebilla
    banda([(-0.108, 0, -0.118), (-0.105, 0, -0.088), (-0.096, 0, -0.050), (-0.092, 0, -0.010), (-0.096, 0, 0.030), (-0.106, 0, 0.056), (-0.108, 0, 0.090), (-0.098, 0, 0.108), (-0.080, 0, 0.100)], 0.048, 0.0045, CINTA, (0, 1, 0)); hebilla((-0.096, 0, -0.018), (-1, 0, 0.06), 1.25); caja((-0.108, 0, 0.074), (0.006, 0.056, 0.030), CINTA, 0.002)
    # correas del muslo, apenas caídas hacia adentro, con hebilla adelante
    for z, r in ((-0.125, RM[0] + 0.006), (-0.215, RM[1] + 0.006)):
        P = []
        for a in range(0, 360, 12): q = math.radians(a); ad = 0.5 - 0.5 * math.cos(q); P.append((-(r - 0.006 * ad) * math.cos(q) , -(r + 0.006 * abs(math.sin(q))) * math.sin(q), z + 0.016 * ad))
        banda(P, 0.036, 0.0045, CINTA, (0, 0, 1), True, 3); q = math.radians(74); hebilla((-(r + 0.004) * math.cos(q), -(r + 0.012) * math.sin(q), z + 0.006), (-math.cos(q), -math.sin(q), 0), 1.0, math.pi / 2)

# ================================================================================================ PLACAS QUE SUMA EL CHALECO según su nivel: 1 ingle · 2 brazo · 3 cuello
def cascaron(f, nu, nv, esp, mat=TELA, arruga=0.0014):
    """Pieza acolchada: superficie f(u, v) → (punto, normal) con espesor, abombada entre costuras."""
    bm = bmesh.new(); V = []
    for i in range(nu + 1):
        c = []
        for j in range(nv + 1):
            u, v = i / nu, j / nv; p, n = f(u, v); b = min(u, 1 - u, v, 1 - v); c.append(bm.verts.new(p + n * (0.005 * min(1, b / 0.14) ** 0.6 + arruga * noise.noise(p * 42) + arruga * 0.8 * noise.noise(p * 95))))
        V.append(c)
    for i in range(nu):
        for j in range(nv): bm.faces.new((V[i][j], V[i + 1][j], V[i + 1][j + 1], V[i][j + 1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); me = bpy.data.meshes.new("p"); bm.to_mesh(me); bm.free(); o = obj(me, mat); s = o.modifiers.new("s", "SOLIDIFY"); s.thickness = esp; s.offset = 0; aplicar(o); return o
def placa(n):
    borde = lambda f, r=0.0045, m=CINTA: tubo([f(u, v)[0] for u, v in [(k / 12, 0) for k in range(12)] + [(1, k / 12) for k in range(12)] + [(1 - k / 12, 1) for k in range(12)] + [(0, 1 - k / 12) for k in range(12)]], r, m, True, 3)
    if n == 1:                                                           # protector de ingle: cuelga del cinturón (el mismo marco)
        def f(u, v): w = 0.080 - 0.026 * v ** 1.4; x = (u * 2 - 1) * w * (1 - 0.25 * max(0, v - 0.85) / 0.15 * abs(u * 2 - 1)); p = Vector((x, -BB - 0.030 + 0.9 * x * x / BA + 0.010 * v, 0.045 - 0.205 * v)); return p, Vector((-1.8 * x / BA, -1, 0)).normalized()
        o = cascaron(f, 36, 44, 0.016); borde(f); A = arbol([o]); molle(A, -0.055, 0.055, -0.075, 0.010); caja(pegar((0, -0.4, -0.108), (0, 1, 0), A, 0.001, 0.6), (0.060, 0.004, 0.026), GOMA, 0.001)
    if n == 2:                                                           # hombrera: abraza el brazo (origen = el hombro, +x = hacia el codo, z = arriba)
        def f(u, v):
            a = math.radians(-112 + 224 * u); x = 0.022 + 0.150 * v; ry = 0.098 - 0.014 * v; rz = 0.090 - 0.012 * v; k = 1 - 0.16 * max(0, abs(a) - 1.2) * v
            return Vector((x + 0.022 * abs(math.sin(a)) * (0.5 - v), -ry * math.sin(a) * k - 0.004, rz * math.cos(a))), Vector((0, -math.sin(a), math.cos(a)))
        o = cascaron(f, 72, 34, 0.015); borde(f)
        for v in (0.36, 0.68): banda([f(u / 24, v)[0] + f(u / 24, v)[1] * (0.0125 + 0.0024 * abs(math.sin(math.pi * u / 3))) for u in range(2, 23)], 0.024, 0.003, CINTA, (1, 0, 0), False, 3)
        for v in (0.80,): banda([Vector((0.022 + 0.150 * v, -0.086 * math.sin(math.radians(a)), 0.078 * math.cos(math.radians(a)))) for a in range(105, 256, 15)], 0.028, 0.005, GOMA, (1, 0, 0), False, 3)
        p, no = f(0.5, 0.17); caja(p + no * 0.010, (0.034, 0.050, 0.004), GOMA, 0.001)
    if n == 3:                                                           # cuello alto por atrás y a los costados (origen = la base del cuello)
        def f(u, v): a = math.radians(62 + 236 * u); c = math.cos(a); h = 0.058 * (0.55 + 0.45 * rampa(62, 120, min(62 + 236 * u, 298 - 236 * u))); r = 0.093 + 0.012 * v; return Vector((r * 1.02 * math.sin(a), -r * c + 0.004, 0.018 + h * v - 0.012 * c)), Vector((math.sin(a), -c, 0))
        o = cascaron(f, 80, 18, 0.015); borde(f)
    if n == 4:                                                           # placas laterales, debajo de los brazos (origen = el eje del cuerpo a 1,17 m)
        for s in (-1, 1):
            def f(u, v): a = math.radians(s * (57 + 66 * u)); x = math.sin(a); y = -math.cos(a); c = 0.012 * max(0, abs(u - 0.5) * 2 - 0.7) / 0.3; z = 0.085 - c - (0.170 - 2 * c) * v; return Vector((0.186 * x, 0.156 * y, z)), Vector((x / 0.186, y / 0.156, 0)).normalized()
            o = cascaron(f, 26, 26, 0.020); borde(f)
            for v in (0.24, 0.50, 0.76): banda([f(u / 24, v)[0] + f(u / 24, v)[1] * (0.0150 + 0.0024 * abs(math.sin(math.pi * u / 4))) for u in range(1, 24)], 0.024, 0.003, CINTA, (0, 0, 1), False, 3)
            for v in (0.24, 0.76):                                       # correas que la atan al chaleco, adelante y atrás
                for a0, a1 in ((34, 60), (120, 146)): banda([Vector((0.180 * math.sin(math.radians(s * a)), -0.152 * math.cos(math.radians(a)), 0.085 - 0.17 * v)) for a in range(a0, a1 + 1, 6)], 0.024, 0.004, CINTA, (0, 0, 1), False, 3)

# ================================================================================================ CHALECOS (los puestos vienen con cada operador; éste es el de la foto y el que queda en el piso)
def chaleco(n):
    global BA, BB
    BA, BB = 0.168, 0.128; e = {1: 0.016, 2: 0.024, 3: 0.028, 4: 0.034}[n]; alto = {1: 0.40, 2: 0.33, 3: 0.35, 4: 0.40}[n]; ab = {1: 74, 2: 56, 3: 58, 4: 62}[n]; Z = 0.175
    def pano(s):
        def f(u, v):
            a = math.radians((u * 2 - 1) * ab); h = abs(u * 2 - 1); esc = 0.075 * max(0, 1 - (h / 0.52) ** 2) ** 0.5 if s < 0 else 0.030 * max(0, 1 - (h / 0.52) ** 2) ** 0.5; sis = 0.125 * rampa(0.60, 1.0, h) ** 1.5; z1 = Z - esc - sis; z0 = Z - alto + 0.018 * rampa(0.80, 1.0, h)
            z = z1 + (z0 - z1) * v; x, y = math.sin(a), math.cos(a); return Vector((BA * x, s * BB * y, z)), Vector((x / BA, s * y / BB, 0)).normalized()
        cascaron(f, 44, 46, e); tubo([f(u, v)[0] for u, v in [(k / 16, 0) for k in range(16)] + [(1, k / 12) for k in range(12)] + [(1 - k / 16, 1) for k in range(16)] + [(0, 1 - k / 12) for k in range(12)]], 0.0055, CINTA, True, 3)
        return f
    F, D = pano(-1), pano(1); al = e / 2 + 0.006
    for s in (-1, 1): banda([(s * 0.098, -BB * 0.86 - 0.006, Z - 0.055), (s * 0.100, -BB * 0.74, Z + 0.010), (s * 0.102, -0.050, Z + 0.052), (s * 0.103, 0.0, Z + 0.060), (s * 0.102, 0.050, Z + 0.052), (s * 0.100, BB * 0.76, Z + 0.010), (s * 0.098, BB * 0.88 + 0.006, Z - 0.050)], 0.058, 0.016 if n > 1 else 0.012, TELA, (1, 0, 0)); caja((s * 0.102, 0, Z + 0.070), (0.046, 0.070, 0.006), CINTA, 0.002)
    zc = Z - alto + 0.085                                                # faja lateral
    for s in (-1, 1):
        banda([Vector((BA * 1.03 * math.sin(math.radians(s * a)), -BB * 1.05 * math.cos(math.radians(a)), zc)) for a in range(int(ab) - 10, 191 - int(ab), 8)], 0.125 if n > 2 else 0.080, 0.010, TELA, (0, 0, 1), False, 3)
        if n > 1:
            for z in ((-0.036, 0.0, 0.036) if n > 2 else (-0.020, 0.020)): banda([Vector((BA * 1.075 * math.sin(math.radians(s * a)), -BB * 1.09 * math.cos(math.radians(a)), zc + z)) for a in range(int(ab) - 8, 189 - int(ab), 8)], 0.022, 0.003, CINTA, (0, 0, 1), False, 3)
    filas = {1: (), 2: (0.52,), 3: (0.42, 0.56), 4: (0.36, 0.48, 0.60)}[n]
    for v in filas: banda([F(u / 28, v)[0] + F(u / 28, v)[1] * (al + 0.0024 * abs(math.sin(math.pi * u / 4))) for u in range(3, 26)], 0.024, 0.003, CINTA, (0, 0, 1), False, 3)
    if n == 1:
        for v in (0.44, 0.60): banda([F(u / 28, v)[0] + F(u / 28, v)[1] * al for u in range(4, 25)], 0.036, 0.003, CINTA, (0, 0, 1), False, 3)
    p, q = F(0.5, 0.20); caja(p + q * al, (0.100, 0.004, 0.038), GOMA, 0.001)                      # velcro del nombre
    zb = Z - alto + 0.082
    if n == 2: [grupo(cargador, a, al, zb) for a in (-28, 0, 28)]
    if n == 3: [grupo(cargador, a, al, zb) for a in (-42, -15, 12)]; grupo(botiquin, 47, al + 0.002, zb + 0.004); grupo(radio, -52, al, zb + 0.115)
    if n == 4: [grupo(cargador, a, al, zb) for a in (-50, -25, 0, 25)]; grupo(botiquin, 56, al + 0.002, zb + 0.004); grupo(radio, -50, al, zb + 0.150); grupo(granada, 42, al, zb + 0.140); grupo(torniquete, 0, al, zb + 0.100)

# ================================================================================================ HORNEADO
def ordenar_uv(f, uv):
    """El exportador puede escribir los dos mapas al revés: TEXCOORD_0 tiene que ser el del detalle."""
    import json, struct
    b = bytearray(open(f, "rb").read()); l = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + l]); at = j["meshes"][0]["primitives"][0]["attributes"]
    def caja_(k): a = j["accessors"][at[k]]; v = j["bufferViews"][a["bufferView"]]; q = np.frombuffer(bytes(b[28 + l:]), "f4", a["count"] * 2, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, 2); return q[:, 0].min(), q[:, 0].max()
    m = (uv[:, 0].min(), uv[:, 0].max())
    if abs(caja_("TEXCOORD_0")[0] - m[0]) + abs(caja_("TEXCOORD_0")[1] - m[1]) > 1e-4:
        at["TEXCOORD_0"], at["TEXCOORD_1"] = at["TEXCOORD_1"], at["TEXCOORD_0"]; t = json.dumps(j, separators=(",", ":")).encode(); t += b" " * (-len(t) % 4); r = bytes(b[20 + l:]); open(f, "wb").write(b"glTF" + struct.pack("<II", 2, 20 + len(t) + len(r)) + struct.pack("<I", len(t)) + b"JSON" + t + r)
def hornear(caras, lado):
    V, F, Q, S = [], [], [], []; quien = []
    for o in ALTAS:
        me = o.data; me.calc_loop_triangles() if hasattr(me, "calc_loop_triangles") else None; n = len(V); V += [v.co.copy() for v in me.vertices]; no = [v.normal.copy() for v in me.vertices]; Q += no
        suave = o["mat"] in (TELA, COLCHON) or len(me.polygons) > 60
        for t in me.loop_triangles: F.append([n + i for i in t.vertices]); quien.append(o["mat"]); S.append(suave)
    A = BVHTree.FromPolygons(V, F)
    # malla liviana: todo fundido en una sola piel y simplificado
    V2, F2 = [], []
    for q in ALTAS:
        me = q.data
        if q.get("cascara"):                                            # la cúpula es una superficie abierta: con espesor hacia adentro, si no el volumen se pierde
            m = q.copy(); m.data = q.data.copy(); ESC.collection.objects.link(m); s = m.modifiers.new("e", "SOLIDIFY"); s.thickness = 0.012; s.offset = -1; aplicar(m); me = m.data
        me.calc_loop_triangles(); k = len(V2); V2 += [v.co.copy() for v in me.vertices]; F2 += [[k + i for i in t.vertices] for t in me.loop_triangles]
    me = bpy.data.meshes.new("junta"); me.from_pydata(V2, [], F2); o = bpy.data.objects.new("baja", me); ESC.collection.objects.link(o)
    r = o.modifiers.new("r", "REMESH"); r.mode = "VOXEL"; r.voxel_size = {"h": 0.0042, "b": 0.0046, "f": 0.0034}.get(QUE[0], 0.0065 if QUE.startswith("pack") else 0.0044); r.adaptivity = 0.0; aplicar(o)
    if QUE[0] == "h":                                                   # el lado de adentro nunca se ve: afuera
        bm = bmesh.new(); bm.from_mesh(o.data); C = Vector((0, OY, OZ)); fu = []
        for f in bm.faces:
            q = f.calc_center_median() - C
            if (q - cupula(q)).length > 0.007 and q.length < cupula(q).length and f.normal.dot(q) < 0: fu.append(f)
        bmesh.ops.delete(bm, geom=fu, context="FACES"); bm.to_mesh(o.data); bm.free()
    sm = o.modifiers.new("s", "SMOOTH"); sm.factor = 0.5; sm.iterations = 2; aplicar(o)
    d = o.modifiers.new("d", "DECIMATE"); d.ratio = min(1.0, caras / max(len(o.data.polygons) * 2, 1)); d.use_collapse_triangulate = True; aplicar(o)
    bpy.context.view_layer.objects.active = o; o.select_set(True)
    bpy.ops.object.shade_smooth()
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=0.006, area_weight=0.6); bpy.ops.object.mode_set(mode="OBJECT")
    me = o.data; me.uv_layers[0].name = "UV"; u2 = me.uv_layers.new(name="TELA"); me.calc_tangents(uvmap="UV"); me.calc_loop_triangles()
    uv = np.empty(len(me.loops) * 2, "f"); me.uv_layers["UV"].data.foreach_get("uv", uv); uv = uv.reshape(-1, 2); P = np.array([v.co for v in me.vertices]); LV = np.array([l.vertex_index for l in me.loops]); LN = np.array([l.normal for l in me.loops]); LT = np.array([l.tangent for l in me.loops]); LS = np.array([l.bitangent_sign for l in me.loops])
    for p in me.polygons:                                               # tela proyectada por la cara que más mira: 1 unidad = 1 metro (el juego la multiplica por el tamaño del dibujo)
        n = p.normal; k = max(range(3), key=lambda i: abs(n[i]) * (1.0 if i != 2 else 0.9))
        for li in p.loop_indices: c = me.vertices[me.loops[li].vertex_index].co; u2.data[li].uv = ((c.y, c.z) if k == 0 else ((c.x, c.z) if k == 1 else (c.x, c.y)))
    D = np.zeros((lado, lado, 4)); D[:, :, 3] = 1; N = np.zeros((lado, lado, 3)); N[:] = (0.5, 0.5, 1.0); lleno = np.zeros((lado, lado), bool); rng = np.random.default_rng(5)
    hem = rng.normal(size=(18, 3)); hem /= np.linalg.norm(hem, axis=1)[:, None]; dist = 0.05; T = me.loop_triangles
    for t in T:
        L = list(t.loops); q = uv[L] * lado - 0.5; x0, y0 = np.floor(q.min(0)).astype(int); x1, y1 = np.ceil(q.max(0)).astype(int); x0, y0 = max(x0, 0), max(y0, 0); x1, y1 = min(x1, lado - 1), min(y1, lado - 1)
        den = (q[1, 1] - q[2, 1]) * (q[0, 0] - q[2, 0]) + (q[2, 0] - q[1, 0]) * (q[0, 1] - q[2, 1])
        if abs(den) < 1e-9: continue
        pv, nv, tv = P[LV[L]], LN[L], LT[L]; sg = LS[L[0]]
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                a = ((q[1, 1] - q[2, 1]) * (x - q[2, 0]) + (q[2, 0] - q[1, 0]) * (y - q[2, 1])) / den; b = ((q[2, 1] - q[0, 1]) * (x - q[2, 0]) + (q[0, 0] - q[2, 0]) * (y - q[2, 1])) / den; c = 1 - a - b
                if min(a, b, c) < -0.02 or lleno[y, x]: continue
                w = (a, b, c); p = Vector(w[0] * pv[0] + w[1] * pv[1] + w[2] * pv[2]); n = Vector(w[0] * nv[0] + w[1] * nv[1] + w[2] * nv[2]).normalized(); tg = Vector(w[0] * tv[0] + w[1] * tv[1] + w[2] * tv[2]).normalized()
                h = A.ray_cast(p + n * 0.016, -n, 0.045)
                if h[0] is None: h = A.find_nearest(p)
                if h[0] is None: continue
                f = F[h[2]]; hn = h[1]
                if S[h[2]]:                                             # normal suavizada de la malla fina
                    v0, v1, v2 = V[f[0]], V[f[1]], V[f[2]]; e0, e1, e2 = v1 - v0, v2 - v0, h[0] - v0; d00, d01, d11, d20, d21 = e0.dot(e0), e0.dot(e1), e1.dot(e1), e2.dot(e0), e2.dot(e1); dn = d00 * d11 - d01 * d01
                    if abs(dn) > 1e-18: s1 = (d11 * d20 - d01 * d21) / dn; s2 = (d00 * d21 - d01 * d20) / dn; hn = (Q[f[0]] * (1 - s1 - s2) + Q[f[1]] * s1 + Q[f[2]] * s2).normalized()
                if hn.dot(n) < 0: hn = -hn
                o_ = h[0] + hn * 0.0012; oc = 0.0
                for r_ in hem:
                    v = Vector(r_); v = v if v.dot(hn) > 0 else -v; g = A.ray_cast(o_, v, dist)
                    if g[0] is not None: oc += (1 - g[3] / dist) * v.dot(hn)
                ao = max(0.0, 1.0 - oc / len(hem) * 2.6); m = MAT[quien[h[2]]]; cav = 0.5 + 0.5 * hn.z
                D[y, x] = (m[0] * (0.42 + 0.58 * ao) * (0.90 + 0.14 * cav), m[1], m[2] * (0.4 + 0.6 * ao), 0.0 if quien[h[2]] in (ROJO, BLANCO) else 1.0); bt = n.cross(tg) * sg; k = Vector((hn.dot(tg), hn.dot(bt), max(hn.dot(n), 0.15))).normalized(); N[y, x] = (k.x * 0.5 + 0.5, k.y * 0.5 + 0.5, k.z * 0.5 + 0.5); lleno[y, x] = True
    # tono: que el promedio de la tela quede en 0,5 (neutro)
    k = lleno & (D[:, :, 1] > 0.9) & (D[:, :, 3] > 0.5); D[:, :, 0] *= 0.50 / max(D[:, :, 0][k].mean(), 1e-3); D = np.clip(D, 0, 1)
    for _ in range(8):                                                  # margen para los mipmaps
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            m = ~lleno & np.roll(lleno, (dy, dx), (0, 1)); 
            for I in (D, N): I[m] = np.roll(I, (dy, dx), (0, 1))[m]
            lleno |= m
    for n, I in (("d", D[:, :, :3]), ("n", N)) + ((("m", np.repeat(D[:, :, 3:], 3, 2)),) if D[:, :, 3].min() < 0.5 else ()):       # m = dónde va la cruz del botiquín
        im = bpy.data.images.new(n, lado, lado); px = np.ones((lado, lado, 4), "f"); px[:, :, :I.shape[2]] = I; im.colorspace_settings.name = "Non-Color"; im.pixels.foreach_set(px.ravel()); im.filepath_raw = os.path.join(SAL, "%s_%s.png" % (QUE, n)); im.file_format = "PNG"; im.save()
    for q in list(bpy.data.objects):
        if q is not o: bpy.data.objects.remove(q)
    o.name = QUE; me.name = QUE; bpy.context.view_layer.objects.active = o; o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(SAL, QUE + ".glb"), export_format="GLB", use_selection=True, export_tangents=True, export_materials="NONE", export_animations=False)
    ordenar_uv(os.path.join(SAL, QUE + ".glb"), uv)
    lo = P.min(0); hi = P.max(0); print("LISTO %s: fina %d triángulos → liviana %d · caja %s %s" % (QUE, len(F), len(T), lo.round(3), hi.round(3)))

n = int(QUE[-1])
if QUE.startswith("pack"): mochila(n); LADO = 512; CARAS = {1: 1300, 2: 1700, 3: 2100, 4: 2300}[n]
elif QUE.startswith("belt"): cinturon(n); LADO = 512; CARAS = {1: 1100, 2: 1600, 3: 2100}[n]
elif QUE.startswith("funda"): funda(); LADO = 256; CARAS = 900
elif QUE.startswith("placa"): placa(n); LADO = 256; CARAS = {1: 260, 2: 420, 3: 380, 4: 460}[n]
elif QUE.startswith("vest"): chaleco(n); LADO = 512; CARAS = {1: 1300, 2: 1700, 3: 2200, 4: 2500}[n]
else: casco(n); LADO = 512; CARAS = {1: 900, 2: 1300, 3: 1700, 4: 1700}[n]
if "malla" in sys.argv:                                                 # sólo mirar la malla fina (Workbench, sin render)
    ESC.render.engine = "BLENDER_WORKBENCH"; ESC.display.shading.light = "STUDIO"; ESC.display.shading.show_cavity = True; ESC.display.shading.color_type = "OBJECT"; ESC.render.resolution_x = 1500; ESC.render.resolution_y = 560
    COL = {TELA: (0.42, 0.44, 0.34, 1), CINTA: (0.33, 0.35, 0.27, 1), PLAST: (0.05, 0.05, 0.06, 1), METAL: (0.5, 0.5, 0.5, 1), GOMA: (0.09, 0.09, 0.1, 1), COLCHON: (0.25, 0.3, 0.25, 1), VIDRIO: (0.1, 0.25, 0.4, 1), ROJO: (0.7, 0.03, 0.03, 1), BLANCO: (0.9, 0.9, 0.9, 1)}
    base = list(ALTAS); centro = Vector({"pa": (0, 0.08, 0), "he": (0, OY, 0.10), "be": (0, 0, 0), "fu": (-0.05, 0, -0.09), "pl": ((0, -0.15, -0.05), (0.09, 0, 0), (0, 0, 0.04), (0, 0, 0))[n - 1] if QUE[0] == "p" and QUE[1] == "l" else (0, 0, 0), "ve": (0, 0, 0)}[QUE[:2]]); T_ = {"pa": 0.85, "he": 0.42, "be": 0.56, "fu": 0.42, "pl": 0.30 if n < 4 else 0.52, "ve": 0.62}[QUE[:2]]
    for k, g in enumerate((160, 215, 270, 20) if QUE[:2] == "pa" else (-35, 60, 150, 0)):
        for o in base:
            c = o.copy(); c.data = o.data.copy(); c.data.transform(Matrix.Translation(Vector((k * T_ - 1.5 * T_, 0, 0))) @ Matrix.Rotation(math.radians(g), 4, "Z") @ Matrix.Translation(-centro)); c.color = COL[o["mat"]]; ESC.collection.objects.link(c)
            for p in c.data.polygons: p.use_smooth = True
    for o in base: o.hide_render = True
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); ESC.collection.objects.link(cam); cam.data.type = "ORTHO"; cam.data.ortho_scale = T_ * 4.05; cam.location = (0, -4, 1.3); cam.rotation_euler = (Vector((0, 0, 0)) - cam.location).to_track_quat("-Z", "Y").to_euler(); ESC.camera = cam; ESC.render.filepath = os.path.join(SAL, QUE + "_malla.png"); bpy.ops.render.render(write_still=True); print("VISTA", QUE, sum(len(o.data.polygons) for o in base))
else: hornear(CARAS, LADO)
