"""ALAS de la torre Nightfall (24 × 26 m cada una): 11 temas distintos. Cada una cierra dos circuitos entre los pasos de z = −6,5 y z = +6,5
(se entra por uno y se sale por el otro) y no tiene trabas en puertas ni pasillos. Se arman con torre.py."""
import math
from torre_kit import *

def oficinas():
    M = nuevo_ala("oficinas", "OFICINAS", 101, "oficina"); est = {"o": "pared_gris", "g": ("panel_madera", 1.1, "pared_crema"), "b": ("azulejo", 1.8, "pared_lab"), "s": "pared_lab"}
    M.cielos = {k: "cielorraso_placas" for k in ("Planta abierta", "Recepción", "Sistemas", "Archivo", "Cocina de planta", "Sala de reuniones", "Baños")}
    P = M.planta_([("Planta abierta", 6, -9, 19, 9, "alfombra_placas", "o"), ("Recepción", 6, -13, 14, -9, "piso_marmol", "g"), ("Sistemas", 14, -13, 19, -9, "piso_tecnico", "s"), ("Gerencia", 19, -13, 30, -5, "parquet", "g"), ("Sala de reuniones", 19, -5, 30, 4, "alfombra_placas_azul", "g"), ("Archivo", 19, 4, 30, 13, "vinilico_gris", "s"), ("Cocina de planta", 6, 9, 13, 13, "baldosa_clara", "b"), ("Baños", 13, 9, 19, 13, "baldosa_clara", "b")], est)
    M.pv(6, -PA, 1.6, "madera", hojas=2); M.paso(6, PA, 1.6); M.paso(9.6, -9, 2.4); M.pv(16.6, -9, 1.1, "metal"); M.pv(14, -11, 1.1, "metal"); M.pv(19, -7.0, 1.2); M.pv(19, 1.6, 1.4, "vidrio"); M.pv(27.6, -5, 1.2); M.pv(26.6, 4, 1.2); M.pv(19, 6.4, 1.2, "metal"); M.paso(9.2, 9, 1.8); M.pv(15.8, 9, 1.1)
    P.ventana(19, -2.2, 3.4, "ventana", 2.4, 0.9); P.ventana(12.2, -9, 1.6, "ventana", 2.2, 1.05); ventanas_ala(M, (-9, -0.6, 8.6), (22.5, 26.5, 10), (22.5, 26.5, 9.4)); P.armar()
    H = M.H
    for (x, z, r) in ((9.2, -4.4, 0), (11.4, -4.4, 0), (9.2, 1.0, 0), (11.4, 1.0, 0), (15.2, -4.0, 0), (15.2, 1.4, 180), (9.4, 5.2, 180), (11.6, 5.2, 180)): F.cubiculo(M, x, z, 0, r, 1.9, 1.8, 1 + (x > 15))
    F.archivador(M, *H["Planta abierta"].E(4.6, 0.62), n=3); F.planta(M, 18.4, 8.4, 0, 1.7, "ficus", "maceta_blanca"); F.planta(M, 6.6, 8.3, 0, 1.3, "monstera"); F.planta(M, 6.6, -3.4, 0, 1.5, "palmera", "maceta_blanca"); F.tacho(M, 18.6, -8.5); F.pizarra(M, *H["Planta abierta"].pO(0.6, 0.95), 2.6, 1.2)
    r = H["Recepción"]; F.barra_bar(M, 9.8, -11.7, 0, 0, 3.0, "madera_noble", "recepcion"); M.modelo("classic_laptop", 9.2, -11.75, 1.1, 180, solid=False); M.cartel("NIGHTFALL", *r.pN(9.8, 2.1)[:3], 0, 3.4, 0.5, "cartel_negro", "ADMINISTRACIÓN · PISO TÉCNICO"); F.sofa(M, *r.O(-11.6, 0.92), w=1.9, m="cuero"); F.planta(M, 6.6, -9.7, 0, 1.4, "sansevieria", "maceta_blanca", 0.2)
    r = H["Sistemas"]; F.rack(M, 17.2, -12.3, 0, 0, 3); F.caja_militar(M, 14.6, -12.4, 0, 90, 0.8, "gris_oscuro", "electronica")
    r = H["Gerencia"]; F.escritorio(M, 24.6, -9.6, 0, 0, 2.2, 0.95, "madera_oscura", 1); F.biblioteca(M, *r.N(20.4, 0.34), w=1.9); F.caja_fuerte(M, *r.E(-12.0, 0.68)); F.sofa(M, *r.O(-10.4, 0.92), w=1.9); F.mesa_ratona(M, 21.2, -10.3, 0, 90); F.alfombra(M, 24.6, -9.0, 0, 4.2, 3.2, "alfombra"); F.cuadro(M, *r.pO(-10.4, 1.35), 1.6, 0.9, "cuadro_a"); F.planta(M, 29.4, -5.7, 0, 1.6, "ficus"); F.comoda(M, *r.S(22.6, 0.5), w=1.6, m="madera_oscura")
    r = H["Sala de reuniones"]; F.mesa_reunion(M, 24.4, -0.6, 0, 0, 5.0, 1.5, "madera_oscura", 10); F.pantalla_pared(M, *r.pS(23.2, 1.0), 2.4, 1.3); F.comoda(M, *r.S(21.0, 0.5), w=1.2); F.planta(M, 29.4, -4.4, 0, 1.5, "monstera")
    r = H["Archivo"]
    for z in (6.6, 9.0, 11.4): F.estanteria(M, 24.8, z - 0.0, 0, 0, 3.4, 2.1, 0.5, 0.9, "chapa_gris", "archivador", "archivo"); 
    F.archivador(M, *r.O(10.4, 0.62), n=4); F.archivador(M, *r.E(11.4, 0.62), n=3); F.cajas(M, 20.2, 12.4, 0, 0, 3)
    r = H["Cocina de planta"]; F.mesada(M, *r.S(8.2, 0.62), w=1.8); F.heladera(M, *r.S(6.6, 0.7)); F.expendedora(M, *r.E(11.9, 0.82), m="cont_azul"); F.tacho(M, 12.4, 9.5)
    r = H["Baños"]
    for k in (14.0, 15.6): F.inodoro(M, *r.S(k, 0.68)); M.caja(k + 0.8, 12.15, 0.12, 0.05, 1.95, 1.5, "madera_blanca", True, 0, "biombo")
    F.lavatorio(M, *r.E(11.4, 0.48), w=1.5); F.botiquin(M, 18.79, 9.85, 1.3, 90)
    for x in (8.6, 12.4, 16.6):
        for z in (-6.6, -2.2, 2.2, 6.6): F.panel_techo(M, x, z, ALTO, 44, NEU, on=not (x == 16.6 and z == 2.2))
    F.panel_techo(M, 9.8, -10.9, ALTO, 38, NEU); F.panel_techo(M, 16.4, -10.6, ALTO, 30, FRI); [F.foco_techo(M, x, z, ALTO, 30, CAL) for x in (21.5, 25, 28.4) for z in (-11, -7)]; F.colgante(M, 23.0, -0.6, ALTO, 36, CAL, 0.6, 1.0); F.colgante(M, 25.8, -0.6, ALTO, 36, CAL, 0.6, 1.0)
    F.panel_techo(M, 22, 5.4, ALTO, 36, NEU); F.panel_techo(M, 24.8, 10.2, ALTO, 34, NEU); F.panel_techo(M, 28.4, 8.0, ALTO, 30, NEU); F.panel_techo(M, 9.6, 11, ALTO, 34, NEU); F.panel_techo(M, 16, 10.6, ALTO, 30, NEU)
    M.rep("Planta abierta", 2, 2); M.zona_("Recepción y sistemas", 6, -13, 19, -9); M.rep("Gerencia"); M.rep("Sala de reuniones"); M.rep("Archivo"); M.zona_("Cocina y baños", 6, 9, 19, 13)
    M.foto("abierta", [7.0, 1.7, 8.0], [16, 1.0, -5], 18); M.foto("gerencia", [27.6, 1.7, -5.9], [21.5, 0.8, -12], 18); M.cerrar()

def deptos():
    M = nuevo_ala("deptos", "DEPARTAMENTOS", 102, "casa"); est = {"p": ("panel_madera", 1.0, "pared_crema"), "l": "pared_crema", "g": "pared_gris", "v": "pared_verde", "b": ("azulejo", 2.0, "pared_lab"), "c": "pared_lab"}
    P = M.planta_([("Palier", 6, -8, 9, 8, "piso_marmol", "p"), ("Pasillo", 9, -1, 30, 1, "alfombra", "p"), ("Lavadero", 6, -13, 9, -8, "baldosa_clara", "b"), ("Bauleras", 6, 8, 9, 13, "hormigon_pulido", "c"),
                   ("Living A", 9, -9, 19, -1, "parquet", "l"), ("Cocina A", 9, -13, 15.5, -9, "baldosa_damero", "b"), ("Baño A", 15.5, -13, 19, -9, "baldosa_clara", "b"), ("Dormitorio A", 19, -13, 30, -7, "laminado", "v"), ("Cuarto A", 19, -7, 30, -1, "laminado", "g"),
                   ("Living B", 19, 1, 30, 9, "laminado", "g"), ("Cocina B", 23.5, 9, 30, 13, "baldosa_clara", "b"), ("Baño B", 19, 9, 23.5, 13, "baldosa_clara", "b"), ("Dormitorio B", 9, 1, 19, 7, "parquet", "l"), ("Estudio B", 9, 7, 19, 13, "parquet", "v")], est)
    M.pv(6, -PA, 1.6, "madera", hojas=2); M.paso(6, PA, 1.6); P.abierto("Palier", "Pasillo"); M.pv(7.4, -8, 1.1, "metal"); M.pv(7.4, 8, 1.1, "metal"); M.pv(9, -4.6, 1.2); M.pv(9, -11.0, 1.1); M.paso(12.0, -9, 1.6); M.pv(17.2, -9, 1.1); M.pv(19, -8.1, 1.1); M.pv(19, -3.6, 1.2); M.pv(27.4, -7, 1.2); M.pv(26.0, -1, 1.2)
    M.pv(21.6, 1, 1.2); M.pv(11.4, 1, 1.2); M.pv(19, 4.6, 1.2); M.paso(27.0, 9, 1.6); M.pv(21.4, 9, 1.1); M.pv(19, 11.2, 1.1); M.pv(13.4, 7, 1.2); M.pv(9, 10.6, 1.1)
    ventanas_ala(M, (-10, -4, 5, 11.4), (11.5, 24.5), (12, 16, 27)); P.armar(); H = M.H
    r = H["Palier"]; F.planta(M, 6.6, -1.0, 0, 1.6, "ficus"); F.comoda(M, *r.O(1.0, 0.5), w=1.2); F.cuadro(M, *r.pO(1.0, 1.35), 1.0, 0.8, "cuadro_b"); M.cartel("DEPTO A", *r.pE(-3.4, 1.9), 0.7, 0.24, "cartel_negro")
    r = H["Lavadero"]; F.lavarropas(M, *r.N(6.7, 0.62)); F.lavarropas(M, *r.N(7.35, 0.62)); F.estanteria(M, *r.O(-9.6, 0.5), w=1.6, d=0.45, cosas="comida")
    r = H["Bauleras"]; F.estanteria(M, *r.O(10.6, 0.5), w=2.4, d=0.45); F.cajas(M, 8.0, 12.5, 0, 0, 2); 
    r = H["Living A"]; F.alfombra(M, 13.0, -4.4, 0, 3.6, 2.6, "alfombra_gris"); F.sofa(M, 13.0, -3.0, 0, 180, 2.4, "tela_azul"); F.mesa_ratona(M, 13.0, -4.6); F.mueble_tv(M, *r.N(14.8, 0.42), w=1.7, on=True); F.mesa_comer(M, 16.6, -5.9, 0, 90, 1.5, 0.85, "madera_noble", 4); F.comoda(M, *r.S(16.2, 0.5), w=1.2); F.planta(M, 18.4, -1.6, 0, 1.7, "monstera"); F.lampara_pie(M, 11.0, -1.6); F.cuadro(M, *r.pS(13.2, 1.5), 1.6, 0.9, "cuadro_c")
    r = H["Cocina A"]; F.mesada(M, *r.N(12.4, 0.62), w=1.8); F.heladera(M, *r.N(14.9, 0.7)); F.cocina(M, *r.N(13.7, 0.62)); F.tacho(M, 9.6, -12.6); 
    r = H["Baño A"]; F.inodoro(M, *r.N(16.2, 0.68)); F.ducha(M, 18.35, -12.4); F.lavatorio(M, *r.O(-10.6, 0.48), w=0.9); F.botiquin(M, 18.79, -10.6, 1.3, 90)
    r = H["Dormitorio A"]; F.cama(M, *r.N(24.5, 2.1)[:2], 0, 0, 1.7, "tela_roja"); F.mesita(M, 23.2, -12.63); F.mesita(M, 25.8, -12.63); F.ropero(M, *r.O(-11.2, 0.62), w=2.4); F.comoda(M, *r.S(23.4, 0.5), w=1.4); F.planta(M, 29.3, -12.3, 0, 1.4, "palmera", "maceta_blanca"); F.alfombra(M, 24.5, -10.2, 0, 3.0, 2.0, "alfombra")
    r = H["Cuarto A"]; F.cama(M, *r.E(-2.2, 2.1)[:2], 0, 90, 1.1, "tela_azul"); F.ropero(M, *r.S(21.4, 0.62), w=1.8); F.escritorio(M, *r.N(22.6, 0.7)[:3], 0, 1.4, 0.65); F.mesita(M, 29.6, -3.3, 0, 90)
    r = H["Living B"]; F.sofa(M, 25.0, 6.4, 0, 180, 2.6, "tela_gris"); F.alfombra(M, 25.0, 4.9, 0, 3.8, 2.8, "alfombra_azul"); F.mesa_ratona(M, 25.0, 4.9); F.mueble_tv(M, *r.N(25.0, 0.42), w=2.0, on=False); F.biblioteca(M, *r.O(7.2, 0.34), w=1.7); F.planta(M, 29.3, 1.8, 0, 1.8, "ficus"); F.lampara_pie(M, 29.2, 7.9); F.cuadro(M, *r.pN(28.4, 1.4), 1.0, 0.8, "cuadro_a")
    r = H["Cocina B"]; F.mesada(M, *r.S(27.4, 0.62), w=2.4, anafe=True); F.heladera(M, *r.S(25.6, 0.7)); F.tacho(M, 24.0, 9.6)
    r = H["Baño B"]; F.inodoro(M, *r.S(20.2, 0.68)); F.lavatorio(M, *r.S(21.6, 0.48), w=0.9); F.ducha(M, 22.85, 12.35); F.botiquin(M, 23.29, 10.4, 1.3, 90)
    r = H["Dormitorio B"]; F.cama(M, *r.E(2.6, 2.1)[:2], 0, 90, 1.6, "tela_oscura"); F.mesita(M, 18.6, 1.5, 0, 90); F.ropero(M, *r.S(16.6, 0.62), w=2.4); F.comoda(M, *r.O(4.4, 0.5), w=1.4); F.planta(M, 9.7, 6.3, 0, 1.2, "sansevieria", "maceta_blanca", 0.2); F.valija(M, 15.0, 1.6, 0, 8)
    r = H["Estudio B"]; F.escritorio(M, 15.6, 10.4, 0, 180, 1.8, 0.8, "madera_oscura", 2); F.biblioteca(M, *r.N(16.8, 0.34), w=2.2); F.sofa(M, *r.S(14.0, 0.92), w=1.8); F.caja_fuerte(M, *r.S(18.4, 0.68), w=0.6, h=0.7); F.archivador(M, *r.O(8.2, 0.62), n=2)
    for z in (-6, -2, 2, 6): F.foco_techo(M, 7.5, z, ALTO, 30, CAL)
    for x in (11, 15.5, 20, 24.5, 28.6): M.aplique(x, -0.92, 1.95, 0, 11, CAL, 5)
    F.colgante(M, 16.6, -5.9, ALTO, 40, CAL); F.foco_techo(M, 12, -4.5, ALTO, 30, CAL); F.foco_techo(M, 12.6, -7.6, ALTO, 20, CAL); F.panel_techo(M, 12.0, -11, ALTO, 38, NEU); F.panel_techo(M, 17.2, -11, ALTO, 28, NEU, w=0.6); F.foco_techo(M, 24.5, -9.6, ALTO, 34, CAL); F.foco_techo(M, 21.5, -9.2, ALTO, 18, CAL); F.foco_techo(M, 24.6, -3.8, ALTO, 34, CAL)
    F.colgante(M, 25.0, 4.9, ALTO, 40, CAL, 0.6, 0.7); F.foco_techo(M, 21.2, 3.0, ALTO, 24, CAL); F.panel_techo(M, 26.8, 11, ALTO, 36, NEU); F.panel_techo(M, 21.2, 10.8, ALTO, 28, NEU, w=0.6); F.foco_techo(M, 14.0, 4.0, ALTO, 34, CAL); F.foco_techo(M, 14.5, 10.2, ALTO, 34, CAL); F.panel_techo(M, 7.4, -10.4, ALTO, 24, NEU, w=0.6); F.panel_techo(M, 7.4, 10.4, ALTO, 20, FRI, w=0.6)
    M.zona_("Palier y pasillo", 6, -8, 9, 8); M.zona_("Pasillo", 9, -1, 30, 1); M.zona_("Lavadero y cocina A", 6, -13, 19, -9); M.zona_("Living A", 9, -9, 19, -1); M.zona_("Dormitorio A", 19, -13, 30, -7); M.zona_("Cuarto A", 19, -7, 30, -1); M.zona_("Living B", 19, 1, 30, 9); M.zona_("Cocina y baño B", 19, 9, 30, 13); M.zona_("Dormitorio B", 9, 1, 19, 7); M.zona_("Estudio B y bauleras", 6, 7.0, 19, 13)
    M.foto("living", [16.6, 1.65, -1.9], [10, 0.7, -9], 18); M.foto("dormitorio", [29.2, 1.65, -7.6], [22, 0.6, -12], 18); M.foto("livingb", [20.0, 1.65, 1.8], [28, 0.6, 8], 18); M.cerrar()

def hotel():
    M = nuevo_ala("hotel", "HOTEL", 103, "hotel"); est = {"p": ("panel_madera", 1.1, "pared_bordo"), "h": "pared_crema", "k": "pared_verde", "b": ("azulejo", 2.0, "pared_lab"), "c": "pared_lab"}
    S_ = [("Galería", 6, -9, 9.5, 9, "alfombra", "p"), ("Corredor", 9.5, -1.5, 30, 1.5, "alfombra", "p"), ("Blanquería", 6, -13, 9.5, -9, "vinilico_gris", "c"), ("Conserjería", 6, 9, 9.5, 13, "madera_piso", "p")]
    for k, (a, b) in enumerate(((9.5, 16.5), (16.5, 23.5), (23.5, 30))): S_ += [("Suite %d" % (k + 1), a, -9.5, b, -1.5, "alfombra_gris" if k != 1 else "parquet", "h" if k != 1 else "k"), ("Suite %d" % (k + 4), a, 1.5, b, 9.5, "parquet" if k != 1 else "alfombra_gris", "k" if k != 1 else "h")] + [("Baño %d" % (k + 1), a, -13, b, -9.5, "baldosa_clara", "b"), ("Baño %d" % (k + 4), a, 9.5, b, 13, "baldosa_clara", "b")]
    P = M.planta_(S_, est); M.pv(6, -PA, 1.6, "madera", hojas=2); M.paso(6, PA, 1.6); P.abierto("Galería", "Corredor"); M.pv(7.8, -9, 1.1, "metal"); M.pv(7.8, 9, 1.1)
    for s in (-1, 1):
        for x in (11.0, 18.0, 25.0): M.pv(x, 1.5 * s, 1.1); M.pv(x + 0.1, 9.5 * s, 1.0)
        M.pv(16.5, 7.6 * s, 1.1); M.pv(23.5, 7.6 * s, 1.1); M.pv(9.5, 7.4 * s, 1.1)
    ventanas_ala(M, (-5.5, 0, 5.5), (14.4, 21.4, 28), (14.4, 21.4, 28), w=1.8, ant=1.0); P.armar(); H = M.H
    for k in range(6):
        r = H["Suite %d" % (k + 1)]; s = -1 if k < 3 else 1; x = r.cx + 0.5; zc = 5.5 * s; w_ = r.x1 - r.x0
        if k != 4: F.cama(M, *r.E(4.6 * s, 2.1)[:2], 0, 90, 1.7, ["tela_roja", "tela_azul", "tela_oscura"][k % 3]); [F.mesita(M, r.x1 - 0.38, 4.6 * s + q, 0, 90) for q in (-1.25, 1.25)]
        else: F.sofa(M, *r.E(4.6 * s, 0.92), w=2.2, m="cuero"); F.mesa_ratona(M, r.x1 - 2.0, 4.6 * s, 0, 90); F.valija(M, r.x0 + 3.4, 8.8, 0, 8)
        F.mueble_tv(M, *r.O(4.4 * s, 0.42), w=1.5, tv=1.1, on=k in (1, 3)); F.ropero(M, r.x1 - 1.35 if s < 0 else r.x1 - 1.35, 1.5 * s + s * (0.115 + 0.31), 0, 180 if s < 0 else 0, w=1.8) if k % 3 != 0 or True else None
        F.cuadro(M, *(r.pE(4.6 * s, 1.55)), 1.3, 0.7, ["cuadro_a", "cuadro_b", "cuadro_c"][k % 3])
        b = H["Baño %d" % (k + 1)]; zf = b.N if s < 0 else b.S; F.inodoro(M, *b.E(11.9 * s, 0.68)); F.lavatorio(M, *b.O(11.4 * s, 0.48), w=1.0); F.ducha(M, b.x0 + 2.8, 12.3 * s, 0, 0 if s < 0 else 180) if k % 2 == 0 else F.comoda(M, *zf(b.x0 + 2.6, 0.5), w=0.9, m="madera_blanca")
        F.foco_techo(M, r.cx - 1.4, zc, ALTO, 26, CAL); F.foco_techo(M, r.cx + 1.6, zc, ALTO, 26, CAL); F.panel_techo(M, b.cx, 11.2 * s, ALTO, 26, NEU, w=0.6)
        M.cartel("%d" % (k + 1), *(H["Corredor"].pN(r.x0 + 2.45, 1.7) if s < 0 else H["Corredor"].pS(r.x0 + 2.45, 1.7)), 0.26, 0.26, "cartel_negro")
    r = H["Galería"]; F.sofa(M, *r.O(0, 0.92), w=2.2, m="cuero"); F.planta(M, 6.65, -2.1, 0, 1.7, "palmera", "maceta_blanca"); F.planta(M, 6.65, 2.1, 0, 1.7, "palmera", "maceta_blanca"); F.cuadro(M, *r.pO(0, 1.3), 2.0, 1.0, "cuadro_c")
    r = H["Corredor"]; F.comoda(M, *r.E(0, 0.5), w=1.2, m="madera_oscura"); F.planta(M, 29.55, 1.05, 0, 1.2, "sansevieria", "maceta_blanca", 0.18)
    r = H["Blanquería"]; F.estanteria(M, *r.N(7.6, 0.5), w=2.6, d=0.5); F.lavarropas(M, *r.O(-10.6, 0.62))
    r = H["Conserjería"]; F.casilleros(M, *r.S(7.4, 0.5), n=4, m="chapa_roja"); F.caja_fuerte(M, *r.S(8.9, 0.68), w=0.6, h=0.8)
    for z in (-7, -3.6, 0, 3.6, 7): F.foco_techo(M, 7.8, z, ALTO, 26, CAL)
    for x in (13, 17.2, 21.4, 25.6): M.aplique(x + 1.2, -1.42, 1.95, 0, 12, CAL, 5); M.aplique(x + 0.4, 1.42, 1.95, 180, 12, CAL, 5)
    F.panel_techo(M, 7.7, -11, ALTO, 24, NEU, w=0.6); F.foco_techo(M, 7.7, 11, ALTO, 26, CAL)
    M.zona_("Galería", 6, -9, 9.5, 9); M.zona_("Corredor", 9.5, -1.5, 30, 1.5); M.zona_("Blanquería y baño 1", 6, -13, 16.5, -9.5 + 0.0); M.zona_("Conserjería y baño 4", 6, 9.5, 16.5, 13)
    for k, (a, b) in enumerate(((9.5, 16.5), (16.5, 23.5), (23.5, 30))): M.zona_("Suite %d" % (k + 1), a, -9.5, b, -1.5); M.zona_("Suite %d" % (k + 4), a, 1.5, b, 9.5)
    M.zona_("Baños 2 y 3", 16.5, -13, 30, -9.5); M.zona_("Baños 5 y 6", 16.5, 9.5, 30, 13)
    M.zf[2]["rect"] = [6, -13, 16.5, -9]; M.zf[3]["rect"] = [6, 9, 16.5, 13]                      # (los dos cuartos del frente llegan a ±9)
    for q in M.zf:
        if q["n"] in ("Suite 1", "Suite 4"): pass
    M.foto("suite", [10.2, 1.65, -8.6], [16, 0.6, -2.5], 18); M.foto("corredor", [10.0, 1.65, 0], [29, 1.2, 0], 20); M.cerrar()

def datos():
    M = nuevo_ala("datos", "CENTRO DE DATOS", 104, "tecnica"); est = {"s": "pared_lab", "o": "pared_oscura", "c": ("pared_baja", 1.2, "pared_gris")}
    P = M.planta_([("Esclusa", 6, -8, 12, 8, "piso_tecnico", "c"), ("Energía", 6, -13, 12, -8, "hormigon_pulido", "c"), ("Taller", 6, 8, 12, 13, "vinilico_gris", "c"), ("Servidores", 12, -13, 30, 2, "piso_tecnico", "s"), ("Monitoreo", 12, 2, 23, 13, "alfombra_azul", "o"), ("Guardia armada", 23, 2, 30, 13, "piso_epoxi", "c")], est)
    M.pv(6, -PA, 1.6, "metal", hojas=2); M.paso(6, PA, 1.6); M.pv(9.4, -8, 1.2, "metal"); M.pv(9.4, 8, 1.2, "metal"); M.pv(12, -5.4, 1.4, "metal"); M.pv(12, -10.6, 1.2, "metal"); M.pv(12, 4.8, 1.4, "metal"); M.pv(17.0, 2, 1.4, "metal"); M.pv(26.6, 2, 1.4, "blindada"); M.pv(23, 10.6, 1.2, "metal"); M.pv(12, 10.8, 1.2, "metal")
    P.ventana(20.6, 2, 3.2, "ventana", 2.3, 1.0); P.ventana(12, -1.6, 2.4, "ventana", 2.3, 1.0); ventanas_ala(M, (-7, 7.5), (), (9, 26.5), w=2.0, ant=1.2); P.armar(); H = M.H
    for x in (15.6, 19.6, 23.6):
        for z0 in (-10.2, -5.0): None
    for z in (-10.6, -7.4, -4.2, -1.1):
        for x in (16.6, 22.4): F.rack(M, x, z, 0, 0 if z in (-10.6, -4.2) else 180, 5)
        F.rack(M, 27.2, z, 0, 0 if z in (-10.6, -4.2) else 180, 3)
    for z in (-9.0, -2.7): M.caja(20.5, z, 2.55, 15, 0.1, 0.4, "rejilla_piso", False, 0, "cano"); M.caja(20.5, z, 2.66, 15, 0.05, 0.3, "cable", False, 0, "cano")
    r = H["Energía"]; Z.tableros(M, *r.N(8.6, 0.6)[:3], 5, 0, 0.8); F.caja_militar(M, 6.8, -10.0, 0, 270, 0.9, "gris_electrico", "electronica")
    r = H["Esclusa"]; M.mueble([Z.B(-0.65, 0, 0, 0.14, 2.2, 0.6, "equipo_gris"), Z.B(0.65, 0, 0, 0.14, 2.2, 0.6, "equipo_gris"), Z.B(0, 0, 2.2, 1.44, 0.2, 0.6, "equipo_gris"), Z.B(0, 0.31, 2.24, 0.5, 0.1, 0.01, "pantalla_verde"), Z.INV(-0.65, 0, 0, 0.16, 2.2, 0.6), Z.INV(0.65, 0, 0, 0.16, 2.2, 0.6)], 9.4, -4.0, 0, 0, False, "marco"); F.escritorio(M, 7.4, 0.2, 0, 270, 1.8, 0.8, "gris_oscuro", 2); F.sofa(M, *r.E(1.4, 0.92), w=1.8, m="cuero"); F.planta(M, 11.4, 7.3, 0, 1.4, "sansevieria", "maceta_gris"); M.cartel("DATOS", *r.pE(-3.7, 2.05), 1.4, 0.36, "cartel_azul", "ACCESO CON CREDENCIAL")
    r = H["Taller"]; F.estanteria(M, *r.O(10.6, 0.5), w=2.6); Z.mesa(M, 8.6, 12.45, 0, 2.2, 0.7, 0.9, 180, "madera_clara"); F.botin_mesa(M, 8.6, 12.45, 0.9, 180, "electronica") if hasattr(F, "botin_mesa") else M.botin("electronica", 8.6, 12.45, 0.9, 180, (2.2, 0.2, 0.7), arriba=True); M.modelo("classic_laptop", 8.0, 12.45, 0.9, 180, solid=False)
    r = H["Monitoreo"]; Z.consola(M, 17.4, 9.0, 0, 5.0, 180, 5, "metal_negro"); Z.consola(M, 17.4, 5.9, 0, 3.6, 180, 4, "metal_negro")
    for k in range(4): F.pantalla_pared(M, *r.pS(14.2 + k * 2.0, 1.1), 1.9, 1.15, ["pantalla_on", "pantalla_verde", "pantalla_on", "pantalla_ambar"][k], 14)
    [F.silla_of(M, x, 7.8 if q else 4.75, 0, 0) for q, x in ((1, 15.8), (1, 17.4), (1, 19.0), (0, 16.4), (0, 18.4))]; F.archivador(M, *r.E(7.8, 0.62), n=2); M.botin("computadora", 17.4, 9.0, 0.95, 180, (2.0, 0.5, 0.5), arriba=True); M.botin("computadora", 17.4, 5.9, 0.95, 180, (2.0, 0.5, 0.5), arriba=True)
    r = H["Guardia armada"]; F.casilleros(M, *r.E(8.6, 0.5), n=6, m="gris_oscuro"); F.caja_militar(M, 28.9, 12.5, 0, 180, tipo="caja_armas"); F.caja_militar(M, 27.5, 12.5, 0, 180, m="gris_oscuro", tipo="caja_municion"); Z.mesa(M, 25.6, 6.6, 0, 2.2, 0.9, 0.9, 90, "gris_oscuro"); M.botin("caja_municion", 25.6, 6.6, 0.9, 0, (0.9, 0.3, 2.2), arriba=True); F.sofa(M, *r.O(5.6, 0.92), w=1.8, m="cuero"); F.botiquin(M, *r.pE(4.6, 1.3)[:3], 90)
    for z in (-12.1, -9.0, -5.8, -2.7, 0.7):
        for x in (15, 20, 25, 28.6): F.panel_techo(M, x, z, ALTO, 30, FRI, on=not (z == -5.8 and x > 18), w=1.2, d=0.3)
    [F.panel_techo(M, 9, z, ALTO, 34, FRI) for z in (-5.6, 0, 5.6)]; F.panel_techo(M, 9, -10.4, ALTO, 28, NEU); F.panel_techo(M, 9, 10.4, ALTO, 34, NEU); [F.foco_techo(M, x, z, ALTO, 12, (0.55, 0.72, 1.0)) for x in (14.4, 20.4) for z in (3.4, 7.4)]; [F.panel_techo(M, 26.6, z, ALTO, 34, NEU) for z in (4.6, 10)]
    M.rep("Servidores", 2, 2); M.rep("Monitoreo", 2, 1); M.rep("Guardia armada"); M.rep("Esclusa"); M.zona_("Energía", 6, -13, 12, -8); M.zona_("Taller", 6, 8, 12, 13)
    M.foto("servidores", [13.2, 1.7, -9.0], [27, 1.2, -9.0], 18); M.foto("monitoreo", [22.2, 1.75, 2.8], [15, 1.2, 12], 18); M.cerrar()

def banco():
    M = nuevo_ala("banco", "BANCO", 105, "marmol"); est = {"m": ("marmol", 1.2, "pared_crema"), "v": "chapa_blanca", "g": ("panel_madera", 1.1, "pared_verde"), "c": "pared_gris"}
    P = M.planta_([("Hall bancario", 6, -9, 17, 9, "piso_marmol", "m"), ("Cajas", 6, -13, 17, -9, "vinilico_gris", "c"), ("Espera VIP", 6, 9, 17, 13, "alfombra_verde", "g"), ("Antebóveda", 17, -5, 20, 5, "piso_marmol", "m"), ("Bóveda", 20, -5, 30, 5, "chapa_piso", "v"), ("Sala de conteo", 17, -13, 30, -5, "vinilico_gris", "c"), ("Gerente del banco", 17, 5, 30, 13, "parquet", "g")], est)
    M.pv(6, -PA, 1.6, "madera", hojas=2); M.paso(6, PA, 1.6); M.paso(14.4, -9, 1.6); M.pv(8.0, -9, 1.1, "metal"); M.paso(11.5, 9, 2.4); M.paso(17, 0, 2.6, 2.6); M.pv(20, 0, 1.6, "blindada", alto=2.3, llave="tarjeta_boveda"); M.pv(18.5, -5, 1.2, "metal"); M.pv(18.5, 5, 1.2); M.pv(17, -11, 1.2, "metal"); M.pv(17, 11, 1.2); 
    ventanas_ala(M, (-9, 9), (22, 26), (9, 14, 22, 26)); P.armar(); H = M.H
    for s in (-1, 1): M.columna(9.6, 3.0 * s, 0, ALTO, 0.55, "marmol"); M.columna(14.0, 3.0 * s, 0, ALTO, 0.55, "marmol")
    r = H["Hall bancario"]
    for k, x in enumerate((9.8, 12.2)): None
    F.barra_bar(M, 11.8, 0, 0, 90, 4.2, "marmol"); F.registradora(M, 11.75, -1.2, 1.1, 270); F.registradora(M, 11.75, 1.2, 1.1, 270); [F.sofa(M, *r.O(z, 0.92), w=1.9, m="cuero") for z in (-2.4, 2.4)]; F.planta(M, 6.7, 0, 0, 1.8, "ficus", "maceta_blanca"); F.planta(M, 16.4, -8.3, 0, 1.6, "palmera", "maceta_blanca"); F.planta(M, 16.4, 8.3, 0, 1.6, "palmera", "maceta_blanca"); M.cartel("BANCO MERIDIANO", *r.pE(-4.2, 2.2), 3.2, 0.5, "cartel_negro", "PRIVADO · DESDE 1931")
    r = H["Cajas"]; [(F.escritorio(M, x, -11.6, 0, 0, 1.6, 0.75, "madera_clara", 1), None) for x in (8.2, 11.6)]; F.archivador(M, *r.N(14.4, 0.62), n=4); F.caja_fuerte(M, *r.N(16.4, 0.68), w=0.7, h=1.0)
    r = H["Espera VIP"]; F.sofa(M, *r.S(8.6, 0.92), w=2.4); F.sofa(M, *r.S(14.0, 0.92), w=2.4); F.mesa_ratona(M, 8.6, 10.9); F.botellero(M, *r.O(11.4, 0.4), w=2.0); F.planta(M, 11.3, 12.4, 0, 1.6, "monstera")
    # bóveda: cajas de seguridad, lingotes y carros de dinero
    r = H["Bóveda"]
    for (q, dd) in ((r.N(25.2, 0.5), 7.0), (r.S(25.2, 0.5), 7.0)):
        s = [Z.B(0, -0.02, 0.05, dd, 2.3, 0.44, "chapa_gris"), Z.INV(0, 0, 0, dd, 2.35, 0.5)]
        for a in range(int(dd / 0.5)):
            for f in range(7): s += [Z.B(-dd / 2 + 0.25 + a * 0.5, 0.205, 0.08 + f * 0.32, 0.47, 0.295, 0.02, "acero_cepillado"), Z.C(-dd / 2 + 0.4 + a * 0.5, 0.222, 0.2 + f * 0.32, 0.03, 0.03, "metal_negro")]
        M.mueble(s, *q, True, "mueble"); [M.botin("caja_seguridad", q[0] + u, q[1], 0.6, q[3], (1.6, 1.2, 0.5)) for u in (-2.4, 0, 2.4)]
    F_ = lambda x, z, n: M.mueble([Z.B(0, 0, 0, 1.1, 0.14, 0.8, "madera_palet"), Z.INV(0, 0, 0, 1.1, 0.75, 0.8)] + [Z.B(-0.36 + a * 0.24, -0.2 + b * 0.4, 0.15 + f * 0.09, 0.21, 0.08, 0.36, "oro") for f in range(n) for a in range(4) for b in range(2) if f < 4 or a in (1, 2)], x, z, 0, 0, True, "palet")
    F_(25.0, -0.9, 6); M.botin("oro", 25.0, -0.9, 0, 0, (1.1, 0.75, 0.8)); F_(28.6, 0.6, 5); M.botin("oro", 28.6, 0.6, 0, 90, (1.1, 0.75, 0.8))
    M.mueble([Z.B(0, 0, 0, 1.1, 0.14, 0.9, "acero_cepillado"), Z.INV(0, 0, 0, 1.1, 0.9, 0.9)] + [Z.B(-0.33 + a * 0.33, -0.28 + b * 0.28, 0.15 + f * 0.13, 0.3, 0.12, 0.25, "billete") for f in range(5) for a in range(3) for b in range(3)], 25.0, 1.5, 0, 0, True, "palet"); M.botin("dinero", 25.0, 1.5, 0, 180, (1.1, 0.9, 0.9))
    r = H["Sala de conteo"]; Z.mesa(M, 23.0, -9.4, 0, 3.6, 1.2, 0.9, 0, "gris_oscuro", solid=True); [M.caja(21.8 + a * 0.4, -9.6 + b * 0.36, 0.9, 0.32, 0.1 + 0.05 * ((a + b) % 3), 0.24, "billete", False, 0, "papel") for a in range(6) for b in range(2)]; M.botin("dinero", 23.0, -9.4, 0.9, 180, (2.6, 0.3, 1.1), arriba=True); F.estanteria(M, *r.N(28.4, 0.5), w=2.4, tipo="archivador", cosas="archivo"); F.caja_fuerte(M, *r.E(-8.4, 0.68), w=0.9, h=1.4); F.caja_militar(M, *r.S(22.4, 0.58)[:3], 180, m="gris_oscuro", tipo="dinero"); F.archivador(M, *r.N(19.4, 0.62), n=3)
    r = H["Gerente del banco"]; F.escritorio(M, 25.4, 9.4, 0, 180, 2.4, 1.0, "madera_oscura", 1); F.biblioteca(M, *r.S(19.0, 0.34), w=2.0); F.caja_fuerte(M, *r.E(12.0, 0.68), w=0.8, h=1.1); F.sofa(M, *r.O(8.4, 0.92), w=2.0); F.alfombra(M, 25.4, 9.0, 0, 4.4, 3.4, "alfombra_verde"); F.planta(M, 29.4, 5.7, 0, 1.7, "ficus"); F.comoda(M, *r.N(24.4, 0.5), w=1.6, m="madera_oscura"); F.cuadro(M, *r.pN(24.4, 1.35), 1.8, 1.0, "cuadro_c")
    [F.colgante(M, 11.8, z, ALTO, 44, CAL, 0.7, 0.7) for z in (-1.4, 1.4)]; [F.foco_techo(M, x, z, ALTO, 26, CAL) for x in (8.0, 15.4) for z in (-6.4, -1.8, 1.8, 6.4)]; [F.foco_techo(M, 11.8, z, ALTO, 24, CAL) for z in (-6, 6)]
    [F.panel_techo(M, x, -11, ALTO, 32, NEU) for x in (9.6, 14.6)]; [F.foco_techo(M, x, 11, ALTO, 26, CAL) for x in (8.6, 14)]; F.panel_techo(M, 18.5, -3, ALTO, 24, NEU, w=0.6); F.panel_techo(M, 18.5, 3, ALTO, 24, NEU, w=0.6); [F.panel_techo(M, x, z, ALTO, 42, FRI) for x in (23, 27.4) for z in (-1.4, 1.4)]; [F.panel_techo(M, x, -9.2, ALTO, 38, NEU) for x in (20.6, 25.2, 28.6)]; F.colgante(M, 25.4, 9.4, ALTO, 40, CAL); F.foco_techo(M, 20, 8.4, ALTO, 26, CAL)
    M.rep("Hall bancario", 1, 2); M.rep("Cajas"); M.rep("Espera VIP"); M.zona_("Antebóveda", 17, -5, 20, 5); M.rep("Bóveda"); M.rep("Sala de conteo"); M.rep("Gerente del banco")
    M.foto("hall", [7.0, 1.75, 8.2], [15.5, 1.0, -6], 18); M.foto("boveda", [20.9, 1.7, 3.6], [28, 0.8, -3], 17); M.cerrar()

def club():
    M = nuevo_ala("club", "CLUB NOCTURNO", 106, "club"); est = {"o": "pared_oscura", "b": "pared_bordo", "p": ("panel_madera", 1.1, "pared_bordo"), "c": "pared_gris", "a": ("azulejo", 2.0, "pared_lab")}
    M.sombra = ("Pista", "Escenario")
    P = M.planta_([("Entrada del club", 6, -8, 10, 8, "alfombra", "p"), ("Pista", 10, -7, 23, 7, "piso_epoxi_negro", "o"), ("Escenario", 23, -7, 30, 7, "madera_oscura_piso", "o"), ("Barra", 10, -13, 23, -7, "parquet", "p"), ("Privados", 23, -13, 30, -7, "alfombra", "b"), ("Casino", 10, 7, 23, 13, "alfombra_verde", "p"), ("Depósito de bebidas", 23, 7, 30, 13, "hormigon_pulido", "c"), ("Guardarropa", 6, -13, 10, -8, "alfombra", "p"), ("Baño del club", 6, 8, 10, 13, "baldosa_damero", "a")], est)
    M.pv(6, -PA, 1.6, "madera", hojas=2); M.paso(6, PA, 1.6); M.paso(10, -3.0, 2.0); M.paso(10, 3.4, 2.0); P.abierto("Pista", "Escenario"); P.abierto("Pista", "Barra"); M.pv(8.0, -8, 1.1); M.pv(8.0, 8, 1.1); M.pv(10, -10.2, 1.2); M.pv(23, -10.4, 1.2); M.pv(26.6, -7, 1.2); M.paso(15.0, 7, 2.2); M.pv(26.6, 7, 1.2, "metal"); M.pv(23, 10.4, 1.2, "metal"); M.pv(10, 10.4, 1.1)
    ventanas_ala(M, (0,), (13,), (13, 19), w=2.4, ant=0.9); P.armar(); H = M.H
    r = H["Entrada del club"]; F.sofa(M, *r.O(0, 0.92), w=2.2, m="cuero_rojo"); F.cuadro(M, *r.pO(0, 1.3), 1.8, 1.0, "cuadro_b"); F.expendedora(M, *r.E(0.2, 0.82), m="gris_oscuro"); M.cartel("ECLIPSE", *r.pE(5.9, 2.0), 1.8, 0.5, "cartel_ambar", "CLUB PRIVADO")
    r = H["Guardarropa"]; F.ropero(M, *r.N(8.0, 0.62), w=3.0, m="madera_oscura"); F.casilleros(M, *r.O(-10.2, 0.5), n=3, m="chapa_roja")
    r = H["Barra"]; F.botellero(M, *r.N(18.0, 0.4), w=5.0); F.barra_bar(M, 17.6, -10.6, 0, 0, 5.6); F.registradora(M, 19.4, -10.65, 1.1, 0); [F.taburete(M, 15.4 + k * 1.1, -9.75, 0, "cuero_rojo") for k in range(5)]; F.heladera(M, *r.N(21.6, 0.7), m="gris_oscuro"); F.mesa_ratona(M, 12.0, -8.6, 0, 0, 0.9, 0.9)
    r = H["Pista"]                                                        # damero luminoso en el piso y bola de espejos
    for a in range(5):
        for b in range(5):
            c = ["neon_violeta", "piso_luz_a", "piso_luz_b", "metal_negro"][(a * 3 + b * 5 + a * b) % 4]; M.caja(14.0 + a * 1.2, -2.4 + b * 1.2, 0.002, 1.14, 0.014, 1.14, c, False, 0, "piso_pintado")
    M.torno(16.4, 0, 2.2, [[0, 0], [0.2, 0.05], [0.3, 0.2], [0.3, 0.32], [0.2, 0.46], [0, 0.52]], "acero_brillo", "y", 18, "luminaria"); M.seg([16.4, 2.7, 0], [16.4, 3.0, 0], 0.02, "metal_negro", "luminaria")
    [F.sofa(M, x, 5.9, 0, 180, 2.4, "cuero_rojo") for x in (11.8, 19.4)]; F.mesa_ratona(M, 19.4, 4.5, 0, 0, 0.9, 0.6); F.mesa_ratona(M, 11.8, 4.5, 0, 0, 0.9, 0.6)
    for z in (-3.4, 0, 3.4): None
    r = H["Escenario"]; M.mueble([Z.B(0, 0, 0, 2.4, 0.95, 0.8, "metal_negro"), Z.B(0, 0, 0.95, 2.5, 0.05, 0.9, "gris_oscuro"), Z.B(0, 0.41, 0.2, 2.2, 0.5, 0.01, "neon_violeta"), Z.B(-0.6, 0, 1.0, 0.5, 0.05, 0.5, "metal_pintado"), Z.B(0.6, 0, 1.0, 0.5, 0.05, 0.5, "metal_pintado"), Z.C(-0.6, 0, 1.05, 0.34, 0.02, "metal_negro"), Z.C(0.6, 0, 1.05, 0.34, 0.02, "metal_negro"), Z.INV(0, 0, 0, 2.5, 1.05, 0.9)], 26.4, 0, 0, 90, True, "mueble"); M.botin("cajon", 26.4, 0, 0, 270, (2.4, 1.0, 0.9))
    for s in (-1, 1): M.mueble([Z.B(0, 0, 0, 0.9, 1.9, 0.8, "metal_negro"), Z.T_(0, 0.41, 0.5, [[0, 0], [0.3, 0], [0.36, 0.03], [0.3, 0.05], [0.1, 0.0]], "gris_oscuro", "z", 22), Z.T_(0, 0.41, 1.3, [[0, 0], [0.3, 0], [0.36, 0.03], [0.3, 0.05], [0.1, 0.0]], "gris_oscuro", "z", 22), Z.INV(0, 0, 0, 0.9, 1.9, 0.85)], 24.8, 5.4 * s, 0, 90, True, "mueble"); M.reticulado([24.6, 2.72, -5.6 * 1.0], [24.6, 2.72, 5.6], 0.24, 0.03, "acero_estructura") if s > 0 else None
    r = H["Privados"]; F.sofa(M, *r.E(-10, 0.92), w=2.6, m="cuero_rojo"); F.sofa(M, *r.N(24.8, 0.92), w=2.4, m="cuero_rojo"); F.mesa_ratona(M, 27.2, -9.8, 0, 90, 0.9, 0.5); F.cuadro(M, *r.pN(24.8, 1.4), 1.6, 0.9, "cuadro_c"); F.caja_fuerte(M, *r.N(29.2, 0.68), w=0.6, h=0.7)
    r = H["Casino"]
    for x in (13.0, 19.6): M.mueble([Z.B(0, 0, 0.72, 2.5, 0.08, 1.4, "madera_oscura"), Z.B(0, 0, 0.8, 2.3, 0.012, 1.2, "tela_verde"), Z.B(0, 0, 0, 1.0, 0.72, 0.5, "madera_oscura"), Z.INV(0, 0, 0, 2.5, 0.82, 1.4)] + [Z.C(-0.9 + k * 0.22, 0.35 - 0.1 * (k % 2), 0.812, 0.05, 0.02 + 0.012 * (k % 4), ["cont_rojo", "metal_negro", "cont_azul", "oro"][k % 4]) for k in range(9)] + [Z.B(-0.4 + k * 0.2, -0.2, 0.812, 0.07, 0.002, 0.1, "equipo_blanco", rot=10 * k) for k in range(4)], x, 10.2, 0, 0, True, "mueble"); M.botin("dinero", x, 10.2, 0.8, 0, (2.4, 0.2, 1.3), arriba=True); [F.taburete(M, x + a, 10.2 + b, 0, "cuero_rojo") for a in (-0.7, 0.7) for b in (-1.05, 1.05)]; F.colgante(M, x, 10.2, ALTO, 34, CAL, 0.8, 1.0)
    F.caja_fuerte(M, *r.E(8.2, 0.68), w=0.7, h=1.0)
    r = H["Depósito de bebidas"]; F.estanteria(M, *r.E(10.0, 0.5), w=3.6, cosas="comida", tipo="alacena"); F.estanteria(M, *r.S(25.6, 0.5), w=2.8, cosas="comida", tipo="alacena"); F.heladera(M, *r.O(8.2, 0.7), m="gris_oscuro")
    r = H["Baño del club"]; [F.inodoro(M, *r.O(z, 0.68)) for z in (10.4, 12.2)]; M.caja(7.0, 11.3, 0.12, 1.5, 1.95, 0.05, "madera_oscura", True, 0, "biombo"); F.lavatorio(M, *r.S(9.0, 0.48), w=1.2)
    # luces: neones violeta/azul, barra cálida, casino verde
    for z in (-5.2, 5.2): M.caja(16.5, z, 2.8, 10.0, 0.05, 0.08, "neon_violeta", False, 0, "luminaria"); M.luz("panel", 16.5, z, 2.74, 60, [0.62, 0.30, 1.0], 9, eje="x", largo=9)
    M.caja(29.86, 0, 1.0, 0.03, 0.06, 8.0, "neon_azul", False, 0, "luminaria"); M.caja(29.86, 0, 2.3, 0.03, 0.06, 8.0, "neon_rosa", False, 0, "luminaria"); M.luz("panel", 29.6, 0, 2.2, 40, [1.0, 0.25, 0.6], 8, eje="z", largo=7); M.luz("spot", 13, 0, 2.9, 60, [0.3, 0.6, 1.0], 8, a=[16.4, 0, 0], cono=50); M.luz("spot", 24.6, 3, 2.7, 60, [1.0, 0.3, 0.65], 8, a=[18, 0, 0], cono=45); M.luz("spot", 24.6, -3, 2.7, 60, [0.35, 0.5, 1.0], 8, a=[17, 0, 1], cono=45); M.luz("foco", 16.4, 0, 0.5, 12, [0.62, 0.34, 1.0], 6)
    [F.colgante(M, x, -10.6, ALTO, 26, CAL, 0.36, 0.9) for x in (15.6, 17.6, 19.6)]; F.foco_techo(M, 12, -9, ALTO, 18, CAL); [F.foco_techo(M, 8, z, ALTO, 24, CAL) for z in (-5.6, -1.4, 1.6, 5.6)]; F.foco_techo(M, 8, -10.6, ALTO, 24, CAL); F.panel_techo(M, 8, 10.6, ALTO, 26, NEU); F.foco_techo(M, 26.4, -10, ALTO, 18, (1.0, 0.5, 0.42)); F.lampara_pie(M, 23.7, -12.3, 0, 16, (1.0, 0.55, 0.4)); F.panel_techo(M, 26.4, 10, ALTO, 28, NEU)
    M.rep("Entrada del club"); M.rep("Pista", 1, 2); M.rep("Escenario"); M.rep("Barra"); M.rep("Privados"); M.rep("Casino"); M.rep("Depósito de bebidas"); M.zona_("Guardarropa", 6, -13, 10, -8); M.zona_("Baño del club", 6, 8, 10, 13)
    M.foto("pista", [11.0, 1.7, 6.2], [22, 1.0, -5], 18); M.foto("casino", [22.2, 1.7, 7.8], [13, 0.8, 11.5], 18); M.cerrar()

def obra():
    M = nuevo_ala("obra", "PISO EN OBRA", 107, "obra"); est = {"h": "hormigon", "l": "ladrillo", "d": "durlock"}
    P = M.planta_([("Losa en obra", 6, -13, 20, 3, "hormigon_piso", "h"), ("Obrador", 20, -13, 30, -4, "hormigon_piso", "d"), ("Pañol", 20, -4, 30, 4, "hormigon_piso", "l"), ("Futuras oficinas", 6, 3, 17, 13, "hormigon_piso", "d"), ("Montacargas", 17, 4, 30, 13, "hormigon_piso", "l"), ("Paso de obra", 17, 3, 20, 4, "hormigon_piso", "h")], est, cielo="hormigon", zocalo=None)
    M.paso(6, -PA, 1.6); M.paso(6, PA, 1.6); M.paso(20, -8.4, 2.0); M.paso(20, -1.0, 1.8); M.paso(12.0, 3, 2.4); P.abierto("Paso de obra", "Losa en obra"); P.abierto("Paso de obra", "Montacargas"); M.paso(17, 9.4, 2.0); M.pv(26.4, -4, 1.3, "metal"); M.paso(25.0, 4, 1.8)
    ventanas_ala(M, (-8.6, 0, 8.5), (9, 13.5, 24.5), (9, 13, 21, 26), w=3.2, ant=0.6); P.armar(); H = M.H
    for (x, z) in ((10.6, -9.4), (15.4, -9.4), (10.6, -2.8), (15.4, -2.8)): M.columna(x, z, 0, ALTO, 0.5, "hormigon_claro")
    F.andamio(M, 13.0, -11.9, 0, 0); F.nylon(M, 13.0, -6.2, 0, 0, 3.4); F.nylon(M, 8.0, -0.4, 0, 0, 2.6); F.pila_placas(M, 17.6, -11.8, 0, 0, 10); F.bolsas_cemento(M, 18.8, -5.0, 0, 90); M.cajon(6.9, -12.2, 0, 1.2, 1.1, 1.0, 0); F.caja_militar(M, 17.6, 1.9, 0, 180, 1.0, "cont_naranja", "herramientas"); M.tambores(7.0, -3.4, 0, 2); M.palet(17.9, -7.6, 0, 1.0, 0, "lona_carga"); F.bolsas_cemento(M, 7.0, 2.3, 0, 90, 5)
    r = H["Obrador"]; F.escritorio(M, 24.6, -9.4, 0, 0, 1.8, 0.8, "madera_palet", 0, False); M.modelo("classic_laptop", 24.4, -9.4, 0.745, 0, solid=False); M.botin("computadora", 24.4, -9.4, 0.75, 0, (0.5, 0.4, 0.3), arriba=True); F.casilleros(M, *r.E(-9.6, 0.5), n=5, m="chapa_gris"); F.pizarra(M, *r.pN(22.0, 0.95), 2.0, 1.1, "papel"); F.heladera(M, *r.N(29.45, 0.7), m="equipo_blanco"); F.cajas(M, 20.52, -4.45, 0, 0, 3)
    r = H["Pañol"]; F.estanteria(M, *r.E(0, 0.5), w=4.0, tipo="herramientas"); F.estanteria(M, *r.N(23.2, 0.5), w=2.6, tipo="herramientas"); M.modelo("metal_tool_chest", 21.0, 2.9, 0, 270); M.botin("herramientas", 21.0, 2.9, 0, 270, (0.9, 1.0, 0.5)); M.modelo("portable_generator", 24.4, 0.4, 0, 20, cubierta=True)
    r = H["Futuras oficinas"]; F.pila_placas(M, 9.6, 10.6, 0, 90, 12); F.nylon(M, 13.2, 8.0, 0, 90, 3.2); F.andamio(M, 15.4, 11.6, 0, 90); M.palet(7.4, 12.0, 0, 1.0, 0, "lona_carga"); F.cajas(M, 14.8, 4.0, 0, 0, 4)
    r = H["Montacargas"]; M.palet(21.4, 11.6, 0, 1.1, 0); M.palet(24.0, 11.8, 0, 0.9, 10, "arpillera"); M.cajon(28.8, 11.8, 0, 1.2, 1.1, 1.0, 0); F.bolsas_cemento(M, 28.6, 5.6, 0, 90, 5); F.reja(M, "v", 26.9, 9.8, 12.9, 0, 2.4); F.cajas(M, 29.2, 8.6, 0, 90, 4); M.tambores(18.0, 5.0, 0, 3)
    M.cano([(6.4, 2.6, 2.4), (19.6, 2.6, 2.4)], 0.16, "caño_rojo"); M.cano([(6.4, 2.75, -12.4), (29.6, 2.75, -12.4)], 0.22, "caño_gris"); M.cano([(17.6, 2.7, 12.4), (29.6, 2.7, 12.4)], 0.2, "caño_gris")
    # poca luz: guirnaldas y dos reflectores de obra; el resto queda para esconderse
    def reflector(x, z, ax, az, e=120):
        a = math.atan2(az - z, ax - x); M.mueble([Z.SG([math.cos(k * 2.094) * 0.35, 0, math.sin(k * 2.094) * 0.35], [0, 1.3, 0], 0.03, "baranda") for k in range(3)] + [Z.B(0, 0, 1.3, 0.3, 0.24, 0.12, "metal_negro", rot=math.degrees(a) + 90 + 180), Z.INV(0, 0, 0, 0.3, 1.5, 0.3)], x, z, 0, 0, False, "luminaria"); M.caja(x + math.cos(a) * 0.07, z + math.sin(a) * 0.07, 1.33, 0.26, 0.18, 0.02, "farol_on", False, math.degrees(a) - 90, "luminaria"); M.luz("spot", x + math.cos(a) * 0.12, z + math.sin(a) * 0.12, 1.42, e, [1.0, 0.86, 0.62], 13, a=[ax, 0.6, az], cono=95)
    reflector(18.9, -11.0 + 1.0, 10.0, -6.0, 150); reflector(7.0, 8.6, 14, 9.5, 110); reflector(18.0, 12.3, 25, 8, 110)
    for (x, z) in ((8.4, -8), (13, -8.2), (8.4, 0.9), (24.6, -8), (25.4, 0.6), (23.6, 7.4)): M.seg([x, 3.0, z], [x, 2.55, z], 0.015, "cable", "luminaria"); M.P("sph", x, z, 2.42, 0.13, 0.15, 0.13, "farol_on", False, 0, "luminaria"); M.luz("foco", x, z, 2.4, 13, [1.0, 0.72, 0.42], 6)
    M.rep("Losa en obra", 2, 2); M.rep("Obrador"); M.rep("Pañol"); M.rep("Futuras oficinas", 1, 1); M.zona_("Montacargas", 17, 3, 30, 13); M.zf[-1]["rect"] = [17, 4, 30, 13]; M.zf[2]["rect"][3] = -5; M.zf[3]["rect"] = [13, -5, 20, 4]; M.zf[1]["rect"][3] = 3
    M.foto("losa", [7.0, 1.7, -4.8], [18, 1.2, -9.5], 18); M.foto("montacargas", [18.0, 1.7, 5.2], [28, 0.8, 11.5], 18); M.cerrar()

def archivo():
    M = nuevo_ala("deposito", "DEPÓSITO", 108, "galpon"); est = {"g": ("friso_azul", 1.2, "pared_gris"), "l": "ladrillo", "o": "pared_crema"}
    P = M.planta_([("Depósito general", 6, -13, 21, 4, "piso_epoxi", "g"), ("Despacho", 6, 4, 14, 13, "vinilico_gris", "o"), ("Paquetería", 14, 4, 21, 13, "piso_epoxi", "g"), ("Carga", 21, -13, 30, -2, "hormigon_pulido", "l"), ("Jaula", 21, -2, 30, 6, "hormigon_pulido", "l"), ("Vestuario", 21, 6, 30, 13, "baldosa_clara", "g")], est, cielo="cielorraso")
    M.pv(6, -PA, 1.6, "metal", hojas=2); M.paso(6, PA, 1.6); M.paso(10.0, 4, 1.8); M.paso(18.0, 4, 2.2); M.paso(21, -8.0, 2.4, 2.6); M.pv(21, 0.6, 1.4, "reja"); M.pv(14, 10.6, 1.2); M.pv(21, 9.8, 1.2, "metal"); M.pv(26.4, 6, 1.2, "metal"); M.paso(27.0, -2, 1.8)
    P.ventana(14, 7.0, 2.4, "ventana", 2.2, 1.05); ventanas_ala(M, (-9.5, 9.5), (), (10, 25), w=2.4, ant=1.2); P.armar(); H = M.H
    for x in (9.4, 12.2, 15.0, 17.8): [F.estanteria(M, x, z, 0, 90, 3.4, 2.4, 0.6, 0.8, "chapa_azul" if x in (9.4, 15.0) else "chapa_gris") for z in (-10.9, -4.0)]
    F.cajas(M, 7.2, -0.3 + 0.2, 0, 90, 3); M.palet(12.4, 1.6, 0, 1.0, 0); M.cajon(20.2, 2.9, 0, 1.0, 1.0, 1.0, 0)
    r = H["Despacho"]; F.escritorio(M, 10.4, 9.0, 0, 180, 1.8, 0.8, "madera_clara", 2); F.archivador(M, *r.S(8.0, 0.62), n=4); F.sofa(M, *r.O(9.6, 0.92), w=1.8); F.heladera(M, *r.S(13.2, 0.7), m="equipo_blanco"); F.planta(M, 6.7, 12.3, 0, 1.4, "ficus"); F.comoda(M, *r.N(7.6 + 0.0, 0.5), w=1.2)
    r = H["Paquetería"]; Z.mesa(M, 17.4, 8.4, 0, 3.0, 1.0, 0.9, 0, "madera_clara"); [M.caja(16.4 + k * 0.6, 8.4 + 0.1 * (k % 2), 0.9, 0.4, 0.2 + 0.08 * (k % 3), 0.32, "carton", False, 9 * k, "papel") for k in range(4)]; M.botin("caja_carton", 17.4, 8.4, 0.9, 0, (2.6, 0.4, 0.9), arriba=True); F.estanteria(M, *r.S(17.6, 0.5), w=4.0)
    r = H["Carga"]; M.palet(23.4, -11.4, 0, 1.2, 0); M.palet(25.6, -11.4, 0, 1.0, 0, "arpillera"); M.cajon(28.6, -11.6, 0, 1.2, 1.1, 1.0, 5); M.cajon(28.6, -6.0, 0, 1.2, 1.1, 1.0, -6); F.caja_militar(M, 22.6, -3.0, 0, 180); F.cajas(M, 25.2, -6.6, 0, 0, 5)
    r = H["Jaula"]; F.caja_militar(M, 29.4, 3.6, 0, 90, tipo="caja_armas"); F.caja_militar(M, 29.4, 1.6, 0, 90, tipo="caja_municion"); F.estanteria(M, *r.S(23.4, 0.5), w=3.0, tipo="caja_armas"); F.caja_fuerte(M, *r.E(-0.4 - 0.6, 0.68), w=0.9, h=1.3); F.caja_militar(M, 21.9, 3.6, 0, 270, tipo="caja_militar"); M.palet(24.6, -1.2, 0, 0.8, 0, "lona_carga"); M.cajon(21.9, -1.2, 0, 1.0, 0.9, 0.9, 0)
    r = H["Vestuario"]; F.casilleros(M, *r.S(27.6, 0.5), n=8, m="chapa_verde"); F.casilleros(M, *r.O(12.0, 0.5), n=3, m="chapa_verde"); M.modelo("painted_wooden_bench", 26.6, 10.0, 0, 0) ; F.lavatorio(M, *r.E(8.6, 0.48), w=1.4); F.botiquin(M, *r.pN(24.0, 1.3)[:3], 0)
    for x in (7.7, 10.8, 13.6, 16.4, 19.6): [M.tubo_luz(x, z, 2.94, 1.5, "z", 34 if (x, z) != (13.6, -4) else 0, NEU, on=(x, z) != (13.6, -4)) for z in (-10.5, -4)]
    [M.tubo_luz(x, 1.4, 2.94, 1.5, "x", 34, NEU) for x in (9, 14.4, 18.8)]; F.panel_techo(M, 10, 8.4, ALTO, 40, NEU); [F.panel_techo(M, 17.4, z, ALTO, 32, NEU) for z in (6.2, 10)]; [M.tubo_luz(x, -7.4, 2.94, 1.5, "x", 32, CAL) for x in (23.6, 27.6)]; M.aplique(25.5, 5.9, 2.2, 180, 30, ROJ, 8); M.aplique(22.0, -1.9, 2.2, 0, 16, CAL, 6); F.panel_techo(M, 25.4, 9.4, ALTO, 32, NEU)
    M.rep("Depósito general", 2, 2); M.rep("Despacho"); M.rep("Paquetería"); M.rep("Carga"); M.rep("Jaula"); M.rep("Vestuario")
    M.foto("pasillos", [7.4, 1.7, 2.6], [15, 1.0, -9], 18); M.foto("jaula", [21.8, 1.7, 5.2], [29, 0.8, 0], 18); M.cerrar()

def gerencia():
    M = nuevo_ala("presidencia", "PRESIDENCIA", 109, "lujo"); est = {"p": ("panel_madera", 1.1, "pared_crema"), "o": ("panel_madera", 2.2, "pared_verde"), "g": "pared_gris", "b": ("marmol", 2.0, "pared_crema"), "a": "pared_lab"}
    P = M.planta_([("Galería de arte", 6, -8, 15, 8, "piso_marmol", "a"), ("Secretaría", 6, -13, 15, -8, "parquet", "p"), ("Biblioteca", 6, 8, 15, 13, "parquet", "o"), ("Despacho presidencial", 15, -13, 30, -2, "parquet", "o"), ("Bar privado", 15, -2, 30, 5, "marmol_piso_negro", "p"), ("Suite privada", 15, 5, 25, 13, "alfombra_gris", "g"), ("Baño privado", 25, 5, 30, 13, "piso_marmol", "b")], est)
    M.pv(6, -PA, 1.6, "madera", hojas=2); M.paso(6, PA, 1.6); M.pv(10.4, -8, 1.4, hojas=2); M.pv(10.4, 8, 1.4, hojas=2); M.paso(15, 1.4, 2.4, 2.6); M.pv(15, -10.4, 1.3); M.pv(22.4, -2, 1.6, hojas=2); M.pv(18.0, 5, 1.2); M.pv(15, 10.8, 1.2); M.pv(25, 8.4, 1.1)
    ventanas_ala(M, (-10, -5.5, 1.5), (19, 23.5, 27.6), (18, 22), w=3.4, ant=0.45); P.armar(); H = M.H
    r = H["Galería de arte"]                                               # pedestales, esculturas y una pecera
    for (x, z, m) in ((9.0, -4.0, "marble_bust_01"), (12.2, 4.4, "marble_bust_01"), (12.2, -4.6, "bronze_whale_statue"), (9.0, 4.2, "horse_statue_01")): 
        M.mueble([Z.B(0, 0, 0, 0.5, 1.0, 0.5, "marmol"), Z.B(0, 0, 1.0, 0.56, 0.04, 0.56, "marmol_negro"), Z.INV(0, 0, 0, 0.56, 1.6, 0.56)], x, z, 0, 0, True, "mueble"); M.modelo(m, x, z, 1.04, 200, esc=0.42 if "whale" in m else 2.4 if "horse" in m else 1.15, solid=False); M.botin("arte", x, z, 1.04, 0, (0.5, 0.5, 0.5), arriba=True)
    M.mueble([Z.B(0, 0, 0, 2.6, 0.75, 0.7, "madera_oscura"), Z.B(0, 0, 0.75, 2.6, 0.75, 0.7, "agua_pecera"), Z.B(0, 0, 1.5, 2.64, 0.1, 0.74, "madera_oscura"), Z.INV(0, 0, 0, 2.6, 1.6, 0.7)] + [Z.E(-1.0 + k * 0.27, 0.352, 0.95 + 0.4 * ((k * 5) % 7) / 7, 0.13, 0.06, 0.012, ["cont_naranja", "oro", "cont_celeste"][k % 3]) for k in range(8)], 10.6, 0, 0, 0, True, "mueble"); M.luz("foco", 10.6, 0.9, 1.2, 14, [0.35, 0.75, 1.0], 6); M.luz("foco", 10.6, -0.9, 1.2, 14, [0.35, 0.75, 1.0], 6)
    [F.cuadro(M, *r.pO(z, 1.1), 1.8, 1.2, c) for z, c in ((-2.6, "cuadro_a"), (0.6, "cuadro_c"), (3.8, "cuadro_b"))]; F.cuadro(M, *r.pE(-4.6, 1.1), 2.2, 1.3, "cuadro_b"); F.planta(M, 14.3, -7.3, 0, 1.9, "ficus", "maceta_blanca"); F.planta(M, 14.3, 7.3, 0, 1.9, "ficus", "maceta_blanca")
    r = H["Secretaría"]; F.escritorio(M, 8.6, -10.8, 0, 0, 2.0, 0.85, "madera_noble", 2); F.archivador(M, *r.N(12.4, 0.62), n=4, m="madera_noble"); F.planta(M, 14.3, -12.3, 0, 1.5, "monstera")
    r = H["Biblioteca"]; F.biblioteca(M, *r.S(8.0, 0.34), w=3.0, h=2.6); F.biblioteca(M, *r.S(12.4, 0.34), w=3.0, h=2.6); F.sillon(M, 6.75, 9.0, 0, 300); F.sillon(M, 14.0, 9.2, 0, 60); F.lampara_pie(M, 10.2, 12.2)
    r = H["Despacho presidencial"]; F.alfombra(M, 24.4, -8.4, 0, 6.0, 4.4, "alfombra"); F.escritorio(M, 24.6, -9.6, 0, 180, 3.0, 1.2, "madera_oscura", 1); F.biblioteca(M, *r.O(-6.6, 0.34), w=3.4, h=2.6); F.caja_fuerte(M, *r.E(-2.9, 0.68), w=1.0, h=1.3); F.sofa(M, 19.6, -5.4, 0, 270, 2.4); F.mesa_ratona(M, 21.0, -5.4, 0, 90, 1.3, 0.7); F.sofa(M, 22.6, -5.4, 0, 90, 2.4); F.planta(M, 15.7, -12.3, 0, 2.0, "ficus", "maceta_blanca"); F.planta(M, 29.3, -12.3, 0, 1.9, "palmera", "maceta_blanca"); F.comoda(M, *r.S(26.4, 0.5), w=2.0, m="madera_oscura"); F.cuadro(M, *r.pS(26.4, 1.35), 2.2, 1.1, "cuadro_c"); M.botin("valija", 21.0, -5.4, 0.41, 0, (0.7, 0.3, 1.2), arriba=True)
    r = H["Bar privado"]; F.botellero(M, *r.S(23.0, 0.4), w=4.0); F.barra_bar(M, 23.0, 3.1, 0, 180, 4.6, "marmol_negro"); [F.taburete(M, 21.4 + k * 1.05, 2.25) for k in range(4)]; F.sofa(M, *r.N(18.2, 0.92), w=2.6, m="cuero_blanco"); F.sofa(M, *r.N(27.4, 0.92), w=2.6, m="cuero_blanco"); F.mesa_ratona(M, 27.4, 0.4); F.planta(M, 29.3, 4.2, 0, 1.6, "monstera", "maceta_blanca")
    r = H["Suite privada"]; F.cama(M, 20.0, 11.85, 0, 180, 2.0, "tela_oscura"); F.mesita(M, 18.55, 12.6, 0, 180, "madera_oscura"); F.mesita(M, 21.45, 12.6, 0, 180, "madera_oscura"); F.ropero(M, *r.O(8.0, 0.62), w=3.0, m="madera_oscura"); F.mueble_tv(M, *r.N(21.8, 0.42), w=2.2, tv=1.7, on=True); F.alfombra(M, 20.0, 10.2, 0, 3.6, 2.2, "alfombra_azul"); F.caja_fuerte(M, *r.S(24.4, 0.68), w=0.6, h=0.6)
    r = H["Baño privado"]; F.lavatorio(M, *r.O(11.0, 0.48), w=2.0, m="marmol_negro"); F.inodoro(M, *r.E(6.4, 0.68)); M.mueble([Z.T_(0, 0, 0, [[0.62, 0], [0.78, 0.5], [0.8, 0.6], [0.72, 0.6], [0.6, 0.2], [0, 0.16]], "equipo_blanco", lados=30), Z.INV(0, 0, 0, 1.4, 0.6, 1.4)], 28.6, 11.6, 0, 0, True, "mueble"); F.planta(M, 29.4, 9.4, 0, 1.4, "palmera", "maceta_blanca"); F.botiquin(M, *r.pO(12.5, 1.3)[:3], 270)
    [M.luz("spot", x, z, 2.95, 30, list(CAL), 6, a=[tx, 1.2, z], cono=60) for x, z, tx in ((8.2, -2.6, 6), (8.2, 0.6, 6), (8.2, 3.8, 6), (13.2, -4.6, 15))]; [F.foco_techo(M, x, z, ALTO, 26, CAL) for x in (9, 12.2) for z in (-6, -2.2, 2.2, 6)]; [F.foco_techo(M, x, -10.4, ALTO, 28, CAL) for x in (8.6, 12.6)]; [F.foco_techo(M, x, 10.2, ALTO, 24, CAL) for x in (8, 12.8)]
    F.colgante(M, 24.6, -9.4, ALTO, 50, CAL, 0.9, 0.8); [F.foco_techo(M, x, z, ALTO, 24, CAL) for x in (17.6, 21, 28) for z in (-11, -4.6)]; [F.colgante(M, 21.4 + k * 1.05, 3.0, ALTO, 16, CAL, 0.28, 0.9) for k in range(4)]; [F.foco_techo(M, x, 0.2, ALTO, 22, CAL) for x in (17.6, 23, 27.6)]; [F.foco_techo(M, x, 8.6, ALTO, 22, CAL) for x in (17.4, 22.6)]; F.panel_techo(M, 27.6, 7.4, ALTO, 28, NEU); F.panel_techo(M, 27.6, 11.4, ALTO, 28, NEU)
    M.rep("Galería de arte", 1, 2); M.rep("Secretaría"); M.rep("Biblioteca"); M.rep("Despacho presidencial", 2, 1); M.rep("Bar privado"); M.rep("Suite privada"); M.rep("Baño privado")
    M.foto("despacho", [16.0, 1.75, -3.0], [25, 1.0, -11], 18); M.foto("galeria", [6.9, 1.7, 7.2], [13, 1.1, -5], 18); M.foto("bar", [16.0, 1.7, -1.0], [26, 1.0, 4], 18); M.cerrar()

def clinica():
    M = nuevo_ala("clinica", "CLÍNICA", 111, "clinica"); est = {"h": ("friso_hosp", 1.2, "pared_hosp"), "a": ("azulejo_verde", 2.0, "pared_hosp"), "f": ("friso_azul", 1.2, "pared_lab")}
    P = M.planta_([("Sala de espera", 6, -8, 13, 8, "baldosa_clara", "h"), ("Farmacia", 6, -13, 13, -8, "vinilico_azul", "f"), ("Consultorio", 6, 8, 13, 13, "vinilico_verde", "h"), ("Pasillo clínico", 13, -1.5, 30, 1.5, "vinilico_gris", "h"), ("Quirófano", 13, -13, 21, -1.5, "vinilico_verde", "a"), ("Laboratorio", 21, -13, 30, -1.5, "vinilico_azul", "f"), ("Internación", 13, 1.5, 24, 13, "vinilico_verde", "h"), ("Terapia", 24, 1.5, 30, 13, "vinilico_azul", "h")], est)
    M.pv(6, -PA, 1.6, "metal", hojas=2); M.paso(6, PA, 1.6); P.abierto("Sala de espera", "Pasillo clínico"); M.pv(9.4, -8, 1.2); M.pv(9.4, 8, 1.2); M.pv(13, -10.6, 1.2); M.pv(16.6, -1.5, 1.6, "metal", hojas=2); M.pv(21, -4.4, 1.2, "metal"); M.pv(26.4, -1.5, 1.2); M.pv(17.0, 1.5, 1.6, hojas=2); M.pv(26.8, 1.5, 1.2); M.pv(24, 10.4, 1.2); M.pv(13, 10.6, 1.2)
    ventanas_ala(M, (-7, 0, 7), (9.5, 25.5), (9.5, 18.5), w=2.2, ant=1.0); P.armar(); H = M.H
    r = H["Sala de espera"]; M.mueble([Z.B(0, 0, 0, 3.4, 1.05, 0.7, "madera_clara"), Z.B(0, 0, 1.05, 3.5, 0.06, 0.86, "equipo_blanco"), Z.B(0, 0.36, 0.3, 3.3, 0.4, 0.02, "friso_hosp"), Z.INV(0, 0, 0, 3.5, 1.12, 0.86)], 9.6, 2.6, 0, 180, True, "mostrador"); F.registradora(M, 10.4, 2.6, 1.11, 180); [F.silla(M, *r.O(z, 0.46), "friso_azul", "acero_brillo") for z in (-3.6, -2.9, -2.2, -1.5)]; F.planta(M, 6.6, 0.2, 0, 1.6, "ficus", "maceta_blanca"); F.expendedora(M, *r.E(-4.0, 0.82), m="cont_celeste"); Z.cruz(M, 6.16, 2.0, 2.2, 270)
    r = H["Farmacia"]; F.estanteria(M, *r.N(9.9, 0.5), w=3.2, tipo="botiquin", cosas="comida", m="chapa_blanca"); F.estanteria(M, *r.O(-9.9, 0.5), w=2.4, tipo="botiquin", cosas="comida", m="chapa_blanca"); F.botiquin(M, 12.0, -12.915, 1.3, 0)
    r = H["Consultorio"]; F.escritorio(M, 8.4, 10.6, 0, 270, 1.6, 0.75, "madera_clara", 1); Z.cama_hosp(M, 11.75, 12.4, 0, 90, "sabana_verde", False); F.archivador(M, *r.S(9.4, 0.62), n=2); F.botiquin(M, 6.085, 12.2, 1.3, 270)
    r = H["Quirófano"]; Z.quirofano(M, 17.0, -7.8, 0, 0, 150); Z.mesa(M, 14.2, -4.0, 0, 1.6, 0.6, 0.9, 90, "equipo_blanco"); M.botin("botiquin", 14.2, -4.0, 0.9, 270, (0.6, 0.3, 1.5), arriba=True); M.modelo("medical_box", 14.2, -4.4, 0.9, 80, solid=False); Z.mesa(M, 18.6, -12.45, 0, 2.4, 0.7, 0.9, 0, "equipo_blanco"); M.modelo("chemistry_set", 18.4, -12.45, 0.9, 0, solid=False); M.botin("botiquin", 18.6, -12.45, 0.9, 0, (2.2, 0.3, 0.6), arriba=True); Z.biombo(M, 19.4, -7.4, 0, 2.0, 90)
    r = H["Laboratorio"]; [Z.mesa(M, 25.4, z, 0, 3.6, 0.9, 0.9, 0, "equipo_blanco") for z in (-9.6, -5.6)]; M.modelo("industrial_microscope", 24.6, -9.6, 0.9, 0, solid=False); M.modelo("chemistry_set", 26.0, -9.6, 0.9, 0, solid=False); M.modelo("industrial_microscope", 26.4, -5.6, 0.9, 180, solid=False); M.modelo("classic_laptop", 24.8, -5.6, 0.9, 180, solid=False); M.botin("electronica", 25.4, -9.6, 0.9, 0, (3.4, 0.4, 0.9), arriba=True); F.heladera(M, *r.N(22.0, 0.7), m="equipo_blanco"); F.estanteria(M, *r.E(-11.0, 0.5), w=2.6, tipo="botiquin", cosas="comida", m="chapa_blanca"); F.caja_fuerte(M, *r.N(28.0, 0.68), w=0.7, h=0.9)
    r = H["Internación"]
    for k, z in enumerate((4.6, 8.0)): Z.cama_hosp(M, *r.O(z, 2.1)[:2], 0, 270, "sabana_verde" if k else "tela_azul", False); 
    for k, x in enumerate((16.4, 19.6)): Z.cama_hosp(M, x, 11.75, 0, 180, "sabana_verde", False)
    Z.biombo(M, 18.0, 11.8, 0, 2.0, 90); F.comoda(M, *r.E(4.4, 0.5), w=1.2, m="madera_blanca"); F.ropero(M, *r.E(7.2, 0.62), w=1.8, m="madera_blanca"); F.mesita(M, 13.4, 6.3, 0, 270, "madera_blanca", False)
    r = H["Terapia"]; Z.cama_hosp(M, *r.E(4.8, 2.1)[:2], 0, 90, "tela_azul", False); Z.cama_hosp(M, *r.E(9.0, 2.1)[:2], 0, 90, "sabana_verde", False); F.pantalla_pared(M, *r.pE(6.6, 1.3), 0.7, 0.45, "pantalla_verde", 6); F.lavatorio(M, *r.S(26.0, 0.48), w=1.0, m="madera_blanca"); F.botiquin(M, *r.pS(28.4, 1.3)[:3], 180)
    [M.tubo_luz(9.4, z, 2.94, 1.5, "x", 44, NEU) for z in (-5, 0, 5.6)]; M.tubo_luz(9.4, -10.4, 2.94, 1.5, "x", 40, NEU); M.tubo_luz(9.4, 10.4, 2.94, 1.5, "x", 34, NEU); [M.tubo_luz(x, 0, 2.94, 1.5, "x", 34 if x != 23.5 else 0, NEU, on=x != 23.5) for x in (16.5, 23.5, 28)]; M.tubo_luz(14.8, -10.4, 2.94, 1.5, "z", 26, FRI); [M.tubo_luz(25.4, z, 2.94, 1.8, "x", 40, FRI) for z in (-11.4, -7.6, -3.4)]; [M.tubo_luz(18.4, z, 2.94, 1.5, "x", 22, FRI) for z in (4.6, 9)]; M.tubo_luz(26.4, 6.8, 2.94, 1.5, "z", 26, FRI)
    M.rep("Sala de espera", 1, 2); M.rep("Farmacia"); M.rep("Consultorio"); M.rep("Pasillo clínico"); M.rep("Quirófano"); M.rep("Laboratorio"); M.rep("Internación", 1, 1); M.rep("Terapia")
    M.foto("espera", [12.4, 1.7, -7.2], [8, 0.9, 5], 18); M.foto("quirofano", [20.3, 1.7, -2.4], [16, 0.9, -10], 18); M.cerrar()
