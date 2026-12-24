"""Helicóptero de extracción («Cuervo»): fuselaje por secciones, cabina, patines, cola y rotor. Lo usan el módulo nf_heli (se hornea como un
mapa chico y en el juego baja a la azotea) y la foto de portada. Frente hacia el sur (+z) con rot 0. Mide 11,5 m de largo sin rotor."""
import math
SEC = [  # z, alto del centro, semiancho, semialto, exponente (2 = elipse, mayor = más cuadrado)
    (3.55, 1.02, 0.10, 0.12, 2.0), (3.35, 1.05, 0.42, 0.34, 2.2), (2.95, 1.12, 0.74, 0.54, 2.4), (2.35, 1.28, 0.98, 0.74, 2.7), (1.70, 1.46, 1.10, 0.92, 3.0), (0.90, 1.52, 1.14, 0.98, 3.4),
    (-0.40, 1.52, 1.14, 0.98, 3.4), (-1.30, 1.56, 1.06, 0.92, 3.0), (-2.10, 1.70, 0.76, 0.70, 2.6), (-2.90, 1.84, 0.44, 0.44, 2.3), (-4.20, 1.95, 0.27, 0.28, 2.0), (-6.20, 2.06, 0.19, 0.20, 2.0), (-7.40, 2.12, 0.14, 0.16, 2.0)]
N = 24
def _pt(s, a):
    z, cy, w, h, e = s; c, q = math.cos(a), math.sin(a); return [math.copysign(abs(c) ** (2 / e), c) * w, cy + math.copysign(abs(q) ** (2 / e), q) * h, z]
def helicoptero(M, x, z, y, rot=0.0, palas=True, giro=20.0, tag="helicoptero", incl=0.0):
    r = math.radians(rot); i_ = math.radians(incl)
    def W(p):
        a, b, c = p; b, c = b * math.cos(i_) - c * math.sin(i_), b * math.sin(i_) + c * math.cos(i_); return [x + a * math.cos(r) + c * math.sin(r), y + b, z - a * math.sin(r) + c * math.cos(r)]
    def ma(v, f, m, **k): M.malla([W(p) for p in v], f, m, tag, **k)
    def sg(a, b, d, m): M.seg(W(a), W(b), d, m, tag)
    def bx(cx, cy, cz, w, h, d, m):                                                      # caja (centro) girada con el conjunto
        v = [[cx + sx * w / 2, cy + sy * h / 2, cz + sz * d / 2] for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]; ma(v, [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]], m)
    # chapa y vidrios: cada franja de la malla va a un material según dónde cae
    A = [2 * math.pi * (k + 0.5) / N for k in range(N)]; V = [[_pt(s, a) for a in A] for s in SEC]; car = {"heli_chapa": [], "vidrio_noche": [], "heli_claro": []}
    for i in range(len(SEC) - 1):
        for k in range(N):
            q = [V[i][k], V[i][(k + 1) % N], V[i + 1][(k + 1) % N], V[i + 1][k]]; my = sum(p[1] for p in q) / 4; mz = sum(p[2] for p in q) / 4; ax = abs(sum(p[0] for p in q) / 4); cy = SEC[i][1]
            vid = (1 <= i <= 4 and my > cy + 0.10 and not (i == 4 and ax < 0.7)) or (i == 2 and my < cy - 0.35 and ax > 0.3) or (i == 5 and cy + 0.05 < my < cy + 0.75 and ax > 0.9)
            car["vidrio_noche" if vid else ("heli_claro" if my < cy - 0.62 and i < 8 else "heli_chapa")].append(q)
    for m, qs in car.items(): ma([p for q in qs for p in q], [[4 * k, 4 * k + 1, 4 * k + 2, 4 * k + 3] for k in range(len(qs))], m, suave=True)
    ma([_pt(SEC[-1], a) for a in A], [list(range(N))], "heli_chapa")
    for sx in (-1, 1):                                                                   # marcos de cabina, puerta corrediza, patines, tobera
        sg([sx * 0.70, 1.52, 2.98], [sx * 0.60, 2.18, 1.72], 0.06, "heli_chapa"); sg([sx * 1.00, 1.34, 2.30], [sx * 0.86, 2.16, 1.70], 0.07, "heli_chapa"); sg([0.0, 1.66, 3.0], [0.0, 2.40, 1.7], 0.06, "heli_chapa")
        bx(sx * 1.155, 1.50, 0.10, 0.03, 1.30, 1.50, "heli_chapa"); bx(sx * 1.175, 1.85, 0.10, 0.02, 0.44, 0.95, "vidrio_noche"); bx(sx * 1.19, 2.22, -0.3, 0.04, 0.05, 2.5, "metal_negro"); bx(sx * 1.18, 1.40, 0.75, 0.03, 0.05, 0.18, "acero_brillo")
        sg([sx * 1.18, 0.05, 2.35], [sx * 1.18, 0.05, -1.65], 0.10, "metal_negro"); sg([sx * 1.18, 0.05, 2.35], [sx * 1.12, 0.34, 2.75], 0.09, "metal_negro")
        for zz in (1.35, -0.75): sg([sx * 1.18, 0.05, zz], [sx * 0.70, 0.78, zz], 0.09, "metal_negro")
        bx(sx * 1.28, 0.36, 0.3, 0.22, 0.04, 1.9, "chapa_antideslizante"); sg([sx * 0.42, 2.52, -1.55], [sx * 0.62, 2.62, -2.15], 0.30, "metal_negro"); sg([sx * 0.42, 2.52, 0.62], [sx * 0.42, 2.52, 0.75], 0.42, "gris_oscuro")
        bx(sx * 0.62, 2.02, -6.55, 1.15, 0.05, 0.55, "heli_chapa"); bx(sx * 1.17, 2.02, -6.62, 0.05, 0.42, 0.66, "heli_chapa"); bx(sx * 1.19, 2.02, -6.32, 0.07, 0.07, 0.10, "led_rojo" if sx < 0 else "led_verde")
        bx(sx * 0.52, 0.92, 3.05, 0.20, 0.14, 0.12, "farol_on")
    # joroba de los motores y mástil
    H = [(0.75, 2.42, 0.30, 0.10), (0.45, 2.54, 0.62, 0.30), (-0.60, 2.56, 0.70, 0.36), (-1.60, 2.48, 0.52, 0.30), (-2.50, 2.24, 0.20, 0.12)]; hv = [[[math.cos(a) * w, cy + math.sin(a) * h, zz] for a in A] for (zz, cy, w, h) in H]
    ma([p for q in hv for p in q], [[i * N + k, i * N + (k + 1) % N, (i + 1) * N + (k + 1) % N, (i + 1) * N + k] for i in range(4) for k in range(N)] + [list(range(N))], "heli_chapa", suave=True)
    sg([0, 2.8, -0.35], [0, 3.28, -0.35], 0.20, "acero_estructura"); sg([0, 3.22, -0.35], [0, 3.36, -0.35], 0.46, "metal_negro")
    # deriva, rotor de cola y bodega
    ma([[0.05, 2.05, -6.7], [0.05, 2.10, -7.6], [0.05, 3.55, -8.15], [0.05, 3.55, -7.65], [-0.05, 2.05, -6.7], [-0.05, 2.10, -7.6], [-0.05, 3.55, -8.15], [-0.05, 3.55, -7.65]], [[0, 1, 2, 3], [7, 6, 5, 4], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]], "heli_chapa")
    sg([0.05, 2.95, -7.72], [0.28, 2.95, -7.72], 0.12, "metal_negro"); bx(0, 3.60, -7.92, 0.10, 0.08, 0.10, "led_rojo")
    M.torno(*[W([0, 0, 3.02])[0], W([0, 0, 3.02])[2]], y + 0.38, [[0.0, 0], [0.13, 0.05], [0.16, 0.16], [0.10, 0.26]], "metal_negro", "y", 16, tag)           # torreta con cámara
    if palas:
        for k in range(4): a = math.radians(giro + 90 * k); d = [math.sin(a), math.cos(a)]; n = [d[1], -d[0]]; P0 = [0.35, 5.3]; ma([[d[0] * t + n[0] * s, 3.31 - 0.012 * t * t * 0.4, -0.35 + d[1] * t + n[1] * s] for t in (0.3, 2.0, 3.6, 5.3) for s in (-0.13, 0.13)], [[2 * j, 2 * j + 1, 2 * j + 3, 2 * j + 2] for j in range(3)] + [[2 * j + 2, 2 * j + 3, 2 * j + 1, 2 * j] for j in range(3)], "metal_negro")
        for k in range(2): a = math.radians(giro * 2 + 90 * k); sg([0.30, 2.95 - math.cos(a) * 0.85, -7.72 - math.sin(a) * 0.85], [0.30, 2.95 + math.cos(a) * 0.85, -7.72 + math.sin(a) * 0.85], 0.07, "metal_negro")
