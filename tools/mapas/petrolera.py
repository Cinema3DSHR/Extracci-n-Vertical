"""PLATAFORMA TIFÓN (estación petrolera en el mar, atardecer naranja). 52 × 34 m, tres niveles, simétrica girando 180°. Rutas de base a base:
  CUBIERTA NORTE Y SUR (y 0): entre separadores y caños de un lado, playa de tubos y grúa del otro (cada equipo tiene «su» carril fuerte).
  SALA DE BOMBAS (y 0): el corazón, cerrado, debajo de la torre.
  ARRIBA (y 4): terraza del módulo → pasarela → piso de perforación, al pie de la torre.
  ABAJO (y −4): cubierta inferior de rejilla, sobre el mar.
Uso: python3 petrolera.py && python3 validar.py petrolera"""
from kit import Mapa
import piezas as Z
import math
M = Mapa("petrolera", "PLATAFORMA TIFÓN", [-28, -19, 56, 38], {"INF": -4.0, "CUB": 0.0, "ALTA": 4.0}, 3.9, semilla=12, ppm=70)
def g(s, r): return r if s > 0 else (r + 180) % 360
OP = {"n": "s", "s": "n", "e": "o", "o": "e"}
def D(s, l): return l if s > 0 else OP[l]
def Q(s, x0, z0, x1, z1): a = sorted((x0 * s, x1 * s)); b = sorted((z0 * s, z1 * s)); return a[0], b[0], a[1], b[1]
CUB = "cubierta_verde"; IN = ("friso_azul", 1.1, "pared_lab"); EXT = "chapa_blanca"

# ================================================================= CUBIERTA PRINCIPAL (y 0): rectángulos que dejan los dos huecos de escalera
HX0, HX1, HZ0, HZ1 = -18.6, -12.4, 2.4, 3.9
for s in (1, -1):      # el módulo de vivienda trae su propio piso: acá se deja el hueco (dos pisos a la misma altura salen negros)
    for q in ((-26, 3.9, 15, 17), (15, 3.9, 26, 6), (15, 16, 26, 17), (25, 6, 26, 16)): M.piso(*(v * s for v in q), 0, CUB, "Cubierta principal", 0.3, "acero_estructura")
    M.caja(20 * s, 11 * s, -0.31, 10, 0.29, 10, "acero_estructura", False, 0, "losa")
M.piso(-26, -2.4, 26, 2.4, 0, CUB, "Cubierta principal", 0.3, "acero_estructura")
for s in (1, -1):
    M.piso(*Q(s, -26, 2.4, HX0, 3.9), 0, CUB, "", 0.3, "acero_estructura"); M.piso(*Q(s, HX1, 2.4, 26, 3.9), 0, CUB, "", 0.3, "acero_estructura")
    # hueco y escalera a la cubierta inferior
    x0, z0, x1, z1 = Q(s, HX0, HZ0, HX1, HZ1); M.escalera(x0, z0 + 0.03, x1, z1 - 0.03, -4, 0, D(s, "o"), "metal", n="Escalera a la cubierta inferior")
    for z in (HZ0 - 0.03, HZ1 + 0.03): M.baranda(HX0 * s, z * s, HX1 * s, z * s, 0)
    M.baranda((HX1 + 0.03) * s, HZ0 * s, (HX1 + 0.03) * s, HZ1 * s, 0)
    M.franja((HX0 - 0.35) * s, HZ0 * s, (HX0 - 0.05) * s, HZ1 * s, 0)
    # borde de la plataforma
    M.baranda(-25.9 * s, 16.9 * s, 25.9 * s, 16.9 * s, 0); M.baranda(-25.9 * s, -16.9 * s, -25.9 * s, 16.9 * s, 0)
    M.caja(0, 17.0 * s, -0.75, 52, 0.75, 0.2, "acero_estructura", False, 0, "estructura"); M.caja(26.0 * s, 0, -0.75, 0.2, 0.75, 34, "acero_estructura", False, 0, "estructura")

A1 = [("Explanada", -26, -5.6, -15, 17), ("Carril del módulo", -15, -17, -7.2, -7.2), ("Playa de tubos", -15, 7.2, -7.2, 17), ("Frente de bombas", -15, -7.2, -7.2, 7.2)]
for s, o in ((1, "oeste"), (-1, "este")):
    for (n, a, b, c, d) in A1: M.ambiente(n + " " + o, *Q(s, a, b, c, d), 0, ext=True, alto=4.0 if "módulo" in n or "Frente" in n else 9, partir=(1, 2) if n == "Explanada" else None)
    M.ambiente("Carril " + ("sur" if s > 0 else "norte"), *Q(s, -7.2, 7.2, 7.2, 17), 0, ext=True, alto=9, partir=(2, 1))

# ================================================================= CENTRO: sala de bombas (y 0) y piso de perforación (y 4)
hu = {}
for l, c in (("o", -3.8), ("e", 3.8)): hu[l] = [(c, 1.9, 2.4, "puerta")]
hu["n"] = [(-4.2, 1.9, 2.4, "puerta"), (1.6, 2.6, 2.1, "ventana", 1.0)]; hu["s"] = [(4.2, 1.9, 2.4, "puerta"), (-1.6, 2.6, 2.1, "ventana", 1.0)]
M.recinto(-7, -7, 7, 7, 0, 3.6, ("chapa_verde", 1.1, "chapa_gris"), "chapa_gris", 0.2, hu, None); M.ambiente("Sala de bombas", -7.2, -7.2, 7.2, 7.2, 0, alto=3.9, partir=(2, 2))
M.piso(-7.1, -7.1, 7.1, 7.1, 4, "chapa_antideslizante", "Piso de perforación", 0.35, "acero_estructura"); M.ambiente("Piso de perforación", -7.2, -7.2, 7.2, 7.2, 4, alto=6, ext=True, partir=(2, 2))
# preventor (BOP) y conductores en el medio de la sala; mesa rotary arriba
M.mueble([Z.B(0, 0, 0, 2.4, 0.25, 2.4, "acero_estructura"), Z.T_(0, 0, 0.25, [[0.7, 0], [0.7, 0.3], [0.45, 0.32], [0.45, 0.6], [0.75, 0.62], [0.75, 1.0], [0.45, 1.02], [0.45, 1.3], [0.75, 1.32], [0.75, 1.75], [0.4, 1.8], [0.34, 2.2], [0.5, 2.22], [0.5, 2.45], [0.3, 2.5], [0.3, 3.4]], "caño_rojo", "y", 24), Z.B(0, 0, 0.95, 2.5, 0.34, 0.5, "caño_rojo"), Z.B(0, 0, 1.65, 0.5, 0.34, 2.5, "caño_rojo"), Z.INV(0, 0, 0, 2.2, 3.5, 2.2)], 0, 0, 0, 0, True, "preventor")
for a in range(4): M.franja(*[(-1.7, -1.7, 1.7, -1.55), (-1.7, 1.55, 1.7, 1.7), (-1.7, -1.7, -1.55, 1.7), (1.55, -1.7, 1.7, 1.7)][a], 0)
for s in (1, -1):
    Z.bomba_lodo(M, -3.6 * s, -3.4 * s, 0, 90 if s > 0 else 270); Z.tableros(M, 4.3 * s, -6.55 * s, 0, 3, g(s, 0)); M.modelo("tool_cart", -6.35 * s, 6.3 * s, 0, g(s, 180))
    M.tubo_luz(-3.4 * s, 0.6 * s, 3.4, 2.0, "z", 55); M.tubo_luz(3.4 * s, 4.6 * s, 3.4, 2.0, "x", 45); Z.pasarela_canos(M, -6.6 * s, 6.6 * s, -6.5 * s, 3.05, 3, d=0.18); M.cajon(-1.2 * s, 5.2 * s, 0, 1.2, 1.1, 1.0)
    # torre: patas, travesaños (se afina) — se ve de todo el mapa
M.torno(0, 0, 4.0, [[1.05, 0], [1.05, 0.12], [0.5, 0.14], [0.5, 0.22], [0, 0.22]], "acero_brillo", "y", 26, "torre_perf"); M.seg([0, 4.2, 0], [0, 25, 0], 0.16, "acero_brillo", "torre_perf"); M.bloque(0, 0, 4, 0.5, 5, 0.5, tag="columna", metal=True)
H = 27.0; nn = 9; e4 = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
def pata(t, e): r = 4.4 * (1 - 0.76 * t); return [e[0] * r, 4 + H * t, e[1] * r]
for k in range(nn):
    t0, t1 = k / nn, (k + 1) / nn
    for i in range(4):
        a, b = e4[i], e4[(i + 1) % 4]; M.seg(pata(t0, a), pata(t1, a), 0.26 - 0.1 * t0, "pintura_roja" if k % 2 else "pintura_blanca", "torre_perf", True); M.seg(pata(t1, a), pata(t1, b), 0.12, "pintura_blanca", "torre_perf", True)
        if k: M.seg(pata(t0, a), pata(t1, b), 0.08, "pintura_blanca", "torre_perf", True); M.seg(pata(t0, b), pata(t1, a), 0.08, "pintura_blanca", "torre_perf", True)
for e in e4: M.bloque(e[0] * 4.35, e[1] * 4.35, 4, 0.34, 4, 0.34, tag="columna", metal=True)
M.caja(0, 0, 31, 2.6, 0.9, 2.6, "acero_estructura", False, 0, "torre_perf"); M.caja(0, 0, 14.5, 1.1, 2.2, 0.8, "amarillo_grua", False, 0, "torre_perf"); M.P("sph", 0, 0, 32.0, 0.5, 0.5, 0.5, "led_rojo", False, 0, "torre_perf")
M.caja(1.3, 0, 21.0, 1.6, 0.1, 2.2, "chapa_antideslizante", False, 0, "torre_perf")
for s in (1, -1):
    # barandas del piso de perforación (con las tres bocas: pasarela, escalera y descanso)
    for (a, b, c, d) in ((-7.05, -5.5, -7.05, -2.3), (-7.05, -0.65, -7.05, 7.05), (-7.05, 7.05, 7.05, 7.05)): M.baranda(a * s, b * s, c * s, d * s, 4)
    # escalera desde la cubierta (pegada a la sala)
    x0, z0, x1, z1 = Q(s, -8.75, -0.7, -7.2, 5.5); M.escalera(x0, z0, x1, z1, 0, 4, D(s, "n"), "metal", n="Escalera de la torre", barandas="ambas")
    M.piso(*Q(s, -8.75, -2.25, -7.1, -0.7), 4, "rejilla_piso", "Descanso", 0.12, "acero_estructura"); M.baranda(-8.72 * s, -0.7 * s, -8.72 * s, -2.22 * s, 4); M.baranda(-8.72 * s, -2.22 * s, -7.1 * s, -2.22 * s, 4); M.columna(-8.6 * s, -2.1 * s, 0, 3.88, 0.16)
    # cabina del perforador (doghouse) 3,6 × 2,6 m: puerta y ventana
    x0, z0, x1, z1 = Q(s, 2.9, 4.0, 6.7, 6.8); M.recinto(x0, z0, x1, z1, 4, 2.6, IN, EXT, 0.14, {D(s, "o"): [(5.4 * s, 1.3, 2.15, "puerta")], D(s, "n"): [(4.9 * s, 1.9, 2.0, "ventana", 1.0)]}); M.techo(x0 - 0.1, z0 - 0.1, x1 + 0.1, z1 + 0.1, 6.6, "cielorraso", 0.14, "chapa_blanca", solid=True)
    Z.consola(M, 5.9 * s, 5.5 * s, 4, 1.9, g(s, 90), 2); M.tubo_luz(4.8 * s, 5.4 * s, 6.5, 1.2, "x", 34)
    M.cajon(-2.6 * s, 2.2 * s, 4, 1.2, 1.1, 1.0); Z.pila_tubos(M, 0.8 * s, -5.7 * s, 4, 3.2, 3, 5, 0.2, 0)
    # ================================================================= MÓDULO HABITACIONAL (10 × 10 m) y terraza
    P = M.planta(y=0, h=3.5, rooms=[("Comedor", *Q(s, -25, -11, -15, -6), "baldosa_clara", "sala"), ("Camarotes", *Q(s, -25, -16, -15, -11), "vinilico_azul", "sala")], estilos={"sala": IN}, ext=EXT, losa=0, techo=False)
    P.puerta(-16.6 * s, -6 * s, 1.6); P.puerta(-15 * s, -8.5 * s, 1.6); P.puerta(-18.0 * s, -11 * s, 1.5); P.puerta(-15 * s, -13.6 * s, 1.6); P.ventana(-23.6 * s, -6 * s, 1.6); P.ventana(-21 * s, -16 * s, 2.0, "vidrio"); P.ventana(-25 * s, -8.5 * s, 1.8, "vidrio")
    P.armar(ambientes=False); o = "oeste" if s > 0 else "este"; M.ambiente("Comedor " + o, *Q(s, -26, -11, -15, -5.6), 0); M.ambiente("Camarotes " + o, *Q(s, -26, -17, -15, -11), 0)
    x0, z0, x1, z1 = Q(s, -25.15, -16.15, -14.85, -5.85); M.techo(x0, z0, x1, z1, 3.5, "cielorraso", 0.12); M.piso(x0, z0, x1, z1, 4, "chapa_piso", "Terraza " + o, 0.3, "acero_estructura"); M.ambiente("Terraza " + o, *Q(s, -26, -17, -14.8, -4.4), 4, ext=True, alto=6)
    M.modelo("dining_table", -21.4 * s, -8.6 * s, 0, g(s, 90)); M.modelo("dining_table", -18.2 * s, -8.6 * s, 0, g(s, 90)); M.modelo("electric_stove", -24.4 * s, -10.4 * s, 0, g(s, 0)); M.modelo("vintage_microwave", -23.2 * s, -10.5 * s, 0.9, g(s, 0), solid=False) if False else None
    for dx in (-1.0, 1.0): M.modelo("plastic_monobloc_chair_01", (-21.4 + dx) * s, -9.0 * s, 0, g(s, 90 if dx < 0 else -90), solid=False)
    for x in (-23.9, -21.4): M.modelo("old_bed_frame", x * s, -14.8 * s, 0, g(s, 0)); M.mueble([Z.B(0, 0, 0, 0.05, 0.5, 0.05, "metal_negro"), Z.B(0, 0, 0.5, 0.8, 0.14, 1.86, "sabana"), Z.B(0, 0.28, 0.64, 0.82, 0.02, 1.3, "tela_azul"), Z.B(0, -0.72, 0.64, 0.56, 0.1, 0.34, "sabana")], x * s, -14.8 * s, 0, g(s, 0), False, "cama")
    M.modelo("drawer_cabinet", -15.9 * s, -15.6 * s, 0, g(s, 0)); M.mueble([Z.B((k - 1) * 0.45, 0, 0, 0.44, 1.9, 0.5, "chapa_azul") for k in range(3)] + [Z.INV(0, 0, 0, 1.35, 1.9, 0.5)], -23.6 * s, -11.42 * s, 0, g(s, 180), False, "armario"); M.modelo("life_jacket", -16.4 * s, -11.14 * s, 1.0, g(s, 0), solid=False, colgado=True)
    M.tubo_luz(-22.4 * s, -8.4 * s, 3.4, 1.8, "x", 46); M.tubo_luz(-17.4 * s, -8.4 * s, 3.4, 1.8, "x", 46); M.tubo_luz(-20.0 * s, -13.6 * s, 3.4, 1.8, "x", 46)
    M.cartel("MÓDULO " + ("A" if s > 0 else "B"), -16.6 * s, -5.85 * s, 2.55, g(s, 0), 1.9, 0.4, "cartel_azul", "PLATAFORMA TIFÓN")
    # terraza: barandas, helipuerto pintado (A) o antenas (B), parapetos
    for (a, b, c, d) in ((-25.1, -16.1, -14.9, -16.1), (-25.1, -16.1, -25.1, -5.9), (-14.9, -16.1, -14.9, -7.12), (-25.1, -5.9, -17.8 + 0.0, -5.9)): M.baranda(a * s, b * s, c * s, d * s, 4)
    if s > 0: M.pintado("H", -20, -11.4, 4, 3.4, 3.6, 0, "pintura_blanca"); [M.seg([-20 + math.cos(k * math.pi / 12) * 3.6, 4.004, -11.4 + math.sin(k * math.pi / 12) * 3.6], [-20 + math.cos((k + 1) * math.pi / 12) * 3.6, 4.004, -11.4 + math.sin((k + 1) * math.pi / 12) * 3.6], 0.012, "pintura_amarilla", "piso_pintado") for k in range(24)]
    else: Z.antena(M, 24.2, 15.2, 4, 6.0); M.bloque(24.2, 15.2, 4, 0.6, 4, 0.6, tag="columna")
    M.bolsas(-18.0 * s, -8.6 * s, 4, 2.0, 0.95, 0); M.cajon(-23.4 * s, -13.6 * s, 4, 1.2, 1.1, 1.1); M.modelo("exterior_aircon_unit", -20.4 * s, -15.3 * s, 4, g(s, 0), cubierta=True)
    # escalera de la base a la terraza (pegada a la pared sur del módulo)
    x0, z0, x1, z1 = Q(s, -24.0, -5.8, -17.8, -4.4); M.escalera(x0, z0, x1, z1, 0, 4, D(s, "e"), "metal", n="Escalera del módulo", barandas="der")
    M.piso(*Q(s, -17.8, -5.85, -14.85, -4.4), 4, "rejilla_piso", "Descanso", 0.12, "acero_estructura"); M.baranda(-17.8 * s, -4.43 * s, -14.88 * s, -4.43 * s, 4); M.baranda(-14.88 * s, -4.43 * s, -14.88 * s, -5.5 * s, 4); M.columna(-15.0 * s, -4.55 * s, 0, 3.88, 0.14); M.columna(-17.7 * s, -4.5 * s, 0, 3.88, 0.14)
    # pasarela alta: terraza → piso de perforación
    M.piso(*Q(s, -14.85, -7.1, -7.1, -5.5), 4, "rejilla_piso", "Pasarela alta", 0.12, "acero_estructura"); M.baranda(-14.85 * s, -5.52 * s, -7.1 * s, -5.52 * s, 4); M.baranda(-14.85 * s, -7.08 * s, -7.1 * s, -7.08 * s, 4)
    for z in (-6.95, -5.65): M.viga([-14.85 * s, 3.5, z * s], [-7.1 * s, 3.5, z * s], 0.36, 0.18, "amarillo_grua")
    # ================================================================= CARRIL FUERTE: separadores y caños (del lado del módulo)
    Z.tanque_acostado(M, -10.4 * s, -13.2 * s, 0, 5.2, 1.7, 0, "chapa_blanca", texto="SEPARADOR V-10" + ("1" if s > 0 else "2")); Z.tanque_acostado(M, -3.4 * s, -12.6 * s, 0, 4.2, 1.6, 0, "chapa_crema", texto="GAS H₂S")
    Z.tanque_parado(M, 1.6 * s, -13.4 * s, 0, 2.6, 4.2, "chapa_blanca", "FUEL"); Z.pasarela_canos(M, -14.4 * s, 12 * s, -16.2 * s, 2.7, 4, d=0.24, soporte=0.0)
    M.cajon(-11.4 * s, -9.6 * s, 0, 1.2, 1.1, 1.2); M.cajon(-6.6 * s, -10.4 * s, 0, 1.3, 1.1, 1.1); M.tambores(-14.0 * s, -15.7 * s, 0, 2); M.barrera(-2.0 * s, -9.6 * s, 0, 90, 1.8); M.modelo("portable_generator", 4.4 * s, -15.6 * s, 0, 0, cubierta=True)
    # ================================================================= PLAYA DE TUBOS y grúa (del otro lado)
    M.contenedor(-11.6 * s, 10.2 * s, 0, 0 if s > 0 else 180, "cont_naranja" if s > 0 else "cont_azul", abre="ab", marca="TIFÓN OFFSHORE"); Z.pila_tubos(M, -10.4 * s, 14.2 * s, 0, 6.0, 4, 7, 0.2, 0); Z.grua_pedestal(M, -16.6 * s, 14.4 * s, 0, 7.5, 118 if s > 0 else 298, 17, 9)
    M.palet(-4.6 * s, 10.2 * s, 0, 1.1, 90); M.cajon(-5.9 * s, 13.8 * s, 0, 1.3, 1.9, 1.3); M.cajon(-5.9 * s, 12.5 * s, 0, 1.2, 1.1, 1.2)
    # base: contenedor chico, barreras y cajas para salir cubierto
    M.barrera(-19.6 * s, 7.4 * s, 0, 90, 2.0); M.barrera(-19.6 * s, -1.6 * s, 0, 90, 2.0); M.palet(-22.2 * s, 12.6 * s, 0, 1.1, 0); M.cajon(-22.4 * s, 14.4 * s, 0, 1.3, 1.1, 1.2); M.modelo("small_lpg_tank", -25.2 * s, 9.0 * s, 0, 0, col="cyl"); M.modelo("lifebuoy", -25.8 * s, 1.0 * s, 0.45, 90, solid=False, colgado=True)
    M.barrera(-10.9 * s, 1.0 * s, 0, 90, 2.0); M.bolsas(-10.8 * s, -3.8 * s, 0, 1.8, 0.95, 90)
    Z.bote_salvavidas(M, -28.4 * s, 9.0 * s, -0.6, g(s, 90), esc="esc"); Z.bote_salvavidas(M, -28.4 * s, 1.2 * s, -0.6, g(s, 90), esc="esc")
    for (x, z) in ((-25.4, 16.4), (-14.9, 16.4)): M.farola(x * s, z * s, 0, 5.4, (0.9 * s, 0), 190, (1.0, 0.82, 0.6), 14)
    M.aplique(-7.22 * s, 5.6 * s, 2.5, g(s, 90), 16); M.aplique(-14.8 * s, -10.4 * s, 2.6, g(s, -90), 16); M.farola(-6.2 * s, -16.7 * s, 0, 5.4, (0, 0.9 * s), 190, (1.0, 0.82, 0.6), 14)

# ================================================================= CUBIERTA INFERIOR (y −4): rejilla sobre el mar
M.piso(-19.9 + 7.5, -7, 12.4, 7, -4, "rejilla_piso", "Cubierta inferior", 0.2, "acero_estructura"); M.ambiente("Cubierta inferior oeste", -13.9, -7.2, 0, 7.2, -4, partir=(1, 1)); M.ambiente("Cubierta inferior este", 0, -7.2, 13.9, 7.2, -4, partir=(1, 1))
for s in (1, -1):
    M.piso(*Q(s, -13.9, -7, -12.4, 2.4), -4, "rejilla_piso", "", 0.2, "acero_estructura"); M.piso(*Q(s, -13.9, 3.9, -12.4, 7), -4, "rejilla_piso", "", 0.2, "acero_estructura") ; 
    for (a, b, c, d) in ((-13.85, -6.95, 13.85, -6.95), (-13.85, -6.95, -13.85, 2.4), (-13.85, 3.9, -13.85, 6.95), (-13.85, 2.42, -12.4, 2.42), (-13.85, 3.88, -12.4, 3.88)): M.baranda(a * s, b * s, c * s, d * s, -4)
    for (x, z, d) in ((-7.4, -2.6, 1.0), (-4.2, 3.0, 0.8), (-9.6, 4.6, 0.7), (-1.2, -4.6, 0.8)): M.cil(x * s, z * s, -14.5, d, 14.3, "caño_amarillo" if d > 0.9 else "chapa_gris", False, "riser"); M.bloque(x * s, z * s, -4, d * 0.9, 3.7, d * 0.9, tag="columna", metal=True); M.torno(x * s, z * s, -3.2, [[d / 2, 0], [d / 2 + 0.12, 0], [d / 2 + 0.12, 0.16], [d / 2, 0.16]], "acero_estructura", "y", 20, "riser")
    Z.tanque_acostado(M, -9.4 * s, -5.6 * s, -4, 3.6, 1.2, 0, "chapa_gris", 0.4, "SLOP"); M.cajon(-10.9 * s, 0.6 * s, -4, 1.2, 1.1, 1.1); M.cajon(-5.6 * s, 0.4 * s, -4, 1.1, 1.1, 1.1); Z.bomba_lodo(M, -2.6 * s, 0.9 * s, -4, 90, "chapa_verde") if s > 0 else Z.bomba_lodo(M, 2.6, -0.9, -4, 270, "chapa_verde")
    Z.pasarela_canos(M, -13.4 * s, 13.4 * s, 5.9 * s, -0.95, 4, ("caño_amarillo", "caño_gris", "caño_verde", "caño_rojo"), 0.26); M.modelo("steel_frame_shelves_01", -6.2 * s, 6.4 * s, -4, g(s, 180)); 
    for x in (-10.5, -5.0): M.tubo_luz(x * s, -1.0 * s, -0.55, 1.6, "x", 36, (1.0, 0.86, 0.66))
    M.aplique(-12.9 * s, 6.98 * s, -1.6, g(s, 180), 16)
    # vigas del fondo, patas y riostras
    for x in (-20, -10, 0): M.viga([x * s, -0.95, -17], [x * s, -0.95, 17], 0.62, 0.3)
    for z in (-15, 15):
        M.cil(-21 * s, z, -16, 2.6, 15.1, "amarillo_grua", False, "pata"); 
        for (a, b) in (((-21 * s, -3, z), (0, -13, z)), ((-21 * s, -13, z), (0, -3, z))): M.seg(a, b, 0.8, "amarillo_grua", "pata")
    M.seg([-21 * s, -3, -15], [-21 * s, -13, 15], 0.7, "amarillo_grua", "pata"); M.seg([-21 * s, -13, -15], [-21 * s, -3, 15], 0.7, "amarillo_grua", "pata")
    for q in (-6, 6): M.seg([-13.6 * s, -0.8, q], [-13.6 * s, -4.1, q], 0.16, "acero_estructura", "estructura", True)

# ================================================================= quemador (la llama la dibuja el juego), barco lejano y mar
M.reticulado([25.5, -0.4, -16.5], [47, 9.5, -31], 1.3, 0.12, "acero_estructura", 1.7, "quemador"); M.seg([25.5, 0.3, -16.5], [47.6, 10.6, -31.4], 0.24, "caño_gris", "quemador"); M.torno(47.8, -31.5, 10.4, [[0.14, 0], [0.34, 0.5], [0.4, 0.9], [0.34, 0.92], [0.12, 0.4]], "metal_negro", "y", 16, "quemador")
M.partes.append({"s": "box", "c": [0, 0], "y0": -14.05, "t": [500, 0.05, 500], "rot": 0, "m": "agua", "solid": False, "tag": "agua", "esc": "esc"})
M.luz("foco", 48.2, -31.8, 13.5, 9000, [1.0, 0.52, 0.18], 60, radio=1.0)
for (x, z, r) in ((-95, -60, 20), (80, 110, 160)):                       # petroleros en el horizonte
    c, s_ = math.cos(math.radians(r)), math.sin(math.radians(r)); M.caja(x, z, -14, 46, 5.5, 8, "casco_negro", False, r, "lejos", esc="esc"); M.caja(x - 17 * c, z - 17 * s_, -8.5, 8, 9, 7, "chapa_blanca", False, r, "lejos", esc="esc"); M.caja(x + 4 * c, z + 4 * s_, -8.5, 28, 1.2, 6, "casco_rojo", False, r, "lejos", esc="esc")

# ================================================================= JUEGO
for s, t in ((1, "A"), (-1, "B")): M.equipo(t, 90 if s > 0 else 270, 0, [(-23.6 * s, 4.6 * s), (-23.6 * s, 2.4 * s), (-21.4 * s, 0.6 * s), (-23.6 * s, 7.0 * s), (-21.6 * s, 9.4 * s), (-24.2 * s, -0.8 * s), (-24.0 * s, 10.8 * s), (-21.2 * s, 5.4 * s)])
M.objetivo("A", "Playa de tubos", -14.6, 11.6, -7.6, 13.2, 0); M.captura[-1]["rect"] = [-14.8, 8.2, -7.4, 13.3]; M.objetivo("B", "Sala de bombas", -6.8, -6.8, 6.8, 6.8, 0); M.objetivo("C", "Muelle de carga", 7.4, -13.3, 14.8, -8.2, 0)
M.objetivo("D", "Piso de perforación", -6.8, -6.8, 6.8, 6.8, 4); M.objetivo("E", "Cubierta inferior", -5, -6, 5, 6, -4)
M.bomba("A", 6.0, 0.4, 0); M.bomba("B", 3.0, -3.0, 4)
M.aparicion((-23.6, 4.6, 0), (23.6, -4.6, 0), (-19, -13.2, 4), (19, 13.2, 4), (-7.0, -12.4, 0), (7.0, 12.4, 0), (-12.4, -3.0, -4), (12.4, 3.0, -4), (0, -8.6, 0), (0, 8.6, 0), (-19.8, -12.6, 0), (19.8, 12.6, 0), (-5.6, 1.6, 4), (5.6, -1.6, 4), (-9.6, 16.0, 0), (9.6, -16.0, 0))
# cerrada de verdad por los cuatro costados: la explanada, las dos puertas del módulo y el paso junto a la baranda (0.99.9: por ahí se salía caminando). A la cubierta
# inferior (E) no se llega: sus dos escaleras arrancan afuera
M.tamano("chico", "Sólo la torre", [(-14.9, 0, 0, 14.0, 3, "v"), (14.9, 0, 0, 14.0, 3, "v")] + [(x * s, z * s, 0, w, h, "v") for s in (1, -1) for (x, z, w, h) in ((-14.9, 11.95, 9.9, 3), (-15, -13.6, 1.6, 2.3), (-15, -8.5, 1.6, 2.3), (-15, -16.45, 0.94, 3))],
         [-15, -17, 15, 17], 6, ["A", "B", "C", "D"])
M.extra = {"centro": "B", "rutas_min": 4, "jugadores": [4, 12], "cielo": {"hdri": "belfast_sunset_puresky", "fuerza": 1.1, "azimut": 250, "tope": 6.0, "tinte": [1.16, 0.95, 0.80]}, "sol": {"az": 236, "alt": 13, "e": 9.0, "color": [1.0, 0.64, 0.38], "tam": 1.5}, "agua_color": [0.06, 0.16, 0.20], "expo": 0.4, "luz_k": 3.2, "relleno": 0.16,
           "tema": "Plataforma en el mar", "lema": "Tres alturas sobre el mar: la torre manda, la rejilla de abajo sorprende.", "luz_personaje": {"sol": [1.12, 0.88, 0.68], "sombra": [0.58, 0.54, 0.62]}, "sonido": "mar",
           "agua": [{"tipo": "mar", "rect": [-260, -260, 260, 260], "y": -14.0}], "llama": [48.2, 11.3, -31.8], "patas": [[-21, -15], [21, -15], [-21, 15], [21, 15]]}
M.zona("esc", [-260, -260, 260, 260], -20, 60, 40, "lejos")
M.foto("portada", [-34, 9.5, 27], [2, 4.5, -2], 24); M.foto("cubierta", [-23.5, 1.75, 6.4], [-6, 2.2, 1], 16); M.foto("bombas", [-6.2, 1.75, 5.2], [2, 1.2, -2.4], 14); M.foto("torre", [-6.4, 5.75, 6.2], [3, 5.4, -2], 15); M.foto("inferior", [-12.6, -2.3, -4.6], [2, -3.0, 2.0], 15)
M.foto("comedor", [-24.3, 1.7, -6.8], [-16, 1.2, -9.8], 14); M.foto("terraza", [-24.4, 5.8, -15.2], [-6, 4.6, -4], 17); M.foto("carril", [-14.2, 1.75, -8.4], [2, 1.6, -13], 15); M.foto("aerea", [38, 26, 34], [0, 0, 0], 26)
M.guardar()
