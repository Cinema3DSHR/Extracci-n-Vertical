"""MERIDIANO · ESTACIÓN Y EXPRESO 47 (nivel −3, dos alturas). El tren blindado quedó varado en el andén 1; por la vía 2 sigue pasando otro.
Pedido del dueño (26/12/2026): el mapa del tren, pero «en un túnel, debajo del edificio, un poquito más ancho», que se explore en extracción y sirva de partida rápida.
Coordenadas propias: el tren corre en x con centro z = 0 (en el edificio, z + 22). De norte a sur: vía 2 (hundida 1,4 m) · andén norte · tren · andén principal · locales.
Es simétrica de punta a punta. Caminos: adentro del tren, los techos (dos escaleras de servicio y dos adentro del coche comando), los dos andenes, los locales y la vía.
Uso: python3 subte.py   → assets/mapas/nf_m_subte/mapa.json"""
import math, random
from torre_kit import *
import tren as T
import vida as V
HW = T.HW = 2.5                          # medio ancho del tren (el de la nieve: 2,15)
RO, LV, H1 = 3.0, 6.9, 5.7               # techo de los coches, media caja, techo de la estación
XF, XE = 33.0, 43.5                      # hasta dónde llega el andén y hasta dónde los cuartos de las puntas
ZV, ZN, ZA, ZL, ZF = -11.0, -6.5, 2.5, 10.5, 17.5      # pared de la vía 2 · borde del andén norte · andén principal · locales · fondo
YV = -1.4                                # piso de la vía
FRIA, TIBIA, SODIO = (0.86, 0.95, 1.0), (1.0, 0.82, 0.58), (1.0, 0.66, 0.32)

# ------------------------------------------------------------------------------------------------ piezas de estación
def riel_luz(M, x, z, y=4.5, L=2.6, e=70, c=FRIA, on=True, techo=H1):
    M.caja(x, z, y, L, 0.09, 0.26, "metal_pintado", False, 0, "luminaria"); M.caja(x, z, y - 0.025, L - 0.08, 0.03, 0.2, "panel_luz" if on else "panel_apagado", False, 0, "luminaria")
    for s in (-1, 1): M.seg([x + s * L * 0.38, y + 0.08, z], [x + s * L * 0.38, techo, z], 0.02, "metal_negro", "luminaria")
    if on: M.luz("panel", x, z, y - 0.06, e, list(c), 12, w=L - 0.1, d=0.2)
def banco(M, x, z, rot=0, w=2.2): M.mueble([Z.B(0, 0.0, 0.42, w, 0.05, 0.46, "madera_liston"), Z.B(0, -0.24, 0.55, w, 0.38, 0.04, "madera_liston")] + [Z.B(s * (w / 2 - 0.25), -0.02, 0, 0.06, 0.42, 0.44, "metal_negro") for s in (-1, 1)] + [Z.B(s * (w / 2 - 0.25), -0.25, 0.4, 0.05, 0.52, 0.05, "metal_negro") for s in (-1, 1)] + [Z.INV(0, 0, 0, w, 0.9, 0.52)], x, z, 0, rot, False, "banco")
def publicidad(M, x, z, rot, k):
    """Panel de dos caras con luz propia: tapa la vista de pie."""
    M.mueble([Z.B(0, 0, 0.0, 1.5, 0.14, 0.42, "metal_negro"), Z.B(0, 0, 0.14, 1.44, 2.0, 0.22, "acero_cepillado"), Z.INV(0, 0, 0, 1.5, 2.14, 0.42)], x, z, 0, rot, True, "publicidad"); a = math.radians(rot)
    for s in (1, -1): M.dib("poster_%d" % ((k + (s < 0) * 3) % 8 + 1), x - math.sin(a) * 0.116 * s, z + math.cos(a) * 0.116 * s, 0.22, rot if s > 0 else rot + 180, 1.3, 1.84); M.luz("foco", x - math.sin(a) * 0.7 * s, z + math.cos(a) * 0.7 * s, 1.5, 7, [0.9, 0.95, 1.0], 4, sigue=1)
def molinete(M, x, z, rot=0):
    M.mueble([Z.B(0, 0, 0, 0.28, 1.0, 1.25, "acero_cepillado"), Z.B(0, 0, 1.0, 0.3, 0.04, 1.27, "metal_negro"), Z.B(0, 0.5, 1.04, 0.2, 0.02, 0.16, "led_verde"), Z.INV(0, 0, 0, 0.3, 1.05, 1.27)] + [Z.SG([0.14, 0.82, 0.05], [0.14 + 0.42, 0.82 - dy, 0.05 + dz], 0.035, "acero_brillo") for dy, dz in ((0.0, 0.0), (0.24, 0.12))], x, z, 0, rot, False, "molinete")
def kiosco(M, x, z, rot, nombre):
    """Puesto de diarios cerrado de tres lados: revistas al frente. Cobertura de pie."""
    s = [Z.B(0, 0, 0, 3.4, 0.12, 1.7, "metal_negro"), Z.B(0, -0.8, 0.12, 3.4, 2.2, 0.08, "chapa_verde"), Z.B(-1.66, 0, 0.12, 0.08, 2.2, 1.6, "chapa_verde"), Z.B(1.66, 0, 0.12, 0.08, 2.2, 1.6, "chapa_verde"), Z.B(0, 0.1, 2.32, 3.7, 0.12, 2.1, "chapa_verde"), Z.B(0, 0.55, 0.12, 3.24, 0.85, 0.5, "madera_oscura"), Z.B(0, 0.55, 0.97, 3.3, 0.04, 0.56, "madera_noble"), Z.INV(0, 0, 0, 3.4, 2.4, 1.7)]
    r = M.rnd
    for i in range(7): s.append(Z.DB("revista_%d" % r.randint(1, 3), -1.4 + i * 0.46, 0.55, 1.012, cara="t", rot=r.uniform(-6, 6)))
    for i in range(6): s.append(Z.DB("revista_%d" % r.randint(1, 3), -1.36 + i * 0.54, 0.815, 0.4, cara="f"))
    for i in range(8): s.append(Z.DB("revista_%d" % r.randint(1, 3), -1.4 + i * 0.4, -0.755, 1.3 + 0.35 * (i % 2), cara="f"))
    M.mueble(s, x, z, 0, rot, True, "kiosco"); a = math.radians(rot); M.botin("registradora", x + math.sin(a) * -0.55, z + math.cos(a) * 0.55, 0.0, rot, (1.2, 1.0, 0.6)); F.registradora(M, x + math.cos(a) * 1.1 - math.sin(a) * 0.5, z + math.sin(a) * 1.1 + math.cos(a) * 0.5, 1.01, rot)
    M.cartel(nombre, x - math.sin(a) * 1.16, z + math.cos(a) * 1.16, 2.34, rot, 2.6, 0.3, "cartel_ambar"); M.luz("foco", x - math.sin(a) * 0.2, z + math.cos(a) * 0.2, 2.2, 14, list(TIBIA), 5)
def cartel_colgado(M, t, x, z, y=3.4, w=3.2, sub="", m="cartel_azul", eje="z"):
    """Cartel de andén de dos caras, colgado del techo con dos varillas. eje x: se lee caminando a lo largo del andén."""
    q = (0.18, 0.44, w) if eje == "x" else (w, 0.44, 0.18); M.caja(x, z, y, q[0], q[1], q[2], "metal_negro", False, 0, "cartel_col")
    for s in (-1, 1):
        M.seg([x + (0 if eje == "x" else s * w * 0.38), y + 0.42, z + (s * w * 0.38 if eje == "x" else 0)], [x + (0 if eje == "x" else s * w * 0.38), H1, z + (s * w * 0.38 if eje == "x" else 0)], 0.025, "metal_negro", "cartel_col")
        M.cartel(t, x + (s * 0.1 if eje == "x" else 0), z + (0 if eje == "x" else s * 0.1), y + 0.22, {1: 270, -1: 90}[s] if eje == "x" else {1: 0, -1: 180}[s], w - 0.1, 0.38, m, sub)
def pila_valijas(M, x, z, rot=0):
    M.mueble([Z.B(0, 0, 0, 1.3, 0.2, 0.8, "metal_negro"), Z.B(-0.3, 0, 0.2, 0.62, 0.34, 0.7, "cuero"), Z.B(0.34, 0.05, 0.2, 0.58, 0.46, 0.62, "cont_azul"), Z.B(-0.28, 0.02, 0.54, 0.58, 0.3, 0.56, "cont_rojo"), Z.B(0.3, 0, 0.66, 0.5, 0.26, 0.5, "madera_oscura"), Z.SG([0.66, 0.2, -0.32], [0.86, 1.05, -0.32], 0.035, "acero_brillo"), Z.SG([0.66, 0.2, 0.32], [0.86, 1.05, 0.32], 0.035, "acero_brillo"), Z.SG([0.86, 1.05, -0.32], [0.86, 1.05, 0.32], 0.035, "acero_brillo"), Z.INV(0, 0, 0, 1.4, 0.95, 0.85)], x, z, 0, rot, True, "valijas"); M.botin("valija", x, z, 0, rot, (1.3, 0.9, 0.8))
def senal(M, x, z, y, c="led_rojo", rot=0):
    M.seg([x, y, z], [x, y + 2.5, z], 0.08, "metal_negro", "senal"); M.caja(x, z, y + 2.1, 0.26, 0.62, 0.2, "metal_negro", False, rot, "senal"); a = math.radians(rot)
    for i, q in enumerate((c, "vidrio_oscuro")): M.caja(x - math.sin(a) * 0.105, z + math.cos(a) * 0.105, y + 2.2 + 0.26 * i, 0.15, 0.15, 0.02, q, False, rot, "senal")
def farol_coche(M, x, z=0.0, e=34, c=T.lampara.__defaults__[2]): T.lampara(M, x, z, 2.62, e, c)

# ------------------------------------------------------------------------------------------------ el tren
def caja(M, X, m_ext, IN, s_sur=(), s_norte=(), vent=(), puntas=(-1, 1), franja="pintura_amarilla"):
    """Caja de un coche: laterales con puertas (al andén) y ventanas; puntas con paso al coche de al lado."""
    for z, l, n in ((-HW + 0.07, s_norte, 1), (HW - 0.07, s_sur, 0)):
        hu = [(X + p, w, 2.2, "paso", 0) for p, w in l] + [(X + v, w, 2.05, t, 1.05) for v, w, t in vent if all(abs(v - p) > (w + q) / 2 + 0.25 for p, q in l)]
        M.pared("h", z, X - LV, X + LV, 0, 2.72, m_ext if n else IN, 0.14, hu, IN if n else m_ext, None)
        for k in range(-6, 7, 2):
            if all(abs(k * 1.13 - p) > w / 2 + 0.1 for p, w in l) and all(abs(k * 1.13 - v) > w / 2 + 0.1 for v, w, _ in vent): M.caja(X + k * 1.13, math.copysign(HW + 0.012, z), 0, 0.09, 2.72, 0.05, m_ext, False, 0, "vagon")
    for s in (-1, 1): a, b = (m_ext, IN) if s < 0 else (IN, m_ext); M.pared("v", X + s * (LV - 0.07), -HW + 0.14, HW - 0.14, 0, 2.72, a, 0.14, [(T.PZ, T.PW, 2.15, "puerta")] if s in puntas else [], b, None)
    for z, l in ((-HW - 0.008, s_norte), (HW + 0.008, s_sur)):
        c = -LV
        for p, w in sorted(l) + [(LV, 0)]:
            if p - w / 2 - c > 0.1: M.caja(X + (c + p - w / 2) / 2, z, 0.62, p - w / 2 - c, 0.16, 0.012, franja, False, 0, "vagon")
            c = p + w / 2
def piso_coche(M, X, m, n): M.piso(X - LV, -HW, X + LV, HW, 0, m, n, losa=0.2, m_losa="metal_negro"); [M.piso(X + s * LV, -HW, X + s * 7.5, HW, 0, "chapa_antideslizante", "Enganche", losa=0.12, m_losa="acero_estructura") for s in (-1, 1)]; T.bogies(M, X)
def lados_enganche(M, X, s):
    """Fuelle que cierra los costados del paso entre dos coches."""
    for z in (-1, 1): M.pared("h", z * (HW - 0.25), min(X + s * LV, X + s * 7.5), max(X + s * LV, X + s * 7.5), 0, 2.72, "goma", 0.12)
def techo(M, X, m, huecos=(), bajadas=()):
    """Techo caminable; huecos = tramos abiertos de la franja norte (escaleras de adentro); bajadas = (x, lado) donde se llega de afuera y no hay baranda."""
    if not huecos: M.piso(X - 7.5, -HW, X + 7.5, HW, RO, m, "Techo", losa=0.26, m_losa="metal_pintado")
    else:
        M.piso(X - 7.5, -0.6, X + 7.5, HW, RO, m, "Techo", losa=0.26, m_losa="metal_pintado"); c = -7.5
        for a, b in list(huecos) + [(7.5, 7.5)]:
            if a - c > 0.05: M.piso(X + c, -HW, X + a, -0.6, RO, m, "Techo", losa=0.26, m_losa="metal_pintado")
            c = b
    for z in (-1, 1):
        c = -7.5
        for a in sorted(p for p, l in bajadas if l == z) + [99]:
            if a == 99: M.baranda(X + c, z * (HW - 0.03), X + 7.5, z * (HW - 0.03), RO, alto=0.95, paso=1.875, rodapie=False)
            else: M.baranda(X + c, z * (HW - 0.03), X + a - 0.8, z * (HW - 0.03), RO, alto=0.95, paso=1.6, rodapie=False); c = a + 0.8
    M.caja(X, 0.95 if huecos else 0, 2.70, 13.6, 0.04, 2.9 if huecos else 4.7, "chapa_gris", False, 0, "techo_losa")

def coche_carga(M, X, s):
    """Vagón blindado de carga (s = lado de afuera): portones a los dos andenes y la carga en zigzag. Acá viaja la plata."""
    caja(M, X, "chapa_oxido" if s < 0 else "chapa_azul", "madera_cajon", [(0, 2.6)], [(0, 2.6)], puntas=(-s,)); piso_coche(M, X, "madera_piso", "Vagón de carga " + ("oeste" if s < 0 else "este")); lados_enganche(M, X, -s)
    techo(M, X, "chapa_antideslizante", bajadas=[(2.6, 1)] if s < 0 else [(-2.6, -1)])
    for z in (-1, 1): M.caja(X - 2.45 * z, z * (HW + 0.05), 0.05, 2.1, 2.3, 0.07, "chapa_verde", False, 0, "vagon"); M.caja(X, z * (HW + 0.05), 2.42, 7.0, 0.08, 0.1, "acero_estructura", False, 0, "vagon"); [M.caja(X - 2.45 * z + q, z * (HW + 0.095), 0.05, 0.08, 2.3, 0.03, "acero_estructura", False, 0, "vagon") for q in (-0.7, 0, 0.7)]
    M.palet(X + s * 5.4, -1.55, 0, 1.55, 0); F.caja_militar(M, X + s * 5.6, 0.1, 0, 90 if s > 0 else 270, tipo="caja_armas"); M.cajon(X + s * 3.2, -1.7, 0, 1.2, 1.1, 1.0); M.cajon(X + s * 3.2, -1.7, 1.1, 1.0, 0.85, 0.9); M.cajon(X + s * 5.2, 1.75, 0, 1.2, 1.1, 0.9)
    M.cajon(X - s * 2.6, 1.75, 0, 1.1, 1.1, 0.9); M.cajon(X - s * 4.9, -1.5, 0, 1.2, 1.1, 1.2); M.cajon(X - s * 4.9, -1.5, 1.1, 1.0, 0.8, 1.0); F.caja_militar(M, X - s * 5.0, 2.0, 0, 180, tipo="caja_municion")
    M.mueble([Z.B(0, 0, 0, 1.2, 0.14, 1.0, "acero_cepillado"), Z.INV(0, 0, 0, 1.2, 0.95, 1.0)] + [Z.B(-0.36 + a * 0.36, -0.3 + b * 0.3, 0.15 + f * 0.13, 0.32, 0.12, 0.27, "billete") for f in range(5) for a in range(3) for b in range(3) if f < 4 or a], X + s * 1.9, -1.6 + 3.2, 0, 0, True, "palet"); M.botin("dinero", X + s * 1.9, 1.6, 0, 180, (1.2, 0.95, 1.0))
    for k in (-4.6, 0, 4.6): farol_coche(M, X + k, 0.0, 30)
    M.cajon(X + s * 3.9, 0.9, RO, 1.1, 0.9, 1.0); M.modelo("exterior_aircon_unit", X - s * 4.4, -1.1, RO, 0, cubierta=True); M.bolsas(X + s * 0.6, -1.4, RO, 1.6, 0.8, 90)
    for z, r in ((HW + 0.035, 0), (-HW - 0.035, 180)): M.cartel("EXPRESO 47", X + 4.9, z, 1.85, r, 2.4, 0.36, "cartel_negro", "CARGA RESERVADA")
    # por dentro: costillas de acero, zunchos, avisos y lo que lleva la custodia
    for u in (-5.6, -4.0, -2.05, 2.05, 4.0, 5.6):
        for z in (-1, 1): M.caja(X + u, z * (HW - 0.12), 0.0, 0.1, 2.66, 0.07, "acero_estructura", False, 0, "estructura")
        M.caja(X + u, 0, 2.6, 0.1, 0.07, 2 * HW - 0.3, "acero_estructura", False, 0, "estructura")
    for z in (-1, 1):
        for u in (-1, 1): M.caja(X + u * 4.0, z * (HW - 0.1), 1.35, 3.8, 0.09, 0.05, "acero_cepillado", False, 0, "estructura")
    F.estanteria(M, X - s * 2.95, -HW + 0.36, 0, 0, w=1.4, d=0.45, cosas="cajas", tipo="caja_municion"); V.afiche(M, X - s * 5.0, HW - 0.13, 1.35, 180, "evacuacion_1"); V.afiche(M, X + s * 4.8, HW - 0.13, 1.5, 180, "poster_10")
    V.matafuego(M, X - s * 1.75, HW - 0.1, 0.9, 180); M.cartel("NO ABRIR SIN CUSTODIA", X + s * 4.6, -HW + 0.13, 2.0, 0, 1.7, 0.28, "cartel_rojo"); M.cartel("PESO MÁXIMO 24 t", X - s * 4.6, -HW + 0.13, 2.1, 0, 1.4, 0.22, "cartel_ambar"); V.papeles(M, X + s * 0.6, 0.2, 0, 4, 0.6)
    for a, b in ((0.55, 0.62), (1.0, 0.5)): M.seg([X + s * 5.95, a, -HW + 0.4], [X + s * 4.7, a + 0.1, -HW + 0.95], 0.03, "cont_naranja", "estructura")
def coche_comando(M, X=0.0):
    """Coche comando: radio, mapa y armas; dos escaleras interiores al techo y la torreta."""
    IN = ("chapa_verde", 1.05, "chapa_gris"); caja(M, X, "chapa_verde", IN, [(-3.9, 1.5), (3.9, 1.5)], (), [(0, 2.4, "ventana")], franja="pintura_blanca"); piso_coche(M, X, "chapa_piso", "Coche comando"); [lados_enganche(M, X, s) for s in (-1, 1)]
    techo(M, X, "chapa_antideslizante", huecos=((-6.45, -1.9), (1.9, 6.45))); M.caja(X, -1.4, 2.70, 3.7, 0.04, 1.9, "chapa_gris", False, 0, "techo_losa")
    for s in (-1, 1):
        M.escalera(X + s * 1.94, -HW + 0.16, X + s * 6.45, -0.68, 0, RO, "e" if s > 0 else "o", "metal", n="Escalera del comando", barandas="izq" if s < 0 else "der")
        M.baranda(X + s * 1.9, -0.57, X + s * 6.45, -0.57, RO, alto=0.95, paso=1.2, rodapie=False); M.baranda(X + s * 1.88, -HW + 0.1, X + s * 1.88, -0.57, RO, alto=0.95, paso=0.7, rodapie=False)
        farol_coche(M, X + s * 4.6, 1.0, 28); M.cajon(X + s * 5.2, 1.4, RO, 1.0, 0.9, 1.0); F.caja_militar(M, X + s * 5.95, 2.02, 0, 180, w=1.0, tipo="caja_armas" if s < 0 else "caja_municion")
        for z, r in ((HW + 0.035, 0), (-HW - 0.035, 180)): M.cartel("COMANDO", X + s * 5.75, z, 1.85, r, 1.7, 0.42, "cartel_negro")
    Z.consola(M, X, -1.95, 0, 1.6, 0, 2, "metal_pintado"); M.botin("electronica", X, -1.95, 0.9, 0, (1.4, 0.5, 0.5), arriba=True); M.luz("foco", X, -1.0, 1.8, 10, [0.4, 0.7, 1.0], 4, sigue=1); farol_coche(M, X, 0.9, 24, (1.0, 0.45, 0.3))
    Z.mesa(M, X, 1.45, 0, 1.7, 0.9, 0.86, 0, "madera_oscura"); M.dib("mapa_mundi_1", X, 1.45, 0.868, 0, 1.5, 0.8, "t"); M.botin("escritorio", X, 1.45, 0, 0, (1.6, 0.86, 0.9))
    for u in (-1.8, 1.8): [M.caja(X + u, z * (HW - 0.12), 0.0, 0.1, 2.66, 0.07, "acero_estructura", False, 0, "estructura") for z in (1,)]
    for u, n in ((-2.6, "corcho_1"), (2.55, "mapa_mundi_1")): V.afiche(M, X + u, HW - 0.13, 1.25, 180, n, *((0.9, 0.6) if n[0] == "c" else (1.0, 0.56)))
    M.mueble([Z.B(-0.42, -0.2, 0.86, 0.36, 0.2, 0.26, "verde_militar"), Z.C(-0.3, -0.2, 1.06, 0.02, 0.5, "metal_negro")] + V.s_telefono(0.55, -0.2, 0.868) + V.s_taza(0.3, 0.22, 0.868) + V.s_papel(-0.1, 0.12, 0.872, 2, 12) + V.s_flexo(0.7, 0.2, 0.868, 200), X, 1.45, 0, 0, False, "mueble")
    F.silla_of(M, X - 1.25, 1.35, 0, 80); V.matafuego(M, X - 5.0, HW - 0.1, 0.9, 180); V.reloj(M, X + 1.35, HW - 0.1, 1.95, 180); V.papeles(M, X + 0.4, 0.35, 0, 4, 0.6)
    M.torno(X, 0.0, RO, [[0.85, 0], [0.85, 0.1], [0.4, 0.14], [0.36, 0.75], [0, 0.78]], "chapa_verde", "y", 20, "torreta"); M.bloque(X, 0, RO, 1.0, 1.0, 1.0, tag="torreta", metal=True, a_proposito=True); M.caja(X, 0, RO + 0.75, 0.7, 0.45, 0.8, "chapa_verde", False, 0, "torreta"); M.caja(X, 0.42, RO + 0.7, 1.3, 0.9, 0.05, "chapa_verde", False, 0, "torreta")
    for q in (-0.22, 0.22): M.seg([X + q, RO + 1.05, 0.3], [X + q, RO + 1.9, 2.3], 0.09, "metal_negro", "torreta"); M.seg([X + q, RO + 1.8, 2.1], [X + q, RO + 1.94, 2.42], 0.15, "metal_negro", "torreta")
def locomotora(M, s):
    """Máquina corta y blindada en cada punta (de x 22,5 a 31): cabina contra el tren, capó con rejillas, trompa con faros. No se pisa."""
    X = lambda u: s * (22.5 + u); c, y2 = ("chapa_roja", "pintura_amarilla"); cj = lambda u, z, y, w, h, d, m: M.caja(X(u), z, y, w, h, d, m, False, 0, "loco"); T.bogies(M, X(4.1))
    M.bloque(X(4.25), 0, -0.3, 8.4, 4.2, 2 * HW - 0.1, tag="pared"); cj(4.25, 0, -0.3, 8.4, 0.34, 2 * HW - 0.1, "metal_negro"); cj(1.55, 0, 0.04, 2.8, 3.5, 4.7, c); cj(1.55, 0, 3.54, 3.1, 0.14, 4.9, "metal_pintado"); cj(5.7, 0, 0.04, 5.5, 2.75, 4.3, c); cj(5.7, 0, 2.79, 5.6, 0.1, 4.4, "metal_pintado")
    for z in (-1, 1):
        cj(1.55, z * 2.362, 1.75, 1.7, 1.0, 0.03, "vidrio_oscuro"); cj(4.25, z * (HW - 0.045), 0.0, 8.4, 0.14, 0.03, y2); cj(5.7, z * 2.165, 0.75, 5.3, 0.26, 0.03, y2); [cj(3.7 + k * 0.52, z * 2.165, 1.3, 0.34, 1.15, 0.04, "metal_negro") for k in range(9)]
        M.cartel("EXPRESO 47", X(1.55), z * 2.375, 1.2, 0 if z > 0 else 180, 1.9, 0.42, "cartel_negro"); M.torno(X(8.46), z * 1.45, 1.35, [[0, 0], [0.26, 0], [0.26, 0.1], [0.2, 0.12]], "metal_negro", "x", 16, "loco", **({} if s > 0 else {"dir": [-1, 0, 0]})); cj(8.56, z * 1.45, 1.22, 0.04, 0.3, 0.3, "farol_on")
        M.luz("spot", X(8.9), z * 1.45, 1.4, 160, [1.0, 0.9, 0.7], 14, a=[X(16), 0.6, z * 1.2], cono=60)
    cj(8.47, 0, 0.75, 0.05, 1.2, 1.7, "metal_negro"); M.cartel("47", X(8.51), 0, 2.2, 270 if s > 0 else 90, 0.8, 0.56, "cartel_negro"); [cj(k, 0, 2.89, 0.9, 0.16, 0.9, "metal_negro") for k in (4.6, 6.6)]; cj(8.47, 0, 0.2, 0.06, 0.4, 4.2, "franja_peligro"); cj(3.02, 0, 3.0, 0.04, 0.42, 3.6, "vidrio_oscuro")

# ------------------------------------------------------------------------------------------------ la estación
def estacion(M):
    est = {"t": ("friso_azul", 1.1, "pared_crema"), "z": "azulejo", "o": "ladrillo", "s": ("pared_acento_azul", 1.2, "pared_gris"), "c": ("panel_madera", 1.1, "pared_acento_terracota"), "d": ("madera_oscura", 1.0, "pared_verde"), "g": "pared_gris", "p": ("friso_azul", 1.1, "pared_crema")}
    L = [("Taller de vía", -XE, ZA, -XF, 10, "piso_epoxi", "o"), ("Vestuario", -XE, 10, -XF, ZF, "baldosa_clara", "p"), ("Encomiendas", XF, ZA, XE, 10, "hormigon_pulido", "o"), ("Descanso de maquinistas", XF, 10, XE, ZF, "madera_piso", "p"),
         ("Sala de señales", -40, ZN, -XF, -HW, "vinilico_gris", "s"), ("Tablero", XF, ZN, 40, -HW, "vinilico_gris", "g"), ("Seguridad", -19.5, ZL, -12, ZF, "vinilico_azul", "s"), ("Baños", -12, ZL, -5.5, ZF, "baldosa_damero", "z"), ("Café del andén", -5.5, ZL, 5.5, ZF, "madera_piso", "c"), ("Casa de cambio", 5.5, ZL, 12, ZF, "alfombra_verde", "d"), ("Objetos perdidos", 12, ZL, 19.5, ZF, "madera_piso", "p")]
    for s, n in ((-1, "oeste"), (1, "este")):
        q = lambda a, b: (min(s * a, s * b), max(s * a, s * b)); (a0, a1), (b0, b1) = q(29, 33), q(19.5, 29); L += [("Boletería " + n, a0, ZL, a1, ZF, "baldosa_clara", "t"), ("Molinetes " + n, b0, ZL, b1, 12.5, "baldosa_clara", "t"), ("Escalera " + n, b0, 12.5, b1, 17, "hormigon_piso", "g")]
    P = M.planta_(L, est, ext=("azulejo_verde", 1.2, "azulejo"), cielo="cielorraso"); H = M.H
    for s, n in ((-1, "oeste"), (1, "este")):
        P.abierto("Boletería " + n, "Molinetes " + n); P.abierto("Molinetes " + n); P.puerta(s * 28.1, 12.5, 1.6, "paso", 2.5)
        M.paso(s * XF, 6.4, 2.6, 2.6); M.pv(s * XF, 14.4, 1.2, "metal"); M.pv(s * 38.5, 10, 1.4, "metal"); M.pv(s * XF, -4.6, 1.2, "metal"); M.pv(s * 19.5, 11.5, 1.1, "metal")
    M.pv(-15.75, ZL, 1.4, "metal"); M.pv(-8.75, ZL, 1.3, "madera"); M.paso(-2.6, ZL, 2.2, 2.6); M.paso(2.6, ZL, 2.2, 2.6); M.pv(10.6, ZL, 1.1, "blindada"); M.pv(15.75, ZL, 1.4, "madera"); P.ventana(7.6, ZL, 2.8, "vidrio", 2.3, 1.05); P.ventana(-13.6, ZL, 1.8, "vidrio", 2.2, 1.0); P.ventana(17.9, ZL, 1.8, "ventana", 2.1, 1.0)
    M.pv(-5.5, 15.6, 1.1, "madera"); M.pv(5.5, 15.6, 1.1, "madera"); M.pv(12, 12.2, 1.1, "metal"); M.pv(-12, 15.6, 1.1, "metal")
    P.armar(sin_piso=["Escalera oeste", "Escalera este"], sin_techo=["Escalera oeste", "Escalera este"])
    # la nave: andenes, vía y bóveda
    M.piso(-XF, ZA, XF, ZL, 0, "baldosa_clara", "Andén", losa=0.3); esc = [(-21.0, 1), (-1.1, 1), (18.8, 1)]; c = -XF
    M.piso(-XF, -5.3, XF, -HW, 0, "baldosa_clara", "Andén norte", losa=0.3)
    for x0, _ in esc: M.piso(c, ZN, x0 - 1.8, -5.3, 0, "baldosa_clara", "Andén norte", losa=0.3); c = x0 + 2.2
    M.piso(c, ZN, XF, -5.3, 0, "baldosa_clara", "Andén norte", losa=0.3)
    M.piso(-XF, ZV, XF, ZN, YV, "grava", "Vía 2", losa=0.1); c = -XF
    for x0, _ in esc + [(XF + 1.8, 1)]:                                  # murete del andén y escalerita que sale de la vía
        if x0 - 1.8 - c > 0.1: M.caja((c + x0 - 1.8) / 2, ZN + 0.06, YV, x0 - 1.8 - c, 1.1, 0.12, "hormigon", True, 0, "pared")
        c = x0 + 2.2
        if x0 > XF: break
        M.piso(x0 - 1.8, ZN, x0, -5.3, YV, "hormigon_piso", "Pie de la escalera", losa=0.1); M.escalera(x0, ZN, x0 + 2.2, -5.3, YV, 0, "e", "hormigon", "peldano_hormigon", "hormigon", "izq", n="Salida de la vía", abajo=False, macizo=True)
        M.caja(x0 + 0.2, -5.24, YV, 4.0, 1.1, 0.12, "hormigon", True, 0, "pared"); M.caja(x0 - 1.74, -5.9, YV, 0.12, 1.1, 1.2, "hormigon", True, 0, "pared"); M.baranda(x0 - 1.8, -5.2, x0 + 2.2, -5.2, 0, "baranda_gris"); M.baranda(x0 - 1.84, -5.2, x0 - 1.84, ZN + 0.05, 0, "baranda_gris", paso=1.2)
    M.caidas.append({"rect": [-XF, ZN - 0.3, XF, ZN + 0.35], "y": 0.0})
    for z in (-7.95, -9.55): M.caja(0, z, YV + 0.1, 2 * XE, 0.15, 0.08, "acero_brillo", False, 0, "riel")
    [M.caja(-XE + 0.6 + k * 0.75, -8.75, YV + 0.005, 0.24, 0.09, 2.4, "madera_oscura", False, 0, "durmiente") for k in range(int(2 * XE / 0.75))]
    M.caja(0, 0, YV - 0.1, 2 * XF, 0.1, 2 * HW, "grava", False, 0, "losa"); [M.caja(0, z * (HW + 0.05), YV, 2 * XF, 1.1, 0.1, "hormigon_oscuro", False, 0, "pared") for z in (-1, 1)]
    for z0, z1 in ((ZN + 0.02, 0), (ZA + 0.02, 1)): M.caja(0, z0 + 0.32 if z1 else z0 + 0.32, 0.003, 2 * XF, 0.004, 0.34, "pintura_amarilla", False, 0, "piso_pintado") if z1 else [M.caja((a + b) / 2, z0 + 0.32, 0.003, b - a, 0.004, 0.34, "pintura_amarilla", False, 0, "piso_pintado") for a, b in ((-XF, -22.8), (-18.8, -2.9), (1.1, 17.0), (21.0, XF))]
    M.caja(0, -HW - 0.3, 0.003, 2 * XF, 0.004, 0.3, "pintura_amarilla", False, 0, "piso_pintado")
    # paredes altas: la del fondo de la vía 2, las de las puntas con las bocas del túnel y la de arriba de los locales
    M.pared("h", ZV, -XF, XF, YV, H1 - YV, "hormigon", 0.3, (), ("hormigon_oscuro", 1.5, "azulejo")); M.caja(0, ZV + 0.17, 1.25, 2 * XF, 0.5, 0.03, "friso_azul", False, 0, "franja"); M.pared("h", ZL, -XF, XF, ALTO, H1 - ALTO, "azulejo", 0.26)
    for s in (-1, 1):
        x = s * XF; a, b = ("azulejo", "hormigon_oscuro")
        M.pared("v", x, -HW, ZL, ALTO, H1 - ALTO, "azulejo", 0.26); M.pared("v", x, ZN, -HW, ALTO, H1 - ALTO, "azulejo", 0.26); M.pared("v", x, -HW, ZA, 0, ALTO, "azulejo", 0.26); M.pared("v", x, ZV, ZN, 4.2, H1 - 4.2, "azulejo", 0.26)
        for z in (ZV + 0.12, ZN - 0.12): M.caja(x, z, YV, 0.5, 4.2 - YV, 0.24, "hormigon_claro", True, 0, "pared")
        M.caja(x, (ZV + ZN) / 2, 3.95, 0.5, 0.3, ZN - ZV, "hormigon_claro", False, 0, "pared")
        X0, X1 = sorted((x, s * XE)); M.pared("h", ZV - 0.02, X0, X1, YV, 5.7, "hormigon_oscuro", 0.2); M.pared("h", ZN + 0.02, X0, X1, YV, 5.7, "hormigon_oscuro", 0.2); M.caja((X0 + X1) / 2, -8.75, YV - 0.1, X1 - X0, 0.1, 4.5, "grava", False, 0, "losa"); M.caja((X0 + X1) / 2, -8.75, 4.2, X1 - X0, 0.1, 4.5, "hormigon_oscuro", False, 0, "techo_losa"); M.bloque(s * (XF + 0.2), -8.75, YV, 0.2, 5.6, 4.6, jugador=True)
        for k in range(3): M.aplique(s * (XF + 1.6 + 3.2 * k), ZN - 0.1, 1.6, 180, 9 - 2.5 * k, SODIO, 5)
        senal(M, s * (XF - 0.7), ZN - 0.45, YV, "led_rojo", 90 if s > 0 else 270); M.caja(s * (XF - 0.16), 0, 0, 0.06, 2.85, 4.3, "chapa_corrugada", False, 0, "porton"); M.caja(s * (XF - 0.2), 0, 0.0, 0.05, 0.5, 4.3, "franja_peligro", False, 0, "porton"); M.cartel("PORTÓN DE COCHERA", s * (XF - 0.21), 0, 2.35, 90 if s > 0 else 270, 2.6, 0.32, "cartel_amarillo")
        M.piso(min(s * 31.05, s * XF), -HW, max(s * 31.05, s * XF), HW, 0, "madera_liston", "Cruce de servicio", losa=0.16, m_losa="madera_oscura")      # se pasa de un andén al otro por detrás de la máquina
    M.techo(-XF, ZV, XF, ZL, H1, "hormigon_claro")
    for k in range(-4, 5):                                               # costillas de la bóveda, con su cartela contra cada pared
        x = k * 8.25 if abs(k) < 4 else math.copysign(XF - 0.35, k); M.caja(x, (ZV + ZL) / 2, H1 - 0.42, 0.42, 0.42, ZL - ZV, "hormigon", False, 0, "estructura")
        for z, d in ((ZV + 0.15, 1), (ZL - 0.13, -1)): M.malla([[x + q, y, z + d * w] for q in (-0.2, 0.2) for y, w in ((H1 - 0.4, 0), (H1 - 0.4, 1.7), (H1 - 1.7, 0))], [[0, 1, 2], [5, 4, 3], [0, 2, 5, 3], [2, 1, 4, 5], [0, 3, 4, 1]], "hormigon", "estructura")
    COLX = [s * x for x in (4.125, 12.375, 20.625, 28.4) for s in (-1, 1)]
    for x in COLX: M.caja(x, 6.6, 0, 0.62, 2.5, 0.62, "azulejo_verde", True, 0, "columna"); M.caja(x, 6.6, 2.5, 0.56, H1 - 2.5, 0.56, "hormigon_claro", False, 0, "columna"); M.bloque(x, 6.6, 2.5, 0.56, H1 - 2.5, 0.56, tag="columna"); M.caja(x, 6.6, 0, 0.7, 0.16, 0.7, "metal_negro", False, 0, "columna"); M.caja(x, 6.6, 2.5, 0.7, 0.1, 0.7, "acero_cepillado", False, 0, "columna")
    M.cano([(-32.6, 5.0, 10.1), (32.6, 5.0, 10.1)], 0.2, "caño_rojo"); M.cano([(-32.6, 4.72, 10.14), (32.6, 4.72, 10.14)], 0.12, "caño_gris"); V.bandeja(M, -32.6, -5.9, 32.6, -5.9, 5.05, 0.4)
    # escaleras a los techos (de servicio): una por andén, en punta contraria
    for s in (-1, 1):
        z0, z1 = sorted((s * -HW, s * -(HW + 1.35))); x0, x1 = sorted((s * 7.05, s * 11.6)); M.escalera(x0, z0, x1, z1, 0, RO, "e" if s > 0 else "o", "metal", n="Escalera al techo", barandas="izq")
        a, b = sorted((s * 11.6, s * 13.2)); M.piso(a, z0, b, z1, RO, "rejilla_piso", "Descanso", losa=0.1, m_losa="acero_estructura"); ze = s * -(HW + 1.32); M.baranda(a, ze, b, ze, RO, alto=1.0, paso=1.2); M.baranda(s * 13.17, z0, s * 13.17, z1, RO, alto=1.0, paso=1.2)
        for x in (s * 11.7, s * 13.1): M.seg([x, 0, ze], [x, RO, ze], 0.09, "acero_estructura", "estructura", True); M.bloque(x, ze, 0, 0.1, 2.9, 0.1, tag="columna")
    return H, COLX

def escalera_calle(M, s, n):
    """Del subte (y 0) al estacionamiento (y 7,2): dos tramos de 3,6 m con descanso, en la caja de x 19,5…29 · z 12,5…17."""
    X = lambda a, b: sorted((s * a, s * b)); top = 2 * PISO
    a, b = X(27.3, 28.92); M.piso(a, 12.5, b, 16.92, 0, "hormigon_piso", "Escalera " + n, 0.2); a, b = X(21.55, 27.3); M.piso(min(a, s * 19.58), 14.72, max(b, s * 19.58), 16.92, 0, "hormigon_piso", "Bajo escalera", 0.2); M.piso(a, 12.58, b, 14.72, 0, "hormigon_piso", "Escalera " + n, 0.2)
    a, b = X(21.55, 27.3); M.escalera(a, 12.6, b, 14.72, 0, PISO, "o" if s > 0 else "e", "hormigon", "peldano_hormigon", "hormigon_claro", "der" if s < 0 else "izq", n="Escalera %s 1" % n)
    c, d = X(19.58, 21.55); M.piso(c, 12.58, d, 14.72, 0, "hormigon_piso", "Bajo escalera", 0.2); M.piso(c, 12.58, d, 16.92, PISO, "hormigon_piso", "Descanso " + n, 0.2, "hormigon_claro"); M.baranda(s * 21.58, 14.6, s * 21.58, 14.9, PISO, "baranda_gris", paso=0.3); M.escalera(a, 14.78, b, 16.9, PISO, top, "e" if s > 0 else "o", "hormigon", "peldano_hormigon", "hormigon_claro", "izq" if s > 0 else "der", n="Escalera %s 2" % n, abajo=False)
    a, b = X(27.3, 28.92); M.piso(a, 12.5, b, 16.92, top, "hormigon_piso", "Llegada " + n, 0.2, "hormigon_claro"); M.enganches.append({"rect": [a - 0.2, 12.5, b + 0.2, 17.0], "y": top}); M.enganches.append({"rect": [min(s * 19.5, s * 29), 12.5, max(s * 19.5, s * 29), 17.0], "y": top}); M.baranda(s * 27.27, 12.6, s * 27.27, 14.75, top, "baranda_gris")
    a, b = X(19.5, 29); h = top - ALTO
    for z in (12.5, 17):
        M.pared("h", z, a, b, ALTO, h, "pared_gris", 0.16)
        M.pared("h", z, a, b, top, 2.95, "pared_gris", 0.16, [(s * 28.1, 1.4, 2.2, "puerta", 0)] if z < 13 else [])
    for x in (s * 19.5, s * 29): M.pared("v", x, 12.5, 17, ALTO, h, "pared_gris", 0.16); M.pared("v", x, 12.5, 17, top, 2.95, "pared_gris", 0.16)
    M.caja(s * 24.25, 14.75, top + 2.95, 9.5, 0.2, 4.5, "hormigon", False, 0, "techo_losa"); M.luz("foco", s * 27.0, 14.6, top + 2.6, 34, list(NEU), 7); M.caja(s * 27.0, 14.6, top + 2.9, 1.2, 0.05, 0.3, "panel_luz", False, 0, "luminaria")
    M.cartel("LÍNEA 4 · MERIDIANO", s * 24.6, 12.5 + 0.1, top + 1.9, 0, 2.6, 0.4, "cartel_azul"); M.cartel("ANDENES", s * (19.5 + 0.1), 13.6, PISO + 1.9, 90 if s < 0 else 270, 1.4, 0.36, "cartel_azul")
    a, b = X(19.6, 21.5)
    for x, y in ((s * 19.62, 2.2 + PISO), (s * 28.86, 2.4)): M.aplique(x, 14.75, y, 270 if x < s * 20 * s * s and x * s < 25 and s > 0 or (s < 0 and x < -25) else 90, 30, NEU, 7)
    M.luz("foco", s * 24.4, 14.7, 5.4, 40, list(NEU), 8); M.caja(s * 24.4, 16.9, 5.3, 1.4, 0.12, 0.08, "panel_luz", False, 0, "luminaria")

def vestir_estacion(M, H, COLX):
    r = M.rnd
    # andén principal
    kiosco(M, -16.5, 6.6, 180, "DIARIOS Y REVISTAS"); kiosco(M, 16.5, 6.6, 180, "CAFÉ AL PASO"); M.mueble([Z.T_(0, 0, 0, [[0, 0], [1.25, 0], [1.25, 1.05], [1.32, 1.05], [1.32, 1.1], [0, 1.1]], "madera_noble", lados=18), Z.C(0, 0, 1.1, 0.34, 1.3, "metal_negro"), Z.T_(0, 0, 2.4, [[0, 0], [0.62, 0], [0.62, 0.7], [0, 0.7]], "metal_negro", lados=18), Z.INV(0, 0, 0, 2.3, 1.1, 2.3), Z.INV(0, 0, 1.1, 0.4, 2.0, 0.4)], 0, 6.6, 0, 0, True, "informes")
    for a in range(4): t = a * math.pi / 2; M.dib("reloj_1", math.sin(t) * 0.63, 6.6 + math.cos(t) * 0.63, 2.47, math.degrees(-t), 0.56, 0.56)
    M.cartel("INFORMES", 0, 5.33, 0.62, 180, 1.2, 0.3, "cartel_azul")
    for x in (-24.6, -8.3, 8.3, 24.6): banco(M, x, 6.35, 180); banco(M, x, 6.95, 0)
    for k, x in zip((1, 4, 2, 5), (-30.8, -11.0, 11.0, 30.8)): publicidad(M, x, 5.2 if abs(x) < 20 else 4.6, 90, k)
    for x, z, a in ((-26.2, 3.6, 12), (27.0, 3.7, -160), (-7.4, 8.9, 80), (21.8, 8.8, 10)): pila_valijas(M, x, z, a)
    for x in (-1, 1): F.expendedora(M, x * 30.6, 9.96, 0, 180, "cont_rojo" if x < 0 else "cont_azul"); F.tacho(M, x * 18.9, 9.9); F.tacho(M, x * 5.0, 6.6); V.matafuego(M, x * 12.0, ZL - 0.13, 1.0, 180); M.barrera(x * 19.6, 3.6, 0, 0, 2.0, "hormigon_claro"); M.bolsas(x * 5.2, 4.4, 0, 1.8, 0.95, 0)
    M.palet(-21.6, 3.7, 0, 1.0, 5); M.palet(23.2, 4.7, 0, 1.0, -8, "arpillera"); V.zorra(M, 13.9, 4.2, 0, 60); V.cono(M, 30.4, 3.2); V.cono(M, -30.2, 3.3)
    for x in (-24.6, 0, 24.6): cartel_colgado(M, "MERIDIANO", x, 4.4, 3.55, 3.4, "LÍNEA 4 · ANDÉN 1")
    for x, t in ((-14.4, "SALIDA A ESTACIONAMIENTO"), (14.4, "SALIDA A ESTACIONAMIENTO")): cartel_colgado(M, t, x, 8.2, 3.5, 2.8, "", "cartel_verde", "x")
    for k, x in ((0, -10.4), (2, 13.4)): V.afiche(M, x, ZL - 0.135, 1.0, 180, "poster_%d" % (k + 2), None, None)
    M.cartel("LÍNEA 4", 0, ZL - 0.14, 2.86, 180, 2.4, 0.3, "cartel_azul"); M.cartel("CAFÉ DEL ANDÉN", 0, ZL - 0.14, 3.3, 180, 3.4, 0.46, "cartel_ambar"); M.cartel("CAMBIO · EXCHANGE", 7.6, ZL - 0.14, 2.62, 180, 2.6, 0.32, "cartel_verde"); M.cartel("OBJETOS PERDIDOS", 15.75, ZL - 0.14, 2.62, 180, 2.4, 0.3, "cartel"); M.cartel("SEGURIDAD", -15.75, ZL - 0.14, 2.62, 180, 1.8, 0.3, "cartel_rojo"); M.cartel("BAÑOS", -8.75, ZL - 0.14, 2.62, 180, 1.2, 0.3, "cartel_azul")
    for s, n in ((-1, "BOLETERÍA OESTE"), (1, "BOLETERÍA ESTE")): M.cartel(n, s * 24.25, ZL - 0.14, 3.2, 180, 4.2, 0.44, "cartel_azul"); k = len(M.partes); [molinete(M, s * x, 11.15, 0) for x in (21.4, 23.3, 25.2, 27.1)]; [p.update(a_proposito=True) for p in M.partes[k:]]
    # andén norte y vía
    for x in (-27.5, -9.2, 27.5): banco(M, x, -3.0, 180)
    publicidad(M, -12.2, -4.8, 90, 2); publicidad(M, 18.4, -4.6, 90, 1); V.tubos_gas(M, 22.9 + 2.4, -5.9 + 0.1, 0, 0); M.cajon(-24.3, -3.3, 0, 1.2, 1.1, 1.0, 4); M.cajon(24.3, -3.4, 0, 1.2, 1.1, 1.0, -6); M.cajon(5.2, -5.7, 0, 1.1, 1.1, 1.0, 0); M.cajon(-5.4, -3.2, 0, 1.1, 1.1, 1.0, 10); F.tacho(M, -30.9, -6.0); F.tacho(M, 30.9, -3.0)
    for x in (-18, 18): cartel_colgado(M, "MERIDIANO", x, -4.4, 3.5, 3.0, "ANDÉN 2")
    for k, x in enumerate((-24, -8, 8, 24)): M.cartel("MERIDIANO", x, ZV + 0.19, 1.5, 0, 3.6, 0.5, "cartel_azul"); V.afiche(M, x + 5.2, ZV + 0.155, 1.9, 0, "poster_%d" % (1, 5, 2, 4)[k], None, None); V.afiche(M, x + 6.6, ZV + 0.155, 1.9, 0, "poster_%d" % (10, 3, 6, 1)[k], None, None)
    M.cartel("PROHIBIDO BAJAR A LA VÍA", 9.6, ZN + 0.02, -0.62, 180, 3.0, 0.3, "cartel_rojo"); M.cartel("PROHIBIDO BAJAR A LA VÍA", -12.0, ZN + 0.02, -0.62, 180, 3.0, 0.3, "cartel_rojo")
    # luces de la nave
    for x in (-28.4, -20.6, -12.4, -4.1, 4.1, 12.4, 20.6, 28.4): riel_luz(M, x + (2.0 if x < 0 else -2.0), 4.2, 4.5, 2.6, 92, FRIA, abs(x) not in (12.4,) or x < 0); riel_luz(M, x + (2.0 if x < 0 else -2.0), 8.7, 4.5, 2.6, 78, FRIA, abs(x) != 20.6 or x > 0)
    for x in (-26, -13, 0, 13, 26): riel_luz(M, x, -4.4, 4.6, 2.6, 78, FRIA, x != 13)
    for x in (-22, -7.5, 7.5, 22): riel_luz(M, x, -8.75, 4.8, 2.2, 60, TIBIA)
    for x in (-15, 15): M.luz("foco", x, 0, 5.2, 34, list(TIBIA), 8); M.caja(x, 0, 5.24, 0.5, 0.04, 0.5, "panel_luz", False, 0, "luminaria")
    # ---- cuartos de las puntas
    q = H["Taller de vía"]; V.banco_trabajo(M, *q.O(4.6, 0.7)[:4], w=2.4); V.autoelevador(M, -39.4, 6.7, 0, 100); F.estanteria(M, *q.S(-41.6, 0.5), w=2.6, cosas="cajas"); M.palet(-35.0, 3.6, 0, 1.0, 0); V.tubos_gas(M, -42.6, 8.0, 0, 270); Z.tableros(M, *q.N(-41.4, 0.6)[:3], 3, 0, 0.8); F.caja_militar(M, *q.S(-35.0, 0.58)[:3], 180, tipo="herramientas", m="cont_naranja"); [M.tubo_luz(x, 6.2, 2.94, 1.7, "x", 52, NEU) for x in (-40.8, -35.8)]; V.escalera_tijera(M, -36.0, 9.4, 0, 0)
    q = H["Vestuario"]; F.casilleros(M, *q.O(12.2, 0.5), n=8, m="locker_azul"); F.casilleros(M, *q.S(-39.6, 0.5), n=8, m="locker_azul"); V.banqueta(M, -40.4, 14.0, 0, 0, 2.4); F.lavatorio(M, *q.N(-35.2, 0.48), w=1.2); F.inodoro(M, *q.S(-34.0, 0.68)); [F.panel_techo(M, x, 13.7, ALTO, 44, NEU) for x in (-41, -36)]; V.perchero(M, -42.8, 10.7 + 0.2); F.lavarropas(M, *q.S(-35.6, 0.62)[:4])
    q = H["Encomiendas"]; F.estanteria(M, 38.6, 5.0, 0, 90, w=3.4, d=0.9, doble=True); F.estanteria(M, *q.E(6.2, 0.5), w=4.4); F.cajas(M, 34.4, 3.4, 0, 0, 5); F.cajas(M, 41.8, 3.3, 0, 20, 4); V.zorra(M, 35.6, 8.6, 0, 100); F.escritorio(M, *q.S(41.0, 0.75)[:3], 180, 1.6, 0.75, "madera_clara", 1); [M.tubo_luz(x, 6.2, 2.94, 1.7, "x", 52, NEU) for x in (35.8, 40.8)]; pila_valijas(M, 36.3, 3.2, 0)
    q = H["Descanso de maquinistas"]; F.sofa(M, *q.E(13.4, 0.92), w=2.2, m="cuero"); F.mesa_ratona(M, 41.0, 13.4, 0, 90); F.mueble_tv(M, *q.S(39.6, 0.45)[:4], on=True); F.mesa_comer(M, 36.4, 14.2, 0, 0, 1.6, 0.9, "madera_clara", 4); F.mesada(M, *q.N(35.4 + 0.2, 0.62), w=2.4, m="madera_blanca"); F.heladera(M, *q.N(41.6, 0.7)); F.casilleros(M, *q.S(35.2, 0.5), n=3, m="locker_rojo"); [F.colgante(M, x, 14.0, ALTO, 44, TIBIA, 0.6, 0.6) for x in (36.4, 41.0)]; V.reloj(M, 38.4, ZF - 0.085, 1.9, 180)
    q = H["Sala de señales"]; Z.consola(M, -36.4, -5.5, 0, 3.0, 0, 4, "metal_pintado"); M.botin("electronica", -36.4, -5.5, 0.9, 0, (2.4, 0.5, 0.5), arriba=True); F.pantalla_pared(M, *q.pN(-36.4, 1.35), 3.0, 1.1, "pantalla_verde", 20, "pan_datos_1"); F.silla_of(M, -36.4, -4.5, 0, 180); F.archivador(M, *q.S(-39.0, 0.62), n=2); F.panel_techo(M, -36.5, -4.4, ALTO, 40, NEU)
    q = H["Tablero"]; Z.tableros(M, *q.E(-4.5, 0.6)[:3], 4, 90, 0.8); V.ups(M, *q.N(36.0, 0.8)[:4]); F.caja_militar(M, *q.S(36.4, 0.58)[:3], 180, tipo="herramientas", m="cont_naranja"); F.panel_techo(M, 36.5, -4.4, ALTO, 36, FRI)
    # ---- locales
    q = H["Seguridad"]; F.escritorio(M, -15.6, 13.6, 0, 0, 2.2, 0.85, "gris_oscuro", 3); F.pantalla_pared(M, *q.pS(-15.7, 1.25), 3.2, 1.2, "pantalla_verde", 22, "pan_camaras_1"); F.casilleros(M, *q.O(16.2, 0.5), n=4, m="locker_azul"); F.caja_fuerte(M, *q.S(-12.6, 0.68)[:4], w=0.8, h=1.1); F.estanteria(M, *q.O(13.2, 0.5), w=1.8, tipo="caja_armas", m="verde_militar"); F.panel_techo(M, -17.4, 13.8, ALTO, 40, NEU); F.panel_techo(M, -13.8, 13.8, ALTO, 40, NEU); V.camara(M, -19.4, 10.75, 2.7, 270)
    q = H["Baños"]
    for k in range(3): x = -11.3 + 1.35 * k; F.inodoro(M, *q.S(x + 0.1, 0.68)); (M.caja(x + 0.78, ZF - 0.85, 0.15, 0.05, 1.9, 1.5, "mampara", True, 0, "tabique") if k < 3 else None)
    F.lavatorio(M, *q.N(-11.0, 0.48), w=1.4); F.lavatorio(M, *q.N(-6.4, 0.48), w=1.2); V.carro_limpieza(M, -6.3, 14.0, 0, 90); F.panel_techo(M, -8.8, 12.4, ALTO, 34, NEU); F.panel_techo(M, -8.8, 15.6, ALTO, 28, NEU, on=True)
    q = H["Café del andén"]; F.barra_bar(M, 0, 14.6, 0, 180, 5.0, "madera_oscura"); F.botellero(M, *q.S(0, 0.42), w=3.4); import recetas as RC
    [RC._mesita_cafe(M, x, z, 0, a) for x, z, a in ((-4.1, 12.7, 20), (4.1, 12.7, 200), (0.0, 12.1, 90))]; [F.colgante(M, x, 13.4, ALTO, 40, TIBIA, 0.5, 0.7) for x in (-3.4, 0, 3.4)]; V.afiche(M, -5.5 + 0.085, 13.2, 1.1, 270, "poster_4"); V.afiche(M, 5.5 - 0.085, 13.2, 1.1, 90, "poster_5"); F.heladera(M, *q.S(-3.6 - 0.4, 0.7)); F.mesada(M, *q.S(3.6 + 0.1, 0.62), w=1.8, pileta=True, alacena=False); F.registradora(M, 1.6, 14.45, 1.12, 180)
    q = H["Casa de cambio"]; M.caja(7.4, 12.6, 0, 3.6, 1.05, 0.5, "madera_noble", True, 0, "mostrador"); M.caja(7.4, 12.6, 1.05, 3.7, 0.05, 0.6, "marmol_negro", False, 0, "mostrador"); M.caja(7.4, 12.6, 1.1, 3.6, 0.95, 0.04, "vidrio_ext", True, 0, "vidrio")
    [F.registradora(M, x, 12.75, 1.1, 180) for x in (6.5, 8.3)]; F.caja_fuerte(M, *q.S(6.6, 0.68), w=1.1, h=1.5); F.caja_fuerte(M, *q.S(8.4, 0.68), w=1.1, h=1.5); F.escritorio(M, *q.E(15.0, 0.75)[:3], 90, 1.6, 0.75, "madera_oscura", 1); F.silla_of(M, 6.6, 13.6, 0, 0); F.panel_techo(M, 8.6, 11.6, ALTO, 30, CAL); F.panel_techo(M, 8.6, 15.0, ALTO, 34, CAL); F.pantalla_pared(M, *q.pO(13.9, 1.4), 1.4, 0.8, "pantalla_on", 12, "pan_datos_1")
    q = H["Objetos perdidos"]; F.estanteria(M, *q.S(14.2, 0.5), w=3.2, cosas="cajas", tipo="valija"); F.estanteria(M, *q.S(17.8, 0.5), w=2.6, cosas="cajas"); F.estanteria(M, *q.E(14.6, 0.5), w=2.4); M.caja(17.0, 13.0, 0, 3.0, 1.0, 0.6, "madera_noble", True, 0, "mostrador"); M.caja(17.0, 13.0, 1.0, 3.1, 0.05, 0.7, "madera_oscura", False, 0, "mostrador"); F.valija(M, 16.4, 13.0, 1.05, 10); V.bici(M, 13.0 - 0.3, 14.9, 0, 90); V.valija_abierta(M, 14.6, 14.9, 0, 20, que="ropa"); F.panel_techo(M, 14.0, 12.4, ALTO, 34, CAL); F.panel_techo(M, 17.4, 14.8, ALTO, 34, CAL)
    # ---- boleterías
    for s, n in ((-1, "oeste"), (1, "este")):
        q = H["Boletería " + n]; w = (q.O if s < 0 else q.E); V.cajero(M, *w(11.6, 0.6)[:4]); V.cajero(M, *w(12.6, 0.6)[:4]); F.escritorio(M, *q.S(s * 31.0, 0.75)[:3], 180, 1.8, 0.75, "madera_noble", 1); M.cartel("BOLETOS", s * 31.0, ZF - 0.1, 2.1, 180, 1.8, 0.34, "cartel_ambar"); F.planta(M, s * 29.6, 16.9, 0, 1.5, "ficus"); V.reloj(M, s * 31.0, ZL + 0.14, 2.2, 0); F.panel_techo(M, s * 31, 12.4, ALTO, 34, NEU); F.panel_techo(M, s * 31, 15.6, ALTO, 34, NEU); [F.panel_techo(M, s * x, 11.5, ALTO, 34, NEU) for x in (21.6, 26.0)]
        V.catre(M, s * 24.6, 16.0, 0, 90) if s < 0 else F.cajas(M, 23.4, 16.2, 0, 90, 4)

def subte():
    M = Modulo("m_subte", "ESTACIÓN MERIDIANO", [-44, -12, 88, 30], "sector", 47, "estación de subte"); M.alto = 2.9; M.cielos = {"Taller de vía": "hormigon", "Encomiendas": "hormigon", "Tablero": "hormigon"}
    H, COLX = estacion(M); [escalera_calle(M, s, n) for s, n in ((-1, "oeste"), (1, "este"))]
    M.rnd = random.Random(17); coche_carga(M, -15, -1); coche_comando(M); coche_carga(M, 15, 1); [locomotora(M, s) for s in (-1, 1)]; vestir_estacion(M, H, COLX)
    A = M.ambiente
    for n, a, b in (("Andén oeste", -XF, -11), ("Andén central", -11, 11), ("Andén este", 11, XF)): A(n, a, ZA, b, ZL, 0, alto=H1, cupo=8); M.zona_(n + " a", a, ZA, (a + b) / 2, ZL, -0.4, 6.0); M.zona_(n + " b", (a + b) / 2, ZA, b, ZL, -0.4, 6.0)
    for n, a, b in (("Andén norte oeste", -XF, -11), ("Andén norte central", -11, 11), ("Andén norte este", 11, XF)): A(n, a, ZN, b, -HW, 0, alto=H1, cupo=5); M.zona_(n, a, ZV - 0.2, b, -HW, YV - 0.3, 6.0)
    A("Vía 2", -XF, ZV, XF, ZN, YV, alto=H1 - YV, cupo=6)
    for n, x in (("Vagón de carga oeste", -15), ("Coche comando", 0), ("Vagón de carga este", 15)): A(n, x - 7.5, -HW, x + 7.5, HW, 0, alto=2.7, cupo=6); A("Techo · " + n, x - 7.4, -HW, x + 7.4, HW, RO, alto=2.6, cupo=4); M.zona_(n, x - 7.5, -HW, x + 7.5, HW, YV - 0.3, 6.0)
    for s, n in ((-1, "oeste"), (1, "este")): a, b = sorted((s * 22.5, s * XF)); M.zona_("Máquina " + n, a, -HW, b, HW, YV - 0.3, 6.0); a, b = sorted((s * XF, s * XE)); M.zona_("Túnel " + n, a, ZV - 0.2, b, ZN, YV - 0.3, 4.6)
    for n in ("Taller de vía", "Vestuario", "Encomiendas", "Descanso de maquinistas", "Sala de señales", "Tablero", "Seguridad", "Baños", "Casa de cambio", "Objetos perdidos", "Boletería oeste", "Boletería este", "Molinetes oeste", "Molinetes este"): M.rep(n)
    M.rep("Café del andén")
    for s, n in ((-1, "oeste"), (1, "este")): a, b = sorted((s * 19.5, s * 29)); M.zona_("Escalera " + n, a, 12.5, b, 17, -0.4, 2 * PISO + 0.15)
    M.portales = [(-28.1, 2 * PISO, 12.5), (28.1, 2 * PISO, 12.5)]
    M.equipo("A", 90, 0, [(-41.8, 6.0), (-37.0, 8.4), (-36.6, 5.4), (-34.6, 6.4), (-38.4, 12.2), (-36.4, 15.6)]); M.equipo("B", 270, 0, [(41.0, 8.0), (36.9, 6.6), (34.6, 6.4), (36.6, 9.0), (38.4, 12.2), (39.4, 15.6)])
    M.objetivo("0", "Vagón oeste", -21.6, -HW, -8.4, HW, 0); M.objetivo("1", "Coche comando", -6.8, -HW, 6.8, HW, 0); M.objetivo("2", "Vagón este", 8.4, -HW, 21.6, HW, 0); M.objetivo("3", "Café del andén", -5.5, ZL, 5.5, ZF, 0); M.objetivo("4", "Andén norte", -8, ZN, 8, -HW, 0)
    M.bomba("A", 0.0, 0.55, 0); M.bomba("B", 14.0, 11.8, 0); M.aparicion((-30, 8.5, 0), (30, 8.5, 0), (-17, 14.8, 0), (17.8, 11.6, 0), (-29, -4.6, 0), (29, -4.6, 0), (0, 11.2, 0), (-10.0, 13.6, 0), (10.6, 13.4, 0), (-3, 9.4, 0), (3, 9.4, 0), (-37, -3.6, 0), (34.2, -3.6, 0), (-19.5, 0.6, 0), (19.5, 0.6, 0))
    f = M.foto; f("portada", [-31.5, 2.0, 8.8], [-8, 1.6, 1.5], 20); f("anden", [9.5, 1.7, 9.2], [-14, 1.8, 1.0], 20); f("via", [-30, 1.7, -4.2], [-6, 0.2, -9.6], 20); f("techos", [-21.0, 4.6, 1.2], [2, 3.4, -0.6], 20); f("comando", [-6.2, 1.7, 1.2], [3, 1.1, -0.8], 16); f("carga", [-9.0, 1.7, 0.8], [-20, 1.1, 0], 16); f("cafe", [-4.9, 1.7, 10.9], [3.4, 1.1, 16.4], 17); f("boleteria", [-32.4, 1.7, 17.0], [-24, 1.4, 10.6], 17); f("escalera", [-28.4, 1.7, 16.4], [-22.0, 3.2, 13.6], 16); f("maquina", [32.6, 1.7, 5.6], [26, 1.6, 0.4], 18)
    M.cerrar(asimetrico=False, rutas_min=3, centro="1", sonido="edificio", salida={"id": "tren", "c": [-1.6, 0, -5.7], "r": 2.0, "mando": [-36.4, 0, -5.5], "via": -8.75, "para": -1.6, "puertas": [0, 1, 1, 1, 1, 1]})      # el tren que pasa (tren_pasa.py): la puerta 0 da al hueco de una escalera
if __name__ == "__main__": subte()
