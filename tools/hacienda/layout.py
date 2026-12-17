"""Genera data/maps/hacienda.json: «HACIENDA LA ROCA», la instalación grande con mina en la roca (plano del dueño, 14/12/2026).
UNA sola descripción para todo (igual que C90):
 * Godot levanta de ella las colisiones, los puntos de aparición (hasta 4 operadores) y los NPC;
 * Blender (Cinema3DSHR/prerender/hacienda/escena.py) levanta la geometría realista para las fotos y el horneado por caras.
El plano se midió sobre la imagen del dueño (1672 × 941 px) con 25 px = 1 m: el mapa mide 66,9 × 37,6 m.
Coordenadas del juego en metros: x al este, z al sur, y arriba. Piezas en `partes` (mismo formato que C90):
  {"s": "box"|"cyl"|"sph", "c": [x, z], "y0": base, "t": [ancho_x, alto_y, fondo_z], "rot": grados, "m": material, "solid": colisión, "b": bisel}
  "s": "roca" = trozo de 4 × 4 m del macizo de la mina (lo arma escena.py con la función de altura de `mina`); "invis": sólo colisión.
Uso: python3 tools/hacienda/layout.py   (desde la raíz del repositorio)"""
import json, math, os, random, sys
import numpy as np

random.seed(1672)
ANCHO, FONDO = 84.0, 72.0                          # rectángulo del mapa (m). v3 (17/12/2026): +24 m al sur para el GALPÓN DE CANTERA (la casa y la mina siguen en z < 48)
Z_MINA = 48.0                                      # borde sur de la roca / de la casa: de ahí para abajo está el galpón y la playa
PX = 20.0                                          # píxeles de la imagen por metro (v2: 20 px = 1 m, la casa 25 % más grande que el plano medido)
def m(v): return v / PX
H = 2.6
TE, TI = 0.30, 0.15
partes, pisos = [], []

def P(s, cx, cz, y0, w, h, d, mat, solid=False, rot=0.0, b=0.0, tag="", **kw):
    p = {"s": s, "c": [round(cx, 3), round(cz, 3)], "y0": round(y0, 3), "t": [round(w, 3), round(h, 3), round(d, 3)],
         "rot": round(rot, 2), "m": mat, "solid": solid, "b": b, "tag": tag}
    p.update(kw)
    partes.append(p)

def L(s, cx, cz, y0, w, h, d, mat, solid=False, rot=0.0, b=0.0, tag=""):
    return {"s": s, "c": [cx, cz], "y0": y0, "t": [w, h, d], "rot": rot, "m": mat, "solid": solid, "b": b, "tag": tag}

GRUPOS = None                                       # mientras no es None, cada place() es un mueble que el acomodador puede correr o sacar
def place(items, x, z, rot=0.0):
    """Coloca partes locales (pivote = centro) en el mundo, en METROS, girando `rot` grados."""
    if GRUPOS is not None:
        GRUPOS.append([len(partes), len(partes) + len(items), (x, z)])
    r = math.radians(rot); cs, sn = math.cos(r), math.sin(r)
    for it in items:
        lx, lz = it["c"]
        it = dict(it)
        it["c"] = [round(x + lx * cs - lz * sn, 3), round(z + lx * sn + lz * cs, 3)]
        it["rot"] = round(it["rot"] + rot, 2)
        partes.append(it)

def pp(items, xp, yp, rot=0.0):
    """Como place() pero con la posición en PÍXELES de la imagen del dueño."""
    place(items, m(xp), m(yp), rot)

# =========================================================================================== CATÁLOGO (de C90 + nuevos)
def cama(ancho=1.6, largo=2.0, tela="tela_azul"):
    return [L("box", 0, 0, 0.0, ancho, 0.30, largo, "madera_oscura", True, b=0.02),
            L("box", 0, 0.04, 0.30, ancho - 0.06, 0.22, largo - 0.12, "sabana", True, b=0.05),
            L("box", 0, largo / 2 - 0.35, 0.52, ancho - 0.5, 0.14, 0.32, "sabana", False, b=0.06),
            L("box", 0, -0.18, 0.52, ancho - 0.04, 0.08, largo * 0.55, tela, False, b=0.04),
            L("box", 0, largo / 2 + 0.04, 0, ancho + 0.1, 1.05, 0.08, "madera_oscura", True, b=0.02)]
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
        s.append(L("box", -w * 0.3 + i * w * 0.2, 0.0, 2.0, w * 0.17, 0.04, 0.28, c, False))
    return s
def billar():
    return [L("box", 0, 0, 0.0, 2.3, 0.78, 1.3, "madera_oscura", True, b=0.03), L("box", 0, 0, 0.78, 2.05, 0.03, 1.05, "paño_verde", True),
            L("box", 0, -0.59, 0.80, 2.05, 0.06, 0.10, "madera_oscura", False, b=0.02), L("box", 0, 0.59, 0.80, 2.05, 0.06, 0.10, "madera_oscura", False, b=0.02),
            L("box", -1.1, 0, 0.80, 0.10, 0.06, 1.05, "madera_oscura", False, b=0.02), L("box", 1.1, 0, 0.80, 0.10, 0.06, 1.05, "madera_oscura", False, b=0.02)] + \
           [L("sph", 0.55 + 0.07 * (i % 3), (i // 3 - 1) * 0.06, 0.81, 0.057, 0.057, 0.057, ["bola_a", "bola_b", "bola_c", "bola_d", "bola_e", "bola_f"][i % 6], False) for i in range(8)] + \
           [L("sph", -0.6, 0.1, 0.81, 0.057, 0.057, 0.057, "bola_blanca", False), L("box", -0.2, 0.45, 0.84, 1.5, 0.012, 0.012, "taco", False, rot=6)]
def cocina_l(w, d=0.62): return [L("box", 0, 0, 0, w, 0.88, d, "mueble_cocina", True, b=0.01), L("box", 0, 0, 0.88, w, 0.04, d + 0.04, "mesada", True, b=0.008)]
def heladera(): return [L("box", 0, 0, 0, 0.75, 1.85, 0.72, "acero", True, b=0.02)]
def isla(w=2.0): return [L("box", 0, 0, 0, w, 0.88, 0.9, "mueble_cocina", True, b=0.01), L("box", 0, 0, 0.88, w + 0.1, 0.05, 1.0, "mesada", True, b=0.01)]
def taburete(): return [L("cyl", 0, 0, 0.62, 0.36, 0.05, 0.36, "cuero", True), L("cyl", 0, 0, 0, 0.06, 0.62, 0.06, "metal", False)]
def inodoro(): return [L("box", 0, -0.2, 0, 0.38, 0.75, 0.2, "ceramica", True, b=0.03), L("box", 0, 0.08, 0, 0.36, 0.40, 0.50, "ceramica", True, b=0.1)]
def lavabo(): return [L("box", 0, 0, 0, 0.6, 0.85, 0.45, "mueble_cocina", True, b=0.01), L("box", 0, 0, 0.85, 0.6, 0.06, 0.45, "ceramica", True, b=0.03)]
def banera(): return [L("box", 0, 0, 0, 1.7, 0.55, 0.75, "ceramica", True, b=0.07), L("box", 0, 0, 0.5, 1.5, 0.05, 0.55, "agua", False, b=0.05)]
def ducha(): return [L("box", 0, 0, 0, 0.9, 0.06, 0.9, "ceramica", True, b=0.02), L("box", 0.44, 0, 0, 0.03, 2.0, 0.9, "marco", True)]
def lavarropas(): return [L("box", 0, 0, 0, 0.6, 0.85, 0.6, "ceramica", True, b=0.02), L("cyl", 0, 0.28, 0.85, 0.42, 0.01, 0.42, "metal", False)]
def banco(w=1.2, mat="madera_clara"): return [L("box", 0, 0, 0, w, 0.45, 0.38, mat, True, b=0.02)]
def mesa_ratona(): return mesa(1.1, 0.6, 0.42)
def lampara_pie(): return [L("cyl", 0, 0, 0, 0.26, 0.04, 0.26, "metal", True), L("cyl", 0, 0, 0.04, 0.03, 1.4, 0.03, "metal", False), L("cyl", 0, 0, 1.4, 0.38, 0.28, 0.38, "lampara", False)]
def cajon(s=0.6, mat="caja_madera"): return [L("box", 0, 0, 0, s, s, s, mat, True, b=0.01)]
def barra_bar(w=1.8): return [L("box", 0, 0, 0, w, 1.05, 0.5, "madera_oscura", True, b=0.02), L("box", 0, 0, 1.05, w + 0.1, 0.05, 0.6, "mesada", True, b=0.01)]
def estante(w=1.8, d=0.5, h=1.9, mat="metal_pintado"):
    s = [L("box", 0, 0, 0, w, h, d, mat, True, b=0.005)]
    for i in range(3):
        s.append(L("box", -w * 0.3 + i * w * 0.3, 0, h, w * 0.25, 0.22, d * 0.8, ["caja_carton", "caja_madera", "caja_carton"][i], False, b=0.01))
    return s
def locker(n=4):
    return [L("box", (i - (n - 1) / 2) * 0.45, 0, 0, 0.43, 1.9, 0.5, "locker", True, b=0.005) for i in range(n)]
def armero(w=1.6): return [L("box", 0, 0, 0, w, 1.6, 0.35, "madera_oscura", True, b=0.01)] + [L("box", -w / 2 + 0.2 + i * 0.3, 0.05, 1.6, 0.06, 0.04, 0.25, "metal", False) for i in range(5)]
def rack(): return [L("box", 0, 0, 0, 0.6, 2.0, 0.9, "rack", True, b=0.01), L("box", 0, -0.46, 0.3, 0.5, 1.5, 0.02, "led", False)]
def consola(w=2.4): return [L("box", 0, 0, 0, w, 0.78, 0.8, "metal_pintado", True, b=0.01)] + [L("box", -w / 2 + 0.4 + i * 0.8, 0.15, 0.78, 0.6, 0.4, 0.05, "pantalla", False) for i in range(int(w / 0.8))]
def mesa_comedor(w=3.2, d=1.2, sillas=10):
    s = mesa(w, d, 0.76, "madera_oscura")
    per = sillas // 2
    for i in range(per):
        x = -w / 2 + w * (i + 0.5) / per
        s += [dict(it, c=[it["c"][0] + x, it["c"][1] - d / 2 - 0.3]) for it in silla(-1)]
        s += [dict(it, c=[it["c"][0] + x, it["c"][1] + d / 2 + 0.3], rot=180) for it in silla(-1)]
    return s
def escalera(w, largo, desnivel=-1.0, mat="marmol"):
    """Escalera que baja (desnivel < 0) o sube: escalones con baranda. Se ve desde arriba como en la imagen."""
    n = 10; s = []
    for i in range(n):
        top = 0.02 if desnivel < 0 else (i + 1) * desnivel / n
        y0 = (desnivel * (i + 1) / n) if desnivel < 0 else 0.0
        s.append(L("box", 0, -largo / 2 + largo * (i + 0.5) / n, min(y0, 0.0) - 0.0, w, max(abs(top - min(y0, 0)), 0.03), largo / n, mat, False, b=0.005))
    s += [L("box", sx * (w / 2 + 0.06), 0, 0, 0.1, 1.0, largo, "baranda", True) for sx in (-1, 1)]
    return s
def fuente():
    return [L("cyl", 0, 0, 0, 2.0, 0.55, 2.0, "piedra_clara", True), L("cyl", 0, 0, 0.45, 1.75, 0.06, 1.75, "agua", False),
            L("cyl", 0, 0, 0, 0.35, 1.1, 0.35, "piedra_clara", True), L("cyl", 0, 0, 1.1, 0.7, 0.12, 0.7, "piedra_clara", False),
            L("cyl", 0, 0, 1.2, 0.55, 0.04, 0.55, "agua", False)]
def maceta_grande(): return [L("box", 0, 0, 0, 0.8, 0.6, 0.8, "piedra_clara", True, b=0.03)] + [dict(it, y0=it["y0"] + 0.3) for it in planta()[1:]]
def arbol(r=2.2, h=5.0):
    s = [L("cyl", 0, 0, 0, 0.35, h * 0.55, 0.35, "corteza", True)]
    for i in range(9):
        a = i * 2.39; rr = r * (0.25 + 0.12 * (i % 4))
        s.append(L("sph", math.cos(a) * rr, math.sin(a) * rr, h * 0.45 + 0.25 * (i % 3), r * (1.1 - 0.06 * i), r * 0.8, r * (1.1 - 0.06 * i), "follaje", False))
    return s
def arbusto(r=0.8): return [L("sph", 0, 0, 0, r * 2, r * 1.3, r * 2, "follaje", True)]
def auto(mat="pintura_negra", largo=4.7, ancho=1.85):
    return [L("box", 0, 0, 0.18, ancho, 0.72, largo, mat, True, b=0.12),
            L("box", 0, 0.25, 0.86, ancho - 0.18, 0.55, largo * 0.52, mat, True, b=0.12),
            L("box", 0, -0.62 + 0.25, 0.9, ancho - 0.3, 0.46, 0.06, "parabrisas", False, rot=0),
            L("box", 0, 0.25, 1.41, ancho - 0.4, 0.02, largo * 0.4, "parabrisas", False)] + \
           [L("cyl", sx * (ancho / 2 - 0.12), sz * (largo / 2 - 0.75), 0, 0.68, 0.36, 0.68, "goma", False) for sx in (-1, 1) for sz in (-1, 1)]
def camioneta(mat="pintura_verde"):
    return auto(mat, 5.2, 2.0)[:2] + [L("box", 0, 1.2, 0.9, 1.8, 0.35, 2.0, "caja_madera", False, b=0.02)] + auto(mat, 5.2, 2.0)[4:]
def vagoneta(mat="oxido"):
    return [L("box", 0, 0, 0.25, 0.95, 0.75, 1.4, mat, True, b=0.03), L("box", 0, 0, 0.9, 0.8, 0.12, 1.25, "mineral", False, b=0.04)] + \
           [L("cyl", sx * 0.42, sz * 0.45, 0, 0.32, 0.12, 0.32, "riel", False) for sx in (-1, 1) for sz in (-1, 1)]
def barril(mat="oxido"): return [L("cyl", 0, 0, 0, 0.6, 0.9, 0.6, mat, True)]
def roca_suelta(s=1.0): return [L("sph", 0, 0, -0.1 * s, 1.4 * s, 0.9 * s, 1.1 * s, "roca", True, rot=random.random() * 180)]
def farol(): return [L("cyl", 0, 0, 0, 0.08, 2.1, 0.08, "madera_mina", False), L("box", 0, 0, 2.0, 0.22, 0.28, 0.22, "lampara", False)]


# ---- casa ABANDONADA (v2): muebles volcados, escombros, manchas, colchones, bolsas de arena (coberturas puestas A PROPÓSITO)
def silla_caida(mat="madera_clara"):
    """Silla tirada de espaldas: respaldo en el piso, asiento parado, patas hacia un costado."""
    return [L("box", 0, 0, 0.0, 0.44, 0.04, 0.46, mat, False, b=0.01), L("box", 0, -0.21, 0.04, 0.44, 0.44, 0.04, mat, True, b=0.01)] + \
           [L("box", sx * 0.19, -0.02, 0.24, 0.04, 0.04, 0.42, "madera_oscura", False) for sx in (-1, 1)]
def mesa_volcada(w=1.6, mat="madera_oscura"):
    """Mesa de costado (tapa parada): cobertura a propósito para el combate por equipos."""
    s = [L("box", 0, 0, 0, w, 0.76, 0.06, mat, True, b=0.01)]
    s += [L("box", sx * (w / 2 - 0.1), 0.36, 0.65, 0.07, 0.07, 0.68, "madera_oscura", False) for sx in (-1, 1)]
    s += [L("box", sx * (w / 2 - 0.1), 0.36, 0.06, 0.07, 0.07, 0.68, "madera_oscura", False) for sx in (-1, 1)]
    for it in s: it["a_proposito"] = True
    return s
def bolsas_arena(w=2.4, h=0.9):
    """Parapeto de bolsas de arena (cobertura a propósito)."""
    s = []
    filas = int(h / 0.18)
    for f in range(filas):
        n = int(w / 0.55)
        for k in range(n):
            x = -w / 2 + (k + 0.5 + (0.5 if f % 2 else 0)) * (w / (n + 0.5))
            s.append(L("box", x, 0, f * 0.18, 0.56, 0.19, 0.36, "arpillera", f == 0, rot=random.uniform(-6, 6), b=0.06))
    s.append(L("box", 0, 0, 0, w, h, 0.36, "arpillera", True, tag="cobertura"))
    s[-1]["invis"] = True
    for it in s: it["a_proposito"] = True
    return s
def escombros(r=1.2, n=10, mats=("madera_mina", "yeso_caido", "madera_oscura")):
    """Escombros chatos en el piso (no traban: a ras del suelo)."""
    s = []
    for k in range(n):
        a = random.uniform(0, 2 * math.pi); d = r * math.sqrt(random.random())
        w, dd = random.uniform(0.15, 0.9), random.uniform(0.06, 0.25)
        s.append(L("box", math.cos(a) * d, math.sin(a) * d, 0.0, w, random.uniform(0.015, 0.06), dd, random.choice(mats), False, rot=random.uniform(0, 180)))
    return s
def papeles(r=1.0, n=8):
    return [L("box", random.uniform(-r, r), random.uniform(-r, r), 0.0, 0.21, 0.004, 0.297, "papel", False, rot=random.uniform(0, 180)) for _ in range(n)]
def mancha(w=1.2, d=0.8, mat="mancha"):
    return [L("cyl", 0, 0, 0.0, w, 0.003, d, mat, False)]
def colchon(): return [L("box", 0, 0, 0, 0.9, 0.18, 1.9, "sabana_sucia", False, rot=random.uniform(-15, 15), b=0.05)]
def cuadro_caido(): return [L("box", 0, 0, 0.0, 0.7, 0.03, 0.5, "marco", False, rot=random.uniform(0, 90))]
def auto_quemado(largo=4.6, ancho=1.8):
    s = auto("quemado", largo, ancho)
    return [dict(it, m=("quemado" if it["m"] in ("parabrisas", "goma") else it["m"])) for it in s if it["m"] != "parabrisas"]
def neumatico(): return [L("cyl", 0, 0, 0, 0.68, 0.22, 0.68, "goma", False)]
def tacho_fuego():
    """Tambor con fuego (en el estilo «fuego» escena.py le pone la llama y la luz)."""
    return [L("cyl", 0, 0, 0, 0.6, 0.9, 0.6, "oxido", True, tag="fogata"), L("cyl", 0, 0, 0.88, 0.5, 0.04, 0.5, "brasas", False, tag="fogata")]
def araña_caida():
    """Araña de techo caída en el piso con vidrios alrededor."""
    s = [L("cyl", 0, 0, 0, 1.3, 0.25, 1.3, "metal_oscuro", False), L("cyl", 0, 0, 0.25, 0.08, 0.6, 0.08, "metal_oscuro", False, rot=0)]
    s += [L("box", random.uniform(-1.4, 1.4), random.uniform(-1.4, 1.4), 0.0, 0.08, 0.005, 0.05, "vidrio_roto", False, rot=random.uniform(0, 180)) for _ in range(20)]
    return s
def planta_seca(): return [L("cyl", 0, 0, 0, 0.34, 0.30, 0.34, "maceta", True), L("sph", 0, 0, 0.30, 0.3, 0.25, 0.3, "hoja_seca", False)]

# =========================================================================================== CASA: habitaciones (píxeles)
# Cada habitación: (nombre, material del piso, [rectángulos en px]). Las paredes salen SOLAS de los bordes entre habitaciones distintas o con el
# exterior (exteriores 0,30 m, interiores 0,15 m); después se abren puertas, arcos y ventanas.
# v2 (15/12/2026): se fusionaron las habitaciones angostas (vestuario, servicio, escalera de servicio, depósitos, baño norte y las tiras
# de 1–1,5 m) porque «el operador entra directo y sale»: ahora ningún ambiente mide menos de 2,2 m de lado (pasillos 1,8 m) — lo controla el validador.
ROOMS = [
    ("Garaje", "hormigon", [(95, 150, 315, 320)]),
    ("Estudio norte", "madera_laminada", [(315, 150, 485, 230)]),
    ("Living", "parquet", [(315, 230, 485, 405)]),
    ("Pasillo oeste", "terrazo", [(205, 320, 315, 515)]),
    ("Dormitorio O1", "madera_calida", [(95, 320, 205, 410)]),
    ("Dormitorio O2", "madera_calida", [(95, 410, 205, 515)]),
    ("Baño A", "baldosa_gris", [(315, 405, 385, 470)]),
    ("Baño B", "baldosa_gris", [(385, 405, 485, 470)]),
    ("Corredor sur-oeste", "terrazo", [(315, 470, 485, 515)]),
    ("Sala de TV", "madera_laminada", [(95, 515, 235, 700)]),
    ("Billar", "madera_calida", [(235, 515, 345, 700)]),
    ("Antesala", "terrazo", [(345, 515, 485, 575)]),
    ("Dormitorio S1", "madera_calida", [(345, 575, 485, 700)]),
    ("Comedor", "parquet", [(485, 185, 685, 330)]),
    ("Despensa", "baldosa", [(685, 185, 740, 330)]),
    ("Gran salón", "marmol", [(485, 330, 740, 550)]),
    ("Baño central", "baldosa_gris", [(485, 550, 540, 715)]),
    ("Cocina", "baldosa", [(540, 550, 645, 715)]),
    ("Entrada sur", "terrazo", [(645, 550, 695, 715)]),
    ("Lavadero", "baldosa_gris", [(695, 550, 740, 715)]),
    ("Pasillo este", "terrazo", [(740, 260, 790, 520), (740, 520, 1020, 575)]),
    ("Dormitorio principal", "madera_calida", [(740, 575, 870, 700)]),
    ("Dormitorio S3", "madera_calida", [(870, 575, 1020, 720)]),
    ("Oficina norte", "madera_laminada", [(705, 92, 875, 150)]),
    ("Dormitorio E1", "madera_calida", [(740, 150, 875, 260)]),
    ("Baño este", "baldosa_gris", [(875, 150, 935, 225)]),
    ("Dormitorio NE", "madera_calida", [(935, 125, 1085, 225)]),
    ("Corredor NE", "terrazo", [(875, 225, 1035, 262)]),
    ("Estar este", "madera_laminada", [(790, 262, 920, 380)]),
    ("Spa", "baldosa", [(920, 262, 1035, 380)]),
    ("Sala de radio", "hormigon_pintado", [(1035, 225, 1145, 315)]),
    ("Biblioteca", "parquet", [(790, 380, 890, 520)]),
    ("Sala de reuniones", "piedra_piso", [(890, 380, 1085, 520)]),
    ("Antecámara de la mina", "hormigon", [(1085, 365, 1145, 470)]),
    ("Sala de control", "hormigon_pintado", [(1085, 470, 1145, 520), (1020, 520, 1145, 575)]),
]
# puertas / arcos: (x_px, y_px, orientación de la PARED 'h'|'v', ancho_m, tipo, lado de apertura ±1). Comunes ≥ 1,0 m; exteriores 1,2 m; entrada doble 2,0 m.
DOORS = [
    (210, 150, "h", 3.0, "arco", 1),                                                      # portón del garaje (abierto)
    (315, 190, "v", 1.0, "puerta", 1), (260, 320, "h", 1.0, "puerta", 1),
    (412, 150, "h", 1.2, "puerta", -1), (400, 230, "h", 1.6, "arco", 1), (485, 207, "v", 1.0, "puerta", 1),
    (485, 368, "v", 2.4, "arco", 1), (315, 365, "v", 1.2, "arco", 1),
    (205, 365, "v", 1.0, "puerta", -1), (205, 462, "v", 1.0, "puerta", -1), (315, 437, "v", 1.0, "puerta", 1),
    (315, 492, "v", 1.2, "arco", 1), (220, 515, "h", 1.0, "puerta", 1), (290, 515, "h", 1.0, "puerta", 1),
    (435, 470, "h", 1.0, "puerta", -1), (420, 515, "h", 1.4, "arco", 1), (485, 492, "v", 1.2, "arco", 1),
    (235, 612, "v", 1.8, "arco", 1), (95, 532, "v", 1.2, "puerta", -1), (345, 545, "v", 1.0, "puerta", 1),
    (415, 575, "h", 1.0, "puerta", 1), (485, 530, "v", 1.0, "puerta", 1),
    (585, 185, "h", 1.8, "puerta2", -1), (597, 330, "h", 2.4, "arco", 1), (685, 255, "v", 1.0, "puerta", 1),
    (712, 330, "h", 1.0, "puerta", 1), (740, 300, "v", 1.0, "puerta", -1),
    (740, 445, "v", 2.4, "arco", 1), (512, 550, "h", 1.0, "puerta", 1), (590, 550, "h", 1.6, "arco", 1),
    (670, 550, "h", 1.6, "arco", 1), (717, 550, "h", 1.0, "puerta", 1),
    (670, 715, "h", 2.0, "puerta2", -1),                                                  # ENTRADA PRINCIPAL (sur), doble
    (695, 640, "v", 1.0, "puerta", 1), (645, 640, "v", 1.0, "puerta", -1),
    (800, 575, "h", 1.0, "puerta", 1), (940, 575, "h", 1.0, "puerta", 1), (1020, 547, "v", 1.2, "arco", 1),
    (790, 430, "v", 1.0, "puerta", 1), (790, 340, "v", 1.6, "arco", 1), (765, 260, "h", 1.0, "puerta", -1),
    (890, 450, "v", 1.2, "arco", 1), (950, 520, "h", 1.2, "puerta", 1), (855, 380, "h", 1.4, "arco", 1),
    (897, 262, "h", 1.0, "puerta", -1), (920, 340, "v", 1.0, "puerta", 1),
    (905, 225, "h", 1.0, "puerta", -1), (985, 225, "h", 1.0, "puerta", -1), (1035, 243, "v", 1.0, "puerta", 1),
    (980, 262, "h", 1.0, "puerta", 1), (875, 242, "v", 1.0, "puerta", 1),
    (1085, 420, "v", 1.2, "puerta", 1), (1115, 470, "h", 1.0, "puerta", 1), (980, 380, "h", 1.0, "puerta", 1),
    (790, 150, "h", 1.0, "puerta", 1), (757, 92, "h", 1.2, "puerta", -1),

    (1145, 435, "v", 1.6, "puerta_acero", 1),                                             # salida a la MINA
]
CW = 5                                                  # celda de la grilla de habitaciones: 5 px = 0,2 m
NX, NY = 1675 // CW, 945 // CW
grid = [[0] * NX for _ in range(NY)]
for k, (n, fm, rects) in enumerate(ROOMS, start=1):
    for (x0, y0, x1, y1) in rects:
        for j in range(y0 // CW, y1 // CW):
            for i in range(x0 // CW, x1 // CW):
                grid[j][i] = k
        pisos.append({"x": m(x0), "z": m(y0), "w": m(x1 - x0), "d": m(y1 - y0), "m": fm, "n": n, "y": 0.0})

_n = [0]
def pared(horiz, fijo, a0, a1, t, huecos, mat="pared", h=H):
    """Pared recta (en metros). huecos: (desde, hasta, tipo, lado). tipo: puerta | puerta2 | puerta_acero | arco | ventana."""
    _n[0] += 1
    h = h + 0.003 * (_n[0] % 40)
    cortes = sorted([g for g in huecos if g[1] > a0 and g[0] < a1], key=lambda g: g[0])
    cur = a0 - t / 2; segs = []
    for g in cortes:
        if g[0] > cur: segs.append((cur, g[0]))
        cur = max(cur, g[1])
    if a1 + t / 2 > cur: segs.append((cur, a1 + t / 2))
    for (s0, s1) in segs:
        c = (s0 + s1) / 2; L_ = s1 - s0
        if L_ < 0.02: continue
        if horiz: P("box", c, fijo, 0, L_, h, t, mat, True, tag="pared")
        else: P("box", fijo, c, 0, t, h, L_, mat, True, tag="pared")
    for g in cortes:
        c = (g[0] + g[1]) / 2; L_ = g[1] - g[0]; tipo = g[2]
        # dintel sobre puertas y arcos (2,1 m): desde la cámara inclinada se ve la pared continua
        if tipo != "ventana":
            if horiz: P("box", c, fijo, 2.12, L_, h - 2.12, t, mat, False, tag="dintel")
            else: P("box", fijo, c, 2.12, t, h - 2.12, L_, mat, False, tag="dintel")
        if tipo == "ventana":
            if horiz:
                P("box", c, fijo, 0, L_, 0.9, t, mat, True, tag="antepecho")
                P("box", c, fijo, 0.9, L_ - 0.1, 1.2, 0.03, "vidrio", False, tag="vidrio")
                P("box", c, fijo, 0.88, L_, 0.06, t * 0.6, "marco", False, tag="marco")
                P("box", c, fijo, 2.1, L_, h - 2.1, t, mat, False, tag="dintel")
                if random.random() < 0.4:
                    for q in range(3): P("box", c, fijo + 0.05, 1.0 + q * 0.38, L_ + 0.25, 0.16, 0.035, "tabla", False, rot=random.uniform(-7, 7), tag="tapiado")
            else:
                P("box", fijo, c, 0, t, 0.9, L_, mat, True, tag="antepecho")
                P("box", fijo, c, 0.9, 0.03, 1.2, L_ - 0.1, "vidrio", False, tag="vidrio")
                P("box", fijo, c, 0.88, t * 0.6, 0.06, L_, "marco", False, tag="marco")
                P("box", fijo, c, 2.1, t, h - 2.1, L_, mat, False, tag="dintel")
                if random.random() < 0.4:
                    for q in range(3): P("box", fijo + 0.05, c, 1.0 + q * 0.38, 0.035, 0.16, L_ + 0.25, "tabla", False, rot=random.uniform(-7, 7), tag="tapiado")
        elif tipo in ("puerta", "puerta_acero", "puerta2"):
            dr = g[3]; mt = "acero_puerta" if tipo == "puerta_acero" else "puerta"
            hojas = [(g[0], L_)] if tipo != "puerta2" else [(g[0], L_ / 2), (g[1] - 0.04, -L_ / 2)]
            for (piv, LL) in hojas:
                LA = abs(LL)
                if horiz: P("box", piv + 0.02, fijo + dr * LA / 2, 0, 0.045, 2.05, LA * 0.96, mt, False, tag="puerta")
                else:     P("box", fijo + dr * LA / 2, piv + 0.02, 0, LA * 0.96, 2.05, 0.045, mt, False, tag="puerta")
            if horiz:
                for e in (g[0], g[1]): P("box", e, fijo, 0, 0.06, 2.12, t + 0.04, "marco", False, tag="marco")
            else:
                for e in (g[0], g[1]): P("box", fijo, e, 0, t + 0.04, 2.12, 0.06, "marco", False, tag="marco")

def room_of(i, j):
    return grid[j][i] if 0 <= j < NY and 0 <= i < NX else 0
SIN_VENTANA = {"Garaje", "Vestuario", "Depósito oeste", "Depósito este", "Despensa", "Antecámara de la mina", "Sala de control", "Escalera de servicio", "Sala de radio"}
segs = []                                    # (horiz, fijo_m, a0_m, a1_m, exterior, nombres)
for j in range(1, NY):                       # bordes horizontales
    run = None
    for i in range(NX + 1):
        a, b = room_of(i, j - 1), room_of(i, j)
        key = (min(a, b), max(a, b)) if (i < NX and a != b) else None
        if run and key == run[0]:
            continue
        if run:
            segs.append((True, j * CW, run[1] * CW, i * CW, 0 in run[0], run[0]))
        run = (key, i) if key else None
for i in range(1, NX):                       # bordes verticales
    run = None
    for j in range(NY + 1):
        a, b = room_of(i - 1, j), room_of(i, j)
        key = (min(a, b), max(a, b)) if (j < NY and a != b) else None
        if run and key == run[0]:
            continue
        if run:
            segs.append((False, i * CW, run[1] * CW, j * CW, 0 in run[0], run[0]))
        run = (key, j) if key else None
# las corridas de un mismo borde con distinto par de habitaciones se juntan en una sola pared (mismo tipo)
merged = []
for s in sorted(segs, key=lambda s: (s[0], s[1], s[2])):
    if merged and merged[-1][0] == s[0] and merged[-1][1] == s[1] and merged[-1][4] == s[4] and abs(merged[-1][3] - s[2]) < 1e-6:
        merged[-1] = (s[0], s[1], merged[-1][2], s[3], s[4], merged[-1][5] + s[5])
    else:
        merged.append(s)
n_ext = n_int = 0
ACCESOS = []
for (horiz, fijo, a0, a1, ext, ids) in merged:
    huecos = []
    for (dx, dy, ori, w, tipo, dr) in DOORS:
        if (ori == "h") != horiz:
            continue
        fij_d, pos = (dy, dx) if horiz else (dx, dy)
        if abs(fij_d - fijo) <= 6 and a0 - 2 <= pos <= a1 + 2:
            huecos.append((m(pos) - w / 2, m(pos) + w / 2, tipo, dr))
            ACCESOS.append({"c": [round(m(dx), 3), round(m(dy), 3)], "ori": ori, "w": w, "tipo": tipo, "lado": dr, "ext": bool(ext)})
    if ext:
        names = {ROOMS[k - 1][0] for k in ids if k}
        Lm = m(a1 - a0)
        if not (names & SIN_VENTANA) and Lm >= 2.6:
            k = max(1, int(Lm // 3.6))
            for q in range(k):
                c = m(a0) + Lm * (q + 0.5) / k
                ww = 1.5 if "Baño" not in " ".join(names) else 0.8
                if all(c + ww / 2 + 0.3 < h0 or c - ww / 2 - 0.3 > h1 for (h0, h1, _, _) in huecos):
                    huecos.append((c - ww / 2, c + ww / 2, "ventana", 1))
        n_ext += 1
    else:
        n_int += 1
    pared(horiz, m(fijo), m(a0), m(a1), TE if ext else TI, huecos, "pared_ext" if ext else "pared")

# zócalo de piedra alrededor de la casa (como en la imagen: base gris sobre la tierra)
for (horiz, fijo, a0, a1, ext, ids) in merged:
    if ext:
        if horiz: P("box", m((a0 + a1) / 2), m(fijo), -0.02, m(a1 - a0) + 0.44, 0.32, 0.44, "piedra_zocalo", False, tag="zocalo")
        else:     P("box", m(fijo), m((a0 + a1) / 2), -0.02, 0.44, 0.32, m(a1 - a0) + 0.44, "piedra_zocalo", False, tag="zocalo")

# =========================================================================================== EXTERIOR
pisos.insert(0, {"x": 0, "z": 0, "w": ANCHO, "d": FONDO, "m": "tierra", "y": -0.05})
for (x0, y0, x1, y1, mt) in [(100, 30, 335, 150, "grava"),            # explanada de autos norte
                             (510, 62, 685, 185, "adoquin"),           # patio de la fuente
                             (345, 92, 480, 150, "deck"),              # terraza norte
                             (40, 405, 95, 550, "deck"),               # galería oeste
                             (60, 700, 1030, 745, "vereda"),           # vereda sur
                             (375, 745, 660, 870, "adoquin"),          # jardín de entrada sur
                             (1030, 550, 1150, 600, "vereda"),
                             (1110, 225, 1150, 365, "vereda")]:
    pisos.append({"x": m(x0), "z": m(y0), "w": m(x1 - x0), "d": m(y1 - y0), "m": mt, "y": -0.025})

def muro(x0, y0, x1, y1, h=1.0, t=0.35, mat="piedra_muro", huecos=()):
    horiz = abs(y1 - y0) < 1e-6
    if horiz: pared(True, m(y0), m(min(x0, x1)), m(max(x0, x1)), t, [(m(a) - w / 2, m(a) + w / 2, "arco_bajo", 1) for (a, w) in huecos], mat, h)
    else:     pared(False, m(x0), m(min(y0, y1)), m(max(y0, y1)), t, [(m(a) - w / 2, m(a) + w / 2, "arco_bajo", 1) for (a, w) in huecos], mat, h)
# muros bajos: patio de la fuente (portón al norte), terraza norte, galería oeste, jardín sur
muro(510, 62, 685, 62, 1.1, huecos=[(597, 1.8)]); muro(510, 62, 510, 185, 1.1); muro(685, 62, 685, 185, 1.1)
muro(345, 92, 480, 92, 1.0, 0.25, "madera_oscura"); muro(345, 92, 345, 150, 1.0, 0.25, "madera_oscura")
muro(40, 405, 40, 550, 1.0, 0.25, "madera_oscura"); muro(40, 550, 95, 550, 1.0, 0.25, "madera_oscura", huecos=[(68, 1.0)])
muro(375, 745, 375, 870, 1.2); muro(375, 870, 610, 870, 1.2); muro(660, 745, 660, 870, 1.2)
P("box", m(507), m(778), 0, m(200), 0.45, m(75), "cantero", True, b=0.03, tag="cantero")     # cantero del jardín sur
# quita los dinteles de los portones de los muros bajos (los muros son más bajos que 2,1 m)
partes[:] = [p for p in partes if not (p["tag"] == "dintel" and p["y0"] >= p["y0"] and p["t"][1] < 0)]

# =========================================================================================== MUEBLES (posiciones en px de la imagen)
GRUPOS = []
# v2: menos muebles (el dueño: «muchas cosas en poco espacio») y la casa ABANDONADA: muebles volcados, escombros, papeles, manchas, colchones.
# Las coberturas puestas a propósito (mesas volcadas, bolsas de arena) llevan "a_proposito": el acomodador no las mueve, pero el validador
# igual exige que no cierren un paso. Nada de plantas adentro (sólo alguna maceta seca).
# Garaje (con armería al fondo)
pp(auto("pintura_gris"), 190, 235, 0); pp(locker(4), 295, 160, 0); pp(armero(2.4), 300, 290, 90); pp(neumatico(), 120, 300); pp(neumatico(), 135, 290)
pp(cajon(0.8, "caja_militar"), 115, 175); pp(escombros(1.2, 8), 250, 220); pp(mancha(1.6, 1.0, "mancha_aceite"), 200, 280)
# Estudio norte
pp(escritorio(), 450, 170); pp(silla_caida(), 430, 200); pp(biblioteca(1.4), 345, 160); pp(papeles(1.4, 14), 400, 195); pp(cuadro_caido(), 370, 215)
# Living
pp(sofa(2.6, 1.0, "tela_gris"), 395, 255, 0); pp(mesa_volcada(1.6), 400, 330, 0); pp(sillon("tela_gris"), 340, 300, 70)
pp(alfombra(4.0, 2.8, "alfombra"), 400, 300); pp(escombros(1.6, 12), 450, 380); pp(mancha(1.4, 0.9), 360, 365); pp(papeles(1.0, 6), 420, 300)
# Dormitorios oeste
pp(cama(1.6, 2.0, "sabana_sucia"), 150, 340, 180); pp(placard(1.8), 150, 403, 0); pp(cuadro_caido(), 120, 380)
pp(colchon(), 140, 470); pp(placard(1.6, 0.55), 195, 470, 90); pp(escombros(0.8, 6), 120, 500)
# Baños
pp(inodoro(), 330, 460, 0); pp(lavabo(), 365, 412, 180); pp(banera(), 435, 420, 0); pp(inodoro(), 470, 460, 0); pp(mancha(0.9, 0.6, "mancha_agua"), 420, 450)
# Pasillo oeste y corredor
pp(escombros(1.0, 8), 260, 420); pp(papeles(1.2, 8), 400, 492); pp(mancha(2.2, 0.7), 260, 480)
# Sala de TV
pp(sofa(2.6, 1.0, "cuero"), 165, 690, 180); pp(tv_mueble(1.8), 228, 640, 270); pp(alfombra(3.2, 2.2, "alfombra_roja"), 160, 625)
pp(colchon(), 130, 575); pp(escombros(1.2, 10), 180, 560); pp(silla_caida("cuero"), 115, 640)
# Billar
pp(billar(), 290, 625, 90); pp(barra_bar(2.0), 290, 528); pp(silla_caida(), 255, 690); pp(papeles(0.8, 5), 320, 560)
# Antesala y dormitorio S1
pp(escombros(0.9, 6), 415, 545); pp(cama(1.8, 2.1, "sabana_sucia"), 415, 660, 180); pp(placard(2.0), 360, 620, 90); pp(mancha(1.2, 1.0), 450, 610)
# Comedor: la mesa larga con sillas tiradas
pp(alfombra(6.0, 3.6, "alfombra_roja"), 597, 262); pp(mesa(3.4, 1.2, 0.76, "madera_oscura"), 597, 258)
for (xm, ym) in [(560, 225), (600, 222), (640, 290), (530, 300), (665, 230)]: pp(silla_caida(), xm, ym, random.uniform(0, 360))
pp(placard(1.8, 0.5), 675, 260, 270); pp(escombros(1.0, 6), 510, 200)
pp(heladera(), 700, 200); pp(estante(2.0, 0.5), 728, 280, 90); pp(cajon(0.6), 700, 315); pp(papeles(0.8, 6), 710, 240)
# Gran salón: la araña caída en el centro, bancos volcados y un parapeto de bolsas de arena (posición de combate puesta a propósito)
for (xm, ym) in [(525, 445), (697, 445)]:
    pp([L("cyl", 0, 0, 0.0, 2.2, 0.006, 2.2, "marmol_oscuro"), L("cyl", 0, 0, 0.0, 1.5, 0.009, 1.5, "marmol")], xm, ym)
pp(araña_caida(), 612, 440); pp(bolsas_arena(2.8, 0.9), 612, 375, 0); pp(mesa_volcada(1.8), 612, 512, 180)
pp(escombros(2.4, 18, ("yeso_caido", "yeso_caido", "madera_oscura")), 560, 470); pp(papeles(2.0, 14), 660, 400); pp(mancha(2.0, 1.4), 700, 510)
# Baño central, cocina, entrada, lavadero
pp(inodoro(), 512, 700, 0); pp(lavabo(), 512, 565, 180)
pp(cocina_l(4.0), 552, 645, 90); pp(isla(2.0), 600, 640, 90); pp(heladera(), 630, 565); pp(escombros(0.8, 6), 615, 700); pp(mancha(1.0, 0.8, "mancha_aceite"), 585, 600)
pp(papeles(0.8, 6), 670, 640); pp(lavarropas(), 710, 565); pp(lavarropas(), 728, 565); pp(estante(1.4, 0.45), 715, 705)
# Pasillo este
pp(escombros(1.4, 10), 765, 420); pp(papeles(1.4, 10), 880, 548); pp(mancha(1.8, 0.7), 960, 548); pp(cuadro_caido(), 765, 300)
# Dormitorios sur-este
pp(cama(1.8, 2.1, "sabana_sucia"), 805, 650, 180); pp(alfombra(3.0, 2.4, "alfombra"), 805, 640); pp(placard(2.0), 860, 620, 270); pp(silla_caida(), 760, 600)
pp(colchon(), 975, 665); pp(placard(1.8), 880, 650, 90); pp(escritorio(), 960, 595); pp(escombros(1.0, 8), 1000, 690)
# Oficina norte, dormitorio E1, baño este, dormitorio NE
pp(escritorio(), 760, 115); pp(biblioteca(1.4), 850, 105); pp(papeles(1.4, 16), 800, 125); pp(silla_caida(), 735, 130)
pp(cama(1.6, 2.0, "sabana_sucia"), 820, 215, 90); pp(placard(2.0), 760, 235, 90); pp(mancha(1.0, 0.8), 790, 180)
pp(inodoro(), 925, 160, 270); pp(lavabo(), 890, 160, 180)
pp(cama(1.8, 2.1, "sabana_sucia"), 1040, 170, 270); pp(sillon("cuero"), 960, 150, 90); pp(escombros(0.9, 6), 990, 200)
# Corredor NE, estar este, spa, sala de radio
pp(papeles(1.2, 8), 950, 243); pp(sofa(2.0, 0.9, "tela_gris"), 835, 280, 0); pp(mesa_volcada(1.2), 860, 352, 0); pp(escombros(1.0, 8), 820, 280)
pp(banera(), 975, 320); pp(inodoro(), 1025, 360, 270); pp(mancha(1.0, 0.7, "mancha_agua"), 960, 355)
pp(consola(2.4), 1090, 240); pp(rack(), 1135, 290, 270); pp(silla_caida(), 1070, 285); pp(papeles(1.0, 10), 1080, 270)
# Biblioteca, reuniones, antecámara, control
pp(biblioteca(1.4), 820, 392); pp(biblioteca(1.4), 800, 470, 90); pp(papeles(1.6, 20), 840, 450); pp(mesa(1.4, 1.0, 0.76, "madera_oscura"), 850, 430)
pp(mesa(3.0, 1.1, 0.76, "madera_oscura"), 960, 450, 90); pp(silla_caida(), 920, 420); pp(silla_caida(), 1000, 480); pp(bolsas_arena(2.4, 0.9), 1040, 420, 90)
pp(armero(1.8), 1135, 400, 270); pp(cajon(0.8, "caja_militar"), 1100, 450); pp(escombros(0.8, 6), 1110, 380)
pp(consola(3.0), 1130, 500, 270); pp(rack(), 1040, 535, 0); pp(papeles(1.0, 8), 1080, 550)
# Terraza norte, galería oeste, patio de la fuente (fuente seca, macetas muertas)
pp(mesa_comedor(1.8, 0.9, 4), 410, 120); pp(planta_seca(), 355, 100)
pp(mesa_comedor(1.0, 0.8, 2), 68, 470, 90)
pp(fuente(), 597, 128)
for (xm, ym) in [(525, 78), (670, 78), (525, 170), (670, 170)]: pp(planta_seca(), xm, ym)
# Jardín de entrada sur: arbustos secos en el cantero y dos árboles afuera
for (xm, ym, r) in [(430, 778, 1.0), (520, 785, 1.1), (590, 790, 0.9)]: pp(arbusto(r), xm, ym)
pp(arbol(2.0, 4.6), 455, 840); pp(arbol(1.8, 4.2), 560, 840)
# Afuera: autos quemados, camioneta, cajas, tambores con fuego, neumáticos
pp(auto_quemado(), 215, 95, 35); pp(auto_quemado(4.9, 1.9), 205, 825, -30); pp(camioneta("pintura_verde"), 305, 860, 100)
for (xm, ym, s_) in [(245, 800, 0.8), (262, 810, 0.6), (330, 798, 0.7), (290, 880, 0.7)]: pp(cajon(s_, "caja_militar"), xm, ym, random.random() * 40)
for (xm, ym) in [(250, 760), (700, 860), (1100, 600), (160, 120)]: pp(tacho_fuego(), xm, ym)
for (xm, ym) in [(230, 860), (245, 870), (720, 870)]: pp(neumatico(), xm, ym)
for (xm, ym, r, h) in [(30, 55, 2.4, 6.0), (95, 30, 2.0, 5.5), (60, 120, 1.8, 5.0), (455, 45, 2.0, 5.2), (735, 40, 2.2, 5.5), (20, 820, 2.4, 6.0),
                       (70, 900, 2.0, 5.2), (880, 800, 2.2, 5.8), (960, 770, 2.0, 5.0), (1010, 790, 1.8, 4.6), (720, 900, 1.6, 4.4),
                       (1225, 175, 2.0, 5.0), (1060, 880, 1.8, 4.8), (900, 905, 2.0, 5.0)]:
    pp(arbol(r, h), xm, ym)
for y in range(560, 700, 45): pp(arbusto(0.6), 70, y)                  # seto del lado oeste
for (xm, ym) in [(1095, 650), (1160, 900), (980, 900), (20, 700)]: pp(roca_suelta(1.3), xm, ym)

# =========================================================================================== MINA en la roca
# Galerías: líneas centrales en px con su ancho. La roca (macizo de ~3–4 m) cubre la zona de la mina salvo las galerías.
GAL = [
    {"n": "Túnel de acceso", "p": [(1145, 435), (1265, 435)], "w": 60, "piso": "hormigon", "rieles": False},
    {"n": "Caverna central", "p": [(1290, 340), (1295, 470)], "w": 95, "piso": "tierra_mina", "rieles": False},
    {"n": "Anillo norte", "p": [(1295, 395), (1455, 392), (1590, 395), (1605, 470), (1600, 560)], "w": 80, "piso": "tierra_mina", "rieles": True},
    {"n": "Pozo norte", "p": [(1455, 392), (1458, 240), (1460, 110)], "w": 80, "piso": "tierra_mina", "rieles": True},
    {"n": "Boca norte", "p": [(1460, 110), (1470, 40), (1475, 0)], "w": 75, "piso": "tierra", "rieles": False},
    {"n": "Camino de la cantera", "p": [(1120, 0), (1250, 120), (1380, 250), (1440, 330)], "w": 70, "piso": "tierra", "rieles": False},
    {"n": "Galería sur", "p": [(1600, 560), (1450, 575), (1310, 580), (1290, 470)], "w": 80, "piso": "tierra_mina", "rieles": True},
    {"n": "Rampa diagonal", "p": [(1560, 570), (1400, 605), (1255, 625)], "w": 80, "piso": "tierra_mina", "rieles": True},
    {"n": "Galería oeste", "p": [(1255, 625), (1260, 790), (1270, 920)], "w": 80, "piso": "tierra_mina", "rieles": True},
    {"n": "Galería del fondo", "p": [(1260, 790), (1450, 800), (1640, 805)], "w": 80, "piso": "tierra_mina", "rieles": True},
    {"n": "Galería este", "p": [(1640, 805), (1640, 640), (1600, 560)], "w": 80, "piso": "tierra_mina", "rieles": True},
    {"n": "Rampa de carga", "p": [(1640, 805), (1610, 880), (1610, 920)], "w": 80, "piso": "tierra_mina", "rieles": True},      # v3: baja al galpón (antes «Salida este», que moría en el borde)
]
for g in GAL:
    g["pm"] = [[m(x), m(y)] for (x, y) in g["p"]]
    g["wm"] = m(g["w"])
# zona de roca: rectángulos (m) donde hay macizo (fuera de las galerías)
ROCA_ZONAS = [[m(1150), 0.0, ANCHO, Z_MINA], [m(880), 0.0, m(1150), m(85)], [m(1100), m(590), m(1150), Z_MINA]]
MINA = {"galerias": [{"n": g["n"], "p": g["pm"], "w": g["wm"], "piso": g["piso"]} for g in GAL], "zonas": ROCA_ZONAS,
        "alto": 3.4, "variacion": 0.9, "semilla": 7}

def dist_gal(x, z):
    best = 1e9
    for g in GAL:
        pts = g["pm"]
        for k in range(len(pts) - 1):
            (ax, az), (bx, bz) = pts[k], pts[k + 1]
            vx, vz = bx - ax, bz - az; L2 = vx * vx + vz * vz
            t = max(0.0, min(1.0, ((x - ax) * vx + (z - az) * vz) / L2)) if L2 > 0 else 0
            d = math.hypot(x - ax - t * vx, z - az - t * vz) - g["wm"] / 2
            best = min(best, d)
    return best
def dist_gal_excepto(x, z, gx):
    best = 1e9
    for g in GAL:
        if g is gx: continue
        pts = g["pm"]
        for k in range(len(pts) - 1):
            (ax, az), (bx, bz) = pts[k], pts[k + 1]
            vx, vz = bx - ax, bz - az; L2 = vx * vx + vz * vz
            t = max(0.0, min(1.0, ((x - ax) * vx + (z - az) * vz) / L2)) if L2 > 0 else 0
            best = min(best, math.hypot(x - ax - t * vx, z - az - t * vz) - g["wm"] / 2)
    return best
def en_roca(x, z):
    return any(a <= x < c and b <= z < d for (a, b, c, d) in ROCA_ZONAS) and dist_gal(x, z) > 0.0

# trozos de roca de 4 × 4 m (los arma escena.py con la función de altura) + colisión en cajas de 0,5 m
for cx in range(0, int(ANCHO), 4):
    for cz in range(0, int(FONDO), 4):
        hay = any(en_roca(cx + 0.25 + 0.5 * i, cz + 0.25 + 0.5 * j) for i in range(8) for j in range(8))
        if hay:
            P("roca", cx + 2.0, cz + 2.0, 0.0, 4.0, MINA["alto"], 4.0, "roca", False, tag="roca")
RES = 0.5
for j in range(int(FONDO / RES)):
    z = (j + 0.5) * RES; run = None
    for i in range(int(ANCHO / RES) + 1):
        x = (i + 0.5) * RES
        r = i < int(ANCHO / RES) and en_roca(x, z)
        if r and run is None: run = i
        if not r and run is not None:
            x0 = run * RES; x1 = i * RES
            P("box", (x0 + x1) / 2, z, 0, x1 - x0, MINA["alto"], RES, "roca", True, tag="roca_col", invis=True)
            run = None

# pisos de las galerías: tramos rectos rotados (losas finas)
for g in GAL:
    for k in range(len(g["pm"]) - 1):
        (ax, az), (bx, bz) = g["pm"][k], g["pm"][k + 1]
        L_ = math.hypot(bx - ax, bz - az); ang = math.degrees(math.atan2(bz - az, bx - ax))
        _n[0] += 1                                   # cada tramo 2–20 mm más alto que el anterior: en los cruces no quedan pisos coplanares (Cycles los sombrea en negro)
        P("box", (ax + bx) / 2, (az + bz) / 2, -0.04, L_ + g["wm"], 0.04 + 0.002 * (_n[0] % 10 + 1), g["wm"], g["piso"], False, rot=ang, tag="piso_mina")

# rieles con durmientes, tablones en las paredes, postes, vigas, faroles y vagonetas
lamps = []
for g in GAL:
    for k in range(len(g["pm"]) - 1):
        (ax, az), (bx, bz) = g["pm"][k], g["pm"][k + 1]
        L_ = math.hypot(bx - ax, bz - az); ang = math.degrees(math.atan2(bz - az, bx - ax))
        ux, uz = (bx - ax) / L_, (bz - az) / L_; nx_, nz_ = -uz, ux
        cx, cz = (ax + bx) / 2, (az + bz) / 2
        if g["rieles"]:
            for sd in (-0.36, 0.36):
                P("box", cx + nx_ * sd, cz + nz_ * sd, 0.10, L_ + 0.4, 0.07, 0.07, "riel", False, rot=ang, tag="riel")
            nd = int(L_ / 0.65)
            for q in range(nd):
                t = (q + 0.5) / nd * L_
                P("box", ax + ux * t, az + uz * t, 0.0, 0.2, 0.1, 1.15, "durmiente", False, rot=ang, tag="durmiente")
        if g["piso"] == "tierra":
            continue
        npst = max(1, int(L_ / 2.6))
        for q in range(npst + 1):
            t = q / npst * L_
            for sd in (-1, 1):
                off = g["wm"] / 2 - 0.14
                if dist_gal_excepto(ax + ux * t + nx_ * (off + 0.3) * sd, az + uz * t + nz_ * (off + 0.3) * sd, g) < 0:
                    continue
                P("box", ax + ux * t + nx_ * off * sd, az + uz * t + nz_ * off * sd, 0, 0.22, 2.5, 0.22, "madera_mina", True, rot=ang, b=0.02, tag="poste")
            if q % 3 == 1 and g["n"] != "Caverna central":
                P("box", ax + ux * t, az + uz * t, 2.4, 0.24, 0.24, g["wm"] - 0.05, "madera_mina", False, rot=ang, b=0.02, tag="viga")
            if q % 2 == 0:
                fx, fz = ax + ux * t + nx_ * (g["wm"] / 2 - 0.3), az + uz * t + nz_ * (g["wm"] / 2 - 0.3)
                P("cyl", fx, fz, 1.95, 0.16, 0.22, 0.16, "farol", False, tag="farol")
                P("box", fx, fz, 2.17, 0.2, 0.03, 0.2, "oxido", False, tag="farol")
                # la luz va DEBAJO del farol y hacia el centro de la galería (si queda adentro de la pieza, la caja la tapa)
                lamps.append([round(fx - nx_ * 0.25, 2), round(fz - nz_ * 0.25, 2), 1.75])
        for sd in (-1, 1):                                       # tablones (revestimiento) entre los postes, cortados en los cruces
            off = g["wm"] / 2 - 0.04
            nt = max(1, int(L_ / 1.2))
            for q in range(nt):
                t = (q + 0.5) / nt * L_
                px_, pz_ = ax + ux * t + nx_ * off * sd, az + uz * t + nz_ * off * sd
                if dist_gal_excepto(px_ + nx_ * 0.3 * sd, pz_ + nz_ * 0.3 * sd, g) < 0:
                    continue
                P("box", px_, pz_, 0.15, L_ / nt - 0.03, 1.6, 0.06, "tablon", False, rot=ang, tag="tablon")
for (xm, ym, r) in [(1420, 800, 90), (1500, 803, 90), (1640, 700, 0), (1262, 700, 0), (1520, 395, 90), (1458, 200, 0)]:
    pp(vagoneta(), xm, ym, r)
for (xm, ym) in [(1275, 360), (1310, 355), (1270, 455)]:
    pp(barril(), xm, ym)
for (xm, ym) in [(1315, 450), (1280, 440)]:
    pp(cajon(0.8, "caja_militar"), xm, ym)
pp([L("box", 0, 0, 0, 1.2, 0.9, 0.6, "metal_pintado", True)], 1240, 420)       # tablero eléctrico del túnel
# barandas del túnel de acceso (pasarela de hormigón)
for sd in (-1, 1): P("box", m(1205), m(435) + sd * (m(60) / 2 - 0.1), 0, m(120), 1.0, 0.06, "baranda", True, tag="baranda")

# =========================================================================================== GALPÓN DE CANTERA (v3, 17/12/2026)
# Sector nuevo al SUR: cierra el CIRCUITO del mapa para partidas online (no hay callejones sin salida):
#   patio sur (base A) ─ portón / puerta norte ─► nave oeste ─ 3 pasos ─► nave este ◄─ Galería oeste y Rampa de carga ─ mina ─ túnel ─ casa ─ patio sur
# Una sola planta (la cámara cenital no muestra sótanos ni pisos superpuestos). Coberturas puestas A PROPÓSITO (a_proposito), pasos ≥ 2 m.
_est = random.getstate()                                   # el azar del galpón no puede mover lo ya generado de la casa
SH = 3.2                                                   # alto de las paredes del galpón
GX0, GX1, GZ0, GZ1 = 44.0, 83.7, 48.0, 69.0                # ejes de las paredes exteriores (m)
DIV = 60.0                                                 # pared medianera entre nave oeste y nave este
def _acceso(x, z, ori, w, tipo, lado, ext):
    ACCESOS.append({"c": [round(x, 3), round(z, 3)], "ori": ori, "w": w, "tipo": tipo, "lado": lado, "ext": ext})
def hueco(c, w, tipo, lado, ori, fijo, ext=False):
    _acceso(c if ori == "h" else fijo, fijo if ori == "h" else c, ori, w, tipo, lado, ext)
    return (c - w / 2, c + w / 2, tipo, lado)
def cubierta(items, x, z, rot=0.0):
    """Mueble del galpón puesto a propósito (cobertura): el acomodador no lo toca y el validador no lo cuenta como estorbo."""
    a = len(partes); place(items, x, z, rot)
    for p in partes[a:]: p["a_proposito"] = True
def contenedor(mat="metal_pintado", largo=6.0, ancho=2.4, alto=2.6):
    return [L("box", 0, 0, 0.0, ancho, alto, largo, mat, True, b=0.03)] + \
           [L("box", sx * (ancho / 2 + 0.01), 0, 0.2 + 0.55 * k, 0.04, 0.12, largo - 0.3, "oxido", False) for sx in (-1, 1) for k in range(4)]
def pallet_cajas(n=3):
    s = [L("box", 0, 0, 0, 1.2, 0.14, 1.0, "madera_oscura", True, b=0.01)]
    for k in range(n): s.append(L("box", (k % 2 - 0.5) * 0.55, (k // 2 - 0.3) * 0.5, 0.14, 0.52, 0.55, 0.52, ["caja_militar", "caja_madera"][k % 2], True, b=0.015))
    return s
def tramo_riel(x0, z0, x1, z1):
    Lg = math.hypot(x1 - x0, z1 - z0); ang = math.degrees(math.atan2(z1 - z0, x1 - x0)); ux, uz = (x1 - x0) / Lg, (z1 - z0) / Lg; nx_, nz_ = -uz, ux
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    for sd in (-0.36, 0.36): P("box", cx + nx_ * sd, cz + nz_ * sd, 0.10, Lg + 0.4, 0.07, 0.07, "riel", False, rot=ang, tag="riel")
    nd = int(Lg / 0.65)
    for q in range(nd):
        t = (q + 0.5) / nd * Lg
        P("box", x0 + ux * t, z0 + uz * t, 0.0, 0.2, 0.1, 1.15, "durmiente", False, rot=ang, tag="durmiente")

# --- pisos con nombre (el validador los cuenta: cupo y alcance)
GAL_PISOS = [("Oficina del galpón", "madera_laminada", [(44.0, 48.0, 6.0, 6.0)]),
             ("Nave oeste", "hormigon", [(50.0, 48.0, 10.0, 21.0), (44.0, 54.0, 6.0, 9.0)]),
             ("Depósito del galpón", "hormigon", [(44.0, 63.0, 6.0, 6.0)]),
             ("Nave este", "hormigon", [(60.0, 48.0, 23.7, 21.0)])]
for (n_, fm_, rs_) in GAL_PISOS:
    for (x_, z_, w_, d_) in rs_:
        pisos.append({"x": x_, "z": z_, "w": w_, "d": d_, "m": fm_, "n": n_, "y": 0.0})
# playa de carga afuera (grava) frente al portón oeste y franja sur
pisos.append({"x": 34.0, "z": 50.0, "w": 10.0, "d": 16.0, "m": "grava", "y": -0.025})
pisos.append({"x": 44.0, "z": 69.15, "w": 40.0, "d": 2.85, "m": "vereda", "y": -0.025})

# --- paredes exteriores
pared(True, GZ0, GX0, GX1, TE, [hueco(54.0, 1.2, "puerta", 1, "h", GZ0, True), hueco(63.5, 4.0, "arco", 1, "h", GZ0), hueco(80.5, 3.6, "arco", 1, "h", GZ0)], "metal_pintado", SH)   # norte: puerta al patio, Galería oeste, Rampa de carga
pared(True, GZ1, GX0, GX1, TE, [hueco(52.0, 1.2, "puerta", -1, "h", GZ1, True), hueco(72.0, 3.6, "arco", -1, "h", GZ1, True)], "metal_pintado", SH)                                # sur: puerta y portón trasero a la franja sur
pared(False, GX0, GZ0, GZ1, TE, [hueco(57.0, 4.0, "arco", 1, "v", GX0, True), hueco(66.0, 1.2, "puerta", 1, "v", GX0, True)], "metal_pintado", SH)                                 # oeste: PORTÓN (extracción A) y puerta al depósito
pared(False, GX1, GZ0, GZ1, TE, [], "metal_pintado", SH)                                                                                                                              # este: ciega (borde del mapa)
# --- interiores: medianera con TRES pasos, oficina con ventana a la nave, depósito
pared(False, DIV, GZ0, GZ1, 0.25, [hueco(52.5, 2.4, "arco", 1, "v", DIV), hueco(58.5, 3.0, "arco", 1, "v", DIV), hueco(65.0, 2.4, "arco", 1, "v", DIV)], "pared", SH)
pared(False, 50.0, GZ0, 54.0, 0.15, [hueco(50.5, 1.0, "puerta", 1, "v", 50.0), (52.4, 53.6, "ventana", 1)], "pared", SH)             # oficina (puerta + ventana a la nave)
pared(True, 54.0, GX0, 50.0, 0.15, [], "pared", SH)
pared(True, 63.0, GX0, 50.0, 0.15, [], "pared", SH)                                                                                      # depósito
pared(False, 50.0, 63.0, GZ1, 0.15, [hueco(66.0, 1.2, "puerta", 1, "v", 50.0)], "pared", SH)

# --- mina → galpón: rieles que cruzan la nave este en U (entran por la Galería oeste, salen por la Rampa de carga)
tramo_riel(63.5, 48.3, 63.5, 58.5); tramo_riel(63.5, 58.5, 80.5, 58.5); tramo_riel(80.5, 58.5, 80.5, 48.3)
# --- puente grúa (decorativo, arriba): dos vías largas y el puente
for zr in (51.0, 66.0): P("box", 71.9, zr, 2.85, 23.2, 0.3, 0.4, "metal_pintado", False, tag="viga")
P("box", 72.0, 58.5, 3.05, 0.5, 0.3, 15.8, "oxido", False, tag="viga"); P("cyl", 72.0, 58.5, 1.9, 0.06, 1.15, 0.06, "metal", False, tag="viga"); P("box", 72.0, 58.5, 1.75, 0.4, 0.2, 0.4, "oxido", False, tag="viga")
# --- NAVE ESTE: dos filas de contenedores + el tren de vagonetas en la vía central (todo cobertura a propósito, pasos ≥ 2 m)
cubierta(contenedor("metal_pintado"), 67.0, 53.8, 90); cubierta(contenedor("oxido"), 75.0, 53.8, 90)
cubierta(contenedor("caja_militar", 6.0, 2.4, 2.6), 68.0, 63.4, 90); cubierta(contenedor("metal_pintado"), 77.5, 63.4, 90)
cubierta(vagoneta(), 70.5, 58.5, 90); cubierta(vagoneta(), 72.2, 58.5, 90); cubierta(vagoneta("oxido"), 63.5, 54.0, 0)
for (x_, z_, r_) in [(61.4, 50.2, 0), (82.4, 66.6, 0), (82.4, 51.2, 20), (61.6, 67.4, 15)]: cubierta(pallet_cajas(3), x_, z_, r_)
for (x_, z_) in [(81.6, 55.4), (82.2, 56.4), (82.2, 61.6)]: cubierta(barril(), x_, z_)
# --- NAVE OESTE: taller (camioneta en reparación, banco, estantes, neumáticos)
cubierta(camioneta("pintura_verde"), 55.0, 58.5, 90)
cubierta(mesa(2.6, 0.9, 0.9, "metal_pintado"), 52.6, 49.9, 0); cubierta(estante(2.4, 0.5), 58.0, 49.2, 0); cubierta(estante(2.4, 0.5), 58.6, 68.2, 180)
for (x_, z_) in [(51.4, 67.6), (52.2, 68.2), (51.8, 66.8)]: cubierta(neumatico(), x_, z_)
cubierta(cajon(0.9, "caja_militar"), 47.0, 60.8, 8); cubierta(cajon(0.9, "caja_madera"), 47.8, 61.9, -10)
# --- oficina y depósito (muebles normales: el validador sí controla que no tapen puertas)
place(escritorio(), 46.0, 49.6, 0); place(silla(1), 46.0, 50.6, 0); place(estante(1.8, 0.45), 49.3, 52.8, 90); place(sillon(), 46.2, 52.8, 0)
place(estante(1.8, 0.5), 46.0, 63.5, 0); place(estante(1.8, 0.5), 48.4, 63.5, 0); place(cajon(0.8), 44.8, 68.2); place(cajon(0.8), 45.8, 68.3)
# --- patio y playa (afuera): coberturas a propósito para que el cruce del patio no sea un campo vacío
cubierta(auto_quemado(4.6, 1.8), 38.5, 54.5, 100); cubierta(camioneta("pintura_negra"), 38.0, 62.5, 80)
cubierta(bolsas_arena(3.0, 0.9), 30.0, 52.0, 0); cubierta(bolsas_arena(2.4, 0.9), 26.0, 61.0, 90); cubierta(contenedor("oxido", 4.0, 2.4, 2.6), 20.5, 54.0, 0)
for (x_, z_) in [(40.5, 50.8), (41.2, 51.6), (36.0, 66.0), (24.0, 47.0)]: cubierta(barril(), x_, z_)
for (x_, z_) in [(14.0, 52.0), (10.0, 62.0), (30.0, 69.0)]: place(arbusto(1.0), x_, z_)
for (x_, z_) in [(6.0, 56.0), (16.0, 66.0)]: place(arbol(2.4, 5.0), x_, z_)
# --- RELLENO del patio (17/12/2026): senderos, maleza, murallas bajas, pilas de cantera, fogatas y faroles. Todo a propósito, sin tapar la ruta casa → portón.
for (x_, z_, w_, d_, m_) in [(30.0, 46.0, 3.0, 6.0, "adoquin"), (30.0, 52.0, 12.0, 3.2, "adoquin"),       # sendero de la casa al portón
                             (35.0, 55.0, 9.0, 4.0, "hormigon"),                                       # losa de balanza frente al portón
                             (14.0, 48.0, 18.0, 2.4, "grava"), (14.0, 60.0, 20.0, 2.6, "grava"),        # huellas de camiones
                             (2.0, 50.0, 11.0, 8.0, "follaje"), (8.0, 62.0, 14.0, 6.0, "follaje"), (24.0, 64.0, 9.0, 6.0, "follaje"), (2.0, 44.0, 8.0, 5.0, "follaje")]:
    pisos.append({"x": x_, "z": z_, "w": w_, "d": d_, "m": m_, "y": -0.02})
pared(True, 51.0, 22.0, 29.0, 0.35, [], "piedra_muro", 1.0)                                              # muros bajos de cantera (parapeto)
pared(False, 33.5, 59.5, 66.0, 0.35, [], "piedra_muro", 1.0)
pared(True, 67.0, 14.0, 20.0, 0.35, [], "piedra_muro", 1.0)
def pila_bloques(n=6):
    s = []
    for k in range(n): s.append(L("box", (k % 3 - 1) * 1.25, (k // 3 - 0.5) * 0.9, 0.0, 1.2, 0.9, 0.8, "piedra_muro", True, rot=(k * 7) % 13 - 6, b=0.03))
    return s
def pila_tablones():
    return [L("box", 0, 0, 0.18 * k, 2.6, 0.16, 1.0, "madera_mina", True, rot=(k * 5) % 9 - 4, b=0.01) for k in range(5)]
for (x_, z_, r_) in [(16.0, 55.5, 0), (9.0, 50.5, 10), (36.0, 70.3, 0)]: cubierta(pila_bloques(), x_, z_, r_)
for (x_, z_, r_) in [(24.0, 57.0, 0), (12.0, 66.0, 90)]: cubierta(pila_tablones(), x_, z_, r_)
for (x_, z_) in [(22.0, 67.5), (5.5, 64.0), (28.0, 70.0), (43.0, 47.0)]: cubierta(roca_suelta(1.5), x_, z_)
for (x_, z_) in [(40.0, 53.0), (27.0, 55.5), (14.0, 50.6)]: cubierta(tacho_fuego(), x_, z_)
for (x_, z_) in [(32.0, 49.5), (41.5, 62.0), (26.0, 62.5), (18.0, 47.2)]: cubierta(farol(), x_, z_)
for (x_, z_) in [(22.0, 70.0), (23.2, 70.6)]: cubierta(neumatico(), x_, z_)
GAL_FAROLES = [(32.0, 49.5), (41.5, 62.0), (26.0, 62.5), (18.0, 47.2)]
# NPC
GAL_NPC = [{"c": [72.0, 61.0], "yaw": 90, "n": "Nave este"}, {"c": [54.0, 53.0], "yaw": 180, "n": "Nave oeste"}, {"c": [46.5, 66.0], "yaw": 0, "n": "Depósito del galpón"}]
random.setstate(_est)

# =========================================================================================== ACOMODADOR (reglas del dueño, 14/12/2026)
# «Nada debe interrumpir una puerta o acceso a menos que sea a propósito»: cada mueble se prueba en su lugar y, si pisa la zona libre
# de una puerta (ancho del vano × 1,3 m de cada lado), la hoja abierta, una pared u otro mueble, se corre hasta 1,6 m dentro del mismo
# ambiente; si no entra en ningún lado, se saca. Las piezas con "a_proposito": true (coberturas puestas adrede) no se tocan.
sys.path.insert(0, os.path.dirname(__file__))
from rejilla import Rejilla
R = Rejilla([0.0, 0.0, ANCHO, FONDO], 0.1)
en_grupo = set()
for (a, b, _) in GRUPOS: en_grupo.update(range(a, b))
fijo = R.vacia(); zona = R.vacia()
for k, p in enumerate(partes):
    if k not in en_grupo and R.bloquea(p) and p.get("tag") != "cantero": R.marcar(p, fijo)
for p in partes:
    if p.get("tag") == "puerta": R.marcar(p, zona, pad=0.12)
for a in ACCESOS:
    x, z = a["c"]; w = max(1.1, a["w"] + 0.2)
    # la hoja viva gira para los DOS lados: la zona libre es al menos el radio de la hoja (ancho / hojas) + 15 cm
    fondo = max(1.3, a["w"] / (2 if a["tipo"] == "puerta2" else 1) + 0.15) if a["tipo"].startswith("puerta") else 1.3
    for lado in (-1, 1):
        R.marcar({"s": "box", "c": [x, z + lado * (0.15 + fondo / 2)] if a["ori"] == "h" else [x + lado * (0.15 + fondo / 2), z],
                  "t": [w, 1, fondo] if a["ori"] == "h" else [fondo, 1, w], "rot": 0}, zona)
def amb(x, z):
    i, j = int(x * PX / CW), int(z * PX / CW)
    return room_of(i, j)
ocupado = R.vacia(); borrar = set(); movidos = 0
OFS = sorted({(dx * 0.2, dz * 0.2) for dx in range(-12, 13) for dz in range(-12, 13)}, key=lambda o: math.hypot(*o))
def girada(k, gx, gz, ang):
    """Copia de la pieza k girada `ang` grados alrededor del centro del mueble."""
    p = dict(partes[k]); r = math.radians(ang); cs, sn = math.cos(r), math.sin(r)
    lx, lz = p["c"][0] - gx, p["c"][1] - gz
    p["c"] = [gx + lx * cs - lz * sn, gz + lx * sn + lz * cs]; p["rot"] = p.get("rot", 0) + ang
    return p
def erosion(c):
    """Huella achicada 10 cm: las sillas pueden meterse bajo el borde de la mesa y los muebles tocarse sin encimarse."""
    g = R.vacia(); g[c] = True
    e = g.copy(); e[1:, :] &= g[:-1, :]; e[:-1, :] &= g[1:, :]; e[:, 1:] &= g[:, :-1]; e[:, :-1] &= g[:, 1:]
    return np.nonzero(e)
for (a, b, (gx, gz)) in GRUPOS:
    cuerpo = [k for k in range(a, b) if R.estorba(partes[k])]
    if not cuerpo or any(partes[k].get("a_proposito") for k in cuerpo):
        continue
    casa = amb(gx, gz)
    formas = {}
    for ang in (0, 90, 180, 270):
        formas[ang] = R.celdas([girada(k, gx, gz, ang) for k in cuerpo])
    bueno = None
    for (ox, oz) in OFS:
        for ang in (0, 180, 90, 270):
            c2 = R.correr(formas[ang], ox, oz)
            if c2 is None: continue
            jj, ii = c2
            if (fijo[jj, ii] | zona[jj, ii]).any(): continue
            ej, ei = erosion(c2)
            if ocupado[ej, ei].any(): continue
            if casa and any(amb(R.x0 + (i + 0.5) * R.paso, R.z0 + (j + 0.5) * R.paso) != casa for (j, i) in zip(jj[::5], ii[::5])): continue
            bueno = (ox, oz, ang, c2); break
        if bueno: break
    if bueno is None:
        if os.environ.get("DEPURAR"):
            c0 = formas[0]; print("   fijo", fijo[c0].sum(), "zona", zona[c0].sum(), "ocup", ocupado[erosion(c0)].sum(), "casa", casa, "celdas", len(c0[0]))
        borrar.update(range(a, b))
        print(f"  sacado {partes[a]['m']:14s} en px=({gx*PX:.0f},{gz*PX:.0f}) · {ROOMS[casa-1][0] if casa else 'afuera'}")
        continue
    ox, oz, ang, (jj, ii) = bueno
    if ox or oz or ang:
        movidos += 1
        for k in range(a, b):
            q = girada(k, gx, gz, ang)
            partes[k]["c"] = [round(q["c"][0] + ox, 3), round(q["c"][1] + oz, 3)]; partes[k]["rot"] = round(q["rot"] % 360, 2)
    ocupado[jj, ii] = True
# rincones encerrados: si un ambiente queda con ≥ 1 m² libre al que no se llega, se saca el mueble más chico que lo cierra (y se repite)
SEMILLAS = [[m(640), m(905)], [m(1200), m(80)]] + [a["c"] for a in ACCESOS if a["ext"]]
for vuelta in range(30):
    obst = fijo.copy()
    for (a, b, _) in GRUPOS:
        if a in borrar: continue
        for k in range(a, b):
            if R.bloquea(partes[k]): R.marcar(partes[k], obst)
    cam = R.caminable(obst); lle = R.alcance(cam, SEMILLAS)
    peor = None
    for (n_, fm_, rects_) in ROOMS:
        g = R.vacia()
        for (x0, y0, x1, y1) in rects_:
            R.marcar({"s": "box", "c": [m((x0 + x1) / 2), m((y0 + y1) / 2)], "t": [m(x1 - x0), 1, m(y1 - y0)], "rot": 0}, g)
        suelto = g & cam & ~lle
        if suelto.sum() * 0.01 >= 1.0: peor = (n_, suelto); break
    if peor is None: break
    n_, suelto = peor
    cerca = R.vacia(); jj, ii = np.nonzero(suelto)
    for dj in range(-7, 8):
        for di in range(-7, 8):
            cerca[np.clip(jj + dj, 0, R.nz - 1), np.clip(ii + di, 0, R.nx - 1)] = True
    cand = []
    for (a, b, (gx, gz)) in GRUPOS:
        if a in borrar: continue
        gk = R.vacia()
        for k in range(a, b):
            if R.bloquea(partes[k]): R.marcar(partes[k], gk)
        if (gk & cerca).any() and ROOMS[amb(gx, gz) - 1][0] == n_ and amb(gx, gz): cand.append((gk.sum(), a, b, gx, gz))
    if not cand: print("  rincón sin arreglo en", n_); break
    _, a, b, gx, gz = min(cand)
    borrar.update(range(a, b))
    print(f"  sacado {partes[a]['m']:14s} en px=({gx*PX:.0f},{gz*PX:.0f}) · encerraba un rincón de {n_}")
SACADOS = len({a for (a, b, _) in GRUPOS if a in borrar})
partes[:] = [p for k, p in enumerate(partes) if k not in borrar]
print("acomodador: muebles corridos", movidos, "· sacados", SACADOS)

# luces (sólo Blender): lámparas de habitaciones y faroles de la mina
luces = []
# Cada luz dice su TIPO; el estilo de render (Cinema3DSHR/prerender/hacienda/escena.py, variable ESTILO) decide cuáles prende, con qué color y fuerza:
#   lampara  = lámpara de techo de cada ambiente (casi todas rotas en la casa abandonada)   emergencia = baliza roja de pasillo
#   vela     = velas en el piso / mesas (sobrevivientes)                                    fuego      = tambores con fuego
#   farol    = faroles de la mina
rnd = random.Random(77)
CORRED = ("Pasillo", "Corredor", "Entrada", "Antesala", "Antecámara")
for (n, fm, rects) in ROOMS:
    for (x0, y0, x1, y1) in rects:
        wm_, dm_ = m(x1 - x0), m(y1 - y0)
        cx_, cz_ = m((x0 + x1) / 2), m((y0 + y1) / 2)
        if wm_ * dm_ >= 3.0:
            luces.append({"tipo": "lampara", "c": [round(cx_, 2), round(cz_, 2)], "y": 2.35, "e": round(min(60 * wm_ * dm_, 900), 1), "n": n, "azar": round(rnd.random(), 3)})
        if n.startswith(CORRED):                               # balizas cada ~6 m a lo largo del pasillo, pegadas a la pared
            largo = max(wm_, dm_); k = max(1, int(largo / 6))
            for q in range(k):
                t = (q + 0.5) / k
                if wm_ >= dm_: lx, lz = m(x0) + wm_ * t, m(y0) + 0.25
                else:          lx, lz = m(x0) + 0.25, m(y0) + dm_ * t
                luces.append({"tipo": "emergencia", "c": [round(lx, 2), round(lz, 2)], "y": 2.3, "e": 60.0, "n": n, "azar": round(rnd.random(), 3)})
                P("box", lx, lz, 2.22, 0.14, 0.1, 0.14, "baliza", False, tag="baliza")
        if not n.startswith(CORRED) and rnd.random() < 0.45:   # velas de sobrevivientes en algunos ambientes
            vx, vz = m(x0) + 0.6 + rnd.random() * (wm_ - 1.2), m(y0) + 0.6 + rnd.random() * (dm_ - 1.2)
            for q in range(3):
                P("cyl", vx + 0.08 * q, vz + 0.05 * (q % 2), 0.0, 0.05, 0.08 + 0.05 * q, 0.05, "vela", False, tag="vela")
            luces.append({"tipo": "vela", "c": [round(vx, 2), round(vz, 2)], "y": 0.3, "e": 12.0, "n": n, "azar": round(rnd.random(), 3)})
for p in partes:
    if p.get("tag") == "fogata" and p["s"] == "cyl" and p["t"][1] > 0.5:
        luces.append({"tipo": "fuego", "c": [p["c"][0], p["c"][1]], "y": 1.25, "e": 350.0, "azar": round(rnd.random(), 3)})
for (x, z, y) in lamps:
    luces.append({"tipo": "farol", "c": [x, z], "y": y, "e": 900.0, "azar": round(rnd.random(), 3)})

# luces del galpón (azar propio: no mueve lo de la casa)
rg = random.Random(78)
for (x_, z_, e_, n_) in [(66.0, 52.0, 700, "Nave este"), (66.0, 65.0, 700, "Nave este"), (78.0, 52.0, 700, "Nave este"), (78.0, 65.0, 700, "Nave este"), (72.0, 58.5, 500, "Nave este"),
                         (55.0, 52.0, 600, "Nave oeste"), (55.0, 65.0, 600, "Nave oeste"), (47.0, 58.0, 400, "Nave oeste"), (47.0, 51.0, 250, "Oficina del galpón"), (47.0, 66.0, 250, "Depósito del galpón")]:
    luces.append({"tipo": "lampara", "c": [x_, z_], "y": 2.45, "e": float(e_), "n": n_, "azar": round(rg.random(), 3)})
for (x_, z_) in GAL_FAROLES:
    luces.append({"tipo": "farol", "c": [x_ + 0.0, z_ + 0.0], "y": 2.1, "e": 900.0, "azar": round(rg.random() * 0.5, 3)})
for (x_, z_) in [(61.0, 49.0), (82.8, 49.0), (61.0, 68.2), (82.8, 68.2), (45.0, 56.0), (59.0, 56.0)]:
    luces.append({"tipo": "emergencia", "c": [x_, z_], "y": 2.45, "e": 60.0, "n": "Galpón", "azar": round(rg.random(), 3)})
    P("box", x_, z_, 2.52, 0.14, 0.1, 0.14, "baliza", False, tag="baliza")

# PUERTAS VIVAS (las maneja Godot: systems/interaction/hacienda_door.gd). En el render NO se dibujan las hojas: el vano queda libre y la puerta
# se pinta en el juego con la luz de la «red de luz». Estado inicial al azar: cerrada, entreabierta, abierta o arrancada (casa abandonada).
puertas = []
for a in ACCESOS:
    if a["tipo"] not in ("puerta", "puerta2", "puerta_acero"):
        continue
    r_ = rnd.random()
    est = "cerrada" if r_ < 0.5 else ("entreabierta" if r_ < 0.78 else ("abierta" if r_ < 0.93 else "arrancada"))
    if a["tipo"] == "puerta_acero" or a["ext"]: est = "cerrada"
    hojas = 2 if a["tipo"] == "puerta2" else 1
    puertas.append({"c": a["c"], "rumbo": 0 if a["ori"] == "h" else 90, "ancho": a["w"], "hojas": hojas, "lado": a["lado"], "estado": est,
                    "angulo": {"cerrada": 0, "entreabierta": round(rnd.uniform(25, 60), 1), "abierta": 95, "arrancada": 0}[est],
                    "material": "acero" if a["tipo"] == "puerta_acero" else "madera", "ext": a["ext"]})

# =========================================================================================== NPC y arranque (hasta 4 operadores)
npc = [{"c": [m(x), m(y)], "yaw": yaw, "n": n} for (x, y, yaw, n) in [
    (400, 300, 180, "Living"), (150, 600, 90, "Sala de TV"), (300, 600, 270, "Billar"), (597, 230, 180, "Comedor"), (610, 440, 0, "Gran salón"),
    (615, 680, 0, "Cocina"), (1000, 170, 270, "Dormitorio NE"), (960, 470, 270, "Sala de reuniones"), (1115, 420, 270, "Antecámara"),
    (1290, 400, 270, "Caverna central"), (1455, 250, 180, "Pozo norte"), (1450, 800, 270, "Galería del fondo"), (840, 430, 90, "Biblioteca"),
    (210, 240, 0, "Garaje"), (597, 120, 180, "Patio de la fuente"), (1630, 700, 0, "Galería este")]]
inicios = [[m(625 + 12 * k), m(905)] for k in range(4)]
# combate por equipos (hasta 6 por lado): A en el patio sur (frente a la entrada), B en el camino de la cantera (entra por la mina o por el norte)
equipos = {"A": {"yaw": 0, "puntos": [[round(m(600 + 25 * (k % 3)), 2), round(m(890 + 25 * (k // 3)), 2)] for k in range(6)]},
           "B": {"yaw": 135, "puntos": [[round(m(1185 + 22 * k), 2), round(m(70 + 20 * k), 2)] for k in range(6)]}}
# OBJETIVO «CARGA DE CANTERA» (v3): la carga aparece en la nave este (a ~50 m caminando de cada base: tools/hacienda/circuito.py); cada equipo la lleva a SU punto
# (~40 m desde la carga y ~15 m desde su base). Quien la lleva va más lento y con el arma baja; si lo abaten, la carga cae donde murió. Los datos los lee el modo de juego.
OBJETIVO = {"nombre": "Carga de cantera", "carga": [80.0, 52.5],
            "extraccion": {"A": [41.5, 57.0, 2.5, "Portón del galpón"], "B": [72.0, 19.6, 2.5, "Cargadero del Anillo norte"]},
            "lento": 0.78, "arma_baja": True, "cae_al_morir": True,
            "ciclo": {"puntos_para_ganar": 3, "carga_reaparece_s": 12, "reaparicion_s": 8, "ronda_max_s": 420}}   # partida en bucle: al extraer suma punto, la carga vuelve a su lugar y sigue hasta 3
spec = {"nombre": "HACIENDA LA ROCA", "alto_pared": H, "rect": [0.0, 0.0, ANCHO, FONDO], "px_por_m": PX,
        "inicio": inicios[0], "inicios": inicios, "equipos": equipos, "inicio_yaw": 0, "habitaciones": [r[0] for r in ROOMS],
        "objetivo": OBJETIVO, "pisos": pisos, "partes": partes, "accesos": ACCESOS, "puertas": puertas, "npc": npc, "luces": luces, "mina": MINA}
out = os.path.join(os.path.dirname(__file__), "..", "..", "data", "maps", "hacienda.json")
json.dump(spec, open(out, "w"), separators=(",", ":"))
print("partes", len(partes), "pisos", len(pisos), "paredes ext/int", n_ext, n_int, "luces", len(luces), "npc", len(npc), "->", os.path.abspath(out))
_usadas = {(round(a["c"][0], 3), round(a["c"][1], 3)) for a in ACCESOS}
for (dx, dy, ori, w, tipo, dr) in DOORS:
    if (round(m(dx), 3), round(m(dy), 3)) not in _usadas:
        print("PUERTA SIN PARED:", dx, dy, ori, tipo)
