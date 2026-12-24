"""EL AUSTRAL (barco carguero, de noche con luna). 70 × 16 m, tres niveles, simétrico girando 180°. Rutas de base a base:
  ARRIBA (y 4): cubierta del castillo → pasarela sobre la bodega → puente de mando.
  BABOR y ESTRIBOR (y 0): los dos costados de la cubierta, uno con contenedor, otro con huinches y manguerotes; o por adentro de la casa.
  ABAJO (y −4): pañol → bodega abierta al cielo → sala de máquinas → la otra bodega.
Uso: python3 barco.py && python3 validar.py barco"""
from kit import Mapa
import piezas as Z
import math
M = Mapa("barco", "EL AUSTRAL", [-37, -10, 74, 20], {"BOD": -4.0, "CUB": 0.0, "PUE": 4.0}, 3.9, semilla=21, ppm=70)
def g(s, r): return r if s > 0 else (r + 180) % 360
OP = {"n": "s", "s": "n", "e": "o", "o": "e"}
def D(s, l): return l if s > 0 else OP[l]
def Q(s, x0, z0, x1, z1): a = sorted((x0 * s, x1 * s)); b = sorted((z0 * s, z1 * s)); return a[0], b[0], a[1], b[1]
def BA(s, a, b, c, d, y, **k): M.baranda(a * s, b * s, c * s, d * s, y, "baranda_blanca", **k)
CU, EXT = "cubierta_roja", "chapa_blanca"; IN = ("madera_noble", 1.1, "chapa_crema"); BO = "chapa_oxido"; MA = ("chapa_verde", 1.2, "chapa_gris")

for s, n in ((1, "proa"), (-1, "popa")):
    # ================================================================= CUBIERTA PRINCIPAL (y 0), con la boca de la bodega abierta
    for (a, b, c, d) in ((-25, 3.5, -9, 8), (-25, -8, -9, -3.5), (-25, -3.5, -23, 3.5), (-12.2, -3.5, -9, 3.5), (-9, 6, 9, 8)): M.piso(*Q(s, a, b, c, d), 0, CU, "Cubierta", 0.3, "acero_estructura")
    M.ambiente("Cubierta de " + ("estribor " if s > 0 else "babor ") + n, *Q(s, -25, 3.5, -9, 8), 0, ext=True, alto=3.9, partir=(2, 1)); M.ambiente("Cubierta de " + ("babor " if s > 0 else "estribor ") + n, *Q(s, -25, -8, -9, -3.5), 0, ext=True, alto=3.9, partir=(2, 1))
    M.ambiente("Pasillo de " + ("estribor" if s > 0 else "babor"), *Q(s, -9, 6, 9, 8), 0, ext=True, alto=3.9, cupo=3)
    # brazola y baranda de la boca (la escalera de la bodega sale en la punta)
    for (a, b, c, d) in ((-23, -3.47, -12.2, -3.47), (-23, 3.47, -12.2, 3.47), (-12.23, -3.47, -12.23, 3.47), (-22.97, -3.47, -22.97, 2.0)): BA(s, a, b, c, d, 0)
    for (x, z, w, d) in ((-17.6, -3.56, 10.9, 0.12), (-17.6, 3.56, 10.9, 0.12), (-12.14, 0, 0.12, 7.2)): M.caja(x * s, z * s, 0, w, 0.34, d, "pintura_amarilla", False, 0, "casco")
    # amurada (parapeto de chapa) con gateras y candeleros
    M.caja(0, 8.06 * s, 0, 50.2, 1.12, 0.1, EXT, True, 0, "pared"); M.caja(0, 8.04 * s, 1.12, 50.2, 0.07, 0.24, "acero_estructura", False, 0, "casco")
    for k in range(-12, 13): M.caja(k * 2.05, 7.93 * s, 0, 0.07, 1.1, 0.16, EXT, False, 0, "casco")
    M.pared("v", -25 * s, *sorted((6 * s, 8.1 * s)), 0, 3.7, EXT, 0.2, [], EXT); M.pared("v", -25 * s, *sorted((-6 * s, -8.1 * s)), 0, 3.7, EXT, 0.2, [], EXT)
    # ================================================================= CASTILLO (base), pañol abajo y cubierta alta
    M.recinto(*Q(s, -35, -6, -25, 6), 0, 3.7, IN, EXT, 0.2, {D(s, "e"): [(3.0 * s, 2.0, 2.4, "puerta"), (-3.0 * s, 2.0, 2.4, "puerta"), (0, 1.9, 2.1, "ventana", 1.0)]}, "zocalo")
    M.piso(*Q(s, -35, -4.4, -25, 6), 0, "madera_piso", "Castillo", 0.3, "acero_estructura"); M.piso(*Q(s, -27.4, -6, -25, -4.4), 0, "madera_piso", "", 0.3, "acero_estructura"); M.piso(*Q(s, -35, -6, -33.6, -4.4), 0, "madera_piso", "", 0.3, "acero_estructura")
    M.ambiente("Castillo de " + n, *Q(s, -35, -6, -25, 6), 0)
    x0, z0, x1, z1 = Q(s, -33.6, -5.9, -27.4, -4.4); M.escalera(x0, z0, x1, z1, -4, 0, D(s, "e"), "metal", n="Escalera al pañol", barandas="der"); BA(s, -33.6, -4.37, -27.4, -4.37, 0); BA(s, -33.63, -5.9, -33.63, -4.4, 0)
    x0, z0, x1, z1 = Q(s, -33.6, 4.4, -27.4, 5.9); M.escalera(x0, z0, x1, z1, 0, 4, D(s, "o"), "metal", n="Escalera del castillo", barandas="der")
    M.piso(*Q(s, -35.1, -6.1, -24.9, 4.4), 4, CU, "Castillo alto", 0.3, "acero_estructura"); M.piso(*Q(s, -35.1, 4.4, -33.6, 6.1), 4, CU, "", 0.3, "acero_estructura"); M.piso(*Q(s, -27.4, 4.4, -24.9, 6.1), 4, CU, "", 0.3, "acero_estructura"); M.piso(*Q(s, -33.6, 5.9, -27.4, 6.1), 4, CU, "", 0.3, "acero_estructura")
    M.ambiente("Castillo alto de " + n, *Q(s, -35.1, -6.1, -24.9, 6.1), 4, ext=True, alto=5)
    BA(s, -33.6, 4.37, -27.4, 4.37, 4); BA(s, -27.37, 4.4, -27.37, 5.95, 4)
    for (a, b, c, d) in ((-35.05, -6.05, -35.05, 6.05), (-35.05, -6.05, -24.95, -6.05), (-35.05, 6.05, -24.95, 6.05), (-24.95, -6.05, -24.95, -2.1), (-24.95, -0.3, -24.95, 6.05)): BA(s, a, b, c, d, 4)
    Z.huinche(M, -30.2 * s, -4.0 * s, 4, g(s, 0)); M.cajon(-27.2 * s, 1.6 * s, 4, 1.2, 1.1, 1.2); M.bolsas(-26.2 * s, -4.4 * s, 4, 2.0, 0.95, 90); Z.ventilador(M, -32.6 * s, 1.0 * s, 4, g(s, 90))
    M.modelo("wooden_military_crate", -34.4 * s, 2.2 * s, 0, g(s, 90)); M.modelo("wooden_military_crate", -34.4 * s, 2.2 * s, 0.465, g(s, 84)); M.modelo("steel_frame_shelves_03", -34.4 * s, -1.0 * s, 0, g(s, 90)); M.modelo("life_jacket", -30.0 * s, -5.8 * s, 1.0, g(s, 0), solid=False, colgado=True); M.modelo("lifebuoy", -25.16 * s, 0, 2.3 if False else 2.5, g(s, 270), solid=False, colgado=True)
    M.tubo_luz(-32.0 * s, 0, 3.55, 1.6, "z", 60, (1.0, 0.88, 0.7)); M.tubo_luz(-27.6 * s, 0, 3.55, 1.6, "z", 60, (1.0, 0.88, 0.7)); M.cartel("CASTILLO DE " + n.upper(), -24.88 * s, 0, 2.5, g(s, 270), 2.4, 0.42, "cartel_azul", "EL AUSTRAL")
    # pañol (y −4)
    M.piso(*Q(s, -35, -6, -25, 6), -4, "chapa_piso", "Pañol", 0.2, "acero_estructura"); M.recinto(*Q(s, -35, -6, -25, 6), -4, 3.7, MA, BO, 0.2, {D(s, "e"): [(-2.2 * s, 1.8, 2.3, "puerta"), (4.6 * s, 1.6, 2.3, "puerta")]}, "zocalo"); M.ambiente("Pañol de " + n, *Q(s, -35, -6, -25, 6), -4)
    M.modelo("steel_frame_shelves_03", -34.4 * s, 1.6 * s, -4, g(s, 90)); M.modelo("worn_metal_rack", -31.2 * s, 5.6 * s, -4, g(s, 180)); M.modelo("metal_tool_chest", -29.4 * s, 5.6 * s, -4, g(s, 180)); M.cajon(-28.4 * s, 1.4 * s, -4, 1.2, 1.1, 1.1); M.palet(-31.6 * s, -1.4 * s, -4, 1.0, 0); M.tambores(-33.9 * s, 4.7 * s, -4, 3)
    M.tubo_luz(-30.0 * s, 0.4 * s, -0.45, 1.6, "x", 60, (1.0, 0.88, 0.7)); M.aplique(-34.88 * s, -5.1 * s, -1.6, g(s, 90), 14)
    # ================================================================= BODEGA (y −4), abierta al cielo
    M.piso(*Q(s, -25, -7, -10, 7), -4, "madera_piso", "Bodega", 0.2, "acero_estructura"); M.ambiente("Bodega de " + n, *Q(s, -25, -7, -10, 7), -4, partir=(2, 1))
    M.pared("h", 7.0 * s, *sorted((-25.1 * s, -9.9 * s)), -4, 3.7, BO, 0.2, [], BO); M.pared("h", -7.0 * s, *sorted((-25.1 * s, -9.9 * s)), -4, 3.7, BO, 0.2, [], BO)
    for (a, b) in ((-7.1, -6.0), (6.0, 7.1)): M.pared("v", -25 * s, *sorted((a * s, b * s)), -4, 3.7, BO, 0.2, [], BO)
    for k in range(7):
        for q in (-1, 1): M.caja((-23.6 + k * 2.05) * s, 6.8 * q, -4, 0.14, 3.7, 0.22, "acero_estructura", False, 0, "casco"); M.viga([(-23.6 + k * 2.05) * s, -0.45, 6.9 * q], [(-23.6 + k * 2.05) * s, -0.45, 3.6 * q], 0.3, 0.14)
    x0, z0, x1, z1 = Q(s, -23.0, 1.98, -16.8, 3.44); M.escalera(x0, z0, x1, z1, -4, 0, D(s, "o"), "metal", n="Escalera de la bodega", barandas="ambas")
    M.contenedor(-18.4 * s, -5.55 * s, -4, 0, "cont_azul" if s > 0 else "cont_rojo", abre="ab", marca="AUSTRAL"); M.cajon(-13.6 * s, -1.0 * s, -4, 1.3, 1.1, 1.3); M.cajon(-13.6 * s, -1.0 * s, -2.9, 1.1, 0.9, 1.1); M.cajon(-12.2 * s, -1.0 * s, -4, 1.2, 1.1, 1.2); M.palet(-19.6 * s, -1.6 * s, -4, 1.1, 0); M.palet(-12.0 * s, 5.4 * s, -4, 1.1, 0); M.cajon(-20.2 * s, 5.6 * s, -4, 1.3, 1.1, 1.2); M.cajon(-15.2 * s, 5.9 * s, -4, 1.2, 1.9, 1.2)
    for (x, z) in ((-14.0, 5.9), (-22.6, -5.9), (-12.6, -5.9)): M.aplique(x * s, 6.88 * (1 if z > 0 else -1) * s, -1.6, g(s, 180 if z > 0 else 0), 26)
    # palos de carga: salen de las esquinas de la boca
    for q in (-1, 1):
        px, pz = -12.62 * s, 3.05 * q; M.seg([px, -4, pz], [px, 11.0, pz], 0.42, "chapa_crema", "palo"); M.bloque(px, pz, -4, 0.44, 14, 0.44, tag="columna", metal=True); M.seg([px, 4.6, pz], [px - 9.5 * s, 10.2, pz + 1.4 * q], 0.24, "chapa_crema", "palo"); M.seg([px, 10.8, pz], [px - 9.5 * s, 10.25, pz + 1.4 * q], 0.035, "cable", "palo"); M.seg([px - 9.5 * s, 10.2, pz + 1.4 * q], [px - 9.5 * s, 7.4, pz + 1.4 * q], 0.035, "cable", "palo"); M.P("sph", px - 9.5 * s, pz + 1.4 * q, 7.1, 0.28, 0.4, 0.2, "pintura_roja", False, 0, "palo")
        M.caja(px - 0.3 * s, pz, 8.6, 0.3, 0.3, 0.5, "metal_negro", False, 0, "luminaria"); M.caja(px - 0.46 * s, pz, 8.64, 0.03, 0.22, 0.4, "farol_on", False, 0, "luminaria"); M.luz("spot", px - 0.6 * s, pz, 8.7, 420, [1.0, 0.80, 0.55], 22, a=[px - 7.5 * s, 0, pz + 2.6 * q], cono=110)
    M.seg([-12.62 * s, 10.6, -3.05], [-12.62 * s, 10.6, 3.05], 0.3, "chapa_crema", "palo")
    # pasarela alta sobre la boca
    M.piso(*Q(s, -24.9, -2.1, -9, -0.3), 4, "rejilla_piso", "Pasarela", 0.12, "acero_estructura"); BA(s, -24.9, -2.07, -9.05, -2.07, 4); BA(s, -24.9, -0.33, -10.65, -0.33, 4); M.ambiente("Pasarela de " + n, *Q(s, -24.9, -2.1, -9, -0.3), 4, ext=True, alto=5, cupo=3)
    for z in (-2.0, -0.4): M.viga([-24.9 * s, 3.45, z * s], [-9.1 * s, 3.45, z * s], 0.4, 0.14, "chapa_crema")
    M.columna(-22.7 * s, -1.2 * s, -4, 3.4, 0.22)
    # cosas de cubierta: un costado con contenedor, el otro con huinche y manguerotes
    M.contenedor(-17.4 * s, 6.72 * s, 0, 0, "cont_verde" if s > 0 else "cont_naranja", abre="ab", marca="AUSTRAL"); M.cajon(-22.9 * s, 7.2 * s, 0, 1.2, 1.1, 1.2); M.modelo("fire_hydrant", -12.9 * s, 7.6 * s, 0, 0, solid=False)
    Z.huinche(M, -16.0 * s, -6.95 * s, 0, g(s, 0)); Z.ventilador(M, -20.4 * s, -5.6 * s, 0, g(s, 270)); Z.ventilador(M, -11.6 * s, -6.9 * s, 0, g(s, 270)); M.bolsas(-22.9 * s, -6.9 * s, 0, 1.8, 0.95, 90); M.cajon(-13.2 * s, -4.45 * s, 0, 1.2, 1.1, 1.1)
    for x in (-24.2, -10.4): M.torno(x * s, -7.4 * s, 0, [[0.3, 0], [0.3, 0.06], [0.15, 0.1], [0.15, 0.5], [0.22, 0.54], [0.22, 0.6], [0, 0.62]], "metal_negro", "y", 16, "bita")
    M.aplique(-24.86 * s, 5.4 * s, 2.6, g(s, 90), 24); M.aplique(-24.86 * s, -5.4 * s, 2.6, g(s, 90), 24)
    # escalera exterior de cubierta al puente
    x0, z0, x1, z1 = Q(s, -10.65, -0.3, -9.13, 5.9); M.escalera(x0, z0, x1, z1, 0, 4, D(s, "n"), "metal", n="Escalera del puente", barandas="izq")
    # ================================================================= CASA (y 0): media mitad
    hx0, hz0, hx1, hz1 = Q(s, -7.4, 4.3, -1.2, 5.78)
    M.piso(*Q(s, -9, 4.3, -7.4, 6), 0, "baldosa_damero", "Rellano", 0.3, "acero_estructura"); M.piso(*Q(s, -7.4, 5.78, -1, 6), 0, "baldosa_damero", "", 0.3, "acero_estructura"); M.piso(*Q(s, -1.2, 4.3, 0, 5.78), 0, "baldosa_damero", "", 0.3, "acero_estructura"); M.piso(*Q(s, -1, 5.78, 0, 6), 0, "baldosa_damero", "", 0.3, "acero_estructura"); M.piso(*Q(s, 0, 4.3, 9, 6), 0, "baldosa_damero", "", 0.3, "acero_estructura")
    M.escalera(hx0, hz0, hx1, hz1, -4, 0, D(s, "o"), "metal", n="Escalera de máquinas", barandas="izq" if False else "ambas"); BA(s, -7.4, 4.27, -1.2, 4.27, 0); BA(s, -1.17, 4.3, -1.17, 5.78, 0)
M.piso(-9, -4.3, 9, 4.3, 0, "baldosa_damero", "Casa", 0.3, "acero_estructura")
P = M.planta(y=0, h=3.5, rooms=[("Comedor", -9, -6, -1, 2, "", "c"), ("Escalera de estribor", -9, 2, -1, 6, "", "e"), ("Pasillo", -1, -6, 1, 6, "", "p"), ("Camarotes", 1, -2, 9, 6, "", "c"), ("Escalera de babor", 1, -6, 9, -2, "", "e")], estilos={"c": IN, "e": ("chapa_azul", 1.1, "chapa_crema"), "p": ("chapa_azul", 1.1, "chapa_crema")}, ext=EXT, esp_ext=0.24, techo=False)
for s in (1, -1):
    P.puerta(-9 * s, -4.3 * s, 1.8); P.puerta(-1 * s, -2.0 * s, 1.5); P.puerta(-1 * s, 3.1 * s, 1.5); P.puerta(-4.6 * s, 2 * s, 1.5); P.puerta(0, 6 * s, 1.6); P.puerta(-8.15 * s, 6 * s, 1.3)
    P.ventana(-6.6 * s, -6 * s, 1.8); P.ventana(-3.2 * s, -6 * s, 1.8); P.ventana(-4.4 * s, 6 * s, 2.0, "vidrio"); P.ventana(-9 * s, -1.6 * s, 1.6)
P.armar(sin_piso=[r[0] for r in P.rooms])
M.techo(-9.1, -6.1, 9.1, 6.1, 3.5, "cielorraso", 0.12)
for s in (1, -1):
    M.modelo("dining_table", -6.0 * s, -2.8 * s, 0, g(s, 0)); M.modelo("painted_wooden_bench", -6.0 * s, -1.75 * s, 0, g(s, 180), solid=False); M.modelo("electric_stove", -1.55 * s, -5.4 * s, 0, g(s, 270)); M.modelo("drawer_cabinet", -3.0 * s, 1.65 * s, 0, g(s, 180)); M.modelo("wall_clock", -5.0 * s, -5.85 * s, 2.3, g(s, 0), solid=False, colgado=True)
    M.modelo("korean_fire_extinguisher_01", -8.7 * s, 2.3 * s, 0, g(s, 90), solid=False); M.tubo_luz(-5.2 * s, -2.4 * s, 3.4, 1.8, "x", 60, (1.0, 0.87, 0.68)); M.tubo_luz(-4.6 * s, 3.2 * s, 3.4, 1.4, "x", 45, (1.0, 0.87, 0.68)); M.tubo_luz(0, 2.6 * s, 3.4, 1.2, "z", 32, (1.0, 0.87, 0.68))
    M.cartel("MÁQUINAS", -8.15 * s, 6.14 * s, 2.5, g(s, 0), 1.3, 0.34, "cartel_rojo"); M.cartel("PUENTE", -9.14 * s, 5.0 * s, 2.55 if False else 2.9, g(s, 90), 1.3, 0.34, "cartel_azul"); M.aplique(3.6 * s, 6.13 * s, 2.5, g(s, 0), 24); M.aplique(-5.8 * s, 6.13 * s, 2.7, g(s, 0), 24); M.aplique(-9.13 * s, -5.55 * s, 2.6, g(s, 270), 24)
    # botes salvavidas colgados
    Z.bote_salvavidas(M, 4.4 * s, 10.1 * s, 2.2, g(s, 0), esc="esc")

# ================================================================= SALA DE MÁQUINAS (y −4)
M.piso(-10, -7, 10, 7, -4, "chapa_antideslizante", "Sala de máquinas", 0.2, "acero_estructura"); M.ambiente("Sala de máquinas", -10, -7, 10, 7, -4, partir=(2, 1))
M.recinto(-10, -7, 10, 7, -4, 3.7, MA, BO, 0.2, {"o": [(-4.4, 1.8, 2.3, "puerta"), (2.2, 1.8, 2.3, "puerta")], "e": [(4.4, 1.8, 2.3, "puerta"), (-2.2, 1.8, 2.3, "puerta")]}, "zocalo")
Z.motor_barco(M, 0, 0, -4, 7.6)
for s in (1, -1):
    Z.tableros(M, -4.0 * s, -6.55 * s, -4, 4, g(s, 0)); Z.bomba_lodo(M, -7.2 * s, -2.6 * s, -4, g(s, 90), "chapa_roja"); M.modelo("tool_cart", -8.9 * s, 5.9 * s, -4, g(s, 90)); Z.pasarela_canos(M, -9.6 * s, 9.6 * s, -6.2 * s, -0.95, 4, ("caño_rojo", "caño_azul", "caño_amarillo", "caño_gris"), 0.18)
    M.tubo_luz(-5.6 * s, 2.7 * s, -0.5, 1.8, "x", 60, (1.0, 0.90, 0.72)); M.tubo_luz(-3.0 * s, -4.0 * s, -0.5, 1.8, "x", 60, (1.0, 0.90, 0.72)); M.luz("foco", 0, 2.6 * s, -1.2, 10, [1.0, 0.35, 0.2], 5); M.cajon(3.4 * s, 3.4 * s, -4, 1.1, 1.1, 1.0) if False else None

# ================================================================= PUENTE DE MANDO (y 4)
M.piso(-9, -6.1, 9, 6.1, 4, "chapa_piso", "Cubierta del puente", 0.3, "acero_estructura"); M.ambiente("Puente de mando", -9, -6.1, 9, 6.1, 4, alto=5, partir=(2, 1))
hu = {"o": [(2.5, 1.5, 2.2, "puerta"), (-1.3, 3.4, 2.05, "ventana", 1.0)], "e": [(-2.5, 1.5, 2.2, "puerta"), (1.3, 3.4, 2.05, "ventana", 1.0)], "n": [(-3.4, 1.5, 2.2, "puerta"), (1.4, 4.2, 2.05, "ventana", 1.0)], "s": [(3.4, 1.5, 2.2, "puerta"), (-1.4, 4.2, 2.05, "ventana", 1.0)]}
M.recinto(-5, -4, 5, 4, 4, 2.6, IN, EXT, 0.16, hu, "zocalo"); M.piso(-4.9, -3.9, 4.9, 3.9, 4.004, "madera_barco", "Timonera", 0.0) if False else M.caja(0, 0, 4.0, 9.8, 0.004, 7.8, "madera_barco", False, 0, "piso_pintado")
M.techo(-5.5, -4.5, 5.5, 4.5, 6.6, "madera_noble", 0.16, EXT, solid=True); Z.antena(M, 0, 0, 6.76, 5.0)
for s in (1, -1):
    Z.consola(M, -3.7 * s, -1.3 * s, 4, 2.6, g(s, 270), 3); Z.mesa(M, 0.9 * s, -0.2 * s, 4, 1.6, 0.9, 0.9, g(s, 0)) if s > 0 else None
    M.torno(-2.6 * s, -1.3 * s, 4, [[0.14, 0], [0.1, 0.05], [0.09, 0.95], [0, 0.97]], "cobre", "y", 14, "timon"); M.torno((-2.6 - 0.07) * s, -1.3 * s, 5.0, [[0.36, -0.02], [0.4, -0.02], [0.4, 0.03], [0.36, 0.03]], "madera_noble", "x", 24, "timon"); [M.seg([-2.67 * s, 5.0 + math.sin(k * math.pi / 4) * 0.08, -1.3 * s + math.cos(k * math.pi / 4) * 0.08], [-2.67 * s, 5.0 + math.sin(k * math.pi / 4) * 0.52, -1.3 * s + math.cos(k * math.pi / 4) * 0.52], 0.035, "madera_noble", "timon") for k in range(8)]
    M.tubo_luz(2.2 * s, 1.4 * s, 6.5, 1.2, "x", 30, (1.0, 0.82, 0.6)); M.luz("foco", -3.4 * s, -1.3 * s, 5.6, 6, [0.4, 0.75, 1.0], 4)
    # alerón, chimenea y barandas
    M.piso(*Q(s, -3, 6.1, 3, 8), 4, "chapa_piso", "Alerón", 0.2, "acero_estructura"); 
    for (a, b, c, d) in ((-9.0, 6.05, -3.0, 6.05), (3.0, 6.05, 9.0, 6.05), (-3.0, 6.05, -3.0, 7.95), (3.0, 6.05, 3.0, 7.95), (-3.0, 7.95, 3.0, 7.95), (-8.97, -0.3, -8.97, 6.05), (-8.97, -6.05, -8.97, -2.1)): BA(s, a, b, c, d, 4)
    M.torno(-7.1 * s, 4.15 * s, 4, [[0.95, 0], [0.95, 0.12], [0.85, 0.16], [0.78, 3.6], [0.84, 3.65], [0.84, 3.9], [0.7, 3.9], [0.7, 3.4]], "chapa_roja" if s > 0 else "chapa_azul", "y", 30, "chimenea"); M.torno(-7.1 * s, 4.15 * s, 6.6, [[0.815, 0], [0.83, 0], [0.825, 0.5], [0.81, 0.5]], "pintura_blanca", "y", 30, "chimenea"); M.bloque(-7.1 * s, 4.15 * s, 4, 1.7, 3.8, 1.7, tag="columna", metal=True)
    M.cajon(6.8 * s, 4.6 * s, 4, 1.2, 1.1, 1.1); M.bolsas(0, 7.3 * s, 4, 1.8, 0.95, 0); Z.ventilador(M, -7.4 * s, -4.4 * s, 4, g(s, 270)); M.aplique(-5.1 * s, 0.9 * s, 6.1, g(s, 270), 20); M.modelo("lifebuoy", 4.6 * s, 4.14 * s, 5.0, g(s, 0), solid=False, colgado=True)
    M.luz("spot", 8.6 * s, 5.7 * s, 6.6, 160, [1.0, 0.8, 0.55], 14, a=[14 * s, 0, 6.2 * s], cono=100); M.caja(8.6 * s, 5.7 * s, 6.55, 0.3, 0.22, 0.3, "farol_on", False, 0, "luminaria"); M.seg([8.6 * s, 4, 5.7 * s], [8.6 * s, 6.55, 5.7 * s], 0.07, "metal_negro", "luminaria")

# ================================================================= CASCO, mar, costa lejana
def estacion(x):
    """(medio ancho en cubierta, medio ancho en el agua, altura del borde)"""
    if x < -25: t = min(1.0, (-25 - x) / 21.0); a = 8.12 * (1 - t ** 2.6); return max(0.02, a), max(0.02, 7.9 * (1 - min(1.0, t * 1.12) ** 1.9)), 3.98
    if x > 25: t = min(1.0, (x - 25) / 16.0); a = 8.12 * (1 - t ** 4) ** 0.5; return max(0.02, a), max(0.02, 7.9 * (1 - min(1.0, t * 1.25) ** 2.2)), 3.98
    return 8.12, 7.9, 0.0
xs = [-46, -45, -43, -40.5, -38, -35.1, -32, -28.5, -25.01, -25, -15, -5, 5, 15, 25, 25.01, 28.5, 32, 35.1, 37, 39, 40.2, 41]
for q in (-1, 1):
    for a, b in zip(xs, xs[1:]):
        A, B_ = estacion(a), estacion(b)
        for (lo, hi, m) in ((-9.5, -6.2, "casco_rojo"), (-6.2, None, "casco_negro")):
            def p(x, E, y): k = max(0.0, min(1.0, (y + 9.5) / 9.5)); return [x, y, q * (E[1] + (E[0] - E[1]) * k)]
            ha, hb = (A[2], B_[2]) if hi is None else (hi, hi); v = [p(a, A, lo), p(b, B_, lo), p(b, B_, hb), p(a, A, ha)]; M.malla(v, [[0, 1, 2, 3] if q > 0 else [3, 2, 1, 0]], m, "casco", esc="esc")
        if a >= 25 or b <= -25:                                              # cubierta del castillo alrededor de lo que se pisa, con su amurada
            for (za, zb) in ((A[0], B_[0]),):
                i0 = 6.1 if (-35.1 <= a and b <= 35.1) else 0.0; M.malla([[a, 3.98, q * i0], [b, 3.98, q * i0], [b, 3.98, q * zb], [a, 3.98, q * za]], [[3, 2, 1, 0] if q > 0 else [0, 1, 2, 3]], CU, "casco", esc="esc")
                M.malla([[a, 3.98, q * za], [b, 3.98, q * zb], [b, 4.7, q * zb * 1.01], [a, 4.7, q * za * 1.01]], [[0, 1, 2, 3], [3, 2, 1, 0]], EXT, "casco", esc="esc")
for s in (1, -1):
    for (x, z) in ((-38.4, 2.2), (-38.4, -2.2)): M.torno(x * s, z, 3.98, [[0.4, 0], [0.4, 0.06], [0.2, 0.1], [0.2, 0.6], [0.3, 0.65], [0.3, 0.72], [0, 0.74]], "metal_negro", "y", 16, "bita", esc="esc")
    M.seg([-36.6 * s, 3.98, 0], [-36.6 * s, 9.5, 0], 0.2, "chapa_crema", "palo", esc="esc"); M.P("sph", -36.6 * s, 0, 9.5, 0.3, 0.3, 0.3, "led_ambar", False, 0, "palo", esc="esc"); M.luz("foco", -36.4 * s, 0, 8.9, 60, [1.0, 0.72, 0.4], 12)
    M.caja(-41 * s if s > 0 else 38.6, 0, 3.98, 1.6, 1.0, 1.6, "chapa_gris", False, 0, "casco", esc="esc")
M.partes.append({"s": "box", "c": [0, 0], "y0": -7.45, "t": [560, 0.05, 560], "rot": 0, "m": "agua", "solid": False, "tag": "agua", "esc": "esc"})
r = M.rnd
# costa lejana: dos cordones de cerros y un pueblito con luces en la orilla
Z.sierra(M, -270, 250, -205, -8.5, 30, "isla", 70, s=4); Z.sierra(M, -235, 60, -178, -8.5, 11, "isla", 26, s=9, paso=8)
for k in range(70):
    x = -190 + 2.9 * k + r.uniform(-1.5, 1.5); y = -6.6 + abs(r.gauss(0, 1.6)); M.caja(x, -181.0 - (y + 6.6) * 1.2, y, r.uniform(0.6, 1.3), r.uniform(0.4, 0.8), 0.2, "ventana_calida" if k % 5 else "farol_on", False, 0, "lejos", esc="esc")
for (x, z, g_) in ((-90, 80, 20), (110, 95, -25)):
    c, s_ = math.cos(math.radians(g_)), math.sin(math.radians(g_)); M.caja(x, z, -7.4, 60, 7, 9, "casco_negro", False, g_, "lejos", esc="esc"); M.caja(x - 22 * c, z - 22 * s_, -0.4, 9, 10, 8, "chapa_gris", False, g_, "lejos", esc="esc")
    for k in range(5): M.caja(x - (24 - k * 11) * c, z - (24 - k * 11) * s_ - 4.8, 2 if k else 6, 0.6, 0.6, 0.3, "farol_on", False, g_, "lejos", esc="esc")

# ================================================================= JUEGO
for s, t in ((1, "A"), (-1, "B")): M.equipo(t, 90 if s > 0 else 270, 0, [(-32.6 * s, 0), (-30.6 * s, 1.6 * s), (-30.6 * s, -1.6 * s), (-28.6 * s, 0.4 * s), (-28.4 * s, 2.8 * s), (-28.4 * s, -2.6 * s), (-32.4 * s, 2.8 * s), (-32.4 * s, -2.8 * s)])
M.objetivo("A", "Bodega de proa", -22, -3.4, -11, 1.8, -4); M.objetivo("B", "Sala de máquinas", -7.5, -4.2, 7.5, 4.2, -4); M.objetivo("C", "Bodega de popa", 11, -1.8, 22, 3.4, -4); M.objetivo("D", "Puente de mando", -4.9, -3.9, 4.9, 3.9, 4)
M.bomba("A", 6.4, 2.2, -4); M.bomba("B", 1.6, 1.8, 4)
M.aparicion((-31, 0, 0), (31, 0, 0), (-29.6, 0.6, 4), (29.6, -0.6, 4), (-30, -2.8, -4), (30, 2.8, -4), (-22.8, 4.6, 0), (22.8, -4.6, 0), (-22.6, -0.2, -4), (22.6, 0.2, -4), (-8.0, 3.0, 0), (8.0, -3.0, 0), (-7.4, -1.6 + 0.4, 4), (7.4, 1.2, 4), (-18, -4.6, 0), (18, 4.6, 0), (-3.2, -4.6, 0), (3.2, 4.6, 0))
M.tamano("chico", "Casa y máquinas", [(-12.1 * a, 5.75 * b, 0, 4.5, 2.6, "v") for a in (-1, 1) for b in (-1, 1)] + [(-12.0, -1.2, 4, 1.8, 2.4, "v"), (12.0, 1.2, 4, 1.8, 2.4, "v"), (-10, -4.4, -4, 1.8, 2.3, "v"), (-10, 2.2, -4, 1.8, 2.3, "v"), (10, 4.4, -4, 1.8, 2.3, "v"), (10, -2.2, -4, 1.8, 2.3, "v")], [-12.1, -8, 12.1, 8], 6, ["B", "D"])
M.extra = {"centro": "D", "rutas_min": 4, "jugadores": [4, 12], "cielo": {"hdri": "qwantani_moonrise_puresky", "fuerza": 0.26, "azimut": 300, "tope": 3.0, "tinte": [0.70, 0.90, 1.25]}, "relleno": 0.10, "sol": {"az": 300, "alt": 38, "e": 0.95, "color": [0.58, 0.74, 1.0], "tam": 0.8}, "agua_color": [0.02, 0.05, 0.08], "expo": 0.8, "luz_k": 3.0,
           "tema": "Carguero de noche", "lema": "Bodega, cubierta y puente: subí, bajá y rodeá con la luna de testigo.", "luz_personaje": {"sol": [0.92, 0.90, 0.92], "sombra": [0.40, 0.46, 0.62]}, "sonido": "mar", "agua": [{"tipo": "mar", "rect": [-280, -280, 280, 280], "y": -7.4}]}
M.zona("esc", [-300, -300, 300, 300], -20, 60, 40, "lejos")
M.foto("portada", [-31, 11.5, 17.5], [2, 1.6, -1.5], 24); M.foto("cubierta", [-23.6, 1.75, 4.6], [-9, 2.4, 3.2], 16); M.foto("bodega", [-24.2, -2.3, -3.6], [-12, -2.9, 1.5], 14); M.foto("maquinas", [-9.0, -2.3, 3.4], [2, -2.9, -0.5], 14); M.foto("puente", [-4.4, 5.75, 3.2], [3, 5.1, -2.2], 14)
M.foto("comedor", [-8.3, 1.7, 1.2], [-1, 1.0, -4.4], 14); M.foto("castillo", [-34.2, 5.8, -5.2], [-9, 4.6, 0], 17); M.foto("babor", [-24.4, 1.75, -4.4], [-9, 1.6, -6.4], 16); M.foto("aerea", [-52, 26, 36], [0, 0, 0], 28)
M.guardar()
