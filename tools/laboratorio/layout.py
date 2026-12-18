"""Genera data/maps/laboratorio.json: «LAB-02 · COMPLEJO TÁCTICO», el laboratorio de dos torres del dueño (referencia:
LAB02_Complejo_Tactico_3_Rutas_CORREGIDO.html, 18/12/2026). Sólo el INTERIOR (el mapa es interno): dos torres de
laboratorio de tres niveles, unidas por TRES rutas independientes:
  RUTA 1 · PUENTE ELEVADO   (planta 1, y = 4,6 m, vidriado, al norte)
  RUTA 2 · PLANTA MEDIA     (planta baja, y = 0: galería con el núcleo de descontaminación en el medio)
  RUTA 3 · TÚNEL DE SERVICIO (subsuelo, y = −4,6 m, minero, al sur)
Se juega en 1.ª y 3.ª persona: todo a escala real del operador (cápsula 0,28 × 1,74 m, puertas ≥ 1,2 × 2,2 m).
UNA descripción para todo (como C90 / Hacienda): Godot levanta colisiones, pisos, rampas (escaleras), bases y NPC;
Blender (cuando el dueño apruebe la vista previa) levanta la geometría y las luces para hornear por caras.
Ejes: x al este, z al sur, y arriba (m). Torre A al oeste (x 0–24), galería (x 24–50), Torre B al este (x 50–74, espejo de A).
Piezas: {"s": box|cyl|sph|cartel, "c": [x, z], "y0", "t": [ancho_x, alto, fondo_z], "rot", "m", "solid", "nivel", "tag"}.
Uso: python3 tools/laboratorio/layout.py"""
import json, math, os, random

random.seed(202)
ANCHO_T, FONDO_T = 24.0, 30.0           # cada torre
GAP = 26.0                              # entre torres (galería, puente y túnel)
XB = ANCHO_T + GAP                      # x donde empieza la Torre B
ANCHO = XB + ANCHO_T                    # 74 m
NIV = {"S": -4.6, "PB": 0.0, "P1": 4.6}  # piso terminado de cada nivel
ALTO_N = 4.6                            # de piso a piso
LOSA = 0.30
H_PARED = ALTO_N - LOSA                 # 4,3 m de pared por nivel
TE, TI = 0.30, 0.16                     # espesor de paredes exteriores / interiores

partes, pisos, rampas, luces, ambientes, accesos = [], [], [], [], [], []
PAREDES = []                            # caras de pared que dan a una habitación (para vestirlas con detalle)

def P(s, cx, cz, y0, w, h, d, m, solid=False, rot=0.0, nivel="", tag="", **kw):
    p = {"s": s, "c": [round(cx, 3), round(cz, 3)], "y0": round(y0, 3), "t": [round(w, 3), round(h, 3), round(d, 3)],
         "rot": round(rot, 2), "m": m, "solid": solid, "nivel": nivel, "tag": tag}
    p.update(kw)
    partes.append(p)
    return p

def L(s, cx, cz, y0, w, h, d, m, solid=False, rot=0.0, tag="", **kw):
    q = {"s": s, "c": [cx, cz], "y0": y0, "t": [w, h, d], "rot": rot, "m": m, "solid": solid, "tag": tag}
    q.update(kw)
    return q

_GRUPO = [0]
def place(items, x, z, y, rot=0.0, nivel="", cubierta=False):
    """Coloca piezas locales (pivote = centro, y relativo al piso) en el mundo girando `rot` grados (sentido de C90).
    Todas las piezas de una colocación comparten "g" (un mueble entero): así se puede sacar completo si tapa una puerta."""
    r = math.radians(rot); cs, sn = math.cos(r), math.sin(r)
    _GRUPO[0] += 1
    for it in items:
        q = dict(it)
        lx, lz = it["c"]
        q["c"] = [round(x + lx * cs - lz * sn, 3), round(z + lx * sn + lz * cs, 3)]
        q["rot"] = round(it.get("rot", 0.0) + rot, 2)
        q["y0"] = round(y + it["y0"], 3)
        q["nivel"] = nivel
        q["g"] = _GRUPO[0]
        if cubierta and q.get("solid"):
            q["a_proposito"] = True
        partes.append(q)

def cartel(texto, x, z, y, rot, w=1.6, h=0.42, m="cartel", nivel="", sub=""):
    """Cartel en una pared (rot 0 = mira al sur, 180 al norte, −90 al este, 90 al oeste)."""
    P("cartel", x, z, y, w, h, 0.03, m, False, rot, nivel, "cartel", texto=texto, sub=sub)

def luz(tipo, x, z, y, e, color, on=True, nivel="", rango=0.0):
    luces.append({"tipo": tipo, "c": [round(x, 2), round(z, 2)], "y": round(y, 2), "e": e, "color": color, "on": on, "nivel": nivel,
                  "rango": rango})

# =========================================================================================== CATÁLOGO DE LABORATORIO
BOTELLAS = ["vidrio_ambar", "vidrio_azul", "vidrio_verde", "vidrio_claro", "reactivo_rojo"]
def banco_lab(w=3.0, d=0.9, pileta=False):
    """Mesada de laboratorio: bajo mesada de acero, tapa de resina negra, repisa alta con frascos. Cobertura (0,95 m)."""
    s = [L("box", 0, 0, 0, w, 0.88, d, "acero_lab", True, b=0.01), L("box", 0, 0, 0.88, w + 0.04, 0.04, d + 0.04, "resina_negra", True),
         L("box", 0, 0, 0.92, w, 0.5, 0.08, "acero_lab", False), L("box", 0, 0, 1.42, w, 0.03, 0.34, "acero_lab", False)]
    for k in range(int(w / 0.22)):
        x = -w / 2 + 0.15 + k * 0.22
        h = random.choice([0.12, 0.18, 0.24])
        s.append(L("cyl", x, 0.08, 1.45, 0.08, h, 0.08, random.choice(BOTELLAS), False))
    for sx in (-1, 1):
        s.append(L("box", sx * w * 0.25, -d * 0.18, 0.92, 0.36, 0.18, 0.28, random.choice(["equipo_blanco", "equipo_gris"]), False, b=0.01))
    if pileta:
        s.append(L("box", w * 0.35, -0.1, 0.9, 0.5, 0.03, 0.4, "acero_brillo", False))
    return s

def microscopio(): return [L("box", 0, 0, 0, 0.22, 0.05, 0.3, "equipo_blanco", False), L("box", 0, 0.06, 0.05, 0.06, 0.35, 0.06, "equipo_blanco", False),
                           L("cyl", 0, -0.04, 0.3, 0.05, 0.14, 0.05, "metal_negro", False)]
def monitor(): return [L("box", 0, 0, 0, 0.18, 0.04, 0.14, "metal_negro", False), L("box", 0, 0, 0.04, 0.56, 0.36, 0.04, "pantalla_on", False)]
def matraces(n=5): return [L("cyl", (k - n / 2) * 0.12, random.uniform(-0.08, 0.08), 0, 0.09, random.choice([0.14, 0.2]), 0.09, random.choice(BOTELLAS), False) for k in range(n)]

def campana(w=1.8):
    """Campana de extracción: mueble bajo + guillotina de vidrio + cuerpo hasta 2,4 m con el ducto al techo."""
    return [L("box", 0, 0, 0, w, 0.9, 0.85, "acero_lab", True), L("box", 0, 0.05, 0.9, w, 1.5, 0.75, "acero_lab", True),
            L("box", 0, -0.38, 1.0, w - 0.2, 0.9, 0.02, "vidrio_lab", False), L("box", 0, 0.05, 2.4, 0.4, 1.9, 0.4, "acero_lab", False),
            L("box", 0, -0.39, 2.05, w - 0.3, 0.06, 0.02, "led_blanco", False)]

def cabina_bio():
    return [L("box", 0, 0, 0, 1.6, 0.8, 0.8, "equipo_blanco", True), L("box", 0, 0, 0.8, 1.6, 1.4, 0.8, "equipo_blanco", True),
            L("box", 0, -0.41, 0.95, 1.4, 0.7, 0.02, "vidrio_lab", False), L("box", 0, -0.35, 1.62, 1.3, 0.04, 0.04, "luz_uv", False),
            L("box", 0, -0.41, 1.9, 1.2, 0.18, 0.02, "panel_azul", False)]

def freezer(): return [L("box", 0, 0, 0, 0.85, 1.98, 0.9, "equipo_blanco", True, b=0.02), L("box", 0.2, -0.46, 1.6, 0.2, 0.1, 0.02, "pantalla_on", False),
                       L("box", -0.33, -0.47, 0.4, 0.03, 1.2, 0.04, "acero_brillo", False)]

def tanque_crio(): return [L("cyl", 0, 0, 0, 0.7, 1.05, 0.7, "acero_brillo", True), L("cyl", 0, 0, 1.05, 0.42, 0.14, 0.42, "acero_lab", False),
                           L("cyl", 0, 0, 1.19, 0.2, 0.05, 0.2, "azul_seguridad", False)]

def tubo_cultivo(liquido="liquido_verde"):
    """Tanque vertical de cultivo con líquido que brilla (el espécimen es una silueta oscura). Cobertura dura."""
    return [L("cyl", 0, 0, 0, 1.3, 0.35, 1.3, "metal_negro", True), L("cyl", 0, 0, 0.35, 1.05, 2.05, 1.05, liquido, True),
            L("cyl", 0, 0, 2.4, 1.3, 0.3, 1.3, "metal_negro", False), L("sph", 0, 0, 0.9, 0.35, 1.05, 0.3, "especimen", False),
            L("cyl", 0, 0, 2.7, 0.18, 1.3, 0.18, "acero_lab", False)]

def centrifuga(): return [L("cyl", 0, 0, 0, 0.5, 0.34, 0.5, "equipo_blanco", False), L("box", 0, -0.24, 0.2, 0.2, 0.08, 0.02, "pantalla_on", False)]
def rack_servidor():
    s = [L("box", 0, 0, 0, 0.62, 2.1, 1.05, "rack", True, b=0.01)]
    for k in range(9):
        s.append(L("box", 0, -0.53, 0.25 + k * 0.2, 0.5, 0.02, 0.01, random.choice(["led_verde", "led_azul", "led_verde", "metal_negro"]), False))
    return s
def consola(w=2.4):
    s = [L("box", 0, 0, 0, w, 0.76, 0.85, "metal_pintado", True, b=0.01), L("box", 0, 0, 0.76, w + 0.05, 0.03, 0.9, "resina_negra", True)]
    for k in range(int(w / 0.75)):
        s += [dict(it, c=[it["c"][0] - w / 2 + 0.4 + k * 0.75, it["c"][1] + 0.18], y0=it["y0"] + 0.79) for it in monitor()]
    s.append(L("box", 0, -0.18, 0.79, 0.5, 0.02, 0.18, "metal_negro", False))
    return s
def silla_ofi():
    return [L("cyl", 0, 0, 0, 0.6, 0.06, 0.6, "metal_negro", False), L("cyl", 0, 0, 0.06, 0.06, 0.38, 0.06, "metal_negro", False),
            L("box", 0, 0, 0.44, 0.5, 0.08, 0.48, "tela_oscura", False, b=0.03), L("box", 0, 0.22, 0.52, 0.48, 0.55, 0.06, "tela_oscura", False, b=0.03)]
def escritorio(w=1.6): return [L("box", 0, 0, 0.72, w, 0.04, 0.75, "laminado_gris", True), L("box", -w / 2 + 0.25, 0, 0, 0.45, 0.72, 0.7, "metal_pintado", True),
                               L("box", w / 2 - 0.03, 0, 0, 0.05, 0.72, 0.7, "metal_pintado", False)] + \
                              [dict(it, y0=it["y0"] + 0.76, c=[it["c"][0] + 0.2, it["c"][1] + 0.15]) for it in monitor()]
def locker(n=4): return [L("box", (k - (n - 1) / 2) * 0.46, 0, 0, 0.44, 1.95, 0.5, "locker", True, b=0.005) for k in range(n)]
def estanteria(w=2.0, d=0.5):
    s = [L("box", 0, 0, 0, w, 2.0, d, "metal_pintado", True, b=0.005)]
    for f in range(4):
        for k in range(int(w / 0.42)):
            s.append(L("box", -w / 2 + 0.25 + k * 0.42, 0, 0.1 + f * 0.48, 0.32, 0.26, d - 0.1, random.choice(["caja_carton", "caja_blanca", "biocaja"]), False))
    return s
def biocontenedor(): return [L("box", 0, 0, 0, 0.6, 0.9, 0.6, "amarillo_bio", True, b=0.04), L("box", 0, 0, 0.9, 0.64, 0.06, 0.64, "amarillo_bio", False, b=0.02)]
def barril_bio(): return [L("cyl", 0, 0, 0, 0.6, 0.9, 0.6, "amarillo_bio", True), L("cyl", 0, 0, 0.9, 0.62, 0.03, 0.62, "metal_negro", False)]
def caja_militar(w=1.2, h=0.8, d=0.8): return [L("box", 0, 0, 0, w, h, d, "caja_verde", True, b=0.02), L("box", 0, 0, h, w * 0.98, 0.04, d * 0.98, "metal_negro", False)]
def palet_cajas(): return [L("box", 0, 0, 0, 1.2, 0.14, 1.0, "madera_palet", True)] + [L("box", (k % 2 - 0.5) * 0.58, (k // 2 % 2 - 0.5) * 0.48, 0.14 + (k // 4) * 0.42, 0.55, 0.42, 0.46, "caja_carton", True) for k in range(6)]
def generador(): return [L("box", 0, 0, 0, 3.2, 1.8, 1.6, "verde_maquina", True, b=0.03), L("box", 1.2, 0, 1.8, 0.4, 0.9, 0.4, "metal_negro", False),
                         L("box", -0.9, -0.81, 0.9, 0.8, 0.5, 0.02, "panel_amarillo", False)] + [L("box", -1.4 + k * 0.4, 0.81, 0.3, 0.3, 1.2, 0.02, "rejilla", False) for k in range(6)]
def tanque_grande(r=1.4, h=3.2, m="acero_lab"): return [L("cyl", 0, 0, 0, r * 2, h, r * 2, m, True), L("cyl", 0, 0, h, r * 1.6, 0.25, r * 1.6, m, False)]
def tablero(): return [L("box", 0, 0, 0, 1.6, 2.1, 0.45, "gris_electrico", True)] + [L("box", -0.55 + k * 0.55, -0.24, 1.5, 0.1, 0.06, 0.02, random.choice(["led_verde", "led_rojo"]), False) for k in range(3)]
def mostrador(w=3.2): return [L("box", 0, 0, 0, w, 1.05, 0.7, "laminado_gris", True, b=0.02), L("box", 0, 0, 1.05, w + 0.1, 0.05, 0.85, "resina_negra", True),
                              L("box", 0, 0.36, 0.0, w, 1.2, 0.05, "acento", False)] + [dict(it, y0=it["y0"] + 1.1, c=[it["c"][0] + dx, it["c"][1]]) for dx in (-0.8, 0.8) for it in monitor()]
def molinete(): return [L("box", 0, 0, 0, 0.3, 1.0, 1.2, "acero_brillo", True, b=0.02), L("box", 0, 0, 1.0, 0.32, 0.04, 1.2, "led_verde", False)]
def camilla(): return [L("box", 0, 0, 0.8, 0.75, 0.06, 2.0, "acero_brillo", True)] + [L("box", sx * 0.3, sz * 0.85, 0, 0.05, 0.8, 0.05, "acero_lab", False) for sx in (-1, 1) for sz in (-1, 1)] + \
                     [L("box", 0, 0, 0.86, 0.6, 0.12, 1.7, "sabana_verde", False, b=0.04)]
def ducha_deco():
    """Cámara de descontaminación vidriada (2,4 × 2,4 m) con pasillo libre en el medio: duchas, rejilla en el piso y luz."""
    s = [L("box", 0, 0, 0.0, 2.4, 0.03, 2.4, "rejilla", False)]
    for sx in (-1, 1):
        s += [L("box", sx * 1.18, 0, 0, 0.06, 2.6, 2.4, "vidrio_lab", True), L("box", sx * 1.18, 0, 2.6, 0.12, 0.2, 2.4, "acero_lab", False)]
        s += [L("cyl", sx * 1.05, k * 0.6, 2.2, 0.1, 0.12, 0.1, "acero_brillo", False) for k in (-1, 0, 1)]
    s.append(L("box", 0, 0, 2.78, 2.4, 0.06, 2.4, "acero_lab", False))
    s.append(L("box", 0, 0, 2.7, 1.8, 0.04, 0.2, "panel_luz", False))
    return s
def barrera_jersey(w=2.0): return [L("box", 0, 0, 0, w, 0.95, 0.6, "hormigon_claro", True, b=0.08), L("box", 0, 0, 0.6, w, 0.12, 0.62, "franja_peligro", False)]
def vagoneta(): return [L("box", 0, 0, 0.25, 1.0, 0.8, 1.5, "oxido", True, b=0.03), L("box", 0, 0, 1.0, 0.86, 0.1, 1.36, "mineral", False, b=0.04)] + \
                       [L("cyl", sx * 0.46, sz * 0.5, 0, 0.34, 0.12, 0.34, "metal_negro", False) for sx in (-1, 1) for sz in (-1, 1)]
def caja_madera(s=0.9): return [L("box", 0, 0, 0, s, s, s, "madera_mina", True, b=0.02)]
def extintor(): return [L("cyl", 0, 0, 0.1, 0.16, 0.55, 0.16, "rojo_extintor", False), L("box", 0, 0.05, 0.0, 0.25, 0.75, 0.04, "cartel_rojo", False)]
def planta_lab(): return [L("cyl", 0, 0, 0, 0.45, 0.4, 0.45, "maceta_blanca", True), L("sph", 0, 0, 0.35, 0.6, 0.7, 0.6, "hoja", False)]
def mesa_reunion(w=3.6, d=1.3):
    s = [L("box", 0, 0, 0.72, w, 0.05, d, "laminado_gris", True), L("box", 0, 0, 0, 0.5, 0.72, d * 0.6, "metal_negro", True)]
    for k in range(4):
        for sz in (-1, 1):
            s += [dict(it, c=[it["c"][0] - w / 2 + 0.45 + k * (w - 0.9) / 3, it["c"][1] + sz * (d / 2 + 0.35)], rot=(0 if sz > 0 else 180)) for it in silla_ofi()]
    return s
def pizarra(w=2.4): return [L("box", 0, 0, 0.9, w, 1.2, 0.04, "pizarra", False), L("box", 0, 0.01, 0.9, w * 0.7, 0.8, 0.01, "esquema", False)]
def pantalla_pared(w=3.0): return [L("box", 0, 0, 1.4, w, 1.6, 0.06, "pantalla_on", False), L("box", 0, 0, 1.35, w + 0.1, 1.7, 0.04, "metal_negro", False)]

# =========================================================================================== DETALLE DE TECHO Y PAREDES
def luminarias(x0, z0, x1, z1, y, nivel, frac_on=0.35, tipo="panel", paso=3.0):
    frac_on *= 0.7
    """Paneles de techo en rejilla; sólo algunos ENCENDIDOS (pedido: un poco oscuro, algunas luces). Los apagados se ven grises."""
    nx = max(1, int((x1 - x0) / paso)); nz = max(1, int((z1 - z0) / paso))
    for i in range(nx):
        for j in range(nz):
            x = x0 + (i + 0.5) * (x1 - x0) / nx; z = z0 + (j + 0.5) * (z1 - z0) / nz
            on = random.random() < frac_on
            P("box", x, z, y + H_PARED - 0.06, 1.2, 0.05, 0.3, "panel_luz" if on else "panel_apagado", False, 0, nivel, "luminaria")
            if on:
                luz(tipo, x, z, y + H_PARED - 0.2, 170.0, [0.86, 0.93, 1.0], True, nivel, 8.0)

def caños_techo(x0, z0, x1, z1, y, nivel, eje="x"):
    """Bandeja de cables + dos caños corridos bajo el techo (dan profundidad sin estorbar)."""
    yy = y + H_PARED - 0.45
    if eje == "x":
        zc = z0 + 0.6
        P("box", (x0 + x1) / 2, zc, yy, x1 - x0, 0.08, 0.45, "bandeja", False, 0, nivel, "techo")
        for k, m in enumerate(["caño_azul", "caño_gris"]):
            P("box", (x0 + x1) / 2, zc + 0.45 + k * 0.22, yy - 0.05, x1 - x0, 0.16, 0.16, m, False, 0, nivel, "techo")
    else:
        xc = x0 + 0.6
        P("box", xc, (z0 + z1) / 2, yy, 0.45, 0.08, z1 - z0, "bandeja", False, 0, nivel, "techo")
        for k, m in enumerate(["caño_azul", "caño_gris"]):
            P("box", xc + 0.45 + k * 0.22, (z0 + z1) / 2, yy - 0.05, 0.16, 0.16, z1 - z0, m, False, 0, nivel, "techo")

def franja(x0, z0, x1, z1, y, nivel):
    """Franja de peligro pintada en el piso (amarilla y negra)."""
    P("box", (x0 + x1) / 2, (z0 + z1) / 2, y + 0.002, abs(x1 - x0), 0.005, abs(z1 - z0), "franja_peligro", False, 0, nivel, "piso_pintado")

# =========================================================================================== PAREDES DE UNA TORRE (coordenadas de la Torre A)
class Planta:
    """Un nivel de una torre: habitaciones en rectángulos (rejilla de 0,5 m); las paredes salen de los bordes entre habitaciones
    distintas o con el exterior; se abren puertas, pasos y aberturas de las rutas; algunas paredes van vidriadas."""
    PASO = 0.5
    def __init__(self, nivel, rooms):
        self.nivel = nivel; self.y = NIV[nivel]; self.rooms = rooms
        self.nx, self.nz = int(ANCHO_T / self.PASO), int(FONDO_T / self.PASO)
        self.g = [[-1] * self.nx for _ in range(self.nz)]
        for k, r in enumerate(rooms):
            _, x0, z0, x1, z1 = r[:5]
            for j in range(int(z0 / self.PASO), int(z1 / self.PASO)):
                for i in range(int(x0 / self.PASO), int(x1 / self.PASO)):
                    self.g[j][i] = k
        self.huecos = []        # (orient, línea, a, b, tipo, alto)
        self.vidrio = set()     # pares de habitaciones con pared vidriada

    def sala(self, x, z):
        i, j = int(x / self.PASO), int(z / self.PASO)
        if 0 <= i < self.nx and 0 <= j < self.nz and self.g[j][i] >= 0:
            return self.rooms[self.g[j][i]][0]
        return None

    def hueco(self, ori, linea, centro, ancho, tipo="puerta", alto=2.4):
        self.huecos.append((ori, linea, centro - ancho / 2, centro + ancho / 2, tipo, alto))

    def segmentos(self):
        """Paredes como segmentos (ori, línea, a, b, par_de_habitaciones, exterior)."""
        S = []
        for i in range(self.nx + 1):              # líneas verticales x = i·PASO
            run = None
            for j in range(self.nz + 1):
                a = self.g[j][i - 1] if (j < self.nz and i > 0) else -2
                b = self.g[j][i] if (j < self.nz and i < self.nx) else -2
                key = (min(a, b), max(a, b)) if (a != b and j < self.nz) else None
                if run and (key != run[0]):
                    S.append(("v", i * self.PASO, run[1] * self.PASO, j * self.PASO, run[0])); run = None
                if key and not run: run = [key, j]
        for j in range(self.nz + 1):              # líneas horizontales z = j·PASO
            run = None
            for i in range(self.nx + 1):
                a = self.g[j - 1][i] if (i < self.nx and j > 0) else -2
                b = self.g[j][i] if (i < self.nx and j < self.nz) else -2
                key = (min(a, b), max(a, b)) if (a != b and i < self.nx) else None
                if run and (key != run[0]):
                    S.append(("h", j * self.PASO, run[1] * self.PASO, i * self.PASO, run[0])); run = None
                if key and not run: run = [key, i]
        return S

def construir_planta(pl, espejo):
    """Levanta paredes, huecos, pisos y techo de una planta en el mundo. espejo = Torre B."""
    y = pl.y; niv = pl.nivel
    X = (lambda x: XB + ANCHO_T - x) if espejo else (lambda x: x)
    T = "B" if espejo else "A"
    for (ori, lin, a, b, par) in pl.segmentos():
        ext = par[0] < 0
        t = TE if ext else TI
        vid = (not ext) and (par in pl.vidrio)
        cortes = sorted([(h[2], h[3], h[4], h[5]) for h in pl.huecos if h[0] == ori and abs(h[1] - lin) < 0.01 and h[3] > a and h[2] < b])
        tramos, cur = [], a
        for (ha, hb, tipo, alto) in cortes:
            if ha > cur: tramos.append((cur, ha, None))
            tramos.append((max(ha, a), min(hb, b), (tipo, alto)))
            cur = max(cur, hb)
        if cur < b: tramos.append((cur, b, None))
        for (ta, tb, hu) in tramos:
            L_ = tb - ta
            if L_ < 0.02: continue
            mid = (ta + tb) / 2
            def caja(y0, h, m, solid=True, tag="pared", th=t):
                if ori == "v": P("box", X(lin), mid, y0, th, h, L_, m, solid, 0, niv, tag)
                else: P("box", X(mid), lin, y0, L_, h, th, m, solid, 0, niv, tag)
            if hu is None:
                for sgn in (-1, 1):                         # cada cara que da a una habitación se viste después (vestir_paredes)
                    lx, lz = (lin + sgn * 0.25, mid) if ori == "v" else (mid, lin + sgn * 0.25)
                    sala = pl.sala(lx, lz)
                    if sala is None: continue
                    huecos_l = [(h[2], h[3]) for h in pl.huecos if h[0] == ori and abs(h[1] - lin) < 0.01]
                    if ori == "v":
                        nrm = 1.0 if X(lin + sgn) > X(lin) else -1.0
                        PAREDES.append({"ori": "v", "lin": X(lin), "a": ta, "b": tb, "n": nrm, "t": t, "sala": sala.replace("{T}", T), "nivel": niv, "y": y,
                                        "vidrio": vid, "ext": ext, "huecos": huecos_l, "T": T})
                    else:
                        xa_, xb_ = sorted((X(ta), X(tb)))
                        hl = [tuple(sorted((X(h0), X(h1)))) for (h0, h1) in huecos_l]
                        PAREDES.append({"ori": "h", "lin": lin, "a": xa_, "b": xb_, "n": float(sgn), "t": t, "sala": sala.replace("{T}", T), "nivel": niv, "y": y,
                                        "vidrio": vid, "ext": ext, "huecos": hl, "T": T})
                if vid:                                   # pared vidriada de laboratorio: zócalo, vidrio y alto de pared
                    caja(y, 1.0, "pared_lab"); caja(y + 1.0, 1.7, "vidrio_lab", True, "vidrio", 0.04); caja(y + 2.7, H_PARED - 2.7, "pared_lab")
                    for k in range(1, int(L_ / 1.5)):
                        q = ta + k * L_ / int(L_ / 1.5)
                        if ori == "v": P("box", X(lin), q, y + 1.0, 0.08, 1.7, 0.06, "acero_lab", False, 0, niv, "parante")
                        else: P("box", X(q), lin, y + 1.0, 0.06, 1.7, 0.08, "acero_lab", False, 0, niv, "parante")
                elif niv == "S":
                    caja(y, H_PARED, "hormigon" if ext else "pared_lab")
                elif ext and L_ > 2.5 and lin not in (0.0,) and not (ori == "v" and abs(lin - ANCHO_T) < 0.01):
                    # fachada norte / sur con ventanas corridas (afuera: el patio de noche)
                    caja(y, 1.1, "pared_ext"); caja(y + 1.1, 1.5, "vidrio_ext", True, "vidrio", 0.06); caja(y + 2.6, H_PARED - 2.6, "pared_ext")
                elif ext and ori == "v" and abs(lin) < 0.01 and L_ > 2.5:
                    caja(y, 1.1, "pared_ext"); caja(y + 1.1, 1.5, "vidrio_ext", True, "vidrio", 0.06); caja(y + 2.6, H_PARED - 2.6, "pared_ext")
                elif not ext:                                 # pared interior: friso oscuro hasta 1,2 m, línea del color de la torre y pared clara
                    caja(y, 1.2, "pared_baja"); caja(y + 1.2, H_PARED - 1.2, "pared_lab")
                    for sgn in (-1, 1):
                        off = sgn * (t / 2 + 0.006)
                        if ori == "v": P("box", X(lin + off), mid, y + 1.18, 0.01, 0.06, L_, "linea_" + T, False, 0, niv, "linea")
                        else: P("box", X(mid), lin + off, y + 1.18, L_, 0.06, 0.01, "linea_" + T, False, 0, niv, "linea")
                else:
                    caja(y, H_PARED, ("hormigon" if niv == "S" else "pared_ext") if ext else "pared_lab")
                    if not ext:                             # zócalo de acero y franja de color del equipo a 1,2 m
                        for sgn in (-1, 1):
                            off = sgn * (t / 2 + 0.006)
                            if ori == "v": P("box", X(lin + off), mid, y, 0.01, 0.15, L_, "zocalo", False, 0, niv, "zocalo")
                            else: P("box", X(mid), lin + off, y, L_, 0.15, 0.01, "zocalo", False, 0, niv, "zocalo")
            else:
                tipo, alto = hu
                caja(y + alto, H_PARED - alto, "pared_ext" if ext else "pared_lab", True, "dintel")
                # marco de la puerta (acero) y franja de peligro en el umbral de las esclusas
                for e in (ta, tb):
                    if ori == "v": P("box", X(lin), e, y, t + 0.06, alto, 0.08, "marco_acero", False, 0, niv, "marco")
                    else: P("box", X(e), lin, y, 0.08, alto, t + 0.06, "marco_acero", False, 0, niv, "marco")
                if tipo in ("esclusa", "ruta"):
                    if ori == "v": P("box", X(lin), mid, y + 0.002, 1.2, 0.005, L_, "franja_peligro", False, 0, niv, "piso_pintado")
                    else: P("box", X(mid), lin, y + 0.002, L_, 0.005, 1.2, "franja_peligro", False, 0, niv, "piso_pintado")
                    if ori == "v": P("box", X(lin), mid, y + alto, t + 0.1, 0.12, L_, "franja_peligro", False, 0, niv, "marco")
                    else: P("box", X(mid), lin, y + alto, L_, 0.12, t + 0.1, "franja_peligro", False, 0, niv, "marco")
                if tipo == "esclusa":                     # puerta blindada corrediza ABIERTA (metida en la pared)
                    if ori == "v": P("box", X(lin + 0.2), tb + L_ / 2 - 0.1, y, 0.08, alto - 0.05, L_, "puerta_blindada", False, 0, niv, "hoja")
                    else: P("box", X(tb + L_ / 2 - 0.1), lin + 0.2, y, L_, alto - 0.05, 0.08, "puerta_blindada", False, 0, niv, "hoja")
                accesos.append({"c": [round(X(mid) if ori == "h" else X(lin), 2), round(lin if ori == "h" else mid, 2)], "ori": ori, "w": round(L_, 2),
                                "alto": alto, "tipo": tipo, "nivel": niv})
    for k, r in enumerate(pl.rooms):
        nombre, x0, z0, x1, z1, mpiso = r[:6]
        xa, xb = sorted((X(x0), X(x1)))
        if r[0].startswith("Escalera") and niv != "S":    # el piso del núcleo lo dan los descansos (hay hueco); el ambiente sí existe (horneado)
            ambientes.append({"n": nombre.replace("{T}", T), "nivel": niv, "y": y, "rect": [xa, z0, xb, z1], "torre": T})
            continue
        pisos.append({"x": xa, "z": z0, "w": xb - xa, "d": z1 - z0, "y": y, "m": mpiso, "nivel": niv, "n": nombre.replace("{T}", T)})
        P("box", (xa + xb) / 2, (z0 + z1) / 2, y - LOSA, xb - xa, LOSA, z1 - z0, "losa", False, 0, niv, "losa")
        ambientes.append({"n": nombre.replace("{T}", T), "nivel": niv, "y": y, "rect": [xa, z0, xb, z1], "torre": T})
    # techo de la planta (losa del nivel de arriba o azotea): cielorraso en la cara de abajo
    if niv == "P1":
        P("box", X(ANCHO_T / 2), FONDO_T / 2, y + H_PARED, ANCHO_T, LOSA, FONDO_T, "losa", False, 0, niv, "techo_losa")
    for k, r in enumerate(pl.rooms):
        nombre, x0, z0, x1, z1 = r[:5]
        if nombre.startswith("Escalera"): continue
        xa, xb = sorted((X(x0), X(x1)))
        P("box", (xa + xb) / 2, (z0 + z1) / 2, y + H_PARED - 0.02, xb - xa, 0.02, z1 - z0, "cielorraso", False, 0, niv, "cielorraso")

# =========================================================================================== TORRE A (la B es espejo)
# Rejilla de 0,5 m; x 0 → 24 (este = cara que da a la galería), z 0 → 30. Núcleo de escalera x 0–6, z 10–18 en los tres niveles.
ROOMS = {
    "PB": [("Vestíbulo de seguridad {T}", 0, 18, 10, 30, "terrazo_claro"),
           ("Escalera {T}", 0, 10, 6, 18, "hormigon_pulido"),
           ("Distribuidor {T}", 6, 10, 16, 18, "vinilico_gris"),
           ("Laboratorio de análisis {T}", 10, 18, 24, 30, "vinilico_verde"),
           ("Sala de servidores {T}", 0, 0, 9, 10, "piso_tecnico"),
           ("Seguridad {T}", 9, 0, 16, 10, "vinilico_gris"),
           ("Esclusa de la galería {T}", 16, 0, 24, 18, "hormigon_pulido")],
    "P1": [("Vestuario y descontaminación {T}", 0, 18, 10, 30, "ceramica_blanca"),
           ("Escalera {T}", 0, 10, 6, 18, "hormigon_pulido"),
           ("Distribuidor P1 {T}", 6, 10, 16, 18, "vinilico_gris"),
           ("Laboratorio de genética {T}", 10, 18, 24, 30, "vinilico_azul"),
           ("Sala de control {T}", 0, 0, 10, 10, "piso_tecnico"),
           ("Criogenia {T}", 10, 0, 16, 10, "vinilico_gris"),
           ("Antesala del puente {T}", 16, 0, 24, 10, "hormigon_pulido"),
           ("Sala de reuniones {T}", 16, 10, 24, 18, "alfombra_gris")],
    "S":  [("Depósito de residuos {T}", 0, 18, 10, 30, "hormigon"),
           ("Escalera {T}", 0, 10, 6, 18, "hormigon_pulido"),
           ("Pasillo técnico {T}", 6, 10, 16, 18, "hormigon"),
           ("Andén del túnel {T}", 10, 18, 24, 30, "hormigon"),
           ("Tablero eléctrico {T}", 0, 0, 9, 10, "hormigon"),
           ("Sala de máquinas {T}", 9, 0, 24, 10, "hormigon"),
           ("Bombas y tanques {T}", 16, 10, 24, 18, "hormigon")],
}

def plantas():
    pb = Planta("PB", ROOMS["PB"])
    pb.hueco("v", 6, 16.8, 1.6, "puerta")            # escalera → distribuidor
    pb.hueco("h", 18, 3.0, 2.0, "puerta2")           # vestíbulo ↔ escalera (base del equipo)
    pb.hueco("h", 18, 8.0, 1.6, "puerta")            # vestíbulo ↔ distribuidor
    pb.hueco("v", 10, 24.0, 2.4, "puerta2")          # vestíbulo ↔ laboratorio de análisis
    pb.hueco("h", 18, 13.0, 1.6, "puerta")           # distribuidor ↔ laboratorio
    pb.hueco("h", 18, 20.5, 1.6, "puerta")           # laboratorio ↔ esclusa
    pb.hueco("h", 10, 7.6, 1.4, "puerta")            # servidores ↔ distribuidor
    pb.hueco("v", 9, 5.0, 1.4, "puerta")             # servidores ↔ seguridad
    pb.hueco("h", 10, 12.5, 1.4, "puerta")           # seguridad ↔ distribuidor
    pb.hueco("v", 16, 14.0, 2.4, "esclusa")          # distribuidor ↔ esclusa de la galería
    pb.hueco("v", 16, 5.0, 1.4, "puerta")            # seguridad ↔ esclusa
    pb.hueco("v", ANCHO_T, 15.0, 6.0, "ruta", 3.6)   # RUTA 2: galería de planta media
    pb.vidrio |= {(3, 4), (2, 3), (5, 6)}            # análisis vidriado hacia el vestíbulo y el distribuidor; seguridad ve la esclusa
    p1 = Planta("P1", ROOMS["P1"])
    p1.hueco("v", 6, 16.8, 1.6, "puerta")
    p1.hueco("h", 18, 3.0, 1.6, "puerta")            # escalera ↔ vestuario
    p1.hueco("h", 18, 8.0, 1.6, "puerta")            # vestuario ↔ distribuidor
    p1.hueco("v", 10, 24.0, 2.0, "esclusa")          # vestuario (descontaminación) ↔ genética
    p1.hueco("h", 18, 12.5, 1.6, "puerta")           # distribuidor ↔ genética
    p1.hueco("h", 18, 21.0, 1.6, "puerta")           # genética ↔ reuniones
    p1.hueco("h", 10, 8.0, 1.4, "puerta")            # control ↔ distribuidor
    p1.hueco("v", 10, 5.0, 1.4, "puerta")            # control ↔ criogenia
    p1.hueco("h", 10, 13.0, 1.6, "puerta")           # criogenia ↔ distribuidor
    p1.hueco("v", 16, 14.0, 1.6, "puerta")           # distribuidor ↔ reuniones
    p1.hueco("h", 10, 20.0, 2.4, "esclusa")          # reuniones ↔ antesala del puente
    p1.hueco("v", 16, 5.0, 1.4, "puerta")            # criogenia ↔ antesala
    p1.hueco("v", ANCHO_T, 5.5, 5.0, "ruta", 3.2)    # RUTA 1: puente elevado
    p1.vidrio |= {(3, 2), (4, 5), (2, 3), (5, 6)}
    s = Planta("S", ROOMS["S"])
    s.hueco("v", 6, 16.8, 1.6, "puerta")
    s.hueco("h", 18, 3.0, 1.6, "puerta")
    s.hueco("h", 18, 13.0, 2.4, "puerta2")           # pasillo técnico ↔ andén
    s.hueco("v", 10, 21.0, 1.6, "puerta")            # residuos ↔ andén
    s.hueco("h", 10, 4.0, 1.4, "puerta")             # tablero ↔ escalera
    s.hueco("v", 9, 5.0, 1.4, "puerta")              # tablero ↔ máquinas
    s.hueco("h", 18, 20.0, 2.4, "puerta2")           # bombas ↔ andén
    s.hueco("h", 10, 12.5, 1.6, "puerta")            # pasillo técnico ↔ máquinas
    s.hueco("h", 10, 20.0, 2.0, "puerta2")           # máquinas ↔ bombas
    s.hueco("v", ANCHO_T, 24.75, 5.5, "ruta", 3.4)   # RUTA 3: túnel de servicio
    s.hueco("v", 16, 14.0, 2.0, "puerta")            # pasillo técnico ↔ máquinas
    return [pb, p1, s]

# =========================================================================================== ESCALERA (núcleo x 0–6, z 10–18)
def escalera_nucleo(espejo):
    """Dos tramos por nivel (ida y vuelta): S → PB → P1. Escalones de 0,177 × 0,28 m, tramos de 1,7 m de ancho, descansos de 2 m.
    Para el juego cada tramo es una RAMPA (data «rampas»: el operador sube por una rampa invisible que sigue los escalones)."""
    X = (lambda x: XB + ANCHO_T - x) if espejo else (lambda x: x)
    T = "B" if espejo else "A"
    for (n0, n1) in (("S", "PB"), ("PB", "P1")):
        y0 = NIV[n0]; y1 = NIV[n1]; ym = (y0 + y1) / 2
        # tramo 1: x 0,3–2,4, de z 16 (abajo) a z 12 (arriba, descanso)
        for (xa, xb, za, zb, ya, yb) in ((0.3, 2.4, 16.0, 12.0, y0, ym), (2.8, 4.9, 12.0, 16.0, ym, y1)):
            n = 13
            for k in range(n):
                zz = za + (zb - za) * (k + 0.5) / n
                top = ya + (yb - ya) * (k + 1) / n
                P("box", X((xa + xb) / 2), zz, top - 0.2, xb - xa, 0.2, abs(zb - za) / n + 0.01, "escalon", False, 0, n0, "escalon")
                P("box", X((xa + xb) / 2), zz + (0.5 if zb < za else -0.5) * abs(zb - za) / n - (0.0), top - 0.012, xb - xa, 0.012, 0.03, "nariz_amarilla", False, 0, n0, "escalon")
            # zanca (losa inclinada por debajo, en tres cajas) y baranda
            for k in range(3):
                zz = za + (zb - za) * (k + 0.5) / 3
                yy = ya + (yb - ya) * (k + 0.5) / 3
                P("box", X((xa + xb) / 2), zz, yy - 0.55, xb - xa, 0.35, abs(zb - za) / 3, "hormigon_pulido", False, 0, n0, "zanca")
            xr = xb + 0.18 if xb < 2.6 else xa - 0.18
            for k in range(3):
                zz = za + (zb - za) * (k + 0.5) / 3
                yy = ya + (yb - ya) * (k + 0.5) / 3
                P("box", X(xr), zz, yy + 0.0, 0.06, 1.0, abs(zb - za) / 3, "baranda", True, 0, n0, "baranda")
            xa_, xb_ = sorted((X(xa), X(xb)))
            rampas.append({"rect": [xa_, min(za, zb), xb_, max(za, zb)], "eje": "z", "desde": [za, ya], "hasta": [zb, yb], "n": f"Escalera {T} {n0}→{n1}"})
        # descanso intermedio (z 10,2–12) y llegada
        P("box", X(2.6), 11.1, ym - 0.3, 4.8, 0.3, 1.8, "hormigon_pulido", True, 0, n0, "descanso")
        pisos.append({"x": min(X(0.2), X(5.0)), "z": 10.2, "w": 4.8, "d": 1.8, "y": ym, "m": "hormigon_pulido", "nivel": n0, "n": f"Descanso escalera {T}"})
    # llegada de cada nivel: piso del núcleo fuera del hueco (z 16–18 entero y la franja x 5–6 a lo largo)
    for n in ("PB", "P1"):
        y = NIV[n]
        for (x0, z0, x1, z1) in ((0, 16, 6, 18),):
            xa, xb = sorted((X(x0), X(x1)))
            pisos.append({"x": xa, "z": z0, "w": xb - xa, "d": z1 - z0, "y": y, "m": "hormigon_pulido", "nivel": n, "n": f"Escalera {T}"})
            P("box", (xa + xb) / 2, (z0 + z1) / 2, y - LOSA, xb - xa, LOSA, z1 - z0, "losa", True, 0, n, "losa")
        # baranda del hueco: en P1 el tramo de la izquierda cae al vacío (en PB es el tramo que sube)
        if n == "P1":
            P("box", X(1.35), 15.95, y, 2.3, 1.0, 0.06, "baranda", True, 0, n, "baranda")
    for n0 in ("S", "PB"):
        ym = (NIV[n0] + NIV[n0] + ALTO_N) / 2
        P("box", X(5.05), 11.1, ym, 0.06, 1.0, 1.8, "baranda", True, 0, n0, "baranda")
    # carteles de nivel en el núcleo
    for n in ("S", "PB", "P1"):
        y = NIV[n]
        cartel({"S": "SUBSUELO · TÚNEL ▼", "PB": "PLANTA BAJA · GALERÍA", "P1": "PLANTA 1 · PUENTE"}[n], X(3.0), 17.9, y + 2.4, 180, 2.2, 0.45, "cartel_nivel", n,
               f"TORRE {T}")
        luz("panel", X(3.0), 14.0, y + 3.6, 180.0, [0.9, 0.95, 1.0], True, n, 7.0)      # (dueño 18/12: la escalera de abajo estaba muy oscura)
        P("box", X(3.0), 14.0, y + H_PARED - 0.08, 1.2, 0.05, 0.3, "panel_luz", False, 0, n, "luminaria")
    for n0 in ("S", "PB"):                                   # aplique en cada descanso: se ve dónde se pisa al subir y al bajar
        ym = NIV[n0] + ALTO_N / 2
        luz("aplique", X(2.6), 10.45, ym + 2.0, 90.0, [1.0, 0.85, 0.6], True, n0, 5.0)
        P("box", X(2.6), 10.3, ym + 2.0, 0.5, 0.12, 0.08, "panel_luz", False, 0, n0, "luminaria")

# =========================================================================================== AMBIENTACIÓN DE CADA TORRE
def amueblar(espejo):
    T = "B" if espejo else "A"
    X = (lambda x: XB + ANCHO_T - x) if espejo else (lambda x: x)
    R = (lambda r: -r) if espejo else (lambda r: r)
    def pl(items, x, z, nivel, rot=0.0, cub=False): place(items, X(x), z, NIV[nivel], R(rot), nivel, cub)
    def cart(texto, x, z, nivel, y, rot, w=1.6, h=0.42, m="cartel", sub=""): cartel(texto.replace("{T}", T), X(x), z, NIV[nivel] + y, R(rot), w, h, m, nivel, sub.replace("{T}", T))
    def lz(tipo, x, z, nivel, y, e, col, on=True, rango=0.0): luz(tipo, X(x), z, NIV[nivel] + y, e, col, on, nivel, rango)
    acento = [0.2, 0.78, 0.9] if T == "A" else [0.95, 0.55, 0.25]
    # ---------------- PB · Vestíbulo de seguridad (BASE del equipo): mostrador, molinetes, lockers, banco, planta
    pl(mostrador(3.6), 5.0, 21.0, "PB", 0, True)
    for k in range(3): pl(molinete(), 1.9 + k * 2.6, 24.5, "PB", 90)      # carriles de 1,4 m entre molinetes (no trabarse)
    pl(locker(5), 1.6, 29.4, "PB", 180); pl(locker(5), 8.2, 29.4, "PB", 180)
    pl(planta_lab(), 0.8, 18.8, "PB"); pl(planta_lab(), 9.2, 18.8, "PB"); pl(extintor(), 9.75, 27.0, "PB", -90)
    pl(caja_militar(), 6.5, 27.3, "PB", 15, True)
    cart("LAB-02 · TORRE {T}", 5.0, 18.25, "PB", 2.9, 0, 3.4, 0.7, "cartel_acento", "COMPLEJO DE INVESTIGACIÓN BIOLÓGICA")
    cart("CONTROL DE ACCESO", 5.0, 21.8, "PB", 1.55, 0, 1.4, 0.25, "cartel")
    cart("USE SU CREDENCIAL", 0.2, 24.5, "PB", 1.7, -90, 1.4, 0.3, "cartel_amarillo")
    P("box", X(0.17), 24.0, 1.2, 0.02, 0.08, 12.0, "acento_" + T, False, 0, "PB", "franja_equipo")
    luminarias(0, 18, 10, 30, 0.0, "PB", 0.5) if not espejo else None
    if espejo:
        luminarias(X(10), 18, X(0), 30, 0.0, "PB", 0.5)
    lz("acento", 0.4, 24.0, "PB", 1.2, 60.0, acento, True, 5.0)
    # ---------------- PB · Laboratorio de análisis (14 × 12): islas de mesadas, campanas al fondo, centrífugas y un tubo de cultivo
    for (x, z) in ((14.0, 22.0), (14.0, 26.0), (19.5, 22.0), (19.5, 26.0)):
        pl(banco_lab(3.4, 1.0, pileta=(z > 24)), x, z, "PB", 0, True)
        pl(microscopio(), x - 0.9, z - 0.2, "PB"); pl(matraces(4), x + 0.6, z - 0.15, "PB")
        pl(silla_ofi(), x - 0.6, z - 0.9, "PB", 0); pl(silla_ofi(), x + 0.8, z - 0.95, "PB", 15)
    for k in range(3): pl(campana(1.8), 12.4 + k * 2.2, 29.4, "PB", 180)
    pl(freezer(), 23.3, 29.3, "PB", -90); pl(freezer(), 23.3, 28.3, "PB", -90)
    pl(tubo_cultivo(), 22.6, 19.4, "PB", 0, True)
    for k in range(2): pl(centrifuga(), 13.9 + k * 5.6, 22.0, "PB")
    cart("LABORATORIO DE ANÁLISIS", 17.0, 18.25, "PB", 3.0, 0, 3.0, 0.45, "cartel")
    cart("☣ RIESGO BIOLÓGICO · NIVEL 2", 23.75, 26.0, "PB", 2.2, 90, 2.4, 0.4, "cartel_bio")
    luminarias(10, 18, 24, 30, 0.0, "PB", 0.3) if not espejo else luminarias(X(24), 18, X(10), 30, 0.0, "PB", 0.3)
    lz("cultivo", 22.6, 19.4, "PB", 1.6, 120.0, [0.35, 1.0, 0.5], True, 6.0)
    caños_techo(10, 18, 24, 30, 0.0, "PB") if not espejo else caños_techo(X(24), 18, X(10), 30, 0.0, "PB")
    # ---------------- PB · Distribuidor (10 × 8): bancos, carteles de rumbo, matafuegos
    pl(planta_lab(), 6.8, 10.8, "PB"); pl(extintor(), 15.75, 11.2, "PB", 90)
    pl(barrera_jersey(2.0), 11.0, 13.6, "PB", 0, True)
    cart("GALERÍA ▶ TORRE {O}".replace("{O}", "B" if T == "A" else "A"), 15.8, 14.0, "PB", 2.9, 90, 2.4, 0.4, "cartel_verde")
    cart("◀ ESCALERAS · SUBSUELO / P1", 6.2, 15.0, "PB", 2.9, -90, 2.6, 0.4, "cartel_verde")
    luminarias(6, 10, 16, 18, 0.0, "PB", 0.25) if not espejo else luminarias(X(16), 10, X(6), 18, 0.0, "PB", 0.25)
    lz("emergencia", 15.7, 17.6, "PB", 2.6, 40.0, [1.0, 0.15, 0.1], True, 4.0)
    # ---------------- PB · Sala de servidores (9 × 10): filas de racks, piso técnico, luz azul
    for row in range(3):
        for k in range(6):
            pl(rack_servidor(), 1.4 + k * 0.66, 2.0 + row * 2.8, "PB", 0, row == 1)
        pl(rack_servidor(), 5.8, 2.0 + row * 2.8, "PB", 0)
    pl(tablero(), 8.4, 2.0, "PB", 90)
    cart("SALA DE SERVIDORES · ACCESO RESTRINGIDO", 4.5, 9.8, "PB", 2.6, 180, 3.4, 0.4, "cartel_rojo")
    lz("led", 3.0, 3.4, "PB", 2.4, 90.0, [0.25, 0.5, 1.0], True, 6.0); lz("led", 3.0, 6.2, "PB", 2.4, 90.0, [0.25, 0.5, 1.0], True, 6.0)
    luminarias(0, 0, 9, 10, 0.0, "PB", 0.15) if not espejo else luminarias(X(9), 0, X(0), 10, 0.0, "PB", 0.15)
    # ---------------- PB · Seguridad (7 × 10): consolas con cámaras, armero, sillas
    pl(consola(3.2), 12.5, 1.0, "PB", 180, True); pl(silla_ofi(), 12.0, 2.3, "PB", 180); pl(silla_ofi(), 13.4, 2.2, "PB", 160)
    pl(pantalla_pared(3.0), 12.5, 0.2, "PB", 0)
    pl(locker(3), 15.4, 8.5, "PB", 90); pl(caja_militar(1.0, 0.6, 0.6), 10.2, 8.8, "PB", 0, True)
    cart("PUESTO DE SEGURIDAD", 12.5, 9.8, "PB", 2.6, 180, 2.2, 0.4, "cartel")
    lz("monitor", 12.5, 1.6, "PB", 1.4, 50.0, [0.5, 0.7, 1.0], True, 4.0)
    luminarias(9, 0, 16, 10, 0.0, "PB", 0.3) if not espejo else luminarias(X(16), 0, X(9), 10, 0.0, "PB", 0.3)
    # ---------------- PB · Esclusa de la galería (8 × 18): carga, barreras, palets (coberturas a propósito)
    pl(barrera_jersey(2.4), 19.0, 9.0, "PB", 0, True); pl(barrera_jersey(2.4), 21.5, 13.0, "PB", 0, True)
    pl(palet_cajas(), 22.6, 2.2, "PB", 10, True); pl(palet_cajas(), 18.0, 2.0, "PB", -8, True)
    pl(biocontenedor(), 17.0, 16.8, "PB"); pl(biocontenedor(), 17.8, 16.9, "PB")
    pl(caja_militar(1.4, 0.9, 0.9), 22.8, 6.5, "PB", 90, True)
    franja(16.2, 11.5, 24.0, 11.8, 0.0, "PB") if not espejo else franja(X(24.0), 11.5, X(16.2), 11.8, 0.0, "PB")
    cart("ESCLUSA {T} · RUTA 2", 23.75, 15.0, "PB", 3.75, 90, 2.6, 0.45, "cartel_amarillo", "PLANTA MEDIA")
    cart("⚠ ZONA DE CARGA", 16.25, 4.0, "PB", 2.6, -90, 1.8, 0.35, "cartel_amarillo")
    lz("ambar", 23.4, 12.0, "PB", 3.4, 80.0, [1.0, 0.62, 0.2], True, 5.0); lz("ambar", 23.4, 18.0, "PB", 3.4, 80.0, [1.0, 0.62, 0.2], True, 5.0)
    luminarias(16, 0, 24, 18, 0.0, "PB", 0.25) if not espejo else luminarias(X(24), 0, X(16), 18, 0.0, "PB", 0.25)
    caños_techo(16, 0, 24, 18, 0.0, "PB", "z") if not espejo else caños_techo(X(24), 0, X(16), 18, 0.0, "PB", "z")
    # ---------------- P1 · Laboratorio de genética (14 × 12): cabinas de bioseguridad, tubos de cultivo, mesa central
    for k in range(4): pl(cabina_bio(), 11.4 + k * 2.0, 29.4, "P1", 180, True)
    for (x, z) in ((13.0, 21.6), (20.0, 21.6)):
        pl(tubo_cultivo("liquido_verde" if x < 15 else "liquido_azul"), x, z, "P1", 0, True)
        lz("cultivo", x, z, "P1", 1.6, 140.0, [0.35, 1.0, 0.5] if x < 15 else [0.3, 0.6, 1.0], True, 6.0)
    pl(banco_lab(4.2, 1.2), 16.5, 25.2, "P1", 0, True); pl(microscopio(), 15.2, 25.0, "P1"); pl(microscopio(), 17.8, 25.0, "P1"); pl(matraces(6), 16.5, 25.4, "P1")
    pl(freezer(), 23.3, 26.0, "P1", -90); pl(freezer(), 23.3, 27.0, "P1", -90); pl(tanque_crio(), 22.8, 24.4, "P1"); pl(camilla(), 11.2, 20.6, "P1", 0)
    cart("LABORATORIO DE GENÉTICA · BSL-3", 17.0, 18.25, "P1", 3.1, 0, 3.4, 0.45, "cartel_bio")
    cart("PROHIBIDO EL INGRESO SIN TRAJE", 10.25, 27.5, "P1", 2.2, -90, 2.6, 0.35, "cartel_rojo")
    luminarias(10, 18, 24, 30, NIV["P1"], "P1", 0.2) if not espejo else luminarias(X(24), 18, X(10), 30, NIV["P1"], "P1", 0.2)
    lz("uv", 14.4, 29.0, "P1", 1.7, 60.0, [0.55, 0.35, 1.0], True, 4.0)
    # ---------------- P1 · Vestuario y descontaminación (10 × 12): lockers, bancos, duchas de descontaminación, trajes colgados
    pl(locker(6), 3.0, 29.4, "P1", 180); pl(locker(4), 0.4, 22.5, "P1", 90)
    pl(ducha_deco(), 7.5, 24.0, "P1", 90)
    for k in range(4): pl([L("box", 0, 0, 0.9, 0.5, 1.2, 0.25, "traje_amarillo", False, b=0.06), L("sph", 0, 0, 2.05, 0.32, 0.34, 0.3, "visor_traje", False)], 2.2 + k * 0.7, 18.5, "P1")
    pl([L("box", 0, 0, 0, 2.0, 0.45, 0.4, "acero_lab", True)], 3.5, 24.0, "P1", 90)
    cart("DESCONTAMINACIÓN OBLIGATORIA", 5.0, 18.25, "P1", 3.0, 0, 3.0, 0.4, "cartel_amarillo")
    luminarias(0, 18, 10, 30, NIV["P1"], "P1", 0.35) if not espejo else luminarias(X(10), 18, X(0), 30, NIV["P1"], "P1", 0.35)
    # ---------------- P1 · Sala de control (10 × 10): consolas en U, pantalla grande, mesa
    pl(consola(4.0), 5.0, 1.2, "P1", 180, True); pl(consola(3.0), 1.3, 5.0, "P1", 90, True); pl(consola(3.0), 8.7, 5.0, "P1", -90, True)
    pl(pantalla_pared(5.0), 5.0, 0.2, "P1", 0)
    for (x, z, r) in ((4.0, 2.5, 180), (6.0, 2.5, 170), (2.6, 5.0, 100)): pl(silla_ofi(), x, z, "P1", r)
    pl(mesa_reunion(2.6, 1.0), 5.0, 7.0, "P1", 0)
    cart("CENTRO DE CONTROL · LAB-02", 5.0, 9.8, "P1", 3.0, 180, 3.0, 0.45, "cartel_acento")
    lz("monitor", 5.0, 1.8, "P1", 1.5, 90.0, [0.45, 0.7, 1.0], True, 5.0)
    luminarias(0, 0, 10, 10, NIV["P1"], "P1", 0.2) if not espejo else luminarias(X(10), 0, X(0), 10, NIV["P1"], "P1", 0.2)
    # ---------------- P1 · Criogenia (6 × 10): tanques de nitrógeno, freezers
    for (x, z) in ((11.2, 1.2), (12.2, 1.2), (13.2, 1.2), (11.2, 2.3), (14.8, 8.8)): pl(tanque_crio(), x, z, "P1", 0, True)
    for k in range(3): pl(freezer(), 15.45, 2.0 + k * 1.0, "P1", 90)
    cart("CRIOGENIA · −196 °C", 13.0, 9.8, "P1", 2.6, 180, 2.0, 0.4, "cartel_azul")
    lz("panel", 13.0, 5.0, "P1", 3.8, 150.0, [0.7, 0.85, 1.0], True, 6.0)
    P("box", X(13.0), 5.0, NIV["P1"] + H_PARED - 0.08, 1.2, 0.05, 0.3, "panel_luz", False, 0, "P1", "luminaria")
    # ---------------- P1 · Antesala del puente (8 × 10) y sala de reuniones (8 × 8)
    pl(barrera_jersey(2.0), 19.0, 3.0, "P1", 90, True); pl(caja_militar(1.2, 0.9, 0.9), 21.5, 8.6, "P1", 0, True); pl(biocontenedor(), 17.0, 1.0, "P1")
    cart("PUENTE ▶ TORRE {O} · RUTA 1".replace("{O}", "B" if T == "A" else "A"), 23.75, 9.4, "P1", 3.6, 90, 2.8, 0.42, "cartel_verde")
    lz("ambar", 23.4, 2.4, "P1", 3.2, 70.0, [1.0, 0.62, 0.2], True, 5.0)
    luminarias(16, 0, 24, 10, NIV["P1"], "P1", 0.3) if not espejo else luminarias(X(24), 0, X(16), 10, NIV["P1"], "P1", 0.3)
    pl(mesa_reunion(3.6, 1.3), 20.0, 14.0, "P1", 0, True); pl(pizarra(2.6), 20.0, 17.9, "P1", 180); pl(planta_lab(), 23.3, 10.7, "P1")
    luminarias(16, 10, 24, 18, NIV["P1"], "P1", 0.5) if not espejo else luminarias(X(24), 10, X(16), 18, NIV["P1"], "P1", 0.5)
    # ---------------- P1 · Distribuidor
    pl(planta_lab(), 6.8, 10.8, "P1"); pl(extintor(), 15.75, 11.2, "P1", 90)
    lz("emergencia", 15.7, 17.6, "P1", 2.6, 40.0, [1.0, 0.15, 0.1], True, 4.0)
    luminarias(6, 10, 16, 18, NIV["P1"], "P1", 0.25) if not espejo else luminarias(X(16), 10, X(6), 18, NIV["P1"], "P1", 0.25)
    # ---------------- S · Sala de máquinas (15 × 18): generadores, tanques, tableros, caños gruesos
    pl(generador(), 13.0, 3.0, "S", 0, True); pl(generador(), 13.0, 7.5, "S", 0, True)
    pl(tanque_grande(1.3, 3.4), 20.5, 4.0, "S", 0, True); pl(tanque_grande(1.0, 3.0, "verde_maquina"), 21.0, 14.0, "S", 0, True)
    pl(tablero(), 6.4, 12.4, "S", -90); pl(tablero(), 6.4, 14.2, "S", -90)
    for k in range(3): pl(barril_bio(), 17.0, 11.0 + k * 0.7, "S")
    lz("ambar", 20.0, 14.0, "S", 3.6, 90.0, [1.0, 0.6, 0.25], True, 6.0)
    cart("SALA DE MÁQUINAS · ALTO VOLTAJE", 16.5, 0.2, "S", 3.0, 0, 3.4, 0.45, "cartel_amarillo")
    caños_techo(9, 0, 24, 10, NIV["S"], "S") if not espejo else caños_techo(X(24), 0, X(9), 10, NIV["S"], "S")
    caños_techo(16, 10, 24, 18, NIV["S"], "S", "z") if not espejo else caños_techo(X(24), 10, X(16), 18, NIV["S"], "S", "z")
    lz("ambar", 16.0, 6.0, "S", 3.6, 120.0, [1.0, 0.6, 0.25], True, 7.0); lz("emergencia", 11.0, 12.0, "S", 3.0, 50.0, [1.0, 0.15, 0.1], True, 5.0)
    luminarias(9, 0, 24, 10, NIV["S"], "S", 0.12) if not espejo else luminarias(X(24), 0, X(9), 10, NIV["S"], "S", 0.12)
    luminarias(16, 10, 24, 18, NIV["S"], "S", 0.15) if not espejo else luminarias(X(24), 10, X(16), 18, NIV["S"], "S", 0.15)
    # ---------------- S · Andén del túnel (14 × 12): rieles que siguen al túnel, vagonetas, cajas
    for zz in (24.1, 25.4):
        P("box", X(17.0), zz, NIV["S"] + 0.0, 14.0, 0.08, 0.08, "riel", False, 0, "S", "riel")
    for k in range(10):
        P("box", X(10.6 + k * 1.4), 24.75, NIV["S"], 0.22, 0.05, 2.0, "durmiente", False, 0, "S", "riel")
    pl(vagoneta(), 15.0, 24.75, "S", 90, True); pl(caja_madera(), 12.0, 20.0, "S", 10, True); pl(caja_madera(0.7), 12.8, 20.6, "S", -15)
    pl(palet_cajas(), 20.5, 29.0, "S", 0, True); pl(barril_bio(), 23.0, 19.0, "S"); pl(barril_bio(), 22.4, 19.4, "S")
    cart("TÚNEL DE SERVICIO ▶ TORRE {O} · RUTA 3".replace("{O}", "B" if T == "A" else "A"), 23.75, 21.3, "S", 3.2, 90, 3.0, 0.42, "cartel_amarillo")
    lz("ambar", 17.0, 22.0, "S", 3.4, 110.0, [1.0, 0.6, 0.25], True, 6.0); lz("ambar", 17.0, 28.0, "S", 3.4, 90.0, [1.0, 0.6, 0.25], False, 6.0)
    luminarias(10, 18, 24, 30, NIV["S"], "S", 0.1) if not espejo else luminarias(X(24), 18, X(10), 30, NIV["S"], "S", 0.1)
    # ---------------- S · Depósito de residuos (10 × 12), tablero eléctrico (9 × 10), pasillo técnico
    for (x, z) in ((1.0, 20.0), (1.7, 20.0), (1.0, 20.7), (6.0, 29.2), (6.7, 29.2), (7.4, 29.2)): pl(barril_bio(), x, z, "S")
    pl(estanteria(2.4), 3.0, 29.5, "S", 180); pl(biocontenedor(), 9.2, 19.0, "S"); pl(palet_cajas(), 4.5, 24.0, "S", 20, True)
    cart("☣ RESIDUOS PATOLÓGICOS", 5.0, 18.25, "S", 2.8, 0, 2.6, 0.4, "cartel_bio")
    lz("emergencia", 9.6, 29.4, "S", 2.6, 40.0, [1.0, 0.15, 0.1], True, 4.0)
    for k in range(4): pl(tablero(), 1.2 + k * 1.8, 0.5, "S", 0)
    cart("TABLERO GENERAL", 4.5, 9.8, "S", 2.6, 180, 2.0, 0.4, "cartel_amarillo")
    lz("panel", 4.5, 5.0, "S", 3.8, 100.0, [0.9, 0.95, 1.0], True, 5.0)
    P("box", X(4.5), 5.0, NIV["S"] + H_PARED - 0.08, 1.2, 0.05, 0.3, "panel_luz", False, 0, "S", "luminaria")
    caños_techo(6, 10, 16, 18, NIV["S"], "S") if not espejo else caños_techo(X(16), 10, X(6), 18, NIV["S"], "S")
    lz("emergencia", 15.7, 10.4, "S", 2.6, 40.0, [1.0, 0.15, 0.1], True, 4.0)

# =========================================================================================== RUTAS ENTRE TORRES
def galeria():
    """RUTA 2 · planta baja, y = 0: corredor de 6 m (z 12–18) con el NÚCLEO DE DESCONTAMINACIÓN en el medio (x 31–43, z 8,5–22,5)."""
    y = 0.0; niv = "PB"; H = 4.0
    tramos = [(ANCHO_T, 31.0, 12.0, 18.0), (31.0, 43.0, 8.5, 22.5), (43.0, XB, 12.0, 18.0)]
    for (x0, x1, z0, z1) in tramos:
        pisos.append({"x": x0, "z": z0, "w": x1 - x0, "d": z1 - z0, "y": y, "m": "vinilico_gris", "nivel": niv, "n": "Galería de planta media"})
        P("box", (x0 + x1) / 2, (z0 + z1) / 2, y - LOSA, x1 - x0, LOSA, z1 - z0, "losa", False, 0, niv, "losa")
        P("box", (x0 + x1) / 2, (z0 + z1) / 2, y + H, x1 - x0, 0.3, z1 - z0, "losa", False, 0, niv, "techo_losa")
        P("box", (x0 + x1) / 2, (z0 + z1) / 2, y + H - 0.02, x1 - x0, 0.02, z1 - z0, "cielorraso", False, 0, niv, "cielorraso")
    ambientes.append({"n": "Galería oeste", "nivel": niv, "y": y, "rect": [ANCHO_T, 12, 31, 18], "torre": "-"})
    ambientes.append({"n": "Núcleo de descontaminación", "nivel": niv, "y": y, "rect": [31, 8.5, 43, 22.5], "torre": "-"})
    ambientes.append({"n": "Galería este", "nivel": niv, "y": y, "rect": [43, 12, XB, 18], "torre": "-"})
    # paredes: corredores con ventanas al patio; el núcleo con pared llena
    def pared_vent(x0, x1, z):
        P("box", (x0 + x1) / 2, z, y, x1 - x0, 1.1, TE, "pared_ext", True, 0, niv, "pared")
        P("box", (x0 + x1) / 2, z, y + 1.1, x1 - x0, 1.4, 0.06, "vidrio_ext", True, 0, niv, "vidrio")
        P("box", (x0 + x1) / 2, z, y + 2.5, x1 - x0, H - 2.5, TE, "pared_ext", True, 0, niv, "pared")
        for k in range(int(x0) + 2, int(x1), 2):
            P("box", k, z, y + 1.1, 0.12, 1.4, 0.12, "acero_lab", False, 0, niv, "parante")
    for (x0, x1) in ((ANCHO_T, 31.0), (43.0, XB)):
        pared_vent(x0, x1, 12.0); pared_vent(x0, x1, 18.0)
    for z in (8.5, 22.5):
        P("box", 37.0, z, y, 12.0, H, TE, "pared_ext", True, 0, niv, "pared")
    for x in (31.0, 43.0):
        for (z0, z1) in ((8.5, 12.0), (18.0, 22.5)):
            P("box", x, (z0 + z1) / 2, y, TE, H, z1 - z0, "pared_lab", True, 0, niv, "pared")
    # núcleo: tres cámaras de descontaminación en fila (paso libre por el medio de cada una) + dos pasos laterales libres
    for k, zc in enumerate((15.0,)):
        for xc in (34.2, 37.0, 39.8):
            place(ducha_deco(), xc, zc, y, 0, niv)
    # vidrio corrido que separa las cámaras del resto del núcleo (con los pasos al norte y al sur libres)
    for zc in (13.8, 16.2):
        P("box", 37.0, zc, y, 7.0, 0.5, 0.08, "acero_lab", False, 0, niv, "zocalo")
    # coberturas del núcleo (a propósito): mesadas de control, contenedores, barreras
    for (x, z, r) in ((33.0, 10.5, 0), (41.0, 20.5, 0)): place(banco_lab(2.8, 0.9), x, z, y, r, niv, True)
    for (x, z) in ((32.5, 20.8), (41.5, 10.2)): place(caja_militar(1.4, 0.9, 0.9), x, z, y, 0, niv, True)
    for (x, z) in ((36.0, 9.6), (38.0, 21.4)): place(biocontenedor(), x, z, y, 0, niv)
    place(barrera_jersey(2.4), 28.0, 15.0, y, 90, niv, True); place(barrera_jersey(2.4), 46.0, 15.0, y, 90, niv, True)
    place(tubo_cultivo("liquido_ambar"), 42.0, 13.0, y, 0, niv, True); place(tubo_cultivo("liquido_ambar"), 32.0, 17.0, y, 0, niv, True)
    luz("cultivo", 42.0, 13.0, 1.6, 120.0, [1.0, 0.7, 0.25], True, niv, 6.0); luz("cultivo", 32.0, 17.0, 1.6, 120.0, [1.0, 0.7, 0.25], True, niv, 6.0)
    franja(31.3, 12.0, 31.8, 18.0, y, niv); franja(42.2, 12.0, 42.7, 18.0, y, niv)
    cartel("NÚCLEO DE DESCONTAMINACIÓN", 37.0, 8.7, 2.9, 0, 3.6, 0.5, "cartel_amarillo", niv, "RUTA 2 · PLANTA MEDIA")
    cartel("◀ TORRE A", 31.2, 10.2, 2.8, -90, 1.6, 0.4, "cartel_verde", niv); cartel("TORRE B ▶", 42.8, 20.8, 2.8, 90, 1.6, 0.4, "cartel_verde", niv)
    cartel("☣ ZONA CALIENTE", 37.0, 22.3, 2.9, 180, 2.4, 0.45, "cartel_bio", niv)
    for (x0, x1, z0, z1, f) in ((ANCHO_T, 31.0, 12.0, 18.0, 0.3), (31.0, 43.0, 8.5, 22.5, 0.2), (43.0, XB, 12.0, 18.0, 0.3)):
        nx = max(1, int((x1 - x0) / 3.0))
        for i in range(nx):
            for zz in ((z0 + z1) / 2,) if z1 - z0 < 8 else (z0 + 3.0, z1 - 3.0):
                x = x0 + (i + 0.5) * (x1 - x0) / nx
                on = random.random() < f
                P("box", x, zz, y + H - 0.06, 1.2, 0.05, 0.3, "panel_luz" if on else "panel_apagado", False, 0, niv, "luminaria")
                if on: luz("panel", x, zz, y + H - 0.2, 220.0, [0.86, 0.93, 1.0], True, niv, 8.0)
    luz("emergencia", 37.0, 9.0, 3.4, 60.0, [1.0, 0.15, 0.1], True, niv, 6.0); luz("emergencia", 37.0, 22.0, 3.4, 60.0, [1.0, 0.15, 0.1], True, niv, 6.0)
    luz("deco", 37.0, 15.0, 2.6, 110.0, [0.7, 0.95, 1.0], True, niv, 5.0)
    caños_techo(ANCHO_T, 12.0, XB, 18.0, y - (H_PARED - H), niv)

def puente():
    """RUTA 1 · planta 1, y = 4,6: puente vidriado de 5 m de ancho (z 3–8) con coberturas bajas, bandejas y luces corridas."""
    y = NIV["P1"]; niv = "P1"; z0, z1 = 3.0, 8.0; H = 3.6
    pisos.append({"x": ANCHO_T, "z": z0, "w": GAP, "d": z1 - z0, "y": y, "m": "chapa_antideslizante", "nivel": niv, "n": "Puente elevado"})
    ambientes.append({"n": "Puente elevado", "nivel": niv, "y": y, "rect": [ANCHO_T, z0, XB, z1], "torre": "-"})
    P("box", 37.0, 5.5, y - 0.45, GAP, 0.45, z1 - z0 + 0.4, "acero_estructura", False, 0, niv, "losa")
    P("box", 37.0, 5.5, y + H, GAP, 0.3, z1 - z0 + 0.4, "acero_estructura", False, 0, niv, "techo_losa")
    for z, sgn in ((z0, -1), (z1, 1)):
        P("box", 37.0, z, y, GAP, 1.0, 0.25, "pared_ext", True, 0, niv, "pared")
        P("box", 37.0, z, y + 1.0, GAP, 2.0, 0.06, "vidrio_ext", True, 0, niv, "vidrio")
        P("box", 37.0, z, y + 3.0, GAP, H - 3.0, 0.25, "pared_ext", True, 0, niv, "pared")
        for x in range(26, 50, 4):
            P("box", x, z, y, 0.25, H, 0.35, "acero_estructura", False, 0, niv, "parante")
        P("box", 37.0, z - sgn * 0.17, y + 0.95, GAP, 0.08, 0.08, "baranda", False, 0, niv, "baranda")
        P("box", 37.0, z - sgn * 0.13, y + 2.55, GAP, 0.12, 0.1, "franja_peligro", False, 0, niv, "franja")
    for x in (29.0, 35.0, 41.0, 47.0):
        P("box", x, 5.5, y + H - 0.4, 0.6, 0.4, z1 - z0, "acero_estructura", False, 0, niv, "techo")
    for x in range(26, 50, 3):
        on = random.random() < 0.4
        P("box", x + 0.5, 5.5, y + H - 0.08, 1.4, 0.06, 0.2, "panel_luz" if on else "panel_apagado", False, 0, niv, "luminaria")
        if on: luz("panel", x + 0.5, 5.5, y + H - 0.25, 160.0, [0.86, 0.93, 1.0], True, niv, 6.0)
    # coberturas del puente (a propósito, alternadas para que no haya línea recta de tiro de punta a punta)
    for (x, z) in ((30.0, 4.3), (37.0, 6.7), (44.0, 4.3)):
        place(caja_militar(1.4, 1.0, 1.0), x, z, y, 0, niv, True)
    place(barrera_jersey(2.0), 33.5, 6.6, y, 0, niv, True); place(barrera_jersey(2.0), 40.5, 4.4, y, 0, niv, True)
    place(biocontenedor(), 26.0, 7.4, y, 0, niv); place(biocontenedor(), 48.0, 3.6, y, 0, niv)
    for x in (24.2, 49.8):
        cartel("RUTA 1 · PUENTE ELEVADO", x, 5.5, y + 3.0, 90 if x < 30 else -90, 2.6, 0.4, "cartel_amarillo", niv)
    luz("ambar", 37.0, 5.5, y + 3.0, 80.0, [1.0, 0.62, 0.2], True, niv, 6.0)
    # afuera, abajo del puente: el patio de noche (sólo se ve por los vidrios)
    luz("exterior", 37.0, -6.0, 9.0, 900.0, [1.0, 0.82, 0.55], True, "exterior", 30.0)
    luz("exterior", 37.0, 36.0, 9.0, 900.0, [1.0, 0.82, 0.55], True, "exterior", 30.0)

def tunel():
    """RUTA 3 · subsuelo, y = −4,6: túnel minero de 5,5 m (z 22–27,5) con marcos de madera, rieles, vagoneta y faroles ámbar."""
    y = NIV["S"]; niv = "S"; z0, z1 = 22.0, 27.5; H = 3.7
    pisos.append({"x": ANCHO_T, "z": z0, "w": GAP, "d": z1 - z0, "y": y, "m": "tierra_mina", "nivel": niv, "n": "Túnel de servicio"})
    ambientes.append({"n": "Túnel de servicio", "nivel": niv, "y": y, "rect": [ANCHO_T, z0, XB, z1], "torre": "-"})
    P("box", 37.0, 24.75, y - 0.4, GAP, 0.4, z1 - z0 + 1.0, "roca_tunel", False, 0, niv, "losa")
    P("box", 37.0, 24.75, y + H, GAP, 0.5, z1 - z0 + 1.0, "roca_tunel", False, 0, niv, "techo_losa")
    for z in (z0, z1):
        P("box", 37.0, z, y, GAP, H, 0.5, "roca_tunel", True, 0, niv, "pared")
    for k, x in enumerate(range(26, 50, 3)):
        for z in (z0 + 0.4, z1 - 0.4):
            P("box", x, z, y, 0.28, H - 0.1, 0.3, "madera_mina", True, 0, niv, "marco_mina")
        P("box", x, 24.75, y + H - 0.32, 0.3, 0.3, z1 - z0 - 0.4, "madera_mina", False, 0, niv, "marco_mina")
        on = random.random() < 0.6
        P("box", x, 24.75, y + H - 0.5, 0.3, 0.18, 0.3, "farol_on" if on else "farol_off", False, 0, niv, "farol")
        if on: luz("ambar", x, 24.75, y + H - 0.7, 70.0, [1.0, 0.6, 0.22], True, niv, 5.0)
    for zz in (24.1, 25.4):
        P("box", 37.0, zz, y, GAP, 0.08, 0.08, "riel", False, 0, niv, "riel")
    for k in range(int(GAP / 1.4)):
        P("box", ANCHO_T + 0.7 + k * 1.4, 24.75, y, 0.22, 0.05, 2.0, "durmiente", False, 0, niv, "riel")
    P("box", 37.0, 23.0, y + H - 0.8, GAP, 0.22, 0.22, "caño_gris", False, 0, niv, "techo"); P("box", 37.0, 26.5, y + H - 0.8, GAP, 0.22, 0.22, "caño_gris", False, 0, niv, "techo")
    place(vagoneta(), 33.0, 24.75, y, 90, niv, True); place(vagoneta(), 34.7, 24.75, y, 90, niv, True)
    for (x, z) in ((28.0, 22.9), (41.0, 26.6), (45.5, 23.0)): place(caja_madera(), x, z, y, random.uniform(-15, 15), niv, True)
    place(palet_cajas(), 38.5, 22.9, y, 0, niv, True); place(barril_bio(), 47.0, 26.6, y, 0, niv)
    cartel("RUTA 3 · TÚNEL DE SERVICIO", 37.0, 22.3, y + 2.4, 0, 2.8, 0.42, "cartel_amarillo", niv, "SALIDA DE EMERGENCIA AL FINAL")
    luz("emergencia", 37.0, 27.0, y + 2.6, 40.0, [1.0, 0.15, 0.1], True, niv, 4.0)

# =========================================================================================== ARMADO
for espejo in (False, True):
    for pl_ in plantas():
        construir_planta(pl_, espejo)
    escalera_nucleo(espejo)
    amueblar(espejo)
galeria(); puente(); tunel()
# afuera (sólo se ve por las ventanas): el patio de noche, oscuro, con un par de postes de luz
pisos.append({"x": -30.0, "z": -30.0, "w": ANCHO + 60.0, "d": FONDO_T + 60.0, "y": -0.02, "m": "patio_noche", "nivel": "exterior", "n": "Patio"})
for (x, z) in ((10.0, -8.0), (37.0, -6.0), (64.0, -8.0), (10.0, 38.0), (37.0, 36.0), (64.0, 38.0)):
    P("box", x, z, 0.0, 0.25, 8.0, 0.25, "metal_negro", False, 0, "exterior", "poste")
    P("box", x, z, 8.0, 1.2, 0.25, 0.5, "farol_on", False, 0, "exterior", "farol")

# =========================================================================================== DETALLE: paredes, puertas, techos
def _aabb(p):
    cx, cz = p["c"]; w, h, d = p["t"]; r = math.radians(p.get("rot", 0)); cs, sn = abs(math.cos(r)), abs(math.sin(r))
    ex, ez = (w * cs + d * sn) / 2, (w * sn + d * cs) / 2
    return (cx - ex, cx + ex, p["y0"], p["y0"] + h, cz - ez, cz + ez)
_OCUP = []
def _ocupacion():
    _OCUP.clear()
    for p in partes:
        if p["s"] == "cartel" or p.get("tag") in ("pared", "dintel", "vidrio", "losa", "techo_losa", "cielorraso", "piso_pintado", "zocalo", "linea", "marco", "parante", "luminaria", "escalon", "zanca"):
            continue
        _OCUP.append(_aabb(p))
def _libre(items, x, z, y, rot):
    """¿Las piezas caben sin chocar con muebles ya puestos (caja contra caja, con 3 cm de holgura)?"""
    r = math.radians(rot); cs, sn = math.cos(r), math.sin(r)
    for it in items:
        lx, lz = it["c"]
        q = dict(it, c=[x + lx * cs - lz * sn, z + lx * sn + lz * cs], rot=it.get("rot", 0) + rot, y0=y + it["y0"])
        a = _aabb(q)
        for o in _OCUP:
            if a[0] < o[1] - 0.03 and a[1] > o[0] + 0.03 and a[2] < o[3] - 0.03 and a[3] > o[2] + 0.03 and a[4] < o[5] - 0.03 and a[5] > o[4] + 0.03:
                return False
    return True
def _poner(items, x, z, y, rot, nivel, cub=False):
    if not _libre(items, x, z, y, rot):
        return False
    n0 = len(partes)
    place(items, x, z, y, rot, nivel, cub)
    for p in partes[n0:]:
        _OCUP.append(_aabb(p))
    return True

POSTERS = {"lab": ["PROTOCOLO BSL-3", "EPP OBLIGATORIO", "LAVADO DE MANOS · 40 s", "NO COMER NI BEBER", "MUESTRAS ROTULADAS", "RIESGO QUÍMICO"],
           "pasillo": ["PLANO DE EVACUACIÓN", "PUNTO DE REUNIÓN ▶", "USE CREDENCIAL VISIBLE", "SIMULACRO MENSUAL"],
           "tecnico": ["⚡ ALTO VOLTAJE", "SÓLO PERSONAL AUTORIZADO", "USE PROTECCIÓN AUDITIVA", "VÁLVULA PRINCIPAL"],
           "oficina": ["TURNOS DE GUARDIA", "OBJETIVOS DEL TRIMESTRE", "CÓDIGO DE ACCESO: CAMBIAR CADA 30 DÍAS"]}
def tema(sala):
    for k, t in (("Laboratorio", "lab"), ("Criogenia", "lab"), ("Vestuario", "lab"), ("Núcleo", "lab"), ("máquinas", "tecnico"), ("Tablero", "tecnico"),
                 ("Bombas", "tecnico"), ("servidores", "tecnico"), ("residuos", "tecnico"), ("Andén", "tecnico"), ("Pasillo técnico", "tecnico"),
                 ("Seguridad", "oficina"), ("control", "oficina"), ("reuniones", "oficina")):
        if k in sala: return t
    return "pasillo"

def armario_alto(w=1.2): return [L("box", 0, 0, 1.55, w, 0.75, 0.36, "equipo_blanco", False, b=0.01), L("box", 0, -0.185, 1.9, w - 0.1, 0.02, 0.01, "acero_brillo", False)]
def gabinete_incendio(): return [L("box", 0, 0, 0.9, 0.7, 0.9, 0.22, "rojo_extintor", False, b=0.01), L("box", 0, -0.115, 1.1, 0.5, 0.5, 0.01, "vidrio_lab", False)]
def lavaojos(): return [L("box", 0, 0, 0.0, 0.08, 1.0, 0.08, "acero_lab", False), L("cyl", 0, -0.1, 1.0, 0.32, 0.06, 0.32, "verde_seguridad", False),
                        L("box", 0, 0.0, 1.9, 0.4, 0.3, 0.02, "cartel_verde_pared", False)]
def reloj(): return [L("cyl", 0, 0, 2.6, 0.34, 0.34, 0.34, "equipo_blanco", False)]
def ventilacion(): return [L("box", 0, 0, 2.9, 0.6, 0.35, 0.06, "rejilla", False)]
def caja_paso(): return [L("box", 0, 0, 1.5, 0.4, 0.5, 0.16, "gris_electrico", False), L("box", 0, -0.08, 1.95, 0.06, 2.3, 0.06, "caño_gris", False)]
def caños_verticales(): return [L("box", k * 0.22, 0, 0.0, 0.14, H_PARED, 0.14, ["caño_azul", "caño_gris", "caño_rojo"][k % 3], False) for k in range(3)] + \
                               [L("cyl", 0.22, -0.12, 1.2, 0.32, 0.04, 0.32, "rojo_extintor", False)]
def tubos_gas(): return [L("cyl", k * 0.3, 0, 0, 0.24, 1.45, 0.24, ["gas_verde", "gas_gris", "gas_azul"][k % 3], True) for k in range(3)] + \
                        [L("box", 0.3, 0.14, 1.0, 0.9, 0.05, 0.02, "metal_negro", False)]
def carro(): return [L("box", 0, 0, 0.15, 0.9, 0.04, 0.55, "acero_lab", True), L("box", 0, 0, 0.75, 0.9, 0.04, 0.55, "acero_lab", True)] + \
                    [L("box", sx * 0.43, sz * 0.25, 0.0, 0.03, 0.8, 0.03, "acero_lab", False) for sx in (-1, 1) for sz in (-1, 1)] + \
                    [L("cyl", -0.2 + k * 0.14, 0, 0.79, 0.08, 0.16, 0.08, random.choice(BOTELLAS), False) for k in range(4)]
def archivero(): return [L("box", 0, 0, 0, 0.5, 1.3, 0.6, "metal_pintado", True, b=0.01)] + [L("box", 0, -0.305, 0.25 + k * 0.32, 0.2, 0.02, 0.01, "acero_brillo", False) for k in range(4)]
def perchero_batas(): return [L("box", 0, 0, 1.75, 1.0, 0.04, 0.06, "acero_lab", False)] + [L("box", -0.35 + k * 0.35, -0.06, 0.75, 0.32, 1.0, 0.12, "bata_blanca", False, b=0.04) for k in range(3)]
def poster(texto, tem):
    m = {"lab": "cartel_azul", "pasillo": "cartel_verde", "tecnico": "cartel_amarillo", "oficina": "cartel"}[tem]
    return texto, m

def vestir_paredes():
    """Recorre cada cara de pared que da a una habitación y le cuelga detalle según el tipo de ambiente, lejos de las puertas:
    carteles, armarios altos, gabinetes de incendio, lavaojos, rejillas, relojes, caños y cajas de paso; abajo (sólo si hay lugar)
    tubos de gas, carros, archiveros, percheros. Nada a la altura del cuerpo delante de una puerta."""
    rnd = random.Random(31)
    for w in PAREDES:
        tem = tema(w["sala"]); y = w["y"]; niv = w["nivel"]
        largo = w["b"] - w["a"]
        if largo < 1.6: continue
        n = int(largo / 2.4)
        for k in range(n):
            u = w["a"] + (k + 0.5) * largo / n + rnd.uniform(-0.3, 0.3)
            if any(h0 - 1.1 < u < h1 + 1.1 for (h0, h1) in w["huecos"]): continue
            off = w["t"] / 2 + 0.005
            if w["ori"] == "v":
                x, z = w["lin"] + w["n"] * off, u
                rot = {1.0: -90, -1.0: 90}[w["n"]]
            else:
                x, z = u, w["lin"] + w["n"] * off
                rot = {1.0: 0, -1.0: 180}[w["n"]]
            # piezas locales: el frente mira a −z local; con rot la cara mira hacia la habitación. Se corren media profundidad.
            def junto(items, prof):
                dx, dz = (w["n"] * prof / 2, 0) if w["ori"] == "v" else (0, w["n"] * prof / 2)
                return _poner(items, x + dx, z + dz, y, rot + 180, niv)
            r = rnd.random()
            if w["vidrio"]:
                continue
            ventana = w["ext"] and niv != "S"
            if ventana:
                if r < 0.5: junto(ventilacion(), 0.06)
                continue
            if tem == "lab":
                if r < 0.35: junto(armario_alto(1.4), 0.36)
                elif r < 0.5: junto(lavaojos(), 0.3)
                elif r < 0.62: junto(perchero_batas(), 0.14)
                elif r < 0.72: junto(tubos_gas(), 0.3)
                else:
                    t_, m_ = poster(rnd.choice(POSTERS["lab"]), tem)
                    cartel(t_, x, z, y + 1.6, rot + 180 if False else ({-90: -90, 90: 90, 0: 0, 180: 180}[rot]), 1.2, 0.5, m_, niv)
            elif tem == "tecnico":
                if r < 0.35: junto(caños_verticales(), 0.16)
                elif r < 0.6: junto(caja_paso(), 0.16)
                elif r < 0.72: junto(tubos_gas(), 0.3)
                else:
                    t_, m_ = poster(rnd.choice(POSTERS["tecnico"]), tem)
                    cartel(t_, x, z, y + 1.7, rot, 1.2, 0.45, m_, niv)
            elif tem == "oficina":
                if r < 0.3: junto(archivero(), 0.6)
                elif r < 0.5: junto(reloj(), 0.34)
                else:
                    t_, m_ = poster(rnd.choice(POSTERS["oficina"]), tem)
                    cartel(t_, x, z, y + 1.6, rot, 1.4, 0.6, m_, niv)
            else:
                if r < 0.3: junto(gabinete_incendio(), 0.22)
                elif r < 0.45: junto(ventilacion(), 0.06)
                elif r < 0.6: junto(reloj(), 0.34)
                else:
                    t_, m_ = poster(rnd.choice(POSTERS["pasillo"]), tem)
                    cartel(t_, x, z, y + 1.6, rot, 1.4, 0.55, m_, niv)

def sala_en(x, z, nivel):
    for a in ambientes:
        r = a["rect"]
        if a["nivel"] == nivel and r[0] <= x <= r[2] and r[1] <= z <= r[3]:
            return a["n"]
    return None

def carteles_de_puertas():
    """Sobre cada puerta, de los dos lados, una placa con el nombre del ambiente al que se entra; al lado, el lector de credenciales."""
    for a in accesos:
        if a["tipo"] == "ruta": continue
        y = NIV[a["nivel"]]; x, z = a["c"]
        for sgn in (-1, 1):
            nx, nz = (sgn, 0) if a["ori"] == "v" else (0, sgn)
            otra = sala_en(x - nx * 0.6, z - nz * 0.6, a["nivel"])          # la habitación del otro lado
            aca = sala_en(x + nx * 0.6, z + nz * 0.6, a["nivel"])
            if not otra or not aca: continue
            rot = {(1, 0): -90, (-1, 0): 90, (0, 1): 0, (0, -1): 180}[(nx, nz)]
            txt = otra.split(" {")[0].upper()
            px, pz = x + nx * 0.11, z + nz * 0.11
            cartel(txt, px, pz, y + a["alto"] + 0.1, rot, max(1.4, min(len(txt) * 0.11, 3.2)), 0.3, "cartel_placa", a["nivel"])
            # lector de credenciales a 1,25 m, al costado de la puerta
            lx, lz = (px, z + a["w"] / 2 + 0.25) if a["ori"] == "v" else (x + a["w"] / 2 + 0.25, pz)
            P("box", lx, lz, y + 1.2, 0.09 if a["ori"] == "h" else 0.04, 0.14, 0.04 if a["ori"] == "h" else 0.09, "metal_negro", False, 0, a["nivel"], "lector")
            P("box", lx + nx * 0.025, lz + nz * 0.025, y + 1.3, 0.03 if a["ori"] == "h" else 0.01, 0.02, 0.01 if a["ori"] == "h" else 0.03,
              "led_rojo" if (hash((x, z, sgn)) % 3 == 0) else "led_verde", False, 0, a["nivel"], "lector")

def techos():
    """Ductos de aire acondicionado con difusores, rociadores, detectores de humo y cámaras de seguridad en las esquinas."""
    rnd = random.Random(44)
    for a in ambientes:
        x0, z0, x1, z1 = a["rect"]; y = a["y"]; niv = a["nivel"]
        top = y + (H_PARED if a["torre"] != "-" else (4.0 if "Galería" in a["n"] or "Núcleo" in a["n"] else (3.6 if "Puente" in a["n"] else 3.7)))
        w, d = x1 - x0, z1 - z0
        if a["n"].startswith(("Escalera", "Descanso")): continue
        if w * d >= 40 and a["torre"] != "-":
            if w >= d:
                P("box", (x0 + x1) / 2, z1 - 1.4, top - 0.62, w - 0.6, 0.45, 0.7, "ducto", False, 0, niv, "techo")
                for k in range(int(w / 3)):
                    P("box", x0 + 1.5 + k * 3, z1 - 1.4, top - 0.66, 0.5, 0.04, 0.5, "rejilla", False, 0, niv, "techo")
            else:
                P("box", x1 - 1.4, (z0 + z1) / 2, top - 0.62, 0.7, 0.45, d - 0.6, "ducto", False, 0, niv, "techo")
                for k in range(int(d / 3)):
                    P("box", x1 - 1.4, z0 + 1.5 + k * 3, top - 0.66, 0.5, 0.04, 0.5, "rejilla", False, 0, niv, "techo")
        for i in range(max(1, int(w / 3.2))):
            for j in range(max(1, int(d / 3.2))):
                P("cyl", x0 + (i + 0.5) * w / max(1, int(w / 3.2)) + 0.7, z0 + (j + 0.5) * d / max(1, int(d / 3.2)) + 0.6, top - 0.08, 0.06, 0.06, 0.06, "acero_brillo", False, 0, niv, "rociador")
        P("cyl", x0 + w * 0.35, z0 + d * 0.5, top - 0.05, 0.14, 0.04, 0.14, "equipo_blanco", False, 0, niv, "detector")
        if w * d >= 60:
            for (cx, cz) in ((x0 + 0.35, z0 + 0.35), (x1 - 0.35, z1 - 0.35)):
                P("box", cx, cz, top - 0.35, 0.12, 0.3, 0.12, "equipo_blanco", False, 0, niv, "camara")
                P("box", cx, cz, top - 0.45, 0.16, 0.12, 0.28, "equipo_blanco", False, 45 if cx < (x0 + x1) / 2 else 225, niv, "camara")
                P("box", cx, cz, top - 0.42, 0.02, 0.02, 0.02, "led_rojo", False, 0, niv, "camara")

# CAMINOS LIMPIOS (pedido del dueño, 18/12/2026: «no quiero obstáculos en los caminos, eso debe ser limpio, así es más fluido»).
# Rutas entre torres, distribuidores, pasillos y los pasos que cruzan las salas de transición: no queda ningún mueble ni cobertura
# a la altura del cuerpo. Lo que va pegado a la pared (dentro de 0,55 m del borde) se respeta; los rieles y las marcas del piso también.
def caminos():
    """CARRILES LIBRES (no todo el pasillo): una franja central de 2–3,6 m por donde se corre sin tropezar. A los costados quedan las
    COBERTURAS (ver cubiertas_de_pasillos): el equipo se puede cubrir sin que nada tape el paso ni las puertas."""
    c = []
    for esp in (False, True):
        X = (lambda x: XB + ANCHO_T - x) if esp else (lambda x: x)
        def r(x0, z0, x1, z1, n):
            a, b = sorted((X(x0), X(x1))); c.append((a, z0, b, z1, n))
        for n in ("S", "PB", "P1"):
            r(6, 12.6, 16, 15.4, n); r(0, 16, 6, 18, n)                # distribuidor / pasillo técnico (carril) y llegada de la escalera
        r(16, 13.2, 24, 16.8, "PB")                                  # esclusa: carril distribuidor → galería
        r(16, 4.5, 24, 6.5, "P1"); r(18.8, 6.5, 21.2, 10.5, "P1")    # antesala: carril al puente y paso desde reuniones
        r(10, 23.4, 24, 26.1, "S"); r(11.8, 18, 14.2, 23.4, "S"); r(18.8, 18, 21.2, 23.4, "S")   # andén: carril al túnel y pasos de las puertas
    c += [(ANCHO_T, 13.8, XB, 16.2, "PB"), (ANCHO_T, 4.5, XB, 6.5, "P1"), (ANCHO_T, 23.45, XB, 26.05, "S")]
    return c
NO_MUEBLE = {"pared", "dintel", "vidrio", "losa", "techo_losa", "cielorraso", "luminaria", "escalon", "zanca", "baranda", "descanso",
             "cartel", "marco", "marco_mina", "parante", "techo", "rociador", "detector", "camara", "franja", "puerta", "hoja"}
def limpiar_caminos():
    C = caminos(); fuera = 0; keep = []
    for p in partes:
        if p.get("tag") in NO_MUEBLE or p["s"] == "cartel":
            keep.append(p); continue
        y = NIV.get(p.get("nivel"), None)
        if y is None or p["y0"] > y + 2.0 or p["y0"] + p["t"][1] < y + 0.25:      # lo del piso (rieles, durmientes, marcas) queda
            keep.append(p); continue
        x0, x1, _, _, z0, z1 = _aabb(p)
        tapa = False
        for (a, b, c_, d, n) in C:
            if n != p["nivel"]: continue
            if x0 < c_ and x1 > a and z0 < d and z1 > b: tapa = True; break
        if tapa: fuera += 1
        else: keep.append(p)
    partes[:] = keep
    print("caminos limpios: se sacaron", fuera, "piezas")
limpiar_caminos()

# COBERTURAS A LOS COSTADOS (pedido del dueño: «libre el camino, no sin cubiertas»): pegadas a las paredes, alternadas, con huecos; el carril del medio queda limpio.
def cubiertas_de_pasillos():
    def en(item, x, z, rot, niv, y, esp=False):
        place(item, (XB + ANCHO_T - x) if esp else x, z, y, (-rot if esp else rot), niv, True)
    J = barrera_jersey
    # galería de planta media (carril z 13,8–16,2): barreras alternadas contra cada pared
    for (x, z) in ((26.2, 12.75), (28.9, 17.25)): place(J(2.2), x, z, NIV["PB"], 0, "PB", True)
    for (x, z) in ((74 - 26.2 - 0.0, 12.75), (74 - 28.9, 17.25)): place(J(2.2), x, z, NIV["PB"], 0, "PB", True)
    # puente (carril z 4,5–6,5): cajas y barreras alternadas
    for k, x in enumerate((28.5, 32.0, 35.5, 39.0, 42.5, 46.0)):
        z = 3.6 if k % 2 == 0 else 7.4
        place(J(2.0) if k % 2 == 0 else caja_militar(1.4, 0.9, 0.8), x, z, NIV["P1"], 0, "P1", True)
    # túnel (carril z 23,45–26,05): cajones, palets y vagonetas a los costados
    place(caja_madera(0.9), 28.0, 22.7, NIV["S"], 0, "S", True); place(caja_madera(0.9), 31.5, 26.8, NIV["S"], 12, "S", True)
    place(palet_cajas(), 35.0, 22.65, NIV["S"], 0, "S", True); place(vagoneta(), 39.0, 26.75, NIV["S"], 90, "S", True)
    place(caja_madera(0.9), 43.0, 22.7, NIV["S"], -10, "S", True); place(barril_bio(), 46.5, 26.8, NIV["S"], 0, "S", True)
    for esp in (False, True):
        # distribuidores y pasillo técnico (carril z 12,6–15,4)
        en(J(2.2), 9.5, 11.0, 0, "PB", NIV["PB"], esp); en(J(2.2), 12.0, 17.0, 0, "PB", NIV["PB"], esp)
        en(J(2.2), 9.5, 11.0, 0, "P1", NIV["P1"], esp); en(J(2.2), 12.0, 17.0, 0, "P1", NIV["P1"], esp)
        en(caja_militar(1.4, 0.9, 0.8), 9.5, 11.0, 0, "S", NIV["S"], esp); en(caja_militar(1.4, 0.9, 0.8), 9.5, 17.0, 0, "S", NIV["S"], esp)
        # esclusa de la galería (carril z 13,2–16,8)
        en(J(2.2), 18.5, 12.7, 0, "PB", NIV["PB"], esp); en(J(2.2), 21.5, 17.3, 0, "PB", NIV["PB"], esp)
        # antesala del puente (carril z 4,5–6,5)
        en(caja_militar(1.4, 0.9, 0.8), 22.2, 3.8, 0, "P1", NIV["P1"], esp); en(J(2.2), 18.0, 8.2, 90, "P1", NIV["P1"], esp)
        # andén del túnel (carril z 23,4–26,1)
        en(palet_cajas(), 16.0, 22.7, 0, "S", NIV["S"], esp); en(caja_madera(1.0), 18.0, 27.0, 8, "S", NIV["S"], esp); en(palet_cajas(), 22.0, 27.2, 0, "S", NIV["S"], esp)
cubiertas_de_pasillos()
_ocupacion()
vestir_paredes()
carteles_de_puertas()
techos()

# LUZ MÍNIMA (dueño, 18/12/2026: «abajo muy oscuro, tiene que haber una pequeña luz para ver»): oscuro y con clima, pero ningún ambiente a ciegas.
# Si la suma de luces encendidas de un ambiente queda por debajo del mínimo, se agregan plafones tenues (con su artefacto en el techo).
def luz_minima():
    sumadas = 0
    for a in ambientes:
        x0, z0, x1, z1 = a["rect"]; niv = a["nivel"]; area = (x1 - x0) * (z1 - z0)
        if a["n"].startswith("Escalera"): continue
        on = sum(l["e"] for l in luces if l["on"] and l["nivel"] == niv and x0 <= l["c"][0] <= x1 and z0 <= l["c"][1] <= z1)
        meta = max(140.0, area * (2.4 if niv == "S" else 1.8))
        if on >= meta: continue
        n = max(1, int(math.ceil(area / 60.0)))
        e = min(170.0, (meta - on) / n)
        top = a["y"] + (H_PARED if a["torre"] != "-" else 3.6)
        largo_x = (x1 - x0) >= (z1 - z0)
        for k in range(n):
            u = (k + 0.5) / n
            x = x0 + (x1 - x0) * (u if largo_x else 0.5); z = z0 + (z1 - z0) * (0.5 if largo_x else u)
            col = [1.0, 0.78, 0.5] if niv == "S" else [0.85, 0.92, 1.0]
            luz("plafon", x, z, top - 0.3, round(e, 1), col, True, niv, 6.0)
            P("cyl", x, z, top - 0.12, 0.5, 0.1, 0.5, "panel_luz", False, 0, niv, "luminaria")
            sumadas += 1
    print("luz mínima: se agregaron", sumadas, "plafones")
luz_minima()

# PUERTAS DESPEJADAS (dueño, 18/12/2026: «¿por qué tapás las puertas?»): delante y detrás de cada puerta o paso queda libre una franja del
# ancho de la puerta + 0,3 m y 1,4 m de fondo, del piso a 2,05 m. Si un mueble (aunque sea una cobertura o algo colgado como trajes o una
# pizarra) toca esa franja, se saca el mueble ENTERO. Lo del piso (rieles, marcas), las paredes, marcos, carteles sobre la puerta y lectores quedan.
ESTRUCTURA = {"pared", "dintel", "vidrio", "losa", "techo_losa", "cielorraso", "luminaria", "escalon", "zanca", "baranda", "descanso",
              "marco", "marco_mina", "parante", "techo", "rociador", "detector", "camara", "franja", "puerta", "hoja", "lector", "piso_pintado",
              "linea", "riel", "durmiente", "zocalo", "franja_equipo", "poste", "farol"}
def despejar_puertas():
    zonas = []
    for a in accesos:
        x, z = a["c"]; y = NIV[a["nivel"]]; w = a["w"] + 0.3; f = 1.4
        if a["ori"] == "v": zonas.append((a["nivel"], y, x - f, x + f, z - w / 2, z + w / 2))
        else: zonas.append((a["nivel"], y, x - w / 2, x + w / 2, z - f, z + f))
    fuera_g = set(); sueltas = set()
    for k, p in enumerate(partes):
        if p.get("tag") in ESTRUCTURA or p["s"] == "cartel": continue
        x0, x1, y0, y1, z0, z1 = _aabb(p)
        for (n, y, a0, a1, b0, b1) in zonas:
            if p.get("nivel") != n or y0 >= y + 2.05 or y1 <= y + 0.25: continue
            if x0 < a1 and x1 > a0 and z0 < b1 and z1 > b0:
                if "g" in p: fuera_g.add(p["g"])
                else: sueltas.add(k)
                break
    antes = len(partes)
    partes[:] = [p for k, p in enumerate(partes) if k not in sueltas and p.get("g") not in fuera_g]
    print("puertas despejadas: se sacaron", len(fuera_g), "muebles y", len(sueltas), "piezas sueltas (", antes - len(partes), "piezas en total )")
despejar_puertas()

# PASOS ANGOSTOS (validar.py, regla 6): muebles chicos que dejaban menos de ~1 m contra otro mueble o una pared se sacan enteros.
def sacar_mueble(nivel, x, z, mat):
    gs = {p["g"] for p in partes if p.get("nivel") == nivel and p["m"] == mat and "g" in p and abs(p["c"][0] - x) < 0.6 and abs(p["c"][1] - z) < 0.6}
    partes[:] = [p for p in partes if p.get("g") not in gs]
    return len(gs)
n_ang = sacar_mueble("P1", 51.2, 24.4, "acero_brillo") + sacar_mueble("P1", 22.8, 24.4, "acero_brillo")
n_ang += sacar_mueble("P1", 9.77, 25.9, "gas_verde") + sacar_mueble("P1", 9.77, 25.9, "gas_gris") + sacar_mueble("P1", 64.23, 25.9, "gas_verde")
print("pasos angostos: se sacaron", n_ang, "muebles")

# bases (6 por equipo, en el vestíbulo de su torre) y NPC de prueba
equipos = {"A": {"yaw": 90, "nivel": "PB", "puntos": [[round(1.6 + 1.3 * (k % 3), 2), round(26.0 + 1.2 * (k // 3), 2)] for k in range(6)]},
           "B": {"yaw": -90, "nivel": "PB", "puntos": [[round(ANCHO - 1.6 - 1.3 * (k % 3), 2), round(26.0 + 1.2 * (k // 3), 2)] for k in range(6)]}}
npc = [{"c": [17.0, 24.0], "y": 0.0, "yaw": 0, "n": "Laboratorio de análisis A"}, {"c": [37.0, 11.0], "y": 0.0, "yaw": 180, "n": "Núcleo"},
       {"c": [37.0, 5.5], "y": 4.6, "yaw": 90, "n": "Puente"}, {"c": [37.0, 24.75], "y": -4.6, "yaw": 90, "n": "Túnel"},
       {"c": [57.0, 24.0], "y": 0.0, "yaw": 0, "n": "Laboratorio de análisis B"}, {"c": [17.0, 8.0], "y": -4.6, "yaw": 0, "n": "Sala de máquinas A"}]
spec = {"nombre": "LAB-02 · COMPLEJO TÁCTICO", "rect": [0.0, 0.0, ANCHO, FONDO_T], "niveles": NIV, "alto_nivel": ALTO_N, "camaras": [1, 2],
        "inicio": equipos["A"]["puntos"][0], "inicio_y": 0.0, "equipos": equipos, "ambientes": ambientes, "pisos": pisos, "rampas": rampas,
        "partes": partes, "accesos": accesos, "luces": luces, "npc": npc}
out = os.path.join(os.path.dirname(__file__), "..", "..", "data", "maps", "laboratorio.json")
json.dump(spec, open(out, "w"), separators=(",", ":"), ensure_ascii=False)
encendidas = sum(1 for l in luces if l["on"])
print("partes", len(partes), "· pisos", len(pisos), "· rampas", len(rampas), "· ambientes", len(ambientes), "· accesos", len(accesos),
      "· luces", len(luces), f"({encendidas} encendidas)", "· carteles", sum(1 for p in partes if p["s"] == "cartel"), "->", os.path.abspath(out))
