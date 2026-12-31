"""TREN DE CARGA XL (31/12/2026): tren blindado gigante que corre por un túnel. Mapa propio (OPERACIONES), por vagones: de 4 a 8, y en cualquier orden.
Pedido del dueño: «no es un tren común chico, es grande, ancho y tiene obstáculos y es modular… que sea un mapa jugable cientos de veces».

El tren va hacia el este (x +). Cada vagón mide 20 m de paso: 17,6 de caja y 2,4 de fuelle (con dos portales de tres pasos abajo y uno arriba, al norte).
   COLA (atacantes) → vagones del medio (los seis tipos de abajo, en el orden que toque) → LOCOMOTORA (defensores)
Todos los vagones tienen los mismos portales: cualquiera se engancha con cualquiera, así que cada uno se hornea UNA vez y los largos y órdenes salen gratis.

Dos geometrías de la misma cosa, como en el avión: mapa*.json la detallada (al horno) y liviano (caras planas: lo único que dibuja el teléfono).
Uso: python3 tools/mapas/tren_carga.py && python3 tools/mapas/validar.py tren_carga"""
import itertools, json, math, os, random, sys
from kit import Mapa, RAIZ
import carga
from carga import cara, Lcaja, Lbarra, tornillo, giro, cincha, solido, lona, madera, armas

PASO, CAJA = 20.0, 17.6                                                # de vagón a vagón; largo de la caja (lo demás es el fuelle)
AN = 6.0                                                               # medio ancho
PERFIL = [(6.0, 0.0), (6.0, 4.75), (5.35, 5.45), (3.6, 6.0), (0.0, 6.3)]     # medio corte del vagón (z, y): pared recta y techo en arco
ARCO = [(-z, y) for z, y in PERFIL] + PERFIL[-2::-1]
YP, ZP = 2.75, 3.85                                                    # pasarela: altura y borde de adentro
CENTRO, CZ, CA = 1.9, 3.95, 0.78                                       # portales: medio ancho del paso central; centro y medio ancho de los de los costados
MEDIO = ["contenedores", "grua", "estanterias", "misil", "maquinas", "blindado"]      # los seis del medio
NOMBRE = {"cola": "Cola", "contenedores": "Contenedores", "grua": "Puente grúa", "estanterias": "Depósito", "misil": "Vagón del misil", "maquinas": "Usina", "blindado": "Blindado", "loco": "Locomotora"}
LARGOS = {4: ["contenedores", "misil"], 5: ["contenedores", "misil", "maquinas"], 6: ["contenedores", "grua", "misil", "maquinas"],
          7: ["contenedores", "grua", "misil", "blindado", "maquinas"], 8: ["contenedores", "grua", "estanterias", "misil", "blindado", "maquinas"]}
OSC, COS, AMA = "tren_pared", "tren_costilla", "amarillo_grua"

M = L = R = None
class W:                                                               # el vagón que se está armando
    x = 0.0; tipo = ""; n = 0

def pz(x, z, y, w, h, d, m, sol=False, rot=0, caras=None, ho=0.08, de=1.0, n="pieza", tag="mueble"):
    """Una caja en las dos geometrías (y en la colisión, si va). x desde la punta del vagón."""
    M.caja(W.x + x, z, y, w, h, d, m, False, rot, tag)
    if caras is not None: Lcaja(W.x + x, z, y, w, h, d, rot, caras, ho, de, n)
    if sol: M.bloque(W.x + x, z, y, w, h, d, rot, tag="cajon" if tag == "mueble" else tag, a_proposito=True, metal=True)
def solo(x, z, y, w, h, d, m, rot=0, tag="mueble"): M.caja(W.x + x, z, y, w, h, d, m, False, rot, tag)      # sólo en la foto
def barra(a, b, d, m, fino=True, tag="mueble", ho=0.05, lados=3):
    a, b = [W.x + a[0], a[1], a[2]], [W.x + b[0], b[1], b[2]]; M.seg(a, b, d, m, tag, True)
    if fino: Lbarra(a, b, d, ho, 1.0, tag, lados)
def cano(a, b, d, m, fino=False, tag="cano"):
    a, b = [W.x + a[0], a[1], a[2]], [W.x + b[0], b[1], b[2]]; M.seg(a, b, d, m, tag)
    if fino: Lbarra(a, b, d * 0.9, 0.05, 1.0, tag, 3)
def B(f, x, z, *a, **k): f(W.x + x, z, *a, **k)                        # los bultos de carga.py, desde la punta del vagón

def en(i, t, o=0.0):
    (z0, y0), (z1, y1) = ARCO[i], ARCO[i + 1]; dz, dy = z1 - z0, y1 - y0; q = math.hypot(dz, dy); return z0 + dz * t + dy / q * o, y0 + dy * t - dz / q * o
def chapa(i, t0, t1, x0, x1, o, m, tag="pared", e=0.0):
    """Placa apoyada en la pared o en el techo, a `o` m hacia adentro (con canto si e > 0)."""
    P = [(x0, t0), (x1, t0), (x1, t1), (x0, t1)]; G = lambda oo: [[W.x + x, *en(i, t, oo)[::-1]] for x, t in P]; V = G(o); F = [[0, 1, 2, 3]]
    if e > 0: V += G(o - e); F += [[4 + k, 4 + (k + 1) % 4, (k + 1) % 4, k] for k in range(4)]
    M.malla(V, F, m, tag)

# ================================================================ la caja del vagón
LUCES = []                                                             # tubos y balizas (el visor los usa como luces)
def baliza(x, z, y, mira):
    dx = mira; pz(x, z, y, 0.10, 0.30, 0.22, "metal_negro", caras=None, tag="baliza"); pz(x + dx * 0.08, z, y + 0.05, 0.09, 0.20, 0.16, "baliza_roja", caras=None, tag="baliza")
    for q in (0.09, 0.15, 0.21): solo(x + dx * 0.13, z, y + q, 0.012, 0.012, 0.2, "metal_negro", tag="baliza")
    Lcaja(W.x + x + dx * 0.04, z, y, 0.2, 0.30, 0.22, 0, "nsab" + ("e" if dx > 0 else "o"), 0.08, 1.4, "baliza"); M.luz("foco", W.x + x + dx * 0.34, z, y + 0.15, 40, [1.0, 0.05, 0.03], 6.5, radio=0.07); LUCES.append(["r", round(W.x + x + dx * 0.34, 2), round(y + 0.15, 2), z])
def tubo(x, s):
    """Tubo blanco largo, inclinado con el techo."""
    z, y, an = s * 3.35, 5.80, 14 * s
    M.P("box", W.x + x, z, y - 0.05, 2.0, 0.10, 0.34, "metal_negro", False, 0, "luminaria", r3=[an, 0]); M.P("box", W.x + x, z - s * 0.01, y - 0.085, 1.86, 0.05, 0.20, "tubo_blanco", False, 0, "luminaria", r3=[an, 0])
    for q in (-0.98, 0.98): M.P("box", W.x + x + q, z, y - 0.09, 0.05, 0.13, 0.32, "metal_negro", False, 0, "luminaria", r3=[an, 0])
    Lcaja(W.x + x, z, y - 0.09, 2.0, 0.14, 0.34, 0, "nsoeb", 0.08, 1.2, "tubo"); M.luz("panel", W.x + x, z, y - 0.14, 150, [0.90, 0.96, 1.0], 11.0, largo=1.8, sigue=True); LUCES.append(["b", round(W.x + x, 2), y - 0.14, z])

def baranda(a, b, y, sube=None, z=True):
    """Baranda amarilla (frena los cuerpos, no las balas). a, b: (x, z) desde la punta del vagón; sube: altura del otro extremo."""
    y1 = y if sube is None else sube; Lg = math.dist(a, b); n = max(1, round(Lg / 2.0)); Q = lambda k, h: [a[0] + (b[0] - a[0]) * k / n, y + (y1 - y) * k / n + h, a[1] + (b[1] - a[1]) * k / n]
    for k in range(n + 1): barra(Q(k, 0), Q(k, 1.08), 0.05, AMA, tag="baranda")
    for h, d in ((1.08, 0.06), (0.56, 0.04)): barra(Q(0, h), Q(n, h), d, AMA, tag="baranda", lados=3 if h > 1 else 2)
    tr = 1 if sube is None else max(2, math.ceil(Lg / 0.8)); an = math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))
    if sube is None: solo((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, y, Lg, 0.12, 0.02, AMA, an, "baranda"); f = [[W.x + a[0], y, a[1]], [W.x + b[0], y, b[1]], [W.x + b[0], y + 0.12, b[1]], [W.x + a[0], y + 0.12, a[1]]]; cara(f, 0.05, 1.0, "rodapie"); cara(f[::-1], 0.05, 1.0, "rodapie")
    for k in range(tr):
        t0, t1 = k / tr, (k + 1) / tr; tm = (t0 + t1) / 2; ya, yb = y + (y1 - y) * t0, y + (y1 - y) * t1
        M.bloque(W.x + a[0] + (b[0] - a[0]) * tm, a[1] + (b[1] - a[1]) * tm, min(ya, yb), Lg / tr + 0.02, 1.08 + abs(yb - ya), 0.09, an, jugador=True, tag="baranda")

def pasarela(s, x0, x1, abre=(), libre0=False, libre1=False):
    """Pasarela de rejilla contra la pared s (−1 norte, 1 sur). abre: tramos (a, b) sin baranda (la boca de la escalera o el puente)."""
    z0, z1 = sorted((s * ZP, s * (AN - 0.02))); M.piso(W.x + x0, z0, W.x + x1, z1, YP, "tren_rejilla", "Pasarela", losa=0); zc = (z0 + z1) / 2; w = z1 - z0
    solo((x0 + x1) / 2, zc, YP - 0.05, x1 - x0, 0.045, w, "tren_rejilla", tag="losa"); M.bloque(W.x + (x0 + x1) / 2, zc, YP - 0.16, x1 - x0, 0.15, w, tag="losa", metal=True)
    n = round((x1 - x0) / 1.1)
    for k in range(n + 1): solo(x0 + (x1 - x0) * k / n, zc, YP - 0.17, 0.08, 0.12, w, COS, tag="losa")
    barra([x0, YP - 0.10, s * (ZP + 0.05)], [x1, YP - 0.10, s * (ZP + 0.05)], 0.18, AMA, False, "losa")
    cara([[W.x + x0, YP, z1], [W.x + x1, YP, z1], [W.x + x1, YP, z0], [W.x + x0, YP, z0]], 0.05, 1.0, "pasarela"); cara([[W.x + x0, YP - 0.17, z0], [W.x + x1, YP - 0.17, z0], [W.x + x1, YP - 0.17, z1], [W.x + x0, YP - 0.17, z1]], 0.05, 0.7, "pasarela")
    f = [[W.x + x0, YP - 0.17, s * ZP], [W.x + x1, YP - 0.17, s * ZP], [W.x + x1, YP, s * ZP], [W.x + x0, YP, s * ZP]]; cara(f if s < 0 else f[::-1], 0.05, 1.0, "pasarela")
    for k in range(round((x1 - x0) / 4.4) + 1):                         # ménsulas a la pared
        x = min(x1 - 0.1, x0 + 0.1 + k * 4.4); barra([x, YP - 0.16, s * (ZP + 0.35)], [x, 1.95, s * (AN - 0.1)], 0.09, COS, tag="mensula")
    c = x0
    for a, b in sorted(abre) + [(x1, x1)]:
        if a - c > 0.2: baranda((c, s * (ZP + 0.05)), (a, s * (ZP + 0.05)), YP)
        c = b
    for x, l in ((x0, libre0), (x1, libre1)):
        if not l: baranda((x + (0.05 if x == x0 else -0.05), s * (ZP + 0.05)), (x + (0.05 if x == x0 else -0.05), s * (AN - 0.1)), YP)

def escalera(s, x0, sube):
    """Escalera pegada al borde de la pasarela, con descanso. sube: 1 al este, −1 al oeste. Devuelve el tramo que queda abierto en la baranda."""
    LE, AE, LD = 4.3, 1.4, 1.75; z0, z1 = sorted((s * (ZP - AE), s * ZP)); a, b = (x0, x0 + LE) if sube > 0 else (x0 + LD, x0 + LD + LE); d0 = b if sube > 0 else x0
    M.escalera(W.x + a, z0, W.x + b, z1, 0.0, YP, "e" if sube > 0 else "o", m="tren_rejilla", m_estr=AMA, barandas="", n="Escalera")
    zi = s * (ZP - AE + 0.04); x_ = (lambda t: a + (b - a) * t) if sube > 0 else (lambda t: b - (b - a) * t); baranda((x_(0.0), zi), (x_(1.0), zi), 0.0, YP)
    zq = s * (ZP - 0.03); tr = 5                                        # del lado de la pasarela alcanza con que no se caiga
    for k in range(tr): t0, t1 = k / tr, (k + 1) / tr; M.bloque(W.x + x_((t0 + t1) / 2), zq, YP * t0, LE / tr + 0.02, 1.0 + YP / tr if YP * t0 + 1.0 + YP / tr < YP + 1.1 else YP + 1.1 - YP * t0, 0.06, jugador=True, tag="baranda")
    np_ = max(2, math.ceil(YP / 0.177 - 0.01))                         # los escalones, en la geometría mínima
    for k in range(np_):
        u0, u1 = x_(k / np_), x_((k + 1) / np_); y = YP * (k + 1) / np_; u, v = min(u0, u1), max(u0, u1)
        cara([[W.x + u, y, z1], [W.x + v, y, z1], [W.x + v, y, z0], [W.x + u, y, z0]], 0.05, 1.0, "escalon"); cara([[W.x + u, y - 0.05, z0], [W.x + v, y - 0.05, z0], [W.x + v, y - 0.05, z1], [W.x + u, y - 0.05, z1]], 0.05, 0.4, "escalon"); f = [[W.x + u0, y - 0.09, z0], [W.x + u0, y - 0.09, z1], [W.x + u0, y, z1], [W.x + u0, y, z0]]; cara(f if sube > 0 else f[::-1], 0.05, 0.8, "escalon")
    for z in (z0 + 0.03, z1 - 0.03): Lbarra([W.x + x_(0.0), 0.02, z], [W.x + x_(1.0), YP - 0.08, z], 0.14, 0.05, 0.8, "zanca", 3)
    M.piso(W.x + d0, z0, W.x + d0 + LD, z1, YP, "tren_rejilla", "Descanso", losa=0); solo(d0 + LD / 2, (z0 + z1) / 2, YP - 0.05, LD, 0.045, AE, "tren_rejilla", tag="losa"); 
    xc = d0 + LD / 2; pz(xc, (z0 + z1) / 2, 0, LD - 0.12, YP - 0.17, AE - 0.10, "gris_electrico", True, caras="nsoe", ho=0.06, de=1.1, n="armario")      # abajo del descanso: un armario cerrado (nada de rincones)
    zf = zi - s * 0.008; [solo(xc + q * 0.31, zf, 0.12, 0.58, 2.2, 0.012, "avion_panel") for q in (-1, 1)]; [solo(xc + q * 0.07, zf - s * 0.02, 1.0, 0.03, 0.24, 0.03, "acero_brillo") for q in (-1, 1)]; solo(xc, zf - s * 0.006, 0.02, LD - 0.12, 0.09, 0.012, "franja_peligro"); [solo(xc + q * 0.31, zf - s * 0.004, 1.75 + j * 0.07, 0.4, 0.025, 0.012, "metal_negro") for q in (-1, 1) for j in range(5)]
    Lcaja(W.x + d0 + LD / 2, (z0 + z1) / 2, YP - 0.17, LD, 0.17, AE, 0, "nsoeab", 0.05, 1.0, "pasarela"); baranda((d0, zi), (d0 + LD, zi), YP); xe = d0 + LD - 0.05 if sube > 0 else d0 + 0.05; baranda((xe, zi), (xe, s * ZP), YP)
    return (d0, d0 + LD)

def puente(x0, x1):
    """Puente que cruza por arriba, de pasarela a pasarela."""
    M.piso(W.x + x0, -ZP, W.x + x1, ZP, YP, "tren_rejilla", "Puente", losa=0); xc, w = (x0 + x1) / 2, x1 - x0
    solo(xc, 0, YP - 0.05, w, 0.045, 2 * ZP, "tren_rejilla", tag="losa"); M.bloque(W.x + xc, 0, YP - 0.16, w, 0.15, 2 * ZP, tag="losa", metal=True); Lcaja(W.x + xc, 0, YP - 0.17, w, 0.17, 2 * ZP, 0, "oeab", 0.05, 1.0, "pasarela")
    for x in (x0 + 0.06, x1 - 0.06): barra([x, YP - 0.12, -ZP], [x, YP - 0.12, ZP], 0.2, AMA, False, "losa"); baranda((x, -ZP), (x, ZP), YP)
    for k in range(7): solo(xc, -ZP + 0.5 + k * (2 * ZP - 1) / 6, YP - 0.17, w, 0.12, 0.08, COS, tag="losa")

def escudo(x, s, adentro):
    """Plancha de blindaje parada en la pasarela: corta la línea de tiro y hace de reparo. Se pasa por el otro medio ancho."""
    z = s * (ZP + 0.45 if adentro else AN - 0.42); pz(x, z, YP, 0.09, 1.35, 0.76, "caja_verde", True, caras="nsoea", ho=0.06, de=1.2, n="escudo"); [solo(x + q, z, YP + y, 0.03, 0.05, 0.72, COS) for q in (-0.06, 0.06) for y in (0.15, 0.65, 1.2)]
    solo(x, z, YP + 0.9, 0.095, 0.16, 0.76, "franja_peligro")

PUERTA = (2.0, 2.95)                                                   # portón lateral abierto: medio ancho y alto
def pared(s, xa, xb, porton=None, rot=""):
    """Pared de chapa plegada con costillas, larguero, zócalo de peligro y número de vagón. porton: x del centro de la abertura al túnel."""
    zc = s * (AN + 0.09); i = 0 if s < 0 else len(ARCO) - 2; H = 4.75; tr = [(xa, xb, 0.0, H)]
    if porton: a, b = porton - PUERTA[0], porton + PUERTA[0]; tr = [(xa, a, 0, H), (b, xb, 0, H), (a, b, PUERTA[1], H)]
    for a, b, y0, y1 in tr:
        if b - a < 0.05: continue
        solo((a + b) / 2, zc, y0, b - a, y1 - y0, 0.16, OSC, tag="pared"); M.bloque(W.x + (a + b) / 2, zc, y0, b - a, y1 - y0, 0.16, tag="pared", metal=True); z = s * (AN + 0.005)
        f = [[W.x + a, y0, z], [W.x + b, y0, z], [W.x + b, y1, z], [W.x + a, y1, z]]; cara(f if s < 0 else f[::-1], 0.10, 1.0, "pared")
        n = int((b - a) / 0.42)                                        # pliegues verticales
        for k in range(n):
            x = a + (k + 0.5) * (b - a) / n; solo(x, s * (AN - 0.015), y0 + (0.34 if y0 == 0 else 0.05), 0.20, y1 - y0 - (0.40 if y0 == 0 else 0.1), 0.045, OSC, tag="panel")
        if y0 == 0: solo((a + b) / 2, s * (AN - 0.03), 0.0, b - a, 0.30, 0.07, COS, tag="panel"); solo((a + b) / 2, s * (AN - 0.068), 0.05, b - a - 0.1, 0.16, 0.006, "franja_peligro", tag="piso_pintado")
        for y in (1.55, 3.2):
            if y0 < y < y1: solo((a + b) / 2, s * (AN - 0.05), y, b - a, 0.10, 0.06, COS, tag="larguero")
    if porton:                                                         # el portón corrido, su marco amarillo y negro y la baranda
        a, b = porton - PUERTA[0], porton + PUERTA[0]; h = PUERTA[1]
        for x in (a - 0.09, b + 0.09): pz(x, s * (AN + 0.02), 0, 0.20, h + 0.18, 0.34, "franja_peligro", True, caras="nsoe", ho=0.05, n="marco", tag="marco")
        pz(porton, s * (AN + 0.02), h, 2 * PUERTA[0], 0.18, 0.34, "franja_peligro", caras="nsb", ho=0.05, n="marco", tag="marco"); solo(porton, s * (AN - 0.10), h + 0.24, 5.4, 0.10, 0.10, "acero_brillo", tag="riel")
        for y, d in ((1.05, 0.09), (0.62, 0.05), (0.25, 0.05)): barra([a, y, s * (AN + 0.02)], [b, y, s * (AN + 0.02)], d, AMA, tag="baranda")
        for k in (1, 2): barra([a + k * (b - a) / 3, 0, s * (AN + 0.02)], [a + k * (b - a) / 3, 1.05, s * (AN + 0.02)], 0.06, AMA, tag="baranda")
        M.bloque(W.x + porton, s * (AN + 0.09), 0, 2 * PUERTA[0], h, 0.16, jugador=True, tag="baranda")
def costillas(xs, porton_n=None, porton_s=None):
    for x in xs:
        for i in range(len(ARCO) - 1):
            p = porton_n if i == 0 else porton_s if i == len(ARCO) - 2 else None
            t0 = 0.0
            if p and abs(x - p) < PUERTA[0] + 0.2: t0 = (PUERTA[1] + 0.2) / 4.75
            lo, hi = (t0, 1.0) if i == 0 else (0.0, 1.0 - t0) if i == len(ARCO) - 2 else (0, 1)
            chapa(i, lo, hi, x - 0.11, x + 0.11, 0.24, COS, "cuaderna", 0.24); chapa(i, lo, hi, x - 0.17, x + 0.17, 0.035, COS, "cuaderna", 0.035); chapa(i, lo, hi, x - 0.15, x + 0.15, 0.255, COS, "cuaderna", 0.02)
            lg = math.dist(ARCO[i], ARCO[i + 1])
            for q in range(int(lg * (hi - lo) / 0.45)): z, y = en(i, lo + (q + 0.5) * 0.45 / lg, 0.26); [M.P("sph", W.x + x + v, z, y - 0.014, 0.028, 0.028, 0.028, "acero_brillo", False, 0, "tornillo") for v in (-0.09, 0.09)]
            p1, q1, p2, q2 = en(i, lo), en(i, hi), en(i, lo, 0.25), en(i, hi, 0.25); X = W.x + x
            cara([[X - .13, p2[1], p2[0]], [X + .13, p2[1], p2[0]], [X + .13, q2[1], q2[0]], [X - .13, q2[1], q2[0]]], 0.05, 1.0, "costilla"); cara([[X + .13, p2[1], p2[0]], [X + .13, p1[1], p1[0]], [X + .13, q1[1], q1[0]], [X + .13, q2[1], q2[0]]], 0.05, 0.7, "costilla"); cara([[X - .13, p1[1], p1[0]], [X - .13, p2[1], p2[0]], [X - .13, q2[1], q2[0]], [X - .13, q1[1], q1[0]]], 0.05, 0.7, "costilla")
        for s in (-1, 1):                                              # pie de la costilla con franja de peligro
            p = porton_n if s < 0 else porton_s
            if not (p and abs(x - p) < PUERTA[0] + 0.2): solo(x, s * (AN - 0.27), 0.30, 0.235, 1.25, 0.012, "franja_peligro", tag="piso_pintado"); M.bloque(W.x + x, s * (AN - 0.12), 0, 0.26, 4.75, 0.24, tag="pared", metal=True)

def techo(xa, xb, lucarnas=()):
    for i in range(1, len(ARCO) - 2):
        a, b = ARCO[i], ARCO[i + 1]; n = round((xb - xa) / 2.2); w = (xb - xa) / n; lg = math.dist(a, b); alto = i in (3, 4)
        for k in range(n):
            x0, x1 = xa + k * w, xa + (k + 1) * w; luc = alto and any(x0 - 0.01 <= l < x1 for l in lucarnas)
            chapa(i, 0, 1, x0, x1, 0.0, OSC, "techo_losa") if not luc else [chapa(i, *((0.0, 0.72) if i == 3 else (0.28, 1.0)), x0, x1, 0.0, OSC, "techo_losa"), chapa(i, *((0.72, 1.0) if i == 3 else (0.0, 0.28)), x0, x0 + 0.35, 0.0, OSC, "techo_losa"), chapa(i, *((0.72, 1.0) if i == 3 else (0.0, 0.28)), x1 - 0.35, x1, 0.0, OSC, "techo_losa")]
            for q in range(1, max(2, round(lg / 0.8))): t = q / max(2, round(lg / 0.8)); (chapa(i, t - 0.03, t + 0.03, x0, x1, 0.10, COS, "larguero", 0.10) if not luc or (t < 0.7 if i == 3 else t > 0.3) else None)
        f = [[W.x + xa, a[1], a[0]], [W.x + xb, a[1], a[0]], [W.x + xb, b[1], b[0]], [W.x + xa, b[1], b[0]]]; cara(f, 0.08, 0.8, "techo")
    for l in lucarnas:                                                 # lucarna: marco y vidrio; por arriba pasan las luces del túnel
        w = 2.2; k = int((l - xa) / w); xc = xa + (k + 0.5) * w; solo(xc, 0, 6.34, w - 0.7, 0.03, 2.05, "lucarna", tag="techo_losa")
        for q in (-0.68, 0, 0.68): solo(xc, q, 6.24, w - 0.66, 0.07, 0.05, COS, tag="techo_losa")
        for q in (-1, 1): solo(xc + q * (w / 2 - 0.36), 0, 6.17, 0.08, 0.16, 2.1, COS, tag="techo_losa")
        M.luz("panel", W.x + xc, 0, 6.15, 120, [0.75, 0.88, 1.0], 9.0, largo=1.4, sigue=True); LUCES.append(["l", round(W.x + xc, 2), 6.15, 0])
        Lcaja(W.x + xc, 0, 6.17, w - 0.6, 0.12, 2.1, 0, "b", 0.08, 1.2, "lucarna")
    M.bloque(W.x + (xa + xb) / 2, 0, 6.05, xb - xa, 0.5, 9.0, tag="techo")
    for s in (-1, 1): M.bloque(W.x + (xa + xb) / 2, s * 5.55, 5.0, xb - xa, 1.2, 1.6, tag="techo")

def suelo(xa, xb):
    """Piso: chapa antideslizante y rejilla, dos rieles hundidos y las líneas amarillas."""
    M.piso(W.x + xa, -AN, W.x + xb, AN, 0.0, "tren_piso", "Piso", losa=0); Lg = xb - xa; xc = (xa + xb) / 2
    solo(xc, 0, -0.30, Lg, 0.28, 2 * AN, COS, tag="losa")
    for z in (-1.5, 1.5):
        solo(xc, z, 0.0005, Lg, 0.003, 0.22, "metal_negro", tag="piso_pintado"); [solo(xc, z + q, 0.002, Lg, 0.012, 0.035, "acero_brillo", tag="piso_pintado") for q in (-0.05, 0.05)]
    n = round(Lg / 2.2)
    for k in range(n):
        x0 = xa + k * Lg / n; w = Lg / n
        for z0, z1 in ((-5.7, -3.9), (-3.7, -1.72), (-1.28, 1.28), (1.72, 3.7), (3.9, 5.7)):
            solo(x0 + w / 2, (z0 + z1) / 2, 0.001, w - 0.06, 0.008, z1 - z0, "tren_rejilla" if (k + (z0 > 0)) % 2 or abs(z0) < 1.5 else "tren_piso", tag="piso_pintado")
            [tornillo(W.x + x0 + a * w + (0.08 if a == 0 else -0.08), 0.009, z) for a in (0, 1) for z in (z0 + 0.1, z1 - 0.1)]
        for s in (-1, 1): solo(x0 + w / 2, s * 2.62, 0.010, w * 0.62, 0.002, 0.11, "pintura_amarilla", tag="piso_pintado")
        solo(x0, 0, 0.001, 0.05, 0.010, 2 * AN - 0.4, COS, tag="piso_pintado")
    for z0, z1 in ((-AN, -2.0), (-2.0, 2.0), (2.0, AN)):
        for a, b in ((xa, xc), (xc, xb)): cara([[W.x + a, 0, z1], [W.x + b, 0, z1], [W.x + b, 0, z0], [W.x + a, 0, z0]], 0.05, 1.0, "piso")

ABAJO = [(-CZ - CA, -CZ + CA, 2.40), (-CENTRO, CENTRO, 2.95), (CZ - CA, CZ + CA, 2.40)]
ARRIBA = (-5.62, -4.12, YP, YP + 2.12)
def portal(x, mira, arriba=True, central=True, nombre=None):
    """Mampara con tres pasos abajo y uno arriba al norte. mira: hacia qué lado del vagón se ven los carteles y las balizas."""
    e = 0.16; hs = [h for h in ABAJO if central or h[1] != CENTRO]
    def mp(z0, z1, y0, y1):
        if z1 - z0 < 0.02 or y1 - y0 < 0.02: return
        solo(x, (z0 + z1) / 2, y0, e, y1 - y0, z1 - z0, OSC, tag="pared"); M.bloque(W.x + x, (z0 + z1) / 2, y0, e, y1 - y0, z1 - z0, tag="pared", metal=True)
        for q in (-1, 1): X = W.x + x + q * (e / 2 + 0.002); f = [[X, y0, z0], [X, y0, z1], [X, y1, z1], [X, y1, z0]]; cara(f if q < 0 else f[::-1], 0.08, 1.0, "mampara")
    c = -AN
    for z0, z1, h in hs: mp(c, z0, 0, YP - 0.17); mp(z0, z1, h, YP - 0.17) if h < YP - 0.17 else None; c = z1
    mp(c, AN, 0, YP - 0.17)
    yb = YP - 0.17; zc = CENTRO if central else 0.0                     # franja de arriba: el hueco central sube 20 cm más
    mp(-AN, -zc, yb, YP); mp(zc, AN, yb, YP)
    if arriba: a, b, y0, y1 = ARRIBA; mp(-AN, a, YP, 4.75); mp(b, -zc, YP, 2.95); mp(b, 5.98, 2.95, 4.75); mp(a, b, y1, 4.75) if y1 < 4.75 else None
    else: mp(-AN, -zc, YP, 2.95); mp(-AN, AN, 2.95, 4.75)
    mp(zc, AN, YP, 2.95)
    for (za, ya), (zb, yb_) in zip(ARCO[1:-2], ARCO[2:-1]):             # el arco
        X = W.x + x; P = [[X, 4.75, za], [X, 4.75, zb], [X, yb_, zb], [X, ya, za]]
        if abs(ya - 4.75) < 1e-6: P = P[:3]
        if abs(yb_ - 4.75) < 1e-6: P = [P[0], P[1], P[3]]
        V = [[p[0] - e / 2, p[1], p[2]] for p in P] + [[p[0] + e / 2, p[1], p[2]] for p in P]; n = len(P); M.malla(V, [list(range(n)), list(range(n, 2 * n))[::-1]], OSC, "pared")
        cara([[p[0] - e / 2, p[1], p[2]] for p in P], 0.08, 0.8, "mampara"); cara([[p[0] + e / 2, p[1], p[2]] for p in P][::-1], 0.08, 0.8, "mampara")
    M.bloque(W.x + x, 0, 4.75, e, 1.6, 2 * AN, tag="pared", metal=True)
    def marco(z0, z1, y0, y1, an=0.14, m="franja_peligro"):
        for z in (z0 - an / 2, z1 + an / 2): pz(x, z, y0, e + 0.16, y1 - y0 + an, an, m, caras="nsoe", ho=0.05, n="marco", tag="marco")
        pz(x, (z0 + z1) / 2, y1, e + 0.16, an, z1 - z0, m, caras="oeb", ho=0.05, n="marco", tag="marco")
    for z0, z1, h in hs: marco(z0, z1, 0, h, 0.20 if z1 == CENTRO else 0.10); M.accesos.append({"c": [round(W.x + x, 2), round((z0 + z1) / 2, 2)], "w": round(z1 - z0, 2), "alto": h, "y": 0.0, "ori": "v", "tipo": "paso"})
    if arriba: marco(ARRIBA[0], ARRIBA[1], YP, ARRIBA[3], 0.10, AMA); M.accesos.append({"c": [round(W.x + x, 2), round((ARRIBA[0] + ARRIBA[1]) / 2, 2)], "w": round(ARRIBA[1] - ARRIBA[0], 2), "alto": 2.12, "y": YP, "ori": "v", "tipo": "paso"})
    if central:
        for s in (-1, 1):                                              # escuadras en las esquinas de arriba, como en el dibujo
            V = [[W.x + x + q, y, s * z] for q in (-0.15, 0.15) for z, y in ((CENTRO, 2.95), (CENTRO, 2.45), (CENTRO - 0.5, 2.95))]; M.malla(V, [[0, 1, 2], [3, 5, 4], [1, 4, 5, 2]], COS, "marco"); f = V[:3]; cara(f if s > 0 else f[::-1], 0.05, 1.0, "marco"); g = V[3:]; cara(g[::-1] if s > 0 else g, 0.05, 1.0, "marco"); h4 = [V[1], V[4], V[5], V[2]]; cara(h4 if s > 0 else h4[::-1], 0.05, 1.0, "marco")
    xm = x + mira * (e / 2 + 0.03)
    for s in (-1, 1): baliza(x + mira * 0.14, s * 2.45, 3.12, mira)
    if nombre: M.cartel(nombre, W.x + xm, 0, 3.35, 90 if mira < 0 else 270, 2.6, 0.42, "cartel_negro")

def fuelle(xa):
    """Entre vagón y vagón: placa articulada, acordeón de goma y el puentecito de arriba."""
    xb = xa + PASO - CAJA; suelo_ = (xa + xb) / 2; M.piso(W.x + xa, -AN, W.x + xb, AN, 0.0, "tren_piso", "Fuelle", losa=0); solo(suelo_, 0, -0.30, xb - xa, 0.28, 2 * AN, COS, tag="losa"); solo(suelo_, 0, 0.001, xb - xa - 0.4, 0.012, 2 * AN - 1.0, "tren_piso", tag="piso_pintado")
    for x in (xa + 0.30, xb - 0.30): solo(x, 0, 0.012, 0.26, 0.004, 2 * AN - 1.0, "franja_peligro", tag="piso_pintado")
    cano([suelo_, 0.01, -5.4], [suelo_, 0.01, 5.4], 0.09, "acero_brillo"); cara([[W.x + xa, 0, AN], [W.x + xb, 0, AN], [W.x + xb, 0, -AN], [W.x + xa, 0, -AN]], 0.05, 1.0, "piso")
    n = 9
    for i in range(len(ARCO) - 1):
        for k in range(n): x0 = xa + 0.08 + k * (xb - xa - 0.16) / n; chapa(i, -0.01, 1.01, x0, x0 + (xb - xa - 0.16) / n * 0.55, 0.12, "goma", "fuelle", 0.12); chapa(i, 0, 1, x0, x0 + (xb - xa - 0.16) / n, 0.0, "goma", "fuelle")
        a, b = ARCO[i], ARCO[i + 1]; cara([[W.x + xa, a[1], a[0]], [W.x + xb, a[1], a[0]], [W.x + xb, b[1], b[0]], [W.x + xa, b[1], b[0]]], 0.08, 0.8, "fuelle")
    for s in (-1, 1): M.bloque(W.x + suelo_, s * (AN + 0.09), 0, xb - xa, 5.0, 0.16, tag="pared");
    M.bloque(W.x + suelo_, 0, 5.4, xb - xa, 1.0, 2 * AN, tag="techo")
    pasarela(-1, xa, xb, libre0=True, libre1=True)
    solo(suelo_, 0, 5.62, 0.9, 0.09, 0.5, "metal_negro", tag="luminaria"); solo(suelo_, 0, 5.60, 0.78, 0.03, 0.38, "lampara_calida", tag="luminaria"); M.luz("panel", W.x + suelo_, 0, 5.55, 70, [1.0, 0.82, 0.55], 7.0, largo=0.7); LUCES.append(["c", round(W.x + suelo_, 2), 5.5, 0]); Lcaja(W.x + suelo_, 0, 5.58, 0.9, 0.12, 0.5, 0, "nsoeb", 0.05, 1.2, "tubo")

# ================================================================ cosas del vagón
def grua(x):
    """Puente grúa amarillo de pared a pared, con el carro y el gancho."""
    for q in (-0.28, 0.28): barra([x + q, 5.18, -5.05], [x + q, 5.18, 5.05], 0.12, AMA, False, "grua"); solo(x + q, 0, 4.98, 0.16, 0.42, 10.1, AMA, tag="grua")
    Lcaja(W.x + x, 0, 4.98, 0.72, 0.42, 10.1, 0, "oeab", 0.06, 1.0, "grua")
    for s in (-1, 1): pz(x, s * 5.05, 4.90, 1.3, 0.34, 0.30, AMA, caras="nsoeab", n="grua", tag="grua")
    z = R.uniform(-1.5, 1.5); pz(x, z, 4.62, 0.95, 0.36, 0.8, "metal_negro", caras="nsoeb", n="grua", tag="grua"); [cano([x + q, 3.75, z], [x + q, 4.65, z], 0.025, "acero_brillo", False, "grua") for q in (-0.12, 0.12)]; pz(x, z, 3.45, 0.30, 0.32, 0.18, AMA, caras="nsoeab", n="grua", tag="grua"); cano([x, 3.20, z], [x, 3.46, z], 0.06, "acero_brillo", False, "grua")
    cano([x - 0.34, 5.02, -5.0], [x - 0.34, 5.02, 5.0], 0.05, "goma", False, "cable"); M.cartel("8 TONELADAS", W.x + x - 0.40, 0, 5.08, 90, 1.6, 0.22, "cartel_amarillo")
def matafuego(x, s, y=0.75):
    z = s * (AN - 0.14); M.torno(W.x + x, z, y, [[0, 0], [0.07, 0], [0.085, 0.03], [0.085, 0.42], [0.05, 0.49], [0.025, 0.5], [0.025, 0.56], [0, 0.56]], "rojo_avion", lados=18, tag="matafuego"); solo(x, z, y + 0.55, 0.05, 0.05, 0.13, "metal_negro"); solo(x, s * (AN - 0.05), y + 0.2, 0.22, 0.05, 0.10, "acero_cepillado")
    M.cartel("MATAFUEGO", W.x + x, s * (AN - 0.055), y + 0.75, 0 if s < 0 else 180, 0.42, 0.16, "cartel_rojo"); Lcaja(W.x + x, z, y, 0.18, 0.6, 0.18, 0, ("n" if s > 0 else "s") + "oea", 0.1, 1.5, "matafuego")
def tablero(x, s, y=1.0, w=0.9, h=1.0, t="FUERZA"):
    z = s * (AN - 0.14); f = s * (AN - 0.275); pz(x, z, y, w, h, 0.26, "avion_panel", caras=("n" if s > 0 else "s") + "oea", ho=0.06, de=1.6, n="tablero"); solo(x, f, y + 0.03, w - 0.06, h - 0.06, 0.014, "gris_oscuro")
    for j in range(4):
        for i in range(6):
            a, b = x - w / 2 + 0.13 + i * (w - 0.26) / 5, y + 0.12 + j * 0.2; solo(a, f - s * 0.012, b, 0.035, 0.05, 0.02, R.choice(("metal_negro", "metal_negro", "acero_brillo", "rojo_avion")))
            if R.random() < 0.55: solo(a, f - s * 0.012, b + 0.075, 0.022, 0.022, 0.014, R.choice(("led_verde", "led_verde", "led_ambar", "led_rojo")))
    M.cartel(t, W.x + x, f - s * 0.012, y + h - 0.13, 0 if s < 0 else 180, w * 0.8, 0.08, "cartel_negro"); [cano([x + q * w, y + h, s * (AN - 0.1)], [x + q * w, 4.6, s * (AN - 0.1)], 0.035, "goma") for q in (-0.3, 0, 0.3)]
def tambor(x, z, y=0.0, m="rojo_avion"):
    """Tambor de 200 litros con sus dos aros."""
    M.torno(W.x + x, z, y, [[0, 0], [0.275, 0], [0.29, 0.02], [0.28, 0.05], [0.28, 0.28], [0.295, 0.30], [0.28, 0.32], [0.28, 0.58], [0.295, 0.60], [0.28, 0.62], [0.28, 0.85], [0.29, 0.88], [0.265, 0.88], [0.265, 0.86], [0, 0.86]], m, lados=26, tag="mueble"); M.torno(W.x + x + 0.12, z, y + 0.86, [[0, 0.02], [0.04, 0.02], [0.04, 0]], "acero_brillo", lados=12, tag="mueble")
    M.bloque(W.x + x, z, y, 0.54, 0.88, 0.54, tag="tambor", a_proposito=True, metal=True); n = 8; P = [(W.x + x + 0.285 * math.cos(k * 2 * math.pi / n), z + 0.285 * math.sin(k * 2 * math.pi / n)) for k in range(n)]
    for k in range(n): a, b = P[k], P[(k + 1) % n]; cara([[b[0], y, b[1]], [a[0], y, a[1]], [a[0], y + 0.88, a[1]], [b[0], y + 0.88, b[1]]], 0.05, 1.2, "tambor")
    cara([[a, y + 0.88, b] for a, b in P[::-1]], 0.05, 1.2, "tambor")
def tarima(x, z, w, d):
    """Tarima de madera de verdad: tablas y tacos."""
    for k in range(int(w / 0.17)): solo(x - w / 2 + 0.085 + k * w / int(w / 0.17), z, 0.115, 0.13, 0.025, d, R.choice(("madera_avion", "madera_avion_b")))
    for q in (-1, 0, 1): solo(x, z + q * (d / 2 - 0.06), 0, w, 0.115, 0.10, "madera_avion_l")
    Lcaja(W.x + x, z, 0, w, 0.14, d, 0, "nsoea", 0.05, 1.0, "tarima")
def bulto(tipo, x, z, w, h, d, **k):
    """Carga sobre tarima."""
    tarima(x, z, w + 0.15, d + 0.15); B({"lona": lona, "armas": armas, "madera": madera}[tipo], x, z, w, h - 0.14, d, y0=0.14, **k); M.bloque(W.x + x, z, 0, w + 0.1, 0.15, d + 0.1, tag="cajon", a_proposito=True)
def contenedor(x, z, color, rot=0, abre="", marca="ANDINA CARGO", y=0.0, largo=6.06):
    M.contenedor(W.x + x, z, y, rot, color, largo, abre, True, False, marca); w, d = (largo, 2.44) if rot in (0, 180) else (2.44, largo); X = W.x + x
    if not abre: Lcaja(X, z, y, w, 2.59, d, 0, "nsoea", 0.06, 1.2, "contenedor"); return
    for s in (-1, 1):                                                  # abierto de punta a punta: paredes por las dos caras, techo por arriba y por abajo
        for q in (0.0, 0.05): zz = z + s * (1.22 - q); f = [[X - w / 2, y, zz], [X + w / 2, y, zz], [X + w / 2, y + 2.59, zz], [X - w / 2, y + 2.59, zz]]; cara(f if (s > 0) == (q == 0) else f[::-1], 0.06, 1.2, "contenedor")
        for e in (-1, 1): Lcaja(X + e * (w / 2 - 0.02), z + s * 1.195, y, 0.05, 2.59, 0.05, 0, "oe", 0.05, 1, "contenedor"); Lcaja(X + e * (w / 2 - 0.55), z + s * 1.265, y + 0.1, 1.12, 2.39, 0.09, 0, "nsoea", 0.05, 1.0, "contenedor")
    cara([[X - w / 2, y + 2.59, z + 1.22], [X + w / 2, y + 2.59, z + 1.22], [X + w / 2, y + 2.59, z - 1.22], [X - w / 2, y + 2.59, z - 1.22]], 0.05, 0.8, "contenedor"); cara([[X - w / 2, y + 2.5, z - 1.22], [X + w / 2, y + 2.5, z - 1.22], [X + w / 2, y + 2.5, z + 1.22], [X - w / 2, y + 2.5, z + 1.22]], 0.05, 0.8, "contenedor")

FRENTE = 16.4                                                          # la locomotora termina en el parabrisas
def caja_vagon(porton_n=None, porton_s=None, sur=None, abre_n=(), abre_s=(), arriba0=True, num="C-01", lucarnas=(4.4, 13.0), este=True, oeste=True, tubos=(3.3, 8.8, 14.3)):
    """Todo lo que comparten los vagones."""
    fin = CAJA if este else FRENTE; suelo(0, fin); pared(-1, 0, fin, porton_n); pared(1, 0, fin, porton_s); techo(0, fin, lucarnas); costillas((2.2, 6.6, 11.0, 15.4), porton_n, porton_s)
    if oeste: portal(0.0, 1, True)
    if este: portal(CAJA, -1, True, nombre=NOMBRE[W.tipo].upper()); fuelle(CAJA)
    pasarela(-1, 0.0, CAJA if este else 11.0, abre_n, libre0=arriba0, libre1=este)
    if sur: pasarela(1, sur[0], sur[1], abre_s, libre0=sur[0] < 0.2, libre1=sur[1] > CAJA - 0.2)
    for x in tubos: tubo(x, -1); tubo(x, 1)
    for s, x in ((-1, 4.4), (1, 13.2)):
        p = porton_n if s < 0 else porton_s
        if not p or abs(p - x) > 2.6: M.cartel(num, W.x + x, s * (AN - 0.10), 1.30, 0 if s < 0 else 180, 1.7, 0.72, "estencil_tren")
    for s in (-1, 1):                                                  # cañerías y cables contra el techo
        for y, d, m, o in ((4.55, 0.10, "caño_gris", 0.10), (4.40, 0.05, "caño_rojo", 0.08), (4.30, 0.04, "caño_amarillo", 0.07)): cano([0.1, y, s * (AN - o)], [fin - 0.1, y, s * (AN - o)], d, m); [solo(1 + k * 2.2, s * (AN - o), y - d * 0.7, 0.05, d * 1.4, d * 1.5, "acero_cepillado", tag="cano") for k in range(8)]
        cano([0.1, 5.30, s * 4.95], [fin - 0.1, 5.30, s * 4.95], 0.12, "goma")

# ================================================================ los ocho vagones
def cola():
    """Salen los atacantes. La punta de atrás está abierta al túnel que se va."""
    e = escalera(-1, 7.4, 1); caja_vagon(porton_s=12.4, abre_n=(e,), arriba0=False, num="C-00", oeste=False)
    # la boca de atrás: marco grande y baranda
    for s in (-1, 1): solo(0.0, s * 4.75, 0, 0.18, 4.75, 2.5, OSC, tag="pared"); M.bloque(W.x, s * 4.75, 0, 0.18, 4.75, 2.5, tag="pared", metal=True); [cara(f if q else f[::-1], 0.08, 1.0, "mampara") for q in (0, 1) for f in [[[W.x + (0.09 if not q else -0.09), 0, s * 4.75 - 1.25], [W.x + (0.09 if not q else -0.09), 0, s * 4.75 + 1.25], [W.x + (0.09 if not q else -0.09), 4.75, s * 4.75 + 1.25], [W.x + (0.09 if not q else -0.09), 4.75, s * 4.75 - 1.25]]]]; pz(0, s * 3.42, 0, 0.36, 3.9, 0.2, "franja_peligro", caras="nsoe", n="marco", tag="marco")
    solo(0, 0, 3.75, 0.18, 2.5, 7.0, OSC, tag="pared"); M.bloque(W.x, 0, 3.75, 0.18, 2.6, 2 * AN, tag="pared"); pz(0, 0, 3.75, 0.36, 0.2, 7.0, "franja_peligro", caras="oeb", n="marco", tag="marco"); cara([[W.x + .09, 3.75, 6], [W.x + .09, 3.75, -6], [W.x + .09, 5.0, -6], [W.x + .09, 6.2, -2], [W.x + .09, 6.2, 2], [W.x + .09, 5.0, 6]], 0.08, 0.8, "mampara")
    for y, d in ((1.05, 0.09), (0.62, 0.05), (0.25, 0.05)): barra([0.0, y, -3.4], [0.0, y, 3.4], d, AMA, tag="baranda")
    for k in (1, 2, 3): barra([0, 0, -3.4 + k * 1.7], [0, 1.05, -3.4 + k * 1.7], 0.06, AMA, tag="baranda")
    M.bloque(W.x - 0.05, 0, 0, 0.16, 3.75, 7.0, jugador=True, tag="baranda"); [baliza(0.16, s * 3.0, 4.05, 1) for s in (-1, 1)]; grua(6.0)
    bulto("lona", 9.2, 0.2, 2.6, 2.35, 2.4, m="lona_oliva", cinchas=2, red=True); bulto("armas", 6.3, 4.4, 2.6, 1.25, 1.5, m="caja_verde", texto="MUNICIÓN"); bulto("madera", 5.6, -1.9, 1.5, 1.2, 1.5, texto="FRÁGIL", cruz=False)
    bulto("madera", 13.6, -3.3, 1.5, 2.2, 1.7, texto="REPUESTOS"); bulto("armas", 13.7, 1.6, 1.4, 1.2, 2.4, m="caja_gris", texto="RADAR"); tambor(8.0, 5.45); tambor(8.6, 5.3); tambor(8.35, 4.75); matafuego(1.2, 1); tablero(5.2, 1); tablero(1.4, -1); escudo(4.4, -1, True); escudo(13.6, -1, False)
def contenedores():
    """El rojo se cruza por adentro; el gris tapa el centro."""
    e = escalera(-1, 1.7, 1); f = escalera(1, 9.2, -1); caja_vagon(porton_s=4.2, sur=(7.6, CAJA), abre_n=(e,), abre_s=(f,), num="C-01"); grua(8.8)
    contenedor(11.95, -2.05, "cont_rojo", 0, "ab", "MAREJADA")
    bulto("lona", 5.6, 1.0, 2.4, 2.45, 2.5, m="lona_arena", cinchas=2, red=True); bulto("armas", 13.6, 1.5, 2.6, 1.2, 1.3, m="caja_verde", texto="GRANADAS", sub="MK-2 · 24 U"); B(armas, 13.6, 1.5, 2.3, 0.9, 1.2, y0=1.2, m="caja_verde", texto="COHETES")
    tambor(2.3, 1.7); tambor(2.3, 2.35); tambor(2.9, 2.0, m="caja_azul"); matafuego(1.2, 1); tablero(16.4, -1, t="BOMBAS"); escudo(9.0, -1, False); escudo(13.4, -1, True); escudo(12.4, 1, False)
def grua_():
    """Un puente cruza por arriba, de lado a lado: el que lo tiene manda sobre el centro."""
    e = escalera(-1, 1.4, 1); f = escalera(1, 10.6, -1); caja_vagon(porton_n=13.6, sur=(6.4, CAJA), abre_n=(e, (8.0, 9.8)), abre_s=(f, (8.0, 9.8)), num="C-02"); puente(8.0, 9.8); grua(5.2); grua(13.6)
    bulto("lona", 4.0, 0.6, 2.4, 2.3, 2.6, m="lona_oliva", cinchas=2); bulto("madera", 9.8, -0.4, 1.7, 2.1, 1.9, texto="MOTOR"); bulto("armas", 6.7, 4.6, 1.8, 1.2, 1.5, m="caja_arena", texto="BENGALAS"); bulto("armas", 13.7, -2.0, 2.8, 1.25, 1.5, m="caja_verde", texto="MISIL AT-9"); bulto("madera", 13.6, 1.2, 1.5, 2.2, 1.5, texto="FRÁGIL")
    matafuego(3.2, 1); tablero(16.3, 1); tambor(1.3, -5.4); escudo(12.4, -1, True); escudo(14.6, -1, False); escudo(13.4, 1, True)
def rack(x, z, w=4.6):
    """Estantería de carga de dos pisos, cargada: se ve por los huecos."""
    d = 1.15
    for a in (-1, 0, 1):
        for b in (-1, 1): barra([x + a * (w / 2 - 0.05), 0, z + b * (d / 2 - 0.05)], [x + a * (w / 2 - 0.05), 2.55, z + b * (d / 2 - 0.05)], 0.09, "azul_bastidor", tag="rack")
    for y in (0.12, 1.32, 2.5): solo(x, z, y, w, 0.05, d, "avion_costilla"); [solo(x, z + b * (d / 2 - 0.03), y - 0.06, w, 0.10, 0.05, AMA) for b in (-1, 1)]; Lcaja(W.x + x, z, y - 0.06, w, 0.11, d, 0, "nsoeab", 0.05, 1.0, "rack")
    for y, hs in ((0.17, (0.6, 0.98)), (1.37, (0.6, 1.0))):
        a = -w / 2 + 0.14
        while a < w / 2 - 0.55:
            q = min(R.uniform(0.6, 1.05), w / 2 - 0.12 - a); h = R.uniform(*hs)
            if not (abs(a + q / 2) < 0.35 and y > 1): m = R.choice(("caja_verde", "caja_verde", "caja_gris", "caja_arena", "madera_avion", "caja_azul")); pz(x + a + q / 2, z, y, q - 0.05, h, d - 0.2, m, caras="nsoea", ho=0.06, de=1.1, n="rack"); [solo(x + a + q / 2, z + b * (d / 2 - 0.095), y + h * 0.62, 0.09, 0.12, 0.02, "acero_cepillado") for b in (-1, 1)]; solo(x + a + q / 2, z, y + h * 0.75, q - 0.03, 0.02, d - 0.18, "goma")
            a += q
    M.bloque(W.x + x, z, 0, w, 2.55, d, tag="cajon", a_proposito=True, metal=True)
def estanterias():
    """Tres calles entre estanterías: pelea corta, a la vuelta de cada punta."""
    e = escalera(-1, 10.1, 1); caja_vagon(porton_s=13.0, abre_n=(e,), num="C-03"); grua(8.8)
    rack(4.9, -1.15); rack(5.3, 2.05); rack(12.9, 0.75, 4.0); bulto("lona", 9.5, 4.6, 1.5, 1.25, 1.7, m="lona_arena", cinchas=1); bulto("armas", 9.0, 0.3, 1.0, 1.2, 1.5, m="caja_gris", texto="BATERÍAS", correas=2)
    bulto("madera", 5.8, -4.8, 1.4, 1.2, 1.2, texto="VÍVERES", cruz=False); matafuego(2.0, 1); tablero(6.6, 1); escudo(4.4, -1, False); escudo(8.4, -1, True)
def misil():
    """El objetivo: un misil de nueve metros en su cuna. Se le pelea por los dos costados y por arriba."""
    e = escalera(-1, 1.5, 1); f = escalera(1, 9.8, -1); caja_vagon(porton_n=12.2, sur=(6.2, CAJA), abre_n=(e,), abre_s=(f,), num="C-04"); grua(4.4)
    x0, x1, y, r = 4.0, 13.4, 1.22, 0.46
    M.torno(W.x + x0, 0, y, [[0, -0.05], [r * 0.7, -0.05], [r * 0.78, 0.0], [r, 0.12], [r, 0.9], [r * 1.03, 0.92], [r * 1.03, 1.0], [r, 1.02], [r, 4.4], [r * 1.03, 4.42], [r * 1.03, 4.55], [r, 4.57], [r, 7.0], [r * 0.93, 7.6], [r * 0.74, 8.3], [r * 0.42, 8.95], [0, 9.4]], "blanco_misil", eje="x", lados=36, tag="misil")
    for a, w, m in ((0.95, 0.16, "rojo_avion"), (4.9, 0.10, "rojo_avion"), (6.5, 0.26, "metal_negro")): M.torno(W.x + x0 + a, 0, y, [[r * 1.012, 0], [r * 1.012, w]], m, eje="x", lados=36, tag="misil")
    for k in range(4):                                                 # aletas
        an = math.pi / 4 + k * math.pi / 2; c, s = math.cos(an), math.sin(an); Q = lambda a, q, t: [W.x + x0 + a, y + s * q + c * t, c * q - s * t]
        V = [Q(a, q, t) for t in (-0.02, 0.02) for a, q in ((0.15, r * 0.95), (1.5, r * 0.95), (0.9, r + 0.34), (0.25, r + 0.34))]; M.malla(V, [[3, 2, 1, 0], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]], "rojo_avion", "misil"); cara(V[4:], 0.05, 1.0, "misil"); cara(V[:4][::-1], 0.05, 1.0, "misil")
    n = 10; aro = lambda a, q: [[W.x + x0 + a, y + q * math.sin(k * 2 * math.pi / n), q * math.cos(k * 2 * math.pi / n)] for k in range(n)]
    for (a0, r0), (a1, r1) in (((0, r), (7.0, r)), ((7.0, r), (8.3, r * 0.74)), ((8.3, r * 0.74), (9.35, 0.03))):
        A_, B_ = aro(a0, r0), aro(a1, r1)
        for k in range(n): cara([A_[k], B_[k], B_[(k + 1) % n], A_[(k + 1) % n]][::-1], 0.05, 1.3, "misil")
    cara(aro(0, r), 0.05, 1.0, "misil")
    pz((x0 + x1) / 2 - 0.4, 0, 0.0, 8.0, 0.22, 1.25, COS, caras="nsoea", n="cuna"); solo((x0 + x1) / 2 - 0.4, 0.63, 0.05, 8.0, 0.12, 0.01, "franja_peligro"); solo((x0 + x1) / 2 - 0.4, -0.63, 0.05, 8.0, 0.12, 0.01, "franja_peligro")
    for a in (1.3, 3.7, 6.2): pz(x0 + a, 0, 0.22, 0.5, 0.62, 1.15, AMA, caras="nsoea", n="cuna"); [barra([x0 + a, 0.7, s * 0.56], [x0 + a, y + 0.3, s * 0.52], 0.10, AMA, tag="cuna") for s in (-1, 1)]; [solo(x0 + a, s * 0.33, y + 0.30, 0.10, 0.10, 0.36, "correa_amarilla") for s in (-1, 1)]
    M.bloque(W.x + (x0 + x1) / 2 - 0.3, 0, 0, 8.6, 1.70, 1.1, tag="cajon", a_proposito=True, metal=True)
    # la consola de lanzamiento: ahí va la bomba
    pz(8.6, 3.2, 0, 1.5, 0.95, 0.7, "avion_panel", True, caras="nsoea", ho=0.06, de=1.4, n="consola"); [solo(8.2 + k * 0.4, 3.2, 0.95, 0.34, 0.26, 0.04, "pantalla_verde" if k % 2 else "pantalla_on") for k in range(3)]; solo(8.6, 3.2, 0.94, 1.4, 0.02, 0.5, "gris_oscuro")
    bulto("madera", 2.7, 2.5, 1.3, 2.1, 1.5, texto="ARMAMENTO"); bulto("armas", 14.8, -2.8, 1.3, 1.2, 1.6, m="caja_verde", texto="COHETES"); bulto("lona", 15.0, 1.2, 1.3, 2.3, 1.8, m="lona_oliva", cinchas=1); bulto("armas", 8.0, -4.8, 2.0, 1.15, 1.2, m="caja_gris", texto="RADAR", correas=2)
    matafuego(1.2, 1); tablero(4.4, 1, t="LANZADOR"); escudo(8.6, -1, True); escudo(13.6, -1, False); escudo(12.4, 1, False)
def maquinas():
    """La usina: turbina en el medio, caños y calor. Los tambores no perdonan."""
    e = escalera(-1, 9.6, 1); f = escalera(1, 1.8, 1); caja_vagon(porton_s=None, sur=(0.0, 11.8), abre_n=(e,), abre_s=(f,), num="C-05"); grua(12.6)
    x0, y, r = 5.4, 1.15, 0.85                                          # turbina acostada
    M.torno(W.x + x0, 0, y, [[0, 0], [r * 0.6, 0], [r * 0.72, 0.1], [r * 0.72, 0.5], [r, 0.7], [r, 1.2], [r * 1.06, 1.22], [r * 1.06, 1.4], [r, 1.42], [r, 2.9], [r * 1.06, 2.92], [r * 1.06, 3.1], [r, 3.12], [r, 3.7], [r * 0.6, 4.1], [r * 0.6, 4.6], [0, 4.6]], "maquina_verde", eje="x", lados=36, tag="maquina")
    n = 10; aro = lambda a, q: [[W.x + x0 + a, y + q * math.sin(k * 2 * math.pi / n), q * math.cos(k * 2 * math.pi / n)] for k in range(n)]
    for (a0, r0), (a1, r1) in (((0.6, r), (3.8, r)), ((3.8, r * 0.62), (4.6, r * 0.62)), ((0, r * 0.7), (0.6, r * 0.7))):
        A_, B_ = aro(a0, r0), aro(a1, r1)
        for k in range(n): cara([A_[k], B_[k], B_[(k + 1) % n], A_[(k + 1) % n]][::-1], 0.05, 1.3, "turbina")
    for a, q, s in ((0, r * 0.7, 1), (0.6, r, 1), (3.8, r, -1), (4.6, r * 0.62, -1)): P = aro(a, q); cara(P if s > 0 else P[::-1], 0.05, 1.2, "turbina")
    pz(x0 + 2.3, 0, 0, 4.8, 0.34, 1.6, COS, caras="nsoea", n="turbina"); M.bloque(W.x + x0 + 2.3, 0, 0, 4.7, 2.05, 1.7, tag="maquina", a_proposito=True, metal=True); solo(x0 + 2.3, 0.805, 0.1, 4.8, 0.14, 0.01, "franja_peligro"); solo(x0 + 2.3, -0.805, 0.1, 4.8, 0.14, 0.01, "franja_peligro")
    for k in range(9): cano([x0 + 1.5 + k * 0.16, y + r * 0.6, -0.62], [x0 + 1.5 + k * 0.16, y + r * 0.6, 0.62], 0.03, "acero_brillo", False, "maquina")
    for a, m in ((1.3, "caño_rojo"), (2.6, "caño_azul")): cano([x0 + a, y + r, 0], [x0 + a, 5.9, 0], 0.22, m, True); solo(x0 + a, 0, y + r - 0.02, 0.4, 0.06, 0.4, "acero_brillo", tag="cano"); [M.torno(W.x + x0 + a, 0, yy, [[0.11, 0], [0.18, 0], [0.18, 0.05], [0.11, 0.05]], "acero_brillo", lados=20, tag="cano") for yy in (3.0, 4.4)]
    for k, x in enumerate((13.2, 14.4)): pz(x, 2.1, 0, 1.0, 2.15, 1.3, "gris_electrico", True, caras="nsoea", ho=0.06, de=1.3, n="gabinete"); [solo(x, 2.1 + s * 0.655, 0.12, 0.9, 1.9, 0.012, "avion_panel") for s in (-1, 1)]; [solo(x + q, 2.1 + s * 0.665, 1.5, 0.05, 0.05, 0.014, R.choice(("led_verde", "led_ambar", "led_rojo"))) for s in (-1, 1) for q in (-0.3, -0.15, 0, 0.15, 0.3)]; [solo(x, 2.1 + s * 0.665, 0.3 + j * 0.09, 0.6, 0.03, 0.014, "metal_negro") for s in (-1, 1) for j in range(6)]; M.cartel("ALTA TENSIÓN", W.x + x, 2.1 + 0.668, 1.15, 0, 0.6, 0.16, "cartel_amarillo")
    bulto("armas", 14.0, -1.2, 2.2, 1.2, 1.2, m="caja_azul", texto="BATERÍAS", sub="24 V"); bulto("madera", 2.7, -1.5, 1.4, 2.1, 1.6, texto="REPUESTOS"); [tambor(x, z) for x, z in ((3.0, -5.3), (3.65, -5.35), (3.3, -4.75), (11.6, 4.9), (12.2, 5.3), (11.15, 5.4))]
    matafuego(16.2, 1); tablero(8.8, -1); tablero(14.8, 1, t="GENERADOR"); escudo(4.4, -1, True); escudo(13.6, -1, False); escudo(8.4, 1, False)
def blindado():
    """Un blindado cubierto con lona, atado al piso. Del otro lado, la jaula de armas."""
    e = escalera(-1, 1.6, 1); f = escalera(1, 9.8, -1); caja_vagon(porton_n=13.2, sur=(5.6, CAJA), abre_n=(e,), abre_s=(f,), num="C-06"); grua(9.0)
    x, z = 8.4, -0.35; W_ = 2.5
    for a in (-1.95, -0.65, 0.65, 1.95):
        for s in (-1, 1): M.torno(W.x + x + a, z + s * (W_ / 2 - 0.18) - 0.15, 0.50, [[0, 0], [0.22, 0], [0.24, 0.05], [0.40, 0.05], [0.50, 0.08], [0.50, 0.26], [0.40, 0.30], [0.24, 0.30], [0.22, 0.34], [0, 0.34]], "goma", eje="z", lados=26, tag="maquina"); M.torno(W.x + x + a, z + s * (W_ / 2 + 0.0) - 0.01, 0.50, [[0, 0], [0.2, 0], [0.2, 0.02], [0, 0.02]], "caja_verde", eje="z", lados=20, tag="maquina")
    P = [(-2.75, 0.55), (-2.55, 1.35), (-1.9, 1.72), (1.4, 1.72), (2.8, 1.05), (2.85, 0.6)]                 # casco: perfil de costado
    V = [[W.x + x + a, y, z + s * (W_ / 2 - 0.05 - (0.18 if y > 1.5 else 0))] for s in (-1, 1) for a, y in P]; n = len(P); M.malla(V, [list(range(n)), list(range(n, 2 * n))[::-1]] + [[k, n + k, n + (k + 1) % n, (k + 1) % n] for k in range(n)], "caja_verde", "maquina")
    for s, q in ((-1, 0), (1, n)): f_ = V[q:q + n]; cara(f_ if s < 0 else f_[::-1], 0.06, 1.2, "blindado")
    [cara([V[k], V[n + k], V[n + (k + 1) % n], V[(k + 1) % n]], 0.06, 1.2, "blindado") for k in range(n - 1)]; Lcaja(W.x + x, z, 0, 4.9, 0.6, W_ - 0.1, 0, "nsoe", 0.06, 1.2, "blindado")
    M.torno(W.x + x - 0.4, z, 1.72, [[0.82, 0], [0.80, 0.12], [0.62, 0.46], [0.0, 0.50]], "caja_verde", lados=24, tag="maquina"); cano([x + 0.2, 1.98, z], [x + 2.5, 2.05, z], 0.11, "metal_negro", True, "maquina"); solo(x - 0.75, z + 0.2, 2.18, 0.5, 0.06, 0.5, "metal_negro"); Lcaja(W.x + x - 0.4, z, 1.72, 1.35, 0.46, 1.35, 0, "nsoea", 0.06, 1.2, "blindado")
    B(lona, x - 1.75, z, 1.5, 0.5, W_ - 0.3, y0=1.74, m="lona_oliva", cinchas=1, bandeja=False); [barra([x + a, 1.0, z + s * (W_ / 2)], [x + a * 1.25, 0.02, z + s * (W_ / 2 + 0.55)], 0.05, "correa_amarilla", tag="cadena") for a in (-2.2, 2.2) for s in (-1, 1)]; [solo(x + a, z + s * (W_ / 2 - 0.04), 1.12, 0.3, 0.2, 0.05, "metal_negro") for a in (-1.2, 0.2) for s in (-1, 1)]
    M.bloque(W.x + x, z, 0, 5.6, 1.85, W_, tag="maquina", a_proposito=True, metal=True); M.bloque(W.x + x - 0.9, z, 1.85, 2.4, 0.4, 1.6, tag="maquina", a_proposito=True, metal=True)
    bulto("armas", 13.6, 1.3, 1.5, 2.1, 2.3, m="caja_verde", texto="MUNICIÓN", sub="105 MM"); bulto("lona", 3.0, 1.9, 1.7, 2.2, 1.7, m="lona_arena", cinchas=1); bulto("madera", 8.0, 4.6, 1.8, 1.15, 1.3, texto="ORUGAS", cruz=False); bulto("armas", 13.8, -2.2, 1.6, 1.2, 1.2, m="caja_gris", texto="RADAR", correas=2)
    matafuego(1.2, 1); tablero(3.6, 1); escudo(8.8, -1, True); escudo(14.0, -1, False); escudo(12.0, 1, False)
def loco():
    """La cabina de mando, con el túnel de frente. Ahí se defiende."""
    e = escalera(-1, 5.0, -1); caja_vagon(porton_n=None, abre_n=(e,), num="L-01", este=False, lucarnas=(4.4,), tubos=(3.3, 8.8)); XF = FRENTE
    # el motor, a los dos lados del pasillo
    for z, d in ((0.9, 1.9),):
        pz(4.6, z, 0, 3.4, 2.15, d, "maquina_verde", True, caras="nsoea", ho=0.06, de=1.2, n="motor", tag="mueble"); [solo(2.88, z + q, 0.35, 0.03, 1.3, 0.62, "metal_negro",) for q in (-0.42, 0.42)]; [solo(2.86, z + q, 0.5 + j * 0.2, 0.03, 0.05, 0.6, "acero_brillo",) for q in (-0.42, 0.42) for j in range(6)]; solo(2.87, z, 1.78, 0.03, 0.22, d - 0.1, "franja_peligro",); solo(2.87, z, 0.06, 0.03, 0.16, d - 0.1, "franja_peligro",); [solo(3.15 + k * 0.42, z + s * (d / 2 + 0.01), 0.25, 0.30, 1.5, 0.03, "metal_negro") for k in range(8) for s in (-1, 1)]; [cano([3.3 + k * 0.52, 2.15, z - 0.4], [3.3 + k * 0.52, 2.5, z - 0.4], 0.12, "acero_brillo") for k in range(6)]; [cano([3.0, 2.45, z + q], [6.2, 2.45, z + q], 0.16, "caño_rojo", True) for q in (-0.4,)]; solo(4.6, z, 2.13, 3.5, 0.05, d + 0.1, COS)
        M.cartel("MOTOR 1 · 4.200 HP", W.x + 4.6, z + d / 2 + 0.03, 1.80, 0, 1.6, 0.2, "cartel_amarillo")
    bulto("armas", 8.8, 4.4, 1.3, 1.2, 1.9, m="caja_verde", texto="MUNICIÓN"); bulto("madera", 9.2, -0.6, 1.5, 2.2, 1.9, texto="REPUESTOS")
    # el frente: parabrisas, consola y asientos
    for z0, z1, y0, y1 in ((-AN, AN, 0, 1.25), (-AN, AN, 3.05, 4.75), (-AN, -4.9, 1.25, 3.05), (4.9, AN, 1.25, 3.05), (-1.75, -1.55, 1.25, 3.05), (1.55, 1.75, 1.25, 3.05)):
        solo(XF, (z0 + z1) / 2, y0, 0.2, y1 - y0, z1 - z0, OSC, tag="pared"); X = W.x + XF - 0.1; cara([[X, y0, z0], [X, y0, z1], [X, y1, z1], [X, y1, z0]], 0.08, 1.0, "mampara")
    M.bloque(W.x + XF, 0, 0, 0.2, 6.4, 2 * AN, tag="pared", metal=True)
    for (za, ya), (zb, yb) in zip(ARCO[1:-2], ARCO[2:-1]): X = W.x + XF - 0.1; P = [[X, 4.75, za], [X, 4.75, zb], [X, yb, zb], [X, ya, za]]; P = P[:3] if abs(ya - 4.75) < 1e-6 else ([P[0], P[1], P[3]] if abs(yb - 4.75) < 1e-6 else P); M.malla(P, [list(range(len(P)))], OSC, "pared"); cara(P, 0.08, 0.8, "mampara")
    for z0, z1 in ((-4.9, -1.75), (-1.55, 1.55), (1.75, 4.9)): [solo(XF - 0.11, (z0 + z1) / 2, y, 0.05, 0.08, z1 - z0, "metal_negro") for y in (1.22, 3.0)]; barra([XF - 0.14, 1.4, (z0 + z1) / 2 - 0.5], [XF - 0.14, 2.3, (z0 + z1) / 2 + 0.5], 0.03, "metal_negro", False)
    pz(15.55, 0, 0, 0.95, 0.88, 7.4, "avion_panel", True, caras="nsoea", ho=0.06, de=1.4, n="consola"); solo(15.5, 0, 0.88, 0.85, 0.03, 7.2, "gris_oscuro")
    for k in range(6): z = -3.0 + k * 1.2; M.P("box", W.x + 15.85, z, 0.95, 0.05, 0.42, 0.85, R.choice(("pantalla_on", "pantalla_verde", "pantalla_ambar")), False, 0, "mueble"); solo(15.89, z, 0.92, 0.04, 0.48, 0.92, "metal_negro"); Lcaja(W.x + 15.87, z, 0.91, 0.09, 0.5, 0.92, 0, "nsoa", 0.05, 1.6, "pantalla")
    for k in range(60): solo(15.25 + (k % 4) * 0.10, -3.4 + (k // 4) * 0.48, 0.91, 0.045, 0.03, 0.045, R.choice(("led_verde", "led_ambar", "led_rojo", "acero_brillo", "metal_negro")))
    for z in (-1.8, 1.8): pz(14.2, z, 0.42, 0.55, 0.12, 0.55, "cuero", caras="nsoeab", n="asiento"); pz(13.95, z, 0.54, 0.12, 0.72, 0.52, "cuero", caras="nsoea", n="asiento"); cano([14.2, 0, z], [14.2, 0.42, z], 0.12, "acero_brillo", True, "asiento"); M.bloque(W.x + 14.15, z, 0, 0.6, 1.2, 0.55, tag="mueble", a_proposito=True)
    pz(11.9, 0.2, 0, 0.7, 2.1, 2.2, "gris_electrico", True, caras="nsoea", ho=0.06, de=1.3, n="gabinete"); [solo(11.9 + s * 0.355, 0.2 + q, 0.15, 0.014, 1.8, 0.62, "avion_panel") for s in (-1, 1) for q in (-0.7, 0, 0.7)]; [solo(11.9 + s * 0.365, 0.2 + q, 1.55, 0.014, 0.05, 0.05, R.choice(("led_verde", "led_ambar", "led_rojo"))) for s in (-1, 1) for q in (-0.85, -0.7, -0.55, -0.1, 0, 0.1, 0.55, 0.7, 0.85)]
    matafuego(1.2, 1); matafuego(12.0, -1); tablero(7.0, 1, t="FRENOS"); tablero(12.6, 1, t="TRACCIÓN"); M.cartel("CABINA DE MANDO", W.x + XF - 0.12, 0, 3.45, 90, 3.0, 0.42, "cartel_verde"); escudo(9.6, -1, True); escudo(3.4, -1, False); [baliza(XF - 0.16, s * 5.3, 3.4, -1) for s in (-1, 1)]
VAGON = {"cola": cola, "contenedores": contenedores, "grua": grua_, "estanterias": estanterias, "misil": misil, "maquinas": maquinas, "blindado": blindado, "loco": loco}

def unir(L, X0):
    """Junta rectángulos vecinos del mismo plano (la mampara y el piso salen en pedazos): menos triángulos y la misma imagen."""
    from collections import defaultdict
    G = defaultdict(list); F = []
    for f in L:
        p = f["p"]; e = [k for k in range(3) if max(q[k] for q in p) - min(q[k] for q in p) < 1e-4]; v = [round(q, 3) for k in range(3) for q in (min(c[k] for c in p), max(c[k] for c in p))]
        if len(p) != 4 or len(e) != 1 or any(min(abs(c[k] - v[2 * k]), abs(c[k] - v[2 * k + 1])) > 1e-3 for c in p for k in range(3)): F.append(f); continue
        a, b = [[p[j][k] - p[0][k] for k in range(3)] for j in (1, 2)]; nn = [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]][e[0]]
        k0, k1 = [k for k in range(3) if k != e[0]]; vg = divmod((v[0] + v[1]) / 2 + 1000 - (X0 % PASO), PASO); vg = (vg[0], vg[1] > CAJA)      # sin juntar dos vagones, ni el vagón con el fuelle
        G[e[0], nn > 0, v[2 * e[0]], f["n"], f["de"], f["ho"], vg].append([v[2 * k0], v[2 * k0 + 1], v[2 * k1], v[2 * k1 + 1]])
    for (e, s, c, n, de, ho, _), Q in G.items():
        ok = True
        while ok:
            ok = False
            for i in range(len(Q)):
                for j in range(i + 1, len(Q)):
                    a, b = Q[i], Q[j]
                    if (a[:2] == b[:2] and (a[3] == b[2] or b[3] == a[2])) or (a[2:] == b[2:] and (a[1] == b[0] or b[1] == a[0])): Q[i] = [min(a[0], b[0]), max(a[1], b[1]), min(a[2], b[2]), max(a[3], b[3])]; del Q[j]; ok = True; break
                if ok: break
        for a in Q:
            P = [(a[0], a[2]), (a[1], a[2]), (a[1], a[3]), (a[0], a[3])]; P = P if s == (e != 1) else P[::-1]; k0, k1 = [k for k in range(3) if k != e]; V = []
            for u, w in P: q = [0, 0, 0]; q[e], q[k0], q[k1] = c, u, w; V.append(q)
            F.append({"p": V, "ho": ho, "de": de, "n": n})
    return F

# ================================================================ el tren entero
def armar(orden, semilla=29):
    global M, L, R
    tipos = ["cola"] + list(orden) + ["loco"]; N = len(tipos); X0 = -N * PASO / 2; LUCES.clear(); L = []; R = random.Random(semilla)
    M = Mapa("tren_carga", "TREN DE CARGA XL", [X0 - 2, -8, N * PASO + 4, 16], {"PB": 0.0, "P1": YP}, 6.4, semilla=semilla, ppm=75); carga.usar(M, L, R)
    for k, t in enumerate(tipos):
        W.x, W.tipo, W.n = X0 + k * PASO, t, k; R.seed(sum(map(ord, t)) * 7 + semilla); VAGON[t]()      # la misma semilla por tipo: el vagón es igual esté donde esté
        x1 = W.x + (PASO if t != "loco" else FRENTE); M.ambiente(NOMBRE[t], W.x, -AN - 0.2, x1, AN + 0.2, 0.0, 6.6, 6, partir=(1, 1))
    xl = X0 + (N - 1) * PASO
    M.equipo("A", 90, 0, [(X0 + 1.4, z) for z in (0.0, -1.6, 1.6, -3.2, 3.2)] + [(X0 + 3.0, z) for z in (0.8, -0.8, 2.6)]); M.equipo("B", 270, 0, [(xl + 14.2, 0.0), (xl + 13.6, 3.4), (xl + 13.6, -3.4), (xl + 14.0, 4.6), (xl + 14.0, -4.6), (xl + 11.4, 4.6), (xl + 11.4, -4.6), (xl + 11.2, 2.8)])
    for k, t in enumerate(tipos[1:]): x = X0 + (k + 1) * PASO; M.objetivo("ABCDEFGHIJ"[k], NOMBRE[t] + (" 2" if t in tipos[1:k + 1] else ""), x + 3.4, -AN + 0.4, x + 14.2, AN - 0.4, 0)
    for k, t in enumerate(tipos):
        x = X0 + k * PASO; M.aparicion(*[(x + a, z, 0) for a, z in ((1.3, 0.9), (1.3, -0.9), (16.2, 0.9), (16.2, -0.9), (18.8, 0.0), (18.8, 3.4))] if t != "loco" else [(x + 1.3, 0.9, 0), (x + 1.3, -0.9, 0), (x + 13.6, 3.4, 0), (x + 13.6, -3.4, 0), (x + 11.2, 4.6, 0), (x + 11.2, -4.6, 0)])
    if "misil" in tipos: x = X0 + tipos.index("misil") * PASO; M.bomba("A", x + 8.6, 4.4, 0)
    M.extra = {"centro": "ABCDEFGHIJ"[(N - 2) // 2], "rutas_min": 2, "asimetrico": N % 2 == 0, "jugadores": [6, 16], "sin_cielo": True, "relleno": 0.95, "rebotes": 8, "expo": 1.75, "look": "AgX - Punchy", "apagada": True, "apaga": ["baliza_roja"], "tema": "Tren de carga en un túnel",
               "luz_personaje": {"sol": [0.98, 0.98, 1.0], "sombra": [0.42, 0.44, 0.50]}, "lema": "Un tren gigante a toda máquina bajo tierra. Vagón por vagón, por abajo o por las pasarelas.", "sonido": "tren", "grupo": "operaciones", "vagones": tipos, "x0": X0, "paso": PASO, "luces_v": [list(q) for q in LUCES]}
    L = unir(L, X0)
    M.foto("portada", [X0 + 2.0, 1.7, 0.9], [X0 + 30, 2.0, -0.2], 17)
    for n, t, c, m in (("contenedores", "contenedores", (-1.2, 1.7, 0.0), (12, 1.9, -0.6)), ("grua", "grua", (1.0, 4.4, -4.8), (12, 1.6, 1.5)), ("misil", "misil", (6.6, 4.4, -4.4), (12.2, 1.0, 1.6)), ("blindado", "blindado", (16.6, 1.7, -3.6), (5, 1.4, 0.6)), ("locomotora", "loco", (9.6, 1.7, 3.6), (16.4, 1.7, -0.6))):
        if t in tipos: x = X0 + tipos.index(t) * PASO; M.foto(n, [x + c[0], c[1], c[2]], [x + m[0], m[1], m[2]], 18)
    return M

def ordenes(n, cuantos=5):
    """Formaciones de n vagones: siempre con el misil (ahí va la bomba) y lo más distintas posible entre sí. La primera es la de siempre."""
    T_ = LARGOS[8]; r = random.Random(470 + n); q = [LARGOS.get(n)]; todas = [list(p) for p in itertools.permutations(T_, min(n, 8) - 2) if "misil" in p and (n > 4 or "blindado" not in p)]; r.shuffle(todas)
    if n > 8:                                                          # CONFLICTO: los seis y dos repetidos, lejos uno del otro; el del misil, uno solo
        q = []
        while len(q) < cuantos:
            p = T_ + r.sample([t for t in T_ if t != "misil"], n - 2 - len(T_)); r.shuffle(p)
            if all(abs(i - j) > 2 for i, a in enumerate(p) for j, b in enumerate(p) if a == b and i != j) and p not in q: q.append(p)
        return q
    while len(q) < cuantos: q.append(max(todas, key=lambda p: min(sum(a != b for a, b in zip(p, o)) + 0.4 * len(set(p) ^ set(o)) for o in q)))
    return q
def adelantar(M, X0, N):
    """CONFLICTO: cada equipo arranca en su tercer vagón, no en la punta: con 200 m de tren tardaban más de 30 s en encontrarse."""
    P = ((1.3, 0.9), (1.3, -0.9), (16.2, 0.9), (16.2, -0.9), (18.8, 0.0), (18.8, 3.4)); x = lambda k: X0 + k * PASO
    M.equipos["A"]["puntos"] = [[round(x(2) + a, 3), z] for a, z in P] + [[round(x(1) + a, 3), z] for a, z in P[2:]]; M.equipos["B"]["puntos"] = [[round(x(N - 3) + a, 3), z] for a, z in P] + [[round(x(N - 2) + a, 3), z] for a, z in P[:4]]
def al_juego(M, orden):
    """Las zonas del juego: una malla por tipo de vagón (h/v_<tipo>.bin), todas con la misma imagen."""
    t = ["cola"] + list(orden) + ["loco"]; X0 = M.extra["x0"]; N = len(t); M.zonas_fijas = [{"id": "v%d" % k, "malla": "v_" + q, "dx": X0 + PASO * k, "n": NOMBRE[q], "rect": [X0 + PASO * k, -6.4, X0 + PASO * (k + 1), 6.4], "y0": -1.0, "y1": 7.5, "y": 0.0} for k, q in enumerate(t)]
    M.extra["tunel"] = {"vel": 22.0, "x0": X0, "x1": X0 + PASO * N, "ruedas": [X0 + PASO * k + 8.8 for k in range(0, N, 2)]}; M.extra["sonido"] = "amb_tunel"; N > 8 and adelantar(M, X0, N); N > 8 and (M.objetivo("0", NOMBRE["cola"], X0 + 3.4, -AN + 0.4, X0 + 14.2, AN - 0.4, 0), M.captura.insert(0, M.captura.pop()), [z.__setitem__("id", "ABCDEFGHIJ"[k]) for k, z in enumerate(M.captura)]); M.extra["juego"] = {"vagones": list("ABCDEFGHI"[: N - 1 if N % 2 == 0 else N - 2])}; [M.extra.pop(k) for k in ("luces_v", "relleno", "rebotes", "expo", "look", "apagada", "apaga")]
if __name__ == "__main__":
    ns = [int(a) for a in sys.argv[1:] if a.isdigit()] or list(LARGOS); d = os.path.join(RAIZ, "assets", "mapas", "tren_carga")
    for n in ns:
        for l, o in zip("abcde", ordenes(n)): M = armar(o); al_juego(M, o); M.guardar("mapa_%d%s.json" % (n, l)); print(n, l, " · ".join(o), "·", sum(len(f["p"]) - 2 for f in L), "triángulos")
