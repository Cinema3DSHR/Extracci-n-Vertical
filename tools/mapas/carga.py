"""CARGA (31/12/2026): los bultos y la geometría mínima que comparten el avión (avion.py) y el tren (tren_carga.py). Salió de avion.py, igual.
Cada bulto se hace dos veces: el DETALLADO (piezas del kit, para el horno) y el MÍNIMO (caras planas en L, lo único que dibuja el teléfono). Antes de usarlos: carga.usar(M, L, R)."""
import math
M = L = R = None                                                       # el mapa, su lista de caras mínimas y el azar
def usar(mapa, caras, azar):
    global M, L, R
    M, L, R = mapa, caras, azar

# ---------------------------------------------------------------- la geometría mínima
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
def Lbarra(a, b, lado, ho=0.05, de=1.0, n="barra", lados=4):
    """Barra de sección cuadrada entre dos puntos (cuatro caras). lados=3: prisma triangular; lados=2: una cinta parada que se ve de los dos lados."""
    u = [b[k] - a[k] for k in range(3)]; Lg = math.sqrt(sum(q * q for q in u)); u = [q / Lg for q in u]; r = [0, 1, 0] if abs(u[1]) < 0.9 else [1, 0, 0]
    cz = lambda p, q: [p[1] * q[2] - p[2] * q[1], p[2] * q[0] - p[0] * q[2], p[0] * q[1] - p[1] * q[0]]
    p = cz(u, r); m = math.sqrt(sum(q * q for q in p)); p = [q / m for q in p]; q_ = cz(u, p); h = lado / 2
    V = lambda t, s1, s2: [t[k] + p[k] * s1 * h + q_[k] * s2 * h for k in range(3)]
    if lados < 4:
        S = [(1.0, 0.0), (-1.0, -1.0), (-1.0, 1.0)] if lados == 3 else [(0.0, -1.0), (0.0, 1.0)]
        for i in range(lados): (s1, s2), (t1, t2) = S[(i + 1) % lados], S[i]; cara([V(a, t1, t2), V(a, s1, s2), V(b, s1, s2), V(b, t1, t2)], ho, de, n)
        return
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
