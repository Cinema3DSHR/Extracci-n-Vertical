"""AVIÓN DE CARGA (30/12/2026): bodega de un carguero gigante en vuelo, con la rampa abierta al cielo. Mapa propio (OPERACIONES), modo TOMA DEL AVIÓN.
El trazado sale del dibujo del dueño (once bloques, casi simétricos girando 180°): la rampa al oeste (x −), la cabina al este (x +).
   x −33 … −23  RAMPA (atacantes) · −23 … 23  BODEGA (A carga · B central · C acceso a cabina) · 23 … 32  CABINA DE TRIPULACIÓN (defensores)

Dos geometrías de la misma cosa:
  · mapa.json      la DETALLADA (tornillos, tablas, cinchas, pliegues): va al horno de Cinema3DSHR y nunca al teléfono;
  · liviano.json   la MÍNIMA (caras planas): tools/mapas/avion_liviano.py le saca a cada cara la foto de lo horneado. Es lo único que dibuja el juego.
Uso: python3 tools/mapas/avion.py && python3 tools/mapas/validar.py avion --nav"""
import json, math, os, random
from kit import Mapa, RAIZ
X0, XR, X1, XC = -33.0, -23.0, 23.0, 32.0                             # punta de la rampa, bisagra, mamparo, fondo de la cabina
AN, AR, AC = 8.9, 8.62, 6.0                                            # medio ancho: bodega, rampa, cabina
M = Mapa("avion", "AVIÓN DE CARGA", [-35, -11, 69, 22], {"PB": 0.0}, 6.8, semilla=17, ppm=75)
R = random.Random(17)
PERFIL = [(8.95, 0.0), (9.25, 1.25), (9.15, 2.5), (8.65, 3.65), (7.7, 4.7), (6.25, 5.55), (4.4, 6.2), (2.25, 6.6), (0.0, 6.72)]      # casco: medio perfil (z, y)
BAJA = 0.13                                                            # la rampa cae 13 cm por metro (7,4°): 1,30 m en la punta
yr = lambda x: min(0.0, (x - XR) * BAJA)
CASCO = [(-z, y) for z, y in PERFIL] + PERFIL[-2::-1]                 # entero, de la pared norte (z −) a la sur

# ---------------------------------------------------------------- la geometría mínima
L = []
def cara(pts, ho=0.08, de=1.0, n=""):
    """Polígono plano convexo; se ve del lado desde donde los puntos van al revés del reloj."""
    L.append({"p": [[round(float(c), 4) for c in q] for q in pts], "ho": ho, "de": de, "n": n})
def Lcaja(x, z, y0, w, h, d, rot=0.0, caras="nsoea", ho=0.10, de=1.4, n="caja"):
    r = math.radians(rot); cs, sn = math.cos(r), math.sin(r); hw, hd = w / 2, d / 2; y1 = y0 + h
    P = lambda a, b, y: [x + a * cs - b * sn, y, z + a * sn + b * cs]
    Q = {"s": [P(-hw, hd, y0), P(hw, hd, y0), P(hw, hd, y1), P(-hw, hd, y1)], "n": [P(hw, -hd, y0), P(-hw, -hd, y0), P(-hw, -hd, y1), P(hw, -hd, y1)],
         "e": [P(hw, hd, y0), P(hw, -hd, y0), P(hw, -hd, y1), P(hw, hd, y1)], "o": [P(-hw, -hd, y0), P(-hw, hd, y0), P(-hw, hd, y1), P(-hw, -hd, y1)],
         "a": [P(-hw, hd, y1), P(hw, hd, y1), P(hw, -hd, y1), P(-hw, -hd, y1)], "b": [P(-hw, -hd, y0), P(hw, -hd, y0), P(hw, hd, y0), P(-hw, hd, y0)]}
    for k in caras: cara(Q[k], ho, de * (0.75 if k == "a" and y1 > 1.7 else 1.0), n)
def Lbarra(a, b, lado, ho=0.05, de=1.0, n="barra"):
    """Barra de sección cuadrada entre dos puntos (cuatro caras)."""
    u = [b[k] - a[k] for k in range(3)]; Lg = math.sqrt(sum(q * q for q in u)); u = [q / Lg for q in u]; r = [0, 1, 0] if abs(u[1]) < 0.9 else [1, 0, 0]
    cz = lambda p, q: [p[1] * q[2] - p[2] * q[1], p[2] * q[0] - p[0] * q[2], p[0] * q[1] - p[1] * q[0]]
    p = cz(u, r); m = math.sqrt(sum(q * q for q in p)); p = [q / m for q in p]; q_ = cz(u, p); h = lado / 2
    V = lambda t, s1, s2: [t[k] + p[k] * s1 * h + q_[k] * s2 * h for k in range(3)]
    for (s1, s2), (t1, t2) in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))): cara([V(a, t1, t2), V(a, s1, s2), V(b, s1, s2), V(b, t1, t2)], ho, de, n)

# ---------------------------------------------------------------- piezas chicas (sólo para la foto)
def tornillo(x, y, z, eje="y", d=0.032): t = [d, d, d]; t["xyz".index(eje)] = 0.012; M.caja(x, z, y - (0 if eje == "y" else t[1] / 2), *t, "acero_brillo", False, 0, "tornillo")
def giro(x, z, rot):
    r = math.radians(rot); cs, sn = math.cos(r), math.sin(r); return lambda a, b: (x + a * cs - b * sn, z + a * sn + b * cs)
def malla_caja(G, y0, f, nx, ny, cara_, m, tag="mueble"):
    """Una cara hecha de cuadritos: f(u, v) → (a, y, b) en el lugar propio de la pieza (para lonas con pliegues)."""
    v, q = [], []
    for j in range(ny + 1):
        for i in range(nx + 1): a, y, b = f(i / nx, j / ny); x, z = G(a, b); v.append([x, y0 + y, z])
    for j in range(ny):
        for i in range(nx): k = j * (nx + 1) + i; q.append([k, k + 1, k + nx + 2, k + nx + 1] if cara_ else [k, k + nx + 1, k + nx + 2, k + 1])
    M.malla(v, q, m, tag, suave=True)
def cincha(G, y0, w, h, d, a, eje="x", m="correa_amarilla", an=0.055, e=0.012, traba=True, rot=0):
    """Cincha que abraza un bulto: sube por un lado, cruza por arriba y baja por el otro."""
    if eje == "x": T = [((a, d / 2 + e / 2), (an, h, e)), ((a, -d / 2 - e / 2), (an, h, e)), ((a, 0), (an, e, d + 2 * e))]
    else: T = [((w / 2 + e / 2, a), (e, h, an)), ((-w / 2 - e / 2, a), (e, h, an)), ((0, a), (w + 2 * e, e, an))]
    for k, ((p, q), t) in enumerate(T): x, z = G(p, q); M.caja(x, z, y0 + (h if k == 2 else 0), *t, m, False, rot, "cincha")
    if traba:                                                          # la trinquete: chapita, palanca y dos remaches
        for s in (1, -1):
            x, z = G(a, s * (d / 2 + 0.025)) if eje == "x" else G(s * (w / 2 + 0.025), a); t = (0.085, 0.13, 0.035) if eje == "x" else (0.035, 0.13, 0.085)
            M.caja(x, z, y0 + h * 0.52, *t, "acero_cepillado", False, rot, "traba"); x, z = G(a, s * (d / 2 + 0.045)) if eje == "x" else G(s * (w / 2 + 0.045), a); t = (0.06, 0.09, 0.012) if eje == "x" else (0.012, 0.09, 0.06); M.caja(x, z, y0 + h * 0.52 + 0.035, *t, "metal_negro", False, rot, "traba")
def solido(x, z, y0, w, h, d, rot=0): M.bloque(x, z, y0, w, h, d, rot, tag="cajon", a_proposito=True)

# ---------------------------------------------------------------- los bultos
def pallet(x, z, w, d, rot):
    """Bandeja de aluminio 463L: canto con argollas."""
    G = giro(x, z, rot); M.caja(x, z, 0.0, w, 0.055, d, "alu_bandeja", False, rot, "mueble")
    for s in (1, -1):
        n = max(2, int(w / 0.55))
        for k in range(n): p = G(-w / 2 + (k + 0.5) * w / n, s * (d / 2 - 0.045)); M.torno(p[0], p[1], 0.055, [[0.018, 0], [0.032, 0.004], [0.032, 0.014], [0.018, 0.018]], "acero_brillo", lados=10, tag="mueble")
        n = max(2, int(d / 0.55))
        for k in range(n): p = G(s * (w / 2 - 0.045), -d / 2 + (k + 0.5) * d / n); M.torno(p[0], p[1], 0.055, [[0.018, 0], [0.032, 0.004], [0.032, 0.014], [0.018, 0.018]], "acero_brillo", lados=10, tag="mueble")
def lona(x, z, w, h, d, rot=0, m="lona_oliva", cinchas=2, red=False, y0=0.0, bandeja=True, texto=None):
    """Carga tapada con lona: pliegues de verdad, orillo con ojales, cinchas y, si va, red amarilla."""
    G = giro(x, z, rot); b0 = y0 + (0.055 if bandeja else 0.0); H = h - (0.055 if bandeja else 0.0)
    if bandeja: pallet(x, z, w + 0.16, d + 0.16, rot)
    fa = [R.uniform(0, 6.28) for _ in range(8)]; e = 0.038
    def pl(t, u): return e * (0.42 * math.sin(t * 7.1 + fa[0] + u * 1.7) * u + 0.34 * math.sin(t * 13.7 + fa[1] - u * 2.3) * u ** 1.5 + 0.24 * math.sin(t * 3.1 + u * 5 + fa[2]))      # u: 0 arriba … 1 abajo
    for s in (1, -1):
        malla_caja(G, b0, lambda u, v, s=s: ((u - 0.5) * w, v * H, s * (d / 2 - 0.04 + pl(u * w, 1 - v))), max(8, int(w / 0.07)), max(8, int(H / 0.09)), s > 0, m)
        malla_caja(G, b0, lambda u, v, s=s: (s * (w / 2 - 0.04 + pl(u * d + 3, 1 - v)), v * H, (u - 0.5) * d), max(8, int(d / 0.07)), max(8, int(H / 0.09)), s < 0, m)
    malla_caja(G, b0, lambda u, v: ((u - 0.5) * w, H - 0.012 + 0.014 * math.sin(u * w * 4.1 + fa[3]) * math.sin(v * d * 3.3 + fa[4]) - 0.02 * max(0, 2 * abs(u - 0.5) - 0.9) * 10 * 0.5, (0.5 - v) * d), max(8, int(w / 0.12)), max(8, int(d / 0.12)), True, m)
    for s in (1, -1):                                                  # orillo de abajo, con ojales
        p = G(0, s * (d / 2 - 0.005)); M.caja(p[0], p[1], b0 + 0.02, w * 0.99, 0.05, 0.05, m, False, rot, "mueble"); p = G(s * (w / 2 - 0.005), 0); M.caja(p[0], p[1], b0 + 0.02, 0.05, 0.05, d * 0.99, m, False, rot, "mueble")
        for k in range(int(w / 0.4)): p = G(-w / 2 + 0.2 + k * 0.4, s * (d / 2 + 0.022)); M.caja(p[0], p[1], b0 + 0.03, 0.03, 0.03, 0.008, "acero_brillo", False, rot, "mueble")
    for k in range(cinchas): cincha(G, b0, w, H, d, -w / 2 + (k + 0.5) * w / cinchas, "x", rot=rot)
    if d > 1.5:
        for k in range(max(1, int(d / 1.5))): cincha(G, b0, w, H, d, -d / 2 + (k + 0.5) * d / max(1, int(d / 1.5)), "z", rot=rot)
    if red:                                                            # red de carga: cintas cruzadas
        for k in range(1, int(H / 0.42) + 1):
            y = b0 + H - k * 0.42
            if y < b0 + 0.1: break
            for s in (1, -1): p = G(0, s * (d / 2 + 0.012)); M.caja(p[0], p[1], y, w + 0.04, 0.035, 0.012, "correa_amarilla", False, rot, "red"); p = G(s * (w / 2 + 0.012), 0); M.caja(p[0], p[1], y, 0.012, 0.035, d + 0.04, "correa_amarilla", False, rot, "red")
        n = max(2, int(w / 0.45))
        for k in range(n): cincha(G, b0, w, H, d, -w / 2 + (k + 0.5) * w / n, "x", an=0.035, traba=False, rot=rot)
    solido(x, z, y0, w, h, d, rot); Lcaja(x, z, y0, w + 0.02, h, d + 0.02, rot, ho=0.16, n="lona")
def madera(x, z, w, h, d, rot=0, y0=0.0, texto="FRÁGIL", cruz=True, cinchas=0):
    """Cajón de madera: tablas separadas, marco, riostras, cantoneras de hierro, clavos y letras de esténcil."""
    G = giro(x, z, rot); e = 0.028; b = y0 + 0.09
    for k in (-1, 0, 1): p = G(k * (w / 2 - 0.09), 0); M.caja(p[0], p[1], y0, 0.1, 0.09, d, "madera_avion_l", False, rot, "mueble")
    h2 = h - 0.09; nt = max(3, int(h2 / 0.16)); M.caja(x, z, b, w - 0.1, h2 - 0.02, d - 0.1, "madera_oscura", False, rot, "mueble")
    for k in range(nt):
        th = h2 / nt; y = b + k * th
        for s in (1, -1):
            p = G(0, s * (d / 2 - 0.045)); M.caja(p[0], p[1], y + 0.004, w - 0.06, th - 0.008, 0.022 + R.uniform(0, 0.006), R.choice(("madera_avion", "madera_avion", "madera_avion_b")), False, rot, "mueble")
            p = G(s * (w / 2 - 0.045), 0); M.caja(p[0], p[1], y + 0.004, 0.022 + R.uniform(0, 0.006), th - 0.008, d - 0.06, R.choice(("madera_avion", "madera_avion_b")), False, rot, "mueble")
    na = max(3, int(w / 0.17))
    for k in range(na): p = G(-w / 2 + (k + 0.5) * w / na, 0); M.caja(p[0], p[1], y0 + h - 0.03, w / na - 0.008, 0.026 + R.uniform(0, 0.004), d - 0.02, R.choice(("madera_avion", "madera_avion_b")), False, rot, "mueble")
    def marco(fr, ancho, cara_x):
        """marco y riostras de un costado: fr(a, sobresale) → (x, z)"""
        t = (lambda a_, h_: (a_, h_, e)) if not cara_x else (lambda a_, h_: (e, h_, a_)); npa = max(1, round(ancho / 1.25)); an = 0.095
        for y in (b, y0 + h - 0.03 - an): p = fr(0, 0); M.caja(p[0], p[1], y, *t(ancho, an), "madera_avion_l", False, rot, "mueble")
        for k in range(npa + 1): a = -ancho / 2 + an / 2 + k * (ancho - an) / npa; p = fr(a, 0.002); M.caja(p[0], p[1], b, *t(an, h2 - 0.03), "madera_avion_l", False, rot, "mueble"); [M.caja(*fr(a + q, 0.018), y0 + yy, 0.014, 0.014, 0.014, "metal_negro", False, rot, "clavo") for q in (-0.025, 0.025) for yy in (0.13, 0.165, h - 0.08, h - 0.115)]
        if cruz and h > 0.9:
            for k in range(npa): a0 = -ancho / 2 + an + k * (ancho - an) / npa; a1 = a0 + (ancho - an) / npa - an; a0, a1 = (a0, a1) if k % 2 else (a1, a0); p, q = fr(a0, -0.004), fr(a1, -0.004); M.seg([p[0], b + an, p[1]], [q[0], y0 + h - 0.03 - an, q[1]], 0.05, "madera_avion_l", "mueble", True)
    for s in (1, -1): marco(lambda a, o, s=s: G(a, s * (d / 2 - 0.018 + o)), w, False); marco(lambda a, o, s=s: G(s * (w / 2 - 0.018 + o), a), d, True)
    for s1 in (1, -1):
        for s2 in (1, -1):                                             # cantoneras
            for y in (y0 + 0.09, y0 + h - 0.16): p = G(s1 * (w / 2 - 0.05), s2 * (d / 2 - 0.05)); M.caja(p[0], p[1], y, 0.115, 0.15, 0.115, "acero_estructura", False, rot, "mueble")
    if texto:
        for s in (1, -1): p = G(0, s * (d / 2 + 0.002)); M.cartel(texto, p[0], p[1], y0 + h * 0.52, (rot + (0 if s > 0 else 180)) % 360, min(w * 0.42, 1.0), 0.2, "estencil")
    for k in range(cinchas): cincha(G, y0, w, h, d, -w / 2 + (k + 0.5) * w / cinchas, "x", rot=rot)
    solido(x, z, y0, w, h, d, rot); Lcaja(x, z, y0, w, h, d, rot, ho=0.12, n="madera")
def armas(x, z, w, h, d, rot=0, y0=0.0, m="caja_verde", texto="MISIL AT-9", correas=3, sub="2 UNIDADES · 146 KG"):
    """Caja rígida de armamento: base y tapa con nervaduras, cantos reforzados, trabas, manijas y correas."""
    G = giro(x, z, rot); ta = min(0.30, h * 0.34); c = 0.035; hb = h - ta
    M.caja(x, z, y0 + 0.03, w - 2 * c, hb - 0.05, d - 2 * c, m, False, rot, "mueble"); M.caja(x, z, y0 + hb + 0.01, w - 2 * c, ta - 0.045, d - 2 * c, m, False, rot, "mueble"); M.caja(x, z, y0 + h - 0.05, w - 0.16, 0.05, d - 0.16, m, False, rot, "mueble")
    for y, hh in ((y0, 0.075), (y0 + hb - 0.045, 0.05), (y0 + hb + 0.008, 0.05)): M.caja(x, z, y, w, hh, d, m, False, rot, "mueble")      # zócalo y los dos labios del cierre
    M.caja(x, z, y0 + hb, w - 0.02, 0.012, d - 0.02, "goma", False, rot, "mueble")                         # burlete
    n = max(2, int(w / 0.42))
    for k in range(n + 1):
        a = -w / 2 + 0.05 + k * (w - 0.1) / n
        for s in (1, -1):
            p = G(a, s * (d / 2 - 0.02)); M.caja(p[0], p[1], y0 + 0.07, 0.05, hb - 0.11, 0.032, m, False, rot, "mueble"); M.caja(p[0], p[1], y0 + hb + 0.05, 0.05, ta - 0.09, 0.032, m, False, rot, "mueble")
    n2 = max(1, int(d / 0.5))
    for k in range(n2 + 1):
        a = -d / 2 + 0.05 + k * (d - 0.1) / n2
        for s in (1, -1): p = G(s * (w / 2 - 0.02), a); M.caja(p[0], p[1], y0 + 0.07, 0.032, hb - 0.11, 0.05, m, False, rot, "mueble"); M.caja(p[0], p[1], y0 + hb + 0.05, 0.032, ta - 0.09, 0.05, m, False, rot, "mueble")
    nt = max(2, int(w / 0.9))
    for k in range(nt):                                                # trabas de los dos lados
        for s in (1, -1):
            a = -w / 2 + (k + 0.5) * w / nt; p = G(a, s * (d / 2 + 0.008)); M.caja(p[0], p[1], y0 + hb - 0.09, 0.075, 0.15, 0.02, "acero_cepillado", False, rot, "traba"); p = G(a, s * (d / 2 + 0.022)); M.caja(p[0], p[1], y0 + hb - 0.075, 0.05, 0.075, 0.012, "metal_negro", False, rot, "traba")
            [M.caja(*G(a + q, s * (d / 2 + 0.02)), y0 + hb + 0.035, 0.012, 0.012, 0.008, "acero_brillo", False, rot, "tornillo") for q in (-0.024, 0.024)]
    for s in (1, -1):                                                  # manijas de las puntas
        for q in (-0.13, 0.13): p = G(s * (w / 2 + 0.012), q); M.caja(p[0], p[1], y0 + hb * 0.5, 0.03, 0.05, 0.03, "acero_cepillado", False, rot, "mueble")
        a, b = G(s * (w / 2 + 0.03), -0.13), G(s * (w / 2 + 0.03), 0.13); M.seg([a[0], y0 + hb * 0.5 + 0.02, a[1]], [b[0], y0 + hb * 0.5 + 0.02, b[1]], 0.022, "goma", "mueble")
        p = G(-w * 0.0, s * (d / 2 - 0.028 + 0.012)); M.cartel(texto, p[0], p[1], y0 + hb * 0.40, (rot + (0 if s > 0 else 180)) % 360, min(0.9, w * 0.36), 0.2, "estencil_caja", sub)
        p = G(w * 0.33, s * (d / 2 - 0.028 + 0.012)); M.cartel("!", p[0], p[1], y0 + hb * 0.40, (rot + (0 if s > 0 else 180)) % 360, 0.17, 0.17, "cartel_ambar_v")
    for k in range(correas): cincha(G, y0, w, h, d, -w / 2 + (k + 0.5) * w / correas + 0.12, "x", "correa_arena", 0.06, rot=rot)
    solido(x, z, y0, w, h, d, rot); Lcaja(x, z, y0, w, h, d, rot, ho=0.12, n="armas")

# ================================================================ PISO: placas, rodillos, argollas
M.piso(XR, -AN, X1, AN, 0.0, "avion_piso", "Bodega", losa=0); M.rampa(X0, -AR, XR, AR, yr(X0), 0.0, "e", "avion_piso", "Rampa", 0.02); M.rampas[-1]["al_vacio"] = True; M.piso(X1, -AC, XC, AC, 0.0, "goma_piso", "Cabina", losa=0)
RIELES = (-7.35, -5.0, -2.75, -0.95, 0.95, 2.75, 5.0, 7.35)
for z in RIELES:                                                       # vías de rodillos: canal y un rodillo cada 25 cm
    x0 = XR + 0.35
    M.caja((x0 + X1) / 2 - 0.1, z, 0.001, X1 - x0 - 0.5, 0.004, 0.30, "alu_claro", False, 0, "piso_pintado")
    for s in (-1, 1): M.caja((x0 + X1) / 2 - 0.1, z + s * 0.155, 0.0, X1 - x0 - 0.5, 0.013, 0.02, "acero_brillo", False, 0, "piso_pintado")
    for k in range(int((X1 - x0 - 0.6) / 0.25)):
        x = x0 + 0.1 + k * 0.25
        if k % 4 == 3: M.caja(x, z, 0.004, 0.085, 0.004, 0.11, "goma", False, 0, "piso_pintado"); tornillo(x + 0.075, 0.004, z + 0.1); tornillo(x + 0.075, 0.004, z - 0.1)      # agujero de traba
        else: M.seg([x, 0.004, z - 0.085], [x, 0.004, z + 0.085], 0.03, "acero_brillo", "rodillo")
for k in range(int((X1 - XR) / 1.9167) + 1):                           # juntas de las placas y sus tornillos
    x = XR + k * 1.9167; M.caja(x, 0, 0.0005, 0.012, 0.002, 2 * AN, "goma", False, 0, "piso_pintado")
    for j in range(-22, 23):
        z = j * 0.4
        if min(abs(z - q) for q in RIELES) > 0.2: tornillo(x + 0.055, 0.0, z); tornillo(x - 0.055, 0.0, z)
    if k < 24:
        for z in (-8.35, -6.2, -3.85, -1.85, 0.0, 1.85, 3.85, 6.2, 8.35):                                 # argolla de amarre en su cazoleta
            xa = x + 0.96; M.torno(xa, z, 0.0, [[0.0, 0.003], [0.075, 0.003], [0.085, 0.008], [0.105, 0.008], [0.11, 0.0]], "acero_brillo", lados=18, tag="argolla"); M.torno(xa, z, 0.004, [[0.0, 0.002], [0.07, 0.002]], "goma", lados=18, tag="argolla")
            pts = [(xa + 0.052 * math.cos(q * math.pi / 5), z + 0.052 * math.sin(q * math.pi / 5)) for q in range(11)]; [M.seg([a, 0.012, b], [c, 0.012, d], 0.014, "acero_cepillado", "argolla") for (a, b), (c, d) in zip(pts, pts[1:])]
for z in (-6.2, -3.85, -1.85, 1.85, 3.85, 6.2): M.caja(0, z, 0.0005, X1 - XR, 0.002, 0.01, "goma", False, 0, "piso_pintado")
for s in (-1, 1): M.franja(XR + 0.3, s * 8.02, X1 - 0.1, s * 8.10, 0.0, "pintura_amarilla")
for x, t in ((-11.6, "A"), (4.55, "B"), (12.2, "C")): M.pintado(t, x, -3.4 if t != "B" else -3.6, 0.001, 1.3, 1.5, 90, "pintura_blanca")
M.pintado("NO DETENERSE", -21.9, -1.6, 0.001, 3.0, 0.42, 90, "pintura_amarilla")
for a, b in ((XR, -11.5), (-11.5, 0.0), (0.0, 11.5), (11.5, X1)):
    for z0, z1 in ((-AN, -2.97), (-2.97, 2.97), (2.97, AN)): cara([[a, 0, z1], [b, 0, z1], [b, 0, z0], [a, 0, z0]], 0.04, 1.0, "piso")
cara([[X1, 0, AC], [XC, 0, AC], [XC, 0, -AC], [X1, 0, -AC]], 0.04, 1.0, "piso")

# ================================================================ RAMPA de carga: del ancho del piso, baja desde la bisagra. Se arma plana y al final se inclina todo junto
P0, L0 = len(M.partes), len(L); XT = X0 + 0.55                        # XT: donde empiezan las lengüetas de la punta
for z in RIELES:                                                       # las mismas vías de la bodega siguen por la rampa
    M.caja((XT + XR) / 2, z, 0.001, XR - XT - 0.7, 0.004, 0.30, "alu_claro", False, 0, "piso_pintado")
    for q in (-1, 1): M.caja((XT + XR) / 2, z + q * 0.155, 0.0, XR - XT - 0.7, 0.013, 0.02, "acero_brillo", False, 0, "piso_pintado")
    for k in range(int((XR - XT - 0.9) / 0.25)): x = XT + 0.45 + k * 0.25; M.seg([x, 0.004, z - 0.085], [x, 0.004, z + 0.085], 0.03, "acero_brillo", "rodillo")
for a, b in zip(RIELES, RIELES[1:]):                                   # chapa con tacos antideslizantes entre vía y vía
    z, w = (a + b) / 2, b - a - 0.5
    for k in range(int((XR - XT - 1.0) / 0.19)): M.caja(XT + 0.55 + k * 0.19, z, 0.001, 0.045, 0.012, w, "avion_costilla", False, 0, "taco")
for x in (-31.0, -29.1, -27.2, -25.3): M.caja(x, 0, 0.0005, 0.014, 0.002, 2 * AR - 0.6, "goma", False, 0, "piso_pintado"); [tornillo(x + q, 0.0, -8.1 + k * 0.45) for q in (-0.07, 0.07) for k in range(37)]
for q in (-1, 1):                                                      # largueros de los bordes: canto alto con franja de peligro, como en la foto
    z = q * (AR - 0.13); M.caja((X0 + XR) / 2, z, 0.0, XR - X0, 0.20, 0.26, "avion_costilla", False, 0, "canto_rampa"); M.caja((X0 + XR) / 2, z, 0.20, XR - X0 - 0.1, 0.006, 0.24, "franja_peligro", False, 0, "piso_pintado")
    for k in range(24): tornillo(X0 + 0.3 + k * 0.41, 0.1, z - q * 0.135, "z", 0.03)
    Lcaja((X0 + XR) / 2, z, 0.0, XR - X0, 0.206, 0.26, 0, "nsoa", 0.04, 0.9, "canto")
M.franja(XT - 0.05, -AR + 0.27, XT + 0.33, AR - 0.27, 0.004)
for k in range(9):                                                     # lengüetas de la punta, por donde suben los vehículos
    z = -AR + 0.27 + (k + 0.5) * (2 * AR - 0.54) / 9; w = (2 * AR - 0.54) / 9 - 0.12; M.caja(X0 + 0.24, z, 0.0, 0.48, 0.03, w, "alu_bandeja", False, 0, "piso_pintado"); [M.caja(X0 + 0.50, z + q * w * 0.3, 0.0, 0.10, 0.06, 0.16, "acero_cepillado", False, 0, "bisagra") for q in (-1, 1)]; [M.caja(X0 + 0.08 + q * 0.1, z, 0.03, 0.03, 0.008, w - 0.1, "acero_cepillado", False, 0, "taco") for q in range(4)]
M.caja((X0 + XR) / 2, 0, -0.42, XR - X0, 0.40, 2 * AR, "avion_costilla", False, 0, "losa")
for x0, x1 in ((X0, -28.0), (-28.0, XR)):
    for z0, z1 in ((-AR + 0.26, -2.8), (-2.8, 2.8), (2.8, AR - 0.26)): cara([[x0, 0, z1], [x1, 0, z1], [x1, 0, z0], [x0, 0, z0]], 0.05, 1.0, "rampa")
cara([[X0, -0.42, -AR], [X0, -0.42, AR], [X0, 0, AR], [X0, 0, -AR]], 0.06, 0.8, "canto")
for q in (-1, 1): g = [[X0, -0.42, q * AR], [XR, -0.42, q * AR], [XR, 0.2, q * AR], [X0, 0.2, q * AR]]; cara(g if q > 0 else g[::-1], 0.06, 0.5, "canto")
def linea(a, b):
    """Línea de seguridad: postes desmontables y dos cinchas (frena a los cuerpos, no a las balas)."""
    Lg = math.dist(a, b); n = max(1, round(Lg / 2.4)); P = [(a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n) for k in range(n + 1)]
    for x, z in P: M.seg([x, 0, z], [x, 1.1, z], 0.05, "amarillo_maquina", "baranda"); M.torno(x, z, 0.0, [[0.0, 0.02], [0.07, 0.02], [0.08, 0.0]], "acero_cepillado", lados=12, tag="baranda"); Lbarra([x, 0, z], [x, 1.1, z], 0.05, 0.05, 1.0, "poste")
    for p, q in zip(P, P[1:]):
        for y in (0.55, 1.03):
            m_ = [(p[0] + q[0]) / 2, y - 0.045, (p[1] + q[1]) / 2]; r = math.degrees(math.atan2(q[1] - p[1], q[0] - p[0])); L2 = math.dist(p, q) / 2
            for u, v in (([p[0], y, p[1]], m_), (m_, [q[0], y, q[1]])): M.malla([[u[0], u[1] - 0.025, u[2]], [v[0], v[1] - 0.025, v[2]], [v[0], v[1] + 0.025, v[2]], [u[0], u[1] + 0.025, u[2]]], [[0, 1, 2, 3], [3, 2, 1, 0]], "correa_amarilla", "baranda")
            for s in (1, -1): f = [[p[0], y - 0.035, p[1]], [q[0], y - 0.035, q[1]], [q[0], y + 0.015, q[1]], [p[0], y + 0.015, p[1]]]; cara(f if s > 0 else f[::-1], -1, 1.0, "cinta")
    M.bloque((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, 0, max(abs(a[0] - b[0]), 0.08), 1.15, max(abs(a[1] - b[1]), 0.08), 0, jugador=True, tag="baranda")
    M.bloque((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, 1.15, max(abs(a[0] - b[0]), 0.08), 2.0, max(abs(a[1] - b[1]), 0.08), 0, jugador=True, tag="baranda")
M.bloque(X0 + 0.3, 0, 0, 0.8, 1.15, 2 * AR, jugador=True, tag="baranda")
linea((X0 + 0.7, -AR + 0.13), (X0 + 0.7, AR - 0.13))
for s in (-1, 1): linea((X0 + 0.7, s * (AR - 0.13)), (-25.2, s * (AR - 0.13))); M.bloque(-24.2, s * (AR + 0.1), 0, 2.6, 3.0, 0.2, jugador=True, tag="baranda")

# ---------------------------------------------------------------- se inclina: todo lo de la rampa baja con x
for p in M.partes[P0:]:
    if p.get("invis"): p["y0"] = round(yr(X0), 3); p["t"][1] = 5.0; continue
    if p["s"] == "malla": p["v"] = [[a, round(b + yr(a), 4), c] for a, b, c in p["v"]]
    elif p["s"] == "seg": p["a"][1] = round(p["a"][1] + yr(p["a"][0]), 4); p["b"][1] = round(p["b"][1] + yr(p["b"][0]), 4)
    elif p["s"] == "box" and p["t"][0] > 0.2:
        (cx, cz), (w, h, d), y0 = p["c"], p["t"], p["y0"]; e = [(cx - w / 2, cz - d / 2), (cx - w / 2, cz + d / 2), (cx + w / 2, cz + d / 2), (cx + w / 2, cz - d / 2)]; m, tag = p["m"], p["tag"]; p.clear()
        p.update({"s": "malla", "v": [[round(a, 4), round(y0 + q + yr(a), 4), round(b, 4)] for q in (h, 0) for a, b in e], "f": [[0, 1, 2, 3], [4, 7, 6, 5], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]], "m": m, "solid": False, "tag": tag})
    elif "y0" in p: p["y0"] = round(p["y0"] + yr(p["c"][0]), 4)
for c in L[L0:]: c["p"] = [[a, round(b + yr(a), 4), d] for a, b, d in c["p"]]
for k in range(38): tornillo(XR + 0.28, 0.0, -AN + 0.25 + k * 0.47); tornillo(XR - 0.30, yr(XR - 0.3), -AR + 0.35 + k * 0.45)
for k in range(21): M.seg([XR, -0.012, -8.5 + k * 0.82], [XR, -0.012, -8.5 + k * 0.82 + 0.6], 0.07, "acero_brillo", "bisagra")      # la bisagra
M.franja(XR + 0.06, -AN, XR + 0.34, AN, 0.002)

# ================================================================ CASCO: paneles, costillas, largueros, mantas
def en(i, t, o=0.0):
    """Punto del casco: tramo i, 0…1 a lo largo, o metros hacia adentro → (z, y)"""
    (z0, y0), (z1, y1) = CASCO[i], CASCO[i + 1]; dz, dy = z1 - z0, y1 - y0; q = math.hypot(dz, dy); return z0 + dz * t + dy / q * o, y0 + dy * t - dz / q * o
K_COLA = 4.7 / (5 * 1.9167)                                              # la panza sube hacia la cola: el borde de abajo va del piso (bisagra) a 4,70 m (punta)
def losa_c(i, t0, t1, x0, x1, o, m, tag="mueble", e=0.0):
    """Placa apoyada en el casco (con canto si e > 0), recortada por el borde de la cola. Mira hacia adentro."""
    P = [(x0, t0), (x1, t0), (x1, t1), (x0, t1)]
    if x0 < XR - 0.001 and min(CASCO[i][1], CASCO[i + 1][1]) < 4.69:
        ya, yb = CASCO[i][1], CASCO[i + 1][1]; al = lambda q: ya + (yb - ya) * q[1] - max(0.0, (XR - q[0]) * K_COLA); R_ = []
        for a, b in zip(P, P[1:] + P[:1]):
            u, v = al(a), al(b)
            if u >= 0: R_.append(a)
            if u * v < 0: w = u / (u - v); R_.append((a[0] + (b[0] - a[0]) * w, a[1] + (b[1] - a[1]) * w))
        P = [q for n, q in enumerate(R_) if math.dist(q, R_[n - 1]) > 1e-4]
        if len(P) < 3: return None
    n = len(P); G_ = lambda oo: [[x, *en(i, t, oo)[::-1]] for x, t in P]; V = G_(o); F = [list(range(n))]
    if e > 0: V += G_(o - e); F += [[n + k, n + (k + 1) % n, (k + 1) % n, k] for k in range(n)]
    M.malla(V, F, m, tag); return P
NT = len(CASCO) - 1; CU = 1.9167
def casco(xa, xb, tramos, atras=False):
    nb = round((xb - xa) / CU)
    for i in tramos:
        lg = math.dist(CASCO[i], CASCO[i + 1])
        for k in range(nb):
            x0, x1 = xa + k * CU, xa + (k + 1) * CU; alto = CASCO[i][1] + CASCO[i + 1][1]; arriba = min(i, NT - 1 - i)
            losa_c(i, 0, 1, x0, x1, 0, "avion_casco", "pared")
            if arriba >= 1 and (not atras or arriba >= 4):                              # mantas acolchadas (aislación) en casi todos los paños
                if R.random() < 0.86:
                    for a, b in ((0.05, 0.36), (0.36, 0.67), (0.67, 0.98)): losa_c(i, a, b, x0 + 0.1, x1 - 0.1, 0.02 + R.uniform(0, 0.012), R.choice(("manta_gris", "manta_gris", "manta_oscura")), "manta", 0.02)
                    for a in (0.36, 0.67): losa_c(i, a - 0.012, a + 0.012, x0 + 0.1, x1 - 0.1, 0.038, "manta_oscura", "manta", 0.02)
                    for q in range(5): losa_c(i, 0.06, 0.97, x0 + 0.18 + q * 0.38, x0 + 0.186 + q * 0.38, 0.037, "costura", "manta", 0.02)
                else: [losa_c(i, 0.06 + q * 0.31, 0.32 + q * 0.31, x0 + 0.14, x1 - 0.14, 0.012, "avion_panel", "panel", 0.012) for q in range(3)]
            elif arriba == 0 and not atras:                                          # abajo: paneles con remaches y marcas
                losa_c(i, 0.42, 0.95, x0 + 0.12, x1 - 0.12, 0.016, "avion_panel", "panel", 0.016)
                for q in range(9):
                    for a in (0.45, 0.92): z, y = en(i, a, 0.02); tornillo(x0 + 0.18 + q * 0.195, y, z, "z", 0.03)
            for q in (0.0, 0.5): losa_c(i, max(0, q - 0.02), q + 0.02, x0, x1, 0.045, "avion_costilla", "larguero", 0.045)
        for k in range(nb + 1):                                        # cuadernas: una fuerte cada dos paños y una fina en el medio
            x = xa + k * CU; f = k % 2 == 0; an, al = (0.17, 0.16) if f else (0.09, 0.055)
            losa_c(i, -0.02, 1.02, x - an / 2, x + an / 2, al, "avion_costilla", "cuaderna", al); losa_c(i, -0.02, 1.02, x - an / 2 - 0.05, x + an / 2 + 0.05, 0.03, "avion_costilla", "cuaderna", 0.03)
            if f:
                for q in range(int(lg / 0.22)):
                    z, y = en(i, (q + 0.5) * 0.22 / lg, al + 0.004)
                    if x < XR and y < (XR - x) * K_COLA + 0.1: continue
                    M.P("sph", x - 0.05, z, y - 0.012, 0.024, 0.024, 0.024, "acero_brillo", False, 0, "tornillo"); M.P("sph", x + 0.05, z, y - 0.012, 0.024, 0.024, 0.024, "acero_brillo", False, 0, "tornillo")
        if atras: ZX = [(xa, xb)]
        else: ZX = [(-23.0, -11.5), (-11.5, 0.0), (0.0, 11.5), (11.5, 23.0)]
        for a, b in ZX:
            P = losa_c(i, 0, 1, a, b, 0, "avion_casco", "pared")
            if P: cara([[x, *en(i, t)[::-1]] for x, t in P], 0.08, 0.8 if min(i, NT - 1 - i) < 3 else 0.6, "casco")
        for k in range(0, nb + 1, 2):                                  # la fuerte sí tiene volumen en el teléfono: tres caras por tramo
            x = xa + k * CU; an, al = 0.17, 0.16; ya, yb = CASCO[i][1], CASCO[i + 1][1]; yc = max(0.0, (XR - x) * K_COLA)
            if max(ya, yb) <= yc + 0.01: continue
            u, v = (max(0.0, (yc - ya) / (yb - ya)), 1.0) if yb > ya else (0.0, min(1.0, (yc - ya) / (yb - ya))); p, q, p2, q2 = en(i, u), en(i, v), en(i, u, al), en(i, v, al)
            cara([[x - an / 2, p2[1], p2[0]], [x + an / 2, p2[1], p2[0]], [x + an / 2, q2[1], q2[0]], [x - an / 2, q2[1], q2[0]]], 0.05, 0.9, "cuaderna")
            if x < X1 - 0.2: cara([[x + an / 2, p2[1], p2[0]], [x + an / 2, p[1], p[0]], [x + an / 2, q[1], q[0]], [x + an / 2, q2[1], q2[0]]], 0.05, 0.6, "cuaderna")
            cara([[x - an / 2, p[1], p[0]], [x - an / 2, p2[1], p2[0]], [x - an / 2, q2[1], q2[0]], [x - an / 2, q[1], q[0]]], 0.05, 0.6, "cuaderna")
casco(XR, X1, range(NT))
casco(XR - 5 * CU, XR, range(NT), True)                                # la cola: el mismo casco sigue sobre la rampa, recortado en diagonal
XA = XR - 5 * CU
for s in (-1, 1):
    B_ = [(XR - y / K_COLA, y, s * z) for z, y in PERFIL if y <= 4.71]       # labio de la abertura: marco grueso, burlete y bulones
    for (x0, y0, z0), (x1, y1, z1) in zip(B_, B_[1:]):
        a, b = [x0, y0 + 0.02, z0 - s * 0.10], [x1, y1 + 0.02, z1 - s * 0.10]; M.seg(a, b, 0.32, "avion_costilla", "labio", True); Lbarra(a, b, 0.32, 0.06, 0.9, "labio"); M.seg([x0, y0 + 0.16, z0 - s * 0.27], [x1, y1 + 0.16, z1 - s * 0.27], 0.05, "goma", "labio")
        for k in range(int(math.dist(a, b) / 0.3)): w = (k + 0.5) / int(math.dist(a, b) / 0.3); M.P("sph", a[0] + (b[0] - a[0]) * w, a[2] + (b[2] - a[2]) * w - s * 0.165, a[1] + (b[1] - a[1]) * w - 0.02, 0.04, 0.04, 0.04, "acero_brillo", False, 0, "tornillo")
    a, b = [XR - 1.3, 2.75, s * 8.86], [-28.4, yr(-28.4) + 0.16, s * (AR - 0.13)]; c = [a[k] + (b[k] - a[k]) * 0.55 for k in range(3)]     # el pistón que baja la rampa: del casco al borde
    M.seg(a, c, 0.19, "metal_negro", "piston"); M.seg(c, b, 0.11, "acero_brillo", "piston"); Lbarra(a, b, 0.15, 0.08, 1.0, "piston"); M.caja(a[0], a[2], a[1] - 0.2, 0.4, 0.4, 0.3, "acero_estructura", False, 0, "piston"); M.caja(b[0], b[2], b[1] - 0.12, 0.36, 0.22, 0.24, "acero_estructura", False, 0, "baranda")
    for k in range(4): x = XR - (k + 0.5) * CU; y = (XR - x) * K_COLA; M.bloque(x, s * 9.4, round(y, 2), CU, round(4.7 - y, 2), 0.8, tag="pared")
B_ = [(z, y) for z, y in CASCO if y >= 4.69]                            # arco de la punta de la cola
for (z0, y0), (z1, y1) in zip(B_, B_[1:]): a, b = [XA, y0 - 0.08, z0 * 0.985], [XA, y1 - 0.08, z1 * 0.985]; M.seg(a, b, 0.34, "avion_costilla", "labio", True); Lbarra(a, b, 0.34, 0.06, 0.9, "labio")
# compuerta de arriba, plegada contra el techo de la cola
M.caja((XA + XR) / 2 - 0.3, 0, 5.62, 7.4, 0.16, 8.6, "avion_panel", False, 0, "compuerta"); Lcaja((XA + XR) / 2 - 0.3, 0, 5.62, 7.4, 0.16, 8.6, 0, "nsoeb", 0.14, 0.8, "compuerta")
for k in range(7): M.caja(XA + 1.35 + k * 1.15, 0, 5.52, 0.12, 0.10, 8.4, "avion_costilla", False, 0, "compuerta")
for z in (-4.1, -1.4, 1.4, 4.1): M.caja((XA + XR) / 2 - 0.3, z, 5.50, 7.2, 0.12, 0.14, "avion_costilla", False, 0, "compuerta")
for z in (-3.3, 3.3): [M.seg([x, 5.7, z], [x, 6.35, z * 0.9], 0.09, "acero_cepillado", "compuerta") for x in (XR - 1.2, XA + 1.9)]
for i in range(NT):                                                    # el arco rojo de la boca (como en la foto del dueño)
    p, q, p2, q2 = en(i, 0, 0.02), en(i, 1, 0.02), en(i, 0, 0.24), en(i, 1, 0.24); x = XR + 0.14
    if min(CASCO[i][1], CASCO[i + 1][1]) < 0.0: continue
    M.malla([[x, p[1], p[0]], [x, p2[1], p2[0]], [x, q2[1], q2[0]], [x, q[1], q[0]], [x + 0.14, p[1], p[0]], [x + 0.14, p2[1], p2[0]], [x + 0.14, q2[1], q2[0]], [x + 0.14, q[1], q[0]]], [[0, 1, 2, 3], [7, 6, 5, 4], [1, 5, 6, 2]], "rojo_avion", "arco", )
    cara([[x, p[1], p[0]], [x, p2[1], p2[0]], [x, q2[1], q2[0]], [x, q[1], q[0]]], 0.03, 0.9, "arco"); cara([[x + 0.14, p2[1], p2[0]], [x + 0.14, p[1], p[0]], [x + 0.14, q[1], q[0]], [x + 0.14, q2[1], q2[0]]], 0.03, 0.9, "arco"); cara([[x, p2[1], p2[0]], [x + 0.14, p2[1], p2[0]], [x + 0.14, q2[1], q2[0]], [x, q2[1], q2[0]]], 0.03, 0.9, "arco")
for s in (-1, 1):                                                      # el casco frena cuerpos, balas y cámara: escalones que siguen la curva
    for y0, y1, z in ((0, 2.6, 9.0), (2.6, 3.7, 8.75), (3.7, 4.7, 7.9), (4.7, 5.6, 6.5)): M.bloque((XR + X1) / 2, s * (z + 0.4), y0, X1 - XR, y1 - y0, 0.8, tag="pared")
    M.bloque((XA + XR) / 2, s * 7.3, 4.7, XR - XA, 1.0, 1.4, tag="pared")
M.bloque((XA + X1) / 2, 0, 6.2, X1 - XA, 0.7, 13.5, tag="techo")

# ---------------------------------------------------------------- lo que va en las paredes
for s in (-1, 1):
    z0 = s * (AN - 0.17)
    M.caja(0.15, z0, 0.0, X1 - XR - 0.4, 0.42, 0.36, "avion_costilla", False, 0, "estructura"); Lcaja(0.15, z0, 0.0, X1 - XR - 0.4, 0.42, 0.36, 0, ("n" if s > 0 else "s") + "a", 0.05, 0.9, "zocalo"); M.bloque(0.15, z0, 0, X1 - XR - 0.4, 0.42, 0.36, tag="pared")
    for k in range(46):
        M.caja(XR + 0.6 + k, z0 - s * 0.185, 0.06, 0.55, 0.28, 0.012, "avion_panel", False, 0, "panel"); [tornillo(XR + 0.6 + k + q, yy, z0 - s * 0.192, "z", 0.026) for q in (-0.23, 0.23) for yy in (0.1, 0.3)]
    for y, d, m in ((2.62, 0.075, "caño_gris"), (2.76, 0.05, "caño_azul"), (2.87, 0.04, "caño_amarillo"), (4.62, 0.09, "caño_gris")):      # cañerías y mazos de cables
        z = s * (8.93 - (0.0 if y < 4 else 1.4)); M.seg([XR + 0.4, y, z], [X1 - 0.1, y, z], d, m, "cano")
        for k in range(24): M.caja(XR + 0.6 + k * CU, z, y - d * 0.7, 0.05, d * 1.4, d * 1.5, "acero_cepillado", False, 0, "cano")
    M.seg([XR + 0.4, 3.02, s * 8.85], [X1 - 0.1, 3.02, s * 8.85], 0.11, "goma", "cano")
    M.seg([XR + 0.3, 3.45, s * 7.9], [X1 - 0.2, 3.45, s * 7.9], 0.025, "acero_brillo", "cable"); Lbarra([XR + 0.3, 3.45, s * 7.9], [X1 - 0.2, 3.45, s * 7.9], 0.03, 0.04, 0.6, "cable")      # cable de los paracaidistas
    for k in range(12): x = XR + 1.0 + k * 4.0 - 0.0; M.seg([x, 3.45, s * 7.9], [x, 3.62, s * 8.66], 0.03, "acero_cepillado", "cable"); Lbarra([x, 3.45, s * 7.9], [x, 3.62, s * 8.66], 0.035, 0.04, 0.6, "cable") if x < X1 else None
def red_pared(x, s, w=2.6, y0=0.5, y1=3.0):
    """Red amarilla colgada contra la pared, con el bulto atrás: el bulto tiene volumen; la red va en la foto."""
    z = s * 8.72; mir = -s
    M.caja(x, s * 8.80, y0 + 0.05, w - 0.3, 1.35, 0.34, "lona_oliva", False, 0, "mueble"); M.caja(x - w * 0.1, s * 8.80, y0 + 1.4, w * 0.55, 0.5, 0.3, "lona_arena", False, 0, "mueble")
    n = int(w / 0.36)
    for k in range(n + 1): a = x - w / 2 + k * w / n; M.malla([[a - 0.022, y0, s * 8.60], [a + 0.022, y0, s * 8.60], [a + 0.022 + 0.03 * math.sin(k), y1, s * 8.60], [a - 0.022 + 0.03 * math.sin(k), y1, s * 8.60]], [[0, 1, 2, 3], [3, 2, 1, 0]], "correa_amarilla", "red")
    for k in range(int((y1 - y0) / 0.36) + 1): y = y0 + k * 0.36; M.malla([[x - w / 2, y - 0.022, s * 8.595], [x, y - 0.06, s * 8.595], [x, y - 0.016, s * 8.595], [x - w / 2, y + 0.022, s * 8.595], [x + w / 2, y - 0.022, s * 8.595], [x + w / 2, y + 0.022, s * 8.595]], [[0, 1, 2, 3], [3, 2, 1, 0], [1, 4, 5, 2], [2, 5, 4, 1]], "correa_amarilla", "red")
    M.seg([x - w / 2 - 0.1, y1 + 0.03, s * 8.62], [x + w / 2 + 0.1, y1 + 0.03, s * 8.62], 0.05, "acero_cepillado", "red")
    Lcaja(x, s * 8.80, y0, w, 1.42, 0.40, 0, ("n" if s > 0 else "s") + "oea", 0.25, 1.2, "red"); Lcaja(x - w * 0.1, s * 8.80, y0 + 1.42, w * 0.6, 0.5, 0.38, 0, ("n" if s > 0 else "s") + "oea", 0.2, 1.2, "red")
def asientos(x, s, n=4):
    """Asientos de lona roja rebatidos contra la pared."""
    w = n * 0.52
    for k in range(n):
        a = x - w / 2 + (k + 0.5) * 0.52; M.caja(a, s * 8.90, 0.95, 0.46, 0.62, 0.05, "tela_roja", False, 0, "asiento"); M.caja(a, s * 8.86, 0.60, 0.46, 0.34, 0.07, "tela_roja", False, 0, "asiento")
        for q in (-0.12, 0.0, 0.12): M.caja(a + q, s * 8.87, 0.95, 0.045, 0.62, 0.012, "tela_oscura", False, 0, "asiento")
        M.caja(a, s * 8.815, 0.72, 0.4, 0.035, 0.015, "correa_arena", False, 0, "asiento"); M.caja(a, s * 8.805, 0.70, 0.06, 0.07, 0.02, "acero_brillo", False, 0, "asiento")
    for y in (0.58, 1.58): M.seg([x - w / 2, y, s * 8.84], [x + w / 2, y, s * 8.84], 0.035, "acero_cepillado", "asiento")
    Lcaja(x, s * 8.92, 0.56, w, 1.04, 0.20, 0, ("n" if s > 0 else "s") + "oea", 0.1, 1.3, "asientos")
def paracaidas(x, s, n=4):
    """Estante con mochilas de paracaídas colgadas."""
    w = n * 0.46; M.caja(x, s * 8.93, 1.95, w + 0.1, 0.05, 0.3, "avion_costilla", False, 0, "mueble"); M.caja(x, s * 8.93, 0.62, w + 0.1, 0.05, 0.3, "avion_costilla", False, 0, "mueble")
    for k in range(n):
        a = x - w / 2 + (k + 0.5) * 0.46; m = R.choice(("lona_oliva", "lona_oliva", "lona_arena"))
        for y, hh, dd in ((0.70, 0.52, 0.26), (1.24, 0.30, 0.22), (1.56, 0.34, 0.24)): M.caja(a, s * 8.90, y, 0.38, hh - 0.03, dd, m, False, 0, "paracaidas")
        for q in (-0.12, 0.12): M.caja(a + q, s * (8.90 - 0.135), 0.72, 0.04, 1.16, 0.012, "correa_arena", False, 0, "paracaidas")
        M.caja(a, s * (8.90 - 0.14), 1.30, 0.09, 0.05, 0.02, "rojo_avion", False, 0, "paracaidas"); M.caja(a, s * (8.90 - 0.14), 0.95, 0.2, 0.09, 0.012, "papel", False, 0, "paracaidas")
    M.cartel("PARACAÍDAS", x, s * 8.76, 2.06, 0 if s < 0 else 180, 1.0, 0.16, "cartel_amarillo")
    Lcaja(x, s * 8.93, 0.60, w + 0.1, 1.42, 0.34, 0, ("n" if s > 0 else "s") + "oea", 0.18, 1.4, "paracaidas"); Lcaja(x, s * 8.93, 2.02, 1.02, 0.24, 0.33, 0, "n" if s > 0 else "s", 0.1, 1.6, "cartel")
def tablero(x, s, w=0.9, h=1.0, y=1.15):
    """Tablero eléctrico: llaves, luces y etiquetas."""
    M.caja(x, s * 8.98, y, w, h, 0.30, "avion_panel", False, 0, "mueble"); f = s * 8.825
    M.caja(x, f, y + 0.03, w - 0.06, h - 0.06, 0.014, "gris_oscuro", False, 0, "mueble")
    for j in range(4):
        for i in range(6):
            a, b = x - w / 2 + 0.13 + i * (w - 0.26) / 5, y + 0.14 + j * 0.2
            M.caja(a, f - s * 0.012, b, 0.035, 0.05, 0.02, R.choice(("metal_negro", "metal_negro", "acero_brillo", "rojo_avion")), False, 0, "mueble")
            if R.random() < 0.55: M.caja(a, f - s * 0.012, b + 0.075, 0.022, 0.022, 0.014, R.choice(("led_verde", "led_verde", "led_ambar", "led_rojo")), False, 0, "mueble")
    M.cartel("TABLERO DE CARGA", x, f - s * 0.012, y + h - 0.13, 0 if s < 0 else 180, w * 0.8, 0.08, "cartel_negro")
    for q in (-0.3, 0, 0.3): M.seg([x + q * w, y + h, s * 8.95], [x + q * w, 2.62, s * 8.95], 0.035, "goma", "cable")
    Lcaja(x, s * 8.98, y, w, h, 0.32, 0, ("n" if s > 0 else "s") + "oea", 0.06, 1.8, "tablero")
def matafuego(x, s):
    M.torno(x, s * 8.82, 0.75, [[0.0, 0.0], [0.07, 0.0], [0.085, 0.03], [0.085, 0.42], [0.05, 0.49], [0.025, 0.5], [0.025, 0.56], [0.0, 0.56]], "rojo_avion", lados=18, tag="matafuego"); M.caja(x, s * 8.82, 1.30, 0.05, 0.05, 0.13, "metal_negro", False, 0, "matafuego"); M.seg([x + 0.02, 1.32, s * 8.76], [x + 0.09, 0.95, s * 8.74], 0.022, "goma", "matafuego")
    M.caja(x, s * 8.90, 0.95, 0.22, 0.05, 0.12, "acero_cepillado", False, 0, "matafuego"); M.cartel("MATAFUEGO", x, s * 8.99, 1.62, 0 if s < 0 else 180, 0.42, 0.16, "cartel_rojo"); Lcaja(x, s * 8.83, 0.75, 0.18, 0.60, 0.18, 0, ("n" if s > 0 else "s") + "oea", 0.1, 1.5, "matafuego")
def botiquin(x, s):
    M.caja(x, s * 8.95, 1.25, 0.46, 0.46, 0.22, "caja_medica", False, 0, "mueble"); f = s * 8.835; M.caja(x, f, 1.33, 0.07, 0.28, 0.012, "rojo_avion", False, 0, "mueble"); M.caja(x, f, 1.435, 0.28, 0.07, 0.013, "rojo_avion", False, 0, "mueble"); Lcaja(x, s * 8.95, 1.25, 0.46, 0.46, 0.24, 0, ("n" if s > 0 else "s") + "oea", 0.05, 1.6, "botiquin")
BALIZAS = []
def baliza(x, z, y, mira, techo=False):
    """Baliza roja giratoria: base, vidrio encendido y rejilla. En el juego la luz de estas balizas se prende y se apaga (h/<zona>_r.webp)."""
    dx, dz = mira; M.caja(x, z, y, 0.24 if dx == 0 else 0.10, 0.32, 0.24 if dx != 0 else 0.10, "metal_negro", False, 0, "baliza"); M.caja(x + dx * 0.07, z + dz * 0.07, y + 0.05, 0.17 if dx == 0 else 0.07, 0.22, 0.17 if dx != 0 else 0.07, "baliza_roja", False, 0, "baliza")
    for q in (0.09, 0.16, 0.23): M.caja(x + dx * 0.11, z + dz * 0.11, y + q, 0.21 if dx == 0 else 0.012, 0.012, 0.21 if dx != 0 else 0.012, "metal_negro", False, 0, "baliza")
    M.luz("foco", x + dx * 0.32, z + dz * 0.32, y + 0.16, 46, [1.0, 0.05, 0.03], 7.0, radio=0.07); Lcaja(x + dx * 0.03, z + dz * 0.03, y, 0.24 if dx == 0 else 0.20, 0.32, 0.24 if dx != 0 else 0.20, 0, "nsoeab", 0.08, 1.4, "baliza"); BALIZAS.append([round(x, 2), round(y, 2), round(z, 2)])
def lampara(x, s):
    """Lámpara rectangular cálida, inclinada con el casco, con su reja."""
    z, y = s * 6.95, 5.02; an = 32 * s
    M.P("box", x, z, y - 0.06, 1.15, 0.12, 0.46, "metal_negro", False, 0, "luminaria", r3=[an, 0]); M.P("box", x, z - s * 0.035, y - 0.115, 1.02, 0.03, 0.34, "lampara_calida", False, 0, "luminaria", r3=[an, 0])
    for q in range(5): M.P("box", x - 0.4 + q * 0.2, z - s * 0.045, y - 0.135, 0.016, 0.012, 0.36, "metal_negro", False, 0, "luminaria", r3=[an, 0])
    M.luz("spot", x, z - s * 0.22, y - 0.22, 205, [1.0, 0.94, 0.86], 11.0, a=[x, 0, s * 4.6], cono=150, sigue=True); c, sn = math.cos(math.radians(an)), math.sin(math.radians(an))
    P = lambda a, b, h: [x + a, y + h * c - b * sn * -1 * -1, z + b * c + h * sn]
    q = [P(-0.575, 0.23 , -0.075), P(0.575, 0.23, -0.075), P(0.575, -0.23, -0.075), P(-0.575, -0.23, -0.075)]; cara(q[::-1], 0.08, 1.4, "lampara")
    for (a, b), (c_, d) in (((-.575, .23), (.575, .23)), ((.575, .23), (.575, -.23)), ((.575, -.23), (-.575, -.23)), ((-.575, -.23), (-.575, .23))): cara([P(a, b, -0.075), P(c_, d, -0.075), P(c_, d, 0.06), P(a, b, 0.06)], 0.08, 0.8, "lampara")
for s, L_ in ((-1, ((-20.0, "red"), (-16.1, "asientos"), (-12.9, "matafuego"), (-11.6, "tablero"), (-8.7, "red"), (-4.8, "paracaidas"), (-1.0, "asientos"), (2.9, "red"), (6.7, "botiquin"), (8.6, "asientos"), (12.5, "red"), (16.4, "paracaidas"), (20.4, "tablero"), (21.9, "matafuego"))),
              (1, ((-20.4, "tablero"), (-21.9, "matafuego"), (-16.4, "paracaidas"), (-12.5, "red"), (-8.6, "asientos"), (-6.7, "botiquin"), (-2.9, "red"), (1.0, "asientos"), (4.8, "paracaidas"), (8.7, "red"), (11.6, "tablero"), (12.9, "matafuego"), (16.1, "asientos"), (20.0, "red")))):
    for x, q in L_:
        {"red": red_pared, "asientos": asientos, "paracaidas": paracaidas, "tablero": tablero, "matafuego": matafuego, "botiquin": botiquin}[q](x, s)
        if q in ("red", "asientos", "paracaidas"): w = {"red": 2.6, "asientos": 2.08, "paracaidas": 1.94}[q]; M.bloque(x, s * 8.8, 0.42, w, 1.6, 0.42, tag="pared")
for k in range(6):
    for s in (-1, 1): lampara(-19.2 + k * 7.667, s)
for x in (-22.5, -15.33, -3.83, 7.67, 19.17):
    for s in (-1, 1): baliza(x + 0.0, s * 8.86, 3.12, (0, -s))
for x in (-15.3, 0.0, 15.3):                                           # luz blanca fría en el lomo
    M.caja(x, 0, 6.42, 1.0, 0.12, 0.42, "metal_negro", False, 0, "luminaria"); M.caja(x, 0, 6.39, 0.88, 0.03, 0.32, "panel_luz", False, 0, "luminaria"); M.luz("panel", x, 0, 6.34, 150, [0.86, 0.94, 1.0], 11.0, largo=0.9, sigue=True); Lcaja(x, 0, 6.39, 1.0, 0.18, 0.42, 0, "nsoeb", 0.06, 1.2, "luminaria")
for z in (-3.2, 3.2):                                                  # vigas del techo con el puente grúa
    M.viga([XR + 0.3, 5.98, z], [X1 - 0.1, 5.98, z], 0.26, 0.18, "avion_costilla"); Lcaja((XR + X1) / 2, z, 5.98, X1 - XR - 0.4, 0.26, 0.18, 0, "nsb", 0.09, 0.6, "viga")
    M.seg([XR + 0.3, 5.9, z * 0.72], [X1 - 0.1, 5.9, z * 0.72], 0.09, "caño_gris", "cano")

# ================================================================ MAMPARO y cabina de tripulación
HB, PC, PL = 3.0, 1.45, 0.72                                           # alto de la cabina; medio ancho de la boca del centro y de las puertas de los costados
def mamparo(x, z0, z1, y0, y1): M.caja(x, (z0 + z1) / 2, y0, 0.22, y1 - y0, abs(z1 - z0), "avion_mamparo", True, 0, "pared")
ZP = 4.55
for z0, z1 in ((-9.0, -ZP - PL), (-ZP + PL, -PC), (PC, ZP - PL), (ZP + PL, 9.0)): mamparo(X1 + 0.11, z0, z1, 0, 2.35)
mamparo(X1 + 0.11, -9.0, 9.0, 2.35, 3.0)
for a, b in zip(PERFIL[2:], PERFIL[3:]):                               # el arco de arriba, por fajas
    for s in (-1, 1): z = (a[0] + b[0]) / 2 + 0.25; M.caja(X1 + 0.11, s * z / 2, max(3.0, a[1]) if a[1] < b[1] else b[1], 0.22, b[1] - max(3.0, a[1]), z, "avion_mamparo", False, 0, "pared") if b[1] > 3.0 else None
M.bloque(X1 + 0.11, 0, 3.0, 0.22, 3.8, 18.0, tag="pared")
arc = [p for p in CASCO if p[1] >= 2.4]
def mp(z0, z1, y0, y1, n=""): cara([[X1, y0, z0], [X1, y0, z1], [X1, y1, z1], [X1, y1, z0]], 0.10, 1.0, "mamparo"); 
for z0, z1 in ((-9.0, -ZP - PL), (-ZP + PL, -PC), (PC, ZP - PL), (ZP + PL, 9.0)): mp(z0, z1, 0, 2.35); cara([[X1 + 0.22, 0, z1], [X1 + 0.22, 0, z0], [X1 + 0.22, 2.35, z0], [X1 + 0.22, 2.35, z1]], 0.06, 1.0, "mamparo") if abs(z0 + z1) < 11 else None
cara([[X1 + 0.22, 2.35, 6.0], [X1 + 0.22, 2.35, -6.0], [X1 + 0.22, 3.0, -6.0], [X1 + 0.22, 3.0, 6.0]], 0.06, 0.8, "mamparo")
cara([[X1, 2.35, -9.15]] + [[X1, 2.35, 9.15]] + [[X1, y, z] for z, y in arc[::-1] if y > 2.4], 0.10, 0.9, "mamparo")
for c, h_ in ((-ZP, PL), (0.0, PC), (ZP, PL)):                         # marcos amarillos y negros
    M.accesos.append({"c": [X1 + 0.11, c], "w": round(2 * h_, 2), "alto": 2.35, "y": 0.0, "ori": "v", "tipo": "paso"})
    for s in (-1, 1): z = c + s * (h_ + 0.05); M.caja(X1 + 0.11, z, 0, 0.34, 2.45, 0.10, "franja_avion", False, 0, "marco"); Lcaja(X1 + 0.11, z - s * 0.0, 0, 0.36, 2.45, 0.10, 0, "nsoe", 0.05, 1.4, "marco")
    M.caja(X1 + 0.11, c, 2.35, 0.34, 0.10, 2 * h_ + 0.2, "franja_avion", False, 0, "marco"); Lcaja(X1 + 0.11, c, 2.35, 0.36, 0.10, 2 * h_ + 0.2, 0, "oeb", 0.05, 1.4, "marco")
for z in (-2.6, 2.6): M.cartel("TRIPULACIÓN" if z < 0 else "SÓLO AUTORIZADOS", X1 - 0.02, z, 1.75, 90, 1.5, 0.3, "cartel_amarillo", "ACCESO A CABINA"); M.caja(X1 - 0.03, z, 0.55, 0.05, 0.85, 1.6, "avion_panel", False, 0, "panel"); [M.caja(X1 - 0.06, z + a, b, 0.015, 0.03, 0.03, "acero_brillo", False, 0, "tornillo") for a in (-0.72, -0.24, 0.24, 0.72) for b in (0.6, 1.34)]
for s in (-1, 1): baliza(X1 - 0.05, s * 1.95, 2.55, (-1, 0)); M.cartel("SALIDA", X1 - 0.02, s * ZP, 2.62, 90, 0.9, 0.24, "cartel_verde")
M.cartel("KRONOS AÉREA", X1 - 0.02, 0, 3.75, 90, 4.6, 0.75, "cartel_negro", "CARGUERO PESADO · K-17"); M.caja(X1 - 0.02, 0, 4.95, 0.04, 0.05, 6.0, "correa_amarilla", False, 0, "panel")
# cabina
M.caja(XC + 0.1, 0, 0, 0.2, HB, 2 * AC, "avion_mamparo", True, 0, "pared"); cara([[XC, 0, -AC], [XC, 0, AC], [XC, HB, AC], [XC, HB, -AC]], 0.10, 1.0, "mamparo")
for s in (-1, 1): M.caja((X1 + XC) / 2 + 0.1, s * (AC + 0.1), 0, XC - X1, HB, 0.2, "avion_mamparo", True, 0, "pared"); f = [[X1 + 0.2, 0, s * AC], [XC, 0, s * AC], [XC, HB, s * AC], [X1 + 0.2, HB, s * AC]]; cara(f if s < 0 else f[::-1], 0.10, 1.0, "mamparo")
M.caja((X1 + XC) / 2 + 0.1, 0, HB, XC - X1, 0.15, 2 * AC, "avion_panel", True, 0, "techo_losa"); cara([[X1 + 0.2, HB, -AC], [XC, HB, -AC], [XC, HB, AC], [X1 + 0.2, HB, AC]], 0.12, 0.8, "techo")
for k in range(5): x = X1 + 1.1 + k * 1.75; [M.caja(x, s * (AC - 0.03), 0, 0.09, HB, 0.055, "avion_costilla", False, 0, "cuaderna") for s in (-1, 1)]; M.caja(x, 0, HB - 0.05, 0.09, 0.05, 2 * AC, "avion_costilla", False, 0, "cuaderna")
for x, z in ((25.6, -3.0), (25.6, 3.0), (29.4, 0.0)): M.tubo_luz(x, z, HB - 0.10, 1.3, "x", 80, (0.86, 1.0, 0.95), 7.0); M.luces[-1]["sigue"] = True; Lcaja(x, z, HB - 0.13, 1.3, 0.13, 0.18, 0, "nsoeb", 0.05, 1.2, "luminaria")
# puerta blindada de los pilotos, cerrada: rueda, trabas y luz verde
M.caja(XC - 0.05, 0, 0.0, 0.10, 2.2, 1.25, "puerta_blindada", False, 0, "puerta"); [M.caja(XC - 0.11, 0, y, 0.03, 0.07, 1.15, "avion_costilla", False, 0, "puerta") for y in (0.25, 0.8, 1.4, 1.95)]; [M.caja(XC - 0.07, q * 0.7, 0, 0.14, 2.3, 0.14, "franja_avion", False, 0, "puerta") for q in (-1, 1)]; M.caja(XC - 0.07, 0, 2.2, 0.14, 0.14, 1.54, "franja_avion", False, 0, "puerta")
P_ = [(0.17 * math.cos(q * math.pi / 8), 0.17 * math.sin(q * math.pi / 8)) for q in range(17)]; [M.seg([XC - 0.17, 1.12 + b, a], [XC - 0.17, 1.12 + d, c], 0.03, "acero_brillo", "puerta") for (a, b), (c, d) in zip(P_, P_[1:])]; [M.seg([XC - 0.17, 1.12 - b, -a], [XC - 0.17, 1.12 + b, a], 0.024, "acero_brillo", "puerta") for a, b in (P_[0], P_[3], P_[5])]
M.cartel("CABINA DE MANDO", XC - 0.02, 0, 2.45, 90, 1.7, 0.26, "cartel_verde"); Lcaja(XC - 0.07, 0, 0, 0.16, 2.34, 1.54, 0, "nsoa", 0.12, 1.5, "puerta")
def estante(x, z, rot, m="caja_verde"):
    """Armero de tripulación: cascos, bolsos y cajas."""
    G = giro(x, z, rot); W, D, H = 1.9, 0.5, 2.0
    for a in (-1, 1):
        for b in (-1, 1): p = G(a * (W / 2 - 0.02), b * (D / 2 - 0.02)); M.caja(p[0], p[1], 0, 0.04, H, 0.04, "avion_costilla", False, rot, "mueble")
    p = G(0, -D / 2 + 0.01); M.caja(p[0], p[1], 0, W, H, 0.02, "avion_panel", False, rot, "mueble")
    for y in (0.08, 0.68, 1.28, 1.96):
        M.caja(x, z, y, W, 0.035, D, "avion_costilla", False, rot, "mueble")
        if y > 1.5: continue
        a = -W / 2 + 0.08
        while a < W / 2 - 0.3:
            w, h = R.uniform(0.26, 0.5), R.uniform(0.24, 0.48); w = min(w, W / 2 - 0.06 - a); p = G(a + w / 2, 0.0); M.caja(p[0], p[1], y + 0.035, w, h, 0.38, R.choice(("caja_verde", "lona_oliva", "caja_gris", "lona_arena", "naranja_avion", "caja_azul")), False, rot, "mueble"); p = G(a + w / 2, 0.196); M.caja(p[0], p[1], y + 0.035 + h * 0.4, w * 0.4, 0.05, 0.012, "papel", False, rot, "mueble"); a += w + 0.05
    solido(x, z, 0, W, H, D, rot); Lcaja(x, z, 0, W, H, D, rot, ho=0.35, n="estante")
estante(24.75, -5.7, 0); estante(27.4, -5.7, 0); estante(27.4, 5.7, 180); estante(24.75, 5.7, 180)
armas(30.6, -3.6, 1.0, 1.0, 1.8, 0, m="caja_gris", texto="MUNICIÓN", sub="7,62 × 51", correas=2); armas(30.6, 3.6, 1.0, 1.0, 1.8, 0, m="caja_verde", texto="GRANADAS", sub="MK-2 · 24 U", correas=2)
madera(25.9, 0.0, 1.0, 2.1, 2.2, 0, texto="REPUESTOS", cinchas=2)      # tapa la boca del centro: no se ve adentro de la cabina de punta a punta

# ================================================================ LOS ONCE BLOQUES del dibujo (x del dibujo → z; y → x) más cobertura baja
# lado de la rampa (altos: tapan la reaparición de los atacantes)
madera(-16.6, -6.35, 2.0, 2.5, 2.45, 0, texto="FRÁGIL"); armas(-16.6, -3.55, 1.9, 1.15, 3.0, 0, m="caja_verde"); armas(-16.6, -3.55, 1.8, 1.05, 2.9, 0, 1.15, "caja_verde", "MISIL AT-9")                                   # 10
lona(-19.4, 6.5, 2.0, 2.45, 4.3, 0, "lona_oliva", 1, True)                                                                                                                                                                # 11
madera(-17.65, 1.2, 2.7, 2.5, 1.9, 0, texto="ARMAMENTO", cinchas=2); armas(-14.75, 1.2, 2.9, 1.2, 1.8, 0, m="caja_gris", texto="TORPEDO MK-4", sub="1 UNIDAD · 235 KG"); lona(-11.55, 1.2, 3.1, 2.2, 1.85, 0, "lona_arena", 3)                # 9
# medio, lado A
armas(-6.4, -5.1, 1.75, 1.2, 2.7, 0, m="caja_arena", texto="MISIL AIM-7", correas=3); lona(-6.4, -2.0, 1.8, 1.25, 2.7, 0, "lona_oliva", 1)                                                                                                       # 7
madera(-6.9, 4.8, 1.9, 2.2, 2.6, 0, texto="MOTOR"); madera(-5.1, 5.15, 1.4, 1.15, 1.9, 0, texto="REPUESTOS", cruz=False)                                                                                                  # 8
# centro: el bulto grande
lona(1.0, 0.0, 3.9, 2.35, 3.0, 0, "lona_oliva", 2, True); armas(1.0, 2.15, 3.2, 1.15, 0.95, 0, m="caja_azul", texto="RADAR", sub="NO GOLPEAR"); armas(1.0, -2.15, 3.2, 1.15, 0.95, 0, m="caja_verde", texto="COHETES 70 MM", sub="19 UNIDADES")            # 6
# medio, lado C
madera(6.65, -5.6, 2.6, 2.2, 2.7, 0, texto="FRÁGIL"); madera(4.55, -6.2, 1.2, 1.1, 1.4, 0, texto="VÍVERES", cruz=False)                                                                                                  # 4
armas(7.05, 5.5, 1.8, 1.2, 2.7, 0, m="caja_verde", texto="MISIL AGM-3"); lona(7.05, 2.7, 1.8, 1.2, 2.5, 0, "lona_arena", 1)                                                                                               # 5
# lado de la cabina (altos: tapan la reaparición de los defensores)
lona(16.7, -1.2, 2.9, 2.3, 2.1, 0, "lona_oliva", 2, True); madera(13.75, -1.2, 2.7, 1.2, 2.0, 0, texto="ARMAMENTO", cruz=False); madera(10.9, -1.2, 2.6, 2.2, 2.0, 0, texto="FRÁGIL", cinchas=2)                                    # 2
armas(14.65, 3.45, 1.5, 1.1, 2.9, 0, m="caja_gris", texto="TORPEDO MK-4", sub="1 UNIDAD · 235 KG"); armas(14.65, 3.45, 1.4, 1.1, 2.8, 0, 1.1, "caja_gris", "TORPEDO MK-4", sub="1 UNIDAD · 235 KG"); madera(14.65, 6.45, 1.7, 2.4, 2.8, 0, texto="FRÁGIL")          # 3
lona(19.4, -7.1, 1.9, 2.4, 2.7, 0, "lona_arena", 1, True); armas(19.4, -4.3, 1.8, 1.15, 2.5, 0, m="caja_verde"); armas(19.4, -4.3, 1.7, 1.05, 2.4, 0, 1.15, "caja_verde")                                                       # 1
# cobertura baja entre bloques, para poder avanzar
madera(-12.2, -5.6, 1.3, 1.1, 1.3, 0, texto="VÍVERES", cruz=False); armas(-11.6, 6.0, 1.9, 1.1, 0.95, 0, m="caja_azul", texto="BATERÍAS", sub="24 V", correas=2); madera(-1.9, -7.0, 1.3, 1.1, 1.3, 0, texto="FRÁGIL", cruz=False)
madera(3.6, 7.0, 1.3, 1.1, 1.3, 0, texto="VÍVERES", cruz=False); armas(11.6, -5.7, 1.9, 1.1, 0.95, 0, m="caja_arena", texto="BENGALAS", sub="200 UNIDADES", correas=2); madera(11.2, 5.6, 1.3, 1.1, 1.3, 0, texto="REPUESTOS", cruz=False)
armas(-21.4, 2.9, 0.95, 1.1, 2.0, 0, m="caja_azul", texto="BENGALAS", sub="200 UNIDADES", correas=2)

# ================================================================ JUEGO
for n, a, b, c in (("Rampa", X0 + 0.5, XR, 8), ("Carga", XR, -11.5, 6), ("Central oeste", -11.5, 0.0, 6), ("Central este", 0.0, 11.5, 6), ("Acceso a cabina", 11.5, X1, 6)):
    M.ambiente(n, a if n != "Rampa" else X0 - 0.2, -AN - 0.5, b, AN + 0.5, 0.0 if n != "Rampa" else yr(X0) - 0.5, 7.4 if n != "Rampa" else 9.2, c, partir=(1, 1))
M.ambiente("Cabina", X1, -AC, XC + 0.1, AC, 0.0, 3.6, 6, partir=(1, 1))
M.equipo("A", 90, round(yr(-29.0), 2), [(-29.5, 0.0), (-29.5, -2.6), (-29.5, 2.6), (-29.5, -5.2), (-29.5, 5.2), (-28.4, -1.3), (-28.4, 1.3), (-28.4, -3.9)])
M.equipo("B", 270, 0, [(29.8, 0.0), (29.0, -2.2), (29.0, 2.2), (27.4, -3.6), (27.4, 3.6), (28.0, 0.0), (30.9, -1.6), (30.9, 1.6)])
M.objetivo("A", "Zona de carga", -14.4, -6.6, -8.4, 6.6, 0); M.objetivo("B", "Zona central", -3.6, -6.6, 5.4, 6.6, 0); M.objetivo("C", "Acceso a cabina", 8.9, -6.6, 16.0, 6.6, 0); M.objetivo("D", "Cabina", 23.4, -5.6, 31.8, 5.6, 0)
for x in (-30.4, -28.8, -25.2): M.aparicion(*[(x, z, round(yr(x), 2)) for z in (-6.0, -3.0, 0.0, 3.0, 6.0)])
for x, zs in ((-21.6, (-6.5, -4.0, -1.0, 5.0)), (-14.3, (-7.2, 4.6, 7.2)), (-9.0, (-7.2, 3.6, 7.2)), (-3.2, (-4.6, 4.2, 7.2)), (3.3, (-4.2, 4.6, -7.2)), (9.0, (-7.0, -3.6, 7.2)), (17.4, (2.4, 5.2, 7.6)), (21.4, (-6.5, -1.0, 2.5, 6.5))): M.aparicion(*[(x, z, 0) for z in zs])
for x in (24.6, 27.2, 29.6): M.aparicion(*[(x, z, 0) for z in (-3.4, 3.4)])
M.extra = {"centro": "B", "rutas_min": 2, "jugadores": [6, 16], "cielo": {"hdri": "kloofendal_48d_partly_cloudy_puresky", "fuerza": 1.15, "azimut": 250}, "sin_cielo": True, "relleno": 0.07, "luz_k": 1.0, "rebotes": 8, "look": "AgX - Punchy", "apagada": True, "apaga": ["baliza_roja"],
           "sol": {"az": 292, "alt": 24, "e": 3.2, "color": [1.0, 0.97, 0.92]}, "tema": "Carguero en vuelo", "luz_personaje": {"sol": [1.02, 0.98, 0.92], "sombra": [0.48, 0.50, 0.55]},
           "lema": "Un carguero gigante con la rampa abierta al cielo. Se toma sector por sector.", "sonido": "amb_avion", "vuelo": {"vel": 26.0, "y": -70.0, "motores": [[4.0, 5.0, -15.0], [4.0, 5.0, 15.0]], "viento": [-32.0, 1.0, 0.0]}, "expo": 0.35, "balizas": BALIZAS, "grupo": "operaciones"}
M.foto("portada", [-31.2, 1.6, 0.6], [0, 1.9, 0], 17); M.foto("bodega", [-21.8, 1.75, -1.2], [2, 1.8, 0.5], 18); M.foto("centro", [-3.4, 1.75, 5.6], [8, 1.4, -3], 18); M.foto("cabina", [9.2, 1.75, 1.2], [23, 1.9, 0], 20); M.foto("afuera", [-19.6, 1.75, 0.2], [-33, 1.0, -1.0], 17); M.foto("tripulacion", [24.2, 1.72, 4.6], [31.5, 1.2, -1.5], 17)
if __name__ == "__main__":
    M.zonas_fijas = [{"id": "z00", "rect": [-33.4, -10.0, 32.4, 10.0], "y0": -2.4, "y1": 9.4, "y": 0.0, "ppm": 75, "n": "Avión"}]          # en el juego, un solo atlas; el horneado se reparte en 54 (avion_reparto.py)
    M.guardar(); d = os.path.join(RAIZ, "assets", "mapas", "avion"); json.dump(L, open(os.path.join(d, "liviano.json"), "w"), separators=(",", ":"))
    from collections import Counter
    c = Counter(); [c.update({f["n"]: len(f["p"]) - 2}) for f in L]; print("mínima:", sum(c.values()), "triángulos ·", dict(c.most_common(12)))
