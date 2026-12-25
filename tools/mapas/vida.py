"""COSAS que le dan vida a la torre Nightfall (0.99.9b): objetos chicos para arriba de los muebles, muebles nuevos y cosas de pared, techo y piso.
Ideas de las habitaciones del Edificio 01 y de la PRUEBA NIGHTFALL de Operación Nexus (del dueño); la geometría es nuestra y los dibujos salen de
Cinema3DSHR/prerender/mapas/dibujos.py. Convención de muebles.py: rot 0 = el frente mira al sur, pivote al centro, apoyado en el piso.
Los que empiezan con «s_» devuelven piezas sueltas para sumar a otro mueble (x, z, altura); los demás colocan el mueble."""
import math
from piezas import B, C, E, SG, T_, INV, DB

def mete(s, x=0.0, z=0.0, y=0.0, rot=0.0, **k):
    """Mueve y gira un grupo de piezas adentro de un mueble."""
    r = math.radians(rot); cs, sn = math.cos(r), math.sin(r); gi = lambda a, b: [x + a * cs - b * sn, z + a * sn + b * cs]; o = []
    for q in s:
        q = dict(q, **k)
        if q["s"] == "seg":
            for e in "ab": a = gi(q[e][0], q[e][2]); q[e] = [a[0], q[e][1] + y, a[1]]
        elif q["s"] == "malla": q["v"] = [[*gi(v[0], v[2])[:1], v[1] + y, gi(v[0], v[2])[1]] for v in q["v"]]
        else:
            q["c"] = gi(*q["c"]); q["y0"] = q["y0"] + y
            if q["s"] == "torno" and q.get("eje", "y") != "y": q["giro"] = q.get("giro", 0) + rot
            else: q["rot"] = q.get("rot", 0) + rot
        o.append(q)
    return o
def pon(M, s, x, z, y, rot=0, cub=True, tag="mueble", botin=None, dim=None, **k):
    g = M.mueble(s, x, z, y, rot, cub, tag)
    if botin: M.botin(botin, x, z, y, rot, dim, **k)
    return g
def cuelga(M, s, x, z, y, rot=0, tag="cuadro"): return M.mueble([dict(q, colgado=True) for q in s], x, z, y, rot, False, tag)
def hz(M, x, z, y, rot, lx, lz, e, c, tipo="foco", r_=5, **k): a = math.radians(rot); M.luz(tipo, x + lx * math.cos(a) - lz * math.sin(a), z + lx * math.sin(a) + lz * math.cos(a), y, e, list(c), r_, **k)
CAL = (1.0, 0.76, 0.48)

# ================================================================== CHICAS (piezas para sumar)
def s_taza(x, z, y, m="equipo_blanco"): return [C(x, z, y, 0.08, 0.09, m), C(x, z, y + 0.088, 0.066, 0.003, "cuero"), B(x + 0.05, z, y + 0.025, 0.02, 0.045, 0.012, m)]
def s_vaso(x, z, y, m="vidrio_mate", h=0.12): return [C(x, z, y, 0.07, h, m)]
def s_copa(x, z, y): return [T_(x, z, y, [[0.034, 0], [0.034, 0.004], [0.006, 0.01], [0.005, 0.08], [0.036, 0.11], [0.032, 0.17]], "vidrio_mate", lados=10)]
def s_botella(x, z, y, m="vidrio_verde", h=0.3): return [T_(x, z, y, [[0.038, 0], [0.038, h * 0.6], [0.013, h * 0.76], [0.014, h], [0, h]], m, lados=10), C(x, z, y + h * 0.18, 0.079, h * 0.28, "papel")]
def s_lapices(x, z, y): return [C(x, z, y, 0.075, 0.1, "metal_negro")] + [SG([x, y + 0.05, z], [x + a, y + 0.17, z + b], 0.008, m, q=True) for a, b, m in ((0.03, 0.01, "cont_azul"), (-0.02, 0.025, "cont_rojo"), (-0.01, -0.03, "cont_amarillo"))]
def s_papel(x, z, y, k=1, rot=0): return [DB("papel_%d" % k, x, z, y, cara="t", rot=rot)]
def s_revistas(x, z, y, r, n=3):
    o = [B(x + r.uniform(-0.015, 0.015), z + r.uniform(-0.015, 0.015), y + k * 0.012, 0.22, 0.011, 0.29, r.choice(["papel", "libro_a", "libro_b", "equipo_gris"]), rot=r.uniform(-12, 12)) for k in range(n)]
    return o + [DB("revista_%d" % r.randint(1, 8), x, z, y + n * 0.012, cara="t", rot=o[-1]["rot"])]
def s_libros(x, z, y, r, n=3, rot=None):
    o = []; t = y
    for k in range(n): h = r.uniform(0.025, 0.045); o.append(B(x + r.uniform(-0.012, 0.012), z + r.uniform(-0.012, 0.012), t, r.uniform(0.2, 0.26), h, r.uniform(0.15, 0.18), r.choice(["libro_a", "libro_b", "libro_c", "libro_d", "libro_e"]), rot=(r.uniform(-16, 16) if rot is None else rot))); t += h
    return o
def s_carpetas(x, z, y, r, n=3): return [B(x, z, y + k * 0.02, 0.24, 0.018, 0.32, r.choice(["cont_azul", "cont_rojo", "metal_negro", "carton", "cont_verde"]), rot=r.uniform(-9, 9)) for k in range(n)]
def s_foto(x, z, y, k=1, rot=0, w=0.18, h=0.14): return mete([B(0, 0, 0, w + 0.03, h + 0.03, 0.015, "metal_negro", r3=[12, 0]), DB("foto_%d" % k, 0, 0.012, 0.014, w, h, r3=[12, 0])], x, z, y, rot)
def s_velador(x, z, y, m="oro", p="velador", e=1.0): return [C(x, z, y, 0.13 * e, 0.02, m), T_(x, z, y + 0.02, [[0.02, 0], [0.045 * e, 0.07 * e], [0.02, 0.15 * e], [0.012, 0.2 * e]], m, lados=10), T_(x, z, y + 0.19 * e, [[0.13 * e, 0], [0.09 * e, 0.17 * e]], p, lados=16)]
def s_flexo(x, z, y, rot=0, on=True):
    """Lámpara de escritorio con brazo."""
    return mete([C(0, 0, 0, 0.15, 0.02, "metal_negro"), SG([0, 0.02, 0], [0.0, 0.3, -0.1], 0.016, "metal_negro"), SG([0, 0.3, -0.1], [0, 0.42, 0.14], 0.016, "metal_negro"), T_(0, 0.15, 0.34, [[0.075, 0], [0.05, 0.07], [0.02, 0.1], [0, 0.1]], "metal_negro", lados=12), T_(0, 0.15, 0.345, [[0, 0], [0.066, 0]], "velador" if on else "panel_apagado", lados=10)], x, z, y, rot)
def s_telefono(x, z, y, rot=0): return mete([B(0, 0, 0, 0.2, 0.05, 0.2, "metal_negro", r3=[8, 0]), B(-0.065, 0, 0.055, 0.05, 0.035, 0.2, "gris_oscuro"), B(0.03, -0.05, 0.055, 0.09, 0.006, 0.05, "pantalla_verde"), B(0.03, 0.03, 0.052, 0.09, 0.008, 0.09, "equipo_gris")], x, z, y, rot)
def s_monitor(x, z, y, k=0, rot=0, w=0.58):
    """k = número de pantalla (0: apagada)."""
    h = w * 0.58; s = [B(0, -0.02, 0, 0.2, 0.012, 0.16, "metal_negro"), B(0, -0.05, 0.012, 0.045, 0.14, 0.03, "metal_negro"), B(0, -0.03, 0.12, w, h, 0.028, "metal_negro")]
    return mete(s + [DB("pan_oficina_%d" % k, 0, -0.012, 0.132, w - 0.03, h - 0.03) if k else B(0, -0.014, 0.132, w - 0.03, h - 0.03, 0.004, "vidrio_oscuro")], x, z, y, rot)
def s_notebook(x, z, y, k=1, rot=0): return mete([B(0, 0.03, 0, 0.34, 0.018, 0.24, "equipo_gris"), DB("notebook_1", 0, 0.03, 0.019, cara="t"), B(0, -0.125, 0.012, 0.34, 0.22, 0.01, "equipo_gris", r3=[-16, 0]), DB("pan_oficina_%d" % k, 0, -0.117, 0.018, 0.32, 0.2, r3=[-16, 0])], x, z, y, rot)
def s_teclado(x, z, y, k=1): return [B(x, z, y, 0.44, 0.016, 0.14, "metal_negro" if k == 1 else "equipo_gris"), DB("teclado_%d" % k, x, z, y + 0.017, cara="t"), B(x + 0.31, z + 0.01, y, 0.06, 0.028, 0.1, "metal_negro" if k == 1 else "equipo_gris")]
def s_florero(x, z, y, r, m=None, n=7, a=1.0):
    fl = r.choice(["flor_a", "flor_b", "flor_c"]); o = [T_(x, z, y, [[0.04, 0], [0.065 * a, 0.08 * a], [0.055 * a, 0.17 * a], [0.03, 0.22 * a], [0.036, 0.24 * a]], m or r.choice(["equipo_blanco", "vidrio_azul", "cont_celeste", "cobre"]), lados=12)]
    for k in range(n): b = k * 2.4; q = 0.03 + 0.018 * (k % 4); h = (0.36 + 0.03 * ((k * 5) % 4)) * a; p = [x + math.cos(b) * q * 1.6, y + h, z + math.sin(b) * q * 1.6]; o += [SG([x, y + 0.2 * a, z], p, 0.007, "hoja_tallo", q=True), E(p[0], p[2], p[1] - 0.02, 0.055, 0.045, 0.055, fl)]
    return o
def s_vela(x, z, y, h=0.12, m="vela", d=0.06): return [C(x, z, y, d, h, m), E(x, z, y + h + 0.004, 0.018, 0.045, 0.018, "llama")]
def s_plato(x, z, y, comida=None): return [T_(x, z, y, [[0.07, 0], [0.125, 0.016], [0.12, 0.02], [0, 0.008]], "equipo_blanco", lados=16)] + ([E(x, z, y + 0.008, 0.13, 0.045, 0.11, comida)] if comida else []) + [B(x - 0.16, z, y, 0.014, 0.004, 0.19, "acero_brillo"), B(x + 0.16, z, y, 0.014, 0.004, 0.19, "acero_brillo")]
def s_frutera(x, z, y): return [T_(x, z, y, [[0.05, 0], [0.13, 0.07], [0.125, 0.075], [0, 0.02]], "madera_clara", lados=16)] + [E(x + a, z + b, y + 0.035 + c, 0.075, 0.07, 0.075, m) for a, b, c, m in ((0.045, 0, 0, "cont_rojo"), (-0.04, 0.035, 0, "naranja_cono"), (-0.03, -0.045, 0, "cont_amarillo"), (0.0, 0, 0.045, "cont_verde"))]
def s_radio(x, z, y, rot=0): return mete([B(0, 0, 0, 0.32, 0.18, 0.1, "metal_negro"), T_(-0.08, 0.052, 0.09, [[0, 0], [0.06, 0], [0.065, 0.008]], "equipo_gris", "z", 14), B(0.08, 0.052, 0.1, 0.11, 0.035, 0.005, "pantalla_ambar"), SG([0.13, 0.18, 0], [0.24, 0.5, 0], 0.006, "acero_brillo", q=True), B(0.08, 0.052, 0.05, 0.1, 0.02, 0.008, "acero_brillo")], x, z, y, rot)
def s_cafetera(x, z, y, rot=0): return mete([B(0, 0, 0, 0.2, 0.04, 0.26, "metal_negro"), B(0, -0.09, 0.04, 0.2, 0.3, 0.09, "metal_negro"), B(0, 0, 0.28, 0.2, 0.08, 0.25, "acero_cepillado"), T_(0, 0.03, 0.05, [[0.06, 0], [0.072, 0.06], [0.05, 0.13], [0.055, 0.14]], "vidrio_oscuro", lados=12), B(0.06, 0.127, 0.3, 0.02, 0.02, 0.004, "led_rojo")], x, z, y, rot)
def s_microondas(x, z, y, rot=0): return mete([B(0, 0, 0, 0.5, 0.29, 0.36, "metal_negro"), DB("microondas_1", 0, 0.183, 0.005)], x, z, y, rot)
def s_tostadora(x, z, y): return [B(x, z, y, 0.28, 0.18, 0.16, "acero_brillo"), B(x, z - 0.03, y + 0.181, 0.2, 0.002, 0.03, "metal_negro"), B(x, z + 0.03, y + 0.181, 0.2, 0.002, 0.03, "metal_negro"), B(x, z + 0.03, y + 0.15, 0.13, 0.08, 0.018, "carton")]
def s_pava(x, z, y): return [T_(x, z, y, [[0.08, 0], [0.09, 0.03], [0.065, 0.15], [0.03, 0.18], [0, 0.185]], "acero_brillo", lados=14), SG([x + 0.06, y + 0.1, z], [x + 0.13, y + 0.16, z], 0.025, "acero_brillo"), SG([x - 0.08, y + 0.06, z], [x - 0.1, y + 0.17, z], 0.02, "metal_negro")]
def s_frascos(x, z, y, n=3): return [q for k in range(n) for q in (C(x + k * 0.11, z, y, 0.095, 0.17 - 0.03 * k, ["libro_d", "equipo_blanco", "cobre"][k % 3]), C(x + k * 0.11, z, y + 0.17 - 0.03 * k, 0.085, 0.022, "madera_clara"))]
def s_cuchillos(x, z, y): return [B(x, z, y, 0.1, 0.2, 0.14, "madera_oscura", r3=[14, 0])] + [B(x - 0.03 + k * 0.03, z - 0.03 - 0.012 * (k % 2), y + 0.19, 0.016, 0.08, 0.022, "metal_negro", r3=[14, 0]) for k in range(3)]
def s_escurridor(x, z, y): return [B(x, z, y, 0.4, 0.02, 0.28, "acero_brillo")] + [T_(x - 0.12 + k * 0.06, z, y + 0.13, [[0, 0], [0.11, 0.008], [0.11, 0.014], [0, 0.01]], "equipo_blanco", "x", 14) for k in range(4)] + [C(x + 0.14, z + 0.05, y + 0.02, 0.07, 0.1, "cont_celeste")]
def s_toalla(x, z, y, n=3, m="sabana"): return [B(x, z, y + k * 0.05, 0.34, 0.048, 0.24, m, rot=2 * (k % 2)) for k in range(n)]
def s_arma(x, z, y, rot=0): return mete([B(0, 0, 0, 0.2, 0.028, 0.03, "metal_negro"), B(-0.07, 0.05, 0, 0.045, 0.026, 0.11, "gris_oscuro", rot=12)], x, z, y, rot)
def s_fajo(x, z, y, n=4, r=None): return [B(x + (k % 3) * 0.17, z + ((k // 3) % 2) * 0.09, y + (k // 6) * 0.03, 0.155, 0.028, 0.075, "billete", rot=(r.uniform(-14, 14) if r else 0)) for k in range(n)]
def s_caja(x, z, y, w, h, d, r=None, rot=0, et=None):
    """Caja de cartón con cinta y etiqueta."""
    return mete([B(0, 0, 0, w, h, d, "carton"), B(0, 0, h, w * 0.14, 0.003, d, "cinta"), B(0, d / 2 + 0.001, h * 0.55, w * 0.14, h * 0.45, 0.003, "cinta"), DB("etiqueta_%d" % (et or (r.randint(1, 4) if r else 2)), w * 0.24, d / 2 + 0.004, h * 0.18, min(0.24, w * 0.42), min(0.16, w * 0.28))], x, z, y, rot)
def frente(pref, nv, w, h, z, y, r, x0=0.0, hd=None):
    """Tira de dibujos (libros, carpetas, latas…) de ancho w: baldosas del ancho real del dibujo y la última recortada."""
    from kit import DIBUJOS
    o, u = [], -w / 2
    while u < w / 2 - 0.03:
        n = "%s_%d" % (pref, r.randint(1, nv)); a = DIBUJOS[n][0]; q = min(a, w / 2 - u); c = r.uniform(0, 1 - q / a) if q < a else 0.0; o.append(DB(n, x0 + u + q / 2, z, y, q, h, uv=[round(c, 3), 0, round(c + q / a, 3), 1])); u += q
    return o
def s_arriba(r, w, d, y, tema="casa", n=3):
    """Lo que hay arriba de un mueble de ancho w (apoyado contra una pared)."""
    P = {"casa": [lambda x: s_velador(x, -0.03, y), lambda x: s_foto(x, 0.02, y, r.randint(1, 4), r.uniform(-20, 20)), lambda x: s_florero(x, 0, y, r), lambda x: s_libros(x, 0, y, r, 3), lambda x: s_vela(x, 0, y, 0.1) + s_vela(x + 0.09, 0.05, y, 0.06), lambda x: [B(x, 0, y, 0.2, 0.09, 0.14, "madera_oscura"), B(x, 0.071, y + 0.04, 0.03, 0.03, 0.006, "oro")], lambda x: [T_(x, 0, y, [[0.05, 0], [0.11, 0.1], [0.1, 0.2], [0.05, 0.26]], "cont_celeste", lados=14)], lambda x: s_radio(x, 0, y)],
         "oficina": [lambda x: s_carpetas(x, 0, y, r, 4), lambda x: s_caja(x, 0, y, 0.34, 0.26, 0.3, r), lambda x: s_lapices(x, 0, y) + s_papel(x + 0.16, 0.02, y, r.randint(1, 5), 10), lambda x: s_foto(x, 0, y, r.randint(1, 4)), lambda x: s_cafetera(x, 0, y), lambda x: s_libros(x, 0, y, r, 4), lambda x: s_telefono(x, 0, y)],
         "lujo": [lambda x: s_velador(x, -0.03, y, "oro"), lambda x: s_florero(x, 0, y, r, "equipo_blanco", 11, 1.15), lambda x: [B(x, 0, y, 0.12, 0.05, 0.12, "marmol_negro"), E(x, 0, y + 0.05, 0.13, 0.2, 0.13, "oro")], lambda x: s_libros(x, 0, y, r, 2), lambda x: s_botella(x, -0.05, y, "vidrio_ambar", 0.26) + s_copa(x + 0.12, 0.03, y), lambda x: s_foto(x, 0, y, r.randint(1, 4), 0, 0.24, 0.18)]}[tema]
    L = r.sample(P, min(n, len(P))); m = len(L); return [q for k, f in enumerate(L) for q in f((k - (m - 1) / 2) * w / m + r.uniform(-0.04, 0.04))]

# ================================================================== MUEBLES NUEVOS (piso)
def impresora(M, x, z, y=0, rot=0):
    s = [B(0, 0, 0.03, 0.62, 0.62, 0.6, "equipo_gris"), B(0, 0, 0.65, 0.62, 0.34, 0.58, "equipo_blanco"), B(0, -0.02, 0.99, 0.6, 0.07, 0.54, "equipo_gris"), INV(0, 0, 0, 0.64, 1.06, 0.62), B(0.2, 0.3, 0.9, 0.18, 0.012, 0.1, "metal_negro"), B(0.2, 0.3, 0.913, 0.1, 0.003, 0.06, "pantalla_on"), B(-0.08, 0.32, 0.72, 0.36, 0.02, 0.16, "metal_negro"), DB("papel_3", -0.08, 0.32, 0.742, cara="t", rot=90)]
    return pon(M, s + [q for f in range(2) for q in (B(0, 0.302, 0.08 + f * 0.27, 0.58, 0.25, 0.012, "equipo_blanco"), B(0, 0.312, 0.26 + f * 0.27, 0.2, 0.02, 0.012, "metal_negro"))], x, z, y, rot)
def dispensador(M, x, z, y=0, rot=0):
    s = [B(0, 0, 0, 0.32, 0.95, 0.32, "equipo_blanco"), T_(0, 0, 0.95, [[0.05, 0], [0.13, 0.06], [0.135, 0.34], [0.1, 0.4], [0, 0.4]], "agua_azul", lados=16), B(0, 0.162, 0.6, 0.2, 0.2, 0.01, "metal_negro"), B(-0.04, 0.175, 0.72, 0.025, 0.04, 0.03, "cont_azul"), B(0.04, 0.175, 0.72, 0.025, 0.04, 0.03, "cont_rojo"), C(0.2, 0.05, 0.6, 0.07, 0.3, "equipo_blanco"), INV(0, 0, 0, 0.34, 1.3, 0.34)]
    return pon(M, s, x, z, y, rot)
def perchero(M, x, z, y=0, rot=0, ropa=True):
    s = [C(0, 0, 0, 0.36, 0.025, "madera_oscura"), C(0, 0, 0.02, 0.035, 1.72, "madera_oscura"), INV(0, 0, 0, 0.3, 1.7, 0.3)] + [SG([0, 1.62, 0], [math.cos(k * 1.57) * 0.17, 1.74, math.sin(k * 1.57) * 0.17], 0.02, "madera_oscura") for k in range(4)]
    if ropa: s += [T_(0.13, 0.03, 0.78, [[0.13, 0], [0.12, 0.5], [0.07, 0.86], [0.02, 0.92]], "ropa_a", lados=10), T_(-0.12, -0.05, 0.9, [[0.11, 0], [0.1, 0.4], [0.06, 0.72], [0.02, 0.8]], "ropa_c", lados=10), T_(-0.02, 0.17, 1.7, [[0.13, 0], [0.13, 0.012], [0.075, 0.016], [0.07, 0.1], [0, 0.11]], "tela_oscura", lados=14)]
    return pon(M, s, x, z, y, rot)
def radiador(M, x, z, y=0, rot=0, w=1.2):
    n = int(w / 0.09); return pon(M, [B(-w / 2 + (k + 0.5) * w / n, 0, 0.1, w / n * 0.72, 0.52, 0.1, "equipo_blanco") for k in range(n)] + [B(0, 0, 0.12, w, 0.035, 0.05, "equipo_blanco"), B(0, 0, 0.56, w, 0.035, 0.05, "equipo_blanco"), SG([w / 2, 0.14, 0], [w / 2 + 0.05, 0, 0], 0.025, "cobre"), INV(0, 0, 0, w, 0.63, 0.12)], x, z, y, rot)
def jardinera(M, x, z, y=0, rot=0, w=1.8, d=0.42, h=0.62, m="gris_oscuro", tipo="monstera", alto=0.75):
    """Cantero largo con plantas: separa ambientes y sirve de cobertura agachado."""
    import muebles as F
    pon(M, [B(0, 0, 0, w, h, d, m), B(0, 0, h - 0.03, w - 0.06, 0.035, d - 0.06, "tierra"), INV(0, 0, 0, w, h + 0.12, d)], x, z, y, rot); a = math.radians(rot); n = max(2, int(round(w / 0.55)))
    for k in range(n): u = -w / 2 + (k + 0.5) * w / n; F.planta(M, x + u * math.cos(a), z + u * math.sin(a), y + h - 0.02, alto * M.rnd.uniform(0.85, 1.1), tipo if k % 2 == 0 else "sansevieria", tierra=False)
def globo(M, x, z, y=0, rot=0):
    return pon(M, [SG([math.cos(k * 2.09) * 0.2, 0, math.sin(k * 2.09) * 0.2], [math.cos(k * 2.09) * 0.1, 0.56, math.sin(k * 2.09) * 0.1], 0.03, "madera_oscura") for k in range(3)] + [T_(0, 0, 0.56, [[0.24, 0], [0.25, 0.03], [0.22, 0.03], [0.22, 0]], "madera_oscura", lados=18), E(0, 0, 0.6, 0.4, 0.4, 0.4, "cont_celeste"), E(0.05, 0.03, 0.66, 0.35, 0.24, 0.35, "libro_d"), E(-0.07, -0.02, 0.72, 0.3, 0.2, 0.32, "libro_c"), INV(0, 0, 0, 0.42, 1.0, 0.42)], x, z, y, rot)
def espejo_pie(M, x, z, y=0, rot=0): return pon(M, [B(0, 0, 0.04, 0.62, 1.74, 0.04, "madera_noble", r3=[-6, 0]), B(0, 0.024, 0.09, 0.54, 1.64, 0.006, "espejo", r3=[-6, 0]), B(-0.24, -0.12, 0, 0.04, 1.2, 0.04, "madera_noble", r3=[8, 0]), B(0.24, -0.12, 0, 0.04, 1.2, 0.04, "madera_noble", r3=[8, 0]), INV(0, 0, 0, 0.62, 1.75, 0.24)], x, z, y, rot)
def butaca(M, x, z, y=0, rot=0, m="tela_mostaza"):
    """Sillón de madera y tela para leer."""
    s = [B(0, 0.03, 0.3, 0.56, 0.13, 0.58, m, r3=[-4, 0]), B(0, -0.28, 0.4, 0.56, 0.58, 0.12, m, r3=[-14, 0]), INV(0, 0, 0, 0.72, 0.8, 0.74)] + [q for k in (-1, 1) for q in (B(k * 0.32, 0.26, 0, 0.05, 0.54, 0.05, "madera_clara"), B(k * 0.32, -0.3, 0, 0.05, 0.62, 0.05, "madera_clara"), B(k * 0.32, 0, 0.53, 0.07, 0.035, 0.66, "madera_clara"), B(k * 0.32, 0, 0.24, 0.04, 0.05, 0.56, "madera_clara"))]
    return pon(M, s, x, z, y, rot, tag="sillon")
def puff(M, x, z, y=0, rot=0, m="tela_terracota"): return pon(M, [T_(0, 0, 0, [[0.24, 0], [0.28, 0.08], [0.28, 0.32], [0.24, 0.4], [0, 0.42]], m, lados=18), INV(0, 0, 0, 0.5, 0.42, 0.5)], x, z, y, rot, tag="sillon")
def banqueta(M, x, z, y=0, rot=0, w=1.4, m="cuero"): return pon(M, [B(0, 0, 0.32, w, 0.12, 0.45, m), B(0, 0, 0.28, w - 0.04, 0.04, 0.42, "madera_oscura"), INV(0, 0, 0, w, 0.45, 0.45)] + [B(a * (w / 2 - 0.1), b * 0.16, 0, 0.04, 0.28, 0.04, "madera_oscura") for a in (-1, 1) for b in (-1, 1)], x, z, y, rot, tag="sillon")
def lampara_arco(M, x, z, y=0, rot=0, e=26):
    P = [[-0.75 * math.cos(t * 0.262) + 0.0, 0.9 + 1.0 * math.sin(t * 0.262), 0] for t in range(0, 11)]; s = [B(-0.75, 0, 0, 0.34, 0.06, 0.34, "marmol"), SG([-0.75, 0.05, 0], P[0], 0.025, "acero_brillo")] + [SG(P[k], P[k + 1], 0.025, "acero_brillo") for k in range(10)] + [T_(P[10][0], 0, P[10][1] - 0.2, [[0.2, 0], [0.16, 0.12], [0.04, 0.2]], "metal_negro", lados=18), T_(P[10][0], 0, P[10][1] - 0.19, [[0, 0], [0.18, 0]], "velador", lados=14), INV(-0.75, 0, 0, 0.34, 1.6, 0.34)]
    pon(M, s, x, z, y, rot); hz(M, x, z, y + P[10][1] - 0.25, rot, P[10][0], 0, e, CAL, r_=6)
def tabla_planchar(M, x, z, y=0, rot=0): return pon(M, [B(0, 0, 0.86, 1.2, 0.04, 0.34, "sabana"), SG([-0.4, 0, 0.12], [0.35, 0.86, 0.1], 0.025, "acero_brillo"), SG([0.4, 0, -0.12], [-0.35, 0.86, -0.1], 0.025, "acero_brillo"), B(0.3, 0, 0.9, 0.24, 0.05, 0.12, "cont_azul"), B(0.3, 0, 0.95, 0.16, 0.06, 0.04, "metal_negro"), B(-0.2, 0.02, 0.9, 0.4, 0.02, 0.4, "ropa_a"), INV(0, 0, 0, 1.2, 0.92, 0.36)], x, z, y, rot)
def tender(M, x, z, y=0, rot=0):
    s = [SG([a * 0.5, 0, -b * 0.28], [a * 0.5, 1.0, b * 0.28], 0.022, "acero_brillo") for a in (-1, 1) for b in (-1, 1)] + [SG([-0.5, 1.0, b * 0.09], [0.5, 1.0, b * 0.09], 0.012, "acero_brillo") for b in range(-3, 4)] + [INV(0, 0, 0, 1.04, 1.02, 0.58)]
    return pon(M, s + [B(-0.28, -0.18, 0.5, 0.36, 0.5, 0.02, "sabana"), B(0.2, -0.18, 0.62, 0.42, 0.38, 0.02, "ropa_b"), B(-0.1, 0.09, 0.55, 0.4, 0.45, 0.02, "ropa_a"), B(0.32, 0.09, 0.7, 0.2, 0.3, 0.02, "ropa_c")], x, z, y, rot)
def bici(M, x, z, y=0, rot=0, m="cont_rojo"):
    s = [T_(u, -0.012, 0.33, [[0.31, 0], [0.33, 0], [0.33, 0.025], [0.31, 0.025], [0.31, 0]], "goma", "z", 22) for u in (-0.5, 0.52)] + [SG([u, 0.33, 0], [u + math.cos(k * 0.785) * 0.31, 0.33 + math.sin(k * 0.785) * 0.31, 0], 0.005, "acero_brillo", q=True) for u in (-0.5, 0.52) for k in range(8)]
    t = {"e": (-0.5, 0.33), "p": (-0.08, 0.3), "s": (-0.2, 0.82), "d": (0.36, 0.86), "f": (0.52, 0.33)}; g = lambda a, b, d=0.032, q=m: SG([*t[a], 0], [*t[b], 0], d, q)
    s += [g("p", "s"), g("p", "d"), g("s", "d"), g("e", "s", 0.02), g("e", "p", 0.02), g("d", "f"), SG([-0.2, 0.82, 0], [-0.23, 0.93, 0], 0.025, "acero_brillo"), B(-0.24, 0, 0.93, 0.26, 0.05, 0.13, "metal_negro"), SG([0.36, 0.86, 0], [0.33, 1.0, 0], 0.025, "acero_brillo"), SG([0.36, 1.0, -0.28], [0.36, 1.0, 0.28], 0.025, "metal_negro"), T_(-0.08, 0.02, 0.3, [[0, 0], [0.09, 0], [0.09, 0.01], [0, 0.01]], "acero_brillo", "z", 14), INV(0, 0, 0, 1.68, 1.0, 0.3)]
    return pon(M, s, x, z, y, rot)
def guitarra(M, x, z, y=0, rot=0, m="cuero"): return pon(M, mete([E(0, 0, 0.1, 0.38, 0.4, 0.1, m), E(0, 0, 0.4, 0.29, 0.3, 0.1, m), T_(0, 0.045, 0.4, [[0, 0], [0.05, 0], [0.05, 0.004]], "metal_negro", "z", 14), B(0, 0.04, 0.58, 0.055, 0.46, 0.03, "madera_oscura"), B(0, 0.04, 1.04, 0.075, 0.15, 0.025, "madera_oscura")], 0, 0, 0, 0) + [SG([-0.18, 0, 0.14], [0, 0.3, -0.06], 0.02, "metal_negro"), SG([0.18, 0, 0.14], [0, 0.3, -0.06], 0.02, "metal_negro"), SG([0, 0, -0.2], [0, 0.4, -0.06], 0.02, "metal_negro"), INV(0, 0, 0, 0.36, 1.0, 0.3)], x, z, y, rot)
def piano(M, x, z, y=0, rot=0):
    """Piano de cola abierto, con partitura y velas."""
    pf = [(-0.74, 0.45), (0.74, 0.45), (0.74, -0.2), (0.62, -0.8), (0.3, -1.25), (-0.1, -1.4), (-0.5, -1.3), (-0.74, -1.0)]; n = len(pf)
    def lon(y0, h, m, k=1.0): return {"s": "malla", "v": [[a * k, y0, b * k] for a, b in pf] + [[a * k, y0 + h, b * k] for a, b in pf], "f": [list(range(n)), list(range(n, 2 * n))[::-1]] + [[(q + 1) % n, q, q + n, (q + 1) % n + n] for q in range(n)], "m": m, "solid": False, "tag": ""}
    s = [lon(0.62, 0.3, "auto_negro"), lon(0.921, 0.006, "oro", 0.93), {"s": "malla", "v": [[-0.74, 0.94, 0.05], [-0.74, 0.94, -1.0], [0.5, 1.75, -0.8], [0.6, 1.8, 0.05], [-0.74, 0.96, 0.05], [-0.74, 0.96, -1.0], [0.5, 1.77, -0.8], [0.6, 1.82, 0.05]], "f": [[0, 1, 2, 3], [7, 6, 5, 4], [0, 3, 7, 4], [1, 5, 6, 2], [3, 2, 6, 7], [0, 4, 5, 1]], "m": "auto_negro", "solid": False, "tag": ""}, SG([0.6, 0.92, -0.3], [0.5, 1.7, -0.4], 0.02, "metal_negro")]
    s += [B(0, 0.54, 0.62, 1.48, 0.06, 0.22, "auto_negro"), B(0, 0.55, 0.68, 1.24, 0.02, 0.14, "teclas")] + [B(-0.58 + k * 0.0335, 0.52, 0.7, 0.014, 0.012, 0.08, "metal_negro") for k in range(36) if k % 7 not in (2, 6)] + [B(0, 0.36, 0.95, 0.6, 0.26, 0.015, "auto_negro", r3=[-14, 0]), DB("papel_1", -0.12, 0.385, 0.96, r3=[-14, 0]), DB("papel_5", 0.1, 0.385, 0.96, r3=[-14, 0])] + s_vela(-0.6, 0.35, 0.93, 0.16, d=0.035) + s_vela(0.6, 0.35, 0.93, 0.12, d=0.035)
    s += [C(a, b, 0, 0.09, 0.62, "auto_negro") for a, b in ((-0.6, 0.35), (0.6, 0.35), (-0.1, -1.1))] + [INV(0, -0.2, 0, 1.5, 0.95, 1.4), INV(0, -1.1, 0, 1.0, 0.95, 0.5), B(0, 1.05, 0.42, 0.8, 0.08, 0.36, "cuero"), B(0, 1.05, 0, 0.7, 0.42, 0.26, "auto_negro")]
    pon(M, s, x, z, y, rot); hz(M, x, z, y + 1.25, rot, 0, 0.45, 8, (1.0, 0.62, 0.28), sigue=1, r_=4)
def telescopio(M, x, z, y=0, rot=0): return pon(M, [SG([math.cos(k * 2.09 + 0.5) * 0.36, 0, math.sin(k * 2.09 + 0.5) * 0.36], [0, 1.05, 0], 0.028, "madera_clara") for k in range(3)] + [SG([0, 0.98, -0.32], [0, 1.4, 0.42], 0.13, "equipo_blanco", tapas=True), SG([0, 1.38, 0.38], [0, 1.45, 0.5], 0.155, "metal_negro", tapas=True), SG([0, 0.94, -0.4], [0, 1.0, -0.3], 0.06, "metal_negro", tapas=True), INV(0, 0, 0, 0.5, 1.4, 0.5)], x, z, y, rot)
def caballete(M, x, z, y=0, rot=0, k=6): return pon(M, [SG([-0.3, 0, 0.12], [-0.04, 1.75, -0.12], 0.035, "madera_clara", q=True), SG([0.3, 0, 0.12], [0.04, 1.75, -0.12], 0.035, "madera_clara", q=True), SG([0, 0, -0.45], [0, 1.6, -0.12], 0.035, "madera_clara", q=True), B(0, 0.06, 0.72, 0.6, 0.03, 0.08, "madera_clara"), B(0, 0.03, 0.75, 0.86, 0.6, 0.03, "tela_crema", r3=[-8, 0]), DB("pintura_%d" % k, 0, 0.05, 0.77, 0.82, 0.56, r3=[-8, 0]), INV(0, -0.12, 0, 0.7, 1.7, 0.6)], x, z, y, rot)
def carro_limpieza(M, x, z, y=0, rot=0):
    s = [B(0, 0, 0.12, 0.95, 0.05, 0.5, "equipo_gris"), B(0, 0, 0.6, 0.62, 0.04, 0.48, "equipo_gris"), B(0, 0, 0.98, 0.62, 0.04, 0.48, "equipo_gris"), T_(0.55, 0, 0.3, [[0.16, 0], [0.2, 0.62], [0.21, 0.64], [0.1, 0.6]], "cont_amarillo", lados=14), C(-0.62, 0.05, 0.02, 0.32, 0.34, "cont_celeste"), SG([-0.62, 0.3, 0.05], [-0.55, 1.45, -0.05], 0.025, "madera_clara"), INV(0, 0, 0, 1.5, 1.1, 0.55)]
    s += [B(a * 0.3, b * 0.22, 0.14, 0.03, 0.86, 0.03, "acero_brillo") for a in (-1, 1) for b in (-1, 1)] + s_toalla(-0.12, 0, 0.64, 5) + s_toalla(0.0, 0, 0.17, 6) + s_toalla(-0.12, 0.05, 1.02, 3) + [q for k in range(3) for q in (C(0.14 + k * 0.08, 0.08, 1.02, 0.07, 0.2, ["cont_azul", "cont_verde", "cont_rojo"][k]), C(0.14 + k * 0.08, 0.08, 1.22, 0.03, 0.05, "equipo_blanco"))] + [E(a, b, 0, 0.1, 0.1, 0.1, "goma") for a in (-0.42, 0.42) for b in (-0.2, 0.2)]
    return pon(M, s, x, z, y, rot, botin="alacena", dim=(1.0, 1.1, 0.55))
def carro_valijas(M, x, z, y=0, rot=0):
    """Carro de equipaje de bronce con valijas."""
    P = [[-0.5, 0.2, 0], [-0.5, 1.5, 0], [-0.3, 1.78, 0], [0.3, 1.78, 0], [0.5, 1.5, 0], [0.5, 0.2, 0]]; s = [B(0, 0, 0.14, 1.1, 0.05, 0.6, "tela_roja"), B(0, 0, 0.12, 1.14, 0.04, 0.64, "oro"), INV(0, 0, 0, 1.14, 1.2, 0.64)] + [SG([a[0], a[1], b * 0.27], [c[0], c[1], b * 0.27], 0.035, "oro") for b in (-1, 1) for a, c in zip(P, P[1:])] + [SG([-0.4, 1.7, 0], [0.4, 1.7, 0], 0.025, "oro")] + [E(a, b, 0, 0.12, 0.12, 0.12, "goma") for a in (-0.46, 0.46) for b in (-0.24, 0.24)]
    s += [B(-0.2, 0, 0.19, 0.56, 0.38, 0.24, "cuero"), B(-0.2, 0, 0.36, 0.57, 0.02, 0.25, "metal_negro"), B(-0.18, 0.02, 0.57, 0.5, 0.22, 0.34, "cont_azul"), B(0.3, 0, 0.19, 0.3, 0.6, 0.42, "metal_negro")] + [B(0.3, 0.212, 0.24 + k * 0.1, 0.28, 0.03, 0.004, "gris_oscuro") for k in range(5)] + [T_(0.1, 0, 0.8, [[0.2, 0], [0.18, 0.5], [0.08, 0.86], [0.02, 0.9]], "ropa_a", lados=10)]
    return pon(M, s, x, z, y, rot, botin="valija", dim=(1.1, 0.8, 0.6))
def carro_servicio(M, x, z, y=0, rot=0):
    """Servicio a la habitación: mantel, campana, vino y una flor."""
    s = [B(0, 0, 0.2, 0.86, 0.56, 0.5, "sabana"), B(0, 0, 0.76, 0.9, 0.03, 0.54, "sabana"), T_(-0.2, 0, 0.79, [[0.15, 0], [0.145, 0.05], [0.09, 0.12], [0.015, 0.14], [0.015, 0.17], [0, 0.17]], "acero_brillo", lados=18), T_(0.26, -0.08, 0.79, [[0.07, 0], [0.09, 0.16], [0.08, 0.16]], "acero_brillo", lados=14), INV(0, 0, 0, 0.9, 0.85, 0.54)] + s_botella(0.26, -0.08, 0.82, "vidrio_verde", 0.32) + s_copa(0.1, 0.12, 0.79) + s_copa(0.18, 0.18, 0.79) + s_florero(0.05, -0.14, 0.79, M.rnd, "equipo_blanco", 3, 0.7) + [E(a, b, 0, 0.09, 0.09, 0.09, "goma") for a in (-0.36, 0.36) for b in (-0.2, 0.2)]
    return pon(M, s, x, z, y, rot)
def valija_parada(M, x, z, y=0, rot=0, m="cont_azul", h=0.62): return pon(M, [B(0, 0, 0.05, 0.42, h, 0.26, m), B(0, 0.132, h * 0.55, 0.3, 0.012, 0.01, "metal_negro"), SG([-0.1, h + 0.04, -0.08], [-0.1, h + 0.42, -0.08], 0.014, "acero_brillo"), SG([0.1, h + 0.04, -0.08], [0.1, h + 0.42, -0.08], 0.014, "acero_brillo"), B(0, -0.08, h + 0.41, 0.24, 0.03, 0.035, "metal_negro"), INV(0, 0, 0, 0.42, h + 0.05, 0.26)] + [B(-0.15 + k * 0.1, 0.133, 0.08, 0.02, h - 0.08, 0.008, m) for k in range(4)] + [E(a, b, 0, 0.055, 0.06, 0.055, "goma") for a in (-0.16, 0.16) for b in (-0.09, 0.09)], x, z, y, rot)
def valija_abierta(M, x, z, y=0, rot=0, m="cuero", que="ropa"):
    """Valija abierta con lo que se llevaban (ropa, fajos o un fusil desarmado)."""
    r = M.rnd; s = [B(0, 0.12, 0, 0.74, 0.12, 0.46, m), B(0, 0.12, 0.1, 0.68, 0.022, 0.4, "tela_oscura"), B(0, -0.14, 0.09, 0.74, 0.44, 0.09, m, r3=[-20, 0]), B(0, -0.09, 0.13, 0.66, 0.36, 0.02, "tela_oscura", r3=[-20, 0])]
    if que == "ropa": s += [B(-0.2, 0.12, 0.12, 0.24, 0.07, 0.34, "ropa_a", rot=4), B(0.06, 0.1, 0.12, 0.24, 0.09, 0.32, "ropa_c", rot=-5), B(0.25, 0.13, 0.12, 0.14, 0.05, 0.3, "ropa_b"), B(0.02, 0.36, 0.0, 0.3, 0.03, 0.2, "ropa_b", rot=24)]
    elif que == "plata": s += s_fajo(-0.24, 0.03, 0.12, 6) + s_fajo(-0.24, 0.03, 0.15, 5, r) + s_fajo(0.05, 0.42, 0.003, 3, r)
    else: s += [B(-0.05, 0.1, 0.12, 0.5, 0.04, 0.05, "metal_negro"), B(-0.2, 0.2, 0.12, 0.14, 0.035, 0.09, "gris_oscuro"), B(0.16, 0.2, 0.12, 0.05, 0.03, 0.12, "metal_negro"), C(0.26, 0.05, 0.12, 0.05, 0.03, "metal_negro")]
    return pon(M, s, x, z, y, rot, botin="valija", dim=(0.74, 0.3, 0.6))
def escalera_tijera(M, x, z, y=0, rot=0, h=1.9):
    s = [SG([a * 0.26, 0, 0.42], [a * 0.18, h, 0.02], 0.045, "cont_naranja", q=True) for a in (-1, 1)] + [SG([a * 0.26, 0, -0.42], [a * 0.18, h, -0.02], 0.04, "acero_brillo", q=True) for a in (-1, 1)] + [B(0, 0.42 - 0.4 * k / 7, h * k / 7 - 0.02, 0.46, 0.03, 0.09, "acero_brillo") for k in range(1, 7)] + [B(0, 0, h, 0.4, 0.04, 0.16, "cont_naranja"), INV(0, 0, 0, 0.55, h, 0.9)]
    return pon(M, s, x, z, y, rot)
def carretilla(M, x, z, y=0, rot=0): return pon(M, [{"s": "malla", "v": [[-0.3, 0.3, -0.2], [0.35, 0.3, -0.2], [0.35, 0.3, 0.2], [-0.3, 0.3, 0.2], [-0.42, 0.62, -0.32], [0.55, 0.62, -0.32], [0.55, 0.62, 0.32], [-0.42, 0.62, 0.32]], "f": [[0, 1, 2, 3], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0], [4, 7, 6, 5]], "m": "cont_verde", "solid": False, "tag": ""}, B(0.05, 0, 0.6, 0.8, 0.05, 0.52, "arena"), T_(0.6, -0.04, 0.2, [[0.05, 0], [0.2, 0], [0.2, 0.08], [0.05, 0.08]], "goma", "z", 18)] + [SG([0.6, 0.2, a * 0.06], [-1.0, 0.62, a * 0.3], 0.035, "acero_estructura") for a in (-1, 1)] + [SG([-0.35, 0.4, a * 0.22], [-0.4, 0, a * 0.24], 0.03, "acero_estructura") for a in (-1, 1)] + [INV(0, 0, 0, 1.5, 0.66, 0.66)], x, z, y, rot)
def hormigonera(M, x, z, y=0, rot=0): return pon(M, [T_(0, 0, 0.55, [[0, -0.05], [0.28, 0], [0.42, 0.28], [0.42, 0.45], [0.24, 0.85], [0.26, 0.88], [0.2, 0.84], [0, 0.5]], "cont_naranja", lados=22), T_(0, 0, 0.9, [[0.42, 0], [0.45, 0.02], [0.45, 0.06], [0.42, 0.08]], "metal_negro", lados=22), SG([-0.5, 0.2, -0.3], [-0.5, 0.95, 0], 0.06, "acero_estructura"), SG([0.5, 0.2, -0.3], [0.5, 0.95, 0], 0.06, "acero_estructura"), SG([-0.5, 0.2, 0.35], [-0.5, 0.95, 0], 0.06, "acero_estructura"), SG([0.5, 0.2, 0.35], [0.5, 0.95, 0], 0.06, "acero_estructura"), B(0.62, 0, 0.6, 0.22, 0.4, 0.4, "cont_naranja"), INV(0, 0, 0, 1.25, 1.45, 0.9)] + [T_(a - 0.05, -0.32, 0.2, [[0, 0], [0.2, 0], [0.2, 0.1], [0, 0.1]], "goma", "x", 16) for a in (-0.55, 0.55)], x, z, y, rot)
def baldes(M, x, z, y=0, rot=0, n=4):
    p = [(0, 0, 0, "equipo_blanco"), (0.34, 0.06, 0, "cont_azul"), (0.14, 0.32, 0, "equipo_blanco"), (0.05, 0.02, 0.33, "cont_rojo")][:n]; s = [q for a, b, h, m in p for q in (T_(a, b, h, [[0.12, 0], [0.14, 0.3], [0.146, 0.31], [0.13, 0.32], [0, 0.31]], "equipo_blanco", lados=14), C(a, b, h + 0.1, 0.268, 0.12, m))] + [INV(0.12, 0.12, 0, 0.6, 0.4, 0.6), SG([0.2, 0.31, 0.32], [0.36, 0.36, 0.5], 0.02, "madera_clara")]
    return pon(M, s, x, z, y, rot)
def rollo_cable(M, x, z, y=0, rot=0, d=0.8, m="cable"): return pon(M, [C(0, 0, 0, d, 0.05, "madera_palet"), C(0, 0, 0.05, d * 0.72, 0.4, m), C(0, 0, 0.45, d, 0.05, "madera_palet"), C(0, 0, 0.5, 0.12, 0.012, "metal_negro"), INV(0, 0, 0, d * 0.9, 0.5, d * 0.9)], x, z, y, rot)
def banco_trabajo(M, x, z, y=0, rot=0, w=2.0, tab=True):
    r = M.rnd; s = [B(0, 0, 0.84, w, 0.06, 0.65, "madera_palet"), B(0, 0, 0.25, w - 0.1, 0.04, 0.55, "madera_palet"), INV(0, 0, 0, w, 0.9, 0.65), B(-w / 2 + 0.24, 0.2, 0.9, 0.16, 0.16, 0.24, "cont_azul"), B(0.1, 0.05, 0.9, 0.42, 0.18, 0.2, "cont_rojo"), B(0.1, 0.05, 1.08, 0.3, 0.03, 0.04, "metal_negro"), B(w * 0.32, 0.1, 0.9, 0.32, 0.03, 0.05, "acero_brillo", rot=24), B(w * 0.25, -0.12, 0.9, 0.24, 0.12, 0.14, "cont_amarillo", rot=-14), C(-0.32, -0.1, 0.9, 0.1, 0.13, "acero_brillo")] + [B(a * (w / 2 - 0.06), b * 0.27, 0, 0.08, 0.84, 0.08, "madera_liston") for a in (-1, 1) for b in (-1, 1)] + s_caja(-w * 0.28, 0, 0.29, 0.4, 0.3, 0.36, r) + s_caja(w * 0.22, 0, 0.29, 0.5, 0.34, 0.36, r) + s_papel(-0.05, 0.22, 0.901, 7, 14)
    pon(M, s, x, z, y, rot, botin="herramientas", dim=(w, 0.9, 0.65))
    if tab: a = math.radians(rot); M.dib("herramental_%d" % r.randint(1, 2), x + math.sin(a) * 0.40, z - math.cos(a) * 0.40, y + 1.15, rot)
def tubos_gas(M, x, z, y=0, rot=0, n=3): return pon(M, [q for k in range(n) for q in (T_((k - (n - 1) / 2) * 0.27, 0, 0, [[0.115, 0], [0.12, 0.02], [0.12, 1.2], [0.05, 1.38], [0.035, 1.4], [0.035, 1.5], [0, 1.5]], ["caño_rojo", "caño_verde", "equipo_gris"][k % 3], lados=14), C((k - (n - 1) / 2) * 0.27, 0, 1.44, 0.09, 0.06, "acero_brillo"))] + [B(0, 0.125, 0.85, n * 0.27, 0.03, 0.01, "acero_brillo"), INV(0, 0, 0, n * 0.27, 1.5, 0.26)], x, z, y, rot)
def ups(M, x, z, y=0, rot=0, n=2): return pon(M, [q for k in range(n) for q in (B((k - (n - 1) / 2) * 0.62, 0, 0, 0.6, 1.5, 0.75, "gris_oscuro"), B((k - (n - 1) / 2) * 0.62, 0.378, 1.12, 0.3, 0.18, 0.006, "pantalla_verde"), *[B((k - (n - 1) / 2) * 0.62, 0.378, 0.15 + f * 0.09, 0.44, 0.03, 0.006, "metal_negro") for f in range(8)], B((k - (n - 1) / 2) * 0.62 + 0.2, 0.378, 1.02, 0.03, 0.03, 0.006, "led_verde"))] + [INV(0, 0, 0, 0.62 * n, 1.5, 0.76)], x, z, y, rot, tag="rack", botin="electronica", dim=(0.62 * n, 1.5, 0.76))
def tragamonedas(M, x, z, y=0, rot=0, k=1, luz=True):
    pon(M, [B(0, -0.05, 0, 0.62, 0.62, 0.55, "auto_negro"), B(0, -0.1, 0.62, 0.62, 1.2, 0.45, "auto_negro"), B(0, 0.17, 0.66, 0.6, 0.05, 0.16, "oro", r3=[10, 0]), DB("tragamonedas_%d" % k, 0, 0.128, 0.7), B(0.36, 0.0, 0.8, 0.04, 0.4, 0.04, "acero_brillo"), E(0.36, 0, 1.2, 0.08, 0.08, 0.08, "cont_rojo"), T_(0, -0.1, 1.82, [[0.08, 0], [0.09, 0.08], [0, 0.12]], "neon_rosa", lados=12), INV(0, -0.05, 0, 0.64, 1.85, 0.6)], x, z, y, rot)
    if luz: hz(M, x, z, y + 1.25, rot, 0, 0.6, 7, [(1.0, 0.35, 0.3), (0.4, 0.5, 1.0), (0.75, 0.35, 1.0)][k - 1], r_=3)
def mesa_ruleta(M, x, z, y=0, rot=0):
    """Mesa de ruleta con el cilindro y fichas: una partida cortada por la mitad."""
    r = M.rnd; s = [B(0, 0, 0.74, 2.6, 0.08, 1.2, "madera_oscura"), B(0, 0, 0.82, 2.46, 0.012, 1.06, "pano_verde"), DB("ruleta_1", 0.32, 0, 0.834, 1.0, 1.45, "t", rot=90), INV(0, 0, 0, 2.6, 0.84, 1.2)] + [B(a, 0, 0, 0.3, 0.74, 0.7, "madera_oscura") for a in (-0.85, 0.85)]
    s += [T_(-0.86, 0, 0.83, [[0.38, 0], [0.4, 0.07], [0.36, 0.09], [0.3, 0.05], [0.12, 0.03], [0.05, 0.1], [0.02, 0.17], [0, 0.17]], "madera_noble", lados=28), T_(-0.86, 0, 0.885, [[0.24, 0], [0.31, 0.012]], "cont_rojo", lados=28), T_(-0.86, 0, 0.93, [[0, 0.07], [0.03, 0.07], [0.03, 0], [0.04, 0]], "oro", lados=12), E(-0.62, 0.1, 0.9, 0.025, 0.025, 0.025, "equipo_blanco")] + [C(0.32 + r.uniform(-0.6, 0.6), r.uniform(-0.4, 0.4), 0.836, 0.05, 0.012 * r.randint(1, 6), r.choice(["cont_rojo", "cont_azul", "oro", "metal_negro", "equipo_blanco"])) for _ in range(16)] + s_copa(1.12, 0.42, 0.835)
    return pon(M, s, x, z, y, rot)
def mesa_poker(M, x, z, y=0, rot=0, sillas=5):
    import muebles as F
    r = M.rnd; s = [T_(0, 0, 0.7, [[0.3, -0.05], [0.78, 0], [0.8, 0.05], [0.78, 0.09], [0.68, 0.09], [0.66, 0.075], [0, 0.075]], "cuero", lados=30), T_(0, 0, 0.777, [[0, 0], [0.67, 0]], "pano_verde", lados=30), C(0, 0, 0, 0.5, 0.04, "madera_oscura"), C(0, 0, 0.04, 0.16, 0.65, "madera_oscura"), INV(0, 0, 0, 1.4, 0.8, 1.4), DB("naipes_1", 0, 0, 0.782, cara="t", rot=20)]
    for k in range(sillas): a = k * 2 * math.pi / sillas + 0.3; ux, uz = math.cos(a), math.sin(a); s += [DB("naipes_2", ux * 0.46, uz * 0.46, 0.782, 0.18, 0.1, "t", rot=math.degrees(a) - 90, uv=[0.02, 0, 0.4, 1])] + [C(ux * 0.36 + r.uniform(-0.05, 0.05), uz * 0.36 + r.uniform(-0.05, 0.05), 0.78, 0.045, 0.014 * r.randint(1, 5), r.choice(["cont_rojo", "cont_azul", "oro", "equipo_blanco"])) for _ in range(3)] + (s_vaso(ux * 0.55 - uz * 0.14, uz * 0.55 + ux * 0.14, 0.78, "vidrio_ambar", 0.08) if k % 2 == 0 else [])
    s += s_arma(0.1, -0.25, 0.782, 40) + [T_(-0.24, 0.1, 0.78, [[0.05, 0], [0.06, 0.03], [0.04, 0.012], [0, 0.01]], "vidrio_mate", lados=12)]; pon(M, s, x, z, y, rot); q = math.radians(rot)
    for k in range(sillas): a = k * 2 * math.pi / sillas + 0.3 + q; F.silla(M, x + math.cos(a) * 1.0, z + math.sin(a) * 1.0, y, math.degrees(a) + 90 + r.uniform(-16, 16), "cuero_rojo", "madera_oscura")
def billar(M, x, z, y=0, rot=0, m="pano_verde"):
    r = M.rnd; s = [B(0, 0, 0.62, 2.5, 0.2, 1.4, "madera_oscura"), B(0, 0, 0.8, 2.24, 0.03, 1.14, m), INV(0, 0, 0, 2.5, 0.88, 1.4)] + [B(0, a * 0.635, 0.82, 2.5, 0.06, 0.13, "madera_noble") for a in (-1, 1)] + [B(a * 1.185, 0, 0.82, 0.13, 0.06, 1.14, "madera_noble") for a in (-1, 1)] + [C(a, b * 0.56, 0.826, 0.11, 0.06, "metal_negro") for a in (-1.1, 0, 1.1) for b in (-1, 1)] + [B(a * 0.95, b * 0.45, 0, 0.18, 0.62, 0.18, "madera_oscura") for a in (-1, 1) for b in (-1, 1)]
    s += [E(0.45 + (k % 5) * 0.06 * (1 if k < 9 else -1.4) + r.uniform(-0.02, 0.02), -0.12 + 0.06 * (k // 3) + r.uniform(-0.04, 0.04), 0.832, 0.057, 0.057, 0.057, ["cont_rojo", "cont_amarillo", "cont_azul", "cont_verde", "metal_negro", "naranja_cono", "cont_celeste"][k % 7]) for k in range(11)] + [E(-0.6, 0.1, 0.832, 0.057, 0.057, 0.057, "equipo_blanco"), SG([-1.3, 0.95, 0.4], [-0.1, 0.87, 0.16], 0.024, "madera_clara")]
    return pon(M, s, x, z, y, rot)
def sillas_espera(M, x, z, y=0, rot=0, n=3, m="friso_azul"):
    w = 0.56 * n; return pon(M, [q for k in range(n) for q in (B((k - (n - 1) / 2) * 0.56, 0.03, 0.42, 0.5, 0.05, 0.46, m), B((k - (n - 1) / 2) * 0.56, -0.2, 0.5, 0.5, 0.42, 0.04, m, r3=[-10, 0]))] + [B(0, 0, 0.34, w, 0.05, 0.06, "metal_negro"), INV(0, 0, 0, w, 0.7, 0.5)] + [q for a in (-1, 1) for q in (B(a * (w / 2 - 0.25), 0, 0, 0.05, 0.34, 0.05, "acero_brillo"), B(a * (w / 2 - 0.25), 0, 0, 0.06, 0.03, 0.46, "acero_brillo"))], x, z, y, rot, tag="sillon")
def suero(M, x, z, y=0, rot=0): return pon(M, [C(0, 0, 0, 0.12, 0.06, "acero_brillo")] + [SG([0, 0.05, 0], [math.cos(k * 1.257) * 0.25, 0.04, math.sin(k * 1.257) * 0.25], 0.025, "acero_brillo") for k in range(5)] + [C(0, 0, 0.05, 0.028, 1.85, "acero_brillo"), INV(0, 0, 0, 0.5, 1.9, 0.5), SG([-0.14, 1.9, 0], [0.14, 1.9, 0], 0.016, "acero_brillo"), B(0.13, 0, 1.6, 0.11, 0.22, 0.03, "vidrio_mate"), B(0, 0.05, 1.15, 0.16, 0.2, 0.1, "equipo_blanco"), B(0, 0.103, 1.25, 0.1, 0.05, 0.004, "pantalla_verde"), SG([0.13, 1.6, 0], [0.02, 1.25, 0.06], 0.008, "equipo_blanco", q=True)], x, z, y, rot)
def silla_ruedas(M, x, z, y=0, rot=0): return pon(M, [B(0, 0, 0.46, 0.44, 0.05, 0.42, "metal_negro"), B(0, -0.22, 0.5, 0.44, 0.45, 0.03, "metal_negro", r3=[-6, 0]), INV(0, 0, 0, 0.62, 0.9, 0.8)] + [q for a in (-1, 1) for q in (T_(a * 0.27 - 0.01, -0.08, 0.3, [[0.27, 0], [0.3, 0], [0.3, 0.025], [0.27, 0.025], [0.27, 0]], "goma", "x", 22), T_(a * 0.2 - 0.01, 0.3, 0.08, [[0, 0], [0.08, 0], [0.08, 0.025], [0, 0.025]], "goma", "x", 12), SG([a * 0.24, 0.3, -0.08], [a * 0.24, 0.95, -0.26], 0.022, "acero_brillo"), SG([a * 0.24, 0.5, 0.2], [a * 0.18, 0.12, 0.42], 0.022, "acero_brillo"), B(a * 0.24, 0, 0.68, 0.05, 0.03, 0.3, "metal_negro"), B(a * 0.12, 0.44, 0.1, 0.13, 0.015, 0.16, "metal_negro"))], x, z, y, rot)
def carro_paro(M, x, z, y=0, rot=0): return pon(M, [B(0, 0, 0.12, 0.7, 0.8, 0.48, "cont_rojo"), B(0, 0, 0.92, 0.74, 0.03, 0.52, "equipo_blanco"), INV(0, 0, 0, 0.74, 1.0, 0.52)] + [q for f in range(5) for q in (B(0, 0.243, 0.14 + f * 0.155, 0.66, 0.14, 0.012, "cont_rojo"), B(0, 0.255, 0.21 + f * 0.155, 0.3, 0.02, 0.018, "acero_brillo"))] + [B(-0.14, -0.05, 0.95, 0.32, 0.24, 0.24, "equipo_blanco"), DB("pan_medica_1", -0.14, 0.073, 0.98, 0.26, 0.17), B(0.2, 0, 0.95, 0.2, 0.09, 0.26, "cont_amarillo")] + [E(a, b, 0, 0.1, 0.12, 0.1, "goma") for a in (-0.28, 0.28) for b in (-0.18, 0.18)], x, z, y, rot, botin="botiquin", dim=(0.7, 0.95, 0.5))
def lampara_examen(M, x, z, y=0, rot=0, e=14): pon(M, [C(0, 0, 0, 0.4, 0.05, "equipo_blanco"), C(0, 0, 0.05, 0.035, 1.5, "acero_brillo"), SG([0, 1.55, 0], [0, 1.75, 0.45], 0.03, "acero_brillo"), T_(0, 0.5, 1.6, [[0.17, 0], [0.13, 0.09], [0.04, 0.13], [0, 0.13]], "equipo_blanco", lados=18), T_(0, 0.5, 1.605, [[0, 0], [0.155, 0]], "farol_on", lados=16), INV(0, 0, 0, 0.36, 1.6, 0.36)], x, z, y, rot); hz(M, x, z, y + 1.55, rot, 0, 0.5, e, (0.95, 0.98, 1.0), r_=5)
def cordones(M, x, z, y=0, rot=0, n=3, a=1.3):
    """Postes de banco con cordón de terciopelo."""
    s = [q for k in range(n) for q in (T_((k - (n - 1) / 2) * a, 0, 0, [[0.15, 0], [0.15, 0.02], [0.03, 0.05], [0.025, 0.92], [0.045, 0.95], [0.03, 1.0], [0, 1.01]], "oro", lados=14), INV((k - (n - 1) / 2) * a, 0, 0, 0.14, 1.0, 0.14))]
    for k in range(n - 1):
        x0 = (k - (n - 1) / 2) * a; P = [[x0 + a * t / 6, 0.88 - 0.22 * (1 - ((t - 3) / 3) ** 2), 0] for t in range(7)]; s += [SG(P[t], P[t + 1], 0.035, "tela_roja") for t in range(6)] + [INV(x0 + a / 2, 0, 0, a, 0.9, 0.06, solo_jugador=True)]
    return pon(M, s, x, z, y, rot, tag="baranda")
def cajero(M, x, z, y=0, rot=0): pon(M, [B(0, 0, 0, 0.7, 1.5, 0.6, "auto_azul"), B(0, -0.05, 1.5, 0.7, 0.3, 0.5, "auto_azul"), B(0, 0.2, 1.0, 0.68, 0.04, 0.26, "acero_cepillado"), DB("cajero_1", 0, 0.304, 0.72), INV(0, 0, 0, 0.72, 1.82, 0.62)], x, z, y, rot, botin="registradora", dim=(0.7, 1.5, 0.6)); hz(M, x, z, y + 1.4, rot, 0, 0.7, 6, (0.4, 0.65, 1.0), r_=3, sigue=1)
def autoelevador(M, x, z, y=0, rot=0):
    """Autoelevador (uñas hacia el sur): 2,6 m de largo."""
    s = [B(0, -0.35, 0.3, 1.05, 0.6, 1.3, "amarillo_grua"), B(0, -0.95, 0.25, 1.05, 0.75, 0.4, "metal_negro"), B(0, 0.15, 0.3, 1.0, 0.12, 0.5, "metal_negro"), B(0, -0.45, 0.9, 0.48, 0.1, 0.46, "tela_oscura"), B(0, -0.7, 0.98, 0.48, 0.45, 0.09, "tela_oscura", r3=[-8, 0]), SG([0, 0.7, 0.2], [0, 1.12, 0.02], 0.045, "metal_negro"), T_(0, 0.0, 1.11, [[0.15, 0], [0.17, 0.012], [0.15, 0.025], [0.13, 0.012], [0.15, 0]], "metal_negro", lados=16), INV(0, -0.35, 0, 1.1, 2.1, 1.6), INV(0, 0.62, 0, 0.9, 1.9, 0.4), INV(0, 1.2, 0, 0.8, 0.16, 0.9)]
    s += [B(a * 0.45, b, 0.9, 0.05, 1.2, 0.05, "metal_negro") for a in (-1, 1) for b in (0.12, -0.92)] + [B(0, -0.4, 2.08, 1.0, 0.05, 1.12, "metal_negro")] + [B(a * 0.3, 0.55, 0.08, 0.08, 2.0, 0.12, "acero_estructura") for a in (-1, 1)] + [B(0, 0.55, k, 0.6, 0.08, 0.08, "acero_estructura") for k in (0.3, 1.1, 1.98)] + [B(0, 0.66, 0.1, 0.9, 0.45, 0.05, "metal_negro")] + [B(a * 0.24, 1.18, 0.07, 0.11, 0.045, 1.0, "acero_estructura") for a in (-1, 1)]
    s += [T_(a * 0.5 - 0.1, b, 0.27, [[0, 0], [0.16, 0], [0.27, 0.02], [0.27, 0.18], [0.16, 0.2], [0, 0.2]], "goma", "x", 20) for a in (-1, 1) for b in (0.2, -0.85)] + [C(0.35, -0.9, 2.13, 0.1, 0.12, "led_ambar")]
    return pon(M, s, x, z, y, rot, tag="auto")
def zorra(M, x, z, y=0, rot=0): return pon(M, [B(a * 0.19, 0.25, 0.06, 0.15, 0.05, 1.1, "cont_amarillo") for a in (-1, 1)] + [B(0, -0.36, 0.05, 0.52, 0.3, 0.16, "cont_amarillo"), SG([0, 0.3, -0.42], [0, 1.15, -0.78], 0.04, "cont_amarillo"), SG([-0.14, 1.17, -0.78], [0.14, 1.17, -0.78], 0.04, "metal_negro"), T_(-0.05, -0.5, 0.09, [[0, 0], [0.09, 0], [0.09, 0.1], [0, 0.1]], "goma", "x", 14), INV(0, 0.1, 0, 0.55, 0.4, 1.4)], x, z, y, rot)
def moto(M, x, z, y=0, rot=0, m="cont_rojo"):
    s = [T_(u, -0.06, 0.31, [[0.2, 0], [0.3, 0], [0.31, 0.03], [0.31, 0.09], [0.3, 0.12], [0.2, 0.12], [0.2, 0]], "goma", "z", 22) for u in (-0.68, 0.7)] + [T_(u, -0.03, 0.31, [[0, 0], [0.2, 0], [0.2, 0.06], [0, 0.06]], "acero_brillo", "z", 16) for u in (-0.68, 0.7)] + [B(0.0, 0, 0.32, 0.5, 0.34, 0.3, "metal_negro"), E(0.18, 0, 0.68, 0.62, 0.3, 0.32, m), B(-0.38, 0, 0.74, 0.6, 0.09, 0.26, "cuero", r3=[0, -4]), B(-0.72, 0, 0.72, 0.24, 0.05, 0.2, m), SG([0.7, 0.31, 0], [0.48, 0.98, 0], 0.07, "acero_brillo"), SG([0.44, 1.02, -0.34], [0.44, 1.02, 0.34], 0.03, "metal_negro"), E(0.6, 0, 0.8, 0.16, 0.18, 0.18, "acero_brillo"), SG([-0.85, 0.3, 0.17], [0.1, 0.28, 0.17], 0.08, "acero_brillo", tapas=True), B(-0.84, 0, 0.7, 0.05, 0.07, 0.12, "luz_trasera"), SG([-0.05, 0.3, -0.12], [-0.1, 0, -0.3], 0.025, "metal_negro"), INV(0, 0, 0, 1.95, 1.0, 0.5)]
    return pon(M, s, x, z, y, rot, tag="auto")
def cono(M, x, z, y=0, rot=0): return pon(M, [B(0, 0, 0, 0.36, 0.03, 0.36, "metal_negro"), T_(0, 0, 0.03, [[0.13, 0], [0.09, 0.22]], "naranja_cono", lados=12), T_(0, 0, 0.25, [[0.09, 0], [0.065, 0.13]], "equipo_blanco", lados=12), T_(0, 0, 0.38, [[0.065, 0], [0.025, 0.28], [0, 0.28]], "naranja_cono", lados=12)], x, z, y, rot)
def neumaticos(M, x, z, y=0, rot=0, n=4): return pon(M, [T_(0.02 * ((k * 7) % 3 - 1), 0.02 * ((k * 5) % 3 - 1), k * 0.2, [[0.19, 0.02], [0.24, 0], [0.31, 0.02], [0.33, 0.06], [0.33, 0.14], [0.31, 0.18], [0.24, 0.2], [0.19, 0.18]], "goma", lados=22) for k in range(n)] + [INV(0, 0, 0, 0.62, 0.2 * n, 0.62)], x, z, y, rot)
def carrito(M, x, z, y=0, rot=0):
    """Changuito de supermercado con cosas de alguien."""
    s = [SG([a * 0.24, h, -0.4], [a * (0.24 - 0.04 * (h < 0.6)), h, 0.42], 0.012, "acero_brillo", q=True) for a in (-1, 1) for h in (0.45, 0.6, 0.75, 0.9)] + [SG([-0.24, h, b], [0.24, h, b], 0.012, "acero_brillo", q=True) for b in (-0.4, 0.42) for h in (0.45, 0.6, 0.75, 0.9)] + [SG([a * 0.24, 0.45, b], [a * 0.24, 0.92, b], 0.014, "acero_brillo", q=True) for a in (-1, 1) for b in (-0.4, -0.13, 0.14, 0.42)] + [B(0, 0, 0.44, 0.48, 0.012, 0.82, "acero_brillo"), SG([-0.24, 1.0, -0.5], [0.24, 1.0, -0.5], 0.03, "cont_rojo"), INV(0, 0, 0, 0.55, 0.95, 0.95)]
    s += [SG([a * 0.22, 0.12, b], [a * 0.22, 0.45, b * 0.9], 0.02, "acero_brillo") for a in (-1, 1) for b in (-0.4, 0.4)] + [E(a * 0.22, b, 0, 0.1, 0.12, 0.06, "goma") for a in (-1, 1) for b in (-0.4, 0.4)] + [B(-0.05, 0.12, 0.46, 0.3, 0.3, 0.3, "carton", rot=12), E(0.05, -0.2, 0.46, 0.38, 0.34, 0.34, "tela_oliva"), B(0.06, 0.05, 0.76, 0.34, 0.07, 0.42, "ropa_b", rot=-14)]
    return pon(M, s, x, z, y, rot, botin="tacho", dim=(0.55, 0.95, 0.95))
def contenedor_basura(M, x, z, y=0, rot=0, m="cont_verde"): return pon(M, [{"s": "malla", "v": [[a * q, h, b * p] for h, q, p in ((0.1, 0.5, 0.36), (1.0, 0.6, 0.46)) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))], "f": [[0, 1, 2, 3], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0], [4, 7, 6, 5]], "m": m, "solid": False, "tag": ""}, B(0, -0.02, 1.0, 1.26, 0.06, 0.98, m, r3=[-4, 0]), B(0, 0.47, 0.85, 1.0, 0.05, 0.04, "metal_negro"), INV(0, 0, 0, 1.22, 1.08, 0.94)] + [E(a, b, 0, 0.14, 0.16, 0.1, "goma") for a in (-0.42, 0.42) for b in (-0.3, 0.3)], x, z, y, rot, botin="tacho", dim=(1.2, 1.1, 0.95))
def bolsas_basura(M, x, z, y=0, rot=0, n=3): return pon(M, [E(a, b, 0, 0.5 * q, 0.42 * q, 0.46 * q, "metal_negro") for a, b, q in ((0, 0, 1), (0.42, 0.08, 0.9), (0.16, 0.36, 0.8))[:n]] + [C(a, b, 0.36 * q, 0.06, 0.1, "metal_negro") for a, b, q in ((0, 0, 1), (0.42, 0.08, 0.9), (0.16, 0.36, 0.8))[:n]], x, z, y, rot, botin="tacho", dim=(0.9, 0.4, 0.6))
def cinta_correr(M, x, z, y=0, rot=0): return pon(M, [B(0, 0, 0.08, 0.72, 0.12, 1.6, "metal_negro"), B(0, 0.05, 0.2, 0.5, 0.012, 1.35, "goma"), B(0, -0.72, 1.2, 0.72, 0.28, 0.08, "metal_negro", r3=[-24, 0]), DB("pan_datos_2", 0, -0.662, 1.24, 0.36, 0.2, r3=[-24, 0]), INV(0, 0, 0, 0.74, 0.3, 1.62), INV(0, -0.7, 0, 0.74, 1.45, 0.2)] + [q for a in (-1, 1) for q in (SG([a * 0.34, 0.15, -0.6], [a * 0.34, 1.28, -0.74], 0.05, "equipo_gris"), SG([a * 0.34, 0.95, -0.7], [a * 0.34, 0.95, -0.1], 0.04, "metal_negro"))], x, z, y, rot)
def pesas(M, x, z, y=0, rot=0): return pon(M, [B(0, a, h, 1.2, 0.05, 0.2, "metal_negro") for a, h in ((0.08, 0.28), (-0.08, 0.62))] + [B(a * 0.58, 0, 0, 0.05, 0.75, 0.42, "metal_negro") for a in (-1, 1)] + [q for f, (b, h) in enumerate(((0.08, 0.33), (-0.08, 0.67))) for k in range(5) for q in (SG([-0.46 + k * 0.23, h + 0.06, b - 0.13], [-0.46 + k * 0.23, h + 0.06, b + 0.13], 0.03, "acero_brillo"), C(-0.46 + k * 0.23, b + 0.1, h, 0.12, 0.12, "goma"), C(-0.46 + k * 0.23, b - 0.1, h, 0.12, 0.12, "goma"))] + [INV(0, 0, 0, 1.24, 0.8, 0.44)], x, z, y, rot)
def catre(M, x, z, y=0, rot=0, m="tela_oliva"):
    """Campamento de alguien: colchoneta, bolsa de dormir, linterna y mochila."""
    r = M.rnd; s = [B(0, 0, 0.0, 0.75, 0.08, 1.95, "tela_gris"), T_(0, -0.5, 0.2, [[0, 0], [0.3, 0.02], [0.33, 0.5], [0.28, 1.2], [0.2, 1.4], [0, 1.42]], m, "z", 12), E(0, -0.75, 0.08, 0.5, 0.14, 0.32, "sabana")]
    s = [s[0], B(0, 0.2, 0.08, 0.66, 0.1, 1.45, m, rot=2), B(0.05, -0.42, 0.13, 0.6, 0.09, 0.3, m, rot=-6), s[2]]; s += [E(0.62, -0.6, 0, 0.36, 0.48, 0.28, "tela_oscura"), E(0.62, -0.42, 0.05, 0.24, 0.24, 0.14, "tela_oscura")] + s_vela(0.55, 0.1, 0.0, 0.1) + [C(0.68, 0.22, 0, 0.08, 0.11, "acero_brillo"), C(0.6, 0.36, 0, 0.08, 0.11, "cont_rojo")] + s_libros(0.55, -0.12, 0, r, 1)
    pon(M, s, x, z, y, rot, tag="cama", botin="valija", dim=(1.1, 0.4, 1.9)); hz(M, x, z, y + 0.4, rot, 0.6, 0.1, 5, (1.0, 0.6, 0.26), sigue=1, r_=3)
def tripode(M, x, z, y=0, rot=0): return pon(M, [SG([math.cos(k * 2.09 + 0.5) * 0.34, 0, math.sin(k * 2.09 + 0.5) * 0.34], [0, 1.25, 0], 0.024, "metal_negro") for k in range(3)] + [B(0, 0, 1.27, 0.13, 0.1, 0.08, "metal_negro"), SG([0, 1.32, 0.02], [0, 1.32, 0.3], 0.085, "metal_negro", tapas=True), INV(0, 0, 0, 0.36, 1.35, 0.36)], x, z, y, rot)
def biombo_madera(M, x, z, y=0, rot=0, m="madera_oscura"): return pon(M, [q for k in range(3) for q in (B(-0.52 + k * 0.52, 0.06 * (1 if k % 2 else -1), 0, 0.54, 1.75, 0.03, m, rot=14 * (1 if k % 2 else -1)), B(-0.52 + k * 0.52, 0.06 * (1 if k % 2 else -1) + 0.018, 0.12, 0.44, 1.5, 0.006, "tela_crema", rot=14 * (1 if k % 2 else -1)))] + [INV(0, 0, 0, 1.6, 1.75, 0.2)], x, z, y, rot, tag="biombo")
def isla_cocina(M, x, z, y=0, rot=0, w=1.8):
    r = M.rnd; s = [B(0, 0, 0.08, w - 0.1, 0.8, 0.7, "madera_oscura"), B(0, 0, 0.88, w, 0.05, 0.86, "marmol"), INV(0, 0, 0, w, 0.93, 0.8)] + s_frutera(-w * 0.28, 0, 0.93) + [DB("tabla_quesos_1", 0.12, 0.05, 0.955, cara="t", rot=12), B(0.12, 0.05, 0.93, 0.36, 0.024, 0.24, "madera_clara", rot=12), B(0.34, 0.1, 0.93, 0.24, 0.006, 0.03, "acero_brillo", rot=-30)] + s_botella(w * 0.36, -0.2, 0.93, "vidrio_verde") + s_copa(w * 0.3, 0.15, 0.93) + s_copa(w * 0.38, 0.22, 0.93)
    return pon(M, s, x, z, y, rot, botin="alacena", dim=(w, 0.93, 0.8))
def cuna(M, x, z, y=0, rot=0): return pon(M, [B(0, 0, 0.28, 1.2, 0.1, 0.62, "sabana"), INV(0, 0, 0, 1.24, 0.95, 0.66), E(-0.3, 0.05, 0.37, 0.2, 0.2, 0.18, "carton")] + [B(a * 0.6, b * 0.31, 0, 0.05, 0.95, 0.05, "madera_blanca") for a in (-1, 1) for b in (-1, 1)] + [B(0, b * 0.31, h, 1.2, 0.04, 0.03, "madera_blanca") for b in (-1, 1) for h in (0.26, 0.88)] + [B(-0.52 + k * 0.13, b * 0.31, 0.3, 0.018, 0.58, 0.018, "madera_blanca") for b in (-1, 1) for k in range(9)] + [B(a * 0.6, 0, 0.3, 0.03, 0.6, 0.6, "madera_blanca") for a in (-1, 1)], x, z, y, rot)
def juguetero(M, x, z, y=0, rot=0, w=1.2):
    r = M.rnd; return pon(M, [B(0, -0.17, 0, w, 0.9, 0.02, "madera_blanca"), INV(0, 0, 0, w, 0.92, 0.38), B(0, 0, 0.88, w + 0.03, 0.03, 0.38, "madera_blanca")] + [B(a * (w / 2 - 0.015), 0, 0, 0.03, 0.88, 0.36, "cont_celeste") for a in (-1, 0, 1)] + [B(0, 0, h, w, 0.025, 0.36, "madera_blanca") for h in (0.03, 0.45)] + frente("juguetes", 2, w - 0.06, 0.4, 0.1, 0.06, r) + frente("juguetes", 2, w - 0.06, 0.4, 0.1, 0.475, r) + [E(-w * 0.3, 0, 0.91, 0.2, 0.2, 0.2, "cont_amarillo"), E(w * 0.2, 0, 0.91, 0.18, 0.22, 0.16, "carton"), E(w * 0.2, 0.01, 1.1, 0.14, 0.14, 0.13, "carton")], x, z, y, rot, botin="cajon", dim=(w, 0.9, 0.38))
def vitrina(M, x, z, y=0, rot=0, w=1.2, que="arte", h=1.9):
    """Vitrina iluminada: llama de lejos."""
    r = M.rnd; s = [B(0, 0, 0, w, 0.7, 0.42, "madera_oscura"), B(0, -0.19, 0.7, w, h - 0.7, 0.02, "tela_crema"), B(0, 0, h, w + 0.02, 0.06, 0.44, "madera_oscura"), B(0, 0.02, h - 0.012, w - 0.1, 0.012, 0.1, "farol_on"), INV(0, 0, 0, w, h + 0.06, 0.44)] + [B(a * (w / 2 - 0.015), b * 0.19, 0.7, 0.03, h - 0.7, 0.03, "oro") for a in (-1, 1) for b in (-1, 1)] + [B(0, 0, k, w - 0.04, 0.015, 0.38, "vidrio_mate") for k in (0.7, 1.1, 1.5)]
    for f, yy in enumerate((0.715, 1.115, 1.515)):
        for k in range(3):
            a = (k - 1) * w * 0.3; t = (f * 3 + k * 2 + int(x)) % 6; s += [[T_(a, 0, yy, [[0.05, 0], [0.09, 0.1], [0.05, 0.22], [0.06, 0.24]], "cont_celeste", lados=12)], [E(a, 0, yy, 0.16, 0.2, 0.14, "oro")], [B(a, 0, yy, 0.13, 0.03, 0.13, "marmol_negro"), T_(a, 0, yy + 0.03, [[0.02, 0], [0.02, 0.08], [0.08, 0.14], [0.07, 0.22]], "oro", lados=12)], [B(a, 0, yy, 0.18, 0.12, 0.1, "libro_a", rot=8), E(a, 0, yy + 0.12, 0.08, 0.08, 0.08, "vidrio_azul")], [E(a, 0, yy, 0.12, 0.16, 0.12, "hueso" if False else "tela_crema")], [T_(a, 0, yy, [[0.06, 0], [0.11, 0.06], [0.1, 0.07], [0, 0.02]], "cobre", lados=14)]][t]
    pon(M, s, x, z, y, rot, botin=que, dim=(w, h, 0.44)); hz(M, x, z, y + h - 0.25, rot, 0, 0.12, 9, (1.0, 0.84, 0.6), r_=4); hz(M, x, z, y + 1.2, rot, 0, 0.5, 5, (1.0, 0.84, 0.6), r_=4)

# ================================================================== PARED (x, z sobre la pared, y = altura de abajo)
def banera(M, x, z, y=0, rot=0, w=1.66, d=0.74):
    """Bañera con agua, canilla y toalla colgada."""
    return pon(M, [B(0, 0, 0, w, 0.12, d, "equipo_blanco"), B(0, -d / 2 + 0.05, 0.12, w, 0.44, 0.1, "equipo_blanco"), B(0, d / 2 - 0.05, 0.12, w, 0.44, 0.1, "equipo_blanco"), B(-w / 2 + 0.06, 0, 0.12, 0.12, 0.44, d - 0.2, "equipo_blanco"), B(w / 2 - 0.06, 0, 0.12, 0.12, 0.44, d - 0.2, "equipo_blanco"), B(0, 0, 0.12, w - 0.24, 0.26, d - 0.2, "agua_azul"),
        SG([-w / 2 + 0.06, 0.56, 0], [-w / 2 + 0.06, 0.74, 0], 0.03, "acero_brillo"), SG([-w / 2 + 0.06, 0.74, 0], [-w / 2 + 0.2, 0.7, 0], 0.026, "acero_brillo", tapas=True), B(w * 0.18, d / 2 - 0.05, 0.3, 0.42, 0.275, 0.115, "sabana"), C(w / 2 - 0.1, -d / 2 + 0.06, 0.56, 0.06, 0.17, "vidrio_verde"), C(w / 2 - 0.2, -d / 2 + 0.06, 0.56, 0.05, 0.13, "cont_naranja"), INV(0, 0, 0, w, 0.58, d)], x, z, y, rot)
def canasto(M, x, z, y=0, rot=0): return pon(M, [T_(0, 0, 0, [[0, 0], [0.17, 0], [0.21, 0.5], [0.19, 0.5], [0.16, 0.3], [0, 0.3]], "mimbre", lados=16), E(0.03, 0, 0.3, 0.32, 0.24, 0.3, "ropa_b"), E(-0.08, 0.05, 0.34, 0.2, 0.2, 0.22, "sabana"), INV(0, 0, 0, 0.42, 0.5, 0.42)], x, z, y, rot)
def bidet(M, x, z, y=0, rot=0): return pon(M, [T_(0, 0, 0, [[0.12, 0], [0.11, 0.16], [0.18, 0.32], [0.19, 0.39], [0.15, 0.39], [0.11, 0.28], [0, 0.26]], "equipo_blanco", lados=18), B(0, -0.2, 0.0, 0.3, 0.4, 0.16, "equipo_blanco"), SG([0, 0.4, -0.18], [0, 0.5, -0.12], 0.024, "acero_brillo", tapas=True), INV(0, -0.06, 0, 0.38, 0.45, 0.5)], x, z, y, rot)
def toallero(M, x, z, y, rot, w=0.7): return cuelga(M, [SG([-w / 2, 0, 0.07], [w / 2, 0, 0.07], 0.02, "acero_brillo"), SG([-w / 2, 0, 0], [-w / 2, 0, 0.07], 0.02, "acero_brillo"), SG([w / 2, 0, 0], [w / 2, 0, 0.07], 0.02, "acero_brillo"), B(-w * 0.2, 0.07, -0.55, w * 0.42, 0.57, 0.035, "sabana"), B(w * 0.24, 0.07, -0.4, w * 0.36, 0.42, 0.03, "tela_terracota")], x, z, y, rot)
def afiche(M, x, z, y, rot, n, w=None, h=None, marco=None):
    from kit import DIBUJOS
    a, b = DIBUJOS[n][:2]; w, h = w or a, h or b; s = [DB(n, 0, 0.012, 0, w, h)]
    if marco: s = [B(0, 0.012, -0.03, w + 0.06, h + 0.06, 0.03, marco), DB(n, 0, 0.03, 0, w, h)]
    return cuelga(M, s, x, z, y, rot)
def reloj(M, x, z, y, rot, k=1): return cuelga(M, [T_(0, 0, 0.17, [[0, 0], [0.18, 0], [0.18, 0.035], [0.165, 0.04]], "metal_negro" if k == 1 else "madera_noble", "z", 24), DB("reloj_%d" % k, 0, 0.042, 0.04, 0.26, 0.26, uv=[0.12, 0.12, 0.88, 0.88])], x, z, y, rot)
def split(M, x, z, y, rot): return cuelga(M, [B(0, 0.1, 0, 0.9, 0.28, 0.2, "equipo_blanco"), DB("split_1", 0, 0.203, 0), SG([0.4, 0.28, 0.05], [0.4, 0.6, 0.05], 0.05, "equipo_blanco")], x, z, y, rot)
def cano_luz(M, x, z, y, rot, h=1.0): return cuelga(M, [B(0, 0.015, 0, 0.03, h, 0.03, "equipo_gris"), B(0, 0.025, -0.1, 0.09, 0.12, 0.05, "equipo_gris")], x, z, y, rot)
def enchufe(M, x, z, y, rot): return cuelga(M, [B(0, 0.008, 0, 0.13, 0.08, 0.016, "equipo_blanco"), B(-0.03, 0.018, 0.025, 0.03, 0.03, 0.004, "metal_negro"), B(0.03, 0.018, 0.025, 0.03, 0.03, 0.004, "metal_negro")], x, z, y, rot)
def matafuego(M, x, z, y, rot): return cuelga(M, [T_(0, 0.09, 0, [[0.07, 0], [0.075, 0.02], [0.075, 0.38], [0.04, 0.46], [0.03, 0.48], [0, 0.48]], "caño_rojo", lados=14), B(0, 0.1, 0.48, 0.05, 0.05, 0.12, "metal_negro"), SG([0.03, 0.47, 0.12], [0.1, 0.2, 0.12], 0.022, "metal_negro"), C(0, 0.09, 0.2, 0.153, 0.1, "equipo_blanco"), B(0, 0.01, 0.62, 0.2, 0.2, 0.01, "cont_rojo"), B(0, 0.018, 0.66, 0.05, 0.12, 0.004, "equipo_blanco")], x, z, y, rot)
def gabinete(M, x, z, y, rot): return cuelga(M, [B(0, 0.09, 0, 0.62, 0.75, 0.18, "caño_rojo"), B(0, 0.183, 0.05, 0.52, 0.65, 0.006, "vidrio_mate"), T_(0, 0.186, 0.4, [[0.1, 0], [0.2, 0], [0.2, 0.01], [0.1, 0.01]], "tela_crema", "z", 20), B(0, 0.19, 0.1, 0.36, 0.05, 0.004, "equipo_blanco")], x, z, y, rot)
def camara(M, x, z, y, rot): return cuelga(M, [B(0, 0.02, 0, 0.09, 0.09, 0.04, "equipo_blanco"), SG([0, 0.04, 0.04], [0, 0.0, 0.14], 0.025, "equipo_blanco"), B(0, 0.2, -0.05, 0.08, 0.075, 0.2, "equipo_blanco", r3=[12, 0]), B(0, 0.3, -0.06, 0.06, 0.055, 0.01, "metal_negro", r3=[12, 0]), B(0.02, 0.306, -0.02, 0.012, 0.012, 0.004, "led_rojo")], x, z, y, rot)
def emergencia(M, x, z, y, rot, e=5): a = math.radians(rot); cuelga(M, [B(0, 0.04, 0, 0.34, 0.12, 0.08, "equipo_blanco"), T_(-0.1, 0.08, 0.05, [[0, 0], [0.05, 0]], "luz_emergencia", "z", 12), T_(0.1, 0.08, 0.05, [[0, 0], [0.05, 0]], "luz_emergencia", "z", 12)], x, z, y, rot, "luminaria"); M.luz("foco", x - math.sin(a) * 0.4, z + math.cos(a) * 0.4, y, e, [1.0, 0.24, 0.14], 5, sigue=1)
def salida(M, x, z, y, rot, t="SALIDA"): a = math.radians(rot); M.cartel(t, x - math.sin(a) * 0.02, z + math.cos(a) * 0.02, y, rot, 0.62, 0.2, "cartel_verde"); M.luz("foco", x - math.sin(a) * 0.45, z + math.cos(a) * 0.45, y + 0.05, 2.5, [0.25, 1.0, 0.5], 3, sigue=1)
def repisa(M, x, z, y, rot, w=1.0, tema="casa"): r = M.rnd; return cuelga(M, [B(0, 0.12, 0, w, 0.035, 0.24, "madera_noble")] + mete(s_arriba(r, w, 0.2, 0.035, tema, 3), 0, 0.12), x, z, y, rot)
def aplique(M, x, z, y, rot, e=8, c=CAL, m="oro"): cuelga(M, [B(0, 0.01, 0, 0.09, 0.22, 0.02, m), SG([0, 0.06, 0.02], [0, 0.06, 0.11], 0.018, m), T_(0, 0.11, 0.05, [[0.075, 0], [0.05, 0.15]], "velador", lados=14)], x, z, y, rot, "luminaria"); hz(M, x, z, y + 0.2, rot, 0, 0.26, e, c, r_=5)
def panel(M, x, z, rot, w, n, h=2.88, y=0.0, prof=0.02):
    """Paño de pared (listones, empapelado, color de acento) que cubre un tramo entero."""
    if n in ("listones_1", "listones_2") or n.startswith("empapelado"):
        k = max(1, int(round(w / 2.4))); a = math.radians(rot); u = w / k
        for q in range(k): d = -w / 2 + (q + 0.5) * u; f = min(1.0, u / 2.4); M.dib(n, x + d * math.cos(a) - math.sin(a) * prof, z + d * math.sin(a) + math.cos(a) * prof, y, rot, u, h if h <= 2.4 else h, uv=[0, 0, round(f, 3), 1], tag="cuadro")
    else: a = math.radians(rot); M.caja(x - math.sin(a) * prof / 2, z + math.cos(a) * prof / 2, y, w, h, prof, n, False, rot, "cuadro")
def cortinas(M, x, z, rot, w=2.6, h=2.62, m="cortina_crema", abierta=0.55, barral=True):
    """Cortinas de tela con pliegues, corridas a los costados (abierta = cuánto de la ventana queda libre)."""
    s = [SG([-w / 2 - 0.12, h, 0.09], [w / 2 + 0.12, h, 0.09], 0.028, "metal_negro")] if barral else []; q = w * (1 - abierta) / 2 + 0.1
    for sg in (-1, 1):
        n = max(5, int(q / 0.075)); vs, fs = [], []
        for k in range(n + 1): u = sg * (w / 2 + 0.1 - q * k / n); d = 0.09 + 0.035 * (1 if k % 2 else -1); vs += [[u, h - 0.02, d], [u * (1.0 if k == 0 else 1.0), 0.03, d + 0.012]]
        for k in range(n): a = 2 * k; f = [a, a + 1, a + 3, a + 2]; fs += [f if sg > 0 else f[::-1]]
        fs = [f[::-1] for f in fs]; s += [{"s": "malla", "v": vs, "f": fs, "m": m, "solid": False, "tag": ""}, {"s": "malla", "v": [[v[0], v[1], v[2] - 0.012] for v in vs], "f": [f[::-1] for f in fs], "m": m, "solid": False, "tag": ""}]
    return cuelga(M, s, x, z, 0, rot, "cortina")
def persiana(M, x, z, rot, w=2.6, y0=2.05, y1=2.72, k=1): return cuelga(M, [B(0, 0.05, y1 - 0.05, w, 0.07, 0.07, "equipo_blanco"), B(0, 0.045, y0, w - 0.04, y1 - y0 - 0.05, 0.012, "equipo_gris"), DB("persiana_%d" % k, 0, 0.055, y0, w - 0.04, y1 - y0 - 0.05, uv=[0, 0, 1, min(1.0, (y1 - y0) / 1.0)]), DB("persiana_%d" % k, 0, 0.035, y0, w - 0.04, y1 - y0 - 0.05, rot=180, uv=[0, 0, 1, min(1.0, (y1 - y0) / 1.0)]), SG([w / 2 - 0.12, y0 - 0.5, 0.07], [w / 2 - 0.12, y1, 0.07], 0.008, "equipo_blanco", q=True)], x, z, 0, rot, "cortina")

# ================================================================== TECHO Y PISO
def rejilla(M, x, z, y, k=1, w=0.6): M.caja(x, z, y - 0.012, w, 0.012, w, "equipo_gris", False, 0, "luminaria"); M.P("dib", x, z, y - 0.018, w, 0.004, w, "dib", False, 0, "luminaria", dib="rejilla_%d" % k, cara="t", r3=[180, 0])
def detector(M, x, z, y): M.torno(x, z, y - 0.035, [[0, 0], [0.04, 0], [0.055, 0.02], [0.055, 0.035]], "equipo_blanco", "y", 12, "luminaria"); M.caja(x + 0.03, z, y - 0.038, 0.012, 0.004, 0.012, "led_rojo", False, 0, "luminaria")
def bandeja(M, x0, z0, x1, z1, y, w=0.3):
    """Bandeja portacables colgada."""
    L_ = math.hypot(x1 - x0, z1 - z0); a = math.degrees(math.atan2(z1 - z0, x1 - x0)); cx, cz = (x0 + x1) / 2, (z0 + z1) / 2; r = math.radians(a); nx, nz = -math.sin(r), math.cos(r); M.caja(cx, cz, y, L_, 0.012, w, "rejilla_piso", False, a, "cano")
    for s in (-1, 1): M.caja(cx + nx * s * w / 2, cz + nz * s * w / 2, y, L_, 0.06, 0.012, "acero_estructura", False, a, "cano")
    for k, m in enumerate(("cable", "cont_azul", "cable", "cont_rojo")): o = (k - 1.5) * w * 0.2; M.seg([x0 + nx * o, y + 0.035, z0 + nz * o], [x1 + nx * o, y + 0.035, z1 + nz * o], 0.035, m, "cano")
    n = max(1, int(L_ / 2.4))
    for k in range(n + 1): px, pz = x0 + (x1 - x0) * (k + 0.03) / (n + 0.06), z0 + (z1 - z0) * (k + 0.03) / (n + 0.06); [M.seg([px + nx * s * w / 2, y, pz + nz * s * w / 2], [px + nx * s * w / 2, 3.0, pz + nz * s * w / 2], 0.01, "acero_brillo", "cano", cuadrada=True) for s in (-1, 1)]
def cable_colgado(M, x0, z0, x1, z1, y=2.95, baja=0.35, d=0.014):
    P = [[x0 + (x1 - x0) * t / 6, y - baja * (1 - ((t - 3) / 3) ** 2), z0 + (z1 - z0) * t / 6] for t in range(7)]; [M.seg(P[t], P[t + 1], d, "cable", "cano", cuadrada=True) for t in range(6)]
def papeles(M, x, z, y=0, n=5, r_=0.7, kk=(1, 2, 3, 5, 6)):
    r = M.rnd
    for _ in range(n): a = r.uniform(0, 6.28); q = r_ * math.sqrt(r.random()); M.dib("papel_%d" % r.choice(kk), x + math.cos(a) * q, z + math.sin(a) * q, y + 0.004 + 0.001 * _, r.uniform(0, 360), cara="t", tag="piso_pintado")
def billetes(M, x, z, y=0, n=6, r_=0.6):
    r = M.rnd
    for _ in range(n): a = r.uniform(0, 6.28); q = r_ * math.sqrt(r.random()); M.caja(x + math.cos(a) * q, z + math.sin(a) * q, y + 0.003, 0.155, 0.004 if r.random() < 0.7 else 0.028, 0.07, "billete", False, r.uniform(0, 360), "papel")
def diario(M, x, z, y=0, rot=0): M.dib("diario_%d" % M.rnd.randint(1, 2), x, z, y + 0.004, rot, cara="t", tag="piso_pintado")
def felpudo(M, x, z, rot=0, k=1): M.caja(x, z, 0.002, 1.1, 0.012, 0.6, "goma", False, rot, "piso_pintado"); M.dib("felpudo_%d" % k, x, z, 0.012, rot, cara="t", tag="piso_pintado")
def zapatos(M, x, z, y=0, rot=0, m="cuero"): return M.mueble([q for a in (-0.07, 0.07) for q in (E(a, 0.05, 0, 0.1, 0.08, 0.2, m, r3=[0, 0]), B(a, -0.05, 0.01, 0.085, 0.09, 0.12, m), B(a, -0.01, 0, 0.1, 0.02, 0.28, "metal_negro"))], x, z, y, rot, False, "papel")
def ropa_tirada(M, x, z, y=0, rot=0, m="ropa_b"): return M.mueble([E(0, 0, -0.02, 0.6, 0.09, 0.34, m, rot=20), E(0.18, 0.1, -0.02, 0.4, 0.11, 0.26, m, rot=-30)], x, z, y, rot, False, "papel")
def botella_tirada(M, x, z, y=0, rot=0, m="vidrio_verde"): M.torno(x, z, y + 0.04, [[0.0, 0], [0.038, 0], [0.038, 0.18], [0.013, 0.23], [0.014, 0.3], [0, 0.3]], m, "x", 10, "papel", giro=rot)
def charco(M, x, z, m="sangre_seca", n=5, r_=0.4):
    r = M.rnd
    for k in range(n): a = r.uniform(0, 6.28); q = r_ * r.random(); d = r.uniform(0.08, 0.5) * (1 if k else 1.4); M.P("cyl", x + math.cos(a) * q, z + math.sin(a) * q, 0.002 + 0.0006 * k, d, 0.003, d * r.uniform(0.6, 1), m, False, r.uniform(0, 180), "piso_pintado")
def pelota(M, x, z, y=0, m="piel_pelota", d=0.24): return M.mueble([E(0, 0, 0, d, d, d, m)], x, z, y, 0, False, "papel")

def _anota(f):
    """Deja escrito en el mapa qué mueble se puso y dónde (lo usa vestir.basicos para controlar que no falte lo básico)."""
    import functools
    @functools.wraps(f)
    def g(M, x, z, *a, **k): M.__dict__.setdefault("hechos", []).append((f.__name__, x, z)); return f(M, x, z, *a, **k)
    return g

import inspect as _i
for _n, _f in list(globals().items()):
    if _i.isfunction(_f) and _f.__module__ == __name__ and list(_i.signature(_f).parameters)[:3] == ["M", "x", "z"]: globals()[_n] = _anota(_f)
