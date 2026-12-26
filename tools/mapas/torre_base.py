"""TORRE DE MERIDIANO, los tres pisos que tocan la base (subsuelo, planta baja y primer piso) y la azotea de la galería: los mismos núcleos y alas de la torre pero
abiertos al estacionamiento, a la galería y a los sectores de los costados, sin ventanas donde ya no hay calle. Las puertas salen del plano (tools/mundo/plano.py).
Uso: python3 torre_base.py [módulo ...]"""
import math, os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "mundo"))
import plano
from torre_kit import *
from kit import _r
import torre as T, torre_alas as A
import comercio as C
import recetas as R_
HOJA = {"cortafuego": "metal", "metal": "metal", "vidrio": "vidriada", "vidriada": "vidriada", "blindada": "blindada", "madera": "madera"}
def puertas_de(sec, dx):
    """Los pasos del plano en coordenadas de la torre (dx: dónde está el centro del sector); con hoja sólo si es el primero del par."""
    due = {(a, b) for a, b, *_ in plano.PASOS}
    return [(h["x"] + dx, h["z"], h["w"], h["h"], HOJA[h["hoja"]] if (sec, h["con"]) in due else None) for h in plano.huecos(sec)]
def ala(fn, id, sec):
    s = plano.sector(sec); A.BASE[id] = {"calle": None if s["nivel"] < 0 else "sur" if s["giro"] else "norte", "puertas": puertas_de(sec, 18)}
    try: fn()
    finally: A.BASE.clear()
# ------------------------------------------------------------------------------------------------ núcleos
directorio = lambda M, x, z, rot: C.plano_edificio(M, x, z, 0, rot)
def nucleo(id, nombre, nivel, semilla, hall, piso, tema, deco):
    """nivel −1 y 0: sin escalera B, el hall sur llega hasta la calle interior con dos puertas. 1 y 2: la escalera B sube y a cada lado queda un paso al balcón (o a la terraza)."""
    M = Modulo("nucleo_" + id, nombre, [-7, -14, 14, 28], "nucleo", semilla, tema); sec = "nucleo_" + id; alto = nivel > 0
    est = {"h": hall, "e": "pared_gris", "asc": "metal_pintado", "c": "pared_gris", "b": ("azulejo", 2.0, "pared_lab")}
    R = [r for r in T.nucleo_comun(M, "h", "e", piso, "hormigon_piso") if r[0] not in ("Escalera B",) + (() if alto else ("Hall sur",))]
    R += [("Escalera B", -3, 10, 2, 13, "hormigon_piso", "e"), ("Palier este", 2, 10, 6, 13, piso, "h"), ("Palier oeste", -6, 10, -3, 13, piso, "h")] if alto else [("Hall sur", -6, 2, 6, 13, piso, "h")]
    P = M.planta_(R + [("Baño" if nivel >= 0 else "Tablero", 3, -13, 6, -10, "baldosa_clara" if nivel >= 0 else "hormigon_pulido", "b" if nivel >= 0 else "c"), ("Limpieza", -6, -13, -3.5, -10, "vinilico_gris", "c")], est, cielo="cielorraso_placas" if tema == "oficina" else "cielorraso", **({} if nivel >= 0 else {"zocalo": None}))
    for a, b in (("Hall", "Lateral oeste"), ("Hall", "Lateral este"), ("Hall sur", "Lateral oeste"), ("Hall sur", "Lateral este")): P.abierto(a, b)
    M.pv(-2.5, -10, 1.3, "metal"); P.puerta(0, -2, 1.3, "puerta", 2.2); P.puerta(0, 2, 1.3, "puerta", 2.2); M.pv(4.6, -10, 1.1, "madera" if nivel >= 0 else "metal"); M.pv(-4.7, -10, 1.0, "metal")
    if alto: P.abierto("Escalera B", "Palier este"); M.pv(3.4, 10, 1.4, "metal", abre=-1); M.pv(-4.4, 10, 1.4, "metal")
    for s in (-1, 1): [(P.puerta(6 * s, z, 1.68, "paso", 2.52), M.piso(min(6 * s, 6.12 * s), z - 0.8, max(6 * s, 6.12 * s), z + 0.8, 0, piso, "Umbral", 0.1, visible=False)) for z in (-PA, PA)]
    sur = puertas_de(sec, 0)
    for (x, z, w, h, hoja) in sur:
        M.pv(x, z, w, hoja, alto=h, hojas=2 if w > 1.4 else 1); M.piso(x - w / 2, z, x + w / 2, z + 0.15, 0, piso, "Umbral", 0.1, visible=False); M.enganches.append({"rect": [_r(x - w / 2 - 0.3), z - 0.3, _r(x + w / 2 + 0.3), z + 0.45], "y": 0})
    esc = ["Escalera A"] + (["Escalera B"] if alto else []); P.armar(sin_piso=esc, sin_techo=esc + ["Ascensor A", "Ascensor B"]); T.escaleras(M, cuales="AB" if alto else "A", palier=("B",)); T.cabinas(M); H = M.H
    if nivel < 0: T.bajo_escalera(M, "A")
    if nivel == 1: T.bajo_escalera(M, "B")
    r = H["Baño" if nivel >= 0 else "Tablero"]
    if nivel >= 0: F.inodoro(M, *r.N(5.4, 0.68)); F.lavatorio(M, *r.O(-12.0, 0.48), w=0.9); F.botiquin(M, 5.895, -11.0, 1.3, 90)
    else: Z.tableros(M, *r.N(4.5, 0.6)[:3], 3, 0, 0.8)
    F.estanteria(M, *H["Limpieza"].N(-4.75, 0.5), w=1.8, d=0.42, cosas="comida"); deco(M, H)
    M.cartel("ESCALERA A", -2.5, -9.89, 2.42, 0, 1.0, 0.24, "cartel_verde"); M.luz("foco", -2.5, -9.4, 2.5, 5, [0.3, 1.0, 0.5], 4)
    F.panel_techo(M, 4.6, -11.4, ALTO, 22, NEU, w=0.6); F.panel_techo(M, -4.75, -11.4, ALTO, 18, NEU, w=0.6)
    M.zona_("Hall norte", -6, -10, 6, 0); M.zona_("Escalera A", -3.5, -13, 3, -10, -0.4, 3.75); M.zona_("Baño", 3, -13, 6, -10); M.zona_("Limpieza", -6, -13, -3.5, -10)
    if alto:
        M.cartel("ESCALERA B", 3.4, 9.89, 2.42, 180, 1.0, 0.24, "cartel_verde"); M.luz("foco", 3.4, 9.4, 2.5, 5, [0.3, 1.0, 0.5], 4); [F.panel_techo(M, x, 11.5, ALTO, 26, NEU, w=0.6) for x in (4.4, -4.5)]
        M.zona_("Hall sur", -6, 0, 6, 10); M.zona_("Escalera B", -3, 10, 2, 13, -0.4, 3.75); M.zona_("Palier este", 2, 10, 6, 13); M.zona_("Palier oeste", -6, 10, -3, 13)
    else: M.zona_("Hall sur", -6, 0, 6, 6.5); M.zona_("Entrada", -6, 6.5, 6, 13)
    B = [(2.4, 0, 11.0), (2.4, PISO, 11.0)] if alto else []                 # pie y llegada de la escalera B
    M.portales = [(-6.0, 0, -PA), (-6.0, 0, PA), (6.0, 0, -PA), (6.0, 0, PA), (-2.4, 0, -11.0)] + B[:1] + [(-2.4, PISO, -11.0)] + B[1:] + [(0, 0, -2.9), (0, 0, 2.9), (0, 0, -1.2), (0, 0, 1.2)] + [(x, 0, z) for (x, z, *_) in sur]
    M.equipo("A", 0, 0, [(-5.0, -PA)]); M.equipo("B", 180, 0, [(5.0, PA)])
    M.foto("sur", [5.4, 1.7, 2.6], [-3.2, 1.0, 12.6], 18); M.foto("hall", [5.4, 1.7, -9.4], [-3, 1.0, -2.5], 18); M.foto("vuelta", [5.2, 1.7, 9.6] if alto else [5.4, 1.7, 12.2], [-2.0, 1.1, 3.0], 18)
    if alto: M.foto("palier", [5.4, 1.7, 12.4], [0, 1.4, 11.0], 16)
    M.cerrar(nivel=nivel)
def pilar(M, x, z, y=0, h=ALTO, w=0.5, m="marmol"):
    """Columna revestida (la de perfil de acero queda para lo industrial)."""
    M.caja(x, z, y, w, h, w, m, True, 0, "columna"); M.caja(x, z, y, w + 0.08, 0.14, w + 0.08, "marmol_negro", False, 0, "columna"); M.caja(x, z, y + h - 0.12, w + 0.06, 0.12, w + 0.06, "madera_noble", False, 0, "columna")
def deco_s(M, H):
    """Subsuelo: hormigón, control de acceso y máquinas de pago."""
    F.cajas(M, 1.4, -9.5, 0, 0, 4); F.expendedora(M, *H["Lateral oeste"].O(-0.6, 0.82), m="cont_rojo"); F.expendedora(M, *H["Lateral oeste"].O(0.6, 0.82), m="cont_azul"); F.pila_placas(M, 4.6, -0.2, 0, 90, 8); F.tacho(M, 5.5, -8.6)
    r = H["Hall sur"]; directorio(M, 0, 12.3, 180); F.caja_militar(M, *r.S(-5.2, 0.58)[:3], 180, 1.1, "cont_naranja", "herramientas"); F.casilleros(M, *r.E(10.6, 0.5), n=4, m="chapa_azul"); M.modelo("painted_wooden_bench", -5.55, 9.2, 0, 90)
    M.cartel("ESTACIONAMIENTO", -3, 12.89, 2.56, 180, 2.2, 0.3, "cartel_azul"); M.cartel("ESTACIONAMIENTO", 3, 12.89, 2.56, 180, 2.2, 0.3, "cartel_azul")
    for (x, z, on) in ((-3.0, -5.8, 1), (3.0, -5.8, 0), (-3.0, 5.2, 1), (3.0, 5.2, 0), (-3, 9.8, 1), (3, 9.8, 1)): M.tubo_luz(x, z, 2.94, 1.6, "x", 40 if on else 0, NEU, on=bool(on))
    for s in (-1, 1): M.columna(-3.2 * s, -6.0 * s, 0, ALTO, 0.55, "hormigon_claro"); M.aplique(-5.9 * s, 0, 2.2, 270 if s > 0 else 90, 14, ROJ, 6)
    M.cano([(-5.6, 2.75, -9.4), (-5.6, 2.75, 12.6)], 0.18, "caño_rojo"); M.cano([(5.6, 2.78, -9.4), (5.6, 2.78, 12.6)], 0.12, "caño_gris")
def deco_0(M, H):
    """Planta baja: el hall de la torre, abierto a la galería. Mármol y recepción entre las dos puertas."""
    r = H["Hall"]; F.sofa(M, *H["Lateral oeste"].O(0, 0.92), w=2.4, m="cuero"); F.sofa(M, *H["Lateral este"].E(0, 0.92), w=2.4, m="cuero"); F.planta(M, -5.5, -1.75, 0, 1.8, "ficus", "maceta_blanca"); F.planta(M, 5.5, 1.75, 0, 1.8, "ficus", "maceta_blanca"); F.comoda(M, *r.N(0.9, 0.5), w=1.4, m="madera_oscura"); F.cuadro(M, *r.pN(0.9, 1.3), 1.4, 1.0, "cuadro_c")
    s = H["Hall sur"]; M.caja(0, 12.8, 0, 3.0, 2.9, 0.14, "madera_noble", True, 0, "pared"); M.cartel("MERIDIANO", 0, 12.725, 1.95, 180, 2.6, 0.5, "cartel_negro", "TORRE · HOTEL · OFICINAS")
    M.mueble([Z.B(0, 0, 0, 2.6, 1.06, 0.6, "marmol"), Z.B(0, 0.06, 1.06, 2.76, 0.05, 0.78, "madera_noble"), Z.B(0, 0.32, 0.12, 2.4, 0.03, 0.02, "neon_ambar"), Z.INV(0, 0, 0, 2.76, 1.11, 0.78)], 0, 10.9, 0, 180, True, "mostrador"); M.modelo("classic_laptop", -0.6, 10.95, 1.11, 0, solid=False); M.botin("computadora", -0.6, 10.95, 1.11, 180, (0.5, 0.35, 0.4), arriba=True); F.registradora(M, 0.7, 10.95, 1.11, 180); F.silla_of(M, 0, 11.75, 0, 0)
    [F.planta(M, x, 12.4, 0, 1.9, "palmera", "maceta_blanca") for x in (-5.4, 5.4)]; directorio(M, 5.5, 9.2, 90); F.sofa(M, *s.O(9.6, 0.92), w=2.0, m="cuero"); F.lampara_pie(M, -5.6, 11.2, 0, 18, CAL)
    R_.arbol_navidad(M, -4.7, 3.7, 0, 0, 2.6);
    for q in (-1, 1): F.colgante(M, 0, 5.4 * q, ALTO, 60, CAL, 1.0, 0.7); [F.foco_techo(M, x, 5.8 * q, ALTO, 24, CAL) for x in (-4, 4)]; F.foco_techo(M, 3.9 * q, 0, ALTO, 26, CAL); pilar(M, -3.2 * q, -6.0 * q)
    pilar(M, -3.2, 6.0); [F.foco_techo(M, x, 10.4, ALTO, 26, CAL) for x in (-3.4, 3.4)]; F.colgante(M, 0, 10.4, ALTO, 34, CAL, 0.7, 0.6)
def deco_1(M, H):
    """Primer piso: sala de espera con ventanilla, entre las oficinas y el balcón de la galería."""
    T.deco_b(M, H); directorio(M, -5.5, 8.4, 270); F.planta(M, 5.5, 12.5, 0, 1.6, "monstera", "maceta_gris"); F.cuadro(M, *H["Palier oeste"].pO(11.4, 1.3), 1.2, 0.9, "cuadro_b"); M.cartel("GALERÍA", *H["Hall sur"].pS(-4.4, 2.45), 1.2, 0.26, "cartel_azul"); F.sofa(M, *H["Hall sur"].E(3.4, 0.92), w=1.9, m="tela_azul")
def deco_2(M, H):
    """Segundo piso: recibidor del hotel, con salida a la terraza."""
    M.columna = lambda x, z, y, h, w, m: pilar(M, x, z, y, h, w, m)
    T.deco_a(M, H); directorio(M, -5.5, 8.4, 270); F.planta(M, 5.5, 12.5, 0, 1.7, "palmera", "maceta_blanca"); F.cuadro(M, *H["Palier oeste"].pO(11.4, 1.3), 1.2, 0.9, "cuadro_b"); M.cartel("TERRAZA", *H["Hall sur"].pS(-4.4, 2.45), 1.2, 0.26, "cartel_verde"); F.sofa(M, *H["Hall sur"].E(3.4, 0.92), w=1.9, m="cuero")
MODULOS = {"nucleo_s": lambda: nucleo("s", "SUBSUELO", -1, 141, ("friso_azul", 1.1, "hormigon_claro"), "piso_epoxi", "tecnica", deco_s), "nucleo_0": lambda: nucleo("0", "HALL DE LA TORRE", 0, 142, ("marmol", 1.1, "pared_crema"), "piso_marmol", "marmol", deco_0),
           "nucleo_1": lambda: nucleo("1", "PRIMER PISO", 1, 143, ("friso_azul", 1.1, "pared_gris"), "vinilico_gris", "oficina", deco_1), "nucleo_2": lambda: nucleo("2", "RECIBIDOR DEL HOTEL", 2, 144, ("marmol", 1.1, "pared_crema"), "piso_marmol", "marmol", deco_2),
           "deposito_b": lambda: ala(A.archivo, "deposito", "archivo"), "datos_b": lambda: ala(A.datos, "datos", "datos"), "clinica_b": lambda: ala(A.clinica, "clinica", "clinica"), "club_b": lambda: ala(A.club, "club", "club"), "banco_b": lambda: ala(A.banco, "banco", "banco_ofi"), "oficinas_b": lambda: ala(A.oficinas, "oficinas", "oficinas")}
if __name__ == "__main__":
    for m in (sys.argv[1:] or MODULOS): MODULOS[m]()
