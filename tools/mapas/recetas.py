"""RECETAS de la torre: qué hay en cada sala, qué historia cuenta y qué luz invita a entrar. Las usa vestir.py (que busca el lugar sin tapar pasos).
Regla del dueño (25/12/2026): cuartos de personas de verdad (lo básico siempre está: lo controla vestir.basicos) y salas completas, vividas y creíbles: eso es lo que da ganas de recorrerlas. SIN rastros de sangre, billetes ni papeles por el piso."""
import math
import muebles as F
import vida as V
from piezas import B, C, E, SG, T_, INV, DB
from vida import CAL
FRIO, VELA_, ROSA, VERDE = (0.45, 0.62, 1.0), (1.0, 0.58, 0.26), (1.0, 0.34, 0.6), (0.35, 1.0, 0.6)
# envolturas para muebles que no giran o piden otro orden
def _pl(h, tipo="ficus", mac="maceta_gris", r_=0.24):
    def planta(M, x, z, y, rot): F.planta(M, x, z, y, h, tipo, mac, r_)
    return planta
def _mesita_cafe(M, x, z, y, rot, m="madera_clara", n=2):
    """Mesa redonda con sillas y algo servido."""
    M.hechos = getattr(M, "hechos", []) + [("_mesita_cafe", x, z)]
    r = M.rnd; s = [T_(0, 0, 0.7, [[0, 0], [0.42, 0], [0.43, 0.02], [0.42, 0.035], [0, 0.035]], m, lados=26), C(0, 0, 0.02, 0.07, 0.68, "metal_negro"), C(0, 0, 0, 0.5, 0.025, "metal_negro"), INV(0, 0, 0, 0.7, 0.74, 0.7)] + V.s_taza(0.16, 0.12, 0.736) + V.s_taza(-0.2, 0.05, 0.736, "cont_rojo") + V.s_revistas(0.02, -0.16, 0.736, r, 2) + V.s_plato(-0.05, 0.22, 0.736, "libro_c")
    V.pon(M, s, x, z, y, rot); a0 = math.radians(rot)
    for k in range(n): a = a0 + k * 2 * math.pi / n + 0.4; F.silla(M, x + math.cos(a) * 0.72, z + math.sin(a) * 0.72, y, math.degrees(a) + 90 + r.uniform(-14, 14), r.choice(["tela_mostaza", "tela_terracota", "friso_azul"]), "madera_clara")
def arbol_navidad(M, x, z, y, rot, h=2.1):
    """Arbolito con luces: se ve desde lejos y calienta el rincón (la torre se vacía la noche del 25/12)."""
    r = M.rnd; s = [C(0, 0, 0, 0.36, 0.26, "cont_rojo"), C(0, 0, 0.26, 0.08, 0.2, "tronco"), INV(0, 0, 0, 0.7, h, 0.7)]; n = 5
    for k in range(n): t = k / n; y0 = 0.36 + (h - 0.5) * t; R_ = 0.52 * (1 - t) + 0.10; s += [T_(0, 0, y0, [[R_ * 0.35, 0.05], [R_, 0], [R_ * 0.62, (h - 0.5) / n * 0.75], [R_ * 0.2, (h - 0.5) / n * 1.35]], "hoja_a" if k % 2 else "hoja_b", lados=13)]
    for k in range(46): t = (k + 0.5) / 46; a = k * 2.4; R_ = 0.55 * (1 - t) + 0.05; yy = 0.38 + (h - 0.55) * t; s.append(E(math.cos(a) * R_, math.sin(a) * R_, yy, 0.05 if k % 3 else 0.075, 0.05 if k % 3 else 0.075, 0.05 if k % 3 else 0.075, "velador" if k % 3 else r.choice(["cont_rojo", "oro", "cont_azul"])))
    s += [E(0, 0, h - 0.06, 0.13, 0.16, 0.13, "velador")] + [q for (a, b, w, hh, d, m, g) in ((0.5, 0.25, 0.3, 0.2, 0.26, "cont_rojo", 20), (0.28, 0.52, 0.26, 0.14, 0.2, "cont_verde", -14), (-0.42, 0.42, 0.22, 0.26, 0.22, "oro", 8)) for q in (B(a, b, 0, w, hh, d, m, rot=g), B(a, b, 0, w * 0.14, hh + 0.004, d + 0.004, "equipo_blanco", rot=g))]
    V.pon(M, s, x, z, y, rot); V.hz(M, x, z, y + 1.0, rot, 0.0, 0.75, 13, (1.0, 0.66, 0.34), sigue=1, r_=5); V.hz(M, x, z, y + 1.4, rot, -0.75, 0, 8, (1.0, 0.62, 0.3), sigue=1, r_=5)
def puesto_tirador(M, x, z, y, rot):
    """Nido de tirador en la ventana: trípode, colchoneta, mochila, casquillos y termo."""
    a = math.radians(rot); V.tripode(M, x, z, y, rot + 180); f = lambda lx, lz: (x + lx * math.cos(a) - lz * math.sin(a), z + lx * math.sin(a) + lz * math.cos(a)); r = M.rnd
    M.mueble([B(0, 0, 0, 0.62, 0.03, 1.5, "tela_oliva"), E(0.5, -0.3, 0, 0.34, 0.42, 0.26, "tela_oscura"), C(0.46, 0.15, 0, 0.09, 0.26, "acero_brillo"), C(0.46, 0.15, 0.26, 0.07, 0.05, "metal_negro"), B(-0.05, 0.25, 0.03, 0.3, 0.02, 0.22, "libro_b"), DB("papel_7", -0.05, 0.25, 0.052, cara="t", rot=80)], *f(0, 0.95), y, rot, False, "papel")
    [M.caja(*f(r.uniform(-0.3, 0.5), r.uniform(0.1, 0.9)), y + 0.002, 0.012, 0.012, 0.05, "oro", False, r.uniform(0, 180), "papel") for _ in range(12)]


def gr(M, x, z, y, rot, *it):
    """Conjunto: cada cosa (función, x, z, giro, opciones) respecto del centro y mirando para adelante (+z)."""
    a = math.radians(rot)
    for (f, lx, lz, r, k) in it: f(M, x + lx * math.cos(a) - lz * math.sin(a), z + lx * math.sin(a) + lz * math.cos(a), y, (rot + r) % 360, **k)
def alf(M, x, z, y, rot, w=2.4, d=1.6, dib="alfombra_persa_1"): F.alfombra(M, x, z, y, w, d, rot=rot, dib=dib)
def lamp(M, x, z, y, rot, e=20, c=(1.0, 0.72, 0.42)): F.lampara_pie(M, x, z, y, e, c)
def living(M, x, z, y, rot, m="cuero", dib="alfombra_persa_1", w=2.0, but="tela_mostaza"):
    """Sillón, alfombra, mesa ratona, butaca y lámpara: un rincón para sentarse."""
    gr(M, x, z, y, rot, (alf, 0, 0.25, 0, dict(w=2.9, d=1.8, dib=dib)), (F.sofa, -0.15, -0.72, 0, dict(w=w, m=m)), (F.mesa_ratona, -0.1, 0.36, 0, {}), (V.butaca, 1.18, 0.62, 112, dict(m=but)), (lamp, 1.32, -0.86, 0, {}))
def lectura(M, x, z, y, rot, m="tela_terracota"):
    """Butaca con lámpara, mesita y pila de libros."""
    r = M.rnd; gr(M, x, z, y, rot, (V.butaca, 0, 0, r.uniform(-8, 8), dict(m=m)), (lamp, -0.62, -0.18, 0, dict(e=16)), (F.mesita, 0.68, -0.1, 0, dict(lampara=False)))
def campamento(M, x, z, y, rot):
    """Alguien vive escondido acá: catre, radio, farol, comida y un plano."""
    r = M.rnd; gr(M, x, z, y, rot, (V.catre, -0.35, 0, 90, {}))
    V.pon(M, [B(0, 0, 0, 0.44, 0.4, 0.4, "madera_palet"), INV(0, 0, 0, 0.44, 0.42, 0.4)] + V.s_radio(-0.06, 0.04, 0.4) + V.s_vela(0.14, -0.08, 0.4) + V.s_taza(0.12, 0.12, 0.4), *_en(x, z, rot, 1.05, -0.12), y, rot); a = math.radians(rot); V.hz(M, x, z, y + 0.75, rot, 1.05, 0.25, 12, VELA_, r_=5)
    for k in range(1): V.botella_tirada(M, *_en(x, z, rot, r.uniform(-0.8, 1.2), r.uniform(0.6, 0.95)), y, r.uniform(0, 360), r.choice(["vidrio_verde", "vidrio_verde"])) if k < 2 else V.papeles(M, *_en(x, z, rot, 0.3 * k - 0.4, 0.75), y, 2, 0.2)
def _en(x, z, rot, lx, lz): a = math.radians(rot); return x + lx * math.cos(a) - lz * math.sin(a), z + lx * math.sin(a) + lz * math.cos(a)
def velas(M, x, z, y, rot, n=5, r_=0.28):
    """Velas prendidas en el piso: luz baja y cálida que se ve desde lejos."""
    r = M.rnd; M.mueble([q for k in range(n) for q in V.s_vela(math.cos(k * 2.4) * r_ * (0.4 + 0.6 * k / n), math.sin(k * 2.4) * r_ * (0.4 + 0.6 * k / n), 0)], x, z, y, rot, False, "papel"); V.hz(M, x, z, y + 0.35, rot, 0, 0, 9, VELA_, r_=4)
def comedor(w=1.5, d=0.85, s=4, m="madera_noble"):
    def mesa_comer(M, x, z, y, rot): F.mesa_comer(M, x, z, y, rot, w, d, m, s)
    return mesa_comer
def valijas(M, x, z, y, rot): r = M.rnd; gr(M, x, z, y, rot, (V.valija_parada, -0.3, 0, r.uniform(-15, 15), dict(m="cont_azul")), (V.valija_parada, 0.22, 0.02, r.uniform(-15, 15), dict(m="cont_rojo", h=0.5)))
def golpe(M, x, z, y, rot):
    """Lo que dejaron los que abrieron la bóveda: tubos de corte, bolso con plata, herramientas."""
    gr(M, x, z, y, rot, (V.tubos_gas, -0.75, -0.05, 0, dict(n=2)), (V.valija_abierta, 0.35, 0.0, 0, dict(que="plata")))

def bano(d, q, est="casa", dib="alfombra_moderna_3"):
    """Baño completo: bidet, bañera si entra, toallero, alfombrita, canasto, repisa y planta (casa) o secamanos y tachos (público)."""
    if est == "casa":
        d.p(q, V.banera); d.p(q, V.bidet); d.p(q, V.canasto); d.p(q, F.tacho); d.c(q, V.toallero, 1.35); d.c(q, V.repisa, 1.5, w=0.7, tema="casa"); d.p(q, alf, "centro", w=1.1, d=0.7, dib=dib); d.p(q, _pl(1.0, "sansevieria", "maceta_blanca", 0.16)); d.p(q, F.comoda, w=0.8, m="madera_blanca"); d.p(q, V.banqueta, w=0.5)
    else: d.p(q, F.inodoro); d.p(q, F.tacho); d.c(q, V.toallero, 1.35, w=0.5); d.p(q, V.carro_limpieza); d.c(q, V.gabinete, 1.1); d.p(q, V.canasto); d.afiches(q, "poster_8" if est == "clinica" else "poster_5", k=0.8)
    d.c(q, V.aplique, 1.95, e=7)
def nucleo_comun(d):
    """Lo mismo en los tres halls: baño, tablero, limpieza y depósito chico completos, y carteles de salida."""
    bano(d, "Baño", "publico"); d.afiches("Tablero", "tablero_1", "evacuacion_1"); d.p("Tablero", V.escalera_tijera); d.c("Tablero", V.gabinete, 1.0); d.p("Limpieza", V.carro_limpieza); d.p("Limpieza", V.baldes, n=2); d.p("Limpieza", V.bolsas_basura); d.p("Depósito chico", V.escalera_tijera); d.p("Depósito chico", V.zorra) or d.p("Depósito chico", V.rollo_cable, d=0.5); d.afiches("Depósito chico", "almanaque_1")
    [d.c(q, V.matafuego, 0.9) for q in ("Hall", "Hall sur")]; [d.c(q, V.camara, 2.5) for q in ("Hall", "Hall sur")]; [d.base(q) for q in ("Hall", "Hall sur")]; [d.techos(q, 0, 1) for q in ("Baño", "Tablero", "Limpieza", "Depósito chico")]
def nucleo_a(d):
    d.pano("Hall", "N", "listones_1"); d.pano("Hall sur", "S", "listones_1"); d.p("Hall", alf, "centro", (0, -6), w=4.2, d=2.6, dib="alfombra_persa_1"); d.p("Hall sur", alf, "centro", (0, 6), w=4.2, d=2.6, dib="alfombra_persa_2")
    d.p("Hall", _pl(2.1, "ficus", "maceta_blanca"), cerca=(-4.8, -9)); d.p("Hall", V.butaca, m="cuero", n=2); d.p("Hall", V.jardinera, w=1.6); d.p("Hall sur", V.piano, cerca=(-4.4, 8)); d.p("Hall sur", V.butaca, m="cuero_rojo", n=2); d.p("Hall sur", V.vitrina, w=1.4); d.p("Hall sur", _pl(1.9, "palmera", "maceta_blanca")); d.p("Hall", V.carro_valijas); d.p("Hall", _pl(1.9, "palmera", "maceta_blanca"))
    d.afiches("Hall", "pintura_1", "pintura_5", marco="oro"); d.afiches("Hall sur", "pintura_4", "pintura_7", marco="oro"); [d.c(q, V.reloj, 2.1, k=2) for q in ("Hall", "Hall sur")]; [d.c(q, V.aplique, 1.9, n=2) for q in ("Hall", "Hall sur")]; nucleo_comun(d)
def nucleo_b(d):
    d.pano("Hall", "N", "pared_acento_azul"); d.pano("Hall sur", "S", "pared_acento_ocre"); d.p("Hall", V.sillas_espera, n=3); d.p("Hall", V.dispensador); d.p("Hall", _mesita_cafe, "centro"); d.p("Hall", V.jardinera, w=1.6); d.p("Hall", V.impresora); d.p("Hall sur", living, m="tela_azul", dib="alfombra_moderna_1"); d.p("Hall sur", V.jardinera, "centro", w=1.6); d.p("Hall sur", _pl(1.6, "monstera")); d.p("Hall sur", V.dispensador); d.p("Hall", F.biblioteca, w=1.2, m="madera_clara")
    d.afiches("Hall", "corcho_1", "poster_6", "evacuacion_1"); d.afiches("Hall sur", "mapa_mundi_1", "poster_4", "almanaque_2"); [d.c(q, V.reloj, 2.1) for q in ("Hall", "Hall sur")]; nucleo_comun(d)
def nucleo_c(d):
    d.p("Hall", V.banco_trabajo, w=1.8); d.p("Hall", V.escalera_tijera); d.p("Hall", V.tubos_gas, n=2); d.p("Hall", V.rollo_cable); d.p("Hall", V.baldes); d.p("Hall", V.cono, n=2); d.p("Hall sur", V.zorra); d.p("Hall sur", V.carretilla); d.p("Hall sur", V.rollo_cable, m="caño_rojo", d=0.7); d.p("Hall sur", F.bolsas_cemento, f=4); d.p("Hall sur", V.bolsas_basura); d.p("Hall sur", campamento); d.p("Hall sur", V.escalera_tijera); d.p("Hall", V.carretilla)
    d.afiches("Hall", "poster_9", "evacuacion_1"); d.afiches("Hall sur", "poster_9", "poster_10"); [V.cable_colgado(d.M, *q, 2.96, 0.5) for q in ((-4, -8, -0.6, -5.4), (1, 5.2, 4.4, 8.2))]; [d.c(q, V.emergencia, 2.4) for q in ("Hall", "Hall sur")]; nucleo_comun(d)
def base(d):
    Oe, Pn, Pu, Ce, Ra, Tu, Gu, Ma, Mu, An, Bk, Bo, Ar = "Cochera oeste", "Paso norte", "Paso sur", "Cochera este", "Rampa de ingreso", "Túnel de servicio", "Puesto de guardia", "Sala de máquinas", "Muelle de carga", "Antecámara", "BÚNKER", "Bombas de agua", "Archivo muerto"
    d.p(Oe, V.moto, cerca=(-7.2, 4)); d.p(Oe, V.moto, cerca=(-7.2, 5.6), m="cont_azul"); d.p(Oe, V.bici, cerca=(-7, -3)); d.p(Oe, V.bici, cerca=(-7, -4.5), m="cont_verde"); d.p(Oe, V.neumaticos, n=4); d.p(Oe, V.neumaticos, n=3); d.p(Oe, V.contenedor_basura); d.p(Oe, V.banco_trabajo, w=2.2); d.foco(26); d.p(Oe, V.carrito, n=2); d.p(Oe, V.cono, "centro", (-11, -4), n=3); d.p(Oe, V.bolsas_basura); d.p(Oe, V.cajero); d.foco(14); d.p(Oe, V.carro_limpieza); d.p(Oe, F.cajas, n=5); d.c(Oe, V.matafuego, 0.9, n=3); d.c(Oe, V.camara, 2.5, n=3); d.c(Oe, V.gabinete, 0.9, n=2); d.afiches(Oe, "evacuacion_1", "poster_10", "poster_1"); d.c(Oe, V.salida, 2.55, n=1)
    d.p(Pn, V.contenedor_basura); d.p(Pn, V.neumaticos, n=3); d.p(Pn, V.cono, n=2); d.c(Pn, V.matafuego, 0.9); d.p(Pu, V.contenedor_basura, m="cont_azul"); d.p(Pu, V.bolsas_basura); d.p(Pu, V.carrito); d.afiches(Pu, "poster_3")
    d.p(Ce, V.moto); d.p(Ce, V.bici); d.p(Ce, V.autoelevador, cerca=(17.5, 6)); d.p(Ce, V.carrito); d.p(Ce, V.contenedor_basura); d.p(Ce, V.neumaticos, n=4); d.p(Ce, V.cono, n=3); d.p(Ce, F.bolsas_cemento, f=3); d.p(Ce, V.sillas_espera, n=2); d.c(Ce, V.matafuego, 0.9, n=2); d.c(Ce, V.camara, 2.5, n=2); d.c(Ce, V.gabinete, 0.9); d.afiches(Ce, "poster_10", "evacuacion_1", "poster_9")
    d.p(Ra, V.cono, n=2); d.c(Ra, V.camara, 2.5); d.p(Tu, V.bolsas_basura); d.p(Tu, F.cajas, n=4); d.p(Tu, V.tubos_gas, n=2); d.c(Tu, V.emergencia, 2.3); d.p(Tu, campamento)
    d.p(Gu, V.dispensador); d.p(Gu, F.archivador, n=2); d.p(Gu, F.tacho); d.p(Gu, V.perchero); d.p(Gu, F.mueble_tv, w=1.2, tv=0.9, on=True); d.p(Gu, F.heladera, m="equipo_blanco"); d.afiches(Gu, "pan_camaras_2", "corcho_1", "almanaque_2", "dardos_1"); d.c(Gu, V.reloj, 2.1)
    d.p(Ma, V.banco_trabajo, w=2.0); d.foco(20); d.p(Ma, V.tubos_gas, n=3); d.p(Ma, V.ups, n=2); d.p(Ma, V.escalera_tijera); d.p(Ma, V.rollo_cable); d.p(Ma, V.baldes); d.p(Ma, F.estanteria, w=2.4, tipo="herramientas"); d.afiches(Ma, "tablero_2", "poster_9", "almanaque_1"); d.c(Ma, V.matafuego, 0.9); d.c(Ma, V.emergencia, 2.3)
    d.p(Mu, V.autoelevador, "centro"); d.p(Mu, V.zorra); d.p(Mu, V.carrito); d.p(Mu, F.cajas, n=6); d.p(Mu, F.escritorio, w=1.3, d=0.65, m="madera_palet"); d.p(Mu, V.cono, n=2); d.p(Mu, V.contenedor_basura); d.p(Mu, F.estanteria, w=2.4); d.afiches(Mu, "poster_9", "corcho_2"); d.c(Mu, V.matafuego, 0.9)
    d.c(An, V.camara, 2.5); d.c(An, V.emergencia, 2.3); d.p(An, V.cordones, n=2)
    # el búnker: alguien vive ahí adentro
    d.p(Bk, V.catre, cerca=(31, 6)); d.p(Bk, F.escritorio, w=1.6, m="gris_oscuro"); d.p(Bk, V.vitrina, w=1.6); d.foco(18); d.p(Bk, V.valija_abierta, que="arma"); d.p(Bk, F.casilleros, n=4, m="verde_militar"); d.p(Bk, V.ups, n=1); d.p(Bk, V.tubos_gas, n=2); d.p(Bk, F.estanteria, w=1.8, cosas="comida"); d.afiches(Bk, "corcho_3", "mapa_mundi_1", "pan_camaras_1"); d.c(Bk, V.camara, 2.5, n=2); d.c(Bk, V.reloj, 2.1); d.c(Bk, V.emergencia, 2.4)
    d.p(Bo, V.baldes); d.p(Bo, V.escalera_tijera); d.afiches(Bo, "tablero_1"); d.p(Ar, F.cajas, n=4); d.p(Ar, F.archivador, n=2); d.afiches(Ar, "almanaque_3")
    d.afiches("Llaves", "corcho_1"); d.p("Llaves", V.banqueta, w=0.7); d.p("Limpieza", V.carro_limpieza); d.p("Basura", V.bolsas_basura); d.p("Tablero general", V.escalera_tijera); d.p("Hall", V.sillas_espera, n=3); d.p("Hall sur", V.sillas_espera, n=3); d.p("Hall", _pl(1.7, "ficus")); d.p("Hall sur", _pl(1.7, "ficus")); d.p("Hall", V.dispensador); d.afiches("Hall", "evacuacion_1", "poster_1", "mapa_mundi_1"); d.afiches("Hall sur", "evacuacion_1", "poster_2"); [d.c(q, V.matafuego, 0.9) for q in ("Hall", "Hall sur")]
    [d.techos(q, n, n) for q, n in ((Oe, 4), (Ce, 3), (Ma, 1), (Mu, 1), (Bk, 2), (Gu, 1), ("Hall", 1), ("Hall sur", 1))]
def azotea(d):
    """La terraza: alguien la usa de verdad (reposeras, parrilla de tanque, soga con ropa, plantas) y el telescopio mira la ciudad."""
    d.fijo("", V.telescopio, -28.6, 5.4, 270); d.fijo("", V.tender, -4.9, -8.2, 0) or d.fijo("", V.tender, 4.6, -8.6, 90); d.fijo("", V.jardinera, -2.4, -7.6, 0, w=1.8) or d.fijo("", V.jardinera, 2.4, -4, 90, w=1.8); d.fijo("", V.jardinera, 4.9, 6.4, 90, w=1.8); d.fijo("", _mesita_cafe, 0.2, 6.4, 20, n=3); d.fijo("", V.tubos_gas, -20.4, 4.6, 0, n=3); d.fijo("", V.rollo_cable, -17.4, -3.4, 0); d.fijo("", V.escalera_tijera, -11.6, 6.6, 30); d.fijo("", V.banco_trabajo, -29.3, -7.6, 270, w=2.0, tab=False); d.fijo("", V.neumaticos, -10.4, 11.9, 0); d.fijo("", V.cono, 10.4, -8.4); d.fijo("", V.cono, 10.4, 8.4); d.fijo("", V.catre, -28.7, -3.2, 0) or d.fijo("", V.butaca, -28.8, -3.2, 270); d.fijo("", V.baldes, -11.2, -11.8, 0); d.fijo("", V.carretilla, -20.2, 11.6, 90); d.fijo("", V.lampara_arco, 4.8, 4.6, 180) or d.fijo("", velas, 1.4, 7.6, 0)

def oficinas(d):
    A, R_, G, S_, Ar, Co, Si, Ba = "Planta abierta", "Recepción", "Gerencia", "Sala de reuniones", "Archivo", "Cocina de planta", "Sistemas", "Baños"
    d.pano(R_, "N", "listones_2"); d.pano(G, "O", "listones_1"); d.pano(S_, "S", "pared_acento_azul"); d.pano(A, "O", "pared_acento_ocre")
    d.p(A, _pl(2.0, "ficus", "maceta_gris"), "esquina", (18, -3)); d.p(A, V.impresora, cerca=(18.4, 0.6)); d.p(A, living, cerca=(6.5, 0), m="tela_gris", dib="alfombra_moderna_1"); d.p(A, V.jardinera, "centro", (13.4, -1.6)); d.p(A, V.jardinera, "centro", (13.4, 4.4)); d.p(A, _mesita_cafe, "centro"); d.p(A, V.dispensador); d.p(A, V.perchero); d.p(A, F.estanteria, w=1.8, cosas="archivo"); d.p(A, V.puff); d.p(A, V.jardinera, "centro"); d.p(A, F.comoda, w=1.6, m="madera_clara")
    d.c(A, F.pantalla_pared, 1.2, w=1.6, h=0.92, dib="pan_tele_1", e=12); d.afiches(A, "corcho_1", "poster_6", "almanaque_1", "mapa_mundi_1", "evacuacion_1", "pintura_2", "poster_4"); d.c(A, V.reloj, 2.1); d.c(A, V.matafuego, 0.9)
    d.p(R_, V.sillas_espera); d.p(R_, _pl(1.9, "palmera", "maceta_blanca"), "esquina"); d.p(R_, V.vitrina, w=1.2); d.suelo(R_, V.diario); d.afiches(R_, "pintura_9", "evacuacion_1", marco="metal_negro")
    d.p(G, V.telescopio, cerca=(29.2, -9)); d.p(G, V.globo); d.p(G, V.vitrina, w=1.4); d.p(G, V.valija_abierta, cerca=(29.2, -11), que="plata"); d.p(G, lectura, m="cuero"); d.p(G, F.tacho); d.p(G, V.perchero); d.afiches(G, "pintura_1", "pintura_5", marco="oro"); d.ventanas(G, "cortinas", "cortina_bordo")
    d.afiches(S_, "corcho_3", "mapa_mundi_1", lado="NEO"); d.c(S_, F.pizarra, 0.95, w=1.8, h=1.0, dib=4); d.p(S_, _pl(1.7, "ficus", "maceta_blanca"), "esquina"); d.p(S_, F.comoda, w=1.4, m="madera_oscura"); d.p(S_, V.dispensador); d.p(S_, living, m="tela_azul", dib="alfombra_moderna_4"); d.ventanas(S_, "persiana")
    d.p(Ar, campamento, cerca=(29, 12)); d.p(Ar, F.archivador, n=3); d.p(Ar, V.escalera_tijera); d.p(Ar, F.escritorio, w=1.4, d=0.65, m="madera_clara"); d.p(Ar, F.estanteria, w=1.8, cosas="archivo"); d.p(Ar, F.archivador, n=4); d.p(Ar, V.impresora); d.p(Ar, F.tacho); d.p(Ar, V.zorra); d.afiches(Ar, "corcho_2", "almanaque_2", "poster_10")
    d.p(Si, V.ups, n=1); d.p(Si, V.escalera_tijera); d.p(Si, V.rollo_cable, d=0.6, m="cont_azul"); d.afiches(Si, "tablero_1"); V.bandeja(d.M, 14.3, -9.6, 18.7, -9.6, 2.6); V.cable_colgado(d.M, 15.0, -11.4, 16.6, -9.6, 2.96, 0.7)
    d.p(Co, comedor(1.2, 0.75, 4, "madera_clara"), "centro") or d.p(Co, _mesita_cafe) ; d.p(Co, F.comoda, w=1.1, m="madera_blanca"); d.afiches(Co, "poster_1", "almanaque_3", "pintura_6"); d.c(Co, V.reloj, 2.1)
    bano(d, Ba, "publico")
    for q, n in ((A, 5), (R_, 1), (G, 1), (S_, 1), (Ar, 2), (Si, 1), (Co, 1), (Ba, 1)): d.base(q, rej=n)
    d.ventanas(A, "persiana"); d.ventanas(Ar, "persiana", k=2); d.ventanas(Co, "persiana"); d.salidas(); d.c(A, V.camara, 2.55, "N"); d.c(A, V.emergencia, 2.5, "S")

def deptos(d):
    Pa, Ps, La, Bu = "Palier", "Pasillo", "Lavadero", "Bauleras"
    d.pano(Pa, "O", "empapelado_3"); d.pano(Ps, "N", "empapelado_2"); d.pano(Ps, "S", "empapelado_2")
    d.p(Pa, V.jardinera, w=1.2, tipo="sansevieria"); d.p(Pa, V.banqueta); d.p(Pa, V.perchero); d.p(Pa, V.bici); d.suelo(Pa, V.diario, 1); d.afiches(Pa, "pintura_4", "evacuacion_1", marco="madera_noble"); [V.felpudo(d.M, x, z, r, k) for x, z, r, k in ((8.45, -4.6, 90, 1), (21.6, 0.62, 0, 3), (11.4, 0.62, 0, 2), (26.0, -0.62, 180, 1))]; d.c(Pa, V.matafuego, 0.9); d.afiches(Ps, "pintura_7", "pintura_9", "pintura_2", k=0.7, marco="oro"); d.p(Ps, F.comoda, w=0.9, cerca=(29.6, 0)); d.foco(14)
    d.p(La, V.tender) or d.p(La, V.tabla_planchar); d.suelo(La, V.ropa_tirada, 1); d.afiches(La, "almanaque_2")
    d.p(Bu, V.bici, m="cont_azul") or d.p(Bu, valijas); d.p(Bu, V.escalera_tijera)
    # Depto A: una familia; la mesa quedó servida y el arbolito prendido
    L, K, BA, DA, CA = "Living A", "Cocina A", "Baño A", "Dormitorio A", "Cuarto A"
    d.pano(L, "O", "pared_acento_terracota"); d.p(L, arbol_navidad, "esquina", (9.6, -8.4)); d.p(L, V.piano, cerca=(18.4, -6)); d.p(L, F.biblioteca, w=1.6); d.p(L, V.lampara_arco) ; d.p(L, lectura); d.p(L, V.juguetero); d.suelo(L, V.pelota); d.suelo(L, V.zapatos); d.afiches(L, "pintura_10", "foto_1", "foto_3", "pintura_6", marco="madera_noble"); d.c(L, V.repisa, 1.6, w=1.0); d.ventanas(L, "cortinas", "cortina_crema")
    d.p(K, F.mesa_comer, w=1.2, d=0.7, sillas=2, m="madera_clara", cerca=(10, -10)) or d.p(K, _mesita_cafe); d.afiches(K, "almanaque_3", "pintura_6", k=0.8); d.c(K, V.reloj, 2.05); d.c(K, V.repisa, 1.55, w=0.8); d.ventanas(K, "persiana")
    bano(d, BA)
    d.pano(DA, "N", "empapelado_5"); d.p(DA, V.espejo_pie); d.foco(16); d.p(DA, F.escritorio, w=1.3, d=0.6, m="madera_clara", lap=True); d.p(DA, V.banqueta, cerca=(24.5, -10)); d.p(DA, lectura, m="tela_oliva"); d.p(DA, V.perchero); d.suelo(DA, V.zapatos); d.afiches(DA, "pintura_7", "foto_2", marco="madera_noble"); d.ventanas(DA, "cortinas", "cortina_azul")
    d.pano(CA, "E", "empapelado_4"); d.p(CA, V.juguetero, w=1.4); d.p(CA, V.cuna); d.p(CA, V.espejo_pie); d.p(CA, V.puff); d.p(CA, F.biblioteca, w=1.0, m="madera_clara"); d.p(CA, alf, "centro", w=2.6, d=1.8, dib="alfombra_moderna_3"); d.suelo(CA, V.pelota, 1); d.suelo(CA, V.zapatos); d.p(CA, V.guitarra); d.afiches(CA, "poster_3", "poster_2", "poster_4", "mapa_mundi_1", k=0.9); d.suelo(CA, V.ropa_tirada, 1)
    # Depto B: vive un asesino a sueldo. Valija a medio armar, la pared con los hilos en el estudio
    L, K, BB, DB_, ES = "Living B", "Cocina B", "Baño B", "Dormitorio B", "Estudio B"
    d.pano(L, "N", "listones_2"); d.p(L, comedor(1.6, 0.85, 4, "madera_oscura")); d.p(L, V.lampara_arco); d.p(L, F.comoda, w=1.4, m="madera_oscura"); d.p(L, V.guitarra); d.p(L, V.perchero); d.p(L, _pl(1.6, "sansevieria", "maceta_blanca")); d.afiches(L, "pintura_3", "pintura_8", marco="metal_negro"); d.ventanas(L, "cortinas", "cortina_gris")
    d.p(K, V.isla_cocina, "centro") or d.p(K, _mesita_cafe) ; d.afiches(K, "almanaque_1"); d.c(K, V.reloj, 2.05); d.ventanas(K, "persiana", k=2)
    None
    d.pano(DB_, "E", "listones_1"); d.p(DB_, V.valija_abierta, cerca=(15.5, 3.5), que="ropa"); d.foco(18); d.p(DB_, F.mesita, cerca=(18.7, 4.2), m="madera_noble"); d.p(DB_, alf, "centro", (15.5, 3.6), w=2.6, d=1.8, dib="alfombra_persa_3"); d.p(DB_, V.espejo_pie); d.p(DB_, F.mueble_tv, w=1.4, tv=1.0, on=True); d.p(DB_, V.butaca, m="tela_gris"); d.suelo(DB_, V.zapatos); d.afiches(DB_, "pintura_8", "foto_4", marco="metal_negro")
    d.pano(ES, "E", "empapelado_2"); d.afiches(ES, "corcho_3", k=1.25); d.foco(20) if hasattr(d, "ult") else None; d.afiches(ES, "poster_10", "mapa_mundi_1", "foto_2"); d.c(ES, F.pizarra, 0.95, w=1.7, h=0.95, dib=1); d.p(ES, V.valija_abierta, que="arma"); d.foco(18); d.p(ES, alf, "centro", (15.5, 10.2), w=3.0, d=2.0, dib="alfombra_persa_2"); d.p(ES, V.globo); d.p(ES, puesto_tirador, cerca=(12, 12.6)); d.p(ES, F.tacho); d.p(ES, _pl(1.5, "ficus")); d.ventanas(ES, "persiana", k=2)
    bano(d, BB, "casa", "alfombra_moderna_4")
    for q in (Pa, La, Bu, "Living A", "Cocina A", BA, DA, CA, L, K, BB, DB_, ES): d.base(q)
    d.salidas()

def hotel(d):
    Ga, Co, Bl, Cj = "Galería", "Corredor", "Blanquería", "Conserjería"
    d.pano(Ga, "O", "empapelado_1"); d.pano(Co, "N", "empapelado_1"); d.pano(Co, "S", "empapelado_1")
    d.p(Ga, arbol_navidad, cerca=(6.5, 8.3), h=1.9); d.p(Ga, V.carro_valijas, cerca=(9, -8)); d.p(Ga, valijas); d.p(Ga, F.comoda, w=1.2, m="madera_oscura"); d.p(Ga, V.butaca, m="cuero_rojo"); d.suelo(Ga, V.diario); d.afiches(Ga, "pintura_5", "pintura_1", marco="oro"); d.ventanas(Ga, "cortinas", "cortina_bordo"); d.c(Ga, V.reloj, 2.1, k=2)
    d.p(Co, V.carro_servicio, cerca=(22.5, -1)); d.p(Co, V.carro_limpieza, cerca=(28.6, -1.1)); d.afiches(Co, "pintura_4", "pintura_7", "pintura_6", "pintura_9", "pintura_1", k=0.62, marco="oro"); [V.felpudo(d.M, x, z, 0 if z > 0 else 180, 2) for x in (11.0, 18.0, 25.0) for z in (-1.1, 1.1)]
    d.p(Bl, V.carro_limpieza); d.p(Bl, V.tabla_planchar); d.p(Cj, V.banqueta, w=0.8); d.c(Cj, V.repisa, 1.5, w=1.0); d.p(Cj, V.perchero); d.afiches(Cj, "pan_camaras_1", y0=1.2, k=0.8)
    W = {1: ("empapelado_1", "cortina_bordo", "alfombra_persa_1", "tela_mostaza"), 2: ("empapelado_4", "cortina_azul", "alfombra_moderna_4", "tela_gris"), 3: ("listones_1", "cortina_crema", "alfombra_persa_4", "tela_oliva"), 4: ("empapelado_3", "cortina_crema", "alfombra_persa_3", "tela_terracota"), 5: ("listones_2", "cortina_gris", "alfombra_moderna_2", "cuero"), 6: ("empapelado_5", "cortina_azul", "alfombra_moderna_3", "tela_azul")}
    for k in range(1, 7):
        q = "Suite %d" % k; R_ = d.M.H[q]; s = -1 if k < 4 else 1; pa, co, al, bu = W[k]; d.pano(q, "E", pa); xm = R_.x1 - 2.4; zm = 5.4 * s
        if k == 1: d.p(q, V.carro_servicio, cerca=(R_.x0 + 3.2, zm)); d.foco(16); d.p(q, V.piano); d.p(q, velas, "centro", (xm, zm)); d.suelo(q, V.zapatos, 1)               # luna de miel
        if k == 2: d.p(q, puesto_tirador, cerca=(R_.x0 + 4.9, 9.0 * s)); d.p(q, V.valija_abierta, que="arma"); d.foco(16); d.afiches(q, "corcho_3", "poster_10")                                              # el tirador
        if k == 3: d.p(q, V.valija_abierta, cerca=(R_.x0 + 2, 6 * s), que="plata"); d.foco(16)     # la dieron vuelta
        if k == 4: d.p(q, V.guitarra); d.p(q, V.caballete, cerca=(R_.x0 + 4.8, 9)); d.foco(18); d.p(q, V.baldes, n=2); d.afiches(q, "pintura_10", "pintura_2", "pintura_8")                                     # la pintora
        if k == 5: d.p(q, V.mesa_poker, "centro", (R_.x0 + 2.6, 6)); d.foco(26, lej=0); d.p(q, V.perchero); d.p(q, F.botellero, w=1.4)               # partida interrumpida
        if k == 6: d.p(q, V.telescopio, cerca=(R_.x1 - 1, 9)); d.p(q, V.juguetero); d.suelo(q, V.pelota); d.afiches(q, "poster_3", "mapa_mundi_1", k=0.8)                                                         # la familia
        if k != 5: d.p(q, alf, "centro", (xm, zm), w=2.4, d=1.7, dib=al); d.p(q, V.espejo_pie)
        d.p(q, F.escritorio, w=1.2, d=0.6, m="madera_noble", lap=True); d.p(q, lectura, m=bu) or d.p(q, V.butaca, m=bu); d.p(q, valijas); d.p(q, _pl(1.3, ["ficus", "palmera", "sansevieria"][k % 3], "maceta_blanca", 0.2)); d.afiches(q, "pintura_%d" % (k + 1), k=0.85, marco="madera_noble"); d.ventanas(q, "cortinas", co); d.base(q)
        b = "Baño %d" % k; bano(d, b, "casa", "alfombra_moderna_%d" % (k % 4 + 1)); d.base(b, ench=1)
    None
    for q in (Ga, Bl, Cj): d.base(q)
    d.salidas()

def datos(d):
    Es, En, Ta, Se, Mo, Gu = "Esclusa", "Energía", "Taller", "Servidores", "Monitoreo", "Guardia armada"
    d.p(Es, V.sillas_espera); d.p(Es, V.perchero); d.p(Es, V.dispensador); d.p(Es, F.casilleros, n=3, m="gris_oscuro"); d.afiches(Es, "poster_10", "evacuacion_1", "corcho_2"); d.c(Es, V.camara, 2.5, "E"); d.c(Es, V.reloj, 2.1); d.p(Es, V.carrito)
    d.p(En, V.ups, n=2); d.p(En, V.tubos_gas, n=2); d.p(En, V.rollo_cable, m="caño_rojo"); d.p(En, V.escalera_tijera); d.afiches(En, "tablero_1", "tablero_2", "poster_9"); d.c(En, V.emergencia, 2.4); d.c(En, V.matafuego, 0.9)
    d.p(Ta, V.banco_trabajo, w=1.8); d.foco(18); d.p(Ta, V.rollo_cable, d=0.6); d.p(Ta, V.perchero); d.afiches(Ta, "almanaque_1", "poster_4"); d.p(Ta, F.silla_of)
    # Servidores: alguien dejó una notebook enchufada a un rack abierto y los cables llevan hasta ahí
    def intruso(M, x, z, y, rot): V.pon(M, [B(0, 0, 0, 0.6, 0.42, 0.4, "carton"), INV(0, 0, 0, 0.6, 0.44, 0.4)] + V.s_notebook(0, 0.02, 0.42), x, z, y, rot); V.hz(M, x, z, y + 0.8, rot, 0, 0.4, 14, VERDE, r_=4); F.silla_of(M, *_en(x, z, rot, 0.0, 0.85), y, rot + 168)
    d.p(Se, intruso, cerca=(28.8, -9)); u = d.ult; d.p(Se, V.carrito); d.p(Se, V.escalera_tijera, cerca=(14, -6)); d.p(Se, V.rollo_cable, m="cont_azul", d=0.6); d.p(Se, V.ups, n=1); d.c(Se, V.gabinete, 0.9); d.c(Se, V.matafuego, 0.9, n=2); d.c(Se, V.split, 2.35, n=2); d.c(Se, V.camara, 2.5)
    for a, b in (((14.0, -9.0), (18.0, -8.9)), ((18.0, -8.9), (24.0, -9.1)), ((24.0, -9.1), u[:2])): d.M.seg([a[0], 0.012, a[1]], [b[0], 0.012, b[1]], 0.02, "cont_azul", "piso_pintado"); d.M.seg([a[0], 0.012, a[1] + 0.06], [b[0], 0.012, b[1] + 0.05], 0.018, "cable", "piso_pintado")
    [V.cable_colgado(d.M, x, -9.0, x + 2.2, -9.0, 2.6, 0.35) for x in (15.2, 21.0, 25.4)]
    d.pano(Mo, "O", "pared_acento_azul"); d.p(Mo, F.mesa_reunion, "centro", w=2.0, d=1.0, sillas=4); d.p(Mo, living, m="cuero", dib="alfombra_moderna_4", but="tela_azul"); d.p(Mo, V.dispensador); d.p(Mo, F.comoda, w=1.3, m="gris_oscuro"); d.p(Mo, F.tacho); d.c(Mo, F.pizarra, 0.95, w=1.8, h=1.0, dib=1); d.afiches(Mo, "mapa_mundi_1", "corcho_3", "evacuacion_1", k=1.1); d.p(Mo, _pl(1.6, "sansevieria")); d.c(Mo, V.reloj, 2.1); d.ventanas(Mo, "persiana", k=2)
    d.p(Gu, V.catre); d.p(Gu, V.mesa_poker, sillas=4); d.p(Gu, F.mueble_tv, w=1.4, tv=1.0, on=True); d.p(Gu, V.pesas); d.p(Gu, F.heladera, m="equipo_blanco"); d.p(Gu, F.tacho); d.afiches(Gu, "poster_10", "almanaque_3", "dardos_1"); d.c(Gu, F.pizarra, 0.95, w=1.6, h=0.9, dib=3); d.suelo(Gu, V.zapatos); d.ventanas(Gu, "persiana", k=2)
    for q, n in ((Es, 1), (En, 1), (Ta, 1), (Se, 4), (Mo, 2), (Gu, 1)): d.base(q, rej=n)
    d.salidas()

def banco(d):
    Ha, Ca, Vi, An, Bo, Sa, Ge = "Hall bancario", "Cajas", "Espera VIP", "Antebóveda", "Bóveda", "Sala de conteo", "Gerente del banco"
    d.p(Ha, V.jardinera, "centro", (8.6, 6.4), w=1.6); d.p(Ha, V.cordones, "centro", (9.4, 0)); d.p(Ha, V.cajero, cerca=(6.5, -8)); d.p(Ha, V.cajero, cerca=(7.3, -8)); d.foco(18); d.p(Ha, F.escritorio, w=1.6, m="madera_oscura"); d.p(Ha, F.escritorio, w=1.6, m="madera_oscura"); d.p(Ha, V.sillas_espera, n=3); d.p(Ha, V.jardinera, w=1.8); d.p(Ha, V.jardinera, w=1.8); d.p(Ha, V.dispensador); d.afiches(Ha, "pintura_5", "pintura_1", "pintura_7", "evacuacion_1", marco="oro"); d.c(Ha, V.reloj, 2.1, k=2); d.c(Ha, V.camara, 2.5, n=2); d.ventanas(Ha, "cortinas", "cortina_gris")
    d.p(Ca, F.archivador, n=3); d.p(Ca, V.impresora); d.p(Ca, F.tacho); d.p(Ca, F.estanteria, w=1.8, cosas="archivo"); d.p(Ca, V.dispensador); d.afiches(Ca, "almanaque_1", "corcho_1", "poster_6"); d.c(Ca, V.reloj, 2.1); d.ventanas(Ca, "persiana")
    d.pano(Vi, "E", "listones_1"); d.p(Vi, V.vitrina, w=1.4); d.p(Vi, V.butaca, m="cuero", n=2); d.p(Vi, V.lampara_arco); d.p(Vi, alf, "centro", (8.6, 10.9), w=2.8, d=1.8, dib="alfombra_persa_4"); d.afiches(Vi, "pintura_4", "pintura_8", marco="oro"); d.suelo(Vi, V.diario, 1); d.ventanas(Vi, "cortinas", "cortina_bordo")
    # el robo quedó por la mitad: tubos de corte en la antebóveda
    d.p(An, golpe) or (d.p(An, V.tubos_gas, n=2), d.p(An, V.valija_abierta, que="plata")); d.foco(16); d.p(An, V.cordones, n=2); d.c(An, V.camara, 2.5)
    d.p(Bo, V.carrito); d.p(Bo, F.estanteria, w=1.8, cosas="cajas", llena=0.6); d.p(Bo, V.escalera_tijera); d.c(Bo, V.emergencia, 2.4); d.p(Bo, F.valija)
    d.p(Sa, V.banco_trabajo, w=1.8, tab=False); d.p(Sa, F.silla_of, n=3); d.p(Sa, F.estanteria, w=1.8, cosas="archivo"); d.p(Sa, F.tacho); d.p(Sa, V.carrito); d.p(Sa, F.casilleros, n=4, m="gris_oscuro"); d.p(Sa, V.valija_abierta, que="plata"); d.foco(18); d.p(Sa, V.dispensador); d.suelo(Sa, V.billetes, 1, n=7); d.afiches(Sa, "pizarra_3", "almanaque_2", "evacuacion_1"); d.c(Sa, V.camara, 2.5, n=2); d.c(Sa, V.reloj, 2.1); d.ventanas(Sa, "persiana", k=2)
    d.pano(Ge, "O", "listones_2"); d.p(Ge, living, m="cuero", dib="alfombra_persa_3", but="cuero_rojo"); d.p(Ge, V.telescopio, cerca=(29, 12)); d.p(Ge, V.globo); d.p(Ge, V.vitrina, w=1.4); d.foco(16); d.p(Ge, F.botellero, w=1.4); d.p(Ge, F.tacho); d.p(Ge, V.perchero); d.p(Ge, F.archivador, n=2, m="madera_oscura"); d.afiches(Ge, "pintura_5", "pintura_9", marco="oro"); d.ventanas(Ge, "cortinas", "cortina_bordo")
    for q, n in ((Ha, 2), (Ca, 1), (Vi, 1), (An, 1), (Bo, 1), (Sa, 1), (Ge, 1)): d.base(q, rej=n)
    d.salidas()

def club(d):
    En, Pi, Es, Ba, Pr, Cs, De, Gu, Wc = "Entrada del club", "Pista", "Escenario", "Barra", "Privados", "Casino", "Depósito de bebidas", "Guardarropa", "Baño del club"
    d.pano(En, "O", "empapelado_1"); d.pano(Ba, "O", "listones_2"); d.pano(Pr, "S", "empapelado_1"); d.pano(Cs, "S", "listones_1"); d.pano(Cs, "O", "empapelado_2")
    d.p(En, V.cordones); d.p(En, _pl(1.8, "palmera", "maceta_blanca"), "esquina", n=2); d.p(En, V.cajero); d.afiches(En, "poster_1", "poster_3", "poster_2", marco="oro"); d.p(En, V.butaca, m="cuero_rojo")
    d.p(Gu, V.perchero, n=3); d.p(Gu, valijas); d.c(Gu, V.repisa, 1.5, w=1.0)
    def mesa_alta(M, x, z, y, rot): V.pon(M, [C(0, 0, 1.02, 0.6, 0.04, "madera_oscura"), C(0, 0, 0.03, 0.06, 1.0, "acero_brillo"), C(0, 0, 0, 0.42, 0.03, "acero_brillo"), INV(0, 0, 0, 0.5, 1.06, 0.5)] + V.s_copa(0.12, 0.08, 1.06) + V.s_copa(-0.1, -0.12, 1.06) + V.s_vela(0, 0.02, 1.06), x, z, y, rot); V.hz(M, x, z, y + 1.35, rot, 0, 0.15, 5, VELA_, r_=3.5); F.taburete(M, *_en(x, z, rot, 0.72, 0.1), y, "cuero_rojo"); F.taburete(M, *_en(x, z, rot, -0.7, -0.1), y, "cuero_rojo")
    d.p(Pi, mesa_alta, "centro", (12, 0)); d.p(Pi, mesa_alta, "centro", (21, 2.6)); d.p(Pi, mesa_alta, "centro", (12, -5)); d.p(Pi, mesa_alta, "centro", (20.6, -4)); d.p(Pi, F.sofa, w=2.2, m="cuero_rojo"); d.afiches(Pi, "poster_1", "poster_3", "poster_1")
    # el recital que no terminó: piano abierto con luz, guitarra y cables
    d.p(Es, V.piano, cerca=(28.8, 4)); d.foco(34, ROSA); d.p(Es, V.guitarra, cerca=(28.6, -3)); d.p(Es, V.guitarra, cerca=(28.6, -4), m="cont_rojo"); d.p(Es, V.rollo_cable, d=0.6); d.p(Es, F.cajas, n=3, m=None) if False else d.p(Es, F.caja_militar, m="metal_negro", tipo="caja_herramientas") if False else d.p(Es, V.banqueta, w=0.6); V.cable_colgado(d.M, 24.6, -5, 27.5, -5.6, 2.8, 0.6)
    d.p(Ba, mesa_alta, "centro"); d.p(Ba, living, m="cuero_rojo", dib="alfombra_persa_1", but="cuero"); d.p(Ba, V.tragamonedas, k=2); d.p(Ba, F.tacho); d.c(Ba, F.pantalla_pared, 1.5, w=1.4, h=0.8, dib="pan_tele_2", e=12); d.afiches(Ba, "poster_1", "pintura_10", "dardos_1"); d.ventanas(Ba, "cortinas", "cortina_bordo")
    d.p(Pr, V.mesa_poker, "centro", sillas=4); d.foco(22, lej=0); d.p(Pr, alf, "centro", (27, -10), w=2.6, d=1.8, dib="alfombra_persa_1"); d.p(Pr, F.botellero, w=1.2); d.afiches(Pr, "pintura_5", "pintura_8", marco="oro"); d.ventanas(Pr, "cortinas", "cortina_bordo")
    for k in range(6): d.p(Cs, V.tragamonedas, cerca=(10.8 + 0.8 * k, 12.7), k=k % 3 + 1)
    d.p(Cs, V.mesa_ruleta, "centro", (16.3, 9.8)); d.foco(30, lej=0); d.p(Cs, V.cordones, n=2); d.p(Cs, _pl(1.7, "palmera", "maceta_blanca"), "esquina"); d.p(Cs, V.cajero); d.afiches(Cs, "pintura_3", "pintura_2", marco="oro")
    d.p(De, campamento); d.p(De, V.zorra); d.p(De, F.cajas, n=5); d.p(De, F.cajas, n=4); d.p(De, V.bolsas_basura); d.p(De, V.carrito); d.afiches(De, "almanaque_3", "poster_10")
    bano(d, Wc, "publico"); d.afiches(Wc, "poster_1", "poster_10", k=0.8)
    for q, n in ((En, 1), (Pi, 2), (Es, 1), (Ba, 1), (Pr, 1), (Cs, 1), (De, 1), (Gu, 1), (Wc, 1)): d.base(q, rej=n)
    d.salidas()

def obra(d):
    Lo, Ob, Pa, Fu, Mo = "Losa en obra", "Obrador", "Pañol", "Futuras oficinas", "Montacargas"
    d.p(Lo, V.hormigonera, "centro", (9, -6)); d.p(Lo, V.carretilla, "centro", (10.6, -5.4)); d.p(Lo, puesto_tirador, cerca=(13.5, -12.4)); d.p(Lo, V.tubos_gas, n=3); d.p(Lo, V.baldes, n=5); d.p(Lo, V.escalera_tijera); d.p(Lo, V.escalera_tijera, "centro"); d.p(Lo, V.banco_trabajo, w=2.0, tab=False); d.p(Lo, V.rollo_cable); d.p(Lo, V.rollo_cable, m="caño_rojo", d=0.7); d.p(Lo, F.bolsas_cemento, f=4); d.p(Lo, F.pila_placas, n=7)
    for (x, z) in ((7.4, -5.0), (12.6, -8.2), (18.6, -6.6), (18.8, 0.6), (8.6, 1.4)): d.fijo(Lo, V.cono, x, z)
    d.afiches(Lo, "poster_9", "poster_9", "poster_10", "plano") if False else d.afiches(Lo, "poster_9", "poster_10"); [V.cable_colgado(d.M, a, b, c, e, 2.96, h) for a, b, c, e, h in ((7, -8, 10.4, -6.4, 0.5), (13, -9, 16, -4, 0.6), (9, 0.8, 13, -1.6, 0.45), (16.4, -1.4, 19.2, -5.2, 0.5))]
    d.p(Ob, campamento, cerca=(29, -12)); d.foco(12, VELA_); d.p(Ob, comedor(1.4, 0.75, 4, "madera_palet"), "centro"); d.p(Ob, F.archivador, n=2); d.p(Ob, F.tacho); d.p(Ob, V.perchero); d.p(Ob, V.dispensador); d.afiches(Ob, "corcho_1", "almanaque_1", "poster_4", "mapa_mundi_1"); d.suelo(Ob, V.zapatos)
    d.p(Pa, V.banco_trabajo, w=2.0); d.foco(20); d.p(Pa, V.carretilla); d.p(Pa, V.baldes); d.p(Pa, V.escalera_tijera); d.p(Pa, V.tubos_gas, n=2); d.p(Pa, V.cono, n=2); d.afiches(Pa, "poster_9", "almanaque_2"); d.c(Pa, V.matafuego, 0.9)
    d.p(Fu, F.escritorio, w=1.5, m="madera_clara", pc=0); d.p(Fu, V.baldes, n=4); d.p(Fu, V.escalera_tijera, "centro"); d.p(Fu, F.pila_placas, n=8); d.p(Fu, V.rollo_cable, d=0.7); d.p(Fu, V.carretilla); d.p(Fu, velas, cerca=(16, 12)); d.p(Fu, F.bolsas_cemento, f=3); d.p(Fu, F.cajas, n=5); d.suelo(Fu, V.papeles, 1, n=4); d.afiches(Fu, "poster_10"); [V.cable_colgado(d.M, a, b, c, e, 2.96, 0.5) for a, b, c, e in ((8, 5, 11, 8), (13.6, 10, 16.2, 6.4))]
    d.p(Mo, V.autoelevador, "centro", (22.6, 7.6)); d.foco(20, lej=1.2); d.p(Mo, V.zorra); d.p(Mo, V.banco_trabajo, w=1.8); d.p(Mo, V.tubos_gas, n=3); d.p(Mo, V.cono, n=3); d.p(Mo, V.contenedor_basura); d.p(Mo, V.bolsas_basura); d.p(Mo, V.rollo_cable); d.afiches(Mo, "poster_9", "evacuacion_1"); d.c(Mo, V.matafuego, 0.9)
    [d.c(q, V.emergencia, 2.4) for q in (Lo, Ob, Pa, Fu, Mo)]; [d.c(q, V.enchufe, 0.3) for q in (Ob, Pa, Fu)]; d.ventanas(Lo, None); d.ventanas(Fu, None); d.ventanas(Mo, None)

def deposito(d):
    Ge, Ds, Pq, Ca, Ja, Ve = "Depósito general", "Despacho", "Paquetería", "Carga", "Jaula", "Vestuario"
    d.p(Ge, campamento); d.p(Ge, V.zorra); d.p(Ge, V.autoelevador, "centro", (15, 1)); d.p(Ge, V.escalera_tijera, "centro", (10.8, -7)); d.p(Ge, V.carrito); d.p(Ge, F.estanteria, w=2.4, cosas="cajas"); d.p(Ge, F.estanteria, w=2.4, cosas="archivo"); d.p(Ge, F.cajas, n=6); d.p(Ge, V.tubos_gas, n=2); d.p(Ge, V.rollo_cable); d.p(Ge, F.cajas, n=5); d.c(Ge, V.matafuego, 0.9, n=2); d.afiches(Ge, "poster_9", "evacuacion_1", "almanaque_1"); d.c(Ge, V.camara, 2.5)
    
    d.p(Ds, lectura); d.p(Ds, F.biblioteca, w=1.4, m="madera_clara"); d.p(Ds, V.impresora); d.p(Ds, F.tacho); d.p(Ds, V.perchero); d.p(Ds, V.dispensador); d.p(Ds, _mesita_cafe); d.c(Ds, F.pantalla_pared, 1.2, w=1.5, h=0.86, dib="pan_camaras_1", e=14); d.c(Ds, F.pizarra, 0.95, w=1.8, h=1.0, dib=3); d.afiches(Ds, "corcho_1", "mapa_mundi_1", "poster_6"); d.c(Ds, V.reloj, 2.1); d.ventanas(Ds, "persiana")
    d.p(Pq, F.estanteria, w=2.4, cosas="cajas"); d.p(Pq, V.zorra); d.p(Pq, F.cajas, n=6); d.p(Pq, V.carrito); d.p(Pq, F.silla_of); d.p(Pq, F.tacho); d.p(Pq, F.cajas, n=4); d.afiches(Pq, "almanaque_2", "corcho_2", "poster_4"); d.c(Pq, V.reloj, 2.1)
    d.p(Ca, V.autoelevador, "centro", (25.4, -9)); d.foco(22, lej=1.0); d.p(Ca, V.zorra); d.p(Ca, V.cono, n=3); d.p(Ca, F.cajas, n=6); d.p(Ca, V.neumaticos); d.p(Ca, V.contenedor_basura); d.p(Ca, V.bolsas_basura); d.p(Ca, V.tubos_gas, n=2); d.afiches(Ca, "poster_9", "evacuacion_1"); d.c(Ca, V.matafuego, 0.9)
    d.p(Ja, V.banco_trabajo, w=2.0); d.foco(22); d.p(Ja, V.valija_abierta, que="arma"); d.p(Ja, F.casilleros, n=4, m="verde_militar"); d.afiches(Ja, "poster_10", "corcho_3", "mapa_mundi_1"); d.c(Ja, V.camara, 2.5); d.p(Ja, V.moto, "centro")
    d.p(Ve, V.moto) if False else d.p(Ve, V.pesas); d.p(Ve, V.cinta_correr); d.p(Ve, V.banqueta, n=2); d.p(Ve, F.ducha, "esquina"); d.p(Ve, F.inodoro); d.p(Ve, F.tacho); d.suelo(Ve, V.ropa_tirada, 1); d.suelo(Ve, V.zapatos, 1); d.afiches(Ve, "poster_4", "poster_3", "dardos_1"); d.p(Ve, V.dispensador); d.ventanas(Ve, "persiana")
    for q, n in ((Ge, 2), (Ds, 1), (Pq, 1), (Ca, 1), (Ja, 1), (Ve, 1)): d.base(q, rej=n)
    d.salidas()

def presidencia(d):
    Ga, Se, Bi, De, Ba, Su, Wc = "Galería de arte", "Secretaría", "Biblioteca", "Despacho presidencial", "Bar privado", "Suite privada", "Baño privado"
    d.p(Ga, V.banqueta, "centro", (7.8, 1), w=1.6); d.p(Ga, V.vitrina, w=1.6); d.foco(16); d.p(Ga, V.vitrina, w=1.4); d.p(Ga, V.caballete); d.foco(20); d.p(Ga, V.cordones, "centro"); d.p(Ga, V.banqueta, "centro", w=1.6); d.afiches(Ga, "pintura_8", "pintura_10", "pintura_1", "pintura_2", "pintura_7", k=1.2, marco="oro"); d.c(Ga, V.camara, 2.5); d.ventanas(Ga, "cortinas", "cortina_gris")
    d.pano(Se, "E", "listones_1"); d.p(Se, _pl(1.9, "palmera", "maceta_blanca"), "esquina", (6.5, -12.5)); d.p(Se, V.impresora); d.p(Se, V.sillas_espera, n=3, m="cuero"); d.p(Se, V.perchero); d.p(Se, F.tacho); d.p(Se, V.dispensador); d.p(Se, F.comoda, w=1.3, m="madera_noble"); d.afiches(Se, "pintura_4", "almanaque_2", marco="oro"); d.c(Se, V.reloj, 2.1, k=2); d.ventanas(Se, "cortinas", "cortina_crema")
    d.p(Bi, V.globo); d.p(Bi, F.biblioteca, w=2.4, h=2.6); d.p(Bi, alf, "centro", w=3.4, d=2.2, dib="alfombra_persa_1"); d.p(Bi, F.mesa_ratona, "centro"); d.p(Bi, V.escalera_tijera); d.p(Bi, V.telescopio); d.p(Bi, F.biblioteca, w=1.6, h=2.6); d.p(Bi, velas); d.afiches(Bi, "pintura_5", marco="oro"); d.ventanas(Bi, "cortinas", "cortina_bordo")
    # Despacho: el presidente se fue corriendo; la valija quedó abierta al lado de la caja fuerte
    d.pano(De, "O", "listones_2"); d.p(De, V.valija_abierta, cerca=(28.6, -3.4), que="plata"); d.foco(22); d.p(De, V.telescopio, cerca=(29, -9)); d.p(De, V.globo); d.p(De, V.vitrina, w=1.6); d.foco(14); d.p(De, F.botellero, w=1.4); d.p(De, V.butaca, m="cuero", n=2); d.p(De, lectura, m="cuero"); d.p(De, F.tacho); d.p(De, F.archivador, n=2, m="madera_oscura"); d.p(De, V.perchero); d.afiches(De, "pintura_5", "pintura_9", "mapa_mundi_1", marco="oro"); d.ventanas(De, "cortinas", "cortina_bordo")
    d.pano(Ba, "E", "listones_1"); d.p(Ba, V.piano, cerca=(29, 0)); d.foco(26, VELA_); d.p(Ba, V.billar, "centro"); d.foco(30, lej=0); d.p(Ba, F.mueble_tv, w=1.8, tv=1.5, on=True); d.p(Ba, alf, "centro", (18.2, 0.4), w=3.0, d=1.8, dib="alfombra_persa_2"); d.p(Ba, V.jardinera, w=1.6); d.afiches(Ba, "pintura_3", "pintura_10", "pintura_4", marco="oro"); d.ventanas(Ba, "cortinas", "cortina_crema")
    d.pano(Su, "S", "empapelado_2"); d.p(Su, V.espejo_pie); d.foco(14); d.p(Su, V.banqueta, w=1.4, cerca=(20, 10.2)); d.p(Su, lectura, m="tela_crema"); d.p(Su, F.comoda, w=1.4, m="madera_oscura"); d.p(Su, V.perchero); d.p(Su, V.valija_abierta, que="ropa"); d.suelo(Su, V.zapatos, 1); d.afiches(Su, "pintura_1", "pintura_6", marco="oro"); d.ventanas(Su, "cortinas", "cortina_bordo")
    bano(d, Wc, "casa", "alfombra_persa_3"); d.p(Wc, V.biombo_madera); d.p(Wc, F.ducha, "esquina"); d.afiches(Wc, "pintura_7", k=0.8, marco="oro")
    for q, n in ((Ga, 2), (Se, 1), (Bi, 1), (De, 2), (Ba, 1), (Su, 1), (Wc, 1)): d.base(q, rej=n)
    d.salidas()

def clinica(d):
    Sa, Fa, Co, Ps, Qu, La, In, Te = "Sala de espera", "Farmacia", "Consultorio", "Pasillo clínico", "Quirófano", "Laboratorio", "Internación", "Terapia"
    d.p(Sa, V.sillas_espera, n=4, cerca=(6.5, -4)); d.p(Sa, V.sillas_espera, n=3); d.p(Sa, _pl(1.8, "ficus", "maceta_blanca"), cerca=(6.6, 7.0)); d.p(Sa, V.silla_ruedas); d.p(Sa, V.dispensador); d.p(Sa, V.juguetero, w=1.0); d.p(Sa, F.tacho); d.p(Sa, V.jardinera, w=1.4); d.p(Sa, F.mesa_ratona, "centro", (8, -4)); d.c(Sa, F.pantalla_pared, 1.5, w=1.4, h=0.8, dib="pan_tele_5", e=12); d.afiches(Sa, "poster_7", "evacuacion_1", "poster_8", "corcho_2"); d.c(Sa, V.reloj, 2.1); d.suelo(Sa, V.diario); d.suelo(Sa, V.pelota)
    d.p(Fa, F.estanteria, w=1.8, cosas="remedios", m="chapa_blanca", tipo="botiquin"); d.p(Fa, F.estanteria, "centro", w=2.0, cosas="remedios", m="chapa_blanca", tipo="botiquin"); d.p(Fa, F.escritorio, w=1.4, d=0.65, m="madera_clara"); d.p(Fa, F.heladera, m="equipo_blanco"); d.p(Fa, F.tacho); d.p(Fa, F.cajas, n=4); d.afiches(Fa, "almanaque_1", "poster_7"); d.ventanas(Fa, "persiana")
    d.p(Co, V.lampara_examen); d.p(Co, V.biombo_madera, m="equipo_blanco") if False else d.p(Co, V.carro_paro); d.p(Co, F.silla, n=2, m="friso_azul", p="acero_brillo"); d.p(Co, F.biblioteca, w=1.2, m="madera_clara"); d.p(Co, F.tacho); d.p(Co, V.perchero); d.p(Co, F.lavatorio, w=0.9, m="madera_blanca"); d.afiches(Co, "poster_7", "poster_8", "almanaque_3"); d.c(Co, V.reloj, 2.1); d.ventanas(Co, "persiana")
    d.p(Ps, V.silla_ruedas); d.p(Ps, V.sillas_espera, n=2, cerca=(22, 1.2)); d.p(Ps, V.carro_limpieza, cerca=(29, -1)); d.p(Ps, V.suero); d.afiches(Ps, "evacuacion_1", "poster_7"); d.c(Ps, V.matafuego, 0.9); d.c(Ps, V.emergencia, 2.4)
    d.p(Qu, V.carro_paro); d.p(Qu, V.suero, cerca=(16.4, -9)); d.p(Qu, V.tubos_gas, n=2); d.p(Qu, F.tacho); d.p(Qu, F.estanteria, w=1.6, cosas="remedios", m="chapa_blanca", tipo="botiquin"); d.p(Qu, F.lavatorio, w=1.2, m="madera_blanca"); d.c(Qu, F.pantalla_pared, 1.4, w=1.1, h=0.7, dib="pan_medica_1", e=12); d.afiches(Qu, "pan_medica_2", y0=1.35); d.c(Qu, V.reloj, 2.1)
    d.p(La, F.silla_of, n=3); d.p(La, V.carrito); d.p(La, V.tubos_gas, n=3); d.p(La, F.escritorio, w=1.5, m="madera_clara"); d.p(La, F.estanteria, w=1.8, cosas="remedios", m="chapa_blanca", tipo="botiquin"); d.p(La, V.vitrina, w=1.4) ; d.foco(18, VERDE); d.p(La, F.tacho); d.c(La, F.pizarra, 0.95, w=1.8, h=1.0, dib=4); d.afiches(La, "poster_7", "corcho_1", "pan_medica_3"); d.ventanas(La, "persiana", k=2)
    d.p(In, V.suero, n=2); d.p(In, F.mesita, cerca=(16, 12.6), m="madera_blanca", lampara=False); d.p(In, F.mesita, cerca=(21, 12.6), m="madera_blanca"); d.p(In, V.sillas_espera, n=2); d.p(In, V.butaca, m="tela_oliva"); d.p(In, V.carro_paro); d.p(In, V.biombo_madera, "centro", m="equipo_blanco"); d.p(In, F.lavatorio, w=0.9, m="madera_blanca"); d.p(In, V.silla_ruedas); d.p(In, F.tacho); d.p(In, valijas); d.c(In, F.pantalla_pared, 1.6, w=1.2, h=0.7, dib="pan_tele_5", e=12); d.afiches(In, "pintura_6", "almanaque_2", "evacuacion_1", "poster_7"); d.suelo(In, V.zapatos); d.ventanas(In, "cortinas", "cortina_azul")
    d.p(Te, V.suero, n=2); d.p(Te, V.carro_paro); d.p(Te, V.lampara_examen); d.p(Te, F.silla_of); d.p(Te, F.tacho); d.p(Te, F.escritorio, w=1.2, d=0.6, m="madera_clara"); d.c(Te, F.pantalla_pared, 1.4, w=0.9, h=0.6, dib="pan_medica_1", e=10); d.afiches(Te, "poster_7"); d.c(Te, V.reloj, 2.1)
    for q, n in ((Sa, 2), (Fa, 1), (Co, 1), (Ps, 1), (Qu, 1), (La, 1), (In, 2), (Te, 1)): d.base(q, rej=n)
    d.salidas()

def restaurante(d):
    Re, Sa, Ba, Co, Cv, Gu, Wc = "Recepción", "Salón", "Barra de tragos", "Cocina", "Cava", "Guardarropa", "Baño del restaurante"
    d.pano(Re, "O", "listones_1"); d.pano(Ba, "O", "listones_2")
    d.p(Re, V.cordones, "centro", (9, 4), n=2); d.p(Re, _pl(1.9, "palmera", "maceta_blanca"), "esquina", n=2); d.p(Re, V.butaca, m="cuero"); d.p(Re, V.perchero); d.p(Re, V.jardinera, w=1.4); d.p(Re, F.comoda, w=1.2, m="madera_oscura"); d.afiches(Re, "pintura_3", "pintura_10", "pintura_4", marco="oro"); d.c(Re, V.reloj, 2.1, k=2); d.c(Re, V.matafuego, 0.9)
    # Salón: la cena se cortó. Hay un cumpleaños a medio servir, el piano abierto y una valija olvidada al lado del sillón
    d.p(Sa, V.piano, cerca=(12.4, 7.0)); d.foco(28, VELA_); d.p(Sa, V.carro_servicio, "centro", (24.4, 8.2)); d.p(Sa, V.carro_servicio, "centro", (16.4, 4.0)); d.p(Sa, V.valija_abierta, cerca=(11.8, 12.2), que="plata"); d.foco(14, lej=0.4); d.p(Sa, V.vitrina, w=1.4, cerca=(12, -1)); d.p(Sa, _pl(2.0, "ficus", "maceta_blanca"), "esquina", n=2); d.p(Sa, F.comoda, w=1.4, m="madera_oscura"); d.p(Sa, V.biombo_madera); d.p(Sa, V.jardinera, w=1.6, n=2); d.p(Sa, velas); d.afiches(Sa, "pintura_5", "pintura_1", "pintura_8", marco="oro"); d.ventanas(Sa, "cortinas", "cortina_bordo")
    d.p(Ba, F.heladera, m="gris_oscuro"); d.p(Ba, F.tacho); d.c(Ba, F.pantalla_pared, 1.5, w=1.2, h=0.7, dib="pan_tele_2", e=12); d.afiches(Ba, "poster_1", "pintura_10")
    d.p(Co, V.carro_servicio); d.p(Co, V.tubos_gas, n=2); d.p(Co, F.tacho, n=2); d.p(Co, V.carrito); d.p(Co, F.cajas, n=3); d.p(Co, V.baldes, n=2); d.c(Co, V.repisa, 1.5, w=1.2, n=2); d.c(Co, V.reloj, 2.1); d.c(Co, V.matafuego, 0.9); d.afiches(Co, "almanaque_1", "corcho_1", "evacuacion_1"); d.c(Co, V.emergencia, 2.4); d.ventanas(Co, "persiana")
    d.p(Cv, F.cajas, n=2); d.p(Cv, _tab); d.p(Cv, V.zorra); d.p(Cv, F.botellero, w=1.2); d.afiches(Cv, "pintura_9", marco="oro"); d.c(Cv, V.emergencia, 2.4)
    d.p(Gu, V.perchero, n=3); d.p(Gu, valijas); d.p(Gu, V.banqueta, w=1.2); d.p(Gu, V.espejo_pie); d.suelo(Gu, V.zapatos, 1)
    bano(d, Wc, "publico"); d.afiches(Wc, "pintura_7", k=0.8, marco="oro")
    for q, n in ((Re, 1), (Sa, 2), (Ba, 1), (Co, 2), (Cv, 1), (Gu, 1), (Wc, 1)): d.base(q, rej=n)
    d.salidas()

def _tab(M, x, z, y, rot): F.taburete(M, x, z, y, "cuero_blanco")
def penthouse(d):
    Ha, Ck, Cm, Li, Do, Ve, Bn, Se, La, To = "Hall privado", "Cocina abierta", "Comedor", "Gran living", "Dormitorio principal", "Vestidor", "Baño en suite", "Cuarto seguro", "Lavadero de servicio", "Toilette"
    d.pano(Ha, "O", "listones_1"); d.p(Ha, V.cordones, "centro", (7.6, 2.6)); d.p(Ha, V.banqueta, w=1.4); d.p(Ha, V.perchero); d.p(Ha, valijas); d.p(Ha, V.espejo_pie); d.afiches(Ha, "pintura_8", "pintura_2", "pintura_7", k=1.2, marco="oro"); d.suelo(Ha, V.zapatos, 1); d.c(Ha, V.camara, 2.5)
    d.p(Ck, V.isla_cocina, "centro", (12.4, -5.0), w=1.8); d.p(Ck, _tab, "centro", n=2); d.p(Ck, F.tacho); d.p(Ck, F.botellero, w=1.4); d.p(Ck, F.estanteria, w=1.2, cosas="comida", tipo="alacena", m="madera_oscura"); d.c(Ck, V.reloj, 2.1); d.afiches(Ck, "pintura_6", "almanaque_2")
    d.p(Cm, V.jardinera, w=1.6); d.p(Cm, V.vitrina, w=1.6); d.foco(16); d.p(Cm, V.carro_servicio); d.p(Cm, _pl(2.0, "palmera", "maceta_blanca"), "esquina"); d.p(Cm, F.botellero, w=1.2); d.afiches(Cm, "pintura_3", "pintura_5", marco="oro"); d.ventanas(Cm, "cortinas", "cortina_gris")
    # Gran living: la fiesta terminó de golpe; el piano, el telescopio y el billar siguen donde estaban
    d.p(Li, V.piano, cerca=(28.4, 11.4)); d.foco(28, VELA_); d.p(Li, V.billar, "centro", (22.4, 10.6)); d.foco(26, lej=0); d.p(Li, V.telescopio, cerca=(29.2, 8.4)); d.p(Li, lectura, m="tela_terracota", cerca=(16.0, 6.4)); d.p(Li, V.lampara_arco); d.p(Li, V.globo); d.p(Li, V.guitarra); d.p(Li, V.caballete); d.p(Li, V.puff, "centro", n=2, m="cuero_blanco"); d.p(Li, _pl(2.0, "monstera", "maceta_blanca"), "esquina", n=2); d.suelo(Li, V.revistas_piso, 1) if hasattr(V, "revistas_piso") else None; d.afiches(Li, "pintura_10", "pintura_1", "pintura_4", k=1.2, marco="oro"); d.ventanas(Li, "cortinas", "cortina_gris")
    d.pano(Do, "N", "empapelado_2"); d.p(Do, F.ropero, w=2.2, m="madera_oscura"); d.p(Do, V.espejo_pie); d.p(Do, V.valija_abierta, cerca=(21.4, -12.4), que="plata"); d.foco(16); d.p(Do, V.banqueta, "centro", (24.9, -9.4), w=1.6); d.p(Do, lectura, m="tela_crema"); d.p(Do, F.escritorio, w=1.6, m="madera_oscura"); d.p(Do, V.puff, m="tela_crema"); d.suelo(Do, V.zapatos, 1); d.afiches(Do, "pintura_1", "pintura_6", "pintura_9", marco="oro"); d.ventanas(Do, "cortinas", "cortina_bordo")
    d.p(Ve, V.espejo_pie); d.p(Ve, V.banqueta, "centro", w=1.0); d.p(Ve, V.valija_parada); d.p(Ve, F.comoda, w=1.0, m="madera_oscura"); d.p(Ve, V.perchero); d.suelo(Ve, V.zapatos, 2)
    d.p(Bn, V.banera, "pared"); d.p(Bn, _pl(1.2, "palmera", "maceta_blanca"), "esquina"); bano(d, Bn, "casa", "alfombra_persa_3"); d.afiches(Bn, "pintura_7", k=0.8, marco="oro")
    # Cuarto seguro: alguien durmió acá hace poco
    d.p(Se, V.catre); d.p(Se, V.ups, n=1); d.afiches(Se, "mapa_mundi_1"); d.c(Se, V.matafuego, 0.9); d.c(Se, V.emergencia, 2.4)
    d.p(La, V.tabla_planchar); d.p(La, V.canasto); d.p(La, V.tender); bano(d, To, "casa", "alfombra_moderna_3")
    for q, n in ((Ha, 1), (Ck, 1), (Cm, 1), (Li, 2), (Do, 1), (Ve, 1), (Bn, 1), (Se, 1), (La, 1), (To, 1)): d.base(q, rej=n)
    d.salidas()

D_ = "dormitorio"
def subte(d):
    T, Ve, En, De, Se, Ta, Sg, Ba, Ca, Cb, Op, Bo, Be, Mo, Me = "Taller de vía", "Vestuario", "Encomiendas", "Descanso de maquinistas", "Sala de señales", "Tablero", "Seguridad", "Baños", "Café del andén", "Casa de cambio", "Objetos perdidos", "Boletería oeste", "Boletería este", "Molinetes oeste", "Molinetes este"
    d.pano(Ca, "O", "listones_1"); d.pano(Cb, "S", "listones_2"); d.pano(De, "S", "pared_acento_azul")
    # taller: lo que quedó a medio arreglar
    d.p(T, V.neumaticos, "esquina"); d.p(T, V.rollo_cable, d=0.9); d.p(T, F.cajas, "centro", n=1); d.p(T, V.escalera_tijera); d.p(T, V.baldes); d.p(T, F.casilleros, n=3, m="locker_rojo"); d.p(T, V.cono, "centro", n=2); d.p(T, F.tacho); d.afiches(T, "tablero_1", "almanaque_2", "poster_9"); d.c(T, V.gabinete, 0.9); d.c(T, V.reloj, 2.1); d.suelo(T, V.papeles)
    # vestuario: uniformes, toallas, ropa del turno que se fue
    d.p(Ve, V.banqueta, "centro", (-36.6, 13.6), w=2.0); d.p(Ve, F.ducha); d.p(Ve, V.canasto); d.p(Ve, F.tacho); d.p(Ve, V.dispensador); d.p(Ve, F.comoda, w=1.2, m="madera_blanca"); d.p(Ve, F.casilleros, n=5, m="locker_azul"); d.c(Ve, V.toallero, 1.3); d.c(Ve, V.reloj, 2.1); d.afiches(Ve, "poster_6", "corcho_2", "almanaque_1"); d.suelo(Ve, V.zapatos, 2); d.suelo(Ve, V.ropa_tirada)
    # encomiendas: mercadería sin entregar
    d.p(En, V.carro_valijas); d.p(En, F.cajas, n=2); d.p(En, F.estanteria, w=2.4, cosas="cajas"); d.p(En, valijas); d.p(En, V.bici); d.p(En, F.archivador, n=2); d.p(En, F.tacho); d.afiches(En, "corcho_1", "mapa_mundi_1", "almanaque_3"); d.c(En, V.reloj, 2.1); d.suelo(En, V.papeles, 2)
    # descanso: la mesa puesta, la tele prendida
    d.p(De, V.butaca, cerca=(40.6, 12.2), m="tela_mostaza"); d.p(De, _pl(1.7, "monstera"), "esquina"); d.p(De, V.perchero); d.p(De, F.expendedora, m="cont_rojo"); d.p(De, F.biblioteca, w=1.2); d.p(De, F.tacho); d.p(De, V.guitarra); d.afiches(De, "pintura_4", "corcho_3", "poster_4", "almanaque_2"); d.c(De, V.reloj, 2.1); d.suelo(De, V.zapatos); d.suelo(De, V.diario)
    # señales y tablero
    d.p(Se, F.estanteria, w=1.4, cosas="archivo"); d.p(Se, V.perchero); d.p(Se, F.tacho); d.p(Se, _pl(1.2, "sansevieria"), "esquina"); d.afiches(Se, "corcho_1", "evacuacion_1"); d.c(Se, V.reloj, 2.1); d.suelo(Se, V.papeles)
    d.p(Ta, V.rollo_cable, d=0.6, m="cont_azul"); d.p(Ta, V.escalera_tijera); d.p(Ta, F.tacho); d.afiches(Ta, "tablero_1", "tablero_2", "evacuacion_1"); d.c(Ta, V.matafuego, 0.9)
    # seguridad: guardia que vio todo por las cámaras
    d.p(Sg, F.sofa, w=1.8, m="cuero"); d.p(Sg, F.archivador, n=3); d.p(Sg, V.impresora); d.p(Sg, V.dispensador); d.p(Sg, F.comoda, w=1.2, m="chapa_gris"); d.p(Sg, F.tacho); d.p(Sg, V.perchero); d.afiches(Sg, "poster_10", "corcho_2", "evacuacion_1", "mapa_mundi_1"); d.c(Sg, V.reloj, 2.1); d.c(Sg, F.pizarra, 0.95, w=1.6, h=0.9, dib=3); d.suelo(Sg, V.papeles)
    d.p(Ba, F.tacho); d.p(Ba, V.canasto); d.p(Ba, F.lavatorio, w=1.2); d.p(Ba, V.valija_abierta, cerca=(-6.6, 16.6)); d.c(Ba, V.toallero, 1.3); d.afiches(Ba, "poster_1", "evacuacion_1")
    # café: mesas servidas, tostadora, diarios
    d.p(Ca, _mesita_cafe, "centro", (-2.4, 11.9)); d.p(Ca, _mesita_cafe, "centro", (2.4, 11.9)); d.p(Ca, _pl(1.9, "palmera", "maceta_blanca"), "esquina"); d.p(Ca, V.vitrina, w=1.2, que="comida"); d.p(Ca, F.tacho); d.p(Ca, V.puff); d.afiches(Ca, "pintura_9", "poster_2", "pintura_7", marco="metal_negro"); d.c(Ca, V.reloj, 2.1); d.c(Ca, V.repisa, 1.6, w=1.2, tema="casa"); d.suelo(Ca, V.diario)
    # cambio: alguien se estaba llevando la plata
    d.p(Cb, V.valija_abierta, cerca=(8.6, 15.2), que="plata"); d.p(Cb, F.archivador, n=2); d.p(Cb, _pl(1.8, "ficus", "maceta_blanca"), "esquina"); d.p(Cb, V.sillas_espera, cerca=(9.8, 11.2)); d.p(Cb, F.tacho); d.p(Cb, F.comoda, w=1.2, m="madera_oscura"); d.afiches(Cb, "pintura_1", "evacuacion_1", marco="oro"); d.c(Cb, V.reloj, 2.1); d.c(Cb, V.camara, 2.5)
    d.p(Op, V.valija_parada, n=2); d.p(Op, V.valija_parada, m="cont_rojo"); d.p(Op, V.guitarra); d.p(Op, V.perchero); d.p(Op, V.juguetero); d.p(Op, V.silla_ruedas); d.p(Op, V.espejo_pie); d.p(Op, F.tacho); d.afiches(Op, "corcho_3", "almanaque_1"); d.c(Op, V.reloj, 2.1); d.suelo(Op, V.zapatos)
    for q, s in ((Bo, -1), (Be, 1)): d.p(q, V.sillas_espera); d.p(q, V.sillas_espera, m="friso_azul"); d.p(q, V.cordones, "centro", (s * 31, 14.0)); d.p(q, F.tacho); d.afiches(q, "mapa_mundi_1", "poster_1", "evacuacion_1", "poster_2"); d.c(q, V.camara, 2.5); d.suelo(q, V.diario)
    for q, n in ((Mo, "poster_5"), (Me, "poster_3")): d.p(q, F.tacho); d.afiches(q, n, "mapa_mundi_1", "evacuacion_1", "poster_1"); d.c(q, V.camara, 2.5)
    for q, n in ((T, 2), (Ve, 2), (En, 2), (De, 2), (Se, 1), (Ta, 1), (Sg, 2), (Ba, 1), (Ca, 2), (Cb, 1), (Op, 1), (Bo, 1), (Be, 1), (Mo, 1), (Me, 1)): d.base(q, "deposito" if q in (T, En, Ta) else "oficina", rej=n)

RECETAS = {
    "nf_oficinas": (oficinas, {"Planta abierta": "oficina", "Gerencia": "oficina", "Sala de reuniones": "reunion", "Cocina de planta": "cocina", "Baños": "baño", "Archivo": "oficina"}),
    "nf_deptos": (deptos, {"Living A": "living", "Living B": "living", "Cocina A": "cocina", "Cocina B": "cocina", "Baño A": "baño", "Baño B": "baño", "Dormitorio A": D_, "Dormitorio B": D_, "Cuarto A": D_, "Estudio B": "oficina"}),
    "nf_hotel": (hotel, {**{"Suite %d" % k: D_ for k in (1, 2, 3, 4, 6)}, **{"Baño %d" % k: "baño" for k in range(1, 7)}}),
    "nf_nucleo_a": (nucleo_a, {"Baño": "baño"}), "nf_nucleo_b": (nucleo_b, {"Baño": "baño"}), "nf_nucleo_c": (nucleo_c, {"Baño": "baño"}), "nf_base": (base, {"Puesto de guardia": "oficina"}), "nf_azotea": (azotea, {}),
    "nf_datos": (datos, {"Monitoreo": "oficina"}), "nf_banco": (banco, {"Gerente del banco": "oficina", "Cajas": "oficina"}), "nf_club": (club, {"Baño del club": "baño"}), "nf_obra": (obra, {"Obrador": "oficina"}),
    "nf_deposito": (deposito, {"Despacho": "oficina", "Vestuario": "baño"}), "nf_presidencia": (presidencia, {"Secretaría": "oficina", "Despacho presidencial": "oficina", "Suite privada": D_, "Baño privado": "baño"}),
    "nf_restaurante": (restaurante, {"Baño del restaurante": "baño"}),
    "nf_penthouse": (penthouse, {"Gran living": "living", "Cocina abierta": "cocina", "Dormitorio principal": D_, "Baño en suite": "baño", "Toilette": "baño"}),
    "nf_clinica": (clinica, {"Consultorio": "oficina"}),
    "nf_m_subte": (subte, {"Vestuario": "baño", "Descanso de maquinistas": "cocina", "Baños": "baño", "Seguridad": "oficina"}),
}
