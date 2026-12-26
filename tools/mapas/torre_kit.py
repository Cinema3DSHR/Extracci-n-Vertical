"""Base de los MÓDULOS de la torre Nightfall (torre.py). Un módulo es un mapa chico que pasa por el mismo camino que los demás (validar → hornear →
preparar) pero se ENGANCHA con otros: coordenadas del edificio, centro (0,0) en el núcleo; las alas ocupan x 6…30 y el juego las gira 180° para el otro lado.
Todas las uniones están en los mismos puntos (pasos de las alas en x = ±6, z = ±6,5; escaleras apiladas cada 3,6 m), así cualquier combinación encaja."""
import math
from kit import Mapa, _r
import muebles as F
import piezas as Z
PISO = 3.6            # de piso a piso
ALTO = 3.0            # del piso al cielorraso
PA = 6.5              # z de los dos pasos entre núcleo y ala
CAL, NEU, FRI, VIO, ROJ = (1.0, 0.80, 0.56), (0.95, 0.97, 1.0), (0.72, 0.86, 1.0), (0.62, 0.34, 1.0), (1.0, 0.22, 0.14)

class R:
    """Habitación: contra qué pared apoyar un mueble de fondo d (devuelve x, z, y, giro con el frente hacia adentro)."""
    def __init__(s, n, x0, z0, x1, z1, piso, est): s.n, s.x0, s.z0, s.x1, s.z1, s.piso, s.est = n, x0, z0, x1, z1, piso, est
    def tupla(s): return (s.n, s.x0, s.z0, s.x1, s.z1, s.piso, s.est)
    cx = property(lambda s: (s.x0 + s.x1) / 2); cz = property(lambda s: (s.z0 + s.z1) / 2)
    def N(s, x, d, y=0): return (x, s.z0 + 0.115 + d / 2, y, 0)
    def S(s, x, d, y=0): return (x, s.z1 - 0.115 - d / 2, y, 180)
    def O(s, z, d, y=0): return (s.x0 + 0.115 + d / 2, z, y, 270)
    def E(s, z, d, y=0): return (s.x1 - 0.115 - d / 2, z, y, 90)
    # sobre la pared (cuadros, carteles, pantallas)
    def pN(s, x, y): return (x, s.z0 + 0.085, y, 0)
    def pS(s, x, y): return (x, s.z1 - 0.085, y, 180)
    def pO(s, z, y): return (s.x0 + 0.085, z, y, 270)
    def pE(s, z, y): return (s.x1 - 0.085, z, y, 90)

class Modulo(Mapa):
    def __init__(s, id, nombre, rect, tipo, semilla, tema=""):
        super().__init__("nf_" + id, nombre, rect, {"P": 0.0}, PISO, semilla=semilla, ppm=50)
        s.tipo = tipo; s.botines, s.vivas, s.llaves_luz, s.portales, s.zf, s.enganches, s.tema = [], [], [], [], [], [], tema; s.H = {}; s.luz_amb = {}; s.sombra = ()
    def botin(s, tipo, x, z, y, rot, dim, arriba=False, llave=None, **k):
        """Mueble que se revisa: tipo (tabla de botín), frente (rot), medidas. arriba = está sobre otro mueble o en la pared."""
        q = {"t": tipo, "c": [_r(x), _r(y), _r(z)], "r": _r(rot % 360, 1), "d": [_r(v) for v in dim]}
        if arriba: q["a"] = 1
        if llave: q["llave"] = llave
        q.update(k); s.botines.append(q)
    def rooms(s, *l):
        for r in l: s.H[r[0]] = R(*r)
        return [R(*r).tupla() for r in l]
    def planta_(s, rooms, est, ext="pared_ext", **k):
        k.setdefault("techo", True); k.setdefault("cielo", "cielorraso"); s.P_ = s.planta(y=0.0, h=ALTO, rooms=s.rooms(*rooms), estilos=est, ext=ext, esp_ext=0.2, losa=0.3, **k); return s.P_
    def pv(s, x, z, w=1.2, hoja="madera", tipo="puerta", alto=2.3, llave=None, abre=1, hojas=1, cerrada=True):
        """Puerta VIVA: el hueco se hornea y la hoja la mueve el juego. hojas = 2: doble."""
        s.P_.puerta(x, z, w, tipo, alto); ori = s.P_.hu[-1][0][0]; lin = s.P_.hu[-1][0][1]
        q = {"c": [_r(x if ori == "h" else lin), _r(lin if ori == "h" else z)], "ori": ori, "w": _r(w), "alto": alto, "hoja": hoja, "abre": abre, "n": hojas, "cerrada": 1 if cerrada else 0}
        if llave: q["llave"] = llave
        if s.P_.y: q["y"] = _r(s.P_.y)
        s.vivas.append(q)
    def paso(s, x, z, w=1.6, alto=2.5): s.P_.puerta(x, z, w, "paso", alto)
    def ventanal(s, x, z, w=3.0, ant=0.45, alto=2.75): s.P_.puerta(x, z, w, "ventana", alto, ant)
    def zona_(s, n, x0, z0, x1, z1, y0=-0.4, y1=3.2): s.zf.append({"id": "z%02d" % len(s.zf), "rect": [_r(v) for v in (x0, z0, x1, z1)], "y0": y0, "y1": y1, "y": 0.0, "ppm": s.ppm, "n": n})
    def rep(s, n, nx=1, nz=1):
        """Zonas de horneado de una habitación (partida en nx × nz)."""
        r = s.H[n]
        for i in range(nx):
            for j in range(nz): s.zona_(n + ("" if nx * nz == 1 else " %d" % (i * nz + j + 1)), r.x0 + (r.x1 - r.x0) * i / nx, r.z0 + (r.z1 - r.z0) * j / nz, r.x0 + (r.x1 - r.x0) * (i + 1) / nx, r.z0 + (r.z1 - r.z0) * (j + 1) / nz)
    def interruptores(s):
        """Una llave de luz al lado de la primera puerta de cada ambiente (del lado de adentro)."""
        for a in s.ambientes:
            if a.get("ext"): continue
            x0, z0, x1, z1 = a["rect"]; hecho = False
            for ac in s.accesos:
                if hecho: break
                if abs(ac["y"] - a["y"]) > 0.1: continue
                cx, cz = ac["c"]; w = ac["w"] / 2 + 0.3
                for lado in (1, -1):
                    for sg in (1, -1):
                        if ac["ori"] == "h": px, pz = cx + sg * w, cz + lado * 0.105; dentro = abs(cz - (z0 if lado > 0 else z1)) < 0.05 and x0 + 0.25 < px < x1 - 0.25; rot = 0 if lado > 0 else 180
                        else: px, pz = cx + lado * 0.105, cz + sg * w; dentro = abs(cx - (x0 if lado > 0 else x1)) < 0.05 and z0 + 0.25 < pz < z1 - 0.25; rot = 270 if lado > 0 else 90
                        if not dentro or hecho: continue
                        if any(p.get("solid") and "c" in p and "t" in p and p.get("tag") not in ("pared", "dintel") and abs(p["c"][0] - px) < p["t"][0] / 2 + 0.12 and abs(p["c"][1] - pz) < p["t"][2] / 2 + 0.12 and p["y0"] + p["t"][1] > 1.0 for p in s.partes): continue
                        if any(abs(h["c"][0] - px) < 0.45 and abs(h["c"][1] - pz) < 0.45 for h in s.accesos): continue
                        s.caja(px, pz, 1.12, 0.09, 0.13, 0.02, "equipo_blanco", False, rot, "llave_luz"); r = math.radians(rot); s.caja(px - math.sin(r) * 0.012, pz + math.cos(r) * 0.012, 1.15, 0.03, 0.06, 0.012, "equipo_gris", False, rot, "llave_luz")
                        s.llaves_luz.append({"amb": a["n"], "c": [_r(px), 1.18, _r(pz)], "r": rot}); hecho = True
    def sin_pisadas(s):
        """Dos tramos de pared en el mismo plano se pisan en los encuentros (16 cm) y Cycles sombrea negro lo que queda doble: se recorta el segundo."""
        g = {}
        for p in s.partes:
            if p["s"] != "box" or p.get("rot") or p.get("tag") not in ("pared", "zocalo", "dintel"): continue
            t = p["t"]; e = 0 if t[0] >= t[2] else 1; w = t[2] if e == 0 else t[0]
            g.setdefault((e, round(p["c"][1 - e], 3), round(w, 3)), []).append((p, e))
        n = 0
        for l in g.values():
            for i in range(len(l)):
                for j in range(i):
                    (a, e), (b, _) = l[j], l[i]; k = 0 if e == 0 else 2
                    if min(a["y0"] + a["t"][1], b["y0"] + b["t"][1]) - max(a["y0"], b["y0"]) < 0.01: continue
                    a0, a1, b0, b1 = a["c"][e] - a["t"][k] / 2, a["c"][e] + a["t"][k] / 2, b["c"][e] - b["t"][k] / 2, b["c"][e] + b["t"][k] / 2
                    pis = min(a1, b1) - max(a0, b0)
                    if pis < 0.001 or pis > 0.3 or pis > b["t"][k] - 0.02: continue
                    if b0 >= a0: b0 = a1
                    else: b1 = a0
                    b["t"] = list(b["t"]); b["c"] = list(b["c"]); b["t"][k] = _r(b1 - b0); b["c"][e] = _r((b0 + b1) / 2); n += 1
        return n
    def nivelar(s):
        """Lleva cada ambiente a una luz mínima pareja: nocturno pero nunca negro (lo oscuro se logra apagando la luz, no con lámparas débiles)."""
        for a in s.ambientes:
            if a.get("ext") or a["n"] in s.sombra: continue
            x0, z0, x1, z1 = a["rect"]; A = (x1 - x0) * (z1 - z0); l = [q for q in s.luces if x0 <= q["c"][0] <= x1 and z0 <= q["c"][1] <= z1 and abs(q["y"] - a["y"] - 1.5) < 1.7]
            E = sum(q["e"] for q in l) / A; sp = sum(q["e"] for q in l if q["tipo"] == "spot") / A / max(E, 1e-6)
            if E <= 0: continue
            k = min(3.0, max(1.0, (1.35 + 1.15 * sp) / E))
            for q in l: q["e"] = _r(q["e"] * k, 1)
    def cerrar(s, **extra):
        if getattr(s, "base", None): despejar(s)
        s.interruptores(); __import__("vestir").vestir(s); s.sin_pisadas(); s.nivelar()
        if s.zf: s.zonas_fijas = s.zf
        for l in s.luces:                                       # al cortar la luz siguen pantallas, neones y emergencia; las lámparas (blancas y cálidas) no
            c = l["color"]
            if max(c) - min(c) > 0.46 or l.get("sigue"): l["sigue"] = 1
        s.extra = {"apagada": 1, "sin_cielo": 1, "modulo": s.tipo, "tema": s.tema, "lema": "", "rutas_min": 1, "asimetrico": True, "jugadores": [1, 12], "botines": s.botines, "vivas": s.vivas, "llaves": s.llaves_luz, "portales": [list(p) for p in s.portales], "luz_amb": s.luz_amb, "enganches": s.enganches,
                   "cielo": {"hdri": "qwantani_night_puresky", "fuerza": 0.16, "azimut": 140, "tope": 1.2, "tinte": [0.45, 0.72, 1.55]}, "relleno": 0.15, "expo": 0.9, "expo_apagada": 1.3, "filtrar": 50, "luz_k": 3.2, **extra}
        s.guardar()

# Alas de la base de MERIDIANO (torre_base.py): la misma ala con puertas a los sectores de al lado y ventanas sólo donde hay calle.
BASE = {}                                    # ala → {"calle": "norte" | "sur" | None, "puertas": [(x, z, ancho, alto, hoja o None)]}
def despejar(M):
    """Saca los muebles enteros (y su botín) que quedaron delante de una puerta de la base."""
    fuera = set(); D = []
    for (x, z, w, h, hoja) in M.base["puertas"]:
        v = abs(x) > 29.9; f = 1.35; D.append((x - f, z - w / 2 - 0.15, x + f, z + w / 2 + 0.15) if v else (x - w / 2 - 0.15, z - f, x + w / 2 + 0.15, z + f))
    def toca(cx, cz, tx, tz, rot):
        r = math.radians(rot); ex, ez = abs(tx / 2 * math.cos(r)) + abs(tz / 2 * math.sin(r)), abs(tx / 2 * math.sin(r)) + abs(tz / 2 * math.cos(r)); return any(cx - ex < d[2] and cx + ex > d[0] and cz - ez < d[3] and cz + ez > d[1] for d in D)
    for p in M.partes:
        if "g" in p and "c" in p and "t" in p and p["y0"] < 2.1 and toca(p["c"][0], p["c"][1], p["t"][0], p["t"][2], p.get("rot", 0)): fuera.add(p["g"])
    n = len(M.partes); M.partes[:] = [p for p in M.partes if p.get("g") not in fuera or "g" not in p]; b = len(M.botines); M.botines[:] = [q for q in M.botines if not toca(q["c"][0], q["c"][2], q["d"][0], q["d"][2], q["r"])]
    if fuera: print("  %s: %d muebles y %d botines fuera del paso" % (M.id, len(fuera), b - len(M.botines)))
def nuevo_ala(id, nombre, semilla, tema=""):
    B_ = BASE.get(id); M = Modulo(id + ("_b" if B_ else ""), nombre, [5, -14, 26, 28], "ala", semilla, tema); M.portales = [(6.0, 0, -PA), (6.0, 0, PA)]
    M.base = B_; M.equipo("A", 90, 0, [(7.0, -PA)]); M.equipo("B", 90, 0, [(7.0, PA)])
    for z in (-PA, PA): M.piso(5.88, z - 0.8, 6.0, z + 0.8, 0, "hormigon_piso", "Umbral", 0.1, visible=False)
    return M
def ventanas_ala(M, este=(), norte=(), sur=(), w=2.6, ant=0.75):
    if M.base:
        este = (); norte = norte if M.base["calle"] == "norte" else (); sur = sur if M.base["calle"] == "sur" else ()
        for (x, z, an, al, hoja) in M.base["puertas"]:
            if hoja: M.pv(x, z, an, hoja, alto=al, hojas=2 if an > 1.5 else 1)
            else: M.paso(x, z, an, al)
            v = abs(x) > 29.9; e = sorted((x, x + 0.15)) if v else sorted((z, z + math.copysign(0.15, z))); r = (e[0], z - an / 2, e[1], z + an / 2) if v else (x - an / 2, e[0], x + an / 2, e[1])
            M.piso(*r, 0, "hormigon_piso", "Umbral", 0.1, visible=False); M.enganches.append({"rect": [_r(r[0] - 0.3), _r(r[1] - 0.3), _r(r[2] + 0.3), _r(r[3] + 0.3)], "y": 0}); M.portales.append((x, 0, z))
    for z in este: M.ventanal(30, z, w, ant)
    for x in norte: M.ventanal(x, -13, w, ant)
    for x in sur: M.ventanal(x, 13, w, ant)
