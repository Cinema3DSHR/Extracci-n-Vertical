"""Foto de presentación de la torre NIGHTFALL (sólo foto: no es un mapa jugable). La torre de noche, neblina, lluvia reciente, la ciudad alrededor y el
helicóptero llegando con el reflector. python3 torre_portada.py → assets/mapas/nf_portada/mapa.json (no se hornea: sólo «foto:»)."""
import math
from torre_kit import *
from heli import helicoptero
M = Modulo("portada", "Nightfall", [-150, -150, 300, 300], "foto", 7, "portada"); r = M.rnd
PISOS = 26; A = 7.0; HT = A + PISOS * PISO
def cara_(M, x0, z0, x1, z1, y, h, m, tag="ciudad"):
    M.malla([[x0, y, z0], [x1, y, z1], [x1, y + h, z1], [x0, y + h, z0]], [[0, 1, 2, 3]], m, tag)
# --- la torre: dos alas y el núcleo que sobresale; columnas de hormigón cada 4 m, antepechos y ventanas por ambiente
def frente(ax, x0, z0, x1, z1, nx, nz, rnd, corr=0.0):
    """Un paño de fachada entre dos puntos, con normal (nx, nz)."""
    L = math.hypot(x1 - x0, z1 - z0); ux, uz = (x1 - x0) / L, (z1 - z0) / L; n = int(round(L / 2.0)); lote = {}
    for p in range(PISOS):
        y = A + p * PISO; tema = rnd.random(); k = 0
        while k < n:
            w = min(n - k, rnd.choice((2, 2, 3, 4, 6))); q = rnd.random(); lz = "vidrio_noche" if q < (0.30 if tema < 0.75 else 0.72) else ("vent_calida" if q < 0.62 else ("vent_neutra" if q < 0.84 else ("vent_fria" if q < 0.94 else ("vent_violeta" if tema > 0.9 else "vent_calida2"))))
            for j in range(k, k + w):
                a, b = j * 2.0 + 0.10, (j + 1) * 2.0 - 0.10; V, F_ = lote.setdefault(lz, ([], [])); g = len(V)
                V += [[x0 + ux * a - nx * 0.22, y + 0.85, z0 + uz * a - nz * 0.22], [x0 + ux * b - nx * 0.22, y + 0.85, z0 + uz * b - nz * 0.22], [x0 + ux * b - nx * 0.22, y + 2.95, z0 + uz * b - nz * 0.22], [x0 + ux * a - nx * 0.22, y + 2.95, z0 + uz * a - nz * 0.22]]; F_.append([g, g + 1, g + 2, g + 3])
                if lz != "vidrio_noche" and rnd.random() < 0.38: h = rnd.uniform(0.5, 1.9); V2, F2 = lote.setdefault("cortina", ([], [])); g = len(V2); V2 += [[x0 + ux * a - nx * 0.19, y + 2.95 - h, z0 + uz * a - nz * 0.19], [x0 + ux * b - nx * 0.19, y + 2.95 - h, z0 + uz * b - nz * 0.19], [x0 + ux * b - nx * 0.19, y + 2.95, z0 + uz * b - nz * 0.19], [x0 + ux * a - nx * 0.19, y + 2.95, z0 + uz * a - nz * 0.19]]; F2.append([g, g + 1, g + 2, g + 3])
            k += w
    for m, (V, F_) in lote.items(): M.malla(V, F_, m, "torre")
    rot = 0 if abs(nz) > 0.5 else 90; cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    for p in range(PISOS + 1): M.caja(cx - nx * 0.02, cz - nz * 0.02, A + p * PISO - 0.65, L if rot == 0 else 0.5, 1.5 if p else 0.65, 0.5 if rot == 0 else L, "fachada_torre", False, 0, "torre")
    for j in range(0, n + 1, 2): M.caja(x0 + ux * j * 2.0 + nx * 0.16, z0 + uz * j * 2.0 + nz * 0.16, A - 0.65, 0.42 if rot == 0 else 0.7, PISOS * PISO + 1.6, 0.7 if rot == 0 else 0.42, "fachada_torre", False, 0, "torre")
for (x0, z0, x1, z1, nx, nz) in ((-30, 13, -6, 13, 0, 1), (6, 13, 30, 13, 0, 1), (30, 13, 30, -13, 1, 0), (-30, -13, -30, 13, -1, 0), (30, -13, -30, -13, 0, -1)): frente(M, x0, z0, x1, z1, nx, nz, r)
M.caja(0, 0, A - 0.65, 59.2, PISOS * PISO + 0.6, 25.2, "metal_negro", False, 0, "torre")
# núcleo vidriado (hall de ascensores): sobresale y va prendido de abajo a arriba
M.caja(0, 12.2, 0, 11.6, HT + 5.5, 4.4, "fachada_torre", False, 0, "torre")
for p in range(PISOS + 1):
    y = A + p * PISO; m = "vent_neutra" if r.random() < 0.8 else "vidrio_noche"; cara_(M, -4.6, 14.43, -1.8, 14.43, y + 0.25, 2.9, m); cara_(M, 1.8, 14.43, 4.6, 14.43, y + 0.25, 2.9, m); M.caja(0, 14.5, y - 0.2, 10.4, 0.36, 0.3, "acero_estructura", False, 0, "torre")
for x in (-4.75, -1.65, 1.65, 4.75): M.caja(x, 14.6, 5.0, 0.16, HT, 0.35, "acero_estructura", False, 0, "torre")
M.caja(0, 14.42, A, 2.6, PISOS * PISO + 3.5, 0.2, "metal_negro", False, 0, "torre"); M.caja(0, 14.56, A + 3, 0.22, PISOS * PISO - 2, 0.08, "neon_rojo", False, 0, "torre")
# planta baja: retirada, vidriada, con marquesina y bajada al estacionamiento
M.caja(0, 0, 0, 52, A, 22, "vidrio_noche", False, 0, "torre")
for x in range(-26, 27, 4): M.caja(x, 12.0, 0, 0.9, A, 0.9, "hormigon_claro", False, 0, "torre")
for x in (-18, -10, 10, 18): cara_(M, x - 2.6, 11.12, x + 2.6, 11.12, 0.4, 4.6, "vent_calida")
M.caja(0, 17.2, 4.6, 15, 0.45, 7.5, "acero_estructura", False, 0, "torre"); M.caja(0, 17.2, 4.55, 13.5, 0.05, 6.0, "panel_luz", False, 0, "torre"); M.luz("panel", 0, 17.5, 4.4, 420, list(CAL), 14, largo=10)
M.caja(20, 14.8, -0.02, 9, 0.05, 9, "metal_negro", False, 0, "torre"); M.caja(20, 13.6, 0, 9.4, 4.2, 0.6, "hormigon_claro", False, 0, "torre"); M.caja(20, 13.95, 0.0, 7.4, 3.3, 0.1, "vent_naranja", False, 0, "torre"); M.luz("foco", 20, 17, 2.6, 260, [1.0, 0.55, 0.2], 12)
# corona: borde, tanques, antenas y el nombre
M.caja(0, 0, HT, 60.6, 1.5, 26.6, "fachada_torre", False, 0, "torre")
for (x, z, w, h, d) in ((-20, -3, 8, 3.4, 9), (-9, -6, 5, 4.6, 6), (0, 0, 11, 5.5, 14)): M.caja(x, z, HT + 1.5, w, h, d, "hormigon_claro", False, 0, "torre")
for (x, h) in ((-3.5, 17), (2.5, 11), (-22, 7)): M.seg([x, HT + 5, -2], [x, HT + 5 + h, -2], 0.22, "metal_negro", "torre"); M.P("sph", x, -2, HT + 4.7 + h, 0.7, 0.7, 0.7, "neon_rojo", False, 0, "torre"); M.luz("foco", x, -2, HT + 5.4 + h, 160, [1.0, 0.1, 0.06], 12)
LET = {"N": [(0, 0, 0, 1), (0, 1, 1, 0), (1, 0, 1, 1)], "I": [(0.5, 0, 0.5, 1)], "G": [(1, 0.85, 0.75, 1), (0.75, 1, 0.2, 1), (0.2, 1, 0, 0.8), (0, 0.8, 0, 0.2), (0, 0.2, 0.2, 0), (0.2, 0, 1, 0), (1, 0, 1, 0.48), (1, 0.48, 0.55, 0.48)], "H": [(0, 0, 0, 1), (1, 0, 1, 1), (0, 0.5, 1, 0.5)],
       "T": [(0.5, 0, 0.5, 1), (0, 1, 1, 1)], "F": [(0, 0, 0, 1), (0, 1, 1, 1), (0, 0.52, 0.8, 0.52)], "A": [(0, 0, 0.5, 1), (0.5, 1, 1, 0), (0.22, 0.4, 0.78, 0.4)], "L": [(0, 1, 0, 0), (0, 0, 1, 0)]}
ANCHO = 8 * 3.4 + 0.8 + 8 * 1.3; x = -ANCHO / 2
for c in "NIGHTFALL":
    w = 0.8 if c == "I" else 3.4
    for (a, b, c2, d) in LET[c]:
        xa, xb = (x + a * w, x + c2 * w) if c != "I" else (x + 0.4, x + 0.4); M.seg([xa, HT + 6.6 + b * 5.4, 14.9], [xb, HT + 6.6 + d * 5.4, 14.9], 0.5, "neon_rojo", "torre"); M.seg([xa, HT + 6.6 + b * 5.4, 14.55], [xb, HT + 6.6 + d * 5.4, 14.55], 0.8, "metal_negro", "torre")
    x += w + 1.3
for y in (HT + 6.9, HT + 9.3, HT + 11.7): M.seg([-ANCHO / 2, y, 14.3], [ANCHO / 2, y, 14.3], 0.14, "metal_negro", "torre")
for k in range(9): x = -ANCHO / 2 + k * ANCHO / 8; M.seg([x, HT + 1.4, 12.6], [x, HT + 11.8, 14.3], 0.16, "metal_negro", "torre"); M.seg([x, HT + 1.4, 9.0], [x, HT + 9.0, 14.2], 0.12, "metal_negro", "torre")
for x in (-14, 14): M.luz("panel", x, 15.6, HT + 6.0, 900, [1.0, 0.10, 0.08], 25, largo=14)
# --- calle mojada, veredas, autos, faroles
M.piso(-150, -150, 150, 150, 0, "asfalto_mojado", "Calle", 0.2); M.caja(0, 16, 0, 74, 0.16, 16, "hormigon_piso", False, 0, "vereda"); M.caja(0, 62, 0, 200, 0.16, 12, "hormigon_piso", False, 0, "vereda")
for x in range(-90, 91, 9): M.caja(x, 40, 0.005, 4.2, 0.012, 0.22, "pintura_blanca", False, 0, "piso_pintado")
for k, x in enumerate((-64, -47, -30, -12, 9, 26, 44, 61)):
    lado = 34 if k % 2 else 46; F.auto(M, x, lado, 0, 90 if lado == 34 else 270, tipo=("sedan", "suv")[k % 2], m=("auto_negro", "auto_gris", "auto_azul", "auto_blanco")[k % 4]); s = 1 if lado == 34 else -1
    for q in (-0.6, 0.6): M.caja(x + s * 2.35, lado + q, 0.6, 0.06, 0.16, 0.34, "farol_on", False, 0, "auto"); M.caja(x - s * 2.35, lado + q, 0.7, 0.06, 0.12, 0.34, "neon_rojo", False, 0, "auto")
    M.luz("spot", x + s * 2.6, lado, 0.8, 260, [1.0, 0.93, 0.8], 25, cono=55, a=[x + s * 20, 0.0, lado]); M.luz("foco", x - s * 3.0, lado, 0.7, 22, [1.0, 0.08, 0.05], 6)
for x in range(-88, 89, 22):
    for z, s in ((25.0, 1), (55.0, -1)): M.seg([x, 0, z], [x, 8, z], 0.16, "metal_negro", "farola"); M.seg([x, 8, z], [x, 8.3, z + s * 2.2], 0.12, "metal_negro", "farola"); M.caja(x, z + s * 2.3, 8.2, 0.35, 0.1, 0.8, "farol_on", False, 0, "farola"); M.luz("spot", x, z + s * 2.3, 8.0, 900, [1.0, 0.66, 0.34], 25, cono=120, a=[x, 0, z + s * 2.3])
# --- la ciudad: torres más bajas, con sus ventanas; las del frente enmarcan la toma
for (x, z, w, h, d, p) in ((-64, -34, 34, 62, 30, 0.30), (62, -38, 32, 78, 34, 0.26), (-52, -84, 36, 104, 30, 0.22), (50, -88, 38, 122, 30, 0.2), (-14, -72, 40, 70, 28, 0.25), (20, -110, 44, 128, 30, 0.18), (-106, -46, 36, 82, 40, 0.24), (106, -48, 34, 90, 40, 0.22), (-100, -100, 44, 120, 36, 0.15), (98, -104, 46, 140, 36, 0.15)):
    Z.edificio(M, x, z, 0, w, h, d, "fachada_b" if r.random() < 0.5 else "fachada_c", r, None, p)
# --- el helicóptero llega con el reflector sobre la azotea
HX, HZ, HY = 17.0, 45.0, 66.0
helicoptero(M, HX, HZ, HY, 215, giro=33, incl=-9); M.luz("spot", HX - 1.4, HZ - 2.6, HY + 0.4, 60000, [0.86, 0.94, 1.0], 80, cono=17, a=[14.0, HT - 16.0, 13.0]); M.luz("foco", HX, HZ, HY - 0.4, 120, [1.0, 0.15, 0.1], 14); M.luz("foco", HX + 3, HZ + 4, HY + 5, 900, [0.55, 0.7, 1.0], 40)
M.luz("spot", -80, 80, 120, 160000, [0.45, 0.60, 1.0], 300, cono=60, a=[0, 40, 0])                                                                          # luna
M.portales = []; M.equipo("A", 0, 0, [(0, 20)]); M.equipo("B", 0, 0, [(0, 24)])
M.foto("portada", [-40.0, 1.5, 82.0], [1.0, 45.0, 0.0], 16, foco=None, niebla=0.0016, prop=9 / 16); M.foto("alta", [52.0, 84.0, 74.0], [2.0, 82.0, 0.0], 22, niebla=0.0016); M.foto("vertical", [-30.0, 1.5, 74.0], [1.0, 50.0, 0.0], 15, niebla=0.0016, prop=1.25)
M.zf = [{"id": "z00", "rect": [-1, -1, 1, 1], "y0": 0, "y1": 1, "y": 0, "ppm": 1, "n": "-"}]
M.cerrar(apagada=0, cielo=None, ambiente_color=[0.010, 0.016, 0.034], relleno=0.0, expo=0.7, luz_k=1.0)
