"""HOSPITAL SAN TELMO (de noche; alas con luz y alas en penumbra, nunca a oscuras). 66 × 32 m, dos plantas, simétrico girando 180°. Rutas de base a base:
  PATIO (y 0): hall → galería → patio interno al aire libre, con escaleras a la terraza.
  ALA NORTE y ALA SUR (y 0): farmacia → quirófano → guardia → sala del otro lado (una bien iluminada y la otra en emergencia, para cada equipo).
  ARRIBA (y 4): internación → terraza al aire libre alrededor del patio.
Uso: python3 hospital.py && python3 validar.py hospital"""
from kit import Mapa
import piezas as Z
import math
M = Mapa("hospital", "HOSPITAL SAN TELMO", [-35, -18, 70, 36], {"PB": 0.0, "P1": 4.0}, 3.9, semilla=33, ppm=70)
def g(s, r): return r if s > 0 else (r + 180) % 360
OP = {"n": "s", "s": "n", "e": "o", "o": "e"}
def D(s, l): return l if s > 0 else OP[l]
def Q(s, x0, z0, x1, z1): a = sorted((x0 * s, x1 * s)); b = sorted((z0 * s, z1 * s)); return a[0], b[0], a[1], b[1]
HO = ("friso_hosp", 1.2, "pared_hosp"); QU = ("azulejo_verde", 2.0, "pared_hosp"); FA = ("friso_azul", 1.2, "pared_lab"); EXT = "pared_ext"
LO = {1: "oeste", -1: "este"}

# ================================================================= PLANTA BAJA
def rq(n, s, a, b, c, d, mp, e): return (n, *Q(s, a, b, c, d), mp, e)
R = []
for s in (1, -1):
    o = LO[s]; R += [rq("Hall " + o, s, -24, -7, -13, 7, "baldosa_clara", "h"), rq("Farmacia " + o, s, -24, -16, -13, -7, "vinilico_azul", "f"), rq("Sala " + o, s, -24, 7, -13, 16, "vinilico_verde", "h"),
                     rq("Quirófano " + o, s, -13, -16, 0, -10, "vinilico_verde", "q"), rq("Guardia " + o, s, 0, -16, 13, -10, "vinilico_gris", "h"), rq("Galería " + o, s, -13, -10, -9, 10, "baldosa_damero", "g"), rq("Galería " + ("norte" if s > 0 else "sur"), s, -9, -10, 9, -6.5, "baldosa_damero", "g")]
P = M.planta(y=0, h=3.5, rooms=R, estilos={"h": HO, "f": FA, "q": QU, "g": ("friso_hosp", 1.0, "pared_hosp")}, ext=EXT, techo=False, losa=0.3)
P.abierto("Galería oeste", "Galería norte"); P.abierto("Galería oeste", "Galería sur"); P.abierto("Galería este", "Galería norte"); P.abierto("Galería este", "Galería sur")
for s in (1, -1):
    P.puerta(-24 * s, 0, 2.4, "paso", 2.5); P.puerta(-13 * s, -4.2 * s, 1.9); P.puerta(-13 * s, 4.2 * s, 1.9); P.puerta(-16.4 * s, -7 * s, 1.6); P.puerta(-19.4 * s, 7 * s, 1.6)
    P.puerta(-24 * s, -10.4 * s, 1.6); P.puerta(-13 * s, -13 * s, 1.6); P.puerta(-13 * s, -8.5 * s, 1.5); P.puerta(-24 * s, 10.4 * s, 1.6); P.puerta(-13 * s, 13 * s, 1.6); P.puerta(-13 * s, 8.5 * s, 1.5)
    P.puerta(-4.6 * s, -10 * s, 1.6); P.puerta(6.4 * s, -10 * s, 1.6); P.puerta(0, -13 * s, 1.6)
    P.puerta(-9 * s, 0, 2.6, "paso", 2.6); P.ventana(-9 * s, -4 * s, 2.8); P.ventana(-9 * s, 4 * s, 2.8); P.puerta(-3.6 * s, -6.5 * s, 2.6, "paso", 2.6); P.ventana(-7.0 * s, -6.5 * s, 2.0)      # galería → patio
    P.ventana(-13 * s, 0, 3.0, "vidrio"); P.ventana(-24 * s, -4.2 * s, 2.4, "vidrio"); P.ventana(-24 * s, 4.2 * s, 2.4, "vidrio"); P.ventana(-11.0 * s, -10 * s, 1.8, "vidrio"); P.ventana(2.6 * s, -10 * s, 2.0); P.ventana(10.6 * s, -10 * s, 1.8)
    for x in (-19, -8, 4, 9.4): P.ventana(x * s, -16 * s, 1.8, "vidrio")
    P.ventana(-19 * s, 16 * s, 1.8, "vidrio")
P.armar(alto_amb=3.9)
for s in (1, -1):
    M.techo(*Q(s, -24.1, -16.1, -9, 16.1), 3.5, "cielorraso", 0.12) if False else None
    for q in ((-24.1, -16.1, -9.1, 14.4 - 0.0), (-24.1, 14.4, -22.4, 16.1), (-16.2, 14.4, -9.1, 16.1)): M.techo(*Q(s, *q), 3.5, "cielorraso", 0.12)
    M.techo(*Q(s, -9.1, -16.1, 9.1, -6.4), 3.5, "cielorraso", 0.12)

# patio interno (al aire libre)
M.piso(-9, -6.5, 9, 6.5, 0, "hormigon_claro", "Patio", 0.3); M.ambiente("Patio interno", -9, -6.5, 9, 6.5, 0, ext=True, alto=9, partir=(2, 1))
M.torno(0, 0, 0, [[2.1, 0], [2.1, 0.5], [2.2, 0.52], [2.2, 0.62], [1.85, 0.62], [1.85, 0.45], [0, 0.45]], "hormigon_claro", "y", 36, "cantero"); M.bloque(0, 0, 0, 3.6, 0.95, 3.6, tag="cantero"); M.cil(0, 0, 0.44, 3.6, 0.05, "tierra", False, "cantero")
[M.modelo("potted_plant_02", 0.95 * math.cos(q), 0.95 * math.sin(q), 0.45, 57 * q, esc=1.0 + 0.15 * (int(q * 7) % 3), solid=False) for q in (0.4, 1.7, 2.9, 4.0, 5.2)]; M.seg([0, 0.4, 0], [0.1, 2.4, 0.05], 0.22, "tronco", "arbol"); r = M.rnd
for k in range(9):
    a = k * 0.7; h = 2.2 + 0.25 * (k % 4); q = [math.cos(a) * (1.0 + 0.4 * (k % 3)), h + 0.9 + 0.3 * (k % 2), math.sin(a) * (1.0 + 0.4 * (k % 3))]; M.seg([0.08, h - 0.2, 0.04], q, 0.08, "tronco", "arbol"); M.seg(q, [q[0] * 1.5, q[1] + 0.7, q[2] * 1.4], 0.04, "tronco", "arbol"); M.seg(q, [q[0] * 1.3 + 0.3, q[1] + 0.4, q[2] * 1.6], 0.035, "tronco", "arbol")
for s in (1, -1):
    x0, z0, x1, z1 = Q(s, -7.6, 4.8, -1.4, 6.3); M.escalera(x0, z0, x1, z1, 0, 4, D(s, "e"), "metal", n="Escalera del patio", barandas="ambas"); M.piso(*Q(s, -1.4, 4.8, 0.2, 6.5), 4, "rejilla_piso", "Descanso", 0.12, "acero_estructura"); M.columna(0.08 * s, 4.92 * s, 0, 3.88, 0.12); M.baranda(-1.4 * s, 4.83 * s, 0.17 * s, 4.83 * s, 4); M.baranda(0.17 * s, 4.83 * s, 0.17 * s, 6.5 * s, 4)
    M.modelo("modular_street_seating", 5.4 * s, 3.9 * s, 0, g(s, 0), cubierta=True); M.cajon(-5.6 * s, 1.9 * s, 0, 1.2, 1.1, 1.2) if False else M.barrera(-5.4 * s, 1.6 * s, 0, 90, 1.8, "hormigon_claro"); M.modelo("potted_plant_02", 8.3 * s, 5.8 * s, 0, 30, solid=False); M.farola(6.2 * s, 6.1 * s, 0, 3.4, (0, -0.5 * s), 130, (1.0, 0.82, 0.6), 12)

# ================================================================= muebles de planta baja
for s in (1, -1):
    # hall: mostrador, sillas
    M.mueble([Z.B(0, 0, 0, 0.7, 1.05, 4.2, "madera_noble"), Z.B(-0.04, 0, 1.05, 0.86, 0.06, 4.3, "equipo_blanco"), Z.B(0.36, 0, 0.3, 0.02, 0.4, 4.1, "friso_hosp"), Z.INV(0, 0, 0, 0.8, 1.12, 4.2)], -17.4 * s, 0, 0, g(s, 0), True, "mostrador"); M.modelo("television_02", -17.5 * s, 1.2 * s, 1.11, g(s, 270), solid=False); M.modelo("classic_laptop", -17.5 * s, -0.9 * s, 1.11, g(s, 270), solid=False)
    M.modelo("modular_street_seating", -20.6 * s, 5.9 * s, 0, g(s, 180), cubierta=False) if False else None
    for z in (-5.6, -4.9): M.modelo("SchoolChair_01", (-22.8 + (z + 5.6)) * s, -6.2 * s, 0, g(s, 0), solid=False)
    M.modelo("potted_plant_02", -23.4 * s, 6.3 * s, 0, 10, solid=False); M.modelo("wheelchair_01", -21.4 * s, 3.4 * s, 0, g(s, 130), cubierta=True); M.modelo("WetFloorSign_01", -14.6 * s, 1.4 * s, 0, g(s, 60), solid=False); M.cajon(-20.8 * s, -3.4 * s, 0, 1.2, 1.1, 1.0, 0, m="carton")
    M.cartel("RECEPCIÓN", -13.12 * s, 0, 2.55, g(s, 90), 2.6, 0.42, "cartel_verde", "HOSPITAL SAN TELMO"); M.cartel("GUARDIA", -13 * s + 0.12 * s, -4.2 * s, 2.5, g(s, 270), 1.4, 0.34, "cartel_rojo")
    # farmacia: góndolas que arman dos pasillos
    M.modelo("steel_frame_shelves_03", -20.4 * s, -13.0 * s, 0, g(s, 90), cubierta=True); M.modelo("steel_frame_shelves_03", -17.4 * s, -13.9 * s, 0, g(s, 90), cubierta=True); M.modelo("steel_frame_shelves_01", -23.6 * s, -13.6 * s, 0, g(s, 90)); M.modelo("drawer_cabinet", -21.6 * s, -7.45 * s, 0, g(s, 180)); M.modelo("cardboard_box_01", -14.0 * s, -15.4 * s, 0, 15, solid=False); M.modelo("cardboard_box_01", -14.5 * s, -15.5 * s, 0, 100, solid=False)
    M.cajon(-20.6 * s, -9.6 * s, 0, 1.1, 1.05, 0.9, 0, m="carton"); Z.cruz(M, -24.2 * s, -10.4 * s, 2.95, 90)
    # sala (con la escalera a la internación)
    Z.cama_hosp(M, -23.3 * s, 13.0 * s + 0.0, 0, g(s, 270), "sabana_verde") if False else None
    for z in (8.6,): Z.cama_hosp(M, -22.4 * s, z * s, 0, g(s, 270)) if False else None
    Z.cama_hosp(M, -16.0 * s, 9.3 * s, 0, g(s, 0)); Z.biombo(M, -17.4 * s, 9.6 * s, 0, 2.0, 90); Z.cama_hosp(M, -21.8 * s, 9.0 * s, 0, g(s, 0)) if False else M.modelo("metal_office_desk", -22.4 * s, 8.1 * s, 0, g(s, 0), cubierta=True); M.modelo("metal_tool_chest", -14.0 * s, 15.4 * s, 0, g(s, 180))
    x0, z0, x1, z1 = Q(s, -22.4, 14.4, -16.2, 15.82); M.escalera(x0, z0, x1, z1, 0, 4, D(s, "o"), "hormigon", "peldano_hormigon", "hormigon_claro", "der", n="Escalera de internación")
    # quirófano: mesa con cialítica, tableros, camilla
    Z.quirofano(M, -7.6 * s, -13.2 * s, 0, 0); M.modelo("chemistry_set", -11.8 * s, -15.45 * s, 0.9, g(s, 0), solid=False); Z.mesa(M, -11.6 * s, -15.45 * s, 0, 2.2, 0.7, 0.9, 0, "equipo_blanco"); Z.biombo(M, -10.6 * s, -12.6 * s, 0, 2.0, 90, "sabana_verde"); Z.mesa(M, -3.4 * s, -15.45 * s, 0, 2.0, 0.7, 0.9, 0, "equipo_blanco"); M.modelo("industrial_microscope", -3.6 * s, -15.45 * s, 0.9, g(s, 180), solid=False); M.modelo("medical_box", -2.8 * s, -15.4 * s, 0.9, 10, solid=False); M.modelo("industrial_storage_cart", -2.4 * s, -11.6 * s, 0, 0, cubierta=True)
    # guardia: camas con cortinas
    for k, x in enumerate((2.4, 5.6, 8.8, 11.9)): Z.cama_hosp(M, x * s, -14.85 * s, 0, g(s, 0), "sabana_verde" if k % 2 else "tela_azul")
    for x in (4.0, 10.35): Z.biombo(M, x * s, -14.7 * s, 0, 2.0, 90)
    M.modelo("wheelchair_01", 10.4 * s, -11.2 * s, 0, g(s, 200), cubierta=True); M.cajon(3.0 * s, -11.4 * s, 0, 1.2, 1.1, 0.9, 0, m="chapa_blanca") if False else Z.mesa(M, 3.2 * s, -11.6 * s, 0, 1.6, 0.8, 0.95, 0, "equipo_blanco")
    # galería: bancos y camillas
    Z.cama_hosp(M, -12.3 * s, -0.2 * s, 0, 0, "sabana", False) if False else M.modelo("painted_wooden_bench", -12.55 * s, 0, 0, g(s, 90)); M.modelo("metal_trash_can", -9.7 * s, -9.5 * s, 0, 0, solid=False); Z.cama_hosp(M, 2.6 * s, -9.2 * s, 0, 90, "sabana", False); M.modelo("korean_fire_extinguisher_01", -12.7 * s, 6.4 * s, 0, g(s, 90), solid=False)
    # ---- luces: el ala norte del oeste (y la sur del este) bien iluminada; la otra mitad en emergencia
    W = (0.93, 0.98, 1.0); T2 = (0.80, 0.95, 0.92)
    for z in (-3.6, 3.6): M.tubo_luz(-18.6 * s, z * s, 3.4, 1.8, "x", 60, W)
    M.tubo_luz(-20.4 * s, -10.4 * s, 3.4, 1.6, "x", 55, W); M.tubo_luz(-15.6 * s, -12.6 * s, 3.4, 1.6, "x", 0, W, on=False); M.tubo_luz(-19.4 * s, 11.6 * s, 3.4, 1.6, "x", 34, T2); M.tubo_luz(-3.6 * s, -12.8 * s, 3.4, 1.6, "x", 40, W)
    M.tubo_luz(4.0 * s, -12.6 * s, 3.4, 1.6, "x", 0, W, on=False); M.tubo_luz(9.6 * s, -12.6 * s, 3.4, 1.6, "x", 26, T2); M.caja(1.2 * s, -15.92 * s, 2.7, 0.4, 0.16, 0.1, "luz_emergencia", False, 0, "luminaria"); M.luz("foco", 1.2 * s, -15.6 * s, 2.7, 16, [1.0, 0.22, 0.14], 7)
    M.tubo_luz(-11.0 * s, -5.0 * s, 3.4, 1.4, "z", 44, W); M.tubo_luz(-11.0 * s, 5.0 * s, 3.4, 1.4, "z", 22, T2); M.tubo_luz(4.4 * s, -8.2 * s, 3.4, 1.4, "x", 0, W, on=False); M.tubo_luz(-4.4 * s, -8.2 * s, 3.4, 1.4, "x", 36, W); M.cartel("SALIDA", -12.86 * s, 4.2 * s, 2.5, g(s, 270), 0.9, 0.3, "cartel_verde"); M.luz("foco", -12.5 * s, 4.2 * s, 2.6, 4, [0.3, 1.0, 0.5], 4)

# ================================================================= PLANTA ALTA (y 4): internación
R = []
for s in (1, -1): o = LO[s]; R += [rq("Terapia " + o, s, -24, -16, -13, -5, "vinilico_azul", "f"), rq("Estar " + o, s, -24, -5, -13, 5, "vinilico_gris", "h"), rq("Internación " + o, s, -24, 5, -13, 16, "vinilico_verde", "h")]
P = M.planta(y=4, h=3.2, rooms=R, estilos={"h": HO, "f": FA}, ext=EXT, techo=True, losa=0.3)
for s in (1, -1):
    P.puerta(-13 * s, 0, 2.2, "puerta", 2.4); P.puerta(-13 * s, -12.6 * s, 1.6); P.puerta(-13 * s, 10.4 * s, 1.6); P.puerta(-17.6 * s, -5 * s, 1.6); P.puerta(-17.6 * s, 5 * s, 1.6)
    P.ventana(-13 * s, -8.2 * s, 2.4); P.ventana(-13 * s, 7.0 * s, 2.0); P.ventana(-13 * s, 3.2 * s, 1.6); P.ventana(-13 * s, -3.2 * s, 1.6)
    for z in (-12, -8, -2.4, 2.4, 9): P.ventana(-24 * s, z * s, 2.0, "vidrio")
    P.ventana(-18.5 * s, -16 * s, 2.2, "vidrio")
P.armar(sin_piso=["Internación oeste", "Internación este"], alto_amb=3.6)
for s in (1, -1):
    for q in ((-24, 5, -13, 14.4), (-24, 14.4, -22.4, 16), (-16.2, 14.4, -13, 16), (-22.4, 15.82, -16.2, 16)): M.piso(*Q(s, *q), 4, "vinilico_verde", "Internación" if q[3] == 14.4 else "", 0.3)
    M.baranda(-22.4 * s, 14.37 * s, -16.2 * s, 14.37 * s, 4, "baranda_gris"); M.baranda(-16.17 * s, 14.4 * s, -16.17 * s, 15.8 * s, 4, "baranda_gris")
    for z in (-14.6, -10.2): Z.cama_hosp(M, -22.75 * s, z * s, 4, g(s, 270), "tela_azul")
    Z.biombo(M, -22.6 * s, -12.4 * s, 4, 2.0, 0); Z.cama_hosp(M, -15.8 * s, -14.8 * s, 4, g(s, 0)); Z.biombo(M, -17.6 * s, -9.4 * s, 4, 2.0, 0); M.modelo("drawer_cabinet", -21.4 * s, -5.45 * s, 4, g(s, 180))
    for z in (7.0,): Z.cama_hosp(M, -22.75 * s, z * s, 4, g(s, 270))
    Z.biombo(M, -22.6 * s, 8.8 * s, 4, 2.0, 0); Z.cama_hosp(M, -15.6 * s, 7.4 * s, 4, g(s, 90), "sabana", False) if False else M.modelo("wheelchair_01", -13.95 * s, 15.2 * s, 4, 40, cubierta=True); M.modelo("metal_office_desk", -19.6 * s, 11.6 * s, 4, 0, cubierta=True)
    M.modelo("sofa_02", -23.3 * s, 0, 4, g(s, 90), cubierta=True); M.modelo("round_wooden_table_01", -20.4 * s, 0, 4, 0, cubierta=True); M.modelo("potted_plant_02", -23.4 * s, 4.4 * s, 4, 0, solid=False); M.modelo("projector_screen", -14.0 * s, -4.4 * s, 4, g(s, 0), solid=False) if False else None
    M.tubo_luz(-18.6 * s, -11.4 * s, 7.1, 1.6, "x", 46, W); M.tubo_luz(-18.6 * s, 0, 7.1, 1.6, "z", 40, (1.0, 0.86, 0.66)); M.tubo_luz(-20.6 * s, 9.0 * s, 7.1, 1.6, "x", 26, T2); M.tubo_luz(-15.4 * s, 12.0 * s, 7.1, 1.6, "x", 0, W, on=False)
    M.techo(*Q(s, -24.2, -16.2, -12.8, 16.2), 7.32, "hormigon", 0.12, "hormigon_oscuro") if False else None
    M.caja(-18.5 * s, 0, 7.3, 11.6, 0.5, 32.6, "hormigon_claro", False, 0, "casco")

# ================================================================= TERRAZA (y 4), al aire libre alrededor del patio
for q in ((-13, -16.1, 13, -6.5), (-13, 6.5, 13, 16.1), (-13, -6.5, -9.0, 6.5), (9.0, -6.5, 13, 6.5)): M.piso(*q, 4, "hormigon_piso", "Terraza", 0.3)
M.ambiente("Terraza norte", -13, -16.1, 13, -6.5, 4, ext=True, alto=5, partir=(2, 1)); M.ambiente("Terraza sur", -13, 6.5, 13, 16.1, 4, ext=True, alto=5, partir=(2, 1))
for s in (1, -1):
    M.ambiente("Balcón " + LO[s], *Q(s, -13, -6.5, -9, 6.5), 4, ext=True, alto=5)
    M.caja(0, -16.05 * s, 4, 26, 1.12, 0.2, "hormigon_claro", True, 0, "pared"); M.caja(0, -16.05 * s, 5.12, 26, 0.06, 0.3, "chapa_gris", False, 0, "casco")
    for (a, b, c, d) in ((-8.97, -6.47, 8.97, -6.47), (-8.97, -6.47, -8.97, 6.47)): M.baranda(a * s, b * s, c * s, d * s, 4, "baranda_gris") if a == c else None
    for (a, c) in ((-9.0, -1.4), (0.2, 9.0)): M.baranda(a * s, 6.47 * s, c * s, 6.47 * s, 4, "baranda_gris")
    for (x, z, rr) in ((-8.6, -13.6, 0), (4.2, -13.9, 0)): M.modelo("exterior_aircon_unit", x * s, z * s, 4, g(s, rr), cubierta=True)
    # lucernario encendido (cobertura agachado), conductos y tanque
    M.caja(-2.6 * s, -11.2 * s, 4, 3.0, 0.7, 1.6, "hormigon_claro", True, 0, "lucernario", cubierta=True); M.malla([[(-2.6 + a * 1.4) * s, 4.7, (-11.2 + b * 0.7) * s] for a in (-1, 1) for b in (-1, 1)] + [[(-2.6 - 1.4) * s, 5.1, -11.2 * s], [(-2.6 + 1.4) * s, 5.1, -11.2 * s]], [[0, 2, 5, 4], [1, 4, 5, 3], [0, 4, 1], [2, 3, 5], [4, 5, 2, 0], [3, 5, 4, 1], [1, 4, 0], [5, 3, 2]], "ventana_calida", "lucernario")
    M.caja(8.4 * s, -9.6 * s, 4, 4.4, 1.05, 0.9, "chapa_gris", True, 0, "conducto", cubierta=True); M.torno(11.0 * s, -13.6 * s, 4, [[0.95, 0], [0.95, 2.0], [0.6, 2.25], [0, 2.3]], "chapa_blanca", "y", 28, "tanque"); M.bloque(11.0 * s, -13.6 * s, 4, 1.8, 2.3, 1.8, tag="tanque", metal=True); M.cajon(-11.2 * s, -10.6 * s, 4, 1.2, 1.1, 1.2); M.bolsas(-10.3 * s, 5.0 * s, 4, 1.9, 0.95, 0)
    M.aplique(-12.86 * s, 1.6 * s, 6.5, g(s, 90), 34); M.aplique(-12.86 * s, -11.2 * s, 6.5, g(s, 90), 34); M.aplique(-12.86 * s, 11.8 * s, 6.5, g(s, 90), 34); M.farola(0.6 * s, -15.6 * s, 4, 3.4, (0, 0.6 * s), 150, (1.0, 0.82, 0.6), 13)
    M.antena_ = Z.antena(M, 12.2 * s, -15.2 * s, 4, 4.0) if s > 0 else None
M.bloque(12.2, -15.2, 4, 0.5, 4, 0.5, tag="columna")

# ================================================================= BASES: playa de ambulancias (al aire libre)
for s, n in ((1, "oeste"), (-1, "este")):
    M.piso(*Q(s, -34, -13, -24, 13), 0, "asfalto", "Playa de ambulancias", 0.3); M.ambiente("Ambulancias " + n, *Q(s, -34, -13, -24, 13), 0, ext=True, alto=8, partir=(1, 2))
    M.pared("v", -34.1 * s, -13.2, 13.2, 0, 3.0, "ladrillo", 0.25, [], "ladrillo"); M.pared("h", -13.1 * s, *sorted((-34.2 * s, -23.9 * s)), 0, 3.0, "ladrillo", 0.25, [], "ladrillo"); M.pared("h", 13.1 * s, *sorted((-34.2 * s, -23.9 * s)), 0, 3.0, "ladrillo", 0.25, [], "ladrillo")
    M.caja(-34.1 * s, 0, 3.0, 0.36, 0.1, 26.5, "hormigon_claro", False, 0, "casco")
    Z.ambulancia(M, -30.2 * s, -5.4 * s, 0, 0 if s > 0 else 180); Z.ambulancia(M, -29.6 * s, 9.8 * s, 0, 0 if s > 0 else 180); M.barrera(-26.6 * s, 3.4 * s, 0, 90, 2.0); M.barrera(-26.6 * s, -2.9 * s, 0, 90, 1.8); M.modelo("covered_car", -31.4 * s, -10.4 * s, 0, 90, cubierta=True); M.cajon(-26.2 * s, 7.4 * s, 0, 1.2, 1.1, 1.2)
    # alero de la entrada con letrero
    M.caja(-25.4 * s, 0, 2.95, 2.9, 0.22, 6.4, "hormigon_claro", False, 0, "alero"); M.caja(-26.86 * s, 0, 2.9, 0.06, 0.32, 6.4, "pintura_roja", False, 0, "alero"); M.cartel("URGENCIAS", -26.92 * s, 0, 3.25, g(s, 90), 3.6, 0.6, "cartel_rojo", "HOSPITAL SAN TELMO"); M.tubo_luz(-25.4 * s, 0, 2.92, 2.4, "z", 50, W); Z.cruz(M, -24.2 * s, 4.6 * s, 5.8, 90, 1.5)
    for z in (-2.95, 2.95): M.columna(-26.6 * s, z * s, 0, 2.95, 0.16)
    for z in (-6.8, -4.0, 8.4, 11.2): M.caja(-30.0 * s, z * s, 0.0, 5.4, 0.004, 0.1, "pintura_blanca", False, 0, "piso_pintado")
    M.farola(-33.6 * s, 2.4 * s, 0, 5.2, (1.0 * s, 0), 260, (1.0, 0.82, 0.6), 16)

# ================================================================= CIUDAD de noche alrededor (no se pisa)
M.caja(0, 0, -0.36, 150, 0.04, 130, "asfalto", False, 0, "terreno", esc="esc")
for k in range(34):
    a = k / 34 * 2 * math.pi + 0.05; R_ = 50 + 14 * ((k * 7) % 5) / 5; x, z = math.cos(a) * R_ * 1.15, math.sin(a) * R_ * 0.85; w, d, h = 9 + (k * 5) % 6, 9 + (k * 3) % 5, 9 + ((k * 11) % 9) * 2.4
    Z.edificio(M, x, z, -0.3, w, h, d, "fachada_" + "abc"[(k * 7) % 3], M.rnd)

# ================================================================= JUEGO
for s, t in ((1, "A"), (-1, "B")): M.equipo(t, 90 if s > 0 else 270, 0, [(-28.6 * s, 0.4 * s), (-30.6 * s, 2.0 * s), (-30.6 * s, -1.6 * s), (-32.4 * s, 0.2 * s), (-28.8 * s, 4.0 * s), (-31.4 * s, 5.4 * s), (-26.0 * s, -8.0 * s), (-32.6 * s, -2.6 * s)])
M.objetivo("A", "Quirófano oeste", -12, -15.0, -1.2, -10.6, 0); M.objetivo("B", "Patio interno", -4.5, -4.2, 4.5, 4.2, 0); M.objetivo("C", "Quirófano este", 1.2, 10.6, 12, 15.0, 0); M.objetivo("D", "Terraza norte", -6, -15, 6, -8, 4); M.objetivo("E", "Terraza sur", -6, 8, 6, 15, 4)
M.bomba("A", 6.6, -12.2, 0); M.bomba("B", 7.0, 3.0 - 0.6, 0) if False else M.bomba("B", 7.6, 1.2, 0)
M.aparicion((-28.6, 0.4, 0), (28.6, -0.4, 0), (-18.6, -9.2, 0), (18.6, 9.2, 0), (-19.6, 12.6, 0), (19.6, -12.6, 0), (-18.6, -2.4, 4), (18.6, 2.4, 4), (-19.8, -11.4, 4), (19.8, 11.4, 4), (-5.4, -11.4, 0), (5.4, 11.4, 0), (-5.6, 8.4, 4), (5.6, -8.0, 4), (-11, 8.0, 0), (11, -8.0, 0), (-10.8, -3, 4), (10.8, 3, 4))
M.tamano("chico", "Patio y alas", [(-13, -4.2, 0, 1.9, 2.3, "v"), (-13, 4.2, 0, 1.9, 2.3, "v"), (13, -4.2, 0, 1.9, 2.3, "v"), (13, 4.2, 0, 1.9, 2.3, "v"), (-13, -13, 0, 1.6, 2.3, "v"), (-13, 13, 0, 1.6, 2.3, "v"), (13, -13, 0, 1.6, 2.3, "v"), (13, 13, 0, 1.6, 2.3, "v"), (-13, -8.5, 0, 1.5, 2.3, "v"), (-13, 8.5, 0, 1.5, 2.3, "v"), (13, -8.5, 0, 1.5, 2.3, "v"), (13, 8.5, 0, 1.5, 2.3, "v"),
                                          (-13, 0, 4, 2.2, 2.4, "v"), (13, 0, 4, 2.2, 2.4, "v"), (-13, -12.6, 4, 1.6, 2.3, "v"), (13, 12.6, 4, 1.6, 2.3, "v"), (-13, 10.4, 4, 1.6, 2.3, "v"), (13, -10.4, 4, 1.6, 2.3, "v"), (-13, -8.2, 4, 2.4, 2.1, "v"), (13, 8.2, 4, 2.4, 2.1, "v"), (-13, 7.0, 4, 2.0, 2.1, "v"), (13, -7.0, 4, 2.0, 2.1, "v")], [-13, -16, 13, 16], 8, ["A", "B", "C"])
M.extra = {"centro": "B", "rutas_min": 4, "jugadores": [4, 12], "cielo": {"hdri": "qwantani_night_puresky", "fuerza": 0.11, "azimut": 140, "tope": 1.2, "tinte": [0.45, 0.72, 1.55]}, "relleno": 0.10, "sol": {"az": 140, "alt": 48, "e": 0.8, "color": [0.56, 0.72, 1.0], "tam": 0.8}, "expo": 0.85, "luz_k": 3.2,
           "tema": "Hospital de noche", "lema": "Alas con luz, alas en penumbra y un patio que lo decide todo.", "luz_personaje": {"sol": [0.94, 0.97, 0.98], "sombra": [0.44, 0.50, 0.58]}, "sonido": "interior"}
M.zona("esc", [-90, -90, 90, 90], -3, 60, 30, "lejos")
M.foto("portada", [-15.8 + 3.4, 6.6, 9.4], [4, 1.6, -4.5], 18); M.foto("patio", [-8.2, 1.75, 3.4], [4, 2.0, -3.5], 15); M.foto("hall", [-23.2, 1.75, 5.6], [-14, 1.3, -3], 14); M.foto("quirofano", [-12.3, 1.75, -10.7], [-4, 1.1, -15], 14); M.foto("guardia", [0.7, 1.75, -10.8], [11, 0.9, -14.6], 14)
M.foto("internacion", [-13.6, 5.7, 13.4], [-23, 4.8, 7.4], 14); M.foto("terraza", [-12.2, 5.8, -7.2], [8, 4.6, -13], 16); M.foto("ambulancias", [-33.2, 2.0, 4.6], [-24, 2.0, -1.6], 15)
M.guardar()
