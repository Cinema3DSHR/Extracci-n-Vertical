"""MUEBLES MODULARES de la torre Nightfall: piezas cuadradas a escala real, livianas (se hornean) y casi todas SE REVISAN.
Convención: rot 0 = el frente mira al sur (+z); pivote en el centro, apoyado en el piso. El que se revisa llama a M.botin(...), que anota en el
módulo qué es, dónde está y de qué lado se abre (lo usa systems/map/torre_botin.gd). Las plantas llevan hojas de verdad (mallas curvas)."""
import math
from piezas import B, C, E, SG, T_, INV, CIN, DB
import vida as V
from vida import mete, frente, s_arriba

def P(M, s, x, z, y, rot=0, cub=False, tag="mueble", botin=None, dim=None, **k):
    g = M.mueble(s, x, z, y, rot, cub, tag)
    if botin: M.botin(botin, x, z, y, rot, dim, **k)
    return g
def fila(n, w): return [(k - (n - 1) / 2) * w for k in range(n)]
def tema(M): return {"oficina": "oficina", "gerencia": "oficina", "tecnica": "oficina", "deposito": "oficina", "hotel": "lujo", "club": "lujo", "banco": "lujo"}.get(getattr(M, "tema", ""), "casa")
def patas(w, d, h, g=0.05, m="metal_negro", b=0.04): return [B(sx * (w / 2 - b), sz * (d / 2 - b), 0, g, h, g, m) for sx in (-1, 1) for sz in (-1, 1)]

# ------------------------------------------------------------------------------------------------ guardar cosas (se revisan)
def heladera(M, x, z, y=0, rot=0, m="acero_cepillado"):
    s = [B(0, -0.02, 0.05, 0.8, 1.83, 0.66, "equipo_gris"), B(0, 0.325, 0.07, 0.79, 1.16, 0.05, m), B(0, 0.325, 1.25, 0.79, 0.62, 0.05, m), B(0.33, 0.37, 0.55, 0.025, 0.55, 0.03, "acero_brillo"), B(0.33, 0.37, 1.32, 0.025, 0.35, 0.03, "acero_brillo"),
         B(-0.18, 0.352, 1.5, 0.16, 0.2, 0.006, "pantalla_on"), B(0, 0, 0, 0.74, 0.05, 0.6, "metal_negro"), DB("heladera_%d" % M.rnd.randint(1, 3), -0.03, 0.3525, 0.24, 0.66, 0.85), INV(0, 0, 0, 0.8, 1.88, 0.7)] + V.s_caja(-0.12, -0.05, 1.88, 0.34, 0.2, 0.3, M.rnd, 8)
    return P(M, s, x, z, y, rot, botin="heladera", dim=(0.8, 1.88, 0.72))
def ropero(M, x, z, y=0, rot=0, w=1.8, h=2.2, m="madera_noble", n=None):
    n = n or max(2, int(round(w / 0.6))); a = w / n
    s = [B(0, -0.02, 0.08, w, h - 0.08, 0.56, m), B(0, 0, 0, w - 0.06, 0.08, 0.5, "metal_negro"), B(0, 0, h, w + 0.03, 0.03, 0.62, m), INV(0, 0, 0, w, h, 0.62)]
    for k, c in enumerate(fila(n, a)): s += [B(c, 0.275, 0.1, a - 0.012, h - 0.13, 0.03, m), B(c + (a / 2 - 0.06) * (1 if k % 2 == 0 else -1), 0.3, h * 0.45, 0.02, 0.26, 0.025, "acero_brillo"), B(c, 0.292, 0.18, a - 0.14, h * 0.36, 0.008, m), B(c, 0.292, h * 0.5, a - 0.14, h * 0.42, 0.008, m)]
    return P(M, s, x, z, y, rot, botin="ropero", dim=(w, h, 0.62))
def comoda(M, x, z, y=0, rot=0, w=1.1, m="madera_noble", patas_m="metal_negro", cosas=True):
    s = [B(0, -0.01, 0.12, w, 0.72, 0.46, m), B(0, 0, 0.84, w + 0.04, 0.03, 0.52, m), INV(0, 0, 0, w, 0.87, 0.5)] + patas(w, 0.46, 0.12, 0.05, patas_m)
    for c in fila(2, w / 2):
        for f in range(3): s += [B(c, 0.23, 0.14 + f * 0.235, w / 2 - 0.02, 0.215, 0.024, m), B(c, 0.25, 0.235 + f * 0.235, 0.12, 0.018, 0.022, "acero_brillo")]
    if cosas: s += s_arriba(M.rnd, w - 0.12, 0.46, 0.87, tema(M), max(2, int(w / 0.38)))
    return P(M, s, x, z, y, rot, True, botin="comoda", dim=(w, 0.87, 0.5))
def mesita(M, x, z, y=0, rot=0, m="madera_noble", lampara=True):
    s = [B(0, 0, 0.1, 0.48, 0.4, 0.4, m), B(0, 0, 0.5, 0.52, 0.03, 0.44, m), B(0, 0.205, 0.3, 0.44, 0.17, 0.02, m), B(0, 0.205, 0.12, 0.44, 0.16, 0.02, m), B(0, 0.22, 0.38, 0.1, 0.015, 0.02, "acero_brillo"), INV(0, 0, 0, 0.5, 0.53, 0.42)] + patas(0.48, 0.4, 0.1, 0.04)
    r = M.rnd; on = r.random() < 0.75
    if lampara: s += V.s_velador(0.08, -0.06, 0.53, r.choice(["oro", "equipo_blanco", "metal_negro"]), "velador" if on else "pantalla_tela", 0.95)
    s += V.s_libros(-0.12, 0.06, 0.53, r, r.randint(1, 3)) if r.random() < 0.6 else V.s_vaso(-0.13, 0.1, 0.53) + V.s_foto(-0.13, -0.08, 0.53, r.randint(1, 4), 15, 0.13, 0.1)
    if lampara and on: V.hz(M, x, z, y + 0.98, rot, 0.08, -0.02, 6.5, V.CAL, r_=4)
    return P(M, s, x, z, y, rot, botin="cajon", dim=(0.5, 0.53, 0.42))
def escritorio(M, x, z, y=0, rot=0, w=1.6, d=0.75, m="madera_noble", pc=1, cajones=True, silla=True, lap=False):
    """rot 0: el que trabaja se sienta al SUR (frente = cajones)."""
    s = [B(0, 0, 0.71, w, 0.035, d, m), B(0, -d / 2 + 0.03, 0.3, w - 0.1, 0.4, 0.02, "metal_pintado"), INV(0, 0, 0, w, 0.75, d)]
    if cajones:
        s += [B(w / 2 - 0.24, 0, 0.03, 0.42, 0.68, d - 0.06, "metal_pintado")]
        for f in range(3): s += [B(w / 2 - 0.24, d / 2 - 0.015, 0.05 + f * 0.22, 0.4, 0.205, 0.02, "equipo_gris"), B(w / 2 - 0.24, d / 2 + 0.0, 0.15 + f * 0.22, 0.14, 0.016, 0.02, "acero_brillo")]
        s += [B(-w / 2 + 0.03, 0, 0, 0.05, 0.71, d - 0.08, "metal_negro")]
    else: s += patas(w, d, 0.71)
    r = M.rnd; dd = d / 2; t = 0.746
    for k in range(pc): c = (k - (pc - 1) / 2) * 0.62 - 0.08; s += V.s_monitor(c, -0.14, t, r.choice([1, 2, 3, 4, 5, 6, 7, 8, 1, 2, 3, 0]), rot=(k - (pc - 1) / 2) * 14)
    if pc: s += V.s_teclado(-0.08, 0.15, t, 1 + (r.random() < 0.3)) + [B(-w / 2 + 0.16, 0.05, 0.02, 0.18, 0.4, 0.42, "metal_negro")]
    elif lap: s += V.s_notebook(0, 0.02, t, r.choice([2, 4, 7]))
    izq = [lambda x_: V.s_flexo(x_ - 0.05, -dd + 0.14, t, 35), lambda x_: V.s_carpetas(x_, -0.12, t, r, 4) + V.s_taza(x_ + 0.02, 0.13, t), lambda x_: V.s_telefono(x_, 0.05, t, 12) + V.s_lapices(x_ - 0.02, -0.2, t), lambda x_: V.s_florero(x_, -0.2, t, r, a=0.8) + V.s_papel(x_, 0.1, t + 0.001, r.randint(1, 5), 15)]
    der = [lambda x_: [B(x_, -0.14, t, 0.21, 0.07, 0.29, "papel"), DB("papel_2", x_, -0.14, t + 0.071, cara="t")] + V.s_taza(x_ - 0.03, 0.14, t, "cont_rojo"), lambda x_: V.s_foto(x_, -0.2, t, r.randint(1, 4), -18) + V.s_papel(x_, 0.12, t + 0.001, r.randint(1, 5), -9), lambda x_: V.s_lapices(x_ + 0.03, -0.2, t) + V.s_libros(x_, 0.02, t, r, 3), lambda x_: V.s_flexo(x_ + 0.05, -dd + 0.14, t, -35)]
    a, b = r.randrange(4), r.randrange(4); b = 0 if a == 0 and b == 3 else b
    if w > 1.3: s += izq[a](-w / 2 + 0.2)
    s += der[b](w / 2 - 0.2); s += V.s_papel(-0.05 if not pc else 0.36 - 0.1 * (w < 1.5), 0.24, t + 0.001, r.randint(1, 5), r.uniform(-20, 20)) if w >= 1.5 else []
    if (a == 0 and w > 1.3) or b == 3: V.hz(M, x, z, y + 1.06, rot, (-1 if a == 0 and w > 1.3 else 1) * (w / 2 - 0.2), -dd + 0.3, 6, V.CAL, r_=4)
    g = P(M, s, x, z, y, rot, True, botin="escritorio", dim=(w, 0.75, d)); r = math.radians(rot)
    if pc: M.botin("computadora", x + math.cos(r) * -0.08, z + math.sin(r) * -0.08, y + 0.75, rot, (0.6, 0.5, 0.3), arriba=True)
    if silla: silla_of(M, x - math.sin(r) * 0.72, z + math.cos(r) * 0.72, y, rot + 180 + (int(abs(x * 13 + z * 5)) % 50 - 25))
    return g
def silla_of(M, x, z, y=0, rot=0, m="tela_oscura"):
    s = [B(0, 0, 0.44, 0.48, 0.07, 0.47, m), B(0, -0.23, 0.58, 0.45, 0.5, 0.05, m, r3=[-8, 0]), C(0, 0, 0.1, 0.05, 0.34, "acero_brillo"), B(-0.27, 0, 0.62, 0.04, 0.03, 0.26, "metal_negro"), B(0.27, 0, 0.62, 0.04, 0.03, 0.26, "metal_negro"), B(-0.27, 0.0, 0.48, 0.03, 0.15, 0.03, "metal_negro"), B(0.27, 0.0, 0.48, 0.03, 0.15, 0.03, "metal_negro")]
    for k in range(5): a = k * 1.2566; s += [SG([0, 0.1, 0], [math.cos(a) * 0.28, 0.06, math.sin(a) * 0.28], 0.035, "metal_negro", q=True), E(math.cos(a) * 0.28, math.sin(a) * 0.28, 0, 0.06, 0.06, 0.06, "goma")]
    if M.rnd.random() < 0.22: s += [B(0, -0.27, 0.6, 0.46, 0.5, 0.09, M.rnd.choice(["ropa_a", "ropa_c", "ropa_b"]), r3=[-8, 0]), B(0, -0.24, 1.02, 0.36, 0.06, 0.12, "ropa_a")]
    return P(M, s, x, z, y, rot)
def archivador(M, x, z, y=0, rot=0, n=2, m="chapa_gris"):
    w = 0.46 * n; s = [B(0, -0.01, 0, w, 1.34, 0.6, m), INV(0, 0, 0, w, 1.35, 0.62)]
    for c in fila(n, 0.46):
        for f in range(4): s += [B(c, 0.295, 0.03 + f * 0.325, 0.44, 0.31, 0.024, m), B(c, 0.315, 0.2 + f * 0.325, 0.14, 0.02, 0.025, "acero_brillo"), B(c, 0.309, 0.25 + f * 0.325, 0.1, 0.05, 0.004, "papel")]
    s += s_arriba(M.rnd, w, 0.5, 1.34, "oficina", n - (n > 2))
    return P(M, s, x, z, y, rot, True, botin="archivador", dim=(w, 1.35, 0.62))
def casilleros(M, x, z, y=0, rot=0, n=4, m="chapa_azul"):
    w = 0.4 * n; s = [B(0, -0.01, 0.08, w, 1.82, 0.46, m), B(0, 0, 0, w - 0.04, 0.08, 0.42, "metal_negro"), INV(0, 0, 0, w, 1.9, 0.5)]
    for k, c in enumerate(fila(n, 0.4)):
        s += [B(c, 0.232, 0.1, 0.385, 1.78, 0.02, m), B(c + 0.14, 0.25, 0.95, 0.025, 0.1, 0.03, "acero_brillo"), B(c, 0.244, 1.72, 0.1, 0.05, 0.004, "papel")] + [B(c, 0.244, 1.52 + q * 0.035, 0.2, 0.012, 0.004, "metal_negro") for q in range(4)]
    return P(M, s, x, z, y, rot, botin="casillero", dim=(w, 1.9, 0.5))
def caja_fuerte(M, x, z, y=0, rot=0, w=0.7, h=0.9, m="puerta_blindada"):
    s = [B(0, -0.02, 0, w, h, 0.62, m), B(0, 0.3, 0.05, w - 0.08, h - 0.1, 0.05, m), T_(-w * 0.12, 0.325, h * 0.55, [[0, 0], [0.09, 0], [0.09, 0.02], [0.05, 0.03], [0, 0.03]], "acero_brillo", "z", 20), B(w * 0.2, 0.34, h * 0.48, 0.05, 0.16, 0.03, "acero_brillo"), B(w * 0.2, 0.33, h * 0.75, 0.12, 0.07, 0.01, "pantalla_verde"), INV(0, 0, 0, w, h, 0.68)]
    s += [C(-w / 2 + 0.05, 0.31, 0.1 + q * (h - 0.32), 0.035, 0.12, "acero_brillo") for q in (0, 1)]
    return P(M, s, x, z, y, rot, True, botin="caja_fuerte", dim=(w, h, 0.68))
def mesada(M, x, z, y=0, rot=0, w=2.4, pileta=True, alacena=True, m="madera_blanca", tapa="marmol_negro", anafe=False):
    n = max(2, int(round(w / 0.6))); a = w / n; s = [B(0, 0, 0.1, w, 0.76, 0.56, m), B(0, 0, 0, w, 0.1, 0.5, "metal_negro"), B(0, 0.01, 0.86, w + 0.02, 0.04, 0.64, tapa), INV(0, 0, 0, w, 0.9, 0.62)]
    for k, c in enumerate(fila(n, a)): s += [B(c, 0.29, 0.12, a - 0.012, 0.72, 0.022, m), B(c, 0.31, 0.76, a * 0.4, 0.015, 0.02, "acero_brillo")]
    s.append(B(0, -0.31, 0.9, w, 0.5, 0.012, "azulejo"))
    if pileta: s += [B(-w * 0.22, 0.02, 0.885, 0.52, 0.02, 0.4, "acero_brillo"), B(-w * 0.22, 0.02, 0.906, 0.44, 0.002, 0.32, "metal_negro"), SG([-w * 0.22, 0.9, -0.2], [-w * 0.22, 1.2, -0.2], 0.03, "acero_brillo"), SG([-w * 0.22, 1.2, -0.2], [-w * 0.22, 1.18, 0.02], 0.025, "acero_brillo", tapas=True)]
    L = [V.s_microondas, V.s_cafetera, V.s_tostadora, V.s_cuchillos, V.s_pava, V.s_frascos, V.s_escurridor]; r = M.rnd; r.shuffle(L); u0 = (-w * 0.22 + 0.34) if pileta else -w / 2 + 0.2; u1 = w * 0.24 - 0.36 if anafe else w / 2 - 0.12; u = u0 + 0.16
    for f in L:
        an = {V.s_microondas: 0.54, V.s_escurridor: 0.44, V.s_frascos: 0.36, V.s_tostadora: 0.34}.get(f, 0.26)
        if u + an - 0.16 > u1 + 0.02: continue
        s += f(u + an / 2 - 0.13 if f is not V.s_frascos else u, -0.08, 0.9); u += an + 0.05
    if pileta: s += V.s_botella(-w * 0.22 - 0.3, -0.18, 0.9, "cont_verde", 0.2) + [B(-w * 0.22 + 0.1, 0.0, 0.89, 0.2, 0.05, 0.18, "equipo_blanco", rot=20)]
    if anafe: s += [B(w * 0.24, 0.02, 0.9, 0.56, 0.012, 0.48, "vidrio_oscuro")] + [T_(w * 0.24 + a_, 0.02 + b_, 0.912, [[0.07, 0], [0.08, 0.002], [0.09, 0]], "metal_pintado", lados=18) for a_ in (-0.13, 0.13) for b_ in (-0.11, 0.11)]
    P(M, s, x, z, y, rot, True, botin="alacena", dim=(w, 0.9, 0.62))
    if alacena:
        t = [B(0, 0, 0, w, 0.7, 0.32, m)]
        for k, c in enumerate(fila(n, a)): t += [B(c, 0.17, 0.01, a - 0.012, 0.68, 0.02, m), B(c + a * 0.36 * (1 if k % 2 == 0 else -1), 0.185, 0.05, 0.015, 0.14, 0.018, "acero_brillo")]
        r = math.radians(rot); g = P(M, [dict(q, colgado=True) for q in t], x + math.sin(r) * 0.15, z - math.cos(r) * 0.15, y + 1.5, rot)
def cocina(M, x, z, y=0, rot=0, m="acero_cepillado"):
    s = [B(0, -0.02, 0.06, 0.6, 0.82, 0.58, m), B(0, 0, 0.88, 0.6, 0.025, 0.62, "metal_negro"), B(0, 0.28, 0.2, 0.52, 0.42, 0.03, "vidrio_oscuro"), B(0, 0.32, 0.65, 0.46, 0.022, 0.03, "acero_brillo"), B(0, 0.28, 0.72, 0.56, 0.1, 0.02, "metal_negro"), INV(0, 0, 0, 0.6, 0.91, 0.64)]
    s += [T_(a, b, 0.905, [[0.05, 0], [0.09, 0.004], [0.09, 0.014], [0.05, 0.012]], "metal_negro", lados=16) for a in (-0.14, 0.14) for b in (-0.13, 0.13)] + [T_(-0.2 + k * 0.1, 0.29, 0.77, [[0, 0], [0.02, 0], [0.02, 0.02], [0, 0.02]], "acero_brillo", "z", 10) for k in range(5)]
    s += V.s_pava(-0.14, -0.13, 0.92) + [T_(0.14, 0.12, 0.92, [[0.11, 0], [0.12, 0.13], [0.125, 0.135], [0, 0.12]], "acero_brillo", lados=18), B(0.14, 0.29, 1.0, 0.03, 0.02, 0.12, "metal_negro")]
    P(M, s, x, z, y, rot, True, botin="horno", dim=(0.6, 0.91, 0.64)); r = math.radians(rot)
    M.mueble([dict(q, colgado=True) for q in (B(0, 0, 0, 0.6, 0.12, 0.45, m), B(0, -0.12, 0.12, 0.26, 0.9, 0.22, m))], x + math.sin(r) * 0.08, z - math.cos(r) * 0.08, y + 1.75, rot)
def botiquin(M, x, z, y, rot=0):
    """En la pared (y = altura)."""
    s = [dict(q, colgado=True) for q in (B(0, 0, 0, 0.42, 0.5, 0.16, "equipo_blanco"), B(0, 0.085, 0.01, 0.4, 0.48, 0.01, "equipo_blanco"), B(0, 0.092, 0.2, 0.22, 0.07, 0.004, "pintura_roja"), B(0, 0.092, 0.125, 0.07, 0.22, 0.004, "pintura_roja"), B(0.17, 0.095, 0.22, 0.015, 0.06, 0.012, "acero_brillo"))]
    return P(M, s, x, z, y, rot, botin="botiquin", dim=(0.42, 0.5, 0.17), arriba=True)
def caja_militar(M, x, z, y=0, rot=0, w=1.15, m="verde_militar", tipo="caja_militar"):
    s = [B(0, 0, 0.03, w, 0.4, 0.56, m), B(0, 0, 0.44, w + 0.02, 0.09, 0.58, m), INV(0, 0, 0, w, 0.54, 0.58)] + [B(k * w * 0.32, 0.29, 0.34, 0.06, 0.13, 0.02, "acero_brillo") for k in (-1, 1)] + [B(sx * (w / 2 + 0.012), 0, 0.27, 0.02, 0.05, 0.2, "metal_negro") for sx in (-1, 1)] + [B(k * w * 0.36, 0, 0, 0.07, 0.03, 0.56, "metal_negro") for k in (-1, 1)] + [B(0, 0.283, 0.14, w * 0.42, 0.12, 0.004, "cartel_amarillo_p")]
    return P(M, s, x, z, y, rot, True, botin=tipo, dim=(w, 0.54, 0.58))
def valija(M, x, z, y=0, rot=0, m="cuero"):
    s = [B(0, 0, 0, 0.72, 0.2, 0.48, m), B(0, 0, 0.098, 0.73, 0.012, 0.49, "metal_negro"), B(0, 0.25, 0.07, 0.16, 0.05, 0.025, "metal_negro")] + [B(k * 0.24, 0.245, 0.07, 0.05, 0.06, 0.012, "oro") for k in (-1, 1)] + [B(k * 0.32, 0, 0.0, 0.05, 0.204, 0.49, "metal_negro") for k in (-1, 1)]
    return P(M, s, x, z, y, rot, botin="valija", dim=(0.72, 0.2, 0.48))
def cajas(M, x, z, y=0, rot=0, n=4, botin=True):
    """Pila de cajas de cartón con cinta."""
    pos = [(0, 0, 0, 0.6, 0.45, 0.5, 4), (0.58, 0.04, 0, 0.5, 0.4, 0.45, -9), (0.06, 0.02, 0.45, 0.5, 0.38, 0.42, 12), (0.55, 0, 0.4, 0.42, 0.32, 0.38, -20), (-0.58, 0.05, 0, 0.46, 0.5, 0.44, 7)][:n]; s = []
    for a, b, c, w, h, d, r in pos: s += V.s_caja(a, b, c, w, h, d, M.rnd, r) + [INV(a, b, c, w, h, d)]
    return P(M, s, x, z, y, rot, True, botin="caja_carton" if botin else None, dim=(1.1, 0.8, 0.5))
def estanteria(M, x, z, y=0, rot=0, w=1.8, h=2.1, d=0.5, llena=0.8, m="chapa_gris", tipo="estante", cosas="cajas", doble=False):
    """Estantería metálica con carga. doble = se ve y se revisa de los dos lados."""
    r = M.rnd; ne = 4; s = [B(sx * (w / 2 - 0.02), sz * (d / 2 - 0.02), 0, 0.04, h, 0.04, "metal_pintado") for sx in (-1, 1) for sz in (-1, 1)] + [INV(0, 0, 0, w, h, d)]
    for k in range(ne + 1):
        yy = 0.08 + k * (h - 0.12) / ne; s.append(B(0, 0, yy, w, 0.035, d, m)); u = -w / 2 + 0.08; alto = (h - 0.12) / ne - 0.08
        if k == ne: continue
        pref, nv = {"cajas": ("cajitas", 6), "archivo": ("carpetas", 6) if r.random() < 0.6 else ("archivo", 4), "comida": ("comida", 6), "remedios": ("remedios", 5), "ropa": ("ropa_doblada", 4), "libros": ("libros", 10)}[cosas]; hd = min(alto + 0.035, 0.40)
        s.append(B(0, 0, yy + 0.035, w - 0.09, hd - 0.004, d * 0.74, "gris_oscuro")); s += frente(pref, nv, w - 0.09, hd, d * 0.37 + 0.004, yy + 0.035, r) + mete(frente(pref, nv, w - 0.09, hd, d * 0.37 + 0.004, yy + 0.035, r), rot=180)
    u = -w / 2 + 0.3
    while u < w / 2 - 0.2:
        if r.random() < llena: s += V.s_caja(u, r.uniform(-0.03, 0.03), h, r.uniform(0.34, 0.5), r.uniform(0.2, 0.34), d * 0.8, r, r.uniform(-9, 9)) if r.random() < 0.7 else [E(u, 0, h, 0.5, 0.26, d * 0.8, r.choice(["tela_gris", "tela_oliva", "tela_oscura"]))]
        u += 0.56
    P(M, s, x, z, y, rot, True, botin=tipo, dim=(w, h, d))
def biblioteca(M, x, z, y=0, rot=0, w=1.6, h=2.3, m="madera_oscura"):
    r = M.rnd; s = [B(0, -0.15, 0, w, h, 0.02, m), INV(0, 0, 0, w, h, 0.34)] + [B(sx * (w / 2 - 0.015), 0, 0, 0.03, h, 0.32, m) for sx in (-1, 1)]; ne = 6
    for k in range(ne + 1):
        yy = 0.06 + k * (h - 0.09) / ne; s.append(B(0, 0, yy, w - 0.05, 0.03, 0.31, m))
        if k == ne: continue
        u = -w / 2 + 0.05; alto = (h - 0.09) / ne - 0.05
        q = r.random()
        if q < 0.14: s += s_arriba(r, w - 0.2, 0.25, yy + 0.03, "lujo" if tema(M) == "lujo" else "casa", 3) if alto > 0.42 else V.s_foto(-w * 0.25, 0.02, yy + 0.03, r.randint(1, 4)) + V.s_libros(w * 0.05, 0, yy + 0.03, r, 4, 0) + [E(w * 0.3, 0.02, yy + 0.03, 0.14, 0.2, 0.13, r.choice(["oro", "cont_celeste", "cobre"]))]
        else: s.append(B(0, -0.03, yy + 0.03, w - 0.08, min(alto, 0.31) * 0.6, 0.2, "libro_c")); s += frente("libros", 10, w - 0.07, min(alto + 0.018, 0.33), 0.085 + r.uniform(0, 0.02), yy + 0.03, r)
    s += V.s_caja(-w * 0.25, 0, h, 0.4, 0.2, 0.28, r) + [T_(w * 0.2, 0, h, [[0.06, 0], [0.11, 0.1], [0.06, 0.24], [0.07, 0.26]], "cobre", lados=12)]
    return P(M, s, x, z, y, rot, botin="biblioteca", dim=(w, h, 0.34))
def registradora(M, x, z, y, rot=0):
    s = [B(0, 0, 0, 0.42, 0.12, 0.42, "metal_negro"), B(0, 0.215, 0.02, 0.38, 0.08, 0.012, "equipo_gris"), B(0, -0.05, 0.12, 0.34, 0.1, 0.26, "metal_pintado", r3=[14, 0]), B(0, -0.14, 0.24, 0.26, 0.16, 0.03, "metal_negro"), B(0, -0.122, 0.26, 0.22, 0.12, 0.005, "pantalla_verde")]
    return P(M, s, x, z, y, rot, botin="registradora", dim=(0.42, 0.4, 0.44), arriba=True)
def tacho(M, x, z, y=0, rot=0, m="metal_pintado"):
    s = [T_(0, 0, 0, [[0.15, 0], [0.18, 0.55], [0.19, 0.56], [0.17, 0.57], [0.17, 0.5], [0, 0.48]], m, lados=18), E(0.02, 0, 0.42, 0.28, 0.16, 0.26, "papel"), INV(0, 0, 0, 0.32, 0.5, 0.32)]
    return P(M, s, x, z, y, rot, botin="tacho", dim=(0.38, 0.57, 0.38))
def lavarropas(M, x, z, y=0, rot=0):
    s = [B(0, 0, 0.02, 0.6, 0.84, 0.58, "equipo_blanco"), T_(0, 0.29, 0.42, [[0, 0], [0.17, 0.0], [0.2, 0.01], [0.22, 0.03], [0.2, 0.05], [0.16, 0.03], [0, 0.02]], "equipo_gris", "z", 24), T_(0, 0.312, 0.42, [[0, 0], [0.155, 0]], "vidrio_oscuro", "z", 24), B(0, 0.293, 0.73, 0.56, 0.1, 0.01, "equipo_gris"), B(0.16, 0.3, 0.75, 0.16, 0.05, 0.006, "pantalla_on"), INV(0, 0, 0, 0.6, 0.86, 0.6)]
    r = M.rnd; s += r.choice([lambda: [B(0, 0, 0.86, 0.46, 0.03, 0.36, "mimbre"), T_(0, 0, 0.88, [[0.2, 0], [0.23, 0.2], [0.22, 0.2]], "mimbre", lados=14), E(0, 0, 0.95, 0.4, 0.2, 0.36, r.choice(["ropa_a", "ropa_b", "sabana"]))], lambda: [B(-0.14, 0, 0.86, 0.16, 0.24, 0.1, "cont_azul"), C(0.06, 0, 0.86, 0.1, 0.22, "cont_naranja"), B(0.2, 0.02, 0.86, 0.12, 0.16, 0.1, "cont_verde")], lambda: V.s_toalla(0, 0, 0.86, 4)])()
    return P(M, s, x, z, y, rot, True, botin="lavarropas", dim=(0.6, 0.86, 0.62))
def expendedora(M, x, z, y=0, rot=0, m="cont_rojo"):
    m = {"cont_rojo": "auto_rojo", "cont_azul": "auto_azul", "gris_oscuro": "auto_negro"}.get(m, m)      # chapa pintada y limpia, no de contenedor
    s = [B(0, -0.02, 0.06, 0.95, 1.8, 0.78, m), B(-0.1, 0.375, 0.55, 0.66, 1.2, 0.02, "vidrio_luz"), B(0.35, 0.38, 0.9, 0.16, 0.5, 0.02, "metal_negro"), B(0.35, 0.395, 1.2, 0.1, 0.08, 0.01, "pantalla_verde"), B(-0.1, 0.38, 0.2, 0.6, 0.2, 0.02, "metal_negro"), B(0, 0, 0, 0.9, 0.06, 0.7, "metal_negro"), INV(0, 0, 0, 0.95, 1.86, 0.82)]
    s.append(DB("vending_%d" % M.rnd.randint(1, 3), -0.1, 0.388, 0.56, 0.64, 1.18))
    P(M, s, x, z, y, rot, True, botin="expendedora", dim=(0.95, 1.86, 0.82)); r = math.radians(rot)
    M.luz("foco", x - math.sin(r) * 0.85, z + math.cos(r) * 0.85, y + 1.2, 9, [0.75, 0.88, 1.0], 4)

# ------------------------------------------------------------------------------------------------ dormir, sentarse, comer
def cama(M, x, z, y=0, rot=0, w=1.6, manta="tela_azul", m="madera_noble"):
    """rot 0: cabecera al norte."""
    s = [B(0, 0, 0.1, w, 0.22, 2.02, m), B(0, 0.01, 0.32, w - 0.06, 0.2, 1.96, "sabana"), B(0, 0.28, 0.5, w + 0.02, 0.07, 1.42, manta), B(0, -0.36, 0.52, w - 0.02, 0.06, 0.2, "sabana"), B(0, -1.03, 0.0, w + 0.1, 1.1, 0.07, m), INV(0, 0, 0, w, 0.6, 2.06)] + patas(w, 2.0, 0.1, 0.07)
    for c in (fila(2, w / 2) if w > 1.2 else [0]): s.append(E(c, -0.74, 0.5, w / 2 * 0.86 if w > 1.2 else w * 0.7, 0.18, 0.4, "sabana"))
    for sx in (-1, 1): s.append(B(sx * (w / 2 + 0.012), 0.28, 0.26, 0.03, 0.29, 1.4, manta))
    r = M.rnd; ot = r.choice(["tela_mostaza", "tela_crema", "tela_terracota", "tela_oliva"])
    for c in (fila(2, w / 2) if w > 1.2 else [0]): s.append(E(c + r.uniform(-0.03, 0.03), -0.55, 0.53, w / 2 * 0.66 if w > 1.2 else 0.5, 0.17, 0.3, ot, rot=r.uniform(-9, 9)))
    if r.random() < 0.6: s += [B(0, 0.72, 0.555, w + 0.05, 0.03, 0.46, ot)] + [B(sx * (w / 2 + 0.032), 0.72, 0.34, 0.02, 0.24, 0.46, ot) for sx in (-1, 1)]
    else: s += [E(w * 0.12, 0.45, 0.46, w * 0.8, 0.24, 0.7, manta, rot=r.uniform(-24, 24)), E(-w * 0.2, 0.7, 0.47, w * 0.5, 0.18, 0.5, "sabana", rot=30)]
    s += V.s_libros(-w * 0.18, 0.2, 0.572, r, 1, 20) if r.random() < 0.4 else [B(w * 0.15, 0.25, 0.572, 0.36, 0.03, 0.3, r.choice(["ropa_a", "ropa_b", "ropa_c"]), rot=14)]
    return P(M, s, x, z, y, rot, True, "cama")
def sofa(M, x, z, y=0, rot=0, w=2.2, m="cuero", d=0.92, almo="tela_oscura"):
    n = max(1, int(round((w - 0.4) / 0.75))); a = (w - 0.4) / n; s = [B(0, 0, 0.06, w, 0.24, d, m), B(0, -d / 2 + 0.12, 0.3, w, 0.5, 0.24, m), INV(0, 0, 0, w, 0.8, d)] + [B(sx * (w / 2 - 0.1), 0, 0.06, 0.2, 0.54, d, m) for sx in (-1, 1)] + patas(w, d, 0.06, 0.05)
    for c in fila(n, a): s += [B(c, 0.09, 0.3, a - 0.015, 0.15, d - 0.3, m), B(c, -d / 2 + 0.3, 0.44, a - 0.02, 0.4, 0.15, m, r3=[-10, 0])]
    r = M.rnd; cs = r.sample(["tela_mostaza", "tela_crema", "tela_terracota", "tela_oliva", almo], 3)
    if w > 1.6: s += [B(-w / 2 + 0.4, 0.02, 0.46, 0.42, 0.38, 0.13, cs[0], r3=[-24, 0], rot=14), B(-w / 2 + 0.74, 0.08, 0.46, 0.34, 0.32, 0.12, cs[1], r3=[-30, 0], rot=-8), B(w / 2 - 0.42, 0.02, 0.46, 0.42, 0.38, 0.13, cs[2], r3=[-24, 0], rot=-15)]
    else: s += [B(0.05, 0.0, 0.46, 0.4, 0.36, 0.13, cs[0], r3=[-24, 0], rot=8)]
    if r.random() < 0.55: s += [B(w / 2 - 0.1, 0.06, 0.6, 0.25, 0.025, 0.55, cs[1]), B(w / 2 + 0.012, 0.06, 0.25, 0.022, 0.37, 0.55, cs[1]), B(w / 2 - 0.212, 0.06, 0.46, 0.022, 0.15, 0.55, cs[1])]
    return P(M, s, x, z, y, rot, True, "sillon")
def sillon(M, x, z, y=0, rot=0, m="cuero"): return sofa(M, x, z, y, rot, 1.0, m, 0.88)
def mesa_ratona(M, x, z, y=0, rot=0, w=1.1, d=0.6, m="madera_oscura", cosas=True):
    s = [B(0, 0, 0.36, w, 0.045, d, m), B(0, 0, 0.12, w - 0.16, 0.03, d - 0.14, m), INV(0, 0, 0, w, 0.41, d)] + patas(w, d, 0.36, 0.05, m)
    r = M.rnd; h = 0.406
    if cosas: s += V.s_revistas(-w * 0.27, 0.05, h, r, 3) + V.s_taza(w * 0.02, 0.17, h, r.choice(["equipo_blanco", "cont_celeste", "cont_rojo"])) + r.choice([lambda: V.s_florero(w * 0.2, -0.06, h, r), lambda: V.s_frutera(w * 0.24, -0.03, h), lambda: V.s_vela(w * 0.2, -0.05, h) + V.s_vela(w * 0.29, 0.03, h, 0.07) + V.s_vela(w * 0.2, 0.06, h, 0.05), lambda: V.s_botella(w * 0.22, -0.08, h, "vidrio_ambar", 0.27) + V.s_vaso(w * 0.12, 0.02, h, "vidrio_mate", 0.09) + V.s_vaso(w * 0.31, 0.08, h, "vidrio_mate", 0.09)])() + [B(w * 0.36, 0.16, h, 0.05, 0.018, 0.17, "metal_negro", rot=30), B(0, 0.02, 0.15, 0.4, 0.05, 0.3, "libro_b", rot=6)] + V.s_papel(w * 0.02, -0.12, h + 0.001, r.randint(1, 5), 24)
    return P(M, s, x, z, y, rot, True)
def mesa_comer(M, x, z, y=0, rot=0, w=1.8, d=0.9, m="madera_noble", sillas=6, silla_m="tela_oscura", puesta=True):
    s = [B(0, 0, 0.71, w, 0.045, d, m), INV(0, 0, 0, w, 0.76, d)] + patas(w, d, 0.71, 0.07, m, 0.07)
    if puesta:
        R_ = M.rnd; c = R_.choice([None, "libro_c", "cont_naranja", "tela_mostaza"])
        for a in fila(max(1, sillas // 2), w / max(1, sillas // 2)):
            for q in (-1, 1): s += mete(V.s_plato(0, 0, 0, c if R_.random() < 0.6 else None), a, q * d * 0.28, 0.756, 0 if q > 0 else 180) + (V.s_copa(a + 0.17, q * d * 0.1, 0.756) if R_.random() < 0.7 else V.s_vaso(a + 0.17, q * d * 0.1, 0.756))
        s += V.s_florero(0, 0, 0.756, R_, a=0.85) if R_.random() < 0.5 else V.s_botella(-0.05, 0, 0.756, "vidrio_verde") + V.s_vela(0.09, 0, 0.756, 0.18, d=0.03)
    P(M, s, x, z, y, rot, True); r = math.radians(rot); n = max(1, sillas // 2)
    for a in fila(n, w / n):
        for sg in (-1, 1): lx, lz = a + M.rnd.uniform(-0.05, 0.05), sg * (d / 2 + 0.12); silla(M, x + lx * math.cos(r) - lz * math.sin(r), z + lx * math.sin(r) + lz * math.cos(r), y, rot + (180 if sg > 0 else 0) + M.rnd.uniform(-9, 9), silla_m, m)
def silla(M, x, z, y=0, rot=0, m="tela_oscura", p="madera_noble"):
    s = [B(0, 0, 0.42, 0.44, 0.05, 0.43, m), B(0, -0.2, 0.5, 0.42, 0.44, 0.035, m, r3=[-7, 0])] + [B(sx * 0.19, sz * 0.18, 0, 0.035, 0.42, 0.035, p) for sx in (-1, 1) for sz in (-1, 1)]
    return P(M, s, x, z, y, rot)
def taburete(M, x, z, y=0, m="cuero"): return P(M, [C(0, 0, 0.7, 0.36, 0.07, m), C(0, 0, 0.03, 0.05, 0.67, "acero_brillo"), C(0, 0, 0, 0.4, 0.03, "acero_brillo"), T_(0, 0, 0.28, [[0.15, 0], [0.165, 0.012], [0.15, 0.024]], "acero_brillo", lados=18)], x, z, y, 0)
def mueble_tv(M, x, z, y=0, rot=0, w=1.9, tv=1.45, m="madera_oscura", on=False):
    s = [B(0, 0, 0.1, w, 0.36, 0.4, m), INV(0, 0, 0, w, 0.46, 0.42)] + patas(w, 0.4, 0.1) + [B(c, 0.205, 0.12, w / 3 - 0.015, 0.32, 0.015, m) for c in fila(3, w / 3)] + [B(0, -0.05, 0.46, 0.5, 0.02, 0.2, "metal_negro"), B(0, -0.08, 0.48, 0.08, 0.1, 0.04, "metal_negro"), B(0, -0.06, 0.56, tv, tv * 0.57, 0.04, "metal_negro"), (DB("pan_tele_%d" % M.rnd.randint(1, 5), 0, -0.036, 0.575, tv - 0.03, tv * 0.57 - 0.03) if on else B(0, -0.037, 0.575, tv - 0.03, tv * 0.57 - 0.03, 0.006, "vidrio_oscuro"))]
    r = M.rnd; s += [B(w / 2 - 0.12, 0, 0.46, 0.16, 0.3, 0.18, "metal_negro"), B(-w / 2 + 0.12, 0, 0.46, 0.16, 0.3, 0.18, "metal_negro"), B(-w * 0.27, 0.1, 0.46, 0.26, 0.05, 0.18, "gris_oscuro"), B(w * 0.22, 0.12, 0.46, 0.12, 0.03, 0.08, "equipo_blanco", rot=20)] + V.s_libros(w * 0.34 - 0.08, 0.08, 0.46, r, 2) + [T_(q * (w / 2 - 0.12), 0.091, 0.56 + h, [[0, 0], [0.055, 0], [0.06, 0.006]], "gris_oscuro", "z", 14) for q in (-1, 1) for h in (0, 0.13)]
    P(M, s, x, z, y, rot, True, botin="cajon", dim=(w, 0.46, 0.42)); r = math.radians(rot)
    if on: M.luz("foco", x - math.sin(r) * 0.8, z + math.cos(r) * 0.8, y + 0.95, 11, [0.45, 0.65, 1.0], 5)
def alfombra(M, x, z, y, w, d, m="alfombra_azul", rot=0, dib=None):
    """Alfombra con dibujo; m queda abajo porque de ahí sale el sonido de la pisada."""
    r = M.rnd; dib = dib or r.choice({"alfombra": ["alfombra_persa_1", "alfombra_persa_3", "alfombra_persa_4"], "alfombra_azul": ["alfombra_persa_2", "alfombra_moderna_4", "alfombra_moderna_1"]}.get(m, ["alfombra_moderna_1", "alfombra_moderna_2", "alfombra_moderna_3"]))
    M.caja(x, z, y + 0.002, w, 0.010, d, m, False, rot, "piso_pintado"); g = d > w; M.dib(dib, x, z, y + 0.0125, rot + (90 if g else 0), d if g else w, w if g else d, "t", "piso_pintado")
def cuadro(M, x, z, y, rot, w=1.2, h=0.8, m="cuadro_a", marco="metal_negro", dib=None):
    r = M.rnd; dib = dib or "pintura_%d" % r.choice({"cuadro_a": [2, 8, 10, 3], "cuadro_b": [4, 6, 9, 7], "cuadro_c": [1, 3, 5, 7]}[m]); marco = marco if marco != "metal_negro" else r.choice(["metal_negro", "madera_oscura", "oro"])
    M.mueble([dict(q, colgado=True) for q in (B(0, 0.02, 0, w, h, 0.04, marco), DB(dib, 0, 0.0425, 0.045, w - 0.09, h - 0.09))], x, z, y, rot, False, "cuadro")
def lampara_pie(M, x, z, y=0, e=26, c=(1.0, 0.78, 0.5)):
    P(M, [C(0, 0, 0, 0.3, 0.025, "metal_negro"), C(0, 0, 0.02, 0.028, 1.45, "metal_negro"), T_(0, 0, 1.4, [[0.21, 0], [0.14, 0.3]], "pantalla_tela", lados=20), T_(0, 0, 1.4, [[0.13, 0.295], [0.2, 0.005]], "pantalla_tela", lados=20)], x, z, y); M.luz("foco", x, z, y + 1.55, e, list(c), 6, radio=0.12)
def colgante(M, x, z, y, e=36, c=(1.0, 0.80, 0.55), d=0.5, h=0.9, m="metal_negro"):
    """Lámpara colgante (y = cielorraso)."""
    M.seg([x, y, z], [x, y - h + 0.2, z], 0.015, "metal_negro", "luminaria"); M.torno(x, z, y - h, [[d / 2, 0], [d * 0.42, 0.12], [d * 0.12, 0.22], [0, 0.23]], m, "y", 22, "luminaria"); M.torno(x, z, y - h + 0.02, [[0, 0], [d * 0.4, 0.0]], "farol_on", "y", 18, "luminaria"); M.luz("spot", x, z, y - h - 0.02, e, list(c), 7, a=[x, y - 3, z], cono=150, radio=0.1); M.luz("foco", x, z, y - h - 0.15, e * 0.16, list(c), 5)
def foco_techo(M, x, z, y, e=22, c=(1.0, 0.86, 0.66), cono=100):
    M.torno(x, z, y - 0.025, [[0, 0.004], [0.06, 0.004], [0.075, 0], [0.085, 0.024]], "equipo_blanco", "y", 14, "luminaria"); M.torno(x, z, y - 0.022, [[0, 0], [0.055, 0]], "farol_on", "y", 12, "luminaria"); M.luz("spot", x, z, y - 0.04, e, list(c), 6, a=[x, y - 3, z], cono=cono)
def panel_techo(M, x, z, y, e=46, c=(0.92, 0.96, 1.0), on=True, w=1.2, d=0.6):
    """Plafón embutido de oficina."""
    M.caja(x, z, y - 0.02, w, 0.02, d, "equipo_blanco", False, 0, "luminaria"); M.caja(x, z, y - 0.026, w - 0.08, 0.008, d - 0.08, "panel_luz" if on else "panel_apagado", False, 0, "luminaria")
    if on: M.luz("panel", x, z, y - 0.05, e, list(c), 9, eje="x" if w >= d else "z", largo=max(w, d))
# ------------------------------------------------------------------------------------------------ baño
def inodoro(M, x, z, y=0, rot=0):
    s = [T_(0, 0.08, 0, [[0.13, 0], [0.12, 0.18], [0.19, 0.34], [0.2, 0.4], [0.15, 0.41], [0.13, 0.3], [0, 0.22]], "equipo_blanco", lados=20), B(0, -0.1, 0, 0.24, 0.36, 0.3, "equipo_blanco"), B(0, -0.24, 0.36, 0.38, 0.38, 0.17, "equipo_blanco"), B(0, -0.24, 0.74, 0.4, 0.03, 0.19, "equipo_blanco"), C(0, -0.24, 0.77, 0.05, 0.015, "acero_brillo"), T_(0, 0.08, 0.41, [[0.12, 0], [0.2, 0.0], [0.205, 0.02], [0.13, 0.025]], "equipo_gris", lados=20), INV(0, 0, 0, 0.42, 0.78, 0.68), C(0.3, -0.24, 0, 0.1, 0.3, "equipo_blanco"), C(0.3, -0.24, 0.3, 0.02, 0.18, "acero_brillo"), B(-0.32, -0.3, 0.62, 0.13, 0.02, 0.09, "acero_brillo"), T_(-0.38, -0.22, 0.6, [[0.02, 0], [0.055, 0], [0.055, 0.11], [0.02, 0.11]], "equipo_blanco", "x", 14), C(0.08, -0.24, 0.77, 0.1, 0.1, "equipo_blanco")]
    return P(M, s, x, z, y, rot)
def lavatorio(M, x, z, y=0, rot=0, w=1.0, espejo=True, m="madera_noble"):
    s = [B(0, 0, 0.3, w, 0.5, 0.44, m), B(0, 0, 0.8, w + 0.02, 0.05, 0.48, "marmol"), T_(0, 0.03, 0.85, [[0.17, 0], [0.2, 0.08], [0.17, 0.08], [0.12, 0.01], [0, 0.005]], "equipo_blanco", lados=22), SG([0, 0.85, -0.17], [0, 1.04, -0.17], 0.025, "acero_brillo"), SG([0, 1.04, -0.17], [0, 1.03, -0.04], 0.022, "acero_brillo", tapas=True), B(0, 0.225, 0.55, w * 0.9, 0.012, 0.015, "acero_brillo"), INV(0, 0, 0, w, 0.88, 0.46)]
    if espejo: s += [B(0, -0.23, 1.15, w * 0.9, 0.85, 0.02, "metal_negro"), B(0, -0.218, 1.17, w * 0.86, 0.81, 0.006, "espejo")]
    s += V.s_vaso(w / 2 - 0.1, -0.14, 0.85, "cont_celeste", 0.1) + [SG([w / 2 - 0.1, 0.9, -0.14], [w / 2 - 0.06, 1.04, -0.15], 0.01, "cont_rojo", q=True), SG([w / 2 - 0.1, 0.9, -0.14], [w / 2 - 0.13, 1.03, -0.13], 0.01, "equipo_blanco", q=True), C(-w / 2 + 0.1, -0.13, 0.85, 0.07, 0.15, "vidrio_verde"), C(-w / 2 + 0.1, -0.13, 1.0, 0.02, 0.04, "acero_brillo"), B(-w * 0.2, 0.236, 0.32, 0.26, 0.25, 0.016, "sabana")]
    return P(M, s, x, z, y, rot, botin="alacena", dim=(w, 0.85, 0.48))
def ducha(M, x, z, y=0, rot=0, w=1.0, d=1.0):
    s = [B(0, 0, 0, w, 0.06, d, "equipo_blanco"), SG([0, 2.05, -d / 2 + 0.03], [0, 2.05, -d / 2 + 0.3], 0.025, "acero_brillo"), C(0, -d / 2 + 0.3, 2.0, 0.2, 0.03, "acero_brillo"), SG([0, 1.0, -d / 2 + 0.03], [0, 2.05, -d / 2 + 0.03], 0.022, "acero_brillo"), B(0, -d / 2 + 0.04, 0.95, 0.18, 0.05, 0.05, "acero_brillo"), B(-w / 2 + 0.01, 0, 0.06, 0.02, 1.9, d, "vidrio_mate"), INV(-w / 2 + 0.01, 0, 0, 0.05, 1.96, d), B(w / 2 - 0.1, -d / 2 + 0.06, 1.08, 0.18, 0.02, 0.1, "acero_brillo"), C(w / 2 - 0.14, -d / 2 + 0.06, 1.1, 0.055, 0.18, "cont_verde"), C(w / 2 - 0.07, -d / 2 + 0.06, 1.1, 0.055, 0.15, "cont_naranja"), B(-w / 2 - 0.02, 0.2, 1.2, 0.03, 0.75, 0.42, "sabana"), C(0, 0.1, 0.061, 0.09, 0.004, "acero_brillo")]
    return P(M, s, x, z, y, rot)
# ------------------------------------------------------------------------------------------------ oficina, técnica y comercio
def cubiculo(M, x, z, y=0, rot=0, w=1.8, d=1.8, pc=1):
    """Puesto con mamparas bajas (1,35 m) en L: cobertura agachado. rot 0: abierto al sur."""
    s = [B(0, -d / 2 + 0.03, 0.05, w, 1.3, 0.06, "mampara"), B(0, -d / 2 + 0.03, 1.35, w, 0.03, 0.07, "acero_brillo"), B(-w / 2 + 0.03, 0, 0.05, 0.06, 1.3, d, "mampara"), B(-w / 2 + 0.03, 0, 1.35, 0.07, 0.03, d, "acero_brillo"), INV(0, -d / 2 + 0.03, 0, w, 1.38, 0.08), INV(-w / 2 + 0.03, 0, 0, 0.08, 1.38, d), DB("postits_%d" % M.rnd.randint(1, 3), -w * 0.26, -d / 2 + 0.064, 1.02), DB("almanaque_%d" % M.rnd.randint(1, 3), w * 0.32, -d / 2 + 0.064, 0.86), DB("papel_%d" % M.rnd.randint(1, 5), w * 0.1, -d / 2 + 0.064, 1.0), DB("foto_%d" % M.rnd.randint(1, 4), -w / 2 + 0.064, -d * 0.1, 1.1, rot=270), DB("poster_%d" % M.rnd.randint(1, 6), -w / 2 + 0.064, d * 0.2, 0.72, 0.4, 0.57, rot=270)]
    M.mueble(s, x, z, y, rot, True, "mampara"); r = math.radians(rot); lz = -d / 2 + 0.45; escritorio(M, x + 0.04 * math.cos(r) - lz * math.sin(r), z + 0.04 * math.sin(r) + lz * math.cos(r), y, rot, w - 0.14, 0.72, "madera_clara", pc)
def mesa_reunion(M, x, z, y=0, rot=0, w=3.6, d=1.3, m="madera_oscura", sillas=8):
    s = [B(0, 0, 0.7, w, 0.05, d, m), B(-w * 0.3, 0, 0, 0.12, 0.7, d * 0.6, "metal_negro"), B(w * 0.3, 0, 0, 0.12, 0.7, d * 0.6, "metal_negro"), B(0, 0, 0.752, 0.5, 0.012, 0.14, "metal_negro"), INV(0, 0, 0, w, 0.75, d)] + [DB("papel_%d" % (1 + k % 5), a, b, 0.753 + 0.0005 * k, cara="t", rot=(0 if b > 0 else 180) + k * 7 % 20 - 10) for k, (a, b) in enumerate([(p, q) for p in fila(sillas // 2, w / (sillas // 2)) for q in (-d * 0.28, d * 0.28)]) if k % 3]
    r_ = M.rnd; s += V.s_telefono(w * 0.12, 0, 0.752, 90)
    for a in fila(sillas // 2, w / (sillas // 2)):
        for q in (-1, 1): s += mete(V.s_notebook(0, 0, 0, r_.randint(1, 8)), a, q * d * 0.27, 0.753, 0 if q > 0 else 180) if r_.random() < 0.22 else V.s_vaso(a + 0.2, q * d * 0.22, 0.752) if r_.random() < 0.5 else V.s_taza(a + 0.2, q * d * 0.24, 0.752)
    s += V.s_botella(-w * 0.12, 0.05, 0.752, "agua_azul", 0.24) + V.s_botella(-w * 0.12 - 0.09, -0.04, 0.752, "agua_azul", 0.24)
    P(M, s, x, z, y, rot, True); r = math.radians(rot); n = sillas // 2
    for a in fila(n, w / n):
        for sg in (-1, 1): lz = sg * (d / 2 + 0.25); silla_of(M, x + a * math.cos(r) - lz * math.sin(r), z + a * math.sin(r) + lz * math.cos(r), y, rot + (180 if sg > 0 else 0) + M.rnd.uniform(-14, 14))
def rack(M, x, z, y=0, rot=0, n=3, m="metal_negro"):
    """Fila de racks de servidores: tapan la vista de pie."""
    w = 0.62 * n; s = [B(0, -0.01, 0, w, 2.1, 0.96, m), INV(0, 0, 0, w, 2.1, 1.0)]; r = M.rnd
    for c in fila(n, 0.62):
        s += [B(c, 0.48, 0.06, 0.56, 1.98, 0.02, "gris_oscuro")]; yy = 0.12
        while yy < 1.92:
            hh = r.choice([0.045, 0.09, 0.09, 0.18]); s += [B(c, 0.493, yy, 0.5, hh - 0.012, 0.012, r.choice(["metal_negro", "metal_pintado", "metal_negro"]))]
            for q in range(2 if hh < 0.1 else 4): s.append(B(c + 0.2 - q * 0.035, 0.501, yy + hh * 0.35, 0.014, 0.014, 0.004, r.choice(["led_verde", "led_verde", "led_azul", "led_ambar"])))
            yy += hh
        s.append(B(c, -0.49, 0.1, 0.5, 1.9, 0.01, "gris_oscuro"))
    return P(M, s, x, z, y, rot, True, "rack", botin="servidor", dim=(w, 2.1, 1.0))
def barra_bar(M, x, z, y=0, rot=0, w=5.0, m="madera_oscura", cosas="bar"):
    s = [B(0, 0, 0.02, w, 1.02, 0.5, m), B(0, 0.05, 1.04, w + 0.1, 0.06, 0.72, "marmol_negro"), INV(0, 0, 0, w, 1.1, 0.66), SG([-w / 2 + 0.1, 0.2, 0.42], [w / 2 - 0.1, 0.2, 0.42], 0.04, "oro", tapas=True)] + [B(c, 0.258, 0.15, 0.8, 0.75, 0.016, m) for c in fila(int(w / 0.95), 0.95)] + [B(0, 0.262, 0.98, w, 0.03, 0.012, "farol_on")]
    r = M.rnd
    if cosas == "bar":
        s += [C(0.0, -0.12, 1.1, 0.09, 0.3, "oro"), B(0, -0.12, 1.36, 0.4, 0.06, 0.08, "oro")] + [B(k * 0.12, -0.04, 1.33, 0.025, 0.16, 0.025, ["cont_rojo", "metal_negro", "cont_verde"][k + 1]) for k in (-1, 0, 1)]; u = -w / 2 + 0.25
        while u < w / 2 - 0.2: abs(u) > 0.4 and s.extend(r.choice([lambda: V.s_copa(u, 0.12, 1.1), lambda: V.s_vaso(u, 0.15, 1.1, "vidrio_ambar", 0.09), lambda: V.s_botella(u, 0.02, 1.1, r.choice(["vidrio_verde", "vidrio_ambar"])), lambda: [T_(u, 0.1, 1.1, [[0.04, 0], [0.08, 0.04], [0, 0.03]], "madera_clara", lados=12)], lambda: V.s_vela(u, 0.05, 1.1, 0.06), lambda: []])()); u += r.uniform(0.28, 0.5)
    elif cosas == "recepcion": s += V.s_telefono(-w * 0.32, -0.02, 1.1, 180) + [T_(w * 0.1, 0.22, 1.1, [[0.05, 0], [0.045, 0.02], [0.01, 0.045], [0, 0.05]], "oro", lados=14)] + V.s_florero(w * 0.4, 0.05, 1.1, r, "equipo_blanco", 11, 1.2) + V.s_lapices(-w * 0.16, 0.1, 1.1) + V.s_papel(w * 0.24, 0.1, 1.101, 2, 12) + V.s_revistas(-w * 0.43, 0.1, 1.1, r, 3)
    return P(M, s, x, z, y, rot, True)
def botellero(M, x, z, y=0, rot=0, w=3.0, h=2.3):
    r = M.rnd; s = [B(0, -0.12, 0, w, h, 0.05, "madera_oscura"), B(0, -0.09, 1.0, w - 0.1, h - 1.1, 0.01, "espejo"), B(0, 0.02, 0, w, 0.95, 0.36, "madera_oscura"), B(0, 0.02, 0.95, w, 0.04, 0.4, "marmol_negro"), INV(0, 0, 0, w, h, 0.4)]
    for k in range(3):
        yy = 1.25 + k * 0.33; s += [B(0, 0, yy, w - 0.06, 0.025, 0.2, "vidrio_mate"), B(0, 0.1, yy - 0.012, w - 0.1, 0.012, 0.01, "farol_on")]; u = -w / 2 + 0.12
        while u < w / 2 - 0.1: b = r.choice(["vidrio_verde", "vidrio_ambar", "vidrio_ambar", "equipo_blanco", "vidrio_azul"]); hh = r.uniform(0.15, 0.2); s += [C(u, 0, yy + 0.025, 0.07, hh, b), C(u, 0, yy + 0.025 + hh, 0.026, 0.07, b)]; u += r.uniform(0.1, 0.17)
    P(M, s, x, z, y, rot, True, botin="alacena", dim=(w, 1.0, 0.4)); a = math.radians(rot); M.luz("foco", x - math.sin(a) * 0.5, z + math.cos(a) * 0.5, y + 1.7, 9, [1.0, 0.74, 0.42], 4)
def pizarra(M, x, z, y, rot, w=2.4, h=1.2, m="equipo_blanco", dib=None):
    M.mueble([dict(q, colgado=True) for q in (B(0, 0.015, 0, w, h, 0.03, "acero_brillo"), DB("pizarra_%d" % (dib or M.rnd.randint(1, 4)), 0, 0.032, 0.03, w - 0.06, h - 0.06), B(0, 0.05, -0.02, w * 0.5, 0.02, 0.07, "acero_brillo"), B(-0.1, 0.05, 0, 0.12, 0.018, 0.018, "cont_azul"), B(0.08, 0.055, 0, 0.12, 0.018, 0.018, "cont_rojo", rot=12), B(0.25, 0.05, 0, 0.12, 0.03, 0.05, "tela_oscura"))], x, z, y, rot, False, "cuadro")
def pantalla_pared(M, x, z, y, rot, w=1.8, h=1.02, m="pantalla_on", e=16, dib=None):
    a = math.radians(rot); nx, nz = -math.sin(a), math.cos(a); M.caja(x + nx * 0.03, z + nz * 0.03, y, w, h, 0.05, "metal_negro", False, rot, "cuadro"); M.dib(dib or {"pantalla_on": "pan_tele_%d" % M.rnd.randint(1, 4), "pantalla_verde": "pan_datos_2", "pantalla_ambar": "pan_datos_3"}[m], x + nx * 0.0565, z + nz * 0.0565, y + 0.02, rot, w - 0.04, h - 0.04, tag="cuadro")
    if e: M.luz("foco", x + nx * 0.7, z + nz * 0.7, y + h / 2, e, [0.45, 0.68, 1.0] if m == "pantalla_on" else [0.4, 1.0, 0.6] if m == "pantalla_verde" else [1.0, 0.7, 0.3], 5)
# ------------------------------------------------------------------------------------------------ plantas con hojas de verdad
def _hoja(vs, fs, base, dire, largo, ancho, cae, giro):
    """Hoja curva de 3 tramos con nervadura hundida (8 triángulos por cara; se ve de los dos lados)."""
    dx, dy, dz = dire; L = math.sqrt(dx * dx + dz * dz) or 1e-6; lx, lz = -dz / L, dx / L; k0 = len(vs); p = list(base)
    for i, (t, w) in enumerate(((0, 0.10), (0.36, 1.0), (0.72, 0.78), (1.0, 0.03))):
        yy = p[1] + dy * largo * t - cae * largo * t * t; px, pz = p[0] + dx * largo * t, p[2] + dz * largo * t; hw = ancho * w / 2; up = 0.28 * hw
        vs += [[px - lx * hw, yy + up + giro * hw, pz - lz * hw], [px, yy, pz], [px + lx * hw, yy + up - giro * hw, pz + lz * hw]]
    for i in range(3): a = k0 + i * 3; fs += [[a, a + 1, a + 4, a + 3], [a + 1, a + 2, a + 5, a + 4]]
def planta(M, x, z, y=0, h=1.5, tipo="ficus", maceta="maceta_gris", r_=0.24, tierra=True):
    """Planta con hojas de verdad. ficus: tronco y copa · palmera: hojas largas que caen · monstera: hojas anchas · sansevieria: lanzas."""
    r = M.rnd; g = M.grupo(); vs, fs = [], []; hm = 0.42 * min(1.0, h / 1.4) if tierra else 0.0
    if tierra: M.torno(x, z, y, [[r_ * 0.72, 0], [r_, hm * 0.96], [r_ * 1.05, hm], [r_ * 0.9, hm], [r_ * 0.88, hm - 0.05], [0, hm - 0.05]], maceta, "y", 18, "planta", g=g); M.cil(x, z, y + hm - 0.055, r_ * 1.74, 0.012, "tierra", False, "planta", g=g); M.bloque(x, z, y, r_ * 1.9, hm + 0.1, r_ * 1.9, tag="planta", g=g)
    y0 = y + hm - 0.03
    if tipo == "ficus":
        M.seg([x, y0, z], [x + 0.03, y0 + h * 0.5, z - 0.02], 0.035 + h * 0.006, "tronco", "planta"); ram = []
        for k in range(7 + int(h * 2)):
            a = k * 2.4; t = 0.32 + 0.62 * k / (7 + h * 2); q = [x + math.cos(a) * h * 0.2 * (1.25 - t), y0 + h * (t + 0.12), z + math.sin(a) * h * 0.2 * (1.25 - t)]; M.seg([x + 0.02, y0 + h * t * 0.75, z], q, 0.016, "tronco", "planta"); ram.append((q, a))
        for (q, a) in ram:
            for j in range(15): b = a + r.uniform(-2.6, 2.6); s_ = r.uniform(0.0, 0.13) * h; _hoja(vs, fs, [q[0] + math.cos(b) * s_, q[1] + r.uniform(-0.06, 0.09) * h, q[2] + math.sin(b) * s_], (math.cos(b) * 0.8, r.uniform(0.0, 0.6), math.sin(b) * 0.8), r.uniform(0.14, 0.21), r.uniform(0.075, 0.105), 0.35, r.uniform(-0.5, 0.5))
    elif tipo == "palmera":
        for k in range(15):
            a = k * 2.4 + r.uniform(-0.2, 0.2); inc = 0.35 + 0.6 * (k / 15); L = h * r.uniform(0.6, 0.82); q0 = [x, y0, z]; p1 = [x + math.cos(a) * L * 0.25 * inc, y0 + L * 0.55, z + math.sin(a) * L * 0.25 * inc]; M.seg(q0, p1, 0.014, "hoja_tallo", "planta")
            for j in range(9):
                t = j / 8; cx = p1[0] + math.cos(a) * L * 0.62 * t * inc; cy = p1[1] + L * (0.42 * t - 0.42 * t * t * inc); cz = p1[2] + math.sin(a) * L * 0.62 * t * inc
                for sg in (-1, 1): b = a + sg * (1.15 - 0.5 * t); _hoja(vs, fs, [cx, cy, cz], (math.cos(b), 0.12, math.sin(b)), h * 0.17 * (1.05 - 0.55 * t), 0.032, 0.55, 0)
    elif tipo == "monstera":
        for k in range(14):
            a = k * 2.4 + r.uniform(-0.25, 0.25); al = h * r.uniform(0.42, 0.95); R = h * r.uniform(0.12, 0.34); q = [x + math.cos(a) * R, y0 + al, z + math.sin(a) * R]; M.seg([x + math.cos(a) * 0.04, y0, z + math.sin(a) * 0.04], q, 0.013, "hoja_tallo", "planta"); _hoja(vs, fs, q, (math.cos(a) * 0.86, 0.16, math.sin(a) * 0.86), h * r.uniform(0.20, 0.27), h * r.uniform(0.17, 0.23), 0.5, r.uniform(-0.25, 0.25))
    else:
        for k in range(16): a = k * 2.4; R = 0.02 + 0.10 * (k / 16); _hoja(vs, fs, [x + math.cos(a) * R, y0, z + math.sin(a) * R], (math.cos(a) * 0.16, 1.0, math.sin(a) * 0.16), h * r.uniform(0.5, 0.95), 0.07, 0.0, r.uniform(-0.6, 0.6))
    M.malla(vs, fs, {"ficus": "hoja_a", "palmera": "hoja_b", "monstera": "hoja_a"}.get(tipo, "hoja_c"), "planta", suave=True, g=g); return g
# ------------------------------------------------------------------------------------------------ obra y depósito
def andamio(M, x, z, y=0, rot=0, w=2.4, d=1.1, h=2.0):
    s = [SG([sx * w / 2, 0, sz * d / 2], [sx * w / 2, h + 0.9, sz * d / 2], 0.05, "baranda") for sx in (-1, 1) for sz in (-1, 1)] + [B(0, k * 0.27, h - 0.05, w, 0.05, 0.25, "madera_palet") for k in (-1, 0, 1)] + [SG([-w / 2, 0.3, sz * d / 2], [w / 2, h - 0.1, sz * d / 2], 0.035, "baranda") for sz in (-1, 1)] + [SG([sx * w / 2, q, -d / 2], [sx * w / 2, q, d / 2], 0.04, "baranda") for sx in (-1, 1) for q in (0.5, 1.2, 1.9, 2.5)] + [SG([-w / 2, q, sz * d / 2], [w / 2, q, sz * d / 2], 0.04, "baranda") for sz in (-1, 1) for q in (h, h + 0.8)]
    s += [INV(sx * w / 2, 0, 0, 0.1, h + 0.9, d) for sx in (-1, 1)] + [INV(0, 0, h - 0.08, w, 0.1, d)]
    return P(M, s, x, z, y, rot, True, "andamio")
def pila_placas(M, x, z, y=0, rot=0, n=9, m="durlock", w=2.4, d=1.2):
    s = [B(M.rnd.uniform(-0.03, 0.03), M.rnd.uniform(-0.03, 0.03), 0.1 + k * 0.06, w, 0.05, d, m) for k in range(n)] + [B(a, 0, 0, 0.1, 0.1, d, "madera_palet") for a in (-w * 0.35, 0, w * 0.35)] + [INV(0, 0, 0, w, 0.1 + n * 0.06, d)]
    return P(M, s, x, z, y, rot, True, "palet")
def bolsas_cemento(M, x, z, y=0, rot=0, f=4):
    s = [INV(0, 0, 0, 1.2, 0.14 + f * 0.13, 0.9)] + [B(0, k, 0, 1.2, 0.1, 0.12, "madera_palet") for k in (-0.4, 0, 0.4)] + [B(0, 0, 0.1, 1.2, 0.025, 1.0, "madera_palet")]
    for q in range(f):
        for a in (-0.4, 0, 0.4):
            for b in (-0.22, 0.22): s.append(E(a + M.rnd.uniform(-0.02, 0.02), b, 0.11 + q * 0.13, 0.44, 0.17, 0.52, "bolsa_cemento"))
    return P(M, s, x, z, y, rot, True, "palet")
def nylon(M, x, z, y, rot=0, w=3.0, h=2.9):
    """Cortina de nylon de obra: tapa la vista, no las balas."""
    s = [B(-w / 2 + (k + 0.5) * w / 12, 0.03 if k % 2 else -0.03, 0.02, w / 12 + 0.01, h - 0.02, 0.012, "nylon", rot=10 if k % 2 else -10) for k in range(12)] + [B(0, 0, h - 0.05, w, 0.05, 0.05, "madera_liston")]
    return M.mueble(s, x, z, y, rot, True, "biombo")
def reja(M, ori, lin, a, b, y, h=2.6, m="acero_estructura", malla="reja", hueco=None):
    """Cerramiento de malla metálica: se ve y se tira a través, no se pasa. hueco = (centro, ancho) para la puerta."""
    tr = [(a, b)] if not hueco else [(a, hueco[0] - hueco[1] / 2), (hueco[0] + hueco[1] / 2, b)]
    for (u0, u1) in tr:
        L = u1 - u0
        if L < 0.1: continue
        pt = (lambda u, yy: [u, yy, lin]) if ori == "h" else (lambda u, yy: [lin, yy, u]); n = max(1, round(L / 1.6))
        for k in range(n + 1): M.seg(pt(u0 + L * k / n, y), pt(u0 + L * k / n, y + h), 0.05, m, "reja", cuadrada=True)
        for yy in (0.05, h / 2, h - 0.03): M.seg(pt(u0, y + yy), pt(u1, y + yy), 0.035, m, "reja", cuadrada=True)
        for k in range(1, int(L / 0.12)): M.seg(pt(u0 + k * 0.12, y + 0.05), pt(u0 + k * 0.12, y + h - 0.03), 0.012, m, "reja", cuadrada=True)
        M.bloque((u0 + u1) / 2 if ori == "h" else lin, lin if ori == "h" else (u0 + u1) / 2, y, L if ori == "h" else 0.06, h, 0.06 if ori == "h" else L, jugador=True, tag="reja")
# ------------------------------------------------------------------------------------------------ autos y helipuerto
def auto(M, x, z, y=0, rot=0, m="auto_gris", tipo="sedan", luces=False):
    """Auto de 4,5 m (trompa hacia +x local). Cobertura agachado; se revisa el baúl."""
    W = 0.9; suv = tipo != "sedan"; al = 0.22 if suv else 0.0
    per = [(-2.2, 0.32), (-2.24, 0.62), (-2.16, 0.95 + al * 0.4), (-1.72, 1.02 + al * 0.4), (0.98, 0.98 + al * 0.3), (1.86, 0.84 + al * 0.3), (2.18, 0.66), (2.22, 0.34)]; cab = [(-1.9 if suv else -1.68, 1.0 + al * 0.4), (-1.55 if suv else -0.98, 1.44 + al), (0.22, 1.46 + al), (1.0, 0.98 + al * 0.3)]
    def lof(pf, w0, w1): n = len(pf); return {"s": "malla", "v": [[a, b, -(w1 if b > 1.2 else w0)] for a, b in pf] + [[a, b, (w1 if b > 1.2 else w0)] for a, b in pf], "f": [list(range(n))[::-1], list(range(n, 2 * n))] + [[k, (k + 1) % n, (k + 1) % n + n, k + n] for k in range(n)], "m": m, "solid": False, "tag": ""}
    s = [lof(per, W, W), lof(cab, W * 0.93, W * 0.76), INV(-0.2, 0, 0.0, 4.4, 0.98, 1.8), INV(-0.5, 0, 0.9, 2.0, 0.6 + al, 1.6)]
    vid = [(-1.72 if suv else -1.42, 1.06 + al * 0.4), (-1.45 if suv else -0.94, 1.38 + al), (0.18, 1.40 + al), (0.82, 1.04 + al * 0.3)]
    for sg in (-1, 1): s.append({"s": "malla", "v": [[a, b, sg * (W * 0.935 - (b - 1.0) * 0.36 + 0.006)] for a, b in vid], "f": [[0, 1, 2, 3] if sg < 0 else [3, 2, 1, 0]], "m": "vidrio_oscuro", "solid": False, "tag": ""}); s += [B(-0.38, sg * (W + 0.002), 0.35, 0.02, 0.62, 0.006, "metal_negro"), B(0.1, sg * (W + 0.012), 0.86, 0.16, 0.025, 0.02, "acero_brillo"), B(-1.0, sg * (W + 0.012), 0.86, 0.16, 0.025, 0.02, "acero_brillo"), B(0.72, sg * (W + 0.08), 1.0, 0.12, 0.12, 0.16, m)]
    a0, a1, b0, b1 = (0.26, 1.42 + al), (0.98, 1.0 + al * 0.3), (-1.6 if suv else -1.05, 1.42 + al), (-1.93 if suv else -1.68, 1.02 + al * 0.4)
    for (p, q, sg) in ((a0, a1, 1), (b0, b1, -1)): s.append({"s": "malla", "v": [[p[0] + sg * 0.012, p[1], -0.66], [p[0] + sg * 0.012, p[1], 0.66], [q[0] + sg * 0.012, q[1] + 0.01, 0.76], [q[0] + sg * 0.012, q[1] + 0.01, -0.76]], "f": [[0, 1, 2, 3] if sg > 0 else [3, 2, 1, 0]], "m": "vidrio_oscuro", "solid": False, "tag": ""})
    for u in (1.42, -1.42):
        for sg in (-1, 1):                                             # cubierta, llanta hundida con cinco huecos y tapa, y el borde del guardabarros
            s += [T_(u, sg * 0.84 - 0.1, 0.33, [[0.212, 0.014], [0.225, 0], [0.30, 0], [0.33, 0.03], [0.33, 0.17], [0.30, 0.2], [0.225, 0.2], [0.212, 0.186]], "goma", "z", 24),
                  T_(u, sg * 0.84 - 0.1, 0.33, [[0, 0.03], [0.214, 0.012], [0.214, 0.188], [0, 0.17]], "acero_brillo", "z", 20),
                  {"s": "malla", "v": [[u + math.cos(math.pi * k / 12) * r_, 0.33 + math.sin(math.pi * k / 12) * r_, sg * (W + 0.006)] for k in range(13) for r_ in (0.33, 0.385)], "f": [([2 * k, 2 * k + 1, 2 * k + 3, 2 * k + 2] if sg > 0 else [2 * k + 2, 2 * k + 3, 2 * k + 1, 2 * k]) for k in range(12)], "m": "metal_negro", "solid": False, "tag": ""},
                  T_(u, sg * 0.922 - 0.008, 0.33, [[0, 0], [0.036, 0], [0.036, 0.016], [0, 0.016]], "metal_negro", "z", 8)]
            s += [SG((u + math.cos(k * 1.2566) * 0.085, 0.33 + math.sin(k * 1.2566) * 0.085, sg * 0.918), (u + math.cos(k * 1.2566) * 0.175, 0.33 + math.sin(k * 1.2566) * 0.175, sg * 0.926), 0.045, "metal_negro", q=True) for k in range(5)]
    for sg in (-1, 1): s += [B(2.17, sg * 0.62, 0.62, 0.06, 0.12, 0.36, "farol_on" if luces else "equipo_blanco"), B(-2.21, sg * 0.66, 0.72, 0.05, 0.14, 0.3, "luz_trasera")]
    s += [B(2.172, 0, 0.555, 0.03, 0.115 + al * 0.3, 0.88, "metal_negro")] + [B(2.165, sg * 0.848, 0.555, 0.03, 0.115 + al * 0.3, 0.1, m) for sg in (-1, 1)]       # parrilla y puntas: la cara de la trompa tiene el centro detrás del paragolpes y el horneado la descarta
    s += [B(2.2, 0, 0.36, 0.06, 0.2, 1.7, "metal_negro"), B(-2.22, 0, 0.36, 0.06, 0.2, 1.7, "metal_negro"), B(2.215, 0, 0.45, 0.012, 0.1, 0.46, "papel")]
    g = M.mueble(s, x, z, y, rot, True, "auto"); r = math.radians(rot); M.botin("baul", x - math.cos(r) * 1.95, z - math.sin(r) * 1.95, y + 0.5, rot + 90, (1.3, 0.5, 0.5), arriba=True)
    if luces: M.luz("spot", x + math.cos(r) * 2.35, z + math.sin(r) * 2.35, y + 0.68, 70, [1.0, 0.95, 0.85], 14, a=[x + math.cos(r) * 10, y, z + math.sin(r) * 10], cono=60)
    return g

import inspect as _i
for _n, _f in list(globals().items()):
    if _i.isfunction(_f) and _f.__module__ == __name__ and list(_i.signature(_f).parameters)[:3] == ["M", "x", "z"]: globals()[_n] = V._anota(_f)
