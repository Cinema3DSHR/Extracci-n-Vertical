"""Genera data/maps/c90.json: la casa CQB de práctica «C90» (cámara cenital 90°). UNA sola descripción para todo:
 * Godot (systems/map/c90_map.gd) levanta de ella las colisiones, los puntos de aparición y los NPC de entrenamiento;
 * Blender (Cinema3DSHR/prerender/c90/escena.py) levanta de ella la geometría realista para el prerender.
Coordenadas del juego en metros: x al este, z al sur (en pantalla «abajo»), y arriba. Las piezas van en `partes`:
  {"s": "box"|"cyl"|"sph", "c": [x, z], "y0": base, "t": [ancho_x, alto_y, fondo_z] (cyl/sph: [diámetro, alto, diámetro]),
   "rot": grados, "m": material, "solid": colisión, "b": bisel}
Uso: python3 tools/c90/layout.py   (desde la raíz del repositorio)"""
import json, math, os, random

random.seed(90)
H = 2.6                                            # alto de paredes (escala real)
TE, TI = 0.30, 0.15                                # grosor exterior / interior
partes = []                                        # todo lo que se dibuja y/o colisiona
pisos = []

def P(s, cx, cz, y0, w, h, d, m, solid=False, rot=0.0, b=0.0, tag=""):
    partes.append({"s": s, "c": [round(cx, 3), round(cz, 3)], "y0": round(y0, 3), "t": [round(w, 3), round(h, 3), round(d, 3)],
                   "rot": rot, "m": m, "solid": solid, "b": b, "tag": tag})

def place(items, x, z, rot=0.0):
    """Coloca partes locales (relativas a un pivote) en el mundo, girando `rot` grados alrededor de la vertical."""
    r = math.radians(rot); cs, sn = math.cos(r), math.sin(r)
    for it in items:
        lx, lz = it["c"]
        it = dict(it)
        it["c"] = [round(x + lx * cs - lz * sn, 3), round(z + lx * sn + lz * cs, 3)]
        it["rot"] = round(it["rot"] + rot, 2)
        partes.append(it)

def L(s, cx, cz, y0, w, h, d, m, solid=False, rot=0.0, b=0.0, tag=""):
    return {"s": s, "c": [cx, cz], "y0": y0, "t": [w, h, d], "rot": rot, "m": m, "solid": solid, "b": b, "tag": tag}

# ------------------------------------------------------------------ paredes con huecos
_n = [0]
puertas = []            ## puertas vivas del juego (systems/interaction/hacienda_door.gd): la hoja cerrada va a lo largo del vano, bisagra en el extremo bajo
def pared(x0, z0, x1, z1, t, huecos=(), mat="pared", h=H):
    _n[0] += 1
    h = h + 0.003 * _n[0]                          # cada pared 3 mm distinta: nunca dos tapas coplanares en las uniones
    """Pared recta (horizontal o vertical). huecos: (desde, hasta, tipo) en la coordenada que varía; tipo: puerta | arco | ventana."""
    horiz = abs(z1 - z0) < 1e-6
    a0, a1 = (x0, x1) if horiz else (z0, z1)
    if a0 > a1: a0, a1 = a1, a0
    fijo = z0 if horiz else x0
    cortes = sorted(huecos, key=lambda g: g[0])
    cur = a0 - (t / 2 if horiz else t / 2)      # las esquinas se cubren con el grosor
    segs = []
    for g in cortes:
        if g[0] > cur: segs.append((cur, g[0]))
        cur = g[1]
    if a1 + t / 2 > cur: segs.append((cur, a1 + t / 2))
    for (s0, s1) in segs:
        c = (s0 + s1) / 2; L_ = s1 - s0
        if horiz: P("box", c, fijo, 0, L_, h, t, mat, True, tag="pared")
        else: P("box", fijo, c, 0, t, h, L_, mat, True, tag="pared")
    for g in cortes:
        c = (g[0] + g[1]) / 2; L_ = g[1] - g[0]
        if g[2] == "ventana":                       # antepecho + vidrio + marco (sin dintel: desde arriba se ve el vidrio)
            if horiz:
                P("box", c, fijo, 0, L_, 0.9, t, mat, True, tag="antepecho")
                P("box", c, fijo, 0.9, L_ - 0.1, 1.2, 0.03, "vidrio", False, tag="vidrio")
                P("box", c, fijo, 0.88, L_, 0.06, t * 0.55, "marco", False, tag="marco")
            else:
                P("box", fijo, c, 0, t, 0.9, L_, mat, True, tag="antepecho")
                P("box", fijo, c, 0.9, 0.03, 1.2, L_ - 0.1, "vidrio", False, tag="vidrio")
                P("box", fijo, c, 0.88, t * 0.55, 0.06, L_, "marco", False, tag="marco")
        elif g[2] == "puerta":                      # hoja abierta 90°, articulada en g[0], hacia el lado g[3] (se ve desde arriba)
            dr = g[3] if len(g) > 3 else 1
            k = len(puertas)
            ext = (fijo in (0, Z1, X1)) if horiz else (fijo in (0, X1))
            # rumbo: 0 = hoja hacia +X (pared horizontal) · −90 = hoja hacia +Z (pared vertical). Abre 90° hacia el lado dr (−90·dr en horizontal, +90·dr en vertical)
            puertas.append({"c": [round(c, 3), fijo] if horiz else [fijo, round(c, 3)], "rumbo": 0 if horiz else -90, "ancho": round(L_, 3), "hojas": 1,
                            "lado": (-dr if horiz else dr), "estado": "cerrada" if (ext or k % 3) else "entreabierta", "angulo": 0 if (ext or k % 3) else 55.0,
                            "material": "madera", "ext": bool(ext)})
            if horiz: P("box", g[0] + 0.02, fijo + dr * L_ / 2, 0, 0.04, 2.05, L_ * 0.96, "puerta", False, tag="puerta")
            else:     P("box", fijo + dr * L_ / 2, g[0] + 0.02, 0, L_ * 0.96, 2.05, 0.04, "puerta", False, tag="puerta")

# ------------------------------------------------------------------ casa 20 × 14
X1, Z1 = 20.0, 14.0
pisos += [
    {"x": -4, "z": -3, "w": 28, "d": 20, "m": "patio"},
    {"x": -1.2, "z": 14.15, "w": 2.4, "d": 0, "m": "patio"},
    {"x": 0, "z": 0, "w": 7, "d": 5, "m": "madera_calida", "n": "Dormitorio NO"},
    {"x": 0, "z": 5, "w": 7, "d": 4, "m": "madera_laminada", "n": "Estudio"},
    {"x": 0, "z": 9, "w": 7, "d": 5, "m": "madera_laminada", "n": "Living"},
    {"x": 7, "z": 0, "w": 6, "d": 8, "m": "parquet", "n": "Salón"},
    {"x": 7, "z": 8, "w": 6, "d": 6, "m": "terrazo", "n": "Recibidor"},
    {"x": 13, "z": 0, "w": 7, "d": 5, "m": "madera_calida", "n": "Dormitorio NE"},
    {"x": 13, "z": 5, "w": 3.5, "d": 3, "m": "baldosa_gris", "n": "Baño"},
    {"x": 16.5, "z": 5, "w": 3.5, "d": 3, "m": "baldosa_gris", "n": "Lavadero"},
    {"x": 13, "z": 8, "w": 7, "d": 6, "m": "baldosa", "n": "Cocina"},
]
pisos = [p for p in pisos if p["d"] > 0]

# exteriores
pared(0, 0, X1, 0, TE, [(2.0, 4.2, "ventana"), (9.2, 10.8, "ventana"), (15.0, 17.2, "ventana")], "pared_ext")
pared(0, Z1, X1, Z1, TE, [(1.8, 4.0, "ventana"), (9.4, 10.6, "puerta", 1), (15.2, 17.6, "ventana")], "pared_ext")
pared(0, 0, 0, Z1, TE, [(1.6, 3.4, "ventana"), (6.2, 7.6, "ventana"), (10.9, 12.0, "puerta", -1)], "pared_ext")
pared(X1, 0, X1, Z1, TE, [(1.4, 3.0, "ventana"), (5.8, 7.2, "ventana"), (9.2, 10.8, "ventana"), (12.0, 13.0, "puerta", -1)], "pared_ext")
# interiores
pared(7, 0, 7, Z1, TI, [(2.2, 3.1, "puerta", 1), (6.2, 7.1, "puerta", 1), (9.5, 12.5, "arco")])
pared(13, 0, 13, Z1, TI, [(1.5, 2.4, "puerta", -1), (5.7, 6.6, "puerta", -1), (10.0, 11.2, "puerta", -1)])
pared(7, 8, 13, 8, TI, [(8.5, 11.5, "arco")])
pared(0, 5, 7, 5, TI, [(5.3, 6.2, "puerta", 1)])
pared(0, 9, 7, 9, TI, [(3.0, 3.9, "puerta", 1)])
pared(13, 5, X1, 5, TI)
pared(13, 8, X1, 8, TI, [(18.0, 18.9, "puerta", 1)])
pared(16.5, 5, 16.5, 8, TI)

# cerco del predio de entrenamiento (1,8 m) alrededor del patio
pared(-3.7, -2.7, 23.7, -2.7, 0.3, mat="pared_ext", h=1.8)
pared(-3.7, 16.7, 23.7, 16.7, 0.3, mat="pared_ext", h=1.8)
pared(-3.7, -2.7, -3.7, 16.7, 0.3, mat="pared_ext", h=1.8)
pared(23.7, -2.7, 23.7, 16.7, 0.3, mat="pared_ext", h=1.8)

# ------------------------------------------------------------------ catálogo de muebles (partes locales; pivote = centro)
def cama(ancho=1.6, largo=2.0, tela="tela_azul"):
    return [L("box", 0, 0, 0.0, ancho, 0.30, largo, "madera_oscura", True, b=0.02),
            L("box", 0, 0.04, 0.30, ancho - 0.06, 0.22, largo - 0.12, "sabana", True, b=0.05),
            L("box", 0, largo / 2 - 0.55, 0.30, ancho - 0.5, 0.26, 0.22, "sabana", False, b=0.08),                 # almohadas
            L("box", 0, -0.18, 0.46, ancho - 0.04, 0.10, largo * 0.55, tela, False, b=0.04),                       # cobertor
            L("box", 0, largo / 2 + 0.04, 0, ancho + 0.1, 1.0, 0.08, "madera_oscura", True, b=0.02)]               # cabecera

def mesita(): return [L("box", 0, 0, 0, 0.45, 0.5, 0.40, "madera_clara", True, b=0.015), L("cyl", 0, 0, 0.5, 0.18, 0.28, 0.18, "lampara", False)]
def placard(w=1.8, d=0.6): return [L("box", 0, 0, 0, w, 2.1, d, "madera_clara", True, b=0.01), L("box", 0, d / 2, 0.2, 0.02, 1.7, 0.02, "metal", False)]
def silla(rot_back=1):
    return [L("box", 0, 0, 0.42, 0.44, 0.05, 0.44, "madera_clara", True, b=0.012), L("box", 0, 0.21 * rot_back, 0.47, 0.44, 0.45, 0.04, "madera_clara", False, b=0.01)] + \
           [L("box", sx * 0.19, sz * 0.19, 0, 0.04, 0.42, 0.04, "madera_oscura", False) for sx in (-1, 1) for sz in (-1, 1)]
def mesa(w, d, h=0.75, mat="madera_clara"):
    return [L("box", 0, 0, h - 0.06, w, 0.06, d, mat, True, b=0.012)] + \
           [L("box", sx * (w / 2 - 0.08), sz * (d / 2 - 0.08), 0, 0.07, h - 0.06, 0.07, "madera_oscura", True) for sx in (-1, 1) for sz in (-1, 1)]
def sofa(w=2.2, d=0.95, mat="tela_gris"):
    return [L("box", 0, 0, 0.0, w, 0.40, d, mat, True, b=0.06), L("box", 0, -d / 2 + 0.11, 0.40, w, 0.45, 0.22, mat, True, b=0.07),
            L("box", -w / 2 + 0.11, 0, 0.40, 0.22, 0.22, d - 0.2, mat, True, b=0.06), L("box", w / 2 - 0.11, 0, 0.40, 0.22, 0.22, d - 0.2, mat, True, b=0.06),
            L("box", -w * 0.22, 0.08, 0.40, w * 0.34, 0.10, d * 0.62, mat, False, b=0.05), L("box", w * 0.22, 0.08, 0.40, w * 0.34, 0.10, d * 0.62, mat, False, b=0.05),
            L("box", -w / 2 + 0.38, -d / 2 + 0.3, 0.45, 0.4, 0.4, 0.12, "cojin", False, rot=12, b=0.05)]
def sillon(mat="cuero"): return sofa(0.95, 0.9, mat)
def planta(h=1.0):
    s = [L("cyl", 0, 0, 0, 0.34, 0.30, 0.34, "maceta", True)]
    for i in range(7):
        a = i * 2.4; r = 0.16 + 0.05 * (i % 3)
        s.append(L("sph", math.cos(a) * r, math.sin(a) * r, 0.30 + 0.12 * i, 0.34 - 0.02 * i, 0.30, 0.34 - 0.02 * i, "hoja", False))
    return s
def alfombra(w, d, mat="alfombra"): return [L("box", 0, 0, 0.0, w, 0.015, d, mat, False)]
def tv_mueble(w=1.6):
    return [L("box", 0, 0, 0, w, 0.5, 0.42, "madera_oscura", True, b=0.01), L("box", 0, 0, 0.5, 1.3, 0.75, 0.05, "pantalla", True, b=0.01)]
def escritorio(): return mesa(1.6, 0.72, 0.75, "madera_oscura") + [L("box", 0.3, -0.05, 0.75, 0.50, 0.02, 0.32, "notebook", False)]
def biblioteca(w=1.4):
    s = [L("box", 0, 0, 0, w, 2.0, 0.35, "madera_clara", True, b=0.01)]
    for i, c in enumerate(["libro_a", "libro_b", "libro_c", "libro_d"]):
        s.append(L("box", -w * 0.3 + i * w * 0.2, 0.0, 2.0, w * 0.17, 0.04, 0.28, c, False))   # tope visible desde arriba
    return s
def barril_billar():                                  # mesa de 8 pies: 2,30 × 1,30 m, paño 2,05 × 1,05 m
    return [L("box", 0, 0, 0.0, 2.3, 0.78, 1.3, "madera_oscura", True, b=0.03), L("box", 0, 0, 0.78, 2.05, 0.03, 1.05, "paño_verde", True),
            L("box", 0, -0.59, 0.80, 2.05, 0.06, 0.10, "madera_oscura", False, b=0.02), L("box", 0, 0.59, 0.80, 2.05, 0.06, 0.10, "madera_oscura", False, b=0.02),
            L("box", -1.1, 0, 0.80, 0.10, 0.06, 1.05, "madera_oscura", False, b=0.02), L("box", 1.1, 0, 0.80, 0.10, 0.06, 1.05, "madera_oscura", False, b=0.02)] + \
           [L("sph", 0.55 + 0.07 * (i % 3), (i // 3 - 1) * 0.06, 0.81, 0.057, 0.057, 0.057, ["bola_a", "bola_b", "bola_c", "bola_d", "bola_e", "bola_f"][i % 6], False) for i in range(8)] + \
           [L("sph", -0.6, 0.1, 0.81, 0.057, 0.057, 0.057, "bola_blanca", False), L("box", -0.2, 0.45, 0.84, 1.5, 0.012, 0.012, "taco", False, rot=6)]
def cocina_l(w, d=0.62): return [L("box", 0, 0, 0, w, 0.88, d, "mueble_cocina", True, b=0.01), L("box", 0, 0, 0.88, w, 0.04, d + 0.04, "mesada", True, b=0.008)]
def heladera(): return [L("box", 0, 0, 0, 0.75, 1.85, 0.72, "acero", True, b=0.02)]
def isla(): return [L("box", 0, 0, 0, 2.0, 0.88, 0.9, "mueble_cocina", True, b=0.01), L("box", 0, 0, 0.88, 2.1, 0.05, 1.0, "mesada", True, b=0.01)]
def taburete(): return [L("cyl", 0, 0, 0.62, 0.36, 0.05, 0.36, "cuero", True), L("cyl", 0, 0, 0, 0.06, 0.62, 0.06, "metal", False)]
def inodoro(): return [L("box", 0, -0.2, 0, 0.38, 0.75, 0.2, "ceramica", True, b=0.03), L("box", 0, 0.08, 0, 0.36, 0.40, 0.50, "ceramica", True, b=0.1)]
def lavabo(): return [L("box", 0, 0, 0, 0.6, 0.85, 0.45, "mueble_cocina", True, b=0.01), L("box", 0, 0, 0.85, 0.6, 0.06, 0.45, "ceramica", True, b=0.03)]
def banera(): return [L("box", 0, 0, 0, 1.7, 0.55, 0.75, "ceramica", True, b=0.07), L("box", 0, 0, 0.5, 1.5, 0.05, 0.55, "agua", False, b=0.05)]
def lavarropas(): return [L("box", 0, 0, 0, 0.6, 0.85, 0.6, "ceramica", True, b=0.02), L("cyl", 0, 0.28, 0.85, 0.42, 0.01, 0.42, "metal", False)]
def banco(w=1.2): return [L("box", 0, 0, 0, w, 0.45, 0.38, "madera_clara", True, b=0.02)]
def perchero(): return [L("cyl", 0, 0, 0, 0.1, 1.7, 0.1, "madera_oscura", True)] + [L("box", math.cos(a) * 0.18, math.sin(a) * 0.18, 1.62, 0.34, 0.03, 0.04, "metal", False, rot=math.degrees(a)) for a in (0, 1.57, 3.14, 4.71)]
def mesa_ratona(): return mesa(1.1, 0.6, 0.42)
def lampara_pie(): return [L("cyl", 0, 0, 0, 0.26, 0.04, 0.26, "metal", True), L("cyl", 0, 0, 0.04, 0.03, 1.4, 0.03, "metal", False), L("cyl", 0, 0, 1.4, 0.38, 0.28, 0.38, "lampara", False)]
def cajon(): return [L("box", 0, 0, 0, 0.6, 0.6, 0.6, "madera_oscura", True, b=0.01)]
def barra_bar(): return [L("box", 0, 0, 0, 1.8, 1.05, 0.5, "madera_oscura", True, b=0.02), L("box", 0, 0, 1.05, 1.9, 0.05, 0.6, "mesada", True, b=0.01)]

# ------------------------------------------------------------------ mobiliario por habitación
# Dormitorio NO (0..7 × 0..5)
place(cama(1.6, 2.0, "tela_azul"), 2.6, 1.15, 0)
place(mesita(), 1.45, 0.35, 0); place(mesita(), 3.75, 0.35, 0)
place(placard(2.0, 0.6), 5.6, 4.62, 180)
place(alfombra(2.4, 1.6, "alfombra"), 2.6, 3.2, 0)
place(planta(), 6.4, 0.5, 0)
# Estudio (0..7 × 5..9)
place(escritorio(), 4.8, 5.75, 0); place(silla(-1), 4.8, 6.35, 180)
place(biblioteca(1.8), 0.4 + 0.18, 7.6, 90); place(biblioteca(1.4), 1.6, 8.7, 0)
place(sillon("tela_gris"), 1.2, 6.2, 90)
place(alfombra(2.6, 1.9, "alfombra"), 3.1, 7.0, 0)
place(lampara_pie(), 0.5, 5.5, 0)
# Living (0..7 × 9..14)
place(sofa(2.4, 1.0, "tela_gris"), 3.4, 12.8, 180)
place(sillon("cuero"), 1.2, 10.5, 270); place(sillon("cuero"), 5.6, 10.5, 90)
place(mesa_ratona(), 3.4, 11.4, 0)
place(alfombra(3.4, 2.4, "alfombra"), 3.4, 11.5, 0)
place(tv_mueble(1.7), 3.4, 9.35, 0)
place(planta(), 6.4, 13.4, 0); place(planta(), 0.5, 9.5, 0); place(lampara_pie(), 0.5, 13.4, 0)
# Salón (7..13 × 0..8)
place(barril_billar(), 10.0, 3.6, 0)
place(barra_bar(), 12.4, 6.4, 90)
place(sofa(2.0, 0.9, "cuero"), 10.0, 0.8, 0)
place(sillon("tela_gris"), 7.7, 6.8, 300)
place(mesa_ratona(), 9.0, 6.6, 0)
place(planta(), 12.4, 0.5, 0); place(planta(), 7.5, 0.5, 0)
for dx in (-1, 1): place(taburete(), 12.55 - 0.0, 5.85 + 0.0 + dx * 0.55, 0)
place(alfombra(3.6, 2.4, "alfombra"), 10.0, 6.4, 0)
# Recibidor (7..13 × 8..14)
place(banco(1.3), 8.1, 13.45, 0); place(perchero(), 7.45, 12.8, 0)
place(cajon(), 12.45, 13.45, 0); place(planta(), 12.4, 12.7, 0)
place(alfombra(2.2, 3.0, "alfombra"), 10.0, 11.4, 0)
place(mesa(1.2, 0.4, 0.8), 10.0, 8.35, 0)
place(sillon("cuero"), 8.0, 10.0, 90)
# Dormitorio NE (13..20 × 0..5)
place(cama(1.4, 2.0, "tela_roja"), 17.0, 1.15, 0)
place(mesita(), 15.9, 0.35, 0); place(mesita(), 18.1, 0.35, 0)
place(placard(1.8, 0.6), 18.9, 3.0, 270)
place(escritorio(), 14.4, 4.4, 0); place(silla(1), 14.4, 3.85, 0)
place(alfombra(2.2, 1.5, "alfombra"), 17.0, 3.0, 0)
place(planta(), 13.5, 0.6, 0)
# Baño (13..16.5 × 5..8)
place(banera(), 15.55, 5.55, 0); place(inodoro(), 13.55, 7.55, 180); place(lavabo(), 15.4, 7.6, 180)
# Lavadero (16.5..20 × 5..8)
place(lavarropas(), 17.1, 5.45, 0); place(lavarropas(), 17.8, 5.45, 0); place(cocina_l(2.4, 0.55), 18.75, 7.65, 180)
# Cocina (13..20 × 8..14)
place(cocina_l(5.6), 16.85, 13.55, 180); place(cocina_l(3.2), 19.55, 11.2, 270)
place(heladera(), 13.7, 8.55, 0)
place(isla(), 16.3, 11.0, 0)
for i in range(3): place(taburete(), 15.5 + i * 0.8, 10.1, 0)
place(mesa(1.2, 0.8, 0.75), 14.3, 12.4, 0)
for sx in (-1, 1): place(silla(1), 14.3 + sx * 0.0, 12.4 + sx * 0.62, 90 if sx > 0 else 270)
# patio exterior
for x in (2.0, 5.5, 14.5, 18.0): place(planta(), x, -1.6, 0)
for z in (4.0, 9.5): place(planta(), -1.7, z, 0)
place(banco(1.8), 19.7 + 1.5, 4.0, 90)
for (x, z) in [(9.0, 16.0), (11.0, 16.0)]: place(cajon(), x, z, 0)

# cocina: hornallas y pileta sobre la mesada sur
for i, (dx, dz) in enumerate([(-0.15, -0.15), (0.15, -0.15), (-0.15, 0.15), (0.15, 0.15)]):
    place([L("cyl", dx, dz, 0.92, 0.22, 0.02, 0.22, "acero", False)], 18.4, 13.55, 0)
place([L("box", 0, 0, 0.92, 0.55, 0.01, 0.4, "ceramica", False), L("cyl", 0, 0.28, 0.92, 0.04, 0.16, 0.04, "metal", False)], 15.2, 13.55, 0)
# setos y canteros del patio
for (x, z, w, d) in [(-2.6, 1.0, 0.8, 5.0), (-2.6, 9.0, 0.8, 5.0), (22.6, 2.0, 0.8, 5.0), (22.6, 10.0, 0.8, 4.0), (4.0, -1.9, 6.0, 0.8), (16.0, -1.9, 6.0, 0.8)]:
    P("box", x, z, 0, w, 0.9, d, "seto", True, b=0.25, tag="seto")
for (x, z) in [(2.5, 15.6), (17.5, 15.6), (21.5, 15.4)]:
    place(cajon(), x, z, 0)

# NPC de entrenamiento (estáticos) y arranque del jugador
npc = [
    {"c": [9.4, 1.4], "yaw": 180, "n": "Salón norte"}, {"c": [11.7, 3.8], "yaw": 270, "n": "Salón este, detrás de la barra"},
    {"c": [3.4, 3.8], "yaw": 90, "n": "Dormitorio NO"}, {"c": [5.4, 7.6], "yaw": 180, "n": "Estudio"},
    {"c": [5.6, 12.2], "yaw": 270, "n": "Living"}, {"c": [17.0, 3.6], "yaw": 270, "n": "Dormitorio NE"},
    {"c": [14.9, 6.9], "yaw": 180, "n": "Baño"}, {"c": [17.6, 6.8], "yaw": 180, "n": "Lavadero"},
    {"c": [17.9, 9.6], "yaw": 180, "n": "Cocina"}, {"c": [9.6, 9.7], "yaw": 0, "n": "Recibidor"},
]
# haces de luz «en el aire» (systems/map/c90_haces.gd): radiales = luz de cada baliza que sale por las puertas abiertas; paralelos = luna por las ventanas
haces = [{"t": "radial", "c": c, "radio": 6.0, "color": [1.0, 0.12, 0.06], "a": 0.22} for c in
         ([3.5, 2.5], [3.5, 11.5], [10.0, 4.0], [10.0, 11.0], [16.5, 2.5], [18.25, 6.5], [16.5, 11.0])]
haces += [{"t": "paralelo", "c": c, "dir": d_, "ancho": 1.1, "largo": 5.0, "abre": 1.4, "color": [0.4, 0.55, 1.0], "a": 0.24}
          for (c, d_) in (([3.1, 0.05], [0, 1]), ([9.5, 0.05], [0, 1]), ([15.5, 0.05], [0, 1]), ([15.9, 13.95], [0, -1]))]
spec = {"nombre": "C90", "alto_pared": H, "rect": [-4.0, -3.0, 28.0, 20.0], "casa": [0, 0, X1, Z1], "inicio": [10.0, 16.2], "inicio_yaw": 0,
        "pisos": pisos, "partes": partes, "puertas": puertas, "haces": haces, "npc": npc}
out = os.path.join(os.path.dirname(__file__), "..", "..", "data", "maps", "c90.json")
json.dump(spec, open(out, "w"), separators=(",", ":"))
print("partes", len(partes), "pisos", len(pisos), "npc", len(npc), "->", os.path.abspath(out))
