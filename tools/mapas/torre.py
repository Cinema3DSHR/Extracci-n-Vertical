"""TORRE NIGHTFALL: todos los módulos del edificio (docs/NIGHTFALL.md). Uso: python3 torre.py [módulo ...]   (sin nombre: todos)
  BASE (planta 0): estacionamiento con cuatro ingresos y el búnker · NÚCLEOS (a mármol, b oficina, c hormigón): dos escaleras, dos ascensores y hall
  ALAS (torre_alas.py): diez temas de 24 × 26 m · AZOTEA: helipuerto. Cada uno es assets/mapas/nf_<id>/ y se valida y hornea solo."""
import json, math, os, sys
from torre_kit import *
from kit import _r, RAIZ
import torre_alas as A

def nucleo_comun(M, est_hall, est_esc, piso_hall, piso_esc, base=False, azotea=False):
    """Habitaciones y huecos que comparten TODOS los pisos (las escaleras tienen que apilar al milímetro)."""
    return [("Hall", -6, -10, 6, -2, piso_hall, est_hall), ("Hall sur", -6, 2, 6, 10, piso_hall, est_hall), ("Lateral oeste", -6, -2, -1.5, 2, piso_hall, est_hall), ("Lateral este", 1.5, -2, 6, 2, piso_hall, est_hall),
            ("Ascensor A", -1.5, -2, 1.5, 0, "vinilico_gris", "asc"), ("Ascensor B", -1.5, 0, 1.5, 2, "vinilico_gris", "asc"),
            ("Escalera A", -3.5, -13, 3, -10, piso_esc, est_esc), ("Escalera B", -3, 10, 3.5, 13, piso_esc, est_esc)]
def puertas_nucleo(M, esc="metal"):
    P = M.P_
    for a, b in (("Hall", "Lateral oeste"), ("Hall", "Lateral este"), ("Hall sur", "Lateral oeste"), ("Hall sur", "Lateral este")): P.abierto(a, b)
    M.pv(-2.5, -10, 1.3, esc); M.pv(2.5, 10, 1.3, esc, abre=-1)
    P.puerta(0, -2, 1.3, "puerta", 2.2); P.puerta(0, 2, 1.3, "puerta", 2.2)
def escaleras(M, sube=True, m="peldano_hormigon", estr="hormigon_claro", pared="pared_gris", luz=NEU, e=26, cuales="AB", palier=()):
    """Dos escaleras en U, giradas 180° una de la otra. Descanso del piso: x −3,42…−1,55 (A). Tramo 1 al fondo, tramo 2 contra el hall."""
    for s, n in ((1, "A"), (-1, "B")):                          # palier: escaleras cuyo descanso de abajo sigue en la habitación de al lado
        if n not in cuales: continue
        q = lambda x0, z0, x1, z1: (min(x0 * s, x1 * s), min(z0 * s, z1 * s), max(x0 * s, x1 * s), max(z0 * s, z1 * s)); D = lambda l: l if s > 0 else {"e": "o", "o": "e", "n": "s", "s": "n"}[l]
        M.piso(*q(-2.0 if n in palier else -3.42, -12.9, -1.55, -10.0), 0, "hormigon_piso", "Descanso " + n, 0.2, "hormigon_claro")
        if sube:
            M.piso(*q(1.55, -12.9, 2.92, -10.08), PISO / 2, "hormigon_piso", "Entrepiso " + n, 0.2, "hormigon_claro")
            M.escalera(*q(-1.55, -12.88, 1.55, -11.58), 0, PISO / 2, D("e"), "hormigon", m, estr, "der", n="Escalera %s 1" % n, abajo=False); M.escalera(*q(-1.55, -11.38, 1.55, -10.10), PISO / 2, PISO, D("o"), "hormigon", m, estr, "der", n="Escalera %s 2" % n, abajo=False)
            M.piso(*q(-3.42, -12.9, -1.55, -10.0), PISO, "hormigon_piso", "Descanso alto " + n, 0.2, visible=False)
            M.enganches.append({"rect": [_r(v) for v in q(-3.5, -13, -1.4, -10)], "y": PISO})
            # paredes de la caja entre el cielorraso y el piso de arriba
            x0, z0, x1, z1 = q(-2.0 if n in palier else -3.5, -13, 3, -10); M.pared("h", z0, x0 - 0.08, x1 + 0.08, ALTO, PISO - ALTO, pared, 0.16); M.pared("h", z1, x0 - 0.08, x1 + 0.08, ALTO, PISO - ALTO, pared, 0.16); M.pared("v", x0, z0, z1, ALTO, PISO - ALTO, pared, 0.16); M.pared("v", x1, z0, z1, ALTO, PISO - ALTO, pared, 0.16)
            M.caja(2.86 * s, -11.48 * s, 2.0 + 1.8, 0.08, 0.22, 1.2, "metal_pintado", False, 0, "luminaria"); M.caja(2.81 * s, -11.48 * s, 2.03 + 1.8, 0.03, 0.16, 1.1, "panel_luz", False, 0, "luminaria"); M.luz("foco", 2.5 * s, -11.48 * s, 3.2, e, list(luz), 7)
        # el hueco: baranda del lado del descanso donde empieza el tramo que baja (el de arriba ya no sigue)
        M.caja(-3.36 * s, -11.5 * s, 2.5, 0.06, 0.2, 0.9, "panel_luz", False, 0, "luminaria"); M.luz("foco", -3.1 * s, -11.5 * s, 2.4, e * 0.7, list(luz), 6)
def bajo_escalera(M, cuales="AB"):
    """Planta 0: no hay escalera que baje, así que el hueco lleva piso y queda un escondite bajo el segundo tramo (el primero, cerrado con una pared en diagonal)."""
    for s in (1, -1):
        if "AB"[s < 0] not in cuales: continue
        q = lambda x0, z0, x1, z1: (min(x0 * s, x1 * s), min(z0 * s, z1 * s), max(x0 * s, x1 * s), max(z0 * s, z1 * s))
        M.piso(*q(-1.55, -12.9, 2.92, -10.08), 0, "hormigon_piso", "Bajo escalera", 0.2, "hormigon_claro")
        per = [(-1.10, 0.0), (2.92, 0.0), (2.92, 1.62), (1.55, 1.60)]; n = len(per)
        M.malla([[x * s, y, -11.58 * s] for x, y in per] + [[x * s, y, -11.50 * s] for x, y in per], [list(range(n)), list(range(n, 2 * n))[::-1]] + [[(k + 1) % n, k, k + n, (k + 1) % n + n] for k in range(n)], "pared_gris", "pared")
        for x0, x1, h in ((-0.6, 0.0, 0.33), (0.0, 0.6, 0.68), (0.6, 1.55, 1.03), (1.55, 2.92, 1.6)): M.bloque((x0 + x1) / 2 * s, -11.54 * s, 0, x1 - x0, h, 0.08)
        M.caja(1.04 * s, -10.79 * s, 0, 0.08, 1.88, 1.42, "pared_gris", True, 0, "pared"); F.cajas(M, 0.62 * s, -10.5 * s, 0, 0 if s > 0 else 180, 1)
def cabinas(M):
    """Interior de los dos ascensores, idéntico en todos los pisos: el viaje se hace con las puertas cerradas."""
    for s in (-1, 1):
        for x in (-1.36, 1.36): M.caja(x, s * 1.0, 0, 0.06, 2.6, 1.72, "acero_cepillado", False, 0, "cabina"); M.caja(x * 0.975, s * 1.0, 0.95, 0.03, 0.07, 1.6, "acero_brillo", False, 0, "cabina"); M.bloque(x, s * 1.0, 0, 0.08, 2.6, 1.7, tag="pared")
        M.caja(0, s * 0.13, 0, 2.7, 2.6, 0.06, "acero_cepillado", False, 0, "cabina"); M.caja(0, s * 0.17, 1.0, 2.3, 1.2, 0.02, "espejo", False, 0, "cabina"); M.caja(0, s * 1.0, 2.6, 2.8, 0.06, 1.8, "equipo_blanco", False, 0, "cabina"); M.caja(0, s * 1.0, 2.575, 1.6, 0.03, 0.9, "panel_luz", False, 0, "cabina"); M.luz("foco", 0, s * 1.0, 2.35, 11, list(NEU), 4)
        M.caja(1.31, s * 1.55, 0.95, 0.03, 0.75, 0.22, "acero_brillo", False, 0, "cabina"); [M.caja(1.29, s * (1.5 + 0.1 * (k % 2)), 1.02 + 0.12 * (k // 2), 0.012, 0.05, 0.05, "led_ambar" if k == 3 else "equipo_blanco", False, 0, "cabina") for k in range(10)]
        M.caja(1.05, s * 2.095, 1.05, 0.14, 0.28, 0.02, "acero_brillo", False, 0, "botonera"); M.caja(1.05, s * 2.108, 1.2, 0.05, 0.05, 0.012, "led_azul", False, 0, "botonera"); M.caja(1.05, s * 2.108, 1.11, 0.05, 0.05, 0.012, "led_azul", False, 0, "botonera")
        M.caja(0, s * 2.1, 2.32, 0.8, 0.24, 0.03, "metal_negro", False, 0, "indicador")
def nucleo(id, nombre, semilla, hall, piso, tema, deco):
    M = Modulo("nucleo_" + id, nombre, [-7, -14, 14, 28], "nucleo", semilla, tema)
    est = {"h": hall, "e": "pared_gris", "asc": "metal_pintado", "c": "pared_gris", "b": ("azulejo", 2.0, "pared_lab")}
    P = M.planta_(nucleo_comun(M, "h", "e", piso, "hormigon_piso") + [("Baño", 3, -13, 6, -10, "baldosa_clara", "b"), ("Tablero", -6, 10, -3, 13, "vinilico_gris", "c"), ("Limpieza", -6, -13, -3.5, -10, "vinilico_gris", "c"), ("Depósito chico", 3.5, 10, 6, 13, "vinilico_gris", "c")], est)
    puertas_nucleo(M); M.pv(4.6, -10, 1.1); M.pv(-4.6, 10, 1.1, "metal"); M.pv(-4.7, -10, 1.0, "metal"); M.pv(4.7, 10, 1.0, "metal")
    for s in (-1, 1): [(P.puerta(6 * s, z, 1.68, "paso", 2.52), M.piso(min(6 * s, 6.12 * s), z - 0.8, max(6 * s, 6.12 * s), z + 0.8, 0, piso, "Umbral", 0.1, visible=False)) for z in (-PA, PA)]
    P.armar(sin_piso=["Escalera A", "Escalera B"], sin_techo=["Escalera A", "Escalera B", "Ascensor A", "Ascensor B"]); escaleras(M); cabinas(M); H = M.H
    r = H["Baño"]; F.inodoro(M, *r.N(5.4, 0.68)); F.lavatorio(M, *r.O(-12.0, 0.48), w=0.9); F.botiquin(M, 5.895, -11.0, 1.3, 90)
    r = H["Tablero"]; Z.tableros(M, *r.S(-4.6, 0.6)[:3], 3, 180, 0.8)
    r = H["Limpieza"]; F.estanteria(M, *r.N(-4.75, 0.5), w=1.8, d=0.42, cosas="comida")
    r = H["Depósito chico"]; F.cajas(M, 4.75, 12.55, 0, 0, 3)
    deco(M, H); M.cartel("ESCALERA A", -2.5, -9.89, 2.42, 0, 1.0, 0.24, "cartel_verde"); M.cartel("ESCALERA B", 2.5, 9.89, 2.42, 180, 1.0, 0.24, "cartel_verde"); [M.luz("foco", -2.5 * s, -9.4 * s, 2.5, 5, [0.3, 1.0, 0.5], 4) for s in (-1, 1)]
    F.panel_techo(M, 4.6, -11.4, ALTO, 22, NEU, w=0.6); F.panel_techo(M, -4.6, 11.4, ALTO, 20, FRI, w=0.6); F.panel_techo(M, -4.75, -11.4, ALTO, 18, NEU, w=0.6); F.panel_techo(M, 4.75, 11.4, ALTO, 18, NEU, w=0.6)
    M.zona_("Hall norte", -6, -10, 6, 0); M.zona_("Hall sur", -6, 0, 6, 10); M.zona_("Escalera A", -3.5, -13, 3, -10, -0.4, 3.75); M.zona_("Escalera B", -3, 10, 3.5, 13, -0.4, 3.75); M.zona_("Baño", 3, -13, 6, -10); M.zona_("Tablero", -6, 10, -3, 13); M.zona_("Limpieza", -6, -13, -3.5, -10); M.zona_("Depósito chico", 3.5, 10, 6, 13)
    M.portales = [(-6.0, 0, -PA), (-6.0, 0, PA), (6.0, 0, -PA), (6.0, 0, PA), (-2.4, 0, -11.0), (2.4, 0, 11.0), (-2.4, PISO, -11.0), (2.4, PISO, 11.0), (0, 0, -2.9), (0, 0, 2.9), (0, 0, -1.2), (0, 0, 1.2)]
    M.equipo("A", 0, 0, [(-5.0, -PA)]); M.equipo("B", 180, 0, [(5.0, PA)])
    M.foto("hall", [5.4, 1.7, -9.4], [-3, 1.0, -2.5], 18); M.foto("escalera", [-3.1, 1.65, -10.6], [2.5, 1.6, -12.4], 16); M.cerrar()

def deco_a(M, H):
    r = H["Hall"]
    F.sofa(M, *H["Lateral oeste"].O(0, 0.92), w=2.4, m="cuero"); F.sofa(M, *H["Lateral este"].E(0, 0.92), w=2.4, m="cuero"); F.planta(M, -5.5, -1.75, 0, 1.8, "ficus", "maceta_blanca"); F.planta(M, 5.5, 1.75, 0, 1.8, "ficus", "maceta_blanca"); F.comoda(M, *r.N(0.9, 0.5), w=1.4, m="madera_oscura"); F.comoda(M, *H["Hall sur"].S(-0.9, 0.5), w=1.4, m="madera_oscura")
    F.cuadro(M, *r.pN(0.9, 1.3), 1.4, 1.0, "cuadro_c"); F.cuadro(M, *H["Hall sur"].pS(-0.9, 1.3), 1.4, 1.0, "cuadro_a")
    for s in (-1, 1): F.colgante(M, 0, 5.8 * s, ALTO, 60, CAL, 1.0, 0.7); [F.foco_techo(M, x, 5.8 * s, ALTO, 24, CAL) for x in (-4, 4)]; F.foco_techo(M, 3.9 * s, 0, ALTO, 26, CAL); M.columna(-3.2 * s, -6.0 * s, 0, ALTO, 0.5, "marmol")
def deco_b(M, H):
    F.expendedora(M, *H["Lateral oeste"].O(-0.6, 0.82), m="cont_rojo"); F.expendedora(M, *H["Lateral oeste"].O(0.6, 0.82), m="cont_azul"); F.sofa(M, *H["Lateral este"].E(0, 0.92), w=2.2, m="tela_azul"); F.planta(M, 5.5, -1.8, 0, 1.6, "monstera", "maceta_gris"); F.archivador(M, *H["Hall"].N(1.0, 0.62), n=3); F.tacho(M, -5.6, 1.7)
    F.pantalla_pared(M, *H["Hall sur"].pS(-0.8, 1.2), 1.7, 0.95, "pantalla_on", 14); F.comoda(M, *H["Hall sur"].S(-0.8, 0.5), w=1.6, m="madera_clara")
    for s in (-1, 1): [F.panel_techo(M, x, 5.8 * s, ALTO, 44, NEU) for x in (-3.4, 3.4)]; F.panel_techo(M, 3.9 * s, 0, ALTO, 30, NEU, w=0.6, d=1.2); M.columna(3.2 * s, -6.0 * s, 0, ALTO, 0.45, "pared_gris")
def deco_c(M, H):
    F.cajas(M, 1.4, -9.5, 0, 0, 4); M.cajon(-5.2, 0.4, 0, 1.1, 1.1, 1.0, 0); F.caja_militar(M, *H["Hall sur"].S(-1.2, 0.58)[:3], 180, 1.1, "cont_naranja", "herramientas"); F.pila_placas(M, 4.6, 0, 0, 90, 8); F.tacho(M, 5.5, -8.6)
    for s in (-1, 1): M.tubo_luz(-3.0 * s, 5.8 * s, 2.94, 1.6, "x", 40, NEU); M.tubo_luz(3.0 * s, 5.8 * s, 2.94, 1.6, "x", 0, NEU, on=False); M.columna(-3.2 * s, -6.0 * s, 0, ALTO, 0.55, "hormigon_claro"); M.aplique(-5.9 * s, 0, 2.2, 270 if s > 0 else 90, 14, ROJ, 6)
    M.cano([(-5.6, 2.75, -9.4), (-5.6, 2.75, 9.4)], 0.18, "caño_rojo"); M.cano([(5.6, 2.78, -9.4), (5.6, 2.78, 9.4)], 0.12, "caño_gris")

def base():
    """PLANTA 0: estacionamiento de 64 × 36 m alrededor del núcleo. Cuatro ingresos (uno por esquina) y el búnker al este, con tarjeta."""
    M = Modulo("base", "ESTACIONAMIENTO", [-33, -19, 66, 38], "base", 120, "estacionamiento")
    est = {"h": ("friso_azul", 1.1, "hormigon_claro"), "e": "pared_gris", "asc": "metal_pintado", "p": ("franja_piso", 0.9, "hormigon"), "c": "pared_gris", "b": "puerta_blindada", "m": "ladrillo", "g": ("friso_azul", 1.2, "pared_crema")}
    P = M.planta_(nucleo_comun(M, "h", "e", "piso_epoxi", "hormigon_piso") + [("Tablero general", 3, -13, 6, -10, "hormigon_pulido", "c"), ("Limpieza", -6, -13, -3.5, -10, "hormigon_pulido", "c"), ("Basura", -6, 10, -3, 13, "hormigon_pulido", "c"), ("Llaves", 3.5, 10, 6, 13, "hormigon_pulido", "c"),
        ("Cochera oeste", -28, -18, -6, 18, "hormigon_pulido", "p"), ("Paso norte", -6, -18, 6, -13, "hormigon_pulido", "p"), ("Paso sur", -6, 13, 6, 18, "hormigon_pulido", "p"), ("Cochera este", 6, -18, 19, 18, "hormigon_pulido", "p"),
        ("Rampa de ingreso", -32, -18, -28, -8, "asfalto", "p"), ("Túnel de servicio", -32, 8, -28, 18, "hormigon_piso", "m"), ("Puesto de guardia", -32, -4, -28, 4, "vinilico_gris", "g"),
        ("Sala de máquinas", 19, -18, 32, -8, "hormigon_pulido", "m"), ("Muelle de carga", 19, 8, 32, 18, "hormigon_piso", "m"), ("Antecámara", 19, -3, 22.5, 3, "chapa_piso", "b"), ("BÚNKER", 22.5, -8, 32, 8, "chapa_piso", "b"), ("Bombas de agua", 19, -8, 22.5, -3, "hormigon_pulido", "m"), ("Archivo muerto", 19, 3, 22.5, 8, "hormigon_pulido", "m")], est, ext="hormigon", cielo="hormigon", zocalo=None)
    puertas_nucleo(M); [M.pv(6 * s, z, 1.6, "metal", hojas=2) for s, z in ((-1, -PA), (1, PA))]; [M.paso(6 * s, z, 1.6) for s, z in ((-1, PA), (1, -PA))]
    for a in ("Cochera oeste", "Cochera este"): P.abierto(a, "Paso norte"); P.abierto(a, "Paso sur")
    M.pv(4.6, -10, 1.1, "metal"); M.pv(-4.7, -10, 1.0, "metal"); M.pv(-4.6, 10, 1.1, "metal"); M.pv(4.7, 10, 1.0, "metal")
    M.paso(-28, -13, 4.4, 2.75); M.paso(-28, 13, 2.6, 2.6); M.pv(-28, 2.2, 1.2, "metal"); P.ventana(-28, -1.0, 2.8, "ventana", 2.1, 1.05); M.paso(19, -13, 2.0, 2.5); M.paso(19, 13, 4.0, 2.75); M.paso(19, 0, 1.8, 2.5); M.pv(22.5, 0, 1.8, "blindada", alto=2.4, llave="tarjeta_bunker"); M.pv(19, -5.6, 1.2, "metal"); M.pv(19, 5.6, 1.2, "metal"); M.pv(20.8, -8, 1.2, "metal"); M.pv(20.8, 8, 1.2, "metal")
    P.armar(sin_piso=["Escalera A", "Escalera B"], sin_techo=["Escalera A", "Escalera B", "Ascensor A", "Ascensor B"]); escaleras(M); bajo_escalera(M); cabinas(M); H = M.H
    # columnas, autos y pintura
    for x in (-22.5, -15.0): [M.columna(x, z, 0, ALTO, 0.6, "hormigon_claro") for z in (-12, -4, 4, 12)]; [M.caja(x, z, 0.0, 0.64, 1.0, 0.64, "franja_peligro", False, 0, "columna") for z in (-12, -4, 4, 12)]
    [(M.columna(12.6, z, 0, ALTO, 0.6, "hormigon_claro"), M.caja(12.6, z, 0.0, 0.64, 1.0, 0.64, "franja_peligro", False, 0, "columna")) for z in (-12, -4, 4, 12)]
    COL = ["auto_gris", "auto_negro", "auto_blanco", "auto_rojo", "auto_azul", "auto_verde"]; k = 0
    for (x, z, r, t) in ((-25.0, -15.4, 90, "sedan"), (-19.0, -15.4, 270, "suv"), (-12.4, -15.4, 90, "sedan"), (-25.0, 15.4, 90, "suv"), (-18.6, 15.4, 270, "sedan"), (-9.6, 15.4, 90, "suv"), (-18.8, -1.4, 0, "sedan"), (-18.8, 1.6, 180, "suv"), (-25.4, 7.4, 0, "sedan"), (-18.8, 8.0, 0, "sedan"), (-18.8, -7.8, 180, "sedan"), (10.0, 15.4, 90, "sedan"), (15.6, 15.4, 270, "suv"), (9.6, -15.4, 90, "suv"), (15.4, -15.4, 270, "sedan"), (15.9, -9.0, 0, "sedan"), (15.9, 8.6, 180, "sedan")):
        F.auto(M, x, z, 0, r, COL[k % 6], t, luces=k == 7); k += 1
    for z in (-3.0, 0.1, 3.2, 6.4, 9.6, -6.2, -9.4): M.caja(-18.8, z, 0.004, 5.0, 0.004, 0.1, "pintura_blanca", False, 0, "piso_pintado")
    for (x0, x1, z) in ((-27, -7, -15.4), (-27, -7, 15.4), (7, 18, -15.4), (7, 18, 15.4)): [M.caja(x0 + q * 3.1, z, 0.004, 0.1, 0.004, 4.8, "pintura_blanca", False, 0, "piso_pintado") for q in range(int((x1 - x0) / 3.1) + 1)]
    [M.pintado(t, x, z, 0, w, h, r) for (t, x, z, w, h, r) in (("SALIDA", -10.6, -9.6, 2.6, 0.8, 0), ("LENTO", -11.0, 6.0, 2.4, 0.8, 0), ("P0", 9.6, 1.6, 1.8, 1.4, 90))]
    r = H["Cochera oeste"]; M.cartel("NIGHTFALL TOWER", *H["Cochera oeste"].pE(0, 1.9), 4.2, 0.6, "cartel_negro", "ASCENSORES · ESCALERAS A Y B"); [M.modelo("korean_fire_extinguisher_01", -6.3, z, 0, 90, solid=False) for z in (-9.0, 9.0)]
    M.cajon(-10.8, 0.4, 0, 1.2, 1.1, 1.0, 12); M.barrera(-11.4, -9.8 + 8.0 - 3.4, 0, 0, 2.0, "hormigon_claro"); M.barrera(-10.6, 9.0, 0, 90, 2.0, "hormigon_claro")
    r = H["Cochera este"]; F.expendedora(M, *r.O(-1.4, 0.82), m="cont_rojo"); F.cajas(M, 7.0, 1.8, 0, 90, 3); M.barrera(10.0, -5.0, 0, 90, 2.0); M.barrera(9.8, 7.4, 0, 0, 2.0); M.cartel("BÚNKER · SÓLO PERSONAL AUTORIZADO", *r.pE(0, 2.62), 3.0, 0.3, "cartel_rojo")
    r = H["Rampa de ingreso"]; M.caja(-31.86, -13, 0, 0.06, 2.7, 4.6, "chapa_corrugada", False, 0, "porton"); M.cartel("INGRESO", *r.pO(-9.4, 1.8), 1.4, 0.4, "cartel_verde")
    r = H["Túnel de servicio"]; M.cano([(-31.4, 2.6, 8.4), (-31.4, 2.6, 17.6)], 0.3, "caño_gris"); M.cano([(-31.0, 2.75, 8.4), (-31.0, 2.75, 17.6)], 0.14, "caño_rojo"); M.caja(-31.86, 13, 0, 0.06, 2.3, 1.6, "puerta_blindada", False, 0, "porton")
    r = H["Puesto de guardia"]; F.escritorio(M, -29.2, -1.0, 0, 270, 2.0, 0.8, "gris_oscuro", 2); F.casilleros(M, *r.O(2.2, 0.5), n=3, m="chapa_verde"); F.pantalla_pared(M, *r.pN(-30.4, 1.2), 1.4, 0.8, "pantalla_verde", 12); F.sofa(M, *r.S(-30.0, 0.92), w=1.8, m="cuero"); F.botiquin(M, *r.pO(0.6, 1.3)[:3], 270)
    r = H["Sala de máquinas"]; Z.tableros(M, *r.N(23.0, 0.6)[:3], 7, 0, 0.8)
    [M.mueble([Z.T_(0, 0, 0, [[0.62, 0], [0.62, 1.9], [0.45, 2.15], [0, 2.2]], "caño_blanco", lados=24), Z.INV(0, 0, 0, 1.2, 2.2, 1.2)], x, -16.4, 0, 0, True, "tanque") for x in (28.0, 30.2)]; M.mueble([Z.B(0, 0, 0, 2.6, 0.2, 1.2, "acero_estructura"), Z.B(-0.4, 0, 0.2, 1.6, 1.1, 1.0, "maquina_verde"), Z.B(0.85, 0, 0.2, 0.7, 0.9, 0.8, "gris_electrico"), Z.B(0.85, 0.41, 0.6, 0.4, 0.25, 0.01, "pantalla_ambar"), Z.INV(0, 0, 0, 2.6, 1.3, 1.2)], 25.6, -11.6, 0, 0, True, "maquina"); M.botin("herramientas", 25.6, -11.6, 0, 0, (2.6, 1.3, 1.2)); F.caja_militar(M, *r.E(-10.2, 0.58)[:3], 90, tipo="herramientas", m="cont_naranja")
    M.caja(31.86, -14.6, 0, 0.06, 2.3, 1.6, "puerta_blindada", False, 0, "porton"); M.cano([(19.4, 2.7, -9.0), (31.6, 2.7, -9.0)], 0.26, "caño_rojo"); M.cano([(19.4, 2.65, -13.4 + 4.0), (31.6, 2.65, -9.4)], 0.16, "caño_azul")
    r = H["Muelle de carga"]; M.caja(31.86, 13, 0, 0.06, 2.75, 4.4, "chapa_corrugada", False, 0, "porton"); M.palet(24.4, 16.6, 0, 1.1, 0); M.palet(26.6, 16.6, 0, 0.9, 0, "arpillera"); M.cajon(29.0, 16.7, 0, 1.2, 1.1, 1.0, 0); F.cajas(M, 26.0, 8.75, 0, 0, 5); F.caja_militar(M, *r.N(29.6, 0.58)[:3], 0)
    r = H["Bombas de agua"]; M.mueble([Z.B(0, 0, 0, 1.6, 0.16, 0.8, "hormigon_claro"), Z.T_(-0.6, 0, 0.55, [[0, 0], [0.22, 0], [0.24, 0.05], [0.24, 0.7], [0, 0.74]], "maquina_azul", "x", 18), Z.C(0.45, 0, 0.16, 0.46, 0.6, "caño_azul"), Z.SG([0.45, 0.7, 0], [0.45, 2.4, 0], 0.12, "caño_azul"), Z.INV(0, 0, 0, 1.6, 0.9, 0.8)], 21.4, -4.4, 0, 90, True, "maquina"); M.botin("herramientas", 21.4, -4.4, 0, 90, (1.6, 0.9, 0.8))
    r = H["Archivo muerto"]; F.estanteria(M, *r.E(5.2, 0.5), w=2.8, tipo="archivador", cosas="archivo")
    r = H["Llaves"]; F.casilleros(M, *r.S(4.75, 0.5), n=4, m="gris_oscuro"); r = H["Tablero general"]; Z.tableros(M, *r.N(4.5, 0.6)[:3], 3, 0, 0.8); r = H["Limpieza"]; F.estanteria(M, *r.N(-4.75, 0.5), w=1.8, d=0.42, cosas="comida"); r = H["Basura"]; F.tacho(M, -5.5, 12.4); F.tacho(M, -4.9, 12.5); F.cajas(M, -3.9, 12.5, 0, 0, 1)
    # BÚNKER: el premio grande. Oro, dinero, armas y una caja fuerte de dos hojas
    r = H["BÚNKER"]; lin = lambda x, z, n, rr=0: (M.mueble([Z.B(0, 0, 0, 1.2, 0.14, 0.9, "madera_palet"), Z.INV(0, 0, 0, 1.2, 0.85, 0.9)] + [Z.B(-0.42 + a * 0.28, -0.22 + b * 0.44, 0.15 + f * 0.1, 0.25, 0.09, 0.4, "oro") for f in range(n) for a in range(4) for b in range(2) if f < 4 or a in (1, 2)], x, z, 0, rr, True, "palet"), M.botin("oro", x, z, 0, rr, (1.2, 0.85, 0.9)))
    lin(27.4, -1.6, 7); lin(29.4, -1.6, 6); lin(28.4, 1.6, 7); F.caja_fuerte(M, *r.E(-4.4, 0.68), w=1.6, h=1.9); F.caja_fuerte(M, *r.E(4.4, 0.68), w=1.6, h=1.9)
    F.estanteria(M, *r.N(27.4, 0.5), w=5.0, tipo="caja_armas", m="verde_militar"); [F.caja_militar(M, x, 7.45, 0, 180, tipo=t) for x, t in ((25.0, "caja_armas"), (26.6, "caja_municion"), (28.2, "caja_armas"), (29.8, "caja_municion"))]
    M.mueble([Z.B(0, 0, 0, 1.2, 0.14, 1.0, "acero_cepillado"), Z.INV(0, 0, 0, 1.2, 0.95, 1.0)] + [Z.B(-0.36 + a * 0.36, -0.3 + b * 0.3, 0.15 + f * 0.13, 0.32, 0.12, 0.27, "billete") for f in range(6) for a in range(3) for b in range(3)], 25.0, 3.6, 0, 0, True, "palet"); M.botin("dinero", 25.0, 3.6, 0, 180, (1.2, 0.95, 1.0)); Z.consola(M, 24.9, -5.2, 0, 2.2, 0, 3, "metal_negro"); M.botin("electronica", 24.9, -5.2, 0.9, 0, (2.2, 0.5, 0.5), arriba=True)
    r = H["Antecámara"]; M.mueble([Z.B(0, 0, 0, 0.3, 1.25, 0.24, "metal_negro"), Z.B(0, 0.13, 1.0, 0.24, 0.2, 0.02, "pantalla_ambar"), Z.INV(0, 0, 0, 0.3, 1.25, 0.24)], 21.9, 1.6, 0, 90, False, "lector")
    # caños, bandejas y luz: carriles claros y rincones en penumbra
    for z in (-10.0, 10.0): M.cano([(-27.6, 2.78, z), (-6.4, 2.78, z)], 0.2, "caño_rojo"); M.caja(-17, z + 0.5, 2.72, 21, 0.08, 0.35, "rejilla_piso", False, 0, "cano")
    M.cano([(16.8, 2.78, -17.6), (16.8, 2.78, 17.6)], 0.2, "caño_rojo"); M.cano([(17.3, 2.74, -17.6), (17.3, 2.74, 17.6)], 0.14, "caño_azul")
    for (x, z, on) in ((-25, -11, 1), (-18.7, -11, 0), (-11, -11.5, 1), (-25, 0, 1), (-11, 0, 1), (-18.7, 5.0, 0), (-25, 11, 0), (-11, 11.5, 1), (-18.7, 11, 1), (-18.7, -4.6, 1), (0, -15.6, 1), (0, 15.6, 0), (9.6, -10, 1), (9.6, 0, 1), (9.6, 10.6, 0), (15.6, -4.0, 0), (15.6, 4.2, 1), (15.6, 12, 1)): M.tubo_luz(x, z, 2.94, 1.7, "x", 48 if on else 0, NEU, on=bool(on))
    for s in (-1, 1): [M.tubo_luz(x, 5.8 * s, 2.94, 1.6, "x", 40, NEU) for x in (-3.2, 3.2)]; M.tubo_luz(3.9 * s, 0, 2.94, 1.4, "z", 28, NEU)
    M.tubo_luz(-30, -13, 2.94, 1.6, "z", 44, CAL); M.aplique(-31.9, 9.4, 2.2, 270, 16, CAL, 7); M.aplique(-31.9, 16.6, 2.2, 270, 14, CAL, 7); F.panel_techo(M, -30, 0, ALTO, 34, NEU); [M.tubo_luz(x, -13.4, 2.94, 1.6, "x", 34, CAL) for x in (23, 28.6)]; [M.tubo_luz(x, 13, 2.94, 1.6, "x", 36, NEU) for x in (23, 28.6)]; M.aplique(20.8, -2.9, 2.2, 0, 14, ROJ, 6); M.aplique(20.8, 2.9, 2.2, 180, 14, ROJ, 6); [M.tubo_luz(x, z, 2.94, 1.8, "x", 40, FRI) for x in (25.4, 29.2) for z in (-3.4, 3.4)]; M.tubo_luz(20.8, -6.6, 2.94, 1.2, "x", 16, CAL); M.tubo_luz(20.8, 6.6, 2.94, 1.2, "x", 20, NEU)
    [F.panel_techo(M, x, z, ALTO, 18, NEU, w=0.6) for (x, z) in ((4.5, -11.4), (-4.75, -11.4), (-4.6, 11.4), (4.75, 11.4))]; [M.luz("foco", -2.5 * s, -9.4 * s, 2.5, 5, [0.3, 1.0, 0.5], 4) for s in (-1, 1)]; M.cartel("ESCALERA A", -2.5, -9.89, 2.42, 0, 1.0, 0.24, "cartel_verde"); M.cartel("ESCALERA B", 2.5, 9.89, 2.42, 180, 1.0, 0.24, "cartel_verde")
    M.zona_("Hall norte", -6, -10, 6, 0); M.zona_("Hall sur", -6, 0, 6, 10); M.zona_("Escalera A", -3.5, -13, 3, -10, -0.4, 3.75); M.zona_("Escalera B", -3, 10, 3.5, 13, -0.4, 3.75); M.zona_("Tablero general", 3, -13, 6, -10); M.zona_("Limpieza", -6, -13, -3.5, -10); M.zona_("Basura", -6, 10, -3, 13); M.zona_("Llaves", 3.5, 10, 6, 13)
    M.tubo_luz(0, 15.6, 2.94, 1.5, "x", 34, NEU)
    M.rep("Cochera oeste", 2, 4); M.rep("Paso norte"); M.rep("Paso sur"); M.rep("Cochera este", 1, 4); [M.rep(n) for n in ("Rampa de ingreso", "Túnel de servicio", "Puesto de guardia", "Sala de máquinas", "Muelle de carga", "Antecámara")]; M.rep("BÚNKER", 1, 2); M.rep("Bombas de agua"); M.rep("Archivo muerto")
    M.portales = [(-2.4, 0, -11.0), (2.4, 0, 11.0), (-2.4, PISO, -11.0), (2.4, PISO, 11.0), (0, 0, -2.9), (0, 0, 2.9), (0, 0, -1.2), (0, 0, 1.2), (-30.5, 0, -13), (-30.5, 0, 13), (30.0, 0, -13.0), (30.0, 0, 12.0)]
    M.equipo("A", 0, 0, [(-30.5, -13), (-30.5, -11.5)]); M.equipo("B", 180, 0, [(30.0, 12.0), (30.0, 13.4)])
    M.foto("cochera", [-26.5, 1.75, -9.0], [-12, 1.0, 4], 18); M.foto("bunker", [23.2, 1.75, 6.6], [30, 0.8, -4], 17); M.foto("este", [18.2, 1.7, -7.0], [9, 1.0, 8], 18); M.cerrar(radio_base=9.0)

def azotea():
    """AZOTEA: helipuerto al este, máquinas de aire y tanques al oeste, casillas de escalera y ascensor en el núcleo. Cielo abierto, sin fachada."""
    M = Modulo("azotea", "AZOTEA", [-31, -14, 62, 28], "azotea", 130, "azotea")
    est = {"e": "pared_gris", "asc": "metal_pintado", "x": "hormigon_paneles"}
    P = M.planta_([("Ascensor A", -1.5, -2, 1.5, 0, "vinilico_gris", "asc"), ("Ascensor B", -1.5, 0, 1.5, 2, "vinilico_gris", "asc"), ("Escalera A", -3.5, -13, 3, -10, "hormigon_piso", "e"), ("Escalera B", -3, 10, 3.5, 13, "hormigon_piso", "e")], est, ext="hormigon_paneles", zocalo=None)
    M.pv(-2.5, -10, 1.3, "metal"); M.pv(2.5, 10, 1.3, "metal", abre=-1); P.puerta(0, -2, 1.3, "puerta", 2.2); P.puerta(0, 2, 1.3, "puerta", 2.2)
    P.armar(sin_piso=["Escalera A", "Escalera B"], sin_techo=[]); escaleras(M, sube=False); cabinas(M)
    for s in (1, -1): M.baranda(-1.5 * s, -12.88 * s, -1.5 * s, -11.5 * s, 0)
    # pisos de la terraza (alrededor de las casillas)
    for (n, a, b, c, d, amb) in (("Azotea oeste", -30, -13, -6, 13, 1), ("Helipuerto", 6, -13, 30, 13, 1), ("Terraza norte", -6, -10, 6, -2, 1), ("Terraza sur", -6, 2, 6, 10, 1), ("Terraza lateral o", -6, -2, -1.5, 2, 0), ("Terraza lateral e", 1.5, -2, 6, 2, 0), ("Rincón no", -6, -13, -3.5, -10, 0), ("Rincón ne", 3, -13, 6, -10, 0), ("Rincón so", -6, 10, -3, 13, 0), ("Rincón se", 3.5, 10, 6, 13, 0)):
        M.piso(a, b, c, d, 0, "membrana" if a < 0 or c <= 6 else "hormigon_oscuro", n, 0.3)
        if amb: M.ambiente(n, a, b, c, d, 0, ext=True, alto=6)
    M.recinto(-30, -13, 30, 13, 0, 1.12, "hormigon_claro", esp=0.24); [M.caja(x, z, 1.12, w, 0.06, d, "chapa_gris", False, 0, "pared") for (x, z, w, d) in ((0, -13, 60.4, 0.34), (0, 13, 60.4, 0.34), (-30, 0, 0.34, 26), (30, 0, 0.34, 26))]
    # helipuerto: H, círculo y balizas
    for k in range(48):
        a = k * math.pi / 24; M.caja(18.5 + math.cos(a) * 7.2, math.sin(a) * 7.2, 0.004, 0.42, 0.006, 0.62 if k % 2 else 0.96, "pintura_blanca" if k % 2 else "pintura_amarilla", False, math.degrees(a), "piso_pintado")
    [M.caja(18.5 + q * 1.5, 0, 0.005, 0.7, 0.006, 5.4, "pintura_blanca", False, 0, "piso_pintado") for q in (-1, 1)]; M.caja(18.5, 0, 0.005, 2.4, 0.006, 0.7, "pintura_blanca", False, 0, "piso_pintado")
    for k in range(12): a = k * math.pi / 6; x, z = 18.5 + math.cos(a) * 9.2, math.sin(a) * 9.2; M.cil(x, z, 0, 0.22, 0.08, "metal_negro", False, "luminaria"); M.P("sph", x, z, 0.05, 0.16, 0.12, 0.16, "led_ambar" if k % 3 else "led_rojo", False, 0, "luminaria"); M.luz("foco", x, z, 0.3, 7, [1.0, 0.62, 0.2] if k % 3 else [1.0, 0.2, 0.12], 4)
    [F.caja_militar(M, x, z, 0, r) for (x, z, r) in ((28.9, -12.2, 0), (28.9, 12.2, 180))]; M.barrera(9.4, -10.2, 0, 0, 2.0); M.barrera(9.4, 10.2, 0, 0, 2.0); M.bolsas(27.8, -6.4, 0, 2.0, 0.95, 60); M.bolsas(27.8, 6.4, 0, 2.0, 0.95, -60)
    # máquinas del oeste
    for (x, z) in ((-25.6, -8.6), (-19.6, -8.6), (-13.6, -8.6)):
        M.mueble([Z.B(0, 0, 0, 3.0, 0.18, 2.0, "acero_estructura"), Z.B(0, 0, 0.18, 2.9, 1.7, 1.9, "chapa_gris"), Z.T_(-0.7, 0, 1.88, [[0, 0], [0.56, 0], [0.6, 0.02], [0.6, 0.18], [0.52, 0.18], [0.5, 0.06], [0, 0.06]], "metal_negro", lados=24), Z.T_(0.7, 0, 1.88, [[0, 0], [0.56, 0], [0.6, 0.02], [0.6, 0.18], [0.52, 0.18], [0.5, 0.06], [0, 0.06]], "metal_negro", lados=24), Z.INV(0, 0, 0, 3.0, 2.05, 2.0)] + [Z.B(0, 0.956, 0.35 + k * 0.14, 2.6, 0.05, 0.02, "metal_pintado") for k in range(10)], x, z, 0, 0, True, "maquina")
    for (x, z) in ((-26.4, 8.8), (-22.6, 8.8)): M.mueble([Z.T_(0, 0, 0.5, [[1.2, 0], [1.24, 0.1], [1.24, 2.0], [0.9, 2.35], [0, 2.5]], "caño_blanco", lados=30), Z.B(0, 0, 0, 2.3, 0.5, 2.3, "hormigon_claro"), Z.INV(0, 0, 0, 2.4, 3.0, 2.4)], x, z, 0, 0, True, "tanque")
    for k in range(3): M.mueble([{"s": "malla", "v": [[-1.6, 0.35, 0.8], [1.6, 0.35, 0.8], [1.6, 1.25, -0.6], [-1.6, 1.25, -0.6], [-1.6, 0.3, 0.8], [1.6, 0.3, 0.8], [1.6, 1.2, -0.6], [-1.6, 1.2, -0.6]], "f": [[0, 1, 2, 3], [7, 6, 5, 4]], "m": "panel_solar", "solid": False, "tag": ""}, Z.SG([-1.4, 0, -0.6], [-1.4, 1.22, -0.6], 0.05, "acero_brillo"), Z.SG([1.4, 0, -0.6], [1.4, 1.22, -0.6], 0.05, "acero_brillo"), Z.SG([-1.4, 0, 0.7], [-1.4, 0.38, 0.7], 0.05, "acero_brillo"), Z.SG([1.4, 0, 0.7], [1.4, 0.38, 0.7], 0.05, "acero_brillo"), Z.INV(0, 0, 0, 3.2, 1.25, 1.5)], -16.4 + k * 3.9 if k < 2 else -16.4, 10.2 if k < 2 else 6.6, 0, 0, True, "maquina")
    M.modelo("exterior_aircon_unit", -28.9, 0, 0, 270); M.modelo("exterior_aircon_unit", -28.9, 2.6, 0, 270); F.cajas(M, -11.0, -4.4, 0, 0, 4); M.cajon(-22.0, 0.6, 0, 1.2, 1.1, 1.0, 20); M.cajon(-14.0, 1.2, 0, 1.2, 1.1, 1.0, -8); F.caja_militar(M, -8.4, -12.2, 0, 0, tipo="herramientas", m="cont_naranja"); F.caja_militar(M, -29.2, -11.8, 0, 0)
    M.reticulado([-8.0, 0, 11.8], [-8.0, 7.5, 11.8], 0.5, 0.05, "salvavidas"); M.bloque(-8.0, 11.8, 0, 0.6, 2.4, 0.6, tag="columna"); M.P("sph", -8.0, 11.8, 7.5, 0.3, 0.3, 0.3, "led_rojo", False, 0, "luminaria"); M.luz("foco", -8.0, 11.8, 7.8, 60, [1.0, 0.15, 0.1], 14)
    F.sofa(M, -4.4, -4.6, 0, 270, 2.2, "tela_gris"); F.mesa_ratona(M, -3.0, -4.6, 0, 90, 1.1, 0.6, "madera_liston", False); F.planta(M, -5.4, -9.4, 0, 1.7, "palmera"); F.planta(M, 5.4, 9.4, 0, 1.7, "palmera"); M.barrera(3.8, -6.0, 0, 90, 2.0); F.cajas(M, -4.6, 5.8, 0, 90, 5)
    # luz: farolas bajas, apliques de las casillas y reflectores del helipuerto
    for (x, z, r) in ((-2.5, -9.9, 0), (2.5, 9.9, 180), (0, -2.1, 180), (0, 2.1, 0)): M.aplique(x + (0.95 if abs(z) > 5 else 1.35), z, 2.35, r, 26, CAL, 7)
    for (x, z, bx, bz) in ((29.4, -12.4, -0.6, 0.6), (29.4, 12.4, -0.6, -0.6), (6.6, -12.4, 0.6, 0.6), (6.6, 12.4, 0.6, -0.6), (-18, -12.5, 0, 0.8), (-19, 12.5, 0, -0.8), (-29.4, -4.5, 0.8, 0)): M.farola(x, z, 0, 4.2, (bx, bz), 150 if x > 0 else 90, (1.0, 0.86, 0.66) if x < 0 else NEU, 14)
    M.zona_("Azotea oeste", -30.2, -13.2, -18, 0, -0.4, 9); M.zona_("Azotea oeste 2", -30.2, 0, -18, 13.2, -0.4, 9); M.zona_("Azotea oeste 3", -18, -13.2, -6, 0, -0.4, 9); M.zona_("Azotea oeste 4", -18, 0, -6, 13.2, -0.4, 9); M.zona_("Escalera A", -3.5, -12.92, 3, -10.0, -0.4, 3.0); M.zona_("Escalera B", -3, 10.0, 3.5, 12.92, -0.4, 3.0); M.zona_("Terraza norte", -6, -13.2, 6, 0, -0.4, 9); M.zona_("Terraza sur", -6, 0, 6, 13.2, -0.4, 9); M.zona_("Helipuerto", 6, -13.2, 18, 0, -0.4, 9); M.zona_("Helipuerto 2", 6, 0, 18, 13.2, -0.4, 9); M.zona_("Helipuerto 3", 18, -13.2, 30.2, 0, -0.4, 9); M.zona_("Helipuerto 4", 18, 0, 30.2, 13.2, -0.4, 9)
    M.portales = [(-2.4, 0, -11.0), (2.4, 0, 11.0), (0, 0, -2.9), (0, 0, 2.9), (0, 0, -1.2), (0, 0, 1.2), (18.5, 0, 0)]
    M.equipo("A", 0, 0, [(-2.4, -8.8)]); M.equipo("B", 180, 0, [(2.4, 8.8)])
    M.foto("helipuerto", [7.0, 1.75, 9.6], [20, 1.2, -4], 18); M.foto("oeste", [-7.0, 1.75, -1.0], [-26, 1.2, 4], 18)
    M.cerrar(sol={"az": 140, "alt": 48, "e": 0.8, "color": [0.56, 0.72, 1.0], "tam": 0.8})

def anillo(M, rx, rz, n=24, y=0.0):
    """nav.json de los módulos que no se caminan (helicóptero, hojas de puerta): puntos alrededor, para que el horneado sepa qué se ve."""
    P, E = [], []
    for j, k in enumerate((0.6, 1.0)):
        for i in range(n): a = 2 * math.pi * i / n; P += [_r(rx * k * math.cos(a), 2), y, _r(rz * k * math.sin(a), 2)]; E += [j * n + i, j * n + (i + 1) % n]
    json.dump({"p": P, "e": E, "c": [0] * (2 * n), "l": [1] * (2 * n)}, open(os.path.join(RAIZ, "assets", "mapas", M.id, "nav.json"), "w"), separators=(",", ":"))
HOJAS = ("metal", "madera", "vidriada", "blindada", "ascensor")          # hojas de puerta: una zona cada una, a 4 m; la bisagra va en x = −ancho/2
def puertas_mod():
    """Hojas de las puertas vivas: se hornean una vez con luz pareja; el juego las escala al vano, las mueve y las tiñe con la luz del ambiente."""
    M = Modulo("puertas", "Puertas", [-12, -4, 24, 8], "puertas", 6); M.piso(-11, -3, 11, 3, -0.3, "hormigon_piso", "Suelo", 0.1); M.ambientes = [{"n": "Taller", "rect": [-11, -3, 11, 3], "y": 0.0}]
    for i, h in enumerate(HOJAS):
        x = -8.0 + 4.0 * i; C = lambda dx, y0, w, al, d, m, dz=0.0: M.caja(x + dx, dz, y0, w, al, d, m, False, 0, "hoja")
        w, al = {"blindada": (1.6, 2.4), "ascensor": (0.66, 2.2)}.get(h, (1.1, 2.3)); e = {"blindada": 0.16, "ascensor": 0.04}.get(h, 0.05)
        C(0, 0.012, w, al - 0.02, e, {"metal": "gris_electrico", "madera": "madera_clara", "vidriada": "madera_noble", "blindada": "acero_estructura", "ascensor": "acero_cepillado"}[h])
        for s in (-1, 1):
            z = s * e / 2
            if h == "metal":
                C(0, 0.012, w * 0.94, 0.26, 0.008, "acero_cepillado", z); C(w / 2 - 0.13, 1.42, 0.16, 0.5, 0.008, "vidrio_oscuro", z); C(0, 0.98, w * 0.78, 0.05, 0.05, "acero_brillo", z + s * 0.045); [C(sx * w * 0.36, 0.95, 0.06, 0.11, 0.07, "gris_oscuro", z + s * 0.03) for sx in (-1, 1)]
            elif h == "madera":
                for (yy, hh) in ((0.16, 0.78), (1.10, 1.02)): C(0, yy, w * 0.72, hh, 0.012, "madera_noble", z); C(0, yy + 0.05, w * 0.62, hh - 0.10, 0.018, "madera_clara", z)
                C(w / 2 - 0.09, 0.93, 0.055, 0.24, 0.02, "acero_brillo", z); M.seg([x + w / 2 - 0.09, 1.04, z], [x + w / 2 - 0.09, 1.04, z + s * 0.06], 0.02, "acero_brillo", "hoja"); M.seg([x + w / 2 - 0.09, 1.04, z + s * 0.06], [x + w / 2 - 0.23, 1.04, z + s * 0.06], 0.022, "acero_brillo", "hoja")
            elif h == "vidriada":
                C(0, 0.32, w * 0.70, 1.78, 0.012, "vidrio_mate", z); C(0, 0.32, w * 0.74, 0.03, 0.03, "metal_negro", z); C(0, 2.08, w * 0.74, 0.03, 0.03, "metal_negro", z); [C(sx * w * 0.36, 0.32, 0.03, 1.79, 0.03, "metal_negro", z) for sx in (-1, 1)]; M.seg([x + w / 2 - 0.09, 0.8, z + s * 0.05], [x + w / 2 - 0.09, 1.35, z + s * 0.05], 0.028, "acero_brillo", "hoja")
            elif h == "blindada":
                C(0, 0.10, w * 0.88, al - 0.22, 0.03, "acero_cepillado", z); [C(0, 0.35 + 0.62 * k, w * 0.80, 0.10, 0.05, "acero_estructura", z) for k in range(4)]; [M.seg([x + sx * w * 0.38, 0.4 + 0.62 * k, z], [x + sx * w * 0.38, 0.4 + 0.62 * k, z + s * 0.045], 0.06, "acero_brillo", "hoja") for sx in (-1, 1) for k in range(4)]
                M.torno(x + 0.1, z + s * 0.03, 1.22, [[0.20, 0], [0.24, 0.015], [0.24, 0.03], [0.20, 0.045]], "acero_brillo", "z", 24, "hoja"); [M.seg([x + 0.1, 1.22, z + s * 0.05], [x + 0.1 + 0.2 * math.cos(a), 1.22 + 0.2 * math.sin(a), z + s * 0.05], 0.03, "acero_brillo", "hoja") for a in (0.5, 1.547, 2.594, 3.64, 4.69, 5.74)]
                C(w / 2 - 0.2, 1.52, 0.16, 0.26, 0.05, "metal_negro", z); C(w / 2 - 0.2, 1.66, 0.10, 0.05, 0.06, "led_rojo", z); [C(0, 0.10 + 2.02 * k, w * 0.88, 0.14, 0.036, "franja_piso", z) for k in (0, 1)]
            else: C(0, 0.95, w * 0.999, 0.05, 0.008, "acero_brillo", z)
        M.zona_(h, x - 1.6, -1.2, x + 1.6, 1.2, 0.0, 2.6); M.zf[-1]["ppm"] = 90
        for s in (-1, 1): M.luz("panel", x, s * 2.2, 2.9, 46, list(NEU), 6, largo=2.4); M.luz("foco", x, s * 2.6, 1.2, 12, list(NEU), 6)
    M.portales = []; M.equipo("A", 0, 0, [(-10, 2)]); M.equipo("B", 0, 0, [(10, 2)]); M.foto("hojas", [0, 1.5, 5.6], [0, 1.1, 0], 16); M.cerrar(apagada=0, relleno=0.25, filtrar=90); anillo(M, 10.5, 2.4, 60)
def heli_mod():
    """El helicóptero: se hornea con la luz de la azotea y en el juego baja como un objeto (las palas las mueve el juego)."""
    from heli import helicoptero
    M = Modulo("heli", "Helicóptero", [-10, -10, 20, 20], "heli", 5); M.piso(-9, -9, 9, 9, 0, "asfalto", "Pista", 0.2); M.ambientes = [{"n": "Pista", "rect": [-9, -9, 9, 9], "y": 0.0, "ext": True}]
    helicoptero(M, 0, 0, 0, 0, palas=False); M.bloque(0, 0.4, 0, 2.3, 2.6, 5.6); M.bloque(0, -5.0, 1.6, 0.6, 1.2, 5.0)
    for (x, z) in ((-6.5, 5), (6.5, 5), (-6.5, -5), (6.5, -5)): M.luz("spot", x, z, 5.5, 420, list(FRI), 14, cono=110, a=[0, 1.0, 0]); M.luz("foco", x, z, 0.4, 26, [0.4, 1.0, 0.6], 8)
    M.zona_("Helicóptero", -9, -9, 9, 9, 0.02, 4.2); M.portales = []; M.equipo("A", 0, 0, [(-6, 0)]); M.equipo("B", 0, 0, [(6, 0)]); M.foto("heli", [6.2, 1.7, 7.0], [0, 1.6, 0], 24); M.cerrar(apagada=0); anillo(M, 6.5, 8.0)
MODULOS = {"base": base, "nucleo_a": lambda: nucleo("a", "HALL DE MÁRMOL", 111, ("marmol", 1.1, "pared_crema"), "piso_marmol", "marmol", deco_a), "nucleo_b": lambda: nucleo("b", "HALL DE OFICINAS", 112, ("friso_azul", 1.1, "pared_gris"), "vinilico_gris", "oficina", deco_b), "nucleo_c": lambda: nucleo("c", "HALL DE SERVICIO", 113, "hormigon", "hormigon_pulido", "obra", deco_c),
           "oficinas": A.oficinas, "deptos": A.deptos, "hotel": A.hotel, "datos": A.datos, "banco": A.banco, "club": A.club, "restaurante": A.restaurante, "penthouse": A.penthouse, "obra": A.obra, "deposito": A.archivo, "presidencia": A.gerencia, "clinica": A.clinica, "azotea": azotea, "heli": heli_mod, "puertas": puertas_mod}
if __name__ == "__main__":
    for m in (sys.argv[1:] or MODULOS): MODULOS[m]()
