"""EXPRESO 47 (mapa MODULAR): tren blindado cruzando la nieve al anochecer. Conquista de vagones de punta a punta.
Cada tipo de vagón es simétrico (de una punta a la otra) y se hornea UNA vez; el tren se arma repitiéndolos (5, 7, 9 u 11 vagones), así pesa siempre lo mismo.
Caminos: por ADENTRO (y 0), por el TECHO (y 3) y en las plataformas abiertas los dos se cruzan (escaleras a los techos).
  B base (coche dormitorio) · F plataforma abierta con escaleras · C vagón de carga · T cisterna · X coche comando (el del medio, con torreta)
Uso: python3 tren.py  → mapa_5/7/9/11.json (mapa.json = 7) y tren_horneado.json (el de 11, con una zona por tipo). Validar: python3 validar.py <ruta>"""
import json, math, os, random, sys
from kit import Mapa, RAIZ
import piezas as Z
PASO, LV, HW, RO = 15.0, 6.9, 2.15, 3.0          # paso entre vagones, media caja, medio ancho, altura del techo caminable
TRENES = {5: "BFXFB", 7: "BFCXCFB", 9: "BFCFXFCFB", 11: "BFTFCXCFTFB"}
PZ, PW = 0.75, 1.25                              # puertas de punta: corridas al sur (del lado norte van las escaleras)
NOMBRES = {"B": "Coche dormitorio", "F": "Plataforma", "C": "Vagón de carga", "T": "Cisterna", "X": "Coche comando"}

def bogies(M, X):
    for s in (-1, 1):
        bx = X + s * 4.9
        M.caja(bx, 0, -0.92, 2.6, 0.3, 2.0, "metal_negro", False, 0, "bajo")
        for w in (-0.95, 0.95):
            for z in (-0.78, 0.78): M.torno(bx + w, z - 0.07, -0.78, [[0, 0], [0.46, 0], [0.46, 0.09], [0.5, 0.1], [0.5, 0.14], [0, 0.14]], "acero_estructura", "z", 18, "bajo")
        for z in (-1.02, 1.02): M.caja(bx, z, -0.95, 2.9, 0.22, 0.1, "metal_negro", False, 0, "bajo")
        for z in (-0.95, 0.95): M.torno(X + s * 7.05, z, -0.3, [[0.06, 0], [0.06, 0.3], [0.2, 0.31], [0.2, 0.36], [0, 0.38]], "acero_estructura", "y", 14, "bajo", dir=[s, 0, 0])
    M.caja(X, 0, -0.62, 13.8, 0.36, 2.2, "metal_negro", False, 0, "bajo"); M.caja(X, 1.0, -0.95, 3.4, 0.6, 0.6, "metal_negro", False, 0, "bajo"); M.caja(X, -1.0, -0.95, 3.0, 0.6, 0.6, "acero_estructura", False, 0, "bajo")
    M.seg([X - 7.5, -0.45, 0], [X + 7.5, -0.45, 0], 0.16, "acero_estructura", "bajo")

def enganches(M, X, lados=(-1, 1)):
    """Plataforma de enganche de cada punta (0,6 m por lado) con baranda a los costados."""
    for s in lados:
        M.piso(X + s * LV, -HW, X + s * 7.5, HW, 0, "chapa_antideslizante", "Enganche", losa=0.12, m_losa="acero_estructura")
        for z in (-HW + 0.03, HW - 0.03): M.baranda(X + s * LV, z, X + s * 7.5, z, 0, "baranda", paso=0.6)

def nieve(M, x, z, y, w, d, h=0.09):
    """Nieve arrimada a la baranda (nunca una mancha suelta en el medio del paso)."""
    if abs(z) < 0.95: return
    d = min(d, 0.5); Z.monticulo(M, x, math.copysign(HW - 0.08 - d * 0.42, z), y, w * 1.25, d, h * 0.9, "nieve")

def caja_vagon(M, X, m_ext, m_int, zoc="zocalo", vent=(), porton=False, puertas=(-1, 1), techo=True, franja=None):
    """Caja cerrada: costados con ventanas, puntas con puerta, techo caminable con baranda baja."""
    for z, nn in ((-HW + 0.07, "n"), (HW - 0.07, "s")):
        hu = [(X + v, w, 2.05, t, 1.02) for (v, w, t) in vent] + ([(X, 2.6, 2.3, "ventana", 0.92)] if porton else [])
        M.pared("h", z, X - LV, X + LV, 0, 2.72, m_ext if nn == "n" else m_int, 0.14, hu, m_int if nn == "n" else m_ext, None)
    for s in (-1, 1):
        a, b = (m_ext, m_int) if s < 0 else (m_int, m_ext)
        M.pared("v", X + s * (LV - 0.07), -HW + 0.14, HW - 0.14, 0, 2.72, a, 0.14, [(PZ, PW, 2.15, "puerta")] if s in puertas else [], b, None)
    for k in range(-6, 7):
        if abs(k) % 2 == 0:
            for z in (-HW - 0.012, HW + 0.012): M.caja(X + k * 1.13, z, 0, 0.09, 2.72, 0.05, m_ext, False, 0, "vagon")
    if franja:
        for z in (-HW - 0.008, HW + 0.008): M.caja(X, z, 0.62, LV * 2, 0.16, 0.012, franja, False, 0, "vagon")

def techo_piso(M, X, m="chapa_antideslizante", huecos=(), x0=-7.5, x1=7.5, baran=True):
    """Techo caminable de punta a punta (tapa también el enganche). huecos: tramos x en los que la franja norte (z < −0,5) está abierta (escaleras de adentro)."""
    if not huecos: M.piso(X + x0, -HW, X + x1, HW, RO, m, "Techo", losa=0.26, m_losa="metal_pintado")
    else:
        M.piso(X + x0, -0.5, X + x1, HW, RO, m, "Techo", losa=0.26, m_losa="metal_pintado"); c = x0
        for (a, b) in huecos:
            if a - c > 0.05: M.piso(X + c, -HW, X + a, -0.5, RO, m, "Techo", losa=0.26, m_losa="metal_pintado")
            c = b
        if x1 - c > 0.05: M.piso(X + c, -HW, X + x1, -0.5, RO, m, "Techo", losa=0.26, m_losa="metal_pintado")
    if baran:
        for z in (-HW + 0.03, HW - 0.03): M.baranda(X + x0, z, X + x1, z, RO, "baranda", alto=0.95, paso=1.875, rodapie=False)

def lampara(M, x, z, y=2.66, e=34, c=(1.0, 0.76, 0.46), r=6):
    M.caja(x, z, y, 0.34, 0.05, 0.16, "metal_negro", False, 0, "luminaria"); M.P("sph", x, z, y - 0.09, 0.28, 0.12, 0.14, "farol_on", False, 0, "luminaria"); M.luz("foco", x, z, y - 0.14, e, list(c), r)

def vagon_B(M, X, s, eq):
    """Base: coche dormitorio. s = lado interior (hacia el tren)."""
    col = "chapa_roja" if eq == "A" else "chapa_azul"; IN = ("madera_noble", 1.05, "chapa_crema")
    caja_vagon(M, X, col, IN, vent=[(-4.6, 1.5, "vidrio"), (-1.6, 1.5, "vidrio"), (1.6, 1.5, "vidrio"), (4.6, 1.5, "vidrio")], puertas=(s,), franja="pintura_amarilla")
    M.piso(X - LV, -HW, X + LV, HW, 0, "madera_piso", NOMBRES["B"], losa=0.2, m_losa="metal_negro"); enganches(M, X, (s,)); techo_piso(M, X, "chapa_gris", x0=-7.5 if s < 0 else -LV, x1=7.5 if s > 0 else LV); bogies(M, X)
    M.baranda(X - s * (LV - 0.03), -HW + 0.03, X - s * (LV - 0.03), HW - 0.03, RO, alto=0.95, rodapie=False); M.caja(X, 0, 2.70, 13.6, 0.04, 4.0, "madera_noble", False, 0, "techo_losa")
    for k in (-5.4, -2.9, -0.4):
        x = X + s * k
        M.mueble([Z.B(0, 0, 0.28, 1.95, 0.05, 0.82, "madera_oscura"), Z.B(0, 0, 0.33, 1.9, 0.14, 0.78, "tela_roja" if eq == "A" else "tela_azul"), Z.B(-0.72, 0, 0.46, 0.38, 0.1, 0.6, "sabana"), Z.B(0, 0, 1.42, 1.95, 0.05, 0.82, "madera_oscura"), Z.B(0, 0, 1.47, 1.9, 0.14, 0.78, "tela_roja" if eq == "A" else "tela_azul"), Z.B(-0.72, 0, 1.6, 0.38, 0.1, 0.6, "sabana"), Z.INV(0, 0, 0, 1.95, 1.75, 0.82)] +
                 [Z.B(a * 0.95, b * 0.38, 0, 0.06, 2.0, 0.06, "metal_negro") for a in (-1, 1) for b in (-1, 1)], x, -1.58, 0, 0, False, "cucheta")
    M.mueble([Z.B((k - 1.5) * 0.42, 0, 0, 0.41, 1.85, 0.46, "chapa_verde") for k in range(4)] + [Z.B((k - 1.5) * 0.42 + 0.12, 0.24, 0.95, 0.03, 0.12, 0.03, "acero_brillo") for k in range(4)] + [Z.INV(0, 0, 0, 1.7, 1.85, 0.48)], X + s * 2.1, -1.75, 0, 0, False, "armario")
    M.modelo("wooden_military_crate", X - s * 5.9, 1.65, 0, 0); M.modelo("wooden_military_crate", X - s * 5.9, 1.65, 0.465, 6, solid=True); M.cajon(X + s * 4.0, -1.5, 0, 1.1, 1.1, 0.9)
    for k in (-4.6, 0, 4.6): lampara(M, X + k, 0.5)
    M.cartel(("EXPRESO 47 · COLA" if eq == "B" else "EXPRESO 47 · MÁQUINA"), X, -HW - 0.03, 2.22, 180, 5.0, 0.4, "cartel_negro"); M.cartel(("EXPRESO 47 · COLA" if eq == "B" else "EXPRESO 47 · MÁQUINA"), X, HW + 0.03, 2.22, 0, 5.0, 0.4, "cartel_negro")
    M.modelo("exterior_aircon_unit", X - s * 3.2, -0.7, RO, 0, cubierta=True); M.cajon(X + s * 1.2, 0.95, RO, 1.0, 0.9, 0.9)
    for (a, b, w, d) in ((-5, -1.3, 2.2, 0.9), (2.8, -1.4, 2.6, 0.8), (4.6, 1.5, 2.0, 0.6), (-1.5, 1.6, 2.4, 0.5)): nieve(M, X + a, b, RO, w, d)

def vagon_F(M, X):
    """Plataforma abierta: dos escaleras que suben a los techos vecinos y parapetos en el medio."""
    M.piso(X - LV, -HW, X + LV, HW, 0, "madera_piso", NOMBRES["F"], losa=0.22, m_losa="acero_estructura"); enganches(M, X); bogies(M, X)
    for s in (-1, 1):
        M.escalera(X + s * 2.78, -HW + 0.02, X + s * 7.5, -0.6, 0, RO, "e" if s > 0 else "o", "metal", n="Escalera al techo", barandas="ambas")
        M.baranda(X + s * 2.9 if False else X, HW - 0.03, X + s * LV, HW - 0.03, 0); M.baranda(X, -HW + 0.03, X + s * 2.78, -HW + 0.03, 0)
        M.farola(X + s * 6.7, HW - 0.12, 0, 2.7, (-0.5 * s, 0), 60, (1.0, 0.74, 0.42), 9)
        M.bolsas(X + s * 2.0, 1.45, 0, 1.2, 0.95, 90); M.baranda(X + s * 7.46, -0.58, X + s * 7.46, HW - 0.03, RO, alto=0.95, paso=0.9); M.viga([X + s * 7.4, RO - 0.3, -0.6], [X + s * 7.4, RO - 0.3, HW], 0.2, 0.12, 'acero_estructura'); M.seg([X + s * 7.4, 0, HW - 0.1], [X + s * 7.4, RO - 0.1, HW - 0.1], 0.1, 'acero_estructura', 'estructura', True); M.bloque(X + s * 7.4, HW - 0.1, 0, 0.12, 2.8, 0.12, tag='columna'); M.caja(X, s * (HW + 0.02), -0.3, 14.6, 0.24, 0.05, "pintura_amarilla", False, 0, "vagon")
        M.modelo("Barrel_0%d" % (1 if s < 0 else 2), X + s * 4.0, 1.75, 0, 40, col="cyl", cubierta=True)
    M.cajon(X, -1.35, 0, 1.3, 1.1, 1.2); M.cajon(X, -1.35, 1.1, 1.1, 0.8, 1.0)
    for (a, b, w, d) in ((-2.2, 1.6, 1.6, 0.5), (2.4, 1.6, 1.5, 0.5), (4.6, 1.7, 1.8, 0.3), (-4.8, 1.7, 1.9, 0.3), (0, -1.35, 1.0, 0.9)): nieve(M, X + a, b, 0 if a else 1.9, w, d, 0.08)

def vagon_C(M, X):
    """Vagón de carga: portones laterales abiertos en el medio y carga en zigzag."""
    IN = "madera_cajon"
    caja_vagon(M, X, "chapa_oxido", IN, porton=True); M.piso(X - LV, -HW, X + LV, HW, 0, "madera_piso", NOMBRES["C"], losa=0.2, m_losa="metal_negro"); enganches(M, X); techo_piso(M, X, "chapa_antideslizante"); bogies(M, X); M.caja(X, 0, 2.70, 13.6, 0.04, 4.0, "madera_oscura", False, 0, "techo_losa")
    for z in (-HW - 0.05, HW + 0.05):
        M.caja(X + (2.35 if z > 0 else -2.35), z, 0.05, 2.0, 2.4, 0.07, "chapa_verde", False, 0, "vagon"); M.caja(X, z, 2.52, 7.0, 0.08, 0.1, "acero_estructura", False, 0, "vagon")
        for q in (-0.7, 0, 0.7): M.caja(X + (2.35 if z > 0 else -2.35) + q, z + (0.045 if z > 0 else -0.045), 0.05, 0.08, 2.4, 0.03, "chapa_verde", False, 0, "vagon")
    for s in (-1, 1):
        M.palet(X + s * 5.55, -1.4, 0, 1.55, 0); M.cajon(X + s * 3.4, -1.45, 0, 1.2, 1.1, 1.0); M.cajon(X + s * 3.4, -1.45, 1.1, 1.0, 0.85, 0.9); M.cajon(X + s * 3.0, 1.5, 0, 1.2, 1.1, 0.9)
        lampara(M, X + s * 4.6, 0.3); M.modelo("old_military_crate", X + s * 5.7, 1.2, 2.96 + 0.04, 90, cubierta=True) if False else None
        M.cajon(X + s * 3.6, 1.0, RO, 1.0, 0.9, 1.0); M.bolsas(X + s * 1.0, -0.95, RO, 1.6, 0.8, 90)
        M.cartel("CARGA GENERAL", X + s * 4.9, HW + 0.03, 1.9, 0, 2.2, 0.32, "cartel"); M.cartel("CARGA GENERAL", X + s * 4.9, -HW - 0.03, 1.9, 180, 2.2, 0.32, "cartel")
    lampara(M, X, -1.0, 2.66, 26)
    for (a, b, w, d) in ((-5.4, -1.3, 2.0, 0.9), (5.4, -1.3, 2.0, 0.9), (0, 1.5, 2.6, 0.6), (5.5, 1.6, 1.6, 0.4), (-5.5, 1.6, 1.6, 0.4)): nieve(M, X + a, b, RO, w, d)

def vagon_T(M, X):
    """Cisterna: pasillo al costado y pasarela arriba."""
    M.piso(X - LV, -HW, X + LV, HW, 0, "chapa_antideslizante", NOMBRES["T"], losa=0.22, m_losa="acero_estructura"); enganches(M, X); bogies(M, X); zc = -0.88; r = 1.14
    M.torno(X - 5.9, zc, 0.35 + r, [[0, 0], [r * 0.55, 0.05], [r * 0.85, 0.2], [r, 0.5], [r, 11.3], [r * 0.85, 11.6], [r * 0.55, 11.75], [0, 11.8]], "chapa_crema", "x", 28, "tanque"); M.bloque(X, zc, 0, 11.8, 2.6, 2 * r, tag="tanque", metal=True)
    for k in (-4.2, -1.4, 1.4, 4.2): M.torno(X + k - 0.05, zc, 0.35 + r, [[r, 0], [r + 0.03, 0], [r + 0.03, 0.1], [r, 0.1]], "acero_estructura", "x", 28, "tanque"); M.caja(X + k, zc, 0, 0.3, 0.5, 1.9, "acero_estructura", False, 0, "tanque")
    for s in (-1, 1): M.P("cartel", X + s * 2.8, zc + r * 0.985, 1.12, 1.7, 0.5, 0.02, "cartel_rojo", tag="cartel", texto="INFLAMABLE", sub="NO DISPARAR… MUCHO")
    M.piso(X - 7.5, -HW, X + 7.5, -0.4, RO, "rejilla_piso", "Pasarela de la cisterna", losa=0.1, m_losa="acero_estructura")
    for z in (-HW + 0.03, -0.43): M.baranda(X - 7.5, z, X + 7.5, z, RO, alto=0.95, paso=1.875, rodapie=False)
    for s in (-1, 1):
        for k in (6.5, 3.2): M.seg([X + s * k, 0 if k > 6 else 2.5, -HW + 0.1], [X + s * k, RO - 0.1, -HW + 0.1], 0.09, "acero_estructura", "estructura", True); M.seg([X + s * k, 0 if k > 6 else 2.5, -0.5], [X + s * k, RO - 0.1, -0.5], 0.09, "acero_estructura", "estructura", True)
        M.bloque(X + s * 6.5, -HW + 0.1, 0, 0.12, 2.8, 0.12, tag="columna"); M.bloque(X + s * 6.5, -0.5, 0, 0.12, 2.8, 0.12, tag="columna")
        M.cano([[X + s * 2.2, 1.7, zc + r], [X + s * 2.2, 1.7, 0.62], [X + s * 2.2, 0.25, 0.62]], 0.12, "caño_rojo"); M.valvula(X + s * 1.2, zc, RO - 0.45 + 0.0); M.aplique(X + s * 5.6, zc + r + 0.02, 2.05, 0, 14); M.aplique(X + s * 6.5, -0.44, 2.4, 0, 10)
    M.partes = [p for p in M.partes if not (p.get("tag") == "cano" and p["s"] == "seg" and p["a"][1] > 2.5 and abs(p["a"][0] - X) < 7)]
    M.baranda(X - LV, HW - 0.03, X + LV, HW - 0.03, 0)
    for (a, b, w, d) in ((-3.6, zc, 3.0, 0.9), (3.4, zc, 3.4, 0.9), (0, zc, 2.0, 0.7)): nieve(M, X + a, b, 0.35 + 2 * r - 0.02, w, d, 0.12)

def vagon_X(M, X):
    """Coche comando: radio, mapas, armas; dos escaleras al techo y la torreta antiaérea."""
    IN = ("chapa_verde", 1.05, "chapa_gris")
    caja_vagon(M, X, "chapa_verde", IN, vent=[(0, 2.2, "ventana"), (-3.4, 1.0, "ventana"), (3.4, 1.0, "ventana")], franja="pintura_blanca"); M.piso(X - LV, -HW, X + LV, HW, 0, "chapa_piso", NOMBRES["X"], losa=0.2, m_losa="metal_negro"); enganches(M, X); bogies(M, X)
    techo_piso(M, X, "chapa_antideslizante", huecos=((-6.4, -1.96), (1.96, 6.4))); M.caja(X, 0.76, 2.70, 13.6, 0.04, 2.2, "chapa_gris", False, 0, "techo_losa"); M.caja(X, -1.1, 2.70, 3.8, 0.04, 1.4, "chapa_gris", False, 0, "techo_losa")
    for s in (-1, 1):
        M.escalera(X + s * 1.98, -HW + 0.16, X + s * 6.4, -0.55, 0, RO, "e" if s > 0 else "o", "metal", n="Escalera del comando", barandas="izq" if s < 0 else "der")
        M.baranda(X + s * 1.96, -0.47, X + s * 6.4, -0.47, RO, alto=0.95, paso=1.2, rodapie=False); M.baranda(X + s * 1.94, -HW + 0.1, X + s * 1.94, -0.47, RO, alto=0.95, paso=0.7, rodapie=False)
        lampara(M, X + s * 4.4, 0.9); M.cajon(X + s * 3.6, 1.6, 0, 1.2, 1.05, 0.8); M.cajon(X + s * 4.6, 1.2, RO, 1.0, 0.9, 1.0); M.cartel("COMANDO", X + s * 5.3, HW + 0.03, 1.75, 0, 1.9, 0.42, "cartel_negro"); M.cartel("COMANDO", X + s * 5.3, -HW - 0.03, 1.75, 180, 1.9, 0.42, "cartel_negro")
    Z.consola(M, X, -1.58, 0, 1.5, 0, 2, "metal_pintado"); M.luz("foco", X, -0.7, 1.7, 8, [0.4, 0.7, 1.0], 4); lampara(M, X, 0.9, 2.66, 26, (1.0, 0.45, 0.3))
    # torreta: plataforma con sacos y cañón doble
    M.torno(X, 0.0, RO, [[0.85, 0], [0.85, 0.1], [0.4, 0.14], [0.36, 0.75], [0, 0.78]], "chapa_verde", "y", 20, "torreta"); M.bloque(X, 0, RO, 1.0, 1.0, 1.0, tag="torreta", metal=True, a_proposito=True); M.caja(X, 0, RO + 0.75, 0.7, 0.45, 0.8, "chapa_verde", False, 0, "torreta"); M.caja(X, 0.42, RO + 0.7, 1.3, 0.9, 0.05, "chapa_verde", False, 0, "torreta")
    for q in (-0.22, 0.22): M.seg([X + q, RO + 1.05, 0.3], [X + q, RO + 2.0, 2.6], 0.09, "metal_negro", "torreta"); M.seg([X + q, RO + 1.9, 2.36], [X + q, RO + 2.05, 2.72], 0.15, "metal_negro", "torreta")
    for (a, b, w, d) in ((-1.4, 1.5, 1.8, 0.6), (1.5, 1.5, 1.7, 0.6), (6.2, 1.5, 1.6, 0.5), (-6.2, 1.5, 1.6, 0.5)): nieve(M, X + a, b, RO, w, d)

def locomotora(M, X):
    """Locomotora diésel (no se pisa): cabina, capó con rejillas, trompa, faros."""
    bogies(M, X); c, c2 = "chapa_roja", "pintura_amarilla"; M.caja(X, 0, -0.26, 14.6, 0.3, 3.5, "metal_negro", False, 0, "loco"); M.bloque(X, 0, -0.3, 14.8, 4.5, 3.6, tag="pared")
    M.partes.append({"s": "malla", "v": [[X + a, b, z] for z in (-1.35, 1.35) for (a, b) in ((7.2, 0.04), (7.2, 3.0), (-3.4, 3.0), (-3.4, 0.04))], "f": [[3, 2, 1, 0], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6]], "m": c, "solid": False, "tag": "loco"})
    M.caja(X - 4.6, 0, 0.04, 2.5, 3.45, 3.3, c, False, 0, "loco"); M.caja(X - 4.6, 0, 3.49, 2.9, 0.12, 3.6, "metal_pintado", False, 0, "loco"); M.caja(X - 6.5, 0, 0.04, 1.4, 2.2, 2.6, c, False, 0, "loco")
    v_ = [[X - 7.2, -0.85, -1.55], [X - 7.2, 0.95, -1.35], [X - 7.2, 0.95, 1.35], [X - 7.2, -0.85, 1.55], [X - 8.7, -0.9, 0.0], [X - 7.75, 0.9, 0.0]]
    M.partes.append({"s": "malla", "v": v_, "f": [[0, 4, 5, 1], [4, 3, 2, 5], [1, 5, 2]], "m": "acero_estructura", "solid": False, "tag": "loco"})
    for q in (-1, 1):                                                                # franjas de la reja quitanieves
        for k in range(4):
            t0, t1 = k / 4 + 0.03, k / 4 + 0.15; L_ = lambda u, v, w: [a_ + (b_ - a_) * w for a_, b_ in zip(u, v)]; P_ = lambda t, h: [c_ - (0.03 if n_ == 0 else 0) for n_, c_ in enumerate(L_(L_([X - 8.7, -0.9, 0.0], [X - 7.2, -0.85, q * 1.55], t), L_([X - 7.75, 0.9, 0.0], [X - 7.2, 0.95, q * 1.35], t), 0.06 + 0.88 * h))]
            M.partes.append({"s": "malla", "v": [P_(t0, 0), P_(t1, 0), P_(min(t1 + 0.1, 0.98), 1), P_(t0 + 0.1, 1)], "f": [[0, 1, 2, 3], [3, 2, 1, 0]], "m": c2, "solid": False, "tag": "loco"})
        M.seg([X - 7.3, 1.0, q * 0.95], [X - 7.3, 2.2, q * 0.95], 0.045, c2, "loco")
        M.torno(X - 7.2, q * 0.72, 1.72, [[0, 0], [0.24, 0], [0.24, 0.1], [0.2, 0.12]], "metal_negro", "x", 18, "loco")
    M.seg([X - 7.3, 2.2, -0.95], [X - 7.3, 2.2, 0.95], 0.045, c2, "loco"); M.cartel("47", X - 7.225, 0, 1.15, -90 + 180, 0.62, 0.46, "cartel_negro")
    M.caja(X - 6.5, 0, 2.24, 1.5, 0.1, 2.66, "nieve", False, 0, "loco"); M.caja(X - 4.6, 0, 3.6, 2.7, 0.09, 3.3, "nieve", False, 0, "loco")
    for q in (-0.5, 0.5): M.torno(X - 5.2, q, 3.78, [[0.13, 0], [0.05, 0.25], [0.04, 0.6], [0, 0.6]], "oro", "x", 12, "loco")
    for z in (-1, 1):
        M.caja(X, z * 1.76, 0.1, 14.4, 0.12, 0.03, c2, False, 0, "loco"); M.caja(X + 2.0, z * 1.36, 0.9, 10.2, 0.3, 0.02, c2, False, 0, "loco"); M.caja(X - 4.6, z * 1.66, 2.0, 1.7, 0.95, 0.03, "vidrio_oscuro", False, 0, "loco")
        for k in range(12): M.caja(X + 1.0 + k * 0.5, z * 1.365, 1.5, 0.32, 1.1, 0.03, "metal_negro", False, 0, "loco")
        M.baranda(X - 3.2, z * 1.72, X + 7.2, z * 1.72, 0.04, col=False, rodapie=False); M.cartel("EXPRESO 47", X - 4.6, z * 1.69, 1.1, 0 if z > 0 else 180, 1.8, 0.4, "cartel_negro")
        M.P("sph", X - 7.2, z * 0.72, 1.55, 0.2, 0.34, 0.34, "farol_on", False, 0, "loco")
    M.caja(X - 5.87, 0, 2.38, 0.06, 0.82, 2.7, "vidrio_oscuro", False, 0, "loco"); M.luz("spot", X - 8.0, 0, 2.4, 2500, [1.0, 0.9, 0.7], 60, a=[X - 40, -2, 0], cono=50)
    for k in (0.5, 2.6, 4.7): M.torno(X + k, 0, 3.0, [[0.75, 0], [0.75, 0.18], [0.66, 0.2], [0.66, 0.1], [0, 0.1]], "metal_negro", "y", 20, "loco")
    M.torno(X - 1.6, 0, 3.0, [[0.32, 0], [0.32, 0.5], [0.2, 0.52], [0.2, 0.3], [0, 0.3]], "metal_negro", "y", 14, "loco")
    for (a, w) in ((-0.2, 1.6), (6.2, 1.6), (3.6, 1.0)): nieve(M, X + a, 0.7, 3.0, w, 0.9)

def paisaje(M):
    """Baldosa de 120 m que se repite y se mueve (el tren está quieto): nieve, vías, postes, pinos."""
    P = 120.0; per = lambda x, k, f: math.sin(2 * math.pi * k * x / P + f)
    def alt(x, z):
        a = abs(z); b = max(0.0, a - 9.0); return -1.62 + 0.25 * min(1, b / 6) * (per(x, 3, z * 0.2) + per(x, 5, 1 + z * 0.31)) + min(26.0, (b / 15.0) ** 1.7 * (1.3 + 0.5 * per(x, 2, 0.7 + (2 if z > 0 else 0)) + 0.35 * per(x, 4, 2.0 + z * 0.05)))
    for (z0, z1, p) in ((-80, -40, 6), (-40, -14, 3), (-14, -4, 2), (8.5, 16, 2), (16, 42, 3), (42, 80, 6)): Z.terreno(M, -60, z0, 60, z1, p, alt, "nieve", esc="paisaje", s=3)
    for zc in (0.0, 5.0):
        v = [[-60, -1.62, zc - 4 + (0 if zc == 0 else 1.5)], [-60, -1.44, zc - 1.6], [-60, -1.44, zc + 1.6], [-60, -1.62, zc + (3.5 if zc else 3.4)]]; v += [[60, q[1], q[2]] for q in v]
        for k in range(3): M.malla([v[k], v[k + 1], v[k + 5], v[k + 4]], [[0, 1, 2, 3]], "grava" if k == 1 else "nieve", "terreno", esc="paisaje")
        for z in (-0.78, 0.78): M.caja(0, zc + z, -1.4, 120, 0.15, 0.07, "acero_brillo", False, 0, "terreno", esc="paisaje")
        for k in range(150): M.caja(-60 + 0.4 + k * 0.8, zc, -1.45, 0.26, 0.07, 2.5, "madera_oscura", False, 0, "durmiente", esc="paisaje")
    for k in range(3):
        x = -40 + k * 40; y = alt(x, -9.5); M.seg([x, y - 0.3, -9.5], [x, 6.2, -9.5], 0.24, "tronco", "poste", esc="paisaje"); M.caja(x, -9.5, 5.6, 0.12, 0.14, 2.2, "tronco", False, 0, "poste", esc="paisaje"); x2 = x + 40
        for z in (-10.4, -9.5, -8.6): M.seg([x, 5.75, z], [x, 5.95, z], 0.09, "aislador", "poste", esc="paisaje"); Z.cable_colgante(M, [x, 5.95, z], [x2, 5.95, z], 0.9, 0.035, "cable", 10, esc="paisaje")
    r = random.Random(5)
    for k in range(95):
        z = r.choice((-1, 1)) * (r.uniform(13, 30) if k < 55 else r.uniform(30, 66)); x = r.uniform(-59, 59); Z.pino(M, x, z, alt(x, z), r.uniform(5.5, 11.5), esc="paisaje", nevado=True, cerca=abs(z) < 32)
    for k in range(10):
        z = r.choice((-1, 1)) * r.uniform(9.5, 20); x = r.uniform(-56, 56); M.P("glb", x, z, alt(x, z) - 0.3, 2.17, 1.72, 3.12, "", False, r.uniform(0, 360), "roca", modelo="boulder_01", esc=1.7, zona_esc="paisaje"); Z.monticulo(M, x, z, 0, 3.6, 4.2, 0.55, "nieve", "terreno", alt=alt, esc="paisaje")

def armar(n, horneado=False):
    sec = TRENES[n]; L = n * PASO; x0 = -L / 2 + PASO / 2; NR = {}
    M = Mapa("tren", "EXPRESO 47", [math.floor(-L / 2 - 1), -4, math.ceil(L + 2), 8], {"VAG": 0.0, "TEC": RO}, 2.9, ppm=70); zf = []
    ref = {}; sr = TRENES[11]; xr = -11 * PASO / 2 + PASO / 2
    for k, c in enumerate(sr): ref.setdefault(c if c != "B" else ("BA" if k == 0 else "BB"), xr + k * PASO)
    for k, c in enumerate(sec):
        X = x0 + k * PASO; M.rnd = random.Random({"B": 3, "F": 11, "C": 17, "T": 23, "X": 31}[c]); id_ = c if c != "B" else ("BA" if k == 0 else "BB")
        if c == "B": vagon_B(M, X, 1 if k == 0 else -1, "A" if k == 0 else "B")
        else: {"F": vagon_F, "C": vagon_C, "T": vagon_T, "X": vagon_X}[c](M, X)
        nom = NOMBRES[c] + ("" if c == "X" else " %d" % (k + 1)); M.ambiente(nom, X - 7.5 if not (c == "B" and k == 0) else X - LV, -HW, X + 7.5 if not (c == "B" and k > 0) else X + LV, HW, 0, alto=2.7, cupo=6 if c != "T" else 4)
        if c != "F": M.ambiente("Techo · " + nom, X - 6.8, -HW, X + 6.8, HW if c != "T" else -0.4, RO, alto=3, cupo=6 if c != "T" else 4)
        zf.append({"id": "v%d" % k, "malla": id_, "dx": round(X - ref[id_], 3), "rect": [X - 7.5, -2.6, X + 7.5, 2.9], "y0": -1.3, "y1": 6.5, "y": 0.0, "ppm": 70, "n": nom})
        if c != "B": M.objetivo(str(k), nom, X - 6.6, -HW, X + 6.6, HW, 0)
        if c == "F": M.aparicion((X, 0.55 if False else 1.35, 0))
        if c in "CX": M.aparicion((X - 5.4, 0.7, 0), (X + 5.4, 0.7, 0), (X + 2.6 if c == "C" else X + 3.0, 0.3 if c == "C" else 0.8, RO))
    A, B_ = x0, -x0
    M.equipo("A", 90, 0, [(A + d, z) for d, z in ((-3.6, 0.55), (-1.4, 0.7), (0.8, 0.7), (-5.0, 0.3), (2.6, 1.0), (4.9, 1.1), (-2.4, 1.35))]); M.equipo("B", 270, 0, [(B_ - d, z) for d, z in ((-3.6, 0.55), (-1.4, 0.7), (0.8, 0.7), (-5.0, 0.3), (2.6, 1.0), (4.9, 1.1), (-2.4, 1.35))])
    xl = A - PASO; locomotora(M, xl); zf.append({"id": "loco", "malla": "loco", "dx": round(xl - (xr - PASO), 3), "rect": [xl - 8.5, -2.6, xl + 7.5, 2.9], "y0": -1.3, "y1": 6.5, "ppm": 60, "n": "Locomotora", "esc": True})
    M.bloque(A - LV - 0.1, 0, RO, 0.1, 3, 3.8, jugador=True); med = n // 2
    if horneado: paisaje(M)
    zf.append({"id": "paisaje", "malla": "paisaje", "dx": 0, "rect": [-60, -81, 60, 81], "y0": -8, "y1": 40, "ppm": 40, "n": "Nieve", "esc": True, "movil": True})
    ce = sec[med]; M.bomba("A", x0 + (med + 1) * PASO, -0.2 if False else 1.2, 0); M.bomba("B", x0 + (n - 2) * PASO, 1.2, 0)
    M.zonas_fijas = zf
    M.extra = {"centro": str(med), "rutas_min": 2, "jugadores": [4, 12], "vagones": n, "opciones": sorted(TRENES), "conquista_en_linea": True, "cielo": {"hdri": "qwantani_dusk_2_puresky", "fuerza": 1.15, "azimut": 250, "tope": 4.0, "tinte": [1.04, 0.95, 1.0]}, "sol": {"az": 215, "alt": 7, "e": 2.6, "color": [1.0, 0.56, 0.36], "tam": 2.0}, "expo": 0.45, "luz_k": 2.6, "relleno": 0.14,
               "tema": "Tren blindado en la nieve", "lema": "Vagón por vagón: por adentro o por los techos, con el tren en marcha.", "luz_personaje": {"sol": [0.95, 0.86, 0.80], "sombra": [0.46, 0.50, 0.64]}, "sonido": "tren", "nieve": True, "marcha": {"vel": 17.0, "largo": 120.0}}
    return M

if __name__ == "__main__":
    for n in TRENES: armar(n).guardar("mapa_%d.json" % n)
    d = os.path.join(RAIZ, "assets", "mapas", "tren"); open(os.path.join(d, "mapa.json"), "w").write(open(os.path.join(d, "mapa_7.json")).read())
    M = armar(11, True); vis = {}; 
    for z in M.zonas_fijas: vis.setdefault(z["malla"], dict(z, id=z["malla"]))
    M.zonas_fijas = list(vis.values()); M.extra["solo_zonas"] = True; x0 = -5 * PASO
    M.foto("portada", [x0 - 27.5, 1.15, 6.6], [x0 - 12, 2.0, -0.6], 25); M.foto("plataforma", [x0 + PASO - 6.6, 1.75, 1.3], [x0 + PASO + 4, 1.6, -0.6], 15); M.foto("techo", [x0 + 4 * PASO - 5.5, 4.9, 0.8], [x0 + 5.4 * PASO, 3.6, 0], 17); M.foto("comando", [x0 + 5 * PASO - 5.9, 1.7, 1.2], [x0 + 5 * PASO + 2, 1.2, -0.6], 14)
    M.foto("carga", [x0 + 4 * PASO - 6.2, 1.7, 0.9], [x0 + 4 * PASO + 3, 1.1, -0.2], 14); M.foto("cisterna", [x0 + 2 * PASO - 6.9, 1.8, 1.5], [x0 + 2 * PASO + 3, 1.4, 0.2], 15); M.foto("dormitorio", [x0 - 6.2, 1.75, 1.2], [x0 + 3, 1.1, -0.5], 14); M.foto("afuera", [x0 + 2.6 * PASO, 6.4, 8.2], [x0 + 6 * PASO, 1.6, -1.0], 24)
    M.guardar("horneado.json")
