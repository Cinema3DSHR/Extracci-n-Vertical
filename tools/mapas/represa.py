"""LA REPRESA (mapa GRANDE): central hidroeléctrica en un cañón, de día. 76 × 37 m, tres niveles, simétrico este-oeste. Rutas de base a base:
  ARRIBA (y 8): el coronamiento, al aire libre, por delante de la casa de compuertas (vista a todo; se entra por la torre de la base).
  GALERÍA (y 4): por adentro del dique, DETRÁS de la cascada, hasta el entrepiso y la sala de control.
  PUENTE NORTE (y 0): al pie de la cascada, directo a la sala de turbinas.
  PUENTE SUR (y 0): al patio de transformadores y la subestación.
Uso: python3 represa.py && python3 validar.py represa"""
from kit import Mapa
import piezas as Z
import math
M = Mapa("represa", "LA REPRESA", [-40, -14, 80, 40], {"PB": 0.0, "GAL": 4.0, "COR": 8.0}, 3.9, semilla=4, ppm=70)
OE = {-1: "OESTE", 1: "ESTE"}
def lado(s, a, b): return sorted((a * s, b * s))
def R(s, u0, z0, u1, z1): x0, x1 = lado(s, u0, u1); return x0, z0, x1, z1
def D(s, l): return l if s > 0 else {"e": "o", "o": "e"}.get(l, l)
def B(s): return {"izq": "der", "der": "izq"} if s < 0 else {"izq": "izq", "der": "der"}
def hs(s, l): return [(q[0] * s,) + tuple(q[1:]) for q in l]
PH = ("friso_azul", 1.3, "pared_lab"); GA = "hormigon_paneles"

# ================================================================= PLANTA BAJA (y 0)
# sala de turbinas: 36 × 13 m, 7,2 m de alto
M.pared("h", 9.0, -18.15, 18.15, 0, 4.4, PH, 0.3, [(-14, 2.0, 2.5, "puerta"), (-5, 2.0, 2.5, "puerta"), (5, 2.0, 2.5, "puerta"), (14, 2.0, 2.5, "puerta"), (-9.5, 3.6, 2.2, "ventana", 1.05), (9.5, 3.6, 2.2, "ventana", 1.05)], "hormigon_paneles", "zocalo")
M.pared("h", 9.0, -18.15, 18.15, 4.4, 3.6, "pared_lab", 0.3, [(k * 4.4, 3.4, 2.5, "vidrio", 0.7) for k in range(-3, 4)], "hormigon_paneles")      # ventanales altos: entra el sol
for x in (-13.5, -4.5, 4.5, 13.5):
    for z in (1.6, 6.8): Z.campana(M, x, z, 6.75, 420)
for s in (-1, 1):
    M.pared("v", 18.0 * s, -4.0, 9.0, 0, 8.0, PH if s > 0 else "hormigon_paneles", 0.3, [(2.0, 2.6, 2.7, "puerta"), (6.4, 1.6, 2.1, "ventana", 1.05)], "hormigon_paneles" if s > 0 else PH, "zocalo")
    M.pared("h", -4.0, *lado(s, 6.0, 18.15), 0, 3.7, "hormigon", 0.3, [], PH, "zocalo")
    M.piso(*R(s, 6, -4, 18, -0.5), 0, "hormigon_pulido", "Bajo el entrepiso", losa=0)
M.piso(-18, -0.5, 18, 9, 0, "hormigon_pulido", "Sala de turbinas", losa=0.4)
M.techo(-18.15, -3.8, 18.15, 9.15, 8.0, "chapa_corrugada", 0.16, "chapa_corrugada")
for s in (-1, 1): M.pared("h", -4.0, *lado(s, 6.0, 18.15), 7.2, 0.8, PH, 0.3)
for x in range(-15, 16, 6): M.viga([x, 7.62, -4], [x, 7.62, 9], 0.36, 0.22)
for x, n in ((-11.5, "1"), (0, "2"), (11.5, "3")): Z.turbina(M, x, 4.6, 0, 4.4 if x else 4.0, 1.25, n, "chapa_azul")
Z.puente_grua(M, -17.6, 17.6, -0.2, 8.6, 6.02, 6.4)
for (x0, x1, z0, z1) in ((-14.6, -8.4, 1.5, 7.7), (8.4, 14.6, 1.5, 7.7)):
    for a in ((x0, z0, x1, z0 + 0.1), (x0, z1 - 0.1, x1, z1), (x0, z0, x0 + 0.1, z1), (x1 - 0.1, z0, x1, z1)): M.franja(*a, 0.0)
# taller (debajo de la sala de control)
M.piso(-6, -8, 6, -0.5, 0, "baldosa_damero", "Taller", losa=0.3)
M.pared("h", -8.0, -6.15, 6.15, 0, 3.7, "hormigon", 0.3, [], ("pared_baja", 1.2, "pared_lab"), "zocalo")
M.pared("h", -0.5, -6.1, 6.1, 0, 3.7, ("pared_baja", 1.2, "pared_lab"), 0.2, [(0, 2.2, 2.4, "puerta"), (-3.8, 2.2, 2.1, "ventana", 1.0), (3.8, 2.2, 2.1, "ventana", 1.0)], PH, "zocalo")
for s in (-1, 1): M.pared("v", 6.0 * s, -7.85, -0.6, 0, 3.7, ("pared_baja", 1.2, "pared_lab") if s > 0 else PH, 0.2, [(-2.3, 1.6, 2.3, "puerta")], PH if s > 0 else ("pared_baja", 1.2, "pared_lab"), "zocalo")
M.ambiente("Taller", -6, -8, 6, -0.5, 0); M.ambiente("Sala de turbinas", -18, -0.5, 18, 9, 0, alto=7.5, partir=(3, 1))
for s in (-1, 1): M.ambiente("Pasillo " + OE[s].lower(), *R(s, 6, -4, 18, -0.5), 0)
Z.mesa(M, -3.2, -6.9, 0, 2.2, 0.8, 0.9, 0, "madera_cajon"); M.modelo("bench_vice_01", -2.5, -6.75, 0.9, 0, solid=False); M.modelo("metal_toolbox", -3.7, -6.9, 0.9, 20, solid=False)
M.modelo("drill_press_01", 5.3, -7.2, 0, -90); M.modelo("tool_cart", 2.6, -7.2, 0, 0); M.modelo("metal_tool_chest", -5.4, -5.6, 0, 90); M.modelo("steel_frame_shelves_01", 0.2, -7.5, 0, 0)
M.cajon(-2.4, -3.6, 0, 1.3, 1.1, 1.0, 0); M.cajon(2.4, -4.2, 0, 1.3, 1.1, 1.0, 0); M.modelo("propane_tank", 5.5, -5.9, 0, 0, col="cyl"); M.modelo("propane_tank", 5.5, -5.5, 0, 40, col="cyl")
M.tubo_luz(-3, -4.4, 3.4, 2.2, "x", 70); M.tubo_luz(3, -4.4, 3.4, 2.2, "x", 70)

# ================================================================= GALERÍA Y CONTROL (y 4)
CT = ("friso_azul", 1.1, "pared_lab")
M.piso(-6, -8, 6, -0.5, 4, "vinilico_gris", "Sala de control", losa=0.3)
M.pared("h", -0.5, -6.1, 6.1, 4, 3.2, CT, 0.2, [(-3.9, 2.6, 2.3, "ventana", 1.0), (0, 2.6, 2.3, "ventana", 1.0), (3.9, 2.6, 2.3, "ventana", 1.0)], PH, "zocalo")
M.pared("h", -8.0, -6.1, 6.1, 4, 3.2, "pared_lab", 0.2, [(-3.4, 1.5, 2.2, "puerta"), (3.4, 1.5, 2.2, "puerta")], CT, "zocalo")
for s in (-1, 1): M.pared("v", 6.0 * s, -7.9, -0.6, 4, 3.2, CT if s > 0 else "pared_lab", 0.2, [(-6.2, 1.5, 2.2, "puerta"), (-2.2, 1.5, 2.2, "puerta")], "pared_lab" if s > 0 else CT, "zocalo")
M.techo(-6, -8, 6, -0.4, 7.2, "cielorraso", 0.16, "chapa_corrugada")
M.caja(0, -8.05, 7.2, 19.0, 0.49, 0.1, "pared_lab", False, 0, "pared")      # cierra la ranura entre la pared de los tableros y la losa del coronamiento
M.ambiente("Sala de control", -6, -8, 6, -0.5, 4)
Z.consola(M, -2.0, -2.9, 4, 2.8, 180, 3); Z.consola(M, 2.0, -2.9, 4, 2.8, 180, 3); Z.consola(M, 0, -5.4, 4, 2.6, 180, 2)
Z.tableros(M, 0, -7.55, 4, 4, 0); M.modelo("wall_clock", 0, -7.87, 6.5, 0, solid=False, colgado=True)
for x in (-4.5, 4.5): M.tubo_luz(x, -4.2, 7.05, 2.0, "x", 60)
M.tubo_luz(0, -4.2, 7.05, 2.0, "x", 60)
for s in (-1, 1):
    b = B(s); o = OE[s].lower()
    # entrepiso sobre la sala de turbinas + escalera
    M.piso(*R(s, 6, -4, 18, -0.5), 4, "chapa_antideslizante", "Entrepiso", losa=0.25, m_losa="acero_estructura"); M.ambiente("Entrepiso " + o, *R(s, 6, -4, 18, -0.5), 4)
    M.piso(*R(s, 8.4, -0.5, 9.9, 1.0), 4, "chapa_antideslizante", "Descanso", losa=0.12, m_losa="acero_estructura")
    x0, x1 = lado(s, 9.9, 16.1); M.escalera(x0, -0.5, x1, 1.0, 0, 4, D(s, "o"), "metal", n="Escalera del entrepiso " + o)
    M.baranda(8.4 * s, -0.5, 6.1 * s, -0.5, 4); M.baranda(8.42 * s, -0.5, 8.42 * s, 0.98, 4); M.baranda(8.42 * s, 0.98, 9.9 * s, 0.98, 4); M.baranda(9.9 * s, -0.5, 17.85 * s, -0.5, 4)
    M.columna(12.0 * s, -0.75, 0, 3.75, 0.22); M.columna(17.72 * s, -0.7, 0, 3.75, 0.22)
    # escalera de la casa de compuertas (adentro del dique)
    M.piso(*R(s, 0, -12.5, 9.5, -8), 4, "hormigon_piso", "Sala de tableros " + o, losa=0.3); M.ambiente("Sala de tableros " + o, *R(s, 0.12, -12.5, 9.5, -8), 4)
    M.pared("v", 9.5 * s, -12.5, -8.0, 4, 3.7, GA, 0.2, []); M.pared("h", -12.5, *lado(s, 0, 9.6), 4, 3.7, GA, 0.2, [])
    x0, x1 = lado(s, 1.8, 8.0); M.escalera(x0, -12.4, x1, -10.9, 4, 8, D(s, "o"), "hormigon", "peldano_hormigon", "hormigon_claro", b["izq"], n="Escalera de compuertas " + o)
    Z.tableros(M, 1.5 * s, -8.42, 4, 2, 180); M.modelo("korean_fire_extinguisher_01", 9.2 * s, -9.9, 4, 90 * s, solid=False)
    M.tubo_luz(5.2 * s, -9.5, 7.45, 1.6, "x", 45); M.aplique(9.36 * s, -11.6, 6.4, 90 * s, 15)
    # galería de inspección (detrás de la cascada)
    M.piso(*R(s, 6, -8, 28, -4), 4, "hormigon_piso", "Galería " + o, losa=0.4)
    M.pared("h", -8.0, *lado(s, 6.1, 28), 4, 3.7, GA, 0.2, hs(s, [(8.7, 1.5, 2.3, "paso")]), GA)
    M.pared("h", -4.0, *lado(s, 6.0, 18.15), 4, 3.2, GA, 0.3, hs(s, [(13.2, 1.8, 2.4, "puerta")]), PH)
    M.pared("h", -4.0, *lado(s, 18.15, 28), 4, 2.75, GA, 0.4, hs(s, [(20.4, 2.4, 2.3, "ventana", 1.0), (23.6, 2.4, 2.3, "ventana", 1.0)]), "hormigon")
    M.techo(*R(s, 6, -8, 17.9, -4), 7.2, "hormigon", 0.2); M.techo(*R(s, 17.9, -8, 28, -4), 6.75, "hormigon", 0.2)
    M.ambiente("Galería " + o, *R(s, 6, -8, 17, -4), 4); M.ambiente("Detrás de la cascada " + o, *R(s, 17, -8, 28, -4), 4)
    x0, x1 = lado(s, 10.4, 27.6); Z.pasarela_canos(M, x0, x1, -7.62, 6.2, 3); M.cano([[x0, 4.55, -7.6], [x1, 4.55, -7.6]], 0.34, "caño_verde", soportes=4.0)
    for u in (11.5, 16.0, 26.0): M.aplique(u * s, -4.17, 6.2, 180, 22)
    for u in (20.4, 23.6): M.luz("foco", u * s, -6.6, 6.4, 14, [0.6, 0.85, 1.0], 6)
    M.cajon(16.4 * s, -4.95, 4, 1.1, 1.1, 1.1, 0); M.cartel("CONTROL", 9.2 * s, -4.17, 6.1, 180, 1.3, 0.34, "cartel_verde", "←  →"); M.cartel("PELIGRO · VERTEDERO", 22.0 * s, -4.23, 6.38, 180, 2.0, 0.3, "cartel_amarillo")
    # cámara de válvulas + escalera al coronamiento + salida a la base
    M.piso(*R(s, 28, -8, 38, -4), 4, "hormigon_piso", "Cámara de válvulas " + o, losa=0.4); M.ambiente("Cámara de válvulas " + o, *R(s, 28, -8, 38, -4), 4)
    M.pared("v", 28.0 * s, -8.0, -4.0, 4, 3.7, GA, 0.2, [(-5.3, 1.6, 2.3, "puerta")]); M.pared("v", 38.0 * s, -8.0, -4.0, 4, 3.7, GA, 0.2, [])
    M.pared("h", -8.0, *lado(s, 28, 38), 4, 3.7, GA, 0.2); M.pared("h", -4.0, *lado(s, 28, 38.1), 4, 3.7, GA, 0.3, hs(s, [(29.2, 1.5, 2.3, "puerta")]), "hormigon")
    x0, x1 = lado(s, 30.0, 36.2); M.escalera(x0, -7.88, x1, -6.4, 4, 8, D(s, "e"), "hormigon", "peldano_hormigon", "hormigon_claro", b["der"], n="Escalera al coronamiento " + o)
    M.cano([[37.4 * s, 4.0, -4.7], [37.4 * s, 5.0, -4.7], [34.2 * s, 5.0, -4.7], [34.2 * s, 4.0, -4.7]], 0.42, "caño_azul"); M.valvula(35.8 * s, -4.7, 5.15); M.bloque(35.8 * s, -4.7, 4, 3.6, 1.35, 0.5, a_proposito=True)
    M.aplique(32.0 * s, -4.17, 6.4, 180, 26); M.tubo_luz(29.2 * s, -6.6, 7.45, 1.4, "z", 40)
    # escalera de la base al nivel de la galería (pegada al dique)
    x0, x1 = lado(s, 30.2, 36.4); M.escalera(x0, -3.82, x1, -2.3, 0, 4, D(s, "o"), "hormigon", "peldano_hormigon", "hormigon_claro", b["izq"], n="Escalera de la base " + o)
    M.piso(*R(s, 28.2, -4.0, 30.2, -2.3), 4, "peldano_hormigon", "Descanso de la base", losa=0.3); M.caja(29.2 * s, -3.08, 0, 1.9, 3.7, 1.45, "hormigon", True, 0, "pared")
    M.baranda(28.23 * s, -3.85, 28.23 * s, -2.33, 4); M.baranda(28.23 * s, -2.33, 30.2 * s, -2.33, 4)

# ================================================================= CORONAMIENTO (y 8)
CP = "hormigon_piso"
M.piso(-9.5, -8, 9.5, -4, 8, CP, "Camino del coronamiento", losa=0.3); M.piso(-9.5, -10.9, 9.5, -8, 8, "baldosa_clara", "Casa de compuertas", losa=0.3); M.piso(-1.8, -12.5, 1.8, -10.9, 8, "baldosa_clara", "Casa de compuertas", losa=0.3)
M.ambiente("Casa de compuertas", -9.5, -12.5, 9.5, -8, 8); M.ambiente("Coronamiento centro", -9.5, -8, 9.5, -4, 8, ext=True, alto=9)
W = "hormigon_claro"
M.pared("h", -8.0, -9.6, 9.6, 8, 3.1, CT, 0.2, [(0, 2.4, 2.4, "puerta"), (-5.2, 2.4, 2.1, "ventana", 1.0), (5.2, 2.4, 2.1, "ventana", 1.0)], W, "zocalo")
M.pared("h", -12.5, -9.6, 9.6, 8, 3.1, W, 0.2, [(0, 2.8, 2.2, "vidrio", 0.9), (-5, 2.4, 2.2, "vidrio", 0.9), (5, 2.4, 2.2, "vidrio", 0.9)], CT, "zocalo")
M.techo(-9.9, -12.9, 9.9, -7.4, 11.1, "cielorraso", 0.2, "chapa_verde", solid=True)
for s in (-1, 1):
    o = OE[s].lower()
    M.piso(*R(s, 8.0, -12.5, 9.5, -10.9), 8, "baldosa_clara", "Casa de compuertas", losa=0.3)
    M.pared("v", 9.5 * s, -12.4, -8.1, 8, 3.1, CT if s > 0 else W, 0.2, [(-9.5, 1.7, 2.3, "puerta")], W if s > 0 else CT, "zocalo")
    M.baranda(1.8 * s, -10.88, 8.0 * s, -10.88, 8, "baranda_gris"); M.baranda(7.98 * s, -10.9, 7.98 * s, -12.4, 8, "baranda_gris")
    M.tubo_luz(5.0 * s, -9.4, 10.95, 2.0, "x", 55); Z.tableros(M, 4.4 * s, -10.55, 8, 3, 0, 0.8, 1.15, "gris_electrico", 0.5)
    # camino ancho hasta la base
    M.piso(*R(s, 9.5, -12.5, 38, -7.9), 8, CP, "Coronamiento " + o, losa=0.3); M.piso(*R(s, 9.5, -7.9, 30.0, -6.4), 8, CP, "", losa=0.3); M.piso(*R(s, 36.2, -7.9, 38, -6.4), 8, CP, "", losa=0.3); M.piso(*R(s, 9.5, -6.4, 38, -4), 8, CP, "", losa=0.3)
    M.ambiente("Coronamiento " + o, *R(s, 9.5, -12.5, 38, -4), 8, ext=True, alto=9)
    M.baranda(30.0 * s, -6.42, 36.2 * s, -6.42, 8); M.baranda(30.02 * s, -7.88, 30.02 * s, -6.42, 8); M.baranda(30.0 * s, -7.93, 36.2 * s, -7.93, 8)
    M.pared("h", -12.5, *lado(s, 9.5, 38), 8, 1.0, W, 0.3, [], W, tag="pared"); M.pared("v", 38.0 * s, -12.5, -4, 8, 3.4, "hormigon", 0.4, []); M.caja(23.75 * s, -12.5, 9.0, 28.5, 0.08, 0.42, "hormigon_oscuro", False, 0, "dintel")
    M.pared("h", -4.0, *lado(s, 0, 38), 8, 1.0, W, 0.3, [], W, tag="pared"); M.caja(19 * s, -4.0, 9.0, 38, 0.08, 0.42, "hormigon_oscuro", False, 0, "dintel")
    # compuertas y huinches; barreras; auto tapado
    for u in (20.4, 24.0): Z.huinche(M, u * s, -10.9, 8, 0); 
    M.barrera(15.2 * s, -6.6, 8, 90, 2.0); M.barrera(12.6 * s, -9.9, 8, 90, 2.0); M.barrera(27.6 * s, -5.8, 8, 90, 2.0); M.bolsas(18.4 * s, -6.0, 8, 2.0, 0.95, 90)
    M.contenedor(32.6 * s, -11.0, 8, 0 if s > 0 else 180, "cont_naranja" if s > 0 else "cont_azul", marca="HIDRO ANDINA"); M.palet(22.2 * s, -5.6, 8, 1.1, 0)
    M.farola(11.0 * s, -12.0, 8, 5.2, (0, 1.2), 0); M.farola(28.4 * s, -12.0, 8, 5.2, (0, 1.2), 0); M.luces.pop(); M.luces.pop()
    for u in (11, 16, 26, 31, 36): M.franja(u * s - 0.7, -8.05, u * s + 0.7, -7.93, 8, "pintura_amarilla") if u not in (31, 36) else None
    M.pintado("HIDRO ANDINA", 24.5 * s, -8.9, 8, 5.0, 0.8)
    # pórtico de compuertas (hito amarillo)
    for u in (18.6, 25.8):
        for z in (-12.1, -4.4): M.reticulado([u * s, 8, z], [u * s, 13.6, z], 0.5, 0.09, "amarillo_grua", 0.9); M.bloque(u * s, z, 8, 0.55, 5, 0.55, tag="columna")
        M.viga([u * s, 13.6, -12.6], [u * s, 13.6, -3.9], 0.55, 0.35, "amarillo_grua")
    for z in (-10.6, -6.4): M.viga([18.2 * s, 14.1, z], [26.2 * s, 14.1, z], 0.5, 0.3, "amarillo_grua")
    M.caja(22.2 * s, -8.5, 14.6, 2.2, 0.9, 3.6, "metal_pintado", False, 0, "estructura"); M.seg([22.2 * s, 11.6, -8.5], [22.2 * s, 14.6, -8.5], 0.05, "cable", "estructura"); M.caja(22.2 * s, -8.5, 11.2, 0.4, 0.4, 0.4, "amarillo_grua", False, 0, "estructura")

# ================================================================= CARA DEL DIQUE, VERTEDEROS Y CANALES
for s in (-1, 1):
    o = OE[s].lower(); x0, x1 = lado(s, 18.15, 26.0)
    M.pared("h", -4.0, x0, x1, -3.0, 7.0, "hormigon", 0.4, [], "hormigon", tag="pared"); M.pared("h", -4.0, *lado(s, 26, 38.1), 0, 4.0, "hormigon", 0.3, [], "hormigon")
    M.caja((x0 + x1) / 2, -4.6, 6.95, x1 - x0, 0.06, 1.6, "hormigon_oscuro", False, 0, "losa")
    for u in (18.3, 22.05, 25.8): M.caja(u * s, -3.55, -3.0, 0.5, 10.7, 1.3, "hormigon_claro", True, 0, "pared")      # pilas entre vanos
    for u in (20.2, 23.9): M.caja(u * s, -5.35, 7.0, 3.3, 0.7, 0.06, "chapa_verde", False, 0, "pared")
    # canal de restitución (agua abajo) y sus dos puentes
    M.caja(22 * s, 10, -3.0, 8.4, 0.2, 28.5, "hormigon_oscuro", False, 0, "losa")
    for (u, z0, z1) in ((18.0, 9.0, 24.0), (18.0, -4.0, 9.0), (26.0, -4.0, 24.0)): M.caja(u * s, (z0 + z1) / 2, -3.0, 0.3, 2.98, z1 - z0, "hormigon", False, 0, "pared")
    for (z0, z1, n) in ((0.4, 3.6, "Puente norte "), (14.6, 18.2, "Puente sur ")):
        M.piso(*R(s, 18.0, z0, 26.0, z1), 0, "chapa_antideslizante" if z0 < 5 else "hormigon_piso", n + o, losa=0.22, m_losa="acero_estructura"); M.ambiente(n + o, *R(s, 18, z0 - 0.8, 26, z1 + 0.8), 0, ext=True, alto=7, cupo=4)
        for z in (z0 + 0.05, z1 - 0.05): M.baranda(18.1 * s, z, 25.9 * s, z, 0); M.viga([18 * s, -0.75, z], [26 * s, -0.75, z], 0.5, 0.25)
    for (u, a, b_) in ((26.0, -2.3, 0.4), (26.0, 3.6, 14.6), (26.0, 18.2, 24.0), (18.12, 9.2, 14.6), (18.12, 18.2, 24.0)): M.baranda(u * s, a, u * s, b_, 0)
    M.baranda(26.0 * s, -2.32, 28.2 * s, -2.32, 0)
    # ================================================================= BASE
    M.piso(*R(s, 26, -4, 38, 24), 0, "hormigon_piso", "Explanada " + o, losa=0.5); M.ambiente("Explanada " + o, *R(s, 26, -4, 38, 13.5), 0, ext=True, alto=4.0, partir=(1, 2)); M.ambiente("Depósito y playa " + o, *R(s, 26, 13.5, 38, 24), 0, ext=True, alto=7)
    M.bloque(27.2 * s, -3.1, 0, 2.2, 3.6, 1.6, tag="pared")
    M.pared("v", 38.0 * s, -4, 24, 0, 3.4, "hormigon", 0.4, []); M.pared("h", 24.0, *lado(s, 26, 38.2), 0, 1.0, W, 0.3, [], W)
    # depósito: 6 × 6,5 m con dos puertas y una ventana
    x0, z0, x1, z1 = R(s, 31.5, 15.5, 37.8, 22.5); f = {"n": hs(s, [(34.6, 2.2, 2.4, "puerta")]), "s": hs(s, [(33.2, 1.5, 2.3, "puerta")]), "e" if s < 0 else "o": [(19.0, 2.0, 2.1, "ventana", 1.0)]}
    M.recinto(x0, z0, x1, z1, 0, 3.0, ("pared_baja", 1.2, "pared_lab"), "chapa_verde", 0.2, f, "zocalo"); M.techo(x0 - 0.3, z0 - 0.5, x1 + 0.3, z1 + 0.4, 3.0, "cielorraso", 0.2, "chapa_corrugada", solid=True)
    M.modelo("steel_frame_shelves_03", 37.2 * s, 20.6, 0, -90 * s); M.modelo("worn_metal_rack", 37.4 * s, 17.2, 0, -90 * s); M.palet(35.8 * s, 21.7, 0, 1.0, 0); M.tubo_luz(34.6 * s, 19, 2.85, 1.8, "z", 70)
    M.cartel("DEPÓSITO " + OE[s], 34.6 * s, 15.37, 2.5, 180, 2.0, 0.36, "cartel_azul")
    # playa: contenedor, tambores, auto, barreras (que haya con qué cubrirse al salir)
    M.contenedor(29.6 * s, 8.4, 0, 90 if s > 0 else 270, "cont_verde" if s < 0 else "cont_gris", marca="HIDRO ANDINA", abre="ab"); M.barrera(31.6 * s, 2.0, 0, 90, 2.0); M.barrera(28.4 * s, 13.0 - 9.6, 0, 0, 1.6)
    M.modelo("covered_car", 36.0 * s, 9.6, 0, 0, cubierta=True); M.tambores(28.6 * s, 22.6, 0, 3); M.cajon(29.4 * s, 16.4, 0, 1.2, 1.1, 1.2, 0); M.modelo("fire_hydrant", 37.2 * s, 13.4, 0, 0, solid=False)
    M.farola(37.5 * s, 14.4, 0, 6, (-1.2 * s, 0), 0); M.luces.pop()

# ================================================================= PATIO DE TRANSFORMADORES Y SUBESTACIÓN (y 0)
M.piso(-18, 9, 18, 24, 0, "grava", "Patio de transformadores", losa=0.5); M.caja(0, 10.6, 0.0, 36, 0.004, 2.7, "hormigon_piso", False, 0, "piso_pintado"); M.caja(0, 22.0, 0.0, 36, 0.004, 3.6, "hormigon_piso", False, 0, "piso_pintado")
for s in (-1, 1): M.ambiente("Patio " + OE[s].lower(), *R(s, 4.2, 9, 18, 24), 0, ext=True, alto=9, partir=(1, 2))
M.ambiente("Fachada", -4.2, 9, 4.2, 14, 0, ext=True, alto=9); M.ambiente("Costanera", -4.2, 19.5, 4.2, 24, 0, ext=True, alto=9)
M.pared("h", 24.0, -18.2, 18.2, 0, 1.0, W, 0.3, [], W); M.caja(0, 24.0, 1.0, 36.4, 0.08, 0.42, "hormigon_oscuro", False, 0, "dintel")
M.recinto(-4.2, 14, 4.2, 19.5, 0, 3.2, ("friso_azul", 1.2, "pared_lab"), "hormigon_paneles", 0.24, {"o": [(16.7, 1.7, 2.3, "puerta")], "e": [(16.7, 1.7, 2.3, "puerta")], "n": [(0, 2.4, 2.1, "ventana", 1.0)], "s": [(0, 2.4, 2.1, "ventana", 1.0)]}, "zocalo")
M.techo(-4.6, 13.6, 4.6, 19.9, 3.2, "cielorraso", 0.24, "hormigon_claro", solid=True); M.ambiente("Subestación", -4.2, 14, 4.2, 19.5, 0); M.caja(0, 16.75, 0.0, 8.2, 0.004, 5.3, "vinilico_gris", False, 0, "piso_pintado")
Z.tableros(M, 0, 16.75, 0, 3, 0, 0.85, 2.05, prof=0.9); Z.tableros(M, -3.0, 19.05, 0, 2, 180); Z.tableros(M, 3.0, 14.45, 0, 2, 0)
M.tubo_luz(-2.2, 16.7, 3.05, 1.6, "z", 60); M.tubo_luz(2.2, 16.7, 3.05, 1.6, "z", 60); M.cartel("SUBESTACIÓN", 0, 13.86, 2.45, 180, 2.4, 0.4, "cartel_amarillo", "ALTA TENSIÓN")
for s in (-1, 1):
    Z.transformador(M, 10.2 * s, 15.9, 0, 90); M.caja(7.2 * s, 15.9, 0, 0.3, 2.6, 3.4, "hormigon_claro", True, 0, "pared"); M.caja(13.4 * s, 16.0, 0, 0.3, 2.6, 3.0, "hormigon_claro", True, 0, "pared")
    M.modelo("concrete_road_barrier_02", 15.9 * s, 12.4, 0, 90, cubierta=True); M.modelo("concrete_road_barrier_02", 15.9 * s, 20.6, 0, 90, cubierta=True); M.cajon(6.0 * s, 21.6, 0, 1.2, 1.1, 1.2, 0); M.palet(9.6 * s, 12.6, 0, 1.0, 0)
    for (dx, dz) in ((0, 0), (0.0, 1.5)): M.mueble([Z.T_(-0.35, 0, 0.7, [[0, 0], [0.7, 0], [0.7, 0.07], [0.42, 0.08], [0.42, 0.62], [0.7, 0.63], [0.7, 0.7], [0, 0.7]], "madera_palet", "x", 20), Z.T_(-0.27, 0, 0.7, [[0.42, 0], [0.58, 0.02], [0.58, 0.52], [0.42, 0.54]], "cable", "x", 18), Z.INV(0, 0, 0, 0.72, 1.4, 1.35)], 12.2 * s + dx, 20.8 + dz, 0, 0, True, "bobina")
    M.farola(16.8 * s, 23.2, 0, 6, (0, -1.2), 0); M.luces.pop()
    # pórtico de barras y salida de línea
    for u in (6.6, 14.6): M.reticulado([u * s, 0, 19.6], [u * s, 8.2, 19.6], 0.42, 0.07, "acero_estructura", 0.8); M.bloque(u * s, 19.6, 0, 0.5, 5, 0.5, tag="columna")
    M.reticulado([6.2 * s, 8.2, 19.6], [15.0 * s, 8.2, 19.6], 0.42, 0.07, "acero_estructura", 0.8)
    for k in range(3):
        u = 8.6 + k * 2.0; M.seg([u * s, 7.95, 19.6], [u * s, 7.0, 19.6], 0.16, "aislador", "estructura"); Z.cable_colgante(M, [u * s, 7.0, 19.6], [10.2 * s + 0.3 * (k - 1), 3.3, 15.9 + (k - 1) * 0.75], 0.25, 0.04, "cable", 5, esc=None)
        Z.cable_colgante(M, [u * s, 7.0, 19.6], [s * (44 + k * 2), 30, 70], 3.0, 0.05, "cable", 10)

# ================================================================= PAISAJE: embalse, cañón y río (no se pisa)
M.partes.append({"s": "box", "c": [0, -90], "y0": 6.4, "t": [240, 0.05, 154], "rot": 0, "m": "agua", "solid": False, "tag": "agua", "esc": "esc"})
M.caja(0, -12.75, -6, 77, 14.0, 0.2, "hormigon_oscuro", False, 0, "terreno", esc="esc")
M.partes.append({"s": "box", "c": [0, 80], "y0": -2.25, "t": [120, 0.05, 112], "rot": 0, "m": "agua", "solid": False, "tag": "agua", "esc": "esc"})
for s in (-1, 1):
    M.partes.append({"s": "box", "c": [22 * s, 10], "y0": -2.25, "t": [7.7, 0.05, 28], "rot": 0, "m": "agua", "solid": False, "tag": "agua", "esc": "esc"})
    # estribos y paredes del cañón: abrazan el dique y siguen río abajo y embalse arriba
    pts = Z.torre_alta(M, 47 * s, 72, 22, 20, lado=3.0, eje="z")
# el cañón es UNA sola pared cerrada (oeste → embalse → este → río) que se abre hacia afuera: sin huecos en las esquinas y con mucho cielo
O = [(-34, 124), (-40, 90), (-33, 60), (-37, 40), (-38.3, 26), (-38.3, -4), (-39, -13), (-46, -26), (-56, -50), (-70, -90), (-60, -138), (-32, -156)]
Z.acantilado(M, [(0, 140)] + O + [(-x, z) for x, z in reversed(O)] + [(0, 140)], -4, 26, "roca_roja", 1, 4.5, 6, 17, s=7)
M.caja(0, 24.4, -5, 36.6, 5.0, 0.5, "hormigon", False, 0, "terreno", esc="esc")
for s in (-1, 1): M.caja(32.2 * s, 24.4, -5, 12.2, 5.0, 0.5, "hormigon", False, 0, "terreno", esc="esc")
for k, (x, z) in enumerate(((-30, -34), (-14, -30), (14, -30), (30, -34))): M.P("sph", x, z, 6.1, 0.9, 0.7, 0.9, "salvavidas", False, 0, "boya", esc="esc")

# ================================================================= JUEGO
for s, t in ((-1, "A"), (1, "B")): M.equipo(t, 90 if s < 0 else 270, 0, [(34.4 * s, 4.6), (34.4 * s, 2.4), (32.8 * s, 6.4), (34.4 * s, 7.2), (33.0 * s, 0.4), (32.6 * s, 11.4), (35.4 * s, 0.2), (34.2 * s, 13.2)])
M.objetivo("A", "Patio oeste", -16.6, 10.0, -11.0, 14.6, 0); M.objetivo("B", "Sala de turbinas", -4.4, 1.6, 4.4, 8.6, 0); M.objetivo("C", "Patio este", 11.0, 10.0, 16.6, 14.6, 0)
M.objetivo("D", "Sala de control", -5.6, -7.6, 5.6, -0.8, 4); M.objetivo("E", "Coronamiento", -6, -7.9, 6, -4.2, 8); M.objetivo("F", "Subestación", -4, 14.2, 4, 19.3, 0)
M.bomba("A", 5.0, -4.6, 4); M.bomba("B", 5.6, 11.4, 0)
M.aparicion((-34.4, 4.6, 0), (34.4, 4.6, 0), (-33, -10.2 + 5.2, 8), (33, -5.0, 8), (-13, -6, 4), (13, -6, 4), (-16.6, 7.6, 0), (16.6, 7.6, 0), (-3, -2, 0), (3, -2, 0), (-9, 22.6, 0), (9, 22.6, 0), (0, -9.4, 8), (0, 12, 0), (-35, 23, 0), (35, 23, 0))
M.tamano("chico", "Sólo la central", [(-18, 2.0, 0, 2.6, 2.7, "v"), (18, 2.0, 0, 2.6, 2.7, "v"), (-18.1, 16.4, 0, 3.6, 2.6, "v"), (18.1, 16.4, 0, 3.6, 2.6, "v"), (-17.6, -6, 4, 4.0, 2.7, "v"), (17.6, -6, 4, 4.0, 2.7, "v"), (-9.5, -9.5, 8, 1.7, 2.3, "v"), (9.5, -9.5, 8, 1.7, 2.3, "v"), (-9.5, -6, 8, 4.0, 3.0, "v"), (9.5, -6, 8, 4.0, 3.0, "v")], [-18, -12.5, 18, 24], 6, ["B", "D", "F"])
M.extra = {"centro": "B", "rutas_min": 4, "jugadores": [4, 12], "cielo": {"hdri": "kloofendal_48d_partly_cloudy_puresky", "fuerza": 1.45, "azimut": 200, "tope": 8.0}, "sol": {"az": 200, "alt": 50, "e": 4.6, "color": [1.0, 0.93, 0.82]}, "agua_color": [0.05, 0.22, 0.24], "expo": 0.55, "luz_k": 3.0, "relleno": 0.2,
           "tema": "Central hidroeléctrica", "lema": "Cuatro caminos: el coronamiento, detrás de la cascada, la sala de turbinas y el patio.", "luz_personaje": {"sol": [1.12, 1.05, 0.92], "sombra": [0.62, 0.66, 0.74]}, "sonido": "agua",
           "agua": [{"tipo": "quieta", "rect": [-120, -167, 120, -12.65], "y": 6.45}, {"tipo": "rio", "rect": [-60, 24, 60, 136], "y": -2.2}, {"tipo": "canal", "rect": [-25.85, -3.6, -18.15, 24], "y": -2.2}, {"tipo": "canal", "rect": [18.15, -3.6, 25.85, 24], "y": -2.2}],
           "caidas_agua": [{"x0": a * s - 1.6, "x1": a * s + 1.6, "z": -4.15, "y": 7.25, "abajo": -2.2, "sale": 2.3} for s in (-1, 1) for a in (20.2, 23.9)], "rejilla_sol": True}
M.zona("esc", [-130, -170, 130, 140], -10, 60, 34, "lejos")
M.foto("portada", [-31, 11.6, 21.5], [-9, 5.0, -3], 20); M.foto("turbinas", [-16.8, 5.7, -3.2], [4, 1.0, 5.5], 17); M.foto("cascada", [-27.6, 2.2, 8.2], [-20.4, 3.4, -4], 18); M.foto("galeria", [-27.2, 5.7, -6.8], [-14, 5.2, -5.4], 17)
M.foto("control", [-5.4, 5.75, -7.4], [2, 4.9, -1.5], 15); M.foto("coronamiento", [-30, 10.2, -5.2], [0, 9.0, -8.4], 18); M.foto("patio", [-16.8, 2.4, 22.8], [0, 2.2, 12], 16); M.foto("compuertas", [-8.8, 9.75, -8.7], [3, 9.0, -10.6], 15); M.foto("canal", [-29.5, 2.3, 17.5], [-18, 2.4, 2], 18)
M.guardar()
