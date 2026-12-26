"""MERIDIANO · ESTACIONAMIENTO (nivel −1), dos mitades de 30 × 26 m. Fila contra el norte, calle, fila del medio, calle y una franja de locales al sur.
Las plazas VACÍAS son a propósito: en ellas el juego esconde los autos para escapar (de 1 a 3 por partida, tools/mapas/autos_escape.py). La salida es la rampa del este.
   python3 cochera.py [o | e]   → assets/mapas/nf_m_cochera_o|e/mapa.json"""
import math, random, sys
from mundo_kit import *
import vida as V
L1, L2, ZF, ZL = -4.6, 6.0, 8.5, 12.5              # ejes de las dos calles, frente y fondo de los locales
AUT = ["auto_gris", "auto_negro", "auto_blanco", "auto_rojo", "auto_azul", "auto_verde"]
def columna(M, x, z, let, m):
    M.columna(x, z, 0, ALTO, 0.5, "hormigon_claro"); M.caja(x, z, 0, 0.54, 1.1, 0.54, m, False, 0, "columna"); M.caja(x, z, 1.1, 0.545, 0.1, 0.545, "pintura_blanca", False, 0, "columna")
    for r, dx, dz in ((0, 0, 0.262), (180, 0, -0.262)): M.cartel(let, x + dx, z + dz, 1.72, r, 0.42, 0.42, "cartel_negro")
def tope(M, x, z): M.caja(x, z, 0, 1.7, 0.1, 0.16, "franja_peligro", False, 0, "tope")
def plaza(M, x, z, rot, n, z0, z1):
    """Líneas de una plaza de 2,6 m, número y tope."""
    for s in (-1, 1): M.caja(x + s * 1.3, (z0 + z1) / 2, 0.004, 0.1, 0.004, z1 - z0, "pintura_blanca", False, 0, "piso_pintado")
def nave(M, lado, norte, medio, est_m, letra):
    """Lo común a las dos mitades: filas de autos, líneas, columnas, caños y luces. norte/medio = {x: tipo | None (plaza vacía) | (tipo, rot)}; devuelve las plazas para los autos de escape."""
    r = M.rnd; k = r.randint(0, 5); plazas = []; num = 1 if lado < 0 else 31
    for fila, z, z0, z1 in ((norte, -9.95, -12.3, -7.7), (medio, 0.9, -1.5, 3.3)):
        for x, q in fila.items():
            plaza(M, x, z, 0, num, z0, z1); q = q if isinstance(q, tuple) else (q, 90 if fila is norte or r.random() < 0.5 else 270); t, rot = q
            if fila is norte: tope(M, x, -12.0); M.cartel(letra + "%02d" % num, x, -ZL + 0.115, 2.05, 0, 0.62, 0.26, "cartel_negro")
            if t is None: cx = {c - x for c, cz in COL[lado] if z0 - 0.5 < cz < z1 + 0.5 and abs(c - x) < 1.75}; plazas.append({"c": [round(x - sum((1.75 - abs(q)) * (1 if q > 0 else -1) for q in cx) if len(cx) else x, 2), 0, z], "r": rot, "n": letra + "%02d" % num}); M.pintado(letra + "%02d" % num, x, z, 0, 1.3, 0.7, 0)
            else: F.auto(M, x, z, 0, rot, AUT[k % 6], t); k += 1
            num += 1
    for x, z in COL[lado]: columna(M, x, z, letra, est_m)
    # flechas y nombres en el piso
    for x in (-8, 4): M.pintado("→", x, L1, 0, 1.5, 1.1, 0); M.pintado("→" if lado < 0 else "←", x, L2, 0, 1.5, 1.1, 0)
    M.pintado("SALIDA", -2, L2, 0, 2.6, 0.8, 0); M.pintado("LENTO", -2, L1, 0, 2.2, 0.8, 0)
    # techo: rociadores, conducto, bandeja de cables, extractor
    M.cano([(-14.2, 2.78, -7.2), (14.2, 2.78, -7.2)], 0.12, "caño_rojo"); M.cano([(-14.2, 2.78, 3.7), (14.2, 2.78, 3.7)], 0.12, "caño_rojo"); [M.cil(x, z, 2.66, 0.05, 0.1, "acero_brillo", False, "cano") for x in range(-12, 14, 4) for z in (-7.2, 3.7)]
    M.caja(0, -1.95, 2.62, 28.6, 0.3, 0.62, "chapa_gris", False, 0, "ducto"); [M.caja(x, -1.95, 2.6, 0.06, 0.34, 0.68, "acero_cepillado", False, 0, "ducto") for x in range(-12, 14, 3)]; [M.caja(x, -1.63, 2.68, 0.7, 0.18, 0.03, "metal_negro", False, 0, "ducto") for x in (-10.5, -4.5, 1.5, 7.5)]
    M.caja(0, 8.1, 2.74, 28.6, 0.07, 0.34, "rejilla_piso", False, 0, "cano"); [M.seg([-14.2, 2.83, 8.0 + q], [14.2, 2.83, 8.0 + q], 0.035, c, "cano") for q, c in ((0, "cable"), (0.08, "caño_azul"), (0.16, "cont_naranja"))]
    M.torno(-6.0 * lado, 1.0, 2.62, [[0, -0.62], [0.2, -0.62], [0.21, -0.55], [0.21, 0.55], [0.2, 0.62], [0, 0.62]], "chapa_crema", "x", 18, "ducto")
    for i, x in enumerate((-12.2, -6.4, -0.6, 5.2, 11.0)):
        M.tubo_luz(x, L1, 2.92, 1.6, "x", 62, NEU, on=i != (3 if lado < 0 else 1)); M.tubo_luz(x, L2, 2.92, 1.6, "x", 56, NEU, on=i != (1 if lado < 0 else 3))
    for x in (-9.0, 4.0): M.tubo_luz(x, -10.4, 2.92, 1.3, "x", 26, FRI, on=x < 0)
    for x in (-8.8, 8.8): M.tubo_luz(x, 1.0, 2.92, 1.3, "z", 24, NEU, on=x * lado > 0)
    M.cartel("← ASCENSORES" if lado > 0 else "ASCENSORES →", -12.0 if lado > 0 else 12.0, -ZL + 0.115, 2.62, 0, 2.2, 0.26, "cartel_verde"); M.caja(12.0 * -lado, -10.6, 0.004, 1.5, 0.004, 3.4, "pintura_amarilla", False, 0, "piso_pintado")
    for q in range(5): M.caja(12.0 * -lado, -7.2 + q * 1.0, 0.004, 1.9, 0.004, 0.46, "pintura_blanca", False, 0, "piso_pintado")        # cebra hasta la fila del medio
    return plazas
COL = {-1: [(-9.0, -7.9), (3.6, -7.9), (-7.5, -1.1), (-7.5, 2.9), (0, -1.1), (0, 2.9), (7.5, -1.1), (7.5, 2.9)], 1: [(-3.6, -7.9), (9.0, -7.9), (-7.5 + 0.7, -1.1), (-6.8, 2.9), (1.0, -1.1), (1.0, 2.9), (8.8, -1.1), (8.8, 2.9)]}
def tablero_llaves(M, x, z, y, rot):
    """Tablero de llaves de la garita: acá suele estar la que hace falta."""
    s = [Z.B(0, 0, 0, 0.9, 0.62, 0.05, "madera_oscura"), Z.B(0, 0.028, 0.03, 0.84, 0.56, 0.008, "tela_oscura")]
    for i in range(6):
        for j in range(3):
            s.append(Z.B(-0.34 + i * 0.136, 0.04, 0.44 - j * 0.17, 0.012, 0.012, 0.03, "acero_brillo"))
            if (i * 5 + j * 3) % 4: s += [Z.B(-0.34 + i * 0.136, 0.045, 0.375 - j * 0.17, 0.016, 0.06, 0.008, "acero_brillo"), Z.B(-0.34 + i * 0.136, 0.045, 0.335 - j * 0.17, 0.04, 0.05, 0.012, ["cont_rojo", "cont_azul", "cont_amarillo", "metal_negro"][(i + j) % 4])]
    M.mueble([dict(q, colgado=True) for q in s], x, z, y, rot, False, "cuadro"); M.botin("escritorio", x, z, y, rot, (0.9, 0.62, 0.2), arriba=True)
def cargador(M, x, z, rot):
    """Cargador de autos eléctricos."""
    M.mueble([Z.B(0, 0, 0, 0.42, 1.55, 0.28, "equipo_blanco"), Z.B(0, 0.145, 1.05, 0.26, 0.2, 0.012, "pantalla_verde"), Z.B(0, 0.145, 0.2, 0.3, 0.5, 0.012, "cont_verde"), Z.SG([0.2, 0.95, 0.12], [0.3, 0.35, 0.3], 0.035, "cable"), Z.SG([0.3, 0.35, 0.3], [0.22, 0.75, 0.16], 0.035, "cable"), Z.INV(0, 0, 0, 0.45, 1.55, 0.35)], x, z, 0, rot, True, "cargador")
def peaje(M, x, z, rot):
    """Máquina de pago: se revisa la plata."""
    M.mueble([Z.B(0, 0, 0, 0.75, 1.7, 0.55, "cont_amarillo"), Z.B(0, 0.28, 1.1, 0.42, 0.3, 0.012, "pantalla_on"), Z.B(0.1, 0.285, 0.86, 0.3, 0.1, 0.02, "metal_negro"), Z.B(0, 0.285, 0.5, 0.36, 0.16, 0.02, "acero_cepillado"), Z.B(0, 0, 1.7, 0.8, 0.28, 0.6, "metal_negro"), Z.INV(0, 0, 0, 0.75, 1.98, 0.55)], x, z, 0, rot, True, "maquina"); a = math.radians(rot)
    M.cartel("PAGUE ACÁ", x - math.sin(a) * 0.305, z + math.cos(a) * 0.305, 1.84, rot, 0.7, 0.2, "cartel_ambar"); M.botin("registradora", x, z, 0.4, rot, (0.7, 1.2, 0.5))

def oeste():
    M = sector("cochera_o", 210, "estacionamiento"); est = {"p": ("friso_azul", 1.1, "hormigon_claro"), "l": "azulejo", "g": ("friso_azul", 1.1, "pared_crema"), "b": "azulejo"}
    M.cielos = {"Estacionamiento oeste": "hormigon", "Lavadero": "hormigon"}
    P = M.planta_([("Estacionamiento oeste", -14.5, -ZL, 14.5, ZF, "hormigon_pulido", "p"), ("Lavadero", -4.5, ZF, 4.5, ZL, "hormigon_piso", "l"), ("Garita", 4.5, ZF, 9.0, ZL, "vinilico_gris", "g"), ("Baños", 9.0, ZF, 14.5, ZL, "baldosa_clara", "b")], est, ext="hormigon"); H = M.H
    P.abierto("Estacionamiento oeste", "Lavadero"); abrir(M); P.puerta(-13.1, ZF, 1.4, "paso", 2.4); M.pv(8.2, ZF, 1.0, "metal"); P.ventana(6.1, ZF, 2.4, "vidrio", 2.1, 1.0); M.pv(10.0, ZF, 1.0, "madera"); P.armar(); umbrales(M); boca_caja(M, -13.1, ZF)
    pz = nave(M, -1, {-12.9: None, -10.3: "sedan", -7.7: "suv", -5.2: "sedan", -0.3: "suv", 2.3: None, 4.9: "sedan", 7.5: "sedan"}, {-11.4: "sedan", -8.8: "suv", -6.2: "sedan", -3.6: (None, 90), 3.6: "sedan", 6.2: "suv", 8.8: (None, 90), 11.4: "sedan"}, "friso_azul", "A")
    # al medio: matafuegos, espejo y un control que quedó armado
    V.matafuego(M, 0.27, -1.1, 0.9, 270); V.matafuego(M, 7.77, 2.9, 0.9, 270); [V.cono(M, x, z) for x, z in ((-1.0, 4.4), (0.4, 5.0), (12.9, -2.0), (12.9, 3.0))]
    F.cajas(M, 1.7, 1.2, 0, 90, 3); M.cajon(-1.6, 0.6, 0, 1.1, 1.1, 0.9, 8)
    V.carrito(M, -13.7, -1.4, 0, 90); V.carrito(M, -13.7, -0.8, 0, 90); V.carrito(M, -13.7, 0.2, 0, 80); M.cartel("SUPERMERCADO", *H["Estacionamiento oeste"].pO(-1.3, 2.3), 2.4, 0.4, "cartel_verde"); M.cartel("SUBTE", -13.1, ZF - 0.1, 2.62, 180, 1.5, 0.3, "cartel_azul", "")
    M.cartel("ARCHIVO", -3.0, -ZL + 0.115, 2.5, 0, 1.2, 0.24, "cartel_azul"); V.contenedor_basura(M, 13.7, 0.6, 0, 90); peaje(M, 14.05, -8.6, 90)
    detalles(M, "Estacionamiento oeste", "A", "cartel_azul", [("evacuacion_1", -11.6, ZF - 0.11, 180, 0, 0), ("poster_2", -9.6, ZF - 0.11, 180, 1.1, 1.5), ("poster_5", -7.4, ZF - 0.11, 180, 1.1, 1.5), ("poster_7", 14.41, -11.0, 90, 1.1, 1.5)], [(-12.7, -9.6, 0.7), (2.5, -10.2, 0.8), (8.7, 0.4, 0.9), (-3.4, 1.3, 0.6), (5.0, -4.2, 0.5)], [(-14.39, -8.6, 270), (14.39, 1.0, 90), (-5.6, ZF - 0.1, 180)])
    M.cartel("SECTOR A", 14.385, 0.8, 1.85, 90, 2.6, 0.62, "cartel_azul", "NIVEL −1"); M.cartel("SECTOR A", -5.6 - 3.6, ZF - 0.115, 2.3, 180, 2.6, 0.4, "cartel_azul"); F.tacho(M, 0.55, 2.9); V.bolsas_basura(M, 13.6, 1.9, 0, 0); V.valija_parada(M, -4.6, 2.2, 0, 15, "cont_rojo"); F.cajas(M, 9.4, -2.1, 0, 10, 2)
    # lavadero: un auto a medio lavar, rodillos, hidrolavadora
    F.auto(M, 0.4, 10.6, 0, 0, "auto_azul", "sedan"); [M.mueble([Z.C(0, 0, 0.1, 0.62, 1.9, "cont_azul"), Z.C(0, 0, 0, 0.7, 0.1, "metal_negro"), Z.C(0, 0, 2.0, 0.1, 0.9, "acero_brillo"), Z.INV(0, 0, 0, 0.62, 2.0, 0.62)], x, 9.0 - 0.05 if x < 0 else 12.05, 0, 0, True, "rodillo") for x in (-3.0, 3.6)]
    M.mueble([Z.B(0, 0, 0.1, 0.5, 0.45, 0.4, "cont_rojo"), Z.B(0, 0, 0.55, 0.42, 0.18, 0.34, "metal_negro"), Z.C(-0.2, 0.15, 0, 0.2, 0.08, "goma"), Z.C(0.2, 0.15, 0, 0.2, 0.08, "goma"), Z.SG([0.2, 0.6, 0.1], [0.55, 0.3, 0.3], 0.03, "cable"), Z.INV(0, 0, 0, 0.55, 0.75, 0.5)], -3.9, 11.9, 0, 0, False, "maquina"); V.baldes(M, -2.0, 12.0, 0, 0); M.caja(0, 10.5, 0.004, 0.3, 0.006, 3.4, "rejilla_piso", False, 0, "piso_pintado")
    M.cartel("LAVADERO DE AUTOS", 0, ZL - 0.115, 2.3, 180, 3.4, 0.44, "cartel_azul", "COMPLETO · ENCERADO · INTERIOR"); [M.tubo_luz(x, 10.4, 2.92, 1.6, "x", 48, FRI) for x in (-2.4, 2.4)]
    # garita: monitores, tablero de llaves, caja
    q = H["Garita"]; F.escritorio(M, 6.0, ZF + 0.62, 0, 180, 2.2, 0.75, "gris_oscuro", 2); tablero_llaves(M, *q.pE(10.6, 1.25)); F.caja_fuerte(M, *q.S(5.1, 0.68)[:4], w=0.7, h=0.9); F.casilleros(M, *q.S(6.7, 0.5), n=3, m="locker_azul"); F.pantalla_pared(M, *q.pO(10.4, 1.35), 1.5, 0.86, "pantalla_verde", 12, "pan_camaras_1"); V.perchero(M, 8.5, 12.1); F.panel_techo(M, 6.7, 10.5, ALTO, 34, CAL); M.cartel("GARITA · CAJA", 6.1, ZF - 0.1, 2.42, 180, 2.2, 0.3, "cartel_ambar")
    # baños
    q = H["Baños"]; [F.inodoro(M, *q.S(x, 0.68)) for x in (11.0, 12.4, 13.8)]; [M.caja(x, ZL - 0.85, 0.15, 0.05, 1.9, 1.5, "mampara", True, 0, "tabique") for x in (11.7, 13.1)]; F.lavatorio(M, *q.N(12.6, 0.48), w=1.6); V.carro_limpieza(M, 10.0, 11.75, 0, 0); F.panel_techo(M, 11.6, 10.4, ALTO, 34, NEU); F.tacho(M, 14.1, 8.95 + 0.1); M.cartel("BAÑOS", 10.0, ZF - 0.1, 2.5, 180, 0.9, 0.22, "cartel_azul")
    fin(M, "Estacionamiento oeste", ["Lavadero", "Garita", "Baños"], pz, [(12.6, -4.6), (13.0, 6.0)], [(-13.2, -4.6), (-12.6, 6.0)], None)
def este():
    M = sector("cochera_e", 211, "estacionamiento", mas=(0, 0, 0, 10)); est = {"p": ("cont_naranja", 1.1, "hormigon_claro"), "r": ("franja_piso", 0.9, "hormigon"), "t": ("ladrillo", 1.2, "pared_gris")}; M.cielos = {n: "hormigon" for n in ("Estacionamiento este", "Boca de la rampa", "Motos", "Taller", "Pago")}
    P = M.planta_([("Estacionamiento este", -14.5, -ZL, 14.5, ZF, "hormigon_pulido", "p"), ("Pago", -14.5, ZF, -12.5, ZL, "hormigon_pulido", "p"), ("Boca de la rampa", -12.5, ZF, -6.5, ZL, "hormigon_pulido", "r"), ("Motos", -6.5, ZF, -1.5, ZL, "hormigon_pulido", "p"), ("Taller", -1.5, ZF, 4.5, ZL, "piso_epoxi", "t")], est, ext="hormigon"); H = M.H
    for n in ("Pago", "Boca de la rampa", "Motos"): P.abierto("Estacionamiento este", n)
    P.abierto("Pago", "Boca de la rampa"); abrir(M); P.puerta(13.1, ZF, 1.4, "paso", 2.4); P.puerta(1.0, ZF, 3.2, "paso", 2.6); P.ventana(3.5, ZF, 1.2, "vidrio", 2.1, 1.0); P.puerta(-9.5, ZL, 5.0, "paso", 2.75); M.pv(-1.5, 9.5, 1.0, "metal"); P.armar(); umbrales(M); boca_caja(M, 13.1, ZF)
    pz = nave(M, 1, {-7.5: "suv", -4.9: "sedan", -2.3: None, 0.3: "sedan", 5.2: "sedan", 7.8: None, 10.4: "suv", 13.0: "sedan"}, {-5.4: "sedan", -2.8: "suv", -0.4: (None, 90), 2.4: "sedan", 5.0: "sedan", 7.5: (None, 90), 10.2: "suv", 12.8: "sedan"}, "cont_naranja", "B")
    V.matafuego(M, 1.27, -1.1, 0.9, 270); M.cartel("SERVIDORES", 3.0, -ZL + 0.115, 2.5, 0, 1.3, 0.24, "cartel_azul"); M.cartel("MUELLES DE CARGA", *H["Estacionamiento este"].pE(-1.2, 2.3), 2.6, 0.4, "cartel_amarillo"); M.cartel("SUBTE", 13.1, ZF - 0.1, 2.62, 180, 1.5, 0.3, "cartel_azul")
    [V.cono(M, x, z) for x, z in ((-12.2, 5.0), (-6.9, 7.8), (-12.2, -1.0))]; [cargador(M, x, -ZL + 0.32, 0) for x in (-3.6, 1.6)]
    detalles(M, "Estacionamiento este", "B", "cartel_amarillo", [("evacuacion_1", 11.6, ZF - 0.11, 180, 0, 0), ("poster_3", 9.6, ZF - 0.11, 180, 1.1, 1.5), ("poster_10", 7.4, ZF - 0.11, 180, 1.1, 1.5), ("poster_1", -14.41, -10.6, 270, 1.1, 1.5)], [(-2.1, -9.7, 0.8), (7.6, -10.1, 0.7), (-0.2, 0.7, 0.9), (7.7, 1.2, 0.6), (-9.7, 3.6, 0.6)], [(14.39, -8.6, 90), (-14.39, 1.0, 270), (5.6, ZF - 0.1, 180)])
    M.cartel("SECTOR B", -14.385, 0.8, 1.85, 270, 2.6, 0.62, "cartel_amarillo", "NIVEL −1"); M.cartel("SECTOR B", 9.2, ZF - 0.115, 2.3, 180, 2.6, 0.4, "cartel_amarillo"); F.tacho(M, 1.55, 2.9); V.valija_parada(M, -4.1, -8.6 + 0.4, 0, 30, "cont_azul"); V.zorra(M, 13.9, 3.9, 0, 90)
    # pago, barrera y rampa a la calle
    peaje(M, -13.6, 12.1, 180); F.expendedora(M, *H["Pago"].O(9.6, 0.82), m="cont_rojo"); M.mueble([Z.B(0, 0, 0, 0.36, 1.05, 0.36, "cont_naranja"), Z.B(0, 0, 1.05, 0.4, 0.05, 0.4, "metal_negro"), Z.INV(0, 0, 0, 0.36, 1.1, 0.36)], -12.36, 11.0, 0, 0, False, "barrera")
    M.caja(-12.2, 11.0, 0.95, 0.1, 2.0, 0.1, "cont_naranja", False, 0, "barrera")                                          # la barrera quedó levantada
    M.cartel("SALIDA", -9.5, ZL - 0.115, 2.86, 180, 2.0, 0.24, "cartel_verde"); M.cartel("ALTURA MÁXIMA 2,60 m", -9.5, ZF - 0.02, 2.72, 180, 3.0, 0.22, "cartel_amarillo")
    x0, x1, za, zb, y1 = -12.0, -7.0, ZL, 21.5, 1.9; M.rampa(x0, za + 0.1, x1, zb - 1.6, 0, y1, "s", "hormigon_piso", "Rampa a la calle", 0.2); M.piso(x0, zb - 1.6, x1, zb, y1, "hormigon_piso", "Rampa a la calle", 0.2); M.piso(x0, za, x1, za + 0.1, 0, "hormigon_piso", "Umbral", 0.2)
    for x, a, b in ((x0 - 0.1, "hormigon", "hormigon_paneles"), (x1 + 0.1, "hormigon_paneles", "hormigon")): M.pared("v", x, za + 0.1, zb, 0, 4.7, a, 0.2, m2=b)
    M.pared("h", zb + 0.1, x0 - 0.2, x1 + 0.2, y1, 2.8, "hormigon", 0.2); M.techo(x0, za + 0.1, x1, zb, 4.7, "hormigon", 0.1); M.pared("h", za + 0.2, x0, x1, 2.75, 1.95, "hormigon", 0.1); M.caja(-9.5, zb - 0.05, y1, 4.6, 2.5, 0.1, "chapa_corrugada", True, 0, "porton"); M.caja(-9.5, zb - 0.16, y1 + 2.5, 4.8, 0.36, 0.34, "chapa_gris", False, 0, "porton"); M.franja(x0 + 0.2, zb - 0.6, x1 - 0.2, zb - 0.3, y1)
    M.cartel("SALIDA A LA CALLE", -9.5, zb - 0.115, y1 + 1.5, 180, 3.0, 0.5, "cartel_verde", "SÓLO VEHÍCULOS")
    for x in (x0 + 0.03, x1 - 0.03): M.aplique(x, 15.0, 2.7, 270 if x < -9 else 90, 22, CAL, 7); M.aplique(x, 19.4, 3.6, 270 if x < -9 else 90, 22, CAL, 7)
    M.luz("foco", -9.5, zb - 0.7, y1 + 2.2, 14, [0.4, 1.0, 0.6], 6, sigue=1); M.caja(-7.2, zb - 0.3, y1 + 1.9, 0.2, 0.42, 0.2, "metal_negro", False, 0, "senal"); M.caja(-7.2, zb - 0.41, y1 + 2.0, 0.13, 0.13, 0.02, "led_rojo", False, 0, "senal")
    # motos y bicis
    for x, m in ((-5.9, "cont_rojo"), (-4.8, "metal_negro"), (-3.7, "cont_azul")): V.moto(M, x, 11.4, 0, 90, m)
    M.cartel("MOTOS", -4.0, ZL - 0.115, 2.2, 180, 1.6, 0.36, "cartel_azul"); V.bici(M, -2.5, 11.5, 0, 90); M.tubo_luz(-4.0, 10.6, 2.92, 1.4, "x", 34, NEU); M.tubo_luz(-9.5, 10.6, 2.92, 1.6, "x", 46, CAL); M.tubo_luz(-13.5, 10.6, 2.92, 1.0, "z", 22, CAL)
    # taller: un auto con el capó abierto y las herramientas
    q = H["Taller"]; V.banco_trabajo(M, *q.S(2.4, 0.7)[:4], w=2.4); V.neumaticos(M, 4.0, 9.2, 0, 0); V.neumaticos(M, 4.0, 10.0, 0, 0, n=3); F.caja_militar(M, *q.S(-0.6, 0.58)[:3], 180, tipo="herramientas", m="cont_naranja")
    [M.tubo_luz(x, 10.4, 2.92, 1.5, "x", 52, CAL) for x in (0.2, 3.0)]; M.cartel("TALLER", 1.0, ZF - 0.1, 2.78, 180, 1.6, 0.26, "cartel_ambar")
    M.ambiente("Rampa a la calle", x0, za, x1, zb, 0, alto=4.7, cupo=3); M.zona_("Rampa a la calle", x0 - 0.2, za + 0.1, x1 + 0.2, zb + 0.2, -0.4, 4.8)
    fin(M, "Estacionamiento este", ["Pago", "Boca de la rampa", "Motos", "Taller"], pz, [(12.6, -4.6), (13.0, 6.0)], [(-13.2, -4.6), (-12.6, 6.0)], [[-9.5, 0, L1], [-9.5, 0, L2], [-9.5, 0, za + 0.1], [-9.5, y1, zb - 1.6], [-9.5, y1, zb]])
def detalles(M, sala, letra, m_sec, afis, manchas, cam):
    """Lo que tiene cualquier estacionamiento usado: sector pintado en grande, avisos, cámaras, manchas de aceite, tachos y bolsas olvidadas."""
    for (x, z, rot) in cam: M.mueble([Z.B(0, 0.08, 0, 0.05, 0.12, 0.16, "metal_pintado", colgado=True), Z.B(0, 0.2, 0.02, 0.1, 0.1, 0.22, "equipo_blanco", colgado=True), Z.B(0, 0.315, 0.035, 0.06, 0.06, 0.01, "vidrio_oscuro", colgado=True), Z.B(0.03, 0.316, 0.1, 0.012, 0.012, 0.01, "led_rojo", colgado=True)], x, z, 2.42, rot, False, "camara")
    for i, (x, z, d) in enumerate(manchas): [M.cil(x + a * d, z + b * d, 0.0025 + 0.0004 * k, d * e, 0.001, "goma" if i % 2 else "gris_oscuro", False, "piso_pintado") for k, (a, b, e) in enumerate(((0, 0, 1), (0.42, 0.2, 0.55), (-0.3, 0.38, 0.4)))]
    for (n, x, z, rot, w, h) in afis: V.afiche(M, x, z, 0.95, rot, n, w, h) if w else V.afiche(M, x, z, 1.05, rot, n)
def fin(M, sala, locales, pz, B, A, rampa):
    M.rep(sala, 3, 3); [M.rep(n) for n in locales]
    M.equipo("A", 90, 0, A); M.equipo("B", 270, 0, B); f = M.foto; f("calle_norte", [-13.8, 1.7, -4.4], [4, 1.0, -5.4], 18); f("calle_sur", [13.6, 1.7, 5.2], [-6, 1.0, 4.6], 18); f("medio", [-12.4, 1.72, 7.6], [2, 0.9, -4], 18)
    if rampa: f("rampa", [-6.0, 1.7, 3.6], [-9.8, 1.4, 16], 18); f("rampa2", [-9.5, 1.7, 9.0], [-9.5, 2.3, 21], 18); f("taller", [3.9, 1.7, 11.6 - 2.6], [-0.6, 0.9, 12], 16); f("motos", [-2.0, 1.7, 8.0], [-5.4, 0.7, 12], 16)
    else: f("lavadero", [-1.9, 1.7, 7.0], [1.0, 0.9, 11.6], 16); f("garita", [5.6, 1.7, 11.5], [8.4, 1.2, 9.6], 14); f("banos", [9.4, 1.7, 9.0], [13.8, 1.0, 12], 16)
    M.cerrar(asimetrico=True, rutas_min=2, sonido="garaje", plazas=pz, calles=[L1, L2], rampa=rampa)
if __name__ == "__main__":
    q = sys.argv[1:] or ["o", "e"]
    if "o" in q: oeste()
    if "e" in q: este()
