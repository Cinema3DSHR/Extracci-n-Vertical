"""PIEZAS de los sectores anchos de MERIDIANO (sectores.py): supermercado, banco, bowling, pileta, cine, gimnasio, laboratorio, depósitos, muelles, máquinas y terraza.
Caras planas y dibujos horneados (dibujos.py): un mueble grande cuesta decenas de triángulos, no miles. Frente = +z con giro 0, como todo lo demás."""
import math
from kit import _r
from mundo_kit import *
from piezas import B, C, E, DB, SG, T_, INV, CIN
import vida as V, comercio as C_
pon = V.pon
def llena(pref, k, w, h, z, y, r, a=0.9, x0=0.0):
    """Fila de dibujos de ancho a que llena w."""
    n = max(1, round(w / a)); u = w / n; return [DB("%s_%d" % (pref, r.randint(1, k)), x0 - w / 2 + u * (i + 0.5), z, y, u - 0.01, h) for i in range(n)]
def junta(M, *f):
    """Varias piezas que son una sola cosa (carritos encajados, cajas apiladas a mano): comparten grupo."""
    n = len(M.partes); [q() for q in f]; g = next((p["g"] for p in M.partes[n:] if "g" in p), None)
    for p in M.partes[n:]: p["g"] = g
def dos(l): return l + V.mete(l, rot=180)
# ---------------------------------------------------------------- escalera de emergencia (una caja de 4 × 5 m que apila de −1 a 2)
def caja_emergencia(s): a, b = sorted((s * 14.5, s * 10.5)); return ("Escalera de emergencia", a, 7.5, b, 12.5, "hormigon_piso", "esc")
def emergencia(M, s, sube=True, baja=True, dx=0.0, luz=NEU):
    """s = 1 este, −1 oeste. Carril de afuera: el que sube; el de adentro: por donde se llega del de abajo. Puerta al norte (z = 7,5). dx corre la caja (terraza)."""
    X = lambda u: s * u + dx; q = lambda u0, u1: sorted((X(u0), X(u1))); a, b = q(10.56, 14.42); f, g = q(12.56, 14.42); c, d = q(10.58, 12.44)
    if baja: M.piso(a, 7.5, b, 8.5, 0, "hormigon_piso", "Descanso", 0.2, "hormigon_claro")
    else: M.piso(a, 7.5, b, 12.42, 0, "hormigon_piso", "Descanso", 0.2, "hormigon_claro"); M.caja(X(12.49), 11.9, 0, 3.86, 1.58, 1.04, "hormigon_claro", True, 0, "pared"); M.caja(X(11.51), 10.86, 0, 1.86, 1.4, 1.06, "hormigon_claro", True, 0, "pared")
    if sube:
        M.piso(a, 11.36, b, 12.42, PISO / 2, "hormigon_piso", "Entrepiso", 0.2, "hormigon_claro"); M.escalera(f, 8.5, g, 11.36, 0, PISO / 2, "s", "hormigon", "peldano_hormigon", "hormigon_claro", "", n="Emergencia 1", abajo=False, macizo=not baja); M.escalera(c, 8.5, d, 11.36, PISO / 2, PISO, "n", "hormigon", "peldano_hormigon", "hormigon_claro", "", n="Emergencia 2", abajo=False)
        M.piso(a, 7.5, b, 8.5, PISO, "hormigon_piso", "Llegada", 0.2, visible=False); M.enganches.append({"rect": [_r(v) for v in (a - 0.1, 7.4, b + 0.1, 12.5)], "y": PISO}); M.portales.append((X(12.5), PISO, 8.1))
        M.baranda(X(12.5), 8.6, X(12.5), 11.15, 0.06, "baranda_gris", y1=1.67); M.baranda(X(12.5), 11.15, X(12.5), 8.5, 1.93, "baranda_gris", y1=PISO)
        for z in (7.5, 12.5): M.pared("h", z, a - 0.14, b + 0.14, ALTO, PISO - ALTO, "pared_gris", 0.16)
        for u in (10.5, 14.5): M.pared("v", X(u), 7.5, 12.5, ALTO, PISO - ALTO, "pared_gris", 0.16)
        M.caja(X(12.5), 12.36, 3.95, 1.2, 0.18, 0.08, "metal_pintado", False, 0, "luminaria"); M.caja(X(12.5), 12.31, 3.98, 1.1, 0.12, 0.03, "panel_luz", False, 0, "luminaria"); M.luz("foco", X(12.5), 12.0, 3.4, 26, list(luz), 7)
    if baja:
        M.portales.append((X(12.5), 0, 8.1)); M.enganches.append({"rect": [_r(v) for v in (a - 0.1, 7.4, b + 0.1, 12.5)], "y": 0})
    else: M.portales.append((X(12.5), 0, 8.1))
    if baja:
        if not sube: M.baranda(X(12.5), 8.54, X(14.4), 8.54, 0, "baranda_gris")
    M.caja(X(14.36), 8.1, 2.45, 0.06, 0.2, 0.8, "panel_luz", False, 0, "luminaria"); M.luz("foco", X(14.0), 8.1, 2.35, 16, list(luz), 5); M.cartel("SALIDA DE EMERGENCIA", X(12.5), 7.385, 2.44, 180, 1.9, 0.24, "cartel_verde"); M.zona_("Escalera de emergencia", *(q(10.5, 14.5)[0], 7.5, q(10.5, 14.5)[1], 12.5), -0.42, 3.75)
ZC = 7.5                                      # hasta ahí llegan los salones: atrás, la caja de la escalera y los cuartos de servicio
def puerta_emergencia(M, s): M.pv(s * 12.5, ZC, 1.1, "metal", abre=-1)
# ---------------------------------------------------------------- supermercado
def gondola(M, x, z, y=0, rot=0, w=3.6, dib="comida", k=6, h=1.72, m="equipo_blanco", tipo="alacena"):
    """Góndola de dos caras. dib puede ser una lista: una por cara."""
    r = M.rnd; a, b = (dib, dib) if isinstance(dib, str) else dib; ka, kb = (k, k) if isinstance(k, int) else k; n = 4; dy = (h - 0.14) / n
    s = [B(0, 0, 0, w, 0.13, 0.86, "metal_negro"), B(0, 0, 0.13, w, h - 0.13, 0.05, m), INV(0, 0, 0, w, h, 0.84), B(0, 0, h, w, 0.05, 0.3, m)] + [B(q * (w / 2 + 0.015), 0, 0, 0.03, h + 0.05, 0.86, m) for q in (-1, 1)]
    for j in range(n):
        p = 0.4 - 0.05 * j; yy = 0.13 + j * dy; s += [B(0, 0, yy, w, 0.025, p * 2, m), B(0, p + 0.005, yy - 0.01, w, 0.045, 0.012, "cont_amarillo" if j % 2 else "cont_rojo"), B(0, -p - 0.005, yy - 0.01, w, 0.045, 0.012, "cont_amarillo" if j % 2 else "cont_rojo")] + llena(a, ka, w, dy - 0.05, p - 0.05, yy + 0.026, r) + V.mete(llena(b, kb, w, dy - 0.05, p - 0.05, yy + 0.026, r), rot=180)
    return pon(M, s, x, z, y, rot, tag="gondola", botin=tipo, dim=(w, h, 0.84))
def punta(M, x, z, y=0, rot=0, dib="cajitas", k=6, t="OFERTA", color="cartel_rojo"):
    """Cabecera de góndola con su cartel."""
    s = [B(0, 0, 0, 0.9, 0.12, 0.4, "metal_negro"), B(0, -0.17, 0.12, 0.9, 1.5, 0.04, "equipo_blanco"), INV(0, 0, 0, 0.9, 1.6, 0.4)] + [q for j in range(3) for q in (B(0, 0, 0.12 + j * 0.48, 0.9, 0.025, 0.38, "equipo_blanco"), DB("%s_%d" % (dib, M.rnd.randint(1, k)), 0, 0.15, 0.146 + j * 0.48, 0.88, 0.4))]
    pon(M, s, x, z, y, rot, tag="gondola", botin="estante", dim=(0.9, 1.6, 0.4)); a = math.radians(rot); M.cartel(t, x - math.sin(a) * 0.02, z + math.cos(a) * 0.02, y + 1.72, rot, 0.86, 0.28, color)
def heladera_bebidas(M, x, z, y=0, rot=0, n=3):
    """Batería de heladeras con puerta de vidrio."""
    w = n * 0.84; s = [B(0, -0.05, 0, w, 2.1, 0.62, "metal_negro"), B(0, 0.05, 1.98, w, 0.24, 0.62, "cartel_azul"), INV(0, 0, 0, w, 2.2, 0.72)] + [q for i in range(n) for q in (DB("bebidas_%d" % (1 + (i + int(abs(x))) % 3), -w / 2 + 0.42 + i * 0.84, 0.262, 0.14), B(-w / 2 + 0.42 + i * 0.84 + 0.36, 0.3, 0.5, 0.025, 0.9, 0.05, "acero_brillo"))]
    pon(M, s, x, z, y, rot, tag="heladera", botin="heladera", dim=(w, 2.1, 0.7)); V.hz(M, x, z, y + 1.4, rot, 0, 0.7, 7 * n, (0.8, 0.92, 1.0), sigue=1, r_=4)
def freezer(M, x, z, y=0, rot=0, n=2):
    """Isla de congelados: se ve la mercadería por arriba."""
    w = n * 1.12; s = [B(0, 0, 0, w, 0.16, 0.9, "metal_negro"), B(0, 0, 0.16, w, 0.62, 0.96, "equipo_blanco"), INV(0, 0, 0, w, 0.9, 0.96), B(0, 0, 0.4, w + 0.01, 0.06, 0.97, "cont_celeste")] + [DB("congelados_%d" % (1 + i % 2), -w / 2 + 0.56 + i * 1.12, 0, 0.785, 1.08, 0.72, cara="t") for i in range(n)] + [B(0, q * 0.42, 0.78, w, 0.12, 0.12, "equipo_blanco") for q in (-1, 1)] + [B(-w / 2 + i * 1.12, 0, 0.78, 0.05, 0.12, 0.8, "acero_brillo") for i in range(n + 1)]
    pon(M, s, x, z, y, rot, tag="heladera", botin="heladera", dim=(w, 0.9, 0.96))
def verduleria(M, x, z, y=0, rot=0, n=4, dos_=True):
    """Mesa inclinada de cajones de fruta y verdura."""
    w = n * 0.64; r = M.rnd; s = [B(0, 0, 0, w, 0.5, 0.9 if dos_ else 0.6, "madera_oscura"), INV(0, 0, 0, w, 1.0, 1.1 if dos_ else 0.7)]
    cara = [q for i in range(n) for q in (B(-w / 2 + 0.32 + i * 0.64, 0.28, 0.58, 0.6, 0.1, 0.44, "madera_palet", r3=[24, 0]), DB("fruta_%d" % (1 + (i + r.randint(0, 5)) % 6), -w / 2 + 0.32 + i * 0.64, 0.295, 0.71, 0.58, 0.42, cara="t", r3=[24, 0]))]
    pon(M, s + (dos(cara) if dos_ else cara) + [B(0, 0, 0.5, w, 0.42, 0.1, "madera_oscura")], x, z, y, rot, tag="mesa", botin="alacena", dim=(w, 1.0, 1.0))
def caja_super(M, x, z, y=0, rot=0, n=1, abierta=True):
    """Línea de caja: cinta, lector, registradora, percha de bolsas y número prendido."""
    s = [B(0, 0, 0, 0.62, 0.86, 2.6, "gris_oscuro"), B(0, 0.25, 0.86, 0.5, 0.03, 1.7, "goma"), B(0, -0.95, 0.86, 0.6, 0.03, 0.7, "acero_cepillado"), B(0.42, -0.35, 0, 0.3, 1.05, 0.7, "equipo_blanco"), INV(0.05, 0, 0, 0.78, 0.95, 2.6), C(-0.24, -1.2, 0.9, 0.05, 1.55, "metal_negro"), B(-0.24, -1.2, 2.45, 0.42, 0.3, 0.12, "cartel_verde" if abierta else "gris_oscuro"), B(0, -0.52, 0.89, 0.22, 0.02, 0.16, "vidrio_oscuro"), B(0.32, 0.9, 0, 0.1, 1.2, 0.5, "metal_negro")] + [DB("cajitas_%d" % (1 + n % 6), 0.38, 0.9, 0.55, 0.46, 0.6, rot=-90)]
    if abierta: s += [V.B(-0.1 + 0.16 * i, 0.5 - 0.3 * i, 0.89, 0.12, 0.16 + 0.05 * i, 0.12, c) for i, c in enumerate(("cont_rojo", "cont_verde", "cont_amarillo"))]
    pon(M, s, x, z, y, rot, tag="mostrador"); a = math.radians(rot); F.registradora(M, x + 0.42 * math.cos(a) + 0.35 * math.sin(a), z + 0.42 * math.sin(a) - 0.35 * math.cos(a), y + 1.05, rot + 90)
    for q in (0, 180): M.cartel(str(n), x - 0.24 * math.cos(a) + 1.2 * math.sin(a) - math.sin(a + math.radians(q)) * 0.07, z - 0.24 * math.sin(a) - 1.2 * math.cos(a) + math.cos(a + math.radians(q)) * 0.07, y + 2.6, rot + q, 0.36, 0.24, "cartel_verde" if abierta else "cartel_negro")
def vitrina_fria(M, x, z, y=0, rot=0, n=3, dib="carne", k=3, m="equipo_blanco"):
    """Mostrador refrigerado con frente de vidrio inclinado."""
    w = n * 1.02; s = [B(0, 0, 0, w, 0.12, 0.8, "metal_negro"), B(0, 0, 0.12, w, 0.62, 0.92, m), B(0, -0.3, 0.74, w, 0.5, 0.34, m), B(0, -0.3, 1.24, w + 0.04, 0.04, 0.42, "acero_cepillado"), INV(0, 0, 0, w, 1.28, 0.95), B(0, 0.462, 0.3, w, 0.12, 0.012, "cont_rojo" if dib == "carne" else "cont_verde")] + [DB("%s_%d" % (dib, 1 + i % k), -w / 2 + 0.51 + i * 1.02, 0.16, 0.76, 1.0, 0.54, cara="t", r3=[14, 0]) for i in range(n)] + [B(0, 0.44, 0.74, w, 0.05, 0.03, "acero_brillo")]
    pon(M, s, x, z, y, rot, tag="mostrador", botin="heladera", dim=(w, 1.2, 0.95))
def vidrio(M, ori, lin, a, b, y=0, h=2.6, m="vidrio_ext", marco="metal_negro", solido=True, y0=0.0, paso=1.5):
    """Paño de vidrio: perfil arriba y abajo, parantes, choque entero. Se ve a través; las balas lo pasan (vidrio)."""
    L = b - a; n = max(1, round(L / paso)); cj = lambda u, yy, lu, hh, e, mm, sol=False, tag="vidrio": M.caja(u if ori == "h" else lin, lin if ori == "h" else u, yy, lu if ori == "h" else e, hh, e if ori == "h" else lu, mm, sol, 0, tag)
    cj((a + b) / 2, y + y0, L, h - y0, 0.02, m, solido); [cj((a + b) / 2, y + q, L, 0.06, 0.06, marco, False, "marco") for q in (y0, h - 0.06)]; [cj(a + L * i / n, y + y0, 0.05, h - y0, 0.06, marco, False, "marco") for i in range(n + 1)]
# ---------------------------------------------------------------- bowling
def pista(M, zc, n, x0=-9.5, x1=8.0):
    """Una pista a lo largo de x: madera, flechas, canaletas, bajada de bolas, pinos al fondo y la máscara de luz."""
    L = x1 - x0; cx = (x0 + x1) / 2; M.caja(cx, zc, 0.002, L, 0.028, 1.06, "madera_clara", False, 0, "piso_pintado"); [M.caja(cx, zc + q * 0.65, 0.002, L, 0.01, 0.23, "gris_oscuro", False, 0, "piso_pintado") for q in (-1, 1)]; M.dib("flechas_1", x0 + 3.4, zc, 0.032, 90, 1.03, 3.2, cara="t")
    M.caja(x0 - 0.04, zc, 0.003, 0.08, 0.028, 1.52, "metal_negro", False, 0, "piso_pintado"); M.dib("pines_1", x1 - 0.32, zc, 0.03, 270, 1.05, 0.62); M.caja(x1 - 0.1, zc, 0, 0.3, 0.72, 1.5, "metal_negro", True, 0, "pared"); M.luz("foco", x1 - 1.0, zc, 0.8, 9, [1.0, 0.95, 0.85], 3, sigue=1)
def retorno(M, x, z, y=0, rot=90):
    """Máquina que devuelve las bolas."""
    r = M.rnd; s = [B(0, 0, 0, 0.62, 0.5, 1.7, "metal_negro"), B(0, 0, 0.5, 0.56, 0.05, 1.6, "gris_oscuro"), B(0, -0.75, 0.5, 0.6, 0.32, 0.4, "cont_rojo"), INV(0, 0, 0, 0.64, 0.8, 1.7)] + [E(q * 0.14, -0.35 + 0.26 * i, 0.54, 0.22, 0.22, 0.22, r.choice(["cont_rojo", "cont_azul", "cont_verde", "metal_negro", "cont_naranja", "neon_violeta"])) for i in range(4) for q in (-1, 1)]
    pon(M, s, x, z, y, rot, tag="mueble")
def banco_bowling(M, x, z, y=0, rot=0, m="cuero_rojo", w=2.6):
    """Asiento curvo de jugadores con mesita y consola."""
    s = [B(0, -0.3, 0, w, 0.12, 0.5, "metal_negro"), B(0, -0.28, 0.12, w, 0.32, 0.56, m), B(0, -0.56, 0.44, w, 0.5, 0.14, m)] + [B(q * (w / 2 - 0.26), 0.2, 0, 0.5, 0.44, 0.6, m) for q in (-1, 1)] + [INV(0, -0.36, 0, w, 0.9, 0.6), INV(-w / 2 + 0.26, 0.2, 0, 0.5, 0.5, 0.6), INV(w / 2 - 0.26, 0.2, 0, 0.5, 0.5, 0.6)] + V.s_vaso(-w / 2 + 0.2, 0.2, 0.44) + V.s_vaso(w / 2 - 0.3, 0.3, 0.44, "cont_rojo")
    pon(M, s, x, z, y, rot, tag="sillon")
# ---------------------------------------------------------------- cine
def butacas(M, x, z, y=0, rot=0, n=6, m="tela_roja"):
    """Fila de butacas."""
    w = n * 0.58; s = [q for i in range(n) for q in (B(-w / 2 + 0.29 + i * 0.58, 0.04, 0.36, 0.48, 0.12, 0.46, m), B(-w / 2 + 0.29 + i * 0.58, -0.22, 0.4, 0.5, 0.62, 0.12, m, r3=[-8, 0]))] + [B(-w / 2 + i * 0.58, 0, 0, 0.07, 0.6, 0.5, "metal_negro") for i in range(n + 1)] + [INV(0, -0.1, 0, w + 0.07, 1.0, 0.6)]
    pon(M, s, x, z, y, rot, tag="sillon")
def pochoclera(M, x, z, y=0, rot=0):
    s = [B(0, 0, 0, 0.7, 0.8, 0.6, "cont_rojo"), B(0, 0, 0.8, 0.74, 0.05, 0.64, "oro"), B(0, 0, 0.85, 0.62, 0.3, 0.5, "cont_amarillo"), B(0, 0, 1.55, 0.72, 0.16, 0.62, "cont_rojo"), B(0, 0, 1.15, 0.64, 0.4, 0.54, "vidrio_ext"), C(0, 0, 1.3, 0.24, 0.16, "acero_brillo"), INV(0, 0, 0, 0.74, 1.7, 0.64)] + [B(a * 0.33, b * 0.28, 0.85, 0.03, 0.7, 0.03, "oro") for a in (-1, 1) for b in (-1, 1)]
    pon(M, s, x, z, y, rot, tag="maquina"); M.cartel("POCHOCLO", x + -math.sin(math.radians(rot)) * 0.32, z + math.cos(math.radians(rot)) * 0.32, y + 1.63, rot, 0.6, 0.14, "cartel_ambar"); V.hz(M, x, z, y + 1.45, rot, 0, 0.45, 6, CAL, sigue=1, r_=3)
def proyector(M, x, z, y=0, rot=0):
    s = [B(0, -0.1, 0, 0.7, 0.75, 1.0, "metal_negro"), B(0, 0, 0.75, 0.6, 0.5, 0.95, "equipo_gris"), C(0, 0.5, 0.9, 0.2, 0.2, "vidrio_azul"), B(0.33, 0, 0.9, 0.02, 0.2, 0.3, "pantalla_verde"), T_(-0.32, -0.3, 1.5, [[0, 0], [0.32, 0], [0.32, 0.05], [0, 0.05]], "acero_cepillado", "x", 20), T_(-0.32, 0.35, 1.5, [[0, 0], [0.32, 0], [0.32, 0.05], [0, 0.05]], "acero_cepillado", "x", 20), INV(0, 0, 0, 0.72, 1.5, 1.05)]
    pon(M, s, x, z, y, rot, tag="maquina", botin="electronica", dim=(0.7, 1.2, 1.0))
# ---------------------------------------------------------------- gimnasio
def eliptico(M, x, z, y=0, rot=0): pon(M, [B(0, 0, 0, 0.55, 0.12, 1.5, "metal_negro"), T_(-0.12, -0.45, 0.42, [[0, 0], [0.34, 0], [0.34, 0.24], [0, 0.24]], "gris_oscuro", "x", 20), SG([0, 0.1, 0.45], [0, 1.4, 0.3], 0.09, "metal_negro"), DB("pan_datos_1", 0, 0.42, 1.3, 0.3, 0.2, r3=[-20, 0]), INV(0, 0, 0, 0.6, 1.4, 1.5)] + [q for a in (-1, 1) for q in (B(a * 0.22, 0.0, 0.24, 0.16, 0.05, 0.42, "goma"), SG([a * 0.26, 0.5, -0.4], [a * 0.28, 1.5, 0.22], 0.04, "acero_brillo"))], x, z, y, rot, tag="maquina")
def polea(M, x, z, y=0, rot=0, m="cont_rojo"):
    """Máquina de poleas con torre de pesas y asiento."""
    s = [B(0, -0.45, 0, 0.6, 2.1, 0.3, "metal_negro"), B(0, -0.28, 0.1, 0.36, 0.9, 0.06, "acero_cepillado")] + [B(0, -0.24, 0.12 + 0.08 * i, 0.34, 0.06, 0.05, "gris_oscuro") for i in range(9)] + [B(0, 0.42, 0.42, 0.42, 0.1, 0.42, m), B(0, 0.42, 0, 0.1, 0.42, 0.3, "metal_negro"), B(0, 0.16, 0.6, 0.36, 0.6, 0.1, m), SG([0, 2.05, -0.4], [0, 2.05, 0.4], 0.07, "metal_negro"), SG([-0.55, 1.95, 0.4], [0.55, 1.95, 0.4], 0.04, "acero_brillo"), SG([0, 2.05, 0.4], [0, 1.95, 0.4], 0.02, "cable"), INV(0, 0, 0, 0.62, 2.0, 1.2)]
    pon(M, s, x, z, y, rot, tag="maquina")
def banco_pecho(M, x, z, y=0, rot=0, m="cuero"):
    d = [q for a in (-1, 1) for q in (C(a * 0.72, -0.5, 0, 0, 0, "goma"),)]; s = [B(0, 0.1, 0.36, 0.32, 0.1, 1.2, m), B(0, 0.1, 0, 0.1, 0.36, 1.0, "metal_negro"), SG([-0.95, 1.1, -0.5], [0.95, 1.1, -0.5], 0.04, "acero_brillo"), INV(0, 0, 0, 1.2, 0.95, 1.4)] + [B(a * 0.5, -0.5, 0, 0.07, 1.12, 0.07, "metal_negro") for a in (-1, 1)] + [T_(a * 0.72 - 0.05, -0.5, 1.1, [[0, 0], [0.22, 0], [0.22, 0.1], [0, 0.1]], "goma", "x", 18) for a in (-1, 1)] + [T_(a * 0.84 - 0.03, -0.5, 1.1, [[0, 0], [0.16, 0], [0.16, 0.06], [0, 0.06]], "cont_rojo", "x", 18) for a in (-1, 1)]
    pon(M, s, x, z, y, rot, tag="maquina")
def rack_mancuernas(M, x, z, y=0, rot=0, w=2.4):
    n = int(w / 0.24); s = [B(0, 0, h, w, 0.05, 0.42, "metal_negro", r3=[12, 0]) for h in (0.35, 0.8)] + [B(a * (w / 2 - 0.03), 0, 0, 0.06, 0.95, 0.5, "metal_negro") for a in (-1, 1)] + [INV(0, 0, 0, w, 1.0, 0.5)] + [q for f, h in enumerate((0.42, 0.87)) for i in range(n) for q in (B(-w / 2 + 0.14 + i * (w - 0.1) / n, 0.1, h, 0.15, 0.13, 0.13, "goma"), B(-w / 2 + 0.14 + i * (w - 0.1) / n, -0.1, h + 0.02, 0.15, 0.13, 0.13, "goma"))]
    pon(M, s, x, z, y, rot, tag="maquina")
def bolsa_box(M, x, z, y=0, m="cuero_rojo"): M.mueble([C(0, 0, 0.7, 0.38, 1.25, m), C(0, 0, 0.78, 0.39, 0.08, "metal_negro"), C(0, 0, 1.8, 0.39, 0.08, "metal_negro"), SG([0, 1.95, 0], [0, 2.95, 0], 0.03, "acero_estructura"), B(0, 0, 2.92, 0.3, 0.06, 0.3, "acero_estructura"), CIN(0, 0, 0, 0.42, 2.0)], x, z, y, 0, True, "bolsa")
def ring(M, x, z, y=0, L=4.6):
    """Ring de boxeo a 0,25 m del piso: se sube caminando; las sogas se cruzan por las dos esquinas abiertas."""
    h = L / 2; M.caja(x, z, y, L, 0.25, L, "cont_azul", False, 0, "losa"); M.piso(x - h, z - h, x + h, z + h, y + 0.25, "tela_crema", "Ring", 0.02)
    for a in (-1, 1):
        for b in (-1, 1): M.caja(x + a * (h - 0.12), z + b * (h - 0.12), y + 0.25, 0.14, 1.35, 0.14, "cont_rojo" if a * b > 0 else "equipo_blanco", True, 0, "columna")
    for k, yy in enumerate((0.7, 1.05, 1.4)):
        m = ("cont_rojo", "equipo_blanco", "cont_azul")[k]
        for a in (-1, 1): M.seg([x + a * (h - 0.12), y + yy, z - h + 0.12 + (1.75 if a > 0 else 0)], [x + a * (h - 0.12), y + yy, z + h - 0.12 - (1.75 if a < 0 else 0)], 0.035, m, "baranda"); M.seg([x - h + 0.12, y + yy, z + a * (h - 0.12)], [x + h - 0.12, y + yy, z + a * (h - 0.12)], 0.035, m, "baranda")
    for a in (-1, 1): M.bloque(x + a * (h - 0.12), z + a * 0.86, y + 0.25, 0.06, 1.2, L - 1.95, tag="baranda"); M.bloque(x, z + a * (h - 0.12), y + 0.25, L - 0.3, 1.2, 0.06, tag="baranda")
    M.pintado("MERIDIANO BOX", x, z, y + 0.252, 2.8, 0.5, 0, "pintura_roja")
def colchonetas(M, x, z, y=0, rot=0, n=3):
    for i in range(n): a = math.radians(rot); M.mueble([B(0, 0, 0.002, 0.65, 0.02, 1.8, ["cont_celeste", "neon_violeta", "cont_verde", "tela_mostaza"][i % 4])], x + math.cos(a) * i * 1.0, z + math.sin(a) * i * 1.0, y, rot, False, "piso_pintado")
# ---------------------------------------------------------------- pileta
def reposera(M, x, z, y=0, rot=0, m="cont_celeste"): pon(M, [B(0, 0.2, 0.28, 0.6, 0.06, 1.2, m), B(0, -0.62, 0.42, 0.6, 0.06, 0.62, m, r3=[34, 0]), INV(0, 0, 0, 0.62, 0.45, 1.8)] + [B(a * 0.27, b, 0, 0.05, 0.3, 0.05, "equipo_blanco") for a in (-1, 1) for b in (-0.35, 0.7)] + [B(0.05, 0.3, 0.34, 0.4, 0.05, 0.5, "sabana")], x, z, y, rot, tag="sillon")
def jacuzzi(M, x, z, y=0): pon(M, [T_(0, 0, 0, [[1.25, 0], [1.25, 0.62], [1.2, 0.7], [0.98, 0.7], [0.95, 0.58]], "madera_noble", lados=24), T_(0, 0, 0.58, [[0, 0], [0.97, 0]], "agua_azul", lados=24), CIN(0, 0, 0, 2.5, 0.7), T_(0.0, 1.45, 0, [[0, 0], [0.34, 0], [0.34, 0.25], [0, 0.25]], "madera_noble", lados=12)], x, z, y, 0, tag="mueble")
def gradas_sauna(M, x, z, y=0, rot=0, w=3.4, d=0.55): pon(M, [B(0, -0.28, 0, w, 0.86, d, "madera_liston"), B(0, 0.28, 0, w, 0.44, d, "madera_liston"), INV(0, 0, 0, w, 0.86, d * 2)] + [B(-w / 2 + 0.7, 0.3, 0.44, 0.4, 0.05, 0.3, "sabana")], x, z, y, rot, tag="mueble")
def estufa_sauna(M, x, z, y=0, rot=0): pon(M, [B(0, 0, 0, 0.5, 0.6, 0.4, "metal_negro")] + [E(-0.16 + 0.11 * i, 0.08 * (-1) ** i, 0.56, 0.16, 0.14, 0.16, "gris_oscuro") for i in range(4)] + [B(0, 0.205, 0.1, 0.3, 0.12, 0.01, "vent_naranja"), INV(0, 0, 0, 0.55, 0.75, 0.45)], x, z, y, rot, tag="maquina"); V.hz(M, x, z, y + 0.5, rot, 0, 0.5, 6, (1.0, 0.45, 0.15), sigue=1, r_=3)
# ---------------------------------------------------------------- laboratorio
def mesada_lab(M, x, z, y=0, rot=0, w=3.0, doble=False, k=1):
    """Mesada de laboratorio con estante de reactivos, microscopio y monitor."""
    d = 1.4 if doble else 0.75; r = M.rnd; s = [B(0, 0, 0.1, w, 0.78, d - 0.08, "equipo_blanco"), B(0, 0, 0, w - 0.1, 0.1, d - 0.2, "metal_negro"), B(0, 0, 0.88, w, 0.05, d, "marmol_negro"), INV(0, 0, 0, w, 0.95, d)]
    f = lambda q: [B(-w / 2 + 0.3 + i * 0.6, d / 2 - 0.03, 0.14, 0.56, 0.7, 0.02, "equipo_blanco") for i in range(int(w / 0.6))] + [B(-w / 2 + 0.3 + i * 0.6, d / 2 - 0.01, 0.76, 0.2, 0.02, 0.02, "acero_brillo") for i in range(int(w / 0.6))] + microscopio(-w / 2 + 0.5, d / 2 - 0.3) + V.s_notebook(w / 2 - 0.55, d / 2 - 0.3, 0.93, 1) + [C(q * 0.2 + 0.1, d / 2 - 0.25, 0.93, 0.07, 0.14, "vidrio_azul"), C(q * 0.2 + 0.22, d / 2 - 0.22, 0.93, 0.09, 0.1, "vidrio_verde")]
    s += f(1); zc = 0 if doble else -d / 2 + 0.17; s += [B(0, zc, yy, w - 0.3, 0.03, 0.3, "acero_cepillado") for yy in (1.3, 1.7)] + [B(a * (w / 2 - 0.16), zc, 0.93, 0.04, 0.8, 0.3, "acero_cepillado") for a in (-1, 1)] + [q for yy in (1.33,) for q in llena("muestras", 3, w - 0.4, 0.34, zc + 0.1, yy, r, 0.6)]
    if doble: s += V.mete(f(-1), rot=180) + V.mete(llena("muestras", 3, w - 0.4, 0.34, 0.1, 1.33, r, 0.6), rot=180)
    pon(M, s, x, z, y, rot, tag="mesa", botin="botiquin" if k == 1 else "electronica", dim=(w, 0.9, d))
def microscopio(x, z, y=0.93): return [B(x, z, y, 0.2, 0.03, 0.24, "metal_negro"), B(x, z - 0.09, y, 0.06, 0.3, 0.06, "equipo_blanco"), B(x, z, y + 0.13, 0.14, 0.02, 0.14, "metal_negro"), C(x, z + 0.02, y + 0.17, 0.05, 0.12, "acero_brillo"), SG([x, y + 0.3, z - 0.05], [x, y + 0.42, z + 0.09], 0.05, "metal_negro")]
def campana(M, x, z, y=0, rot=0, w=1.6):
    """Campana de extracción con guillotina de vidrio y luz."""
    s = [B(0, 0, 0, w, 0.88, 0.8, "equipo_blanco"), B(0, 0, 0.88, w, 0.05, 0.84, "marmol_negro"), B(0, -0.36, 0.93, w, 1.0, 0.06, "equipo_gris"), B(0, 0, 1.93, w, 0.45, 0.8, "equipo_blanco"), B(0, 0.36, 1.35, w - 0.12, 0.58, 0.015, "vidrio_ext"), INV(0, 0, 0, w, 2.35, 0.84), DB("muestras_%d" % M.rnd.randint(1, 3), -0.2, -0.2, 0.935), B(0, -0.1, 1.91, w - 0.3, 0.02, 0.2, "panel_luz"), DB("hmi_1", w / 2 - 0.3, 0.405, 2.02, 0.4, 0.26)] + [B(a * (w / 2 - 0.03), 0, 0.93, 0.06, 1.0, 0.78, "equipo_blanco") for a in (-1, 1)]
    pon(M, s, x, z, y, rot, tag="mueble", botin="botiquin", dim=(w, 1.0, 0.8)); V.hz(M, x, z, y + 1.6, rot, 0, 0.55, 7, FRI, sigue=1, r_=3)
def tanque_muestra(M, x, z, y=0, m="vidrio_verde", que=1):
    """Cilindro de vidrio con algo adentro."""
    s = [T_(0, 0, 0, [[0, 0], [0.55, 0], [0.55, 0.42], [0.48, 0.48], [0, 0.48]], "gris_oscuro", lados=20), T_(0, 0, 0.48, [[0.42, 0], [0.42, 1.5]], m, lados=20), T_(0, 0, 1.98, [[0, 0], [0.48, 0], [0.55, 0.06], [0.55, 0.36], [0, 0.42]], "gris_oscuro", lados=20), T_(0, 0, 0.48, [[0.56, -0.08], [0.56, -0.04]], "led_verde", lados=20), CIN(0, 0, 0, 1.1, 2.4), E(0, 0, 0.85, 0.3, 0.8, 0.26, "cuero_blanco") if que else E(0.02, 0, 0.75, 0.42, 0.42, 0.4, "tela_terracota"), SG([0, 1.9, 0], [0.02, 1.5, 0], 0.05, "cable")]
    pon(M, s, x, z, y, 0, tag="maquina"); M.luz("foco", x, z + 0.8, y + 1.3, 10, [0.4, 1.0, 0.6] if m == "vidrio_verde" else [0.4, 0.75, 1.0], 4, sigue=1)
def centrifuga(M, x, z, y=0, rot=0, m="equipo_blanco"): pon(M, [B(0, 0, 0, 0.8, 0.8, 0.7, m), T_(0, 0, 0.8, [[0, 0], [0.34, 0], [0.34, 0.12], [0.2, 0.2], [0, 0.22]], "gris_oscuro", lados=20), DB("hmi_2", 0, 0.355, 0.5, 0.4, 0.22), INV(0, 0, 0, 0.8, 1.0, 0.7)], x, z, y, rot, tag="maquina", botin="electronica", dim=(0.8, 0.9, 0.7))
def espectrometro(M, x, z, y=0, rot=0, w=1.8): pon(M, [B(0, 0, 0, w, 0.1, 0.8, "metal_negro"), B(0, 0, 0.1, w, 1.3, 0.85, "equipo_blanco"), B(-w * 0.2, 0.43, 0.55, w * 0.45, 0.6, 0.012, "vidrio_oscuro"), DB("hmi_1", w * 0.28, 0.432, 0.85, 0.5, 0.34), B(0, 0, 1.4, w * 0.7, 0.18, 0.6, "gris_oscuro"), B(0, 0.432, 0.3, w - 0.1, 0.05, 0.01, "cont_azul"), INV(0, 0, 0, w, 1.6, 0.87)], x, z, y, rot, tag="maquina", botin="electronica", dim=(w, 1.4, 0.85))
def mesa_optica(M, x, z, y=0, rot=0, w=2.8):
    s = [B(0, 0, 0.7, w, 0.2, 1.3, "metal_negro"), DB("cantos_1", 0, 0, 0.902, 1.2, w - 0.1, cara="t", rot=90) if False else B(0, 0, 0.9, w - 0.06, 0.006, 1.24, "gris_oscuro"), INV(0, 0, 0, w, 1.1, 1.3), B(-w / 2 + 0.45, -0.3, 0.9, 0.7, 0.2, 0.22, "equipo_blanco")] + [B(a * (w / 2 - 0.25), b * 0.45, 0, 0.16, 0.7, 0.16, "acero_cepillado") for a in (-1, 1) for b in (-1, 1)] + [q for i, (a, b) in enumerate(((-0.1, -0.3), (0.7, -0.3), (0.7, 0.3), (-0.3, 0.3))) for q in (C(a, b, 0.9, 0.04, 0.14, "acero_brillo"), B(a, b, 1.0, 0.1, 0.1, 0.02, "vidrio_azul", rot=45))] + [SG([-w / 2 + 0.8, 1.05, -0.3], [0.7, 1.05, -0.3], 0.012, "led_rojo"), SG([0.7, 1.05, -0.3], [0.7, 1.05, 0.3], 0.012, "led_rojo"), SG([0.7, 1.05, 0.3], [-0.3, 1.05, 0.3], 0.012, "led_rojo")]
    pon(M, s, x, z, y, rot, tag="mesa", botin="electronica", dim=(w, 1.0, 1.3))
# ---------------------------------------------------------------- depósito y muelles
def rack_palets(M, x, z, y=0, rot=0, n=3, h=2.7, prof=1.0):
    """Rack de carga: n módulos de 2,5 m, tres alturas de bultos por los dos lados."""
    r = M.rnd; w = n * 2.5; s = [INV(0, 0, 0, w, h, prof)] + [B(-w / 2 + i * 2.5, q * (prof / 2 - 0.05), 0, 0.09, h, 0.09, "cont_azul") for i in range(n + 1) for q in (-1, 1)] + [B(0, q * (prof / 2 - 0.05), yy, w, 0.1, 0.06, "cont_naranja") for yy in (0.0, 0.98, 1.9) for q in (-1, 1)]
    for yy in (0.1, 1.08, 2.0):
        for i in range(n * 2):
            if r.random() < 0.88: cx = -w / 2 + 0.65 + i * 1.25; hh = min(0.8 if yy < 2 else 0.62, h - yy - 0.03); d = "bultos_%d" % r.randint(1, 4); s += [B(cx, 0, yy, 1.14, 0.08, prof - 0.1, "madera_palet"), B(cx, 0, yy + 0.08, 1.12, hh - 0.08, prof - 0.16, "carton"), DB(d, cx, prof / 2 - 0.075, yy + 0.085, 1.1, hh - 0.09), DB(d, cx, -prof / 2 + 0.075, yy + 0.085, 1.1, hh - 0.09, rot=180)]
    pon(M, s, x, z, y, rot, tag="rack", botin="caja_carton", dim=(w, h, prof))
def media_res(M, x, z, y=0, h=2.5): M.mueble([E(0, 0, 1.0, 0.42, 1.15, 0.3, "tela_terracota"), E(0.02, 0.08, 1.1, 0.3, 0.9, 0.2, "cuero_blanco"), E(0, 0, 0.72, 0.24, 0.5, 0.22, "tela_roja"), SG([0, 2.05, 0], [0, h, 0], 0.03, "acero_brillo"), CIN(0, 0, 0, 0.42, 2.1)], x, z, y, M.rnd.uniform(0, 180), True, "res")
def evaporador(M, x, z, y, rot=0, w=1.6): V.cuelga(M, [B(0, 0, 0, w, 0.45, 0.5, "equipo_blanco")] + [q for a in (-1, 1) for q in (T_(a * w / 4, 0.25, 0.225, [[0, 0], [0.19, 0], [0.19, 0.03], [0, 0.03]], "metal_negro", "z", 18), T_(a * w / 4, 0.28, 0.225, [[0, 0], [0.05, 0], [0.05, 0.02], [0, 0.02]], "acero_brillo", "z", 12))], x, z, y, rot, "maquina")
def cinta_transporte(M, x0, x1, z, y=0, h=0.75, w=0.8):
    L = x1 - x0; cx = (x0 + x1) / 2; s = [B(0, 0, h - 0.12, L, 0.12, w, "acero_estructura"), B(0, 0, h, L, 0.012, w - 0.12, "goma"), INV(0, 0, 0, L, h + 0.1, w)] + [B(-L / 2 + 0.3 + i * (L - 0.6) / max(1, round(L / 2)), q * (w / 2 - 0.06), 0, 0.08, h - 0.1, 0.08, "acero_estructura") for i in range(round(L / 2) + 1) for q in (-1, 1)] + [q for i in range(int(L / 1.3)) for q in V.s_caja(-L / 2 + 0.7 + i * 1.3, 0, h + 0.012, M.rnd.uniform(0.35, 0.6), M.rnd.uniform(0.2, 0.4), 0.42, M.rnd, M.rnd.uniform(-12, 12))]
    pon(M, s, cx, z, y, 0, tag="maquina", botin="caja_carton", dim=(L, h + 0.3, w))
def tambor_cable(M, x, z, y=0, rot=0): V.rollo_cable(M, x, z, y, rot, 1.1)
# ---------------------------------------------------------------- sala de máquinas
def generador(M, x, z, y=0, rot=0, n="1", m="maquina_verde"):
    """Grupo electrógeno de 3,6 m: motor, alternador, radiador, escape al techo."""
    s = [B(0, 0, 0, 3.6, 0.22, 1.2, "metal_negro"), B(-0.35, 0, 0.22, 1.7, 0.95, 0.8, m), B(-0.35, 0, 1.17, 1.5, 0.22, 0.5, m), T_(0.5, 0, 0.75, [[0, 0], [0.42, 0], [0.45, 0.05], [0.45, 0.95], [0.36, 1.05], [0, 1.05]], m, "x", 22), B(-1.5, 0, 0.22, 0.35, 1.25, 1.15, "metal_negro"), B(-1.69, 0, 0.3, 0.03, 1.1, 1.0, "gris_oscuro"), B(1.45, 0.45, 0.22, 0.5, 1.3, 0.3, "gris_electrico"), DB("hmi_2", 1.45, 0.606, 1.1, 0.4, 0.28), SG([-0.6, 1.35, -0.2], [-0.6, 2.95, -0.2], 0.16, "acero_cepillado"), INV(0, 0, 0, 3.6, 1.5, 1.2)] + [B(-1.0 + i * 0.26, 0.41, 0.95, 0.16, 0.2, 0.06, "acero_estructura") for i in range(6)] + [SG([-1.1, 0.5, 0.45], [0.4, 0.5, 0.45], 0.05, "caño_rojo")]
    pon(M, s, x, z, y, rot, tag="maquina"); a = math.radians(rot); M.cartel("GRUPO " + n, x + 0.9 * math.cos(a) - 0.47 * math.sin(a), z + 0.9 * math.sin(a) + 0.47 * math.cos(a), y + 0.85, rot, 0.6, 0.2, "cartel_amarillo")
def caldera(M, x, z, y=0, rot=0):
    s = [T_(-1.3, 0, 1.05, [[0, 0], [0.75, 0], [0.8, 0.06], [0.8, 2.5], [0.75, 2.56], [0, 2.56]], "chapa_crema", "x", 26), B(-0.8, 0, 0, 0.3, 0.4, 1.3, "metal_negro"), B(0.8, 0, 0, 0.3, 0.4, 1.3, "metal_negro"), T_(-1.36, 0, 1.0, [[0, 0], [0.3, 0], [0.3, 0.06], [0, 0.06]], "metal_negro", "x", 20), SG([0.6, 1.8, 0], [0.6, 2.95, 0], 0.28, "acero_cepillado"), B(-1.42, 0.0, 0.92, 0.02, 0.14, 0.14, "vent_naranja"), INV(0, 0, 0, 2.7, 1.9, 1.6), T_(0.1, 0.84, 1.25, [[0, 0], [0.11, 0], [0.11, 0.05], [0, 0.05]], "equipo_blanco", "z", 16), T_(-0.3, 0.84, 1.25, [[0, 0], [0.11, 0], [0.11, 0.05], [0, 0.05]], "equipo_blanco", "z", 16)] + [T_(-0.7 + i * 0.7, 0, 1.05, [[0.81, 0], [0.82, 0.02], [0.81, 0.04]], "acero_cepillado", "x", 26) for i in range(3)]
    pon(M, s, x, z, y, rot, tag="maquina"); V.hz(M, x, z, y + 1.0, rot, -1.7, 0, 7, (1.0, 0.45, 0.12), sigue=1, r_=3)
def bomba_agua(M, x, z, y=0, rot=0, m="caño_azul"): pon(M, [B(0, 0, 0, 1.3, 0.14, 0.6, "hormigon_claro"), T_(-0.55, 0, 0.42, [[0, 0], [0.2, 0], [0.22, 0.04], [0.22, 0.6], [0.14, 0.7], [0, 0.7]], m, "x", 18), T_(0.28, 0, 0.42, [[0, 0], [0.26, 0], [0.28, 0.05], [0.28, 0.16], [0, 0.2]], "acero_estructura", "x", 20), SG([0.38, 0.6, 0], [0.38, 1.5, 0], 0.14, m), T_(0.38, 0, 1.1, [[0.12, 0], [0.12, 0.04], [0.0, 0.04]], "caño_rojo", lados=14), INV(0, 0, 0, 1.3, 1.0, 0.6)], x, z, y, rot, tag="maquina")
def filtro_arena(M, x, z, y=0): pon(M, [T_(0, 0, 0.1, [[0, 0], [0.5, 0.02], [0.6, 0.2], [0.6, 1.0], [0.45, 1.3], [0, 1.4]], "chapa_azul", lados=22), C(0, 0, 1.45, 0.24, 0.2, "metal_negro"), T_(0, 0, 0, [[0.5, 0], [0.5, 0.14], [0, 0.14]], "metal_negro", lados=18), SG([0.6, 0.6, 0], [0.9, 0.6, 0], 0.1, "caño_blanco"), CIN(0, 0, 0, 1.2, 1.7), T_(0.0, 0.58, 1.05, [[0, 0], [0.08, 0], [0.08, 0.05], [0, 0.05]], "equipo_blanco", "z", 14)], x, z, y, 0, tag="maquina")
def tablero(M, x, z, y=0, rot=0, k=1): pon(M, [B(0, -0.12, 0, 0.9, 2.05, 0.4, "gris_electrico"), DB("tablero_luz_%d" % k, 0, 0.084, 0.18), INV(0, -0.1, 0, 0.9, 2.05, 0.4), B(0, -0.12, 2.05, 0.9, 0.06, 0.42, "metal_negro")], x, z, y, rot, tag="tablero")
# ---------------------------------------------------------------- terraza
def pergola(M, x, z, w=6.0, d=4.0, y=0, h=2.7):
    for a in (-1, 1):
        for b in (-1, 1): M.caja(x + a * (w / 2 - 0.1), z + b * (d / 2 - 0.1), y, 0.16, h, 0.16, "madera_oscura", True, 0, "columna")
        M.caja(x, z + a * (d / 2 - 0.1), y + h, w + 0.3, 0.16, 0.12, "madera_oscura", False, 0, "viga")
    [M.caja(x - w / 2 + 0.2 + i * (w - 0.4) / 9, z, y + h + 0.16, 0.08, 0.12, d + 0.4, "madera_clara", False, 0, "viga") for i in range(10)]; [M.P("sph", x - w / 2 + 0.4 + i * (w - 0.8) / 7, z + (-1) ** i * d * 0.3, y + h - 0.12, 0.1, 0.12, 0.1, "farol_on", False, 0, "luminaria") for i in range(8)]; [M.luz("foco", x + a * w / 4, z, y + h - 0.2, 30, list(CAL), 7) for a in (-1, 1)]
def claraboya(M, x, z, w, d, y=0, h=0.95):
    """Claraboya del patio de abajo: caja baja de vidrio que brilla; sirve de cobertura."""
    M.caja(x, z, y, w, 0.4, d, "hormigon_claro", False, 0, "claraboya"); M.caja(x, z, y + 0.4, w - 0.1, h - 0.4, d - 0.1, "vidrio_luz", False, 0, "claraboya"); M.bloque(x, z, y, w, h, d, tag="claraboya", a_proposito=True); n = max(1, round(w / 1.4)); m_ = max(1, round(d / 1.4))
    [M.caja(x - w / 2 + 0.05 + i * (w - 0.1) / n, z, y + 0.4, 0.06, h - 0.38, d - 0.06, "metal_negro", False, 0, "marco") for i in range(n + 1)]; [M.caja(x, z - d / 2 + 0.05 + i * (d - 0.1) / m_, y + 0.4, w - 0.06, h - 0.38, 0.06, "metal_negro", False, 0, "marco") for i in range(m_ + 1)]; M.luz("panel", x, z, y + h + 0.15, 26 * w * d / 8, [1.0, 0.86, 0.66], 8, w=w * 0.8, d=d * 0.8, sigue=1)
def cantero_largo(M, x, z, w, d=1.1, y=0, k=1, arbol=0, h=0.5):
    """Cantero de hormigón con plantas (dibujo cruzado) y árboles."""
    M.caja(x, z, y, w, h, d, "hormigon_claro", True, 0, "cantero", a_proposito=True); M.caja(x, z, y + h, w - 0.2, 0.012, d - 0.2, "tierra", False, 0, "cantero"); along = w >= d; L = max(w, d); n = max(1, round(L / 1.2))
    a = min(w, d) - 0.36; M.caja(x, z, y + h, (L - 0.3) if along else a, 0.42, a if along else (L - 0.3), "hoja_b", False, 0, "cantero")          # seto recortado
    for i in range(n):
        u = -L / 2 + 0.15 + (L - 0.3) * (i + 0.5) / n
        for q in (0, 180): b = math.radians(q + (0 if along else 90)); M.dib("jardin_%d" % (1 + (i + k) % 3), x + (u if along else 0) - math.sin(b) * (a / 2 + 0.006), z + (0 if along else u) + math.cos(b) * (a / 2 + 0.006), y + h + 0.005, q + (0 if along else 90), (L - 0.3) / n, 0.4)
    for i in range(arbol): u = -L / 2 + L * (i + 0.5) / arbol; F.planta(M, x + (u if along else 0), z + (0 if along else u), y + h - 0.02, 2.4, "ficus" if i % 2 else "palmera", None) if False else arbolito(M, x + (u if along else 0), z + (0 if along else u), y + h, 2.6 + 0.3 * (i % 2))
def arbolito(M, x, z, y, h=2.6):
    r = M.rnd; s = [SG([0, 0, 0], [0.06, h * 0.55, 0.03], 0.12, "tronco")] + [SG([0.05, h * (0.35 + 0.05 * i), 0.02], [0.05 + 0.55 * math.cos(i * 2.1), h * 0.72, 0.55 * math.sin(i * 2.1)], 0.05, "tronco") for i in range(3)]
    s += [E(0.45 * math.cos(i * 1.26) * (i > 0), 0.45 * math.sin(i * 1.26) * (i > 0), h * (0.5 + 0.09 * (i % 3)), r.uniform(0.9, 1.2), r.uniform(0.7, 0.95), r.uniform(0.9, 1.2), ["hoja_a", "hoja_b", "hoja_c"][i % 3]) for i in range(6)]; M.mueble([dict(q, colgado=True) for q in s], x, z, y, r.uniform(0, 360), False, "planta"); M.bloque(x, z, y, 0.2, 2.0, 0.2, tag="planta")
def equipo_aire(M, x, z, y=0, rot=0): pon(M, [B(0, 0, 0, 3.0, 0.18, 1.8, "acero_estructura"), B(0, 0, 0.18, 2.9, 1.5, 1.7, "chapa_gris"), INV(0, 0, 0, 3.0, 2.0, 1.8)] + [T_(a * 0.72, 0, 1.68, [[0, 0], [0.55, 0], [0.6, 0.02], [0.6, 0.18], [0.52, 0.18], [0.5, 0.06], [0, 0.06]], "metal_negro", lados=20) for a in (-1, 1)] + [B(0, 0.855, 0.35 + 0.2 * i, 2.6, 0.04, 0.012, "metal_pintado") for i in range(6)], x, z, y, rot, tag="maquina")
def bici_fija(M, x, z, y=0, rot=0, m="cont_rojo"):
    """Bicicleta de spinning."""
    s = [B(0, -0.45, 0, 0.5, 0.07, 0.1, "metal_negro"), B(0, 0.45, 0, 0.5, 0.07, 0.1, "metal_negro"), B(0, 0, 0.05, 0.08, 0.06, 0.95, m), T_(-0.04, 0.32, 0.42, [[0, 0], [0.26, 0], [0.26, 0.07], [0, 0.07]], "acero_cepillado", "x", 22), SG([0, 0.1, -0.35], [0, 0.95, -0.42], 0.05, m), SG([0, 0.1, 0.1], [0, 0.55, -0.1], 0.06, m), SG([0, 0.55, -0.1], [0, 0.75, 0.38], 0.06, m), SG([0, 0.42, 0.32], [0, 1.08, 0.46], 0.05, m), B(0, -0.44, 0.95, 0.2, 0.06, 0.28, "metal_negro"), B(0, 0.52, 1.06, 0.46, 0.04, 0.05, "metal_negro"), B(0, 0.46, 1.1, 0.2, 0.13, 0.02, "pantalla_verde"), INV(0, 0, 0, 0.5, 1.15, 1.1)]
    pon(M, s, x, z, y, rot, tag="maquina")
# ---------------------------------------------------------------- muelles
def camion(M, x, z, y=0, rot=0, m="equipo_blanco", caja="cont_azul", L=6.4, abierto=True):
    """Camión de reparto de 8,6 m; cola hacia −x (rot 0), cabina hacia +x. Con la caja abierta se ve la carga."""
    r = M.rnd; h = 2.3; x0 = -4.3; e = 0.05; s = [B(x0 + L / 2, 0, 0.62, L + 0.1, 0.12, 2.1, "metal_negro"), B(x0 + L / 2, 0, 0.74, L, 0.05, 2.2, "madera_palet"), B(x0 + L / 2, 0, 0.74 + h - 0.6, L, 0.05, 2.2, caja), B(x0 + L - 0.03, 0, 0.74, e, h - 0.6, 2.2, caja)] + [B(x0 + L / 2, q * 1.08, 0.74, L, h - 0.6, e, caja) for q in (-1, 1)]
    s += [B(3.0, 0, 0.45, 1.5, 0.75, 2.1, m), B(2.85, 0, 1.2, 1.2, 0.95, 2.0, m), B(3.46, 0, 1.28, 0.02, 0.66, 1.8, "vidrio_oscuro"), B(3.8, 0, 0.45, 0.12, 0.3, 2.16, "metal_negro"), INV(-0.2, 0, 0, 8.4, 2.45, 2.2)] + [B(3.77, q * 0.8, 0.8, 0.03, 0.18, 0.34, "farol_on") for q in (-1, 1)] + [B(2.95, q * 1.005, 1.3, 0.7, 0.55, 0.02, "vidrio_oscuro") for q in (-1, 1)]
    s += [T_(u, q * 0.92 - 0.14, 0.45, [[0, 0], [0.45, 0], [0.45, 0.28], [0, 0.28]], "goma", "z", 18) for u in (2.9, -2.6) for q in (-1, 1)] + [T_(u, q * 0.92 - 0.15, 0.45, [[0, 0], [0.22, 0], [0.22, 0.3], [0, 0.3]], "acero_cepillado", "z", 12) for u in (2.9, -2.6) for q in (-1, 1)] + [B(x0 - 0.02, q * 0.95, 0.5, 0.05, 0.12, 0.25, "led_rojo") for q in (-1, 1)]
    if abierto: s += [q for i in range(3) for j in (-0.5, 0.5) for q in (B(x0 + 0.7 + i * 1.3, j, 0.79, 1.1, 0.9 + 0.3 * ((i + (j > 0)) % 2), 0.9, "carton"), DB("bultos_%d" % r.randint(1, 4), x0 + 0.145 + i * 1.3, j, 0.82, 0.88, 0.8, rot=90))]
    else: s += [B(x0 + 0.03, 0, 0.74, 0.04, h - 0.6, 2.2, "chapa_gris")]
    pon(M, s, x, z, y, rot, tag="vehiculo", botin="caja_carton", dim=(L, 1.2, 2.0))
def almohadilla(M, x, z, y=0):
    """Topes de goma y luces de una dársena (pared este)."""
    [M.caja(x - 0.1, z + q * 1.42, y + 0.25, 0.12, 0.7, 0.2, "goma", False, 0, "marco") for q in (-1, 1)]; M.caja(x - 0.07, z + 1.72, y + 1.55, 0.08, 0.5, 0.2, "metal_negro", False, 0, "marco"); M.caja(x - 0.12, z + 1.72, y + 1.84, 0.03, 0.12, 0.12, "led_verde", False, 0, "luminaria"); M.caja(x - 0.12, z + 1.72, y + 1.64, 0.03, 0.12, 0.12, "led_rojo", False, 0, "luminaria")
