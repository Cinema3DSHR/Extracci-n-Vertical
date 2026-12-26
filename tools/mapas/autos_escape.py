"""AUTOS PARA ESCAPAR de MERIDIANO (pedido del dueño): cinco autos livianos, cada uno un módulo aparte como el helicóptero (nf_auto_<id>). El juego pone de 1 a 3
por partida en plazas al azar; la llave que se encuentra dice cuál es. Carrocería: tools/autos/aligerar.py (forma rehecha, sin escudos ni patentes de verdad).
La rueda es una zona aparte: el juego la repite cuatro veces, la gira y la dobla.   python3 tools/mapas/autos_escape.py [id …]"""
import json, math, os, sys
from torre_kit import Modulo, NEU, FRI
from torre import anillo
from piezas import SG, T_
RAIZ = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")); FORMAS = os.path.join(RAIZ, "tools", "autos", "formas"); CFG = json.load(open(os.path.join(RAIZ, "tools", "autos", "autos.json")))
PIN, NEG, VID, CRO, LUZ, ROJ, CAR, AMB, GOM, BLA, DET = range(11)
CF = [[0, 1, 5, 4], [2, 3, 7, 6], [4, 5, 6, 7], [3, 2, 1, 0], [1, 2, 6, 5], [3, 0, 4, 7]]
def auto_mod(id, armado=False):
    A = json.load(open(os.path.join(FORMAS, "auto_%s.json" % id))); P = CFG[id]; dib = "auto_" + id; L, rr = A["largo"], A["rueda"]
    M = Modulo("auto_" + id, A["nombre"], [-6, -4, 12, 12], "auto", 5); M.piso(-5, -3, 5, 7, 0, "hormigon_pulido", "Piso", 0.2); M.ambientes = [{"n": "Cochera", "rect": [-5, -3, 5, 7], "y": 0.0, "ext": True}]
    uv = lambda c: [(c * 128 + 64) / 2048, 1056 / 1088]
    M.malla([[a, b, c] for a, b, c in A["v"]], A["f"], "auto_plastico", "auto", dib=dib, uv=A["uv"], suave=True)
    def caja(x, y, z, w, h, d, c, ry=0.0, rz=0.0, punta=1.0):                    # centro, medidas, color del muestrario; ry = giro en planta, rz = cabeceo; punta = angosta el lado +x
        v = []
        for sy in (-1, 1):
            for (sx, sz) in ((-1, 1), (1, 1), (1, -1), (-1, -1)):
                k = punta if sx > 0 else 1.0; a, b, e = sx * w / 2, sy * h / 2 * k, sz * d / 2 * k; a, b = a * math.cos(rz) - b * math.sin(rz), a * math.sin(rz) + b * math.cos(rz); a, e = a * math.cos(ry) - e * math.sin(ry), a * math.sin(ry) + e * math.cos(ry); v.append([x + a, y + b, z + e])
        M.malla(v, CF, "auto_plastico", "auto", dib=dib, uv=[uv(c)] * 8)
    def borde(x, y, lado=1): q = [v for v in A["v"] if v[2] * lado > 0]; return min(q, key=lambda v: (v[0] - x) ** 2 + (v[1] - y) ** 2)[2]
    def techo(x, z): q = [v for v in A["v"] if v[1] > 0.5]; return min(q, key=lambda v: (v[0] - x) ** 2 + (v[2] - z) ** 2)[1]
    def punta(y, s): return s * max(v[0] * s for v in A["v"] if abs(v[1] - y) < 0.08 and abs(v[2]) < 0.35)
    ex, ey = P["espejo"]
    for s in (-1, 1):                                                              # espejos
        z = borde(ex, ey, s); caja(ex, ey + 0.03, z + s * 0.05, 0.05, 0.035, 0.12, NEG); caja(ex - 0.01, ey + 0.075, z + s * 0.15, 0.11, 0.125, 0.17, P.get("c_espejo", PIN), s * 0.12, 0, 0.72); caja(ex - 0.07, ey + 0.075, z + s * 0.15, 0.008, 0.10, 0.145, VID, s * 0.12)
    for s, y in ((1, P["pat"][0]), (-1, P["pat"][1])):                          # patentes inventadas
        x = punta(y, s); caja(x + s * 0.008, y, 0, 0.018, 0.13, 0.42, NEG); M.cartel(A["patente"], x + s * 0.032, 0, y - 0.055, -90 if s > 0 else 90, 0.38, 0.11, "cartel")
    for z in P.get("escape", []): M.torno(min(v[0] for v in A["v"] if abs(v[1] - (0.42 if id == "patagon" else 0.3)) < 0.12 and abs(v[2] - z) < 0.12) - 0.035, z, 0.27 if id != "patagon" else 0.42, [[0.03, 0.02], [0.036, 0.0], [0.045, 0.0], [0.045, 0.2]], "acero_brillo", "x", 14, "auto")
    if P.get("ala"):                                                               # alerón: dos soportes, pala y tapas
        x, h, w, c = P["ala"]; [caja(x + 0.03, techo(x, s * w * 0.32) + h / 2 - 0.05, s * w * 0.32, 0.13, h + 0.14, 0.028, c) for s in (-1, 1)]; y = techo(x, 0) + h + 0.02
        caja(x, y, 0, 0.27, 0.03, w, c, 0, -0.10); caja(x - 0.12, y + 0.03, 0, 0.03, 0.045, w, c); [caja(x, y - 0.005, s * w / 2, 0.29, 0.13, 0.02, c) for s in (-1, 1)]
    if id == "patagon":                                                           # barra antivuelco, faros de techo, estribos y barras
        for s in (-1, 1): M.seg([-0.95, 1.12, s * 0.66], [-1.02, 1.62, s * 0.52], 0.07, "metal_negro", "auto"); M.seg([-1.02, 1.60, s * 0.52], [-1.75, 1.12, s * 0.66], 0.06, "metal_negro", "auto"); M.seg([-0.55, 0.36, s * 0.92], [0.85, 0.36, s * 0.92], 0.09, "metal_negro", "auto")
        M.seg([-1.02, 1.61, -0.54], [-1.02, 1.61, 0.54], 0.07, "metal_negro", "auto"); [caja(-0.96, 1.70, z, 0.10, 0.13, 0.17, NEG) or caja(-0.905, 1.70, z, 0.012, 0.10, 0.14, LUZ) for z in (-0.36, -0.12, 0.12, 0.36)]
    if id == "rugido": caja(-2.02, techo(-2.02, 0) + 0.02, 0, 0.16, 0.035, 1.30, CAR, 0, 0.12)
    # la rueda, aparte: eje en z, cara de afuera hacia +z
    n0 = len(M.partes); x, z, an = 0.0, 5.0, P.get("goma", 0.215); q = P["llanta"]; rl = rr * q.get("r", 0.68); g = lambda *a, **k: M.partes.append({**T_(*a, **k), "c": [x, z + a[1]], "y0": rr, "solid": False, "tag": "rueda"})
    g(0, -an / 2, rr, [[rl, 0.012], [rl + 0.015, 0], [rr - 0.02, 0], [rr, 0.025], [rr, an - 0.025], [rr - 0.02, an], [rl + 0.015, an], [rl, an - 0.012]], "goma", "z", 28)
    g(0, -an / 2, rr, [[rl, 0.0], [rl - 0.004, an - 0.008], [rl - 0.018, an - 0.012], [rl - 0.022, an - 0.075], [0, an - 0.095]], q["m"] if not q.get("fondo") else q["fondo"], "z", 28); g(0, -an / 2 + 0.004, rr, [[0, 0], [rl, 0]], "metal_negro", "z", 16)
    f0, f1 = z + an / 2 - 0.055, z + an / 2 - 0.018
    for k in range(q["n"]):
        a = 2 * math.pi * k / q["n"]
        for d in ((-q["abre"], q["abre"]) if q.get("abre") else (0,)): M.seg([math.cos(a) * 0.03, rr + math.sin(a) * 0.03, f0], [math.cos(a + d) * (rl - 0.012), rr + math.sin(a + d) * (rl - 0.012), f1], q["g"], q["m"], "rueda", cuadrada=True)
    g(0, an / 2 - 0.06, rr, [[0.055, 0], [0.05, 0.03], [0.02, 0.036], [0, 0.036]], q["m"], "z", 14); [M.seg([math.cos(k * 1.2566) * 0.036, rr + math.sin(k * 1.2566) * 0.036, f0], [math.cos(k * 1.2566) * 0.036, rr + math.sin(k * 1.2566) * 0.036, f0 + 0.03], 0.014, "metal_negro", "rueda") for k in range(5)]
    if armado: return M.partes[:n0], M.partes[n0:], A, an
    for (a, b) in ((-3.6, -2.4), (3.6, -2.4), (-3.6, 2.6), (3.6, 2.6)): M.luz("panel", a, b, 2.9, 60, list(NEU), 9, largo=2.4)
    M.luz("panel", 0, 6.4, 2.6, 34, list(NEU), 6, largo=1.6); M.luz("foco", 0, 6.7, 0.9, 10, list(NEU), 4)
    M.zona_("Carroceria", -3.4, -1.6, 3.4, 1.6, 0.02, 2.4); M.zf[-1]["ppm"] = 92; M.zona_("Rueda", -0.6, 4.4, 0.6, 5.6, 0.0, 1.2); M.zf[-1]["ppm"] = 110
    M.portales = []; M.equipo("A", 0, 0, [(-4, 2.5)]); M.equipo("B", 0, 0, [(4, 2.5)]); M.foto("auto", [4.4, 1.5, 3.6], [0, 0.65, 0], 26); M.foto("cola", [-4.4, 1.6, 3.4], [0, 0.65, 0], 26); M.foto("rueda", [0.7, 0.6, 6.4], [0, 0.35, 5], 26)
    M.cerrar(apagada=0, relleno=0.22, filtrar=90, auto={"nombre": A["nombre"], "patente": A["patente"], "ejes": A["ejes"], "zr": A["zr"], "rueda": rr, "goma": an, "largo": L, "ancho": A["ancho"], "alto": A["alto"], "color": P["color"], "cuenta": P["cuenta"]}); anillo(M, 3.6, 2.4, 40)
def corre(p, dx, dz, dy=0.0, esp=False):
    """Pieza corrida; esp = del otro lado (media vuelta sobre su eje)."""
    q = json.loads(json.dumps(p)); k = -1 if esp else 1; f = lambda x, z: [x * k + dx, z * k + dz]
    if "c" in q: q["c"] = f(*q["c"])
    if "y0" in q: q["y0"] += dy
    for n in ("a", "b"):
        if n in q: a = f(q[n][0], q[n][2]); q[n] = [a[0], q[n][1] + dy, a[1]]
    if "v" in q: q["v"] = [[*f(v[0], v[2])[:1], v[1] + dy, f(v[0], v[2])[1]] for v in q["v"]]
    if esp and q["s"] == "torno": q["perfil"] = [[a, -b] for a, b in q["perfil"]][::-1]
    return q
def playa():
    """Los cinco armados con sus ruedas, sólo para mirarlos (no va al juego)."""
    M = Modulo("autos_playa", "Autos", [-12, -6, 24, 14], "auto", 5); M.piso(-11, -5, 11, 7, 0, "hormigon_pulido", "Piso", 0.2); M.ambientes = [{"n": "Playa", "rect": [-11, -5, 11, 7], "y": 0.0, "ext": True}]
    for i, id in enumerate(CFG):
        c, r, A, an = auto_mod(id, True); X, Z = (i % 3) * 6.6 - 6.6 + (3.3 if i > 2 else 0), -2.2 if i < 3 else 3.2; M.partes += [corre(p, X, Z) for p in c]
        for k in range(2):
            for s in (-1, 1): M.partes += [corre(p, X + A["ejes"][k], Z + s * (A["zr"][k] + 0.012 - an / 2) - s * 5.0, 0, s < 0) for p in r]
    for a in (-8, -3, 3, 8):
        for b in (-4, 1, 6): M.luz("panel", a, b, 3.2, 70, list(NEU), 9, largo=2.4)
    M.zona_("Playa", -11, -5, 11, 7, 0.0, 3); M.portales = []; M.equipo("A", 0, 0, [(-4, 2.5)]); M.equipo("B", 0, 0, [(4, 2.5)])
    M.foto("frente", [2.4, 3.4, 10.5], [0.2, 0.2, 0.4], 26)
    for i, id in enumerate(CFG): X, Z = (i % 3) * 6.6 - 6.6 + (3.3 if i > 2 else 0), -2.2 if i < 3 else 3.2; M.foto("a_" + id, [X + 3.1, 1.25, Z + 2.5], [X + 0.1, 0.55, Z], 26); M.foto("b_" + id, [X - 3.1, 1.35, Z + 2.5], [X - 0.1, 0.6, Z], 26)
    M.cerrar(apagada=0, relleno=0.22); anillo(M, 9, 5, 40)
if __name__ == "__main__" and "playa" in sys.argv: playa()
elif __name__ == "__main__": [auto_mod(i) for i in (sys.argv[1:] or CFG)]
