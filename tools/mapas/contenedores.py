"""PATIO 9 (mapa CHICO, encuentros rápidos): playa de contenedores de un puerto al atardecer, bajo una grúa pórtico con un contenedor colgado.
36 × 24 m, simétrico girando 180° (las dos bases ven lo mismo). Tres carriles + uno por arriba:
  NORTE: contenedor largo que se cruza por adentro · CENTRO: contenedor cruzado con escaleras y techo · SUR: garita con dos puertas ·
  ARRIBA: techos unidos por dos pasarelas (rápido y con vista, pero expuesto; se baja de un salto por las puntas).
Uso: python3 tools/mapas/contenedores.py && python3 tools/mapas/validar.py contenedores"""
from kit import Mapa
M = Mapa("contenedores", "PATIO 9", [-20, -14, 40, 28], {"PB": 0.0, "TECHO": 2.59}, 2.6, semilla=9, ppm=70)
H = 2.59
def par(f):
    """Ejecuta f(s) para s = +1 y −1: la segunda vez con todo girado 180°."""
    for s in (1, -1): f(s)
def G(s, r): return r if s > 0 else (r + 180) % 360
LADO = {"n": "s", "s": "n", "e": "o", "o": "e"}
def D(s, l): return l if s > 0 else LADO[l]

# ---------------------------------------------------------------- piso del patio
M.piso(-18, -12, 18, 12, 0.0, "asfalto", "Patio", losa=0)
for x0, z0, x1, z1 in ((-60, -60, -18, 60), (18, -60, 60, 60), (-18, -60, 18, -12), (-18, 12, 18, 60)):       # playa alrededor (no se pisa)
    M.caja((x0 + x1) / 2, (z0 + z1) / 2, -0.03, x1 - x0, 0.02, z1 - z0, "asfalto", False, 0, "suelo_lejos", esc="esc")
for x0, z0, x1, z1, n in ((-18, -12, -6, 0, "Entrada oeste"), (-18, 0, -6, 12, "Garita oeste"), (-6, -12, 6, 0, "Cruce norte"), (-6, 0, 6, 12, "Cruce sur"), (6, -12, 18, 0, "Garita este"), (6, 0, 18, 12, "Entrada este")):
    M.ambiente(n, x0, z0, x1, z1, 0.0, alto=9.0, ext=True, partir=(2, 2))
# líneas pintadas
for z in (-6.0, 6.0): M.franja(-17.5, z - 0.05, 17.5, z + 0.05, 0.0, "pintura_amarilla")
for x in (-9.0, 9.0): M.franja(x - 0.05, -11.8, x + 0.05, 11.8, 0.0, "pintura_blanca")
M.pintado("9", 0, 5.3, 0, 1.6, 1.8); M.pintado("9", 0, -5.3, 0, 1.6, 1.8, 180)
M.pintado("OESTE", -15.8, 5.0, 0, 3.0, 0.8, 90, "pintura_amarilla"); M.pintado("ESTE", 15.8, -5.0, 0, 3.0, 0.8, -90, "pintura_amarilla")
M.franja(-3.6, -3.7, 3.6, -3.45, 0.0); M.franja(-3.6, 3.45, 3.6, 3.7, 0.0)

# ---------------------------------------------------------------- borde: pilas de contenedores (nadie sale; lo que se ve atrás)
import itertools
def pila(x, z, rot, n, largo=6.06):
    for k in range(n): M.contenedor(x, z, k * H, rot, largo=largo, detalle=k < 2)
alturas = itertools.cycle([2, 3, 2, 3, 3, 2, 3])
for k in range(3):
    pila(-12.35 + k * 12.35, -13.25, 0, next(alturas), 12.19); pila(-12.35 + k * 12.35, 13.25, 180, next(alturas), 12.19)
for z in (-9.1, -3.0, 3.1, 9.2):
    pila(-19.25, z, 90, next(alturas)); pila(19.25, -z, 270, next(alturas))
for (x, z) in ((-18.0, -12.0), (18.0, 12.0), (-18.0, 12.0), (18.0, -12.0)): M.bloque(x, z, 0, 0.5, 4, 0.5)
for x, z, r, n in ((-28, -30, 0, 4), (-12, -34, 0, 3), (6, -29, 0, 5), (24, -33, 0, 4), (-34, -8, 90, 4), (-33, 12, 90, 3), (34, -10, 90, 5), (33, 14, 90, 3), (-20, 30, 0, 4), (4, 33, 0, 3), (22, 29, 0, 5)):
    for k in range(n): M.contenedor(x, z, k * H, r, largo=12.19, detalle=False, esc="esc")

# ---------------------------------------------------------------- centro: contenedor cruzado, dos escaleras y techo
M.contenedor(0, 0, 0, 90, "cont_naranja", abre="ab", techo_transitable=True, marca="NORDELTA")
def centro(s):
    # escalera pegada al costado, descanso y techo; la de A sube hacia el norte por el oeste, la de B hacia el sur por el este
    M.escalera(-2.82 * s, 2.75 * s, -1.36 * s, -1.15 * s, 0, H, D(s, "n"), "metal", barandas="izq", n="Escalera central")
    M.piso(-2.82 * s, -1.15 * s, -1.22 * s, -2.95 * s, H, "rejilla_piso", "Descanso central", losa=0.1, m_losa="acero_estructura")
    M.baranda(-2.8 * s, -1.15 * s, -2.8 * s, -2.95 * s, H); M.baranda(-2.8 * s, -2.95 * s, -1.22 * s, -2.95 * s, H)
    M.columna(-2.68 * s, -2.8 * s, 0, H - 0.1, 0.14)
    M.baranda(-1.17 * s, -1.05 * s, -1.17 * s, 2.98 * s, H)                      # costado del techo sobre la escalera
    M.baranda(-1.17 * s, 2.98 * s, -0.72 * s, 2.98 * s, H, paso=0.5); M.baranda(0.72 * s, 2.98 * s, 1.17 * s, 2.98 * s, H, paso=0.5)
    # pasarela al techo del contenedor largo
    M.piso(-0.72, -3.03 * s, 0.72, -7.28 * s, H, "rejilla_piso", "Pasarela", losa=0.08, m_losa="acero_estructura")
    for lx in (-0.7, 0.7): M.baranda(lx, -3.0 * s, lx, -7.25 * s, H)
    for lx in (-0.62, 0.62): M.viga([lx, H - 0.3, -3.0 * s], [lx, H - 0.3, -7.28 * s], 0.2, 0.12, "amarillo_grua")
par(centro)

# ---------------------------------------------------------------- carril con el contenedor largo que se cruza por adentro
def largo(s):
    x, z = -4.5 * s, -8.5 * s
    M.contenedor(x, z, 0, 0 if s > 0 else 180, "cont_azul" if s > 0 else "cont_rojo", largo=12.19, abre="ab", techo_transitable=True, marca="AUSTRAL" if s > 0 else "POLAR LÍNEAS")
    x0, x1 = -10.6, 1.6                                                      # (lado s > 0)
    # escalera de la base: pegada al costado que da al patio, con descanso a la altura del techo
    M.escalera(-10.5 * s, -7.24 * s, -6.5 * s, -5.88 * s, 0, H, D(s, "e"), "metal", barandas="der", n="Escalera de la base")
    M.piso(-6.5 * s, -7.28 * s, -5.1 * s, -5.88 * s, H, "rejilla_piso", "Descanso", losa=0.1, m_losa="acero_estructura")
    M.baranda(-6.5 * s, -5.91 * s, -5.13 * s, -5.91 * s, H); M.baranda(-5.13 * s, -5.91 * s, -5.13 * s, -7.28 * s, H); M.seg([-5.25 * s, H - 0.12, -6.0 * s], [-5.25 * s, H - 0.95, -7.24 * s], 0.07, 'acero_estructura', 'estructura', True); M.seg([-6.35 * s, H - 0.12, -6.0 * s], [-6.35 * s, H - 0.95, -7.24 * s], 0.07, 'acero_estructura', 'estructura', True)
    # barandas del techo (la punta del centro queda abierta: se baja de un salto)
    zi, zo = -7.33 * s, -9.67 * s
    M.baranda(x0 * s, zo, x1 * s, zo, H)
    M.baranda(x0 * s, zi, -6.5 * s, zi, H); M.baranda(-5.13 * s, zi, -0.72 * s, zi, H); M.baranda(0.72 * s, zi, x1 * s, zi, H, paso=0.8)
    M.baranda(x0 * s, zo, x0 * s, zi, H, paso=0.9)
    M.caidas.append({"rect": sorted([x1 * s - 0.5, x1 * s + 0.2]) [0:1] + [min(zi, zo) - 0.1] + [max(x1 * s - 0.5, x1 * s + 0.2)] + [max(zi, zo) + 0.1], "y": H})
    M.franja((x1 - 0.35) * s, zo, (x1 - 0.05) * s, zi, H)
    # coberturas arriba y adentro
    M.bolsas(-8.4 * s, -9.0 * s, H, 1.0, 0.8, 90); M.cajon(-3.2 * s, -7.85 * s, H, 0.8, 0.9, 0.7)
    M.cajon(-7.6 * s, -9.1 * s, 0.0, 0.9, 1.1, 0.8, 0); M.palet(-1.6 * s, -7.95 * s, 0.0, 1.0, 0)
    M.tubo_luz(x - 2.6 * s, z, H - 0.12, e=60, color=(1.0, 0.86, 0.62), rango=7); M.tubo_luz(x + 2.8 * s, z, H - 0.12, e=60, color=(1.0, 0.86, 0.62), rango=7)
par(largo)

# ---------------------------------------------------------------- base, coberturas y garita
def base(s):
    M.contenedor(-12.3 * s, 0.2 * s, 0, G(s, 90), "cont_verde" if s > 0 else "cont_gris", marca="ANDINA CARGO" if s > 0 else "TRANSUR")
    # campo medio
    M.contenedor(-6.6 * s, 3.4 * s, 0, 0 if s > 0 else 180, "cont_celeste" if s > 0 else "cont_amarillo", abre="aL" , marca="MAREJADA")
    M.cajon(-6.9 * s, -2.2 * s, 0, 1.2, 1.15, 1.2, 0); M.cajon(-6.9 * s, -3.4 * s, 0, 1.2, 1.15, 1.2, 0); M.cajon(-6.9 * s, -2.8 * s, 1.15, 1.1, 0.95, 1.1, 8 * s)
    M.barrera(-4.3 * s, -1.0 * s, 0, 90, 2.0)
    M.barrera(-10.6 * s, -4.2 * s, 0, 0, 2.0)
    M.palet(-14.2 * s, 5.4 * s, 0, 1.1, 90); M.palet(-14.2 * s, 4.1 * s, 0, 1.1, 90)
    M.tambores(-16.9 * s, -10.9 * s, 0, 3); M.modelo("old_tyre", -16.4 * s, 10.9 * s, 0, 30, solid=False)
    M.cajon(-3.6 * s, 10.4 * s, 0, 1.2, 1.1, 1.1, 0); M.cajon(-3.6 * s, 6.5 * s, 0, 1.0, 1.0, 1.0, 0)
    M.modelo("metal_trash_can", -11.9 * s, 7.4 * s, 0, G(s, 0), cubierta=True)
    M.modelo("concrete_road_barrier_02", 3.9 * s, -11.2 * s, 0, 0, cubierta=True); M.modelo("concrete_road_barrier_02", 4.4 * s, -5.6 * s, 0, 90, cubierta=True)
    # GARITA (5,5 × 4 m) contra el borde: dos puertas y dos ventanas al carril
    x0, x1, z0, z1 = sorted((-11.0 * s, -5.5 * s)) + sorted((8.1 * s, 12.0 * s)); h = 2.75
    f = {"n": [], "s": [], "e": [], "o": []}
    f[D(s, "o")] = [(9.9 * s, 1.2, 2.15, "puerta")]; f[D(s, "e")] = [(9.9 * s, 1.2, 2.15, "puerta")]
    f[D(s, "n")] = [(-9.4 * s, 1.5, 2.05, "ventana", 1.0), (-7.0 * s, 1.5, 2.05, "ventana", 1.0)]
    M.recinto(x0, z0, x1, z1, 0, h, ("pared_baja", 1.1, "pared_lab"), "chapa_blanca", 0.16, f, "zocalo", lados="nsoe".replace(D(s, "s"), ""))
    M.caja((x0 + x1) / 2, 11.98 * s, 0, 5.5, h, 0.06, "pared_lab", False, 0, "pared")
    M.franja(x0, z0, x1, z1, 0.002, "vinilico_gris"); M.techo(x0 - 0.2, z0 - (0.35 if s > 0 else 0), x1 + 0.2, z1 + (0 if s > 0 else 0.35), h, "cielorraso", 0.16, "chapa_blanca", solid=True)
    M.modelo("metal_office_desk", -8.25 * s, 11.35 * s, 0, 0 if s < 0 else 180); M.modelo("classic_laptop", -8.6 * s, 11.35 * s, 0.788, G(s, 0), solid=False); M.modelo("wall_clock", -8.25 * s, 11.9 * s, 1.95, G(s, 0), solid=False, colgado=True)
    M.tubo_luz(-8.25 * s, 10.2 * s, h - 0.1, e=110)
    M.cartel("CONTROL " + ("OESTE" if s > 0 else "ESTE"), -8.2 * s, (8.1 - 0.12) * s, 2.2, G(s, 180), 2.2, 0.36, "cartel_azul", "PUERTO · PATIO 9")
    M.modelo("exterior_aircon_unit", -9.6 * s, 10.6 * s, h + 0.16, 0, solid=False); M.modelo("korean_fire_extinguisher_01", -10.7 * s, 8.4 * s, 0, 0, solid=False)
par(base)

# ---------------------------------------------------------------- grúa pórtico (hito: se ve desde todo el mapa) con un contenedor colgado
for s in (1, -1):
    for x in (-5.2, 5.2):
        M.reticulado([x, 0, 15.6 * s], [x, 13.4, 15.6 * s], 0.9, 0.12, "amarillo_grua", paso=1.6, esc="esc")
    M.viga([-5.2, 13.4, 15.6 * s], [5.2, 13.4, 15.6 * s], 0.9, 0.5, "amarillo_grua")
for x in (-1.6, 1.6): M.viga([x, 13.9, -18.0], [x, 13.9, 18.0], 1.1, 0.5, "amarillo_grua")
M.caja(0, 0, 14.9, 4.2, 0.9, 2.6, "metal_pintado", False, 0, "estructura"); M.caja(2.6, 1.8, 12.2, 1.8, 1.9, 2.0, "amarillo_grua", False, 0, "estructura")
for (x, z) in ((-0.9, -1.9), (0.9, -1.9), (-0.9, 1.9), (0.9, 1.9)): M.seg([x, 10.3, z], [x * 0.8, 14.9, z * 0.4], 0.05, "metal_negro", "estructura")
M.contenedor(0, 0, 7.4, 90, "cont_amarillo", marca="PATIO 9", esc="colgado"); M.caja(0, 0, 10.0, 2.2, 0.3, 5.6, "amarillo_grua", False, 0, "estructura")
# torres de luz y alumbrado encendido
for (x, z) in ((-17.4, -11.4), (17.4, 11.4)): M.farola(x, z, 0, 6.5, (1.2 if x < 0 else -1.2, 0), 900)
for (x, z) in ((-17.4, 11.4), (17.4, -11.4)): M.farola(x, z, 0, 6.5, (1.2 if x < 0 else -1.2, 0), 900)
M.aplique(-1.27, -3.4 + 0.6, 2.2, 90, 40); M.aplique(1.27, 3.4 - 0.6, 2.2, -90, 40)

# ---------------------------------------------------------------- juego
M.equipo("A", 90, 0, [(-16.6, 0.4), (-16.6, -2.0), (-16.6, 2.6), (-15.0, -4.6), (-15.6, 7.6), (-16.4, -6.4)])
M.equipo("B", 270, 0, [(16.6, -0.4), (16.6, 2.0), (16.6, -2.6), (15.0, 4.6), (15.6, -7.6), (16.4, 6.4)])
M.objetivo("A", "Contenedor norte", -10.6, -9.7, 1.6, -7.3, 0); M.objetivo("B", "La grúa", -3.4, -3.4, 3.4, 3.4, 0); M.objetivo("C", "Contenedor sur", -1.6, 7.3, 10.6, 9.7, 0)
M.bomba("A", 6.9, -5.4, 0); M.bomba("B", -6.9, 5.8, 0)
M.aparicion((-16.6, 0.4, 0), (16.6, -0.4, 0), (-8.2, 10.0, 0), (8.2, -10.0, 0), (-11.8, -8.5, 0), (11.8, 8.5, 0), (0, -10.8, 0), (0, 10.8, 0), (3.4, -8.6, 0), (-3.4, 8.6, 0), (-16.0, 9.6, 0), (16.0, -9.6, 0))
M.extra = {"centro": "B", "rutas_min": 3, "jugadores": [2, 8], "cielo": {"hdri": "industrial_sunset_puresky", "fuerza": 1.5, "azimut": 238}, "relleno": 0.20, "luz_k": 2.5,
           "sol": {"az": 238, "alt": 17, "e": 5.0, "color": [1.0, 0.72, 0.46]}, "tema": "Puerto al atardecer", "luz_personaje": {"sol": [1.10, 0.92, 0.72], "sombra": [0.55, 0.55, 0.66]},
           "lema": "Rápido y sin respiro: tres carriles, los techos y la grúa en el medio.", "sonido": "amb_wind", "expo": 0.45}
M.zona("esc", [-60, -60, 60, 60], -1, 40, 14, "lejos"); M.zona("colgado", [-3, -4, 3, 4], 5, 14, 40, "contenedor colgado")
M.foto("portada", [-15.5, 4.6, 9.6], [0.5, 2.4, -0.5], 19); M.foto("centro", [-9.2, 1.7, -5.3], [0, 1.6, 0], 18); M.foto("techo", [-9.8, 4.3, -8.5], [0.5, 2.9, -2], 17)
M.foto("garita", [-10.2, 1.65, 10.9], [-6.2, 1.5, 7.4], 15); M.foto("adentro", [-9.9, 1.65, -8.5], [1.5, 1.4, -8.5], 17); M.foto("arriba", [-22, 24, 26], [0, 0, 0], 24)
M.guardar()
