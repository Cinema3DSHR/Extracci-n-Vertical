"""Foto de presentación de MERIDIANO (sólo foto: no es un mapa jugable): el centro comercial ancho y vidriado, la terraza con árboles encima, la torre de treinta
pisos, la boca del EXPRESO 47 en la vereda, los muelles de carga y el helicóptero que llega.
python3 torre_portada.py → assets/mapas/nf_portada/mapa.json (no se hornea: sólo «foto:»)."""
import math
from torre_kit import *
from heli import helicoptero
import comercio as C_, ocio as O_, vida as V
M = Modulo("portada", "Meridiano", [-150, -150, 300, 300], "foto", 7, "portada"); r = M.rnd
PISOS = 28; B = 11.0; A = B + 1.4; HT = A + PISOS * PISO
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
M.caja(0, 12.2, B, 11.6, HT + 5.5 - B, 4.4, "fachada_torre", False, 0, "torre")
for p in range(PISOS + 1):
    y = A + p * PISO; m = "vent_neutra" if r.random() < 0.8 else "vidrio_noche"; cara_(M, -4.6, 14.43, -1.8, 14.43, y + 0.25, 2.9, m); cara_(M, 1.8, 14.43, 4.6, 14.43, y + 0.25, 2.9, m); M.caja(0, 14.5, y - 0.2, 10.4, 0.36, 0.3, "acero_estructura", False, 0, "torre")
for x in (-4.75, -1.65, 1.65, 4.75): M.caja(x, 14.6, B, 0.16, HT + 5.0 - B, 0.35, "acero_estructura", False, 0, "torre")
M.caja(0, 14.42, A, 2.6, PISOS * PISO + 3.5, 0.2, "metal_negro", False, 0, "torre"); M.caja(0, 14.56, A + 3, 0.22, PISOS * PISO - 2, 0.08, "neon_rojo", False, 0, "torre")
# --- la base: dos plantas de centro comercial de 104 m de frente, con vidrieras de verdad, el patio de entrada y la terraza encima
Bx, B0z, Bz = 52.0, -20.0, 32.0; PB = 5.4
M.caja(0, (B0z + 25.6) / 2, 0, 2 * Bx - 1, B - 0.5, 25.6 - B0z, "fachada_torre", False, 0, "torre")                          # el cuerpo, 6 m detrás del frente
for y, h in ((0.0, 0.16), (PB - 0.42, 0.84), (B - 0.7, 1.5)): M.caja(0, (25.6 + Bz) / 2, y, 2 * Bx + (0.8 if y > 9 else 0), h, Bz - 25.6 + (0.8 if y > 9 else 0.1), "hormigon_claro" if y else "marmol", False, 0, "torre")
M.caja(0, Bz + 0.42, B - 0.5, 2 * Bx + 0.9, 0.09, 0.05, "neon_ambar", False, 0, "torre"); M.caja(0, Bz + 0.08, PB - 0.05, 2 * Bx, 0.07, 0.05, "neon_ambar", False, 0, "torre")
LOC = [("LIBRERÍA", "libros", "cartel_verde", "tela_crema"), ("CAFÉ", "perfumes", "cartel_ambar", "madera_oscura"), ("JUGUETES", "juguetes", "cartel_rojo", "tela_crema"), ("JOYERÍA", "joyas", "cartel_negro", "cortina_bordo"), ("ELECTRÓNICA", "teles", "cartel_azul", "metal_negro"), ("ROPA", "ropa", "cartel_negro", "tela_crema"),
       ("CINE", "musica", "cartel_rojo", "cortina_bordo"), ("GIMNASIO", "deporte", "cartel_azul", "equipo_blanco"), ("ZAPATOS", "zapatos", "cartel_ambar", "madera_clara"), ("DISCOS", "musica", "cartel_negro", "tela_oscura"), ("CELULARES", "celulares", "cartel_azul", "equipo_blanco"), ("RELOJES", "relojes", "cartel_negro", "madera_oscura")]
PASO = 7.0; k = 0
for lado in (-1, 1):
    for i in range(5):
        x0 = lado * (12.6 + i * PASO); x1 = x0 + lado * PASO; a, b = min(x0, x1) + 0.55, max(x0, x1) - 0.55
        for y in (0.16, PB + 0.42):
            n, q, c, f = LOC[k % len(LOC)]; k += 1
            if lado > 0 and i == 4 and y < 1: continue                                                     # ahí está la bajada a los muelles
            C_.vidriera(M, a, b, 28.6, y, 0, q, n if y > 1 or i % 2 == 0 else "", c, f, h=4.2 if y < 1 else 3.9)
            M.luz("panel", (a + b) / 2, 28.0, y + 3.2, 55, list(CAL if k % 3 else NEU), 7, largo=5); M.caja((a + b) / 2, 26.2, y, b - a, 4.2, 0.1, "vent_calida2", False, 0, "torre")
for i in range(6):
    for lado in (-1, 1): M.caja(lado * (12.6 + i * PASO), 30.2, 0, 0.7, B, 3.4, "hormigon_claro", False, 0, "torre")
    if i < 5:
        for lado in (-1, 1): M.caja(lado * (12.6 + (i + 0.5) * PASO), Bz + 0.9, 4.0, PASO - 1.4, 0.12, 2.0, "metal_negro" if not (lado > 0 and i == 4) else "chapa_gris", False, 0, "toldo")
# el patio de entrada: vidrio de piso a techo, columnas finas, escaleras mecánicas y lámparas
M.caja(0, 25.9, 0.16, 24, B, 0.1, "marmol", False, 0, "torre"); M.caja(0, 26.4, PB - 0.3, 24, 0.5, 1.6, "marmol", False, 0, "torre"); M.caja(0, 27.22, PB + 0.2, 24, 1.0, 0.04, "vidrio_mate", False, 0, "torre")
C_.mecanica(M, -11.6, -2.6, 27.4, 29.0, 0.16, PB + 0.2, "o"); C_.mecanica(M, 2.6, 11.6, 27.4, 29.0, 0.16, PB + 0.2, "e")
for x in range(-12, 13, 3): M.caja(x, 35.2, 0.16, 0.14, B + 2.6, 0.3, "acero_estructura", False, 0, "torre")
for y in (3.0, 5.6, 8.2, 10.8, 13.4): M.caja(0, 35.2, y, 24.2, 0.1, 0.22, "acero_estructura", False, 0, "torre")
for x in (-12, 12): M.caja(x, 31.6, 0.16, 0.2, B + 2.6, 7.2, "acero_estructura", False, 0, "torre")
M.caja(0, 31.6, B + 2.6, 25.0, 0.4, 8.0, "hormigon_claro", False, 0, "torre"); M.caja(0, 0.0 + 34.9, 0.16, 7.2, 0.0 + 2.9, 0.06, "vidrio_luz", False, 0, "torre")
for x, z, y, n in ((-7.5, 30.0, 9.0, 6), (0.0, 31.0, 9.8, 9), (7.5, 30.0, 9.0, 6)): C_.colgantes(M, x, z, y, n, 1.9, 0.5, "oro", 40)
for x in (-8, 0, 8): M.luz("panel", x, 30.5, B + 2.2, 420, list(CAL), 16, largo=6)
C_.fuente(M, 0, 31.5, 0.16, 1.5); [F.planta(M, x, 33.2, 0.16, 3.2, "palmera") for x in (-10, 10, -8, 8)]
# la terraza: baranda, árboles, sombrillas y guirnaldas de luces
M.caja(0, 6, B + 0.2, 2 * Bx, 0.2, 51, "madera_noble", False, 0, "torre")
for x in range(-50, 51, 4):
    if abs(x) > 13: O_.arbolito(M, x + r.uniform(-0.8, 0.8), 28.5 + r.uniform(-1.2, 1.2), B + 0.8, r.uniform(3.2, 4.6)); M.caja(x, 28.5, B + 0.4, 2.4, 0.5, 1.2, "madera_oscura", False, 0, "torre")
for lado in (-1, 1):
    for i in range(4):
        x = lado * (18 + i * 9.0); M.seg([x, B + 0.4, 23], [x, B + 4.4, 23], 0.1, "metal_negro", "torre")
        for q in range(8): M.P("sph", x + lado * (q + 0.5) * 9.0 / 8, 23.0, B + 4.3 - 0.75 * math.sin(math.pi * (q + 0.5) / 8), 0.17, 0.17, 0.17, "farol_on", False, 0, "torre")
        M.luz("foco", x + lado * 4.5, 23.4, B + 3.4, 130, list(CAL), 12); M.torno(x + lado * 4.5, 20.4, B + 0.4, [[0.05, 0], [0.05, 2.4], [1.7, 2.45], [0.1, 3.0], [0, 3.0]], "tela_terracota", "y", 10, "torre")
# el pie de la torre: planta de doble altura, vidriada, sobre la terraza
M.caja(0, 0, B, 52, A - B + 0.4, 22, "vidrio_noche", False, 0, "torre")
# el nombre, grande, sobre la entrada
# corona: borde, tanques, antenas y el nombre
M.caja(0, 0, HT, 60.6, 1.5, 26.6, "fachada_torre", False, 0, "torre")
for (x, z, w, h, d) in ((-20, -3, 8, 3.4, 9), (-9, -6, 5, 4.6, 6), (0, 0, 11, 5.5, 14)): M.caja(x, z, HT + 1.5, w, h, d, "hormigon_claro", False, 0, "torre")
for (x, h) in ((-3.5, 17), (2.5, 11), (-22, 7)): M.seg([x, HT + 5, -2], [x, HT + 5 + h, -2], 0.22, "metal_negro", "torre"); M.P("sph", x, -2, HT + 4.7 + h, 0.7, 0.7, 0.7, "neon_rojo", False, 0, "torre"); M.luz("foco", x, -2, HT + 5.4 + h, 160, [1.0, 0.1, 0.06], 12)
LET = {"M": [(0, 0, 0, 1), (0, 1, 0.5, 0.35), (0.5, 0.35, 1, 1), (1, 1, 1, 0)], "E": [(0, 0, 0, 1), (0, 1, 1, 1), (0, 0.52, 0.8, 0.52), (0, 0, 1, 0)], "R": [(0, 0, 0, 1), (0, 1, 0.75, 1), (0.75, 1, 1, 0.85), (1, 0.85, 1, 0.65), (1, 0.65, 0.75, 0.5), (0.75, 0.5, 0, 0.5), (0.45, 0.5, 1, 0)],
       "I": [(0.5, 0, 0.5, 1)], "D": [(0, 0, 0, 1), (0, 1, 0.65, 1), (0.65, 1, 1, 0.75), (1, 0.75, 1, 0.25), (1, 0.25, 0.65, 0), (0.65, 0, 0, 0)], "A": [(0, 0, 0.5, 1), (0.5, 1, 1, 0), (0.22, 0.4, 0.78, 0.4)], "N": [(0, 0, 0, 1), (0, 1, 1, 0), (1, 0, 1, 1)],
       "O": [(0.25, 0, 0, 0.25), (0, 0.25, 0, 0.75), (0, 0.75, 0.25, 1), (0.25, 1, 0.75, 1), (0.75, 1, 1, 0.75), (1, 0.75, 1, 0.25), (1, 0.25, 0.75, 0), (0.75, 0, 0.25, 0)]}
def nombre(y0, z, alto, w, sep, d, m="neon_ambar"):
    """MERIDIANO en letras de neón con su canal negro atrás. Devuelve el ancho."""
    L = 7 * w + 2 * w * 0.24 + 8 * sep; x = -L / 2
    for c in "MERIDIANO":
        q = w * 0.24 if c == "I" else w
        for (a, b, c2, e) in LET[c]:
            xa, xb = (x + a * q, x + c2 * q) if c != "I" else (x + q / 2, x + q / 2); M.seg([xa, y0 + b * alto, z], [xb, y0 + e * alto, z], d, m, "torre"); M.seg([xa, y0 + b * alto, z - d * 0.7], [xb, y0 + e * alto, z - d * 0.7], d * 1.6, "metal_negro", "torre")
        x += q + sep
    return L
nombre(B + 3.6, 34.8, 3.0, 2.1, 0.75, 0.3); M.luz("panel", 0, 36.4, B + 5.0, 700, [1.0, 0.62, 0.22], 20, largo=18); ANCHO = nombre(HT + 6.6, 14.9, 5.4, 3.4, 1.3, 0.5)
for x in range(-9, 10, 3): M.seg([x, B + 3.0, 34.2], [x, B + 6.4, 34.2], 0.12, "metal_negro", "torre")
for y in (HT + 6.9, HT + 9.3, HT + 11.7): M.seg([-ANCHO / 2, y, 14.3], [ANCHO / 2, y, 14.3], 0.14, "metal_negro", "torre")
for k in range(9): x = -ANCHO / 2 + k * ANCHO / 8; M.seg([x, HT + 1.4, 12.6], [x, HT + 11.8, 14.3], 0.16, "metal_negro", "torre"); M.seg([x, HT + 1.4, 9.0], [x, HT + 9.0, 14.2], 0.12, "metal_negro", "torre")
for x in (-14, 14): M.luz("panel", x, 15.6, HT + 6.0, 900, [1.0, 0.58, 0.20], 25, largo=14)
# --- vereda, boca del EXPRESO 47, bajada a los muelles, calle mojada, autos, faroles
M.piso(-170, -150, 170, 150, 0, "asfalto_mojado", "Calle", 0.2); M.caja(0, 37, 0, 120, 0.14, 13, "hormigon_piso", False, 0, "vereda"); M.caja(0, 72, 0, 240, 0.16, 12, "hormigon_piso", False, 0, "vereda")
X, Y_ = -25.0, 39.6                                                                                        # la boca del tren: techo de vidrio, baranda, escalera y cartel azul
M.caja(X, Y_, 0.145, 6.4, 0.02, 3.0, "metal_negro", False, 0, "torre"); [M.caja(X - 2.9 + 0.42 * i, Y_, 0.15, 0.42, 0.05, 2.6, "farol_on" if i % 4 == 0 else "hormigon_claro", False, 0, "torre") for i in range(14)]
for x in (X - 3.2, X + 3.2):
    for z in (Y_ - 1.5, Y_ + 1.5): M.caja(x, z, 0.14, 0.14, 3.3, 0.14, "metal_negro", False, 0, "torre")
for z in (Y_ - 1.5, Y_ + 1.5): M.caja(X, z, 0.14, 6.4, 1.05, 0.06, "vidrio_luz", False, 0, "torre"); M.caja(X, z, 1.2, 6.5, 0.07, 0.1, "acero_brillo", False, 0, "torre")
M.caja(X, Y_, 3.4, 7.2, 0.16, 3.8, "metal_negro", False, 0, "torre"); M.caja(X, Y_, 3.36, 6.2, 0.05, 2.6, "panel_luz", False, 0, "torre"); M.cartel("EXPRESO 47", X, Y_ + 1.93, 3.86, 0, 5.4, 0.8, "cartel_azul"); M.luz("panel", X, Y_, 3.2, 160, list(FRI), 9, largo=5)
M.seg([X + 4.4, 0.14, Y_ + 1.6], [X + 4.4, 5.4, Y_ + 1.6], 0.14, "metal_negro", "torre"); M.torno(X + 4.4, Y_ + 1.72, 5.4, [[0, 0], [0.62, 0], [0.62, 0.12], [0, 0.12]], "neon_azul", "z", 28, "torre"); M.cartel("47", X + 4.4, Y_ + 1.92, 5.4, 0, 0.7, 0.5, "cartel_azul")
M.caja(44.1, 34.2, 0.0, 5.8, 0.03, 6.4, "metal_negro", False, 0, "torre"); M.caja(44.1, 31.9, 0.0, 5.7, 4.0, 0.1, "vent_naranja", False, 0, "torre"); M.cartel("MUELLES DE CARGA", 44.1, 32.5, 4.5, 0, 4.6, 0.6, "cartel_ambar"); M.luz("foco", 44.1, 36, 3.2, 260, [1.0, 0.55, 0.2], 13); O_.camion(M, 39.0, 42.6, 0.0, 180, abierto=False)
for x in (-46, -36, -15, 15, 24, 33): O_.arbolito(M, x, 41.6, 0.14, 4.6); M.luz("spot", x, 42.6, 0.3, 90, list(CAL), 9, cono=70, a=[x, 6, 41.6])
for x in range(-100, 101, 9): M.caja(x, 52, 0.005, 4.2, 0.012, 0.22, "pintura_blanca", False, 0, "piso_pintado")
for k, x in enumerate((-70, -52, -33, -14, 8, 27, 46, 66)):
    lado = 46.6 if k % 2 else 57.4; F.auto(M, x, lado, 0, 90 if lado < 50 else 270, tipo=("sedan", "suv")[k % 2], m=("auto_negro", "auto_gris", "auto_azul", "auto_blanco")[k % 4]); s = 1 if lado < 50 else -1
    for q in (-0.6, 0.6): M.caja(x + s * 2.35, lado + q, 0.6, 0.06, 0.16, 0.34, "farol_on", False, 0, "auto"); M.caja(x - s * 2.35, lado + q, 0.7, 0.06, 0.12, 0.34, "neon_rojo", False, 0, "auto")
    M.luz("spot", x + s * 2.6, lado, 0.8, 260, [1.0, 0.93, 0.8], 25, cono=55, a=[x + s * 20, 0.0, lado]); M.luz("foco", x - s * 3.0, lado, 0.7, 22, [1.0, 0.08, 0.05], 6)
for x in range(-88, 89, 22):
    for z, s in ((43.4, 1), (66.4, -1)): M.seg([x, 0, z], [x, 8, z], 0.16, "metal_negro", "farola"); M.seg([x, 8, z], [x, 8.3, z + s * 2.2], 0.12, "metal_negro", "farola"); M.caja(x, z + s * 2.3, 8.2, 0.35, 0.1, 0.8, "farol_on", False, 0, "farola"); M.luz("spot", x, z + s * 2.3, 8.0, 900, [1.0, 0.66, 0.34], 25, cono=120, a=[x, 0, z + s * 2.3])
# --- la ciudad: torres más bajas, con sus ventanas; las del frente enmarcan la toma
for (x, z, w, h, d, p) in ((-64, -34, 34, 62, 30, 0.30), (62, -38, 32, 78, 34, 0.26), (-52, -84, 36, 104, 30, 0.22), (50, -88, 38, 122, 30, 0.2), (-14, -72, 40, 70, 28, 0.25), (20, -110, 44, 128, 30, 0.18), (-106, -46, 36, 82, 40, 0.24), (106, -48, 34, 90, 40, 0.22), (-100, -100, 44, 120, 36, 0.15), (98, -104, 46, 140, 36, 0.15)):
    Z.edificio(M, x, z, 0, w, h, d, "fachada_b" if r.random() < 0.5 else "fachada_c", r, None, p)
# --- el helicóptero llega con el reflector sobre la azotea
HX, HZ, HY = 22.0, 44.0, 98.0
helicoptero(M, HX, HZ, HY, 215, giro=33, incl=-9); M.luz("spot", HX - 1.4, HZ - 2.6, HY + 0.4, 60000, [0.86, 0.94, 1.0], 80, cono=17, a=[14.0, HT - 16.0, 13.0]); M.luz("foco", HX, HZ, HY - 0.4, 120, [1.0, 0.15, 0.1], 14); M.luz("foco", HX + 3, HZ + 4, HY + 5, 900, [0.55, 0.7, 1.0], 40)
M.luz("spot", -80, 80, 120, 160000, [0.45, 0.60, 1.0], 300, cono=60, a=[0, 40, 0])                                                                          # luna
M.portales = []; M.equipo("A", 0, 0, [(0, 20)]); M.equipo("B", 0, 0, [(0, 24)])
M.foto("portada", [-62.0, 1.7, 99.0], [4.0, 50.0, 4.0], 15, foco=None, niebla=0.0013, prop=9 / 16); M.foto("alta", [70.0, 74.0, 118.0], [-4.0, 48.0, 4.0], 21, niebla=0.0013); M.foto("vertical", [-40.0, 1.7, 92.0], [0.0, 53.0, 0.0], 15, niebla=0.0013, prop=1.25)
M.foto("entrada", [-39.0, 1.7, 61.0], [-3.0, 8.4, 30.0], 18, niebla=0.0010, prop=9 / 16)
M.zf = [{"id": "z00", "rect": [-1, -1, 1, 1], "y0": 0, "y1": 1, "y": 0, "ppm": 1, "n": "-"}]
M.cerrar(apagada=0, cielo=None, ambiente_color=[0.010, 0.016, 0.034], relleno=0.0, expo=0.7, luz_k=1.0)
