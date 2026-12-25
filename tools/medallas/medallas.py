#!/usr/bin/env python3
"""MEDALLAS de las partidas rápidas, en relieve y hechas por código (dueño 25/12/2026: estilo A «Placa»).
  medallas.py lamina                      → systems/ui/medallas.webp, la única imagen que usa el juego
  medallas.py <carpeta> [nombre ...]      → cada medalla suelta a 256 px (a_ placa · b_ chapa · c_ plano, los otros dos estilos presentados)
rel/: normales del operador, la escopeta y la granada del juego. Necesita numpy, scipy y Pillow."""
import sys, os, numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd
AQ = os.path.dirname(os.path.abspath(__file__))
FU = AQ + '/../../systems/ui/fuentes/barlow_800.woff2'
W = 768; E = 1.10; PX = 2 * E / W
g = (np.arange(W) + 0.5) * PX - E
X, Y = np.meshgrid(g, -g)
rng = np.random.default_rng(7)
def ss(a, b, t):
    t = np.clip((t - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def mez(a, b, t): return a + (b - a) * t
def smax(a, b, k):
    h = np.clip(0.5 + 0.5 * (a - b) / k, 0, 1); return mez(b, a, h) + k * h * (1 - h)
def poli(p, x=None, y=None):
    x = X if x is None else x; y = Y if y is None else y
    p = np.array(p, float); d = np.full(x.shape, 1e9); s = np.ones(x.shape)
    for i in range(len(p)):
        a, b = p[i], p[i - 1]; ex, ey = b - a; wx, wy = x - a[0], y - a[1]
        t = np.clip((wx * ex + wy * ey) / (ex * ex + ey * ey), 0, 1)
        d = np.minimum(d, (wx - ex * t) ** 2 + (wy - ey * t) ** 2)
        c1 = y >= a[1]; c2 = y < b[1]; c3 = ex * wy > ey * wx
        s = np.where((c1 & c2 & c3) | (~c1 & ~c2 & ~c3), -s, s)
    return s * np.sqrt(d)
def caja(x, y, w, h, r=0.0):
    qx, qy = np.abs(x) - w + r, np.abs(y) - h + r
    return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r
def ruido(s, amp=1.0):
    n = nd.gaussian_filter(rng.standard_normal((W, W)), s); return n / n.std() * amp
RAYAS = nd.gaussian_filter(rng.standard_normal((W, W)), (0.6, 26)); RAYAS /= RAYAS.std() * 3.2
GRANO = ruido(1.1); MANCHA = ruido(26)
ACERO = (0.56, 0.60, 0.66); OSCURO = (0.20, 0.225, 0.26); HUESO = (0.93, 0.90, 0.84); ORO = (1.0, 0.74, 0.30); PLATA = (0.86, 0.89, 0.93)
TONO = {"acero": ((0.30, 0.50, 0.66), (0.035, 0.06, 0.085), (0.55, 0.78, 0.95)), "ambar": ((1.0, 0.40, 0.02), (0.10, 0.030, 0.004), (1.0, 0.66, 0.2)),
        "rojo": ((0.98, 0.15, 0.07), (0.11, 0.006, 0.006), (1.0, 0.30, 0.2)), "oro": ((0.30, 0.17, 0.02), (0.020, 0.014, 0.006), (1.0, 0.80, 0.36))}
class Lienzo:
    def __init__(s):
        z = lambda *k: np.zeros((W, W) + k)
        s.h = z(); s.c = z(3); s.m = z(); s.r = z() + 0.4; s.luz = z(3); s.a = z(); s.n = z(3); s.nk = z(); s.ico = z(); s.obj = z(); s.campo = z() + 1
    def pon(s, k, h, c, m=1.0, r=0.35, ico=False, halo=True):
        """k: máscara 0..1 · h: altura · c: color · m: metal · r: rugosidad"""
        k3 = k[..., None]; c = np.asarray(c, float)
        s.h = mez(s.h, h, k); s.c = s.c * (1 - k3) + c * k3; s.m = mez(s.m, m, k); s.r = mez(s.r, r, k); s.nk *= 1 - k; s.luz *= 1 - k3
        if ico:
            if halo and s.ico.max() > 0: s.ico = s.ico * (1 - nd.maximum_filter(k, 17))
            s.ico = np.maximum(s.ico, k); s.obj = np.maximum(s.obj, k)
    def normal(s, k, n): s.n = np.where(k[..., None] > 0.02, n, s.n); s.nk = np.maximum(s.nk, k)
    def brilla(s, k, c): s.luz += k[..., None] * np.asarray(c, float)
def borde(d): return np.clip(0.5 - d / PX, 0, 1)

# ------------------------------------------------------------------------------------------------ piezas
def calavera(l, cx, cy, e, color=HUESO, base=0.06, ojos=None, m=0.55):
    u, v = (X - cx) / e, (Y - cy) / e
    def el(x0, y0, rx, ry, rz, z0=0.0, an=0.0):
        a, b = u - x0, v - y0
        if an: a, b = a * np.cos(an) + b * np.sin(an), -a * np.sin(an) + b * np.cos(an)
        q = 1 - (a / rx) ** 2 - (b / ry) ** 2
        return np.where(q > 0, z0 + rz * np.sqrt(np.maximum(q, 0)), z0 + 0.9 * q)
    z = el(0, .36, .665, .62, .64)
    for s in (-1, 1):
        z = smax(z, el(s * .29, .115, .36, .13, .33, .36, s * .30), .07)
        z = smax(z, el(s * .49, -.17, .22, .13, .34, .20, s * .42), .07)
        z = smax(z, el(s * .39, -.50, .115, .36, .28, .06, -s * .16), .06)
    z = smax(z, el(0, -.40, .30, .34, .42, .16), .10)
    z = smax(z, el(0, -.86, .31, .19, .38, .04), .06)
    k = ss(0.0, 0.05, z)
    def pozo(x0, y0, rx, ry, an=0.0, a0=1.12, a1=.62):
        a, b = u - x0, v - y0; a, b = a * np.cos(an) + b * np.sin(an), -a * np.sin(an) + b * np.cos(an)
        return ss(a0, a1, np.sqrt((a / rx) ** 2 + (b / ry) ** 2))
    corte = np.maximum(ss(.16, .06, v - .30 * np.abs(u)), 0)                       # el ceño: el borde de arriba del ojo baja hacia la nariz
    ojo = np.maximum(pozo(-.275, -.035, .235, .215, .10), pozo(.275, -.035, .235, .215, -.10)) * corte
    nar = np.maximum(pozo(-.055, -.33, .075, .14, -.30), pozo(.055, -.33, .075, .14, .30))
    die = ss(.29, .25, np.abs(u)) * ss(-.86, -.83, v) * ss(-.47, -.50, v)
    sur = die * np.clip(.9 * ss(.90, 1.0, np.abs(np.cos(np.pi * u / .115))) + 1.2 * ss(.030, .012, np.abs(v + .665 - .25 * u * u)), 0, 1)
    sien = pozo(-.72, .02, .20, .26) + pozo(.72, .02, .20, .26)
    pom = pozo(-.335, -.40, .11, .15) + pozo(.335, -.40, .11, .15)
    z = z - .50 * ojo - .26 * nar - .075 * sur - .06 * sien - .10 * pom + .03 * die
    c = np.asarray(color)[None, None] * (1 - 0.82 * np.clip(ojo * 1.15 + nar + .75 * sur + .30 * pom, 0, 1)[..., None])
    l.pon(k, base + 0.40 * e * np.maximum(z, 0), c, m, 0.42, True)
    l.ico -= l.ico * k * np.clip(ss(.35, .5, ojo) + ss(.35, .5, nar) + ss(.35, .6, sur), 0, 1)
    if ojos is not None:
        for s in (-1, 1): l.brilla(np.exp(-(((u - s * .285) ** 2 + (v + .05) ** 2) / .010)) * k, ojos)
def foto(l, nombre, cx, cy, ancho, color=PLATA, base=0.08, alto=0.10, giro=0.0, m=1.0, r=0.33, espejo=False, recorte=None):
    im = Image.open(f'{AQ}/rel/{nombre}.png').convert('RGBA')
    if recorte: im = im.crop(recorte)
    else: im = im.crop(im.getchannel('A').getbbox())
    if espejo: im = im.transpose(Image.FLIP_LEFT_RIGHT)
    w = int(ancho / PX); im = im.resize((w, max(int(im.height * w / im.width), 1)), Image.LANCZOS)
    im = im.rotate(np.degrees(giro), Image.BICUBIC, expand=True)
    t = Image.new('RGBA', (W, W)); t.paste(im, (int((cx + E) / PX - im.width / 2), int((E - cy) / PX - im.height / 2)))
    a = np.asarray(t, float) / 255; k = a[..., 3]
    n = a[..., :3] / np.maximum(k, 1e-3)[..., None] * 2 - 1 if False else a[..., :3] * 2 - 1
    if espejo: n[..., 0] *= -1
    n = np.where(n[..., 2:3] < 0, -n, n)
    if giro:
        c, s = np.cos(giro), np.sin(giro); n = np.stack([n[..., 0] * c - n[..., 1] * s, n[..., 0] * s + n[..., 1] * c, n[..., 2]], -1)
    n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-3)
    d = nd.distance_transform_edt(k > 0.5) * PX
    l.pon(k, base + alto * ss(0, 0.07, d), color, m, r, True); l.normal(k, n)
    return k
def anillo(l, cx, cy, r, g2, color=PLATA, base=0.10, cruz=0.0, corte=None, m=1.0):
    q = np.hypot(X - cx, Y - cy); d = np.abs(q - r) - g2
    if corte is not None: d = np.maximum(d, corte)
    if cruz:
        for a, b in ((X - cx, Y - cy), (Y - cy, X - cx)):
            d = np.minimum(d, caja(np.abs(a) - r, b, cruz, g2 * 0.95))
    l.pon(borde(d), base + 0.05 * ss(0, g2, -d), color, m, 0.3, True)
def plano(l, d, color, base=0.08, alto=0.07, bisel=0.035, m=1.0, r=0.32, ico=True, halo=True): l.pon(borde(d), base + alto * ss(0, bisel, -d), color, m, r, ico, halo)
def letras(l, t, cx, cy, alto, color, base, rel=0.03, ancho=9, m=1.0, r=0.3, ico=False, hunde=False, bisel=0.012, peso=FU):
    n = int(alto / PX / 0.70); f = ImageFont.truetype(peso, n); b = f.getbbox(t); w = b[2] - b[0]
    im = Image.new('L', (w + 8, int(n * 1.5))); ImageDraw.Draw(im).text((4 - b[0], n * 0.2), t, 255, font=f); im = im.crop(im.getbbox())
    ax = min(im.width * 0.80, ancho / PX)                               # condensada
    im = im.resize((int(ax), int(alto / PX)), Image.LANCZOS)
    c = Image.new('L', (W, W)); c.paste(im, (int((cx + E) / PX - im.width / 2), int((E - cy) / PX - im.height / 2)))
    k = np.asarray(c, float) / 255; d = nd.gaussian_filter(nd.distance_transform_edt(k > 0.5) * PX, 1.2)
    if hunde: l.h -= rel * k; l.c = mez(l.c, np.asarray(color), k[..., None] * 0.85); l.m = mez(l.m, 0.2, k)
    else: l.pon(k, base + rel * ss(0, bisel, d), color, m, r, ico)
    if ico or hunde: l.ico = np.maximum(l.ico, k)
def laurel(l, cx, cy, r, color=ORO, base=0.07, n=8):
    for s in (-1, 1):
        for i in range(n):
            an = np.radians(-90 + s * (16 + i * 19.5)); px, py = cx + r * np.cos(an), cy + r * np.sin(an); lar = 0.135 * (1 - 0.035 * i)
            for lado in (-1, 1):
                t = an + s * np.pi / 2 + s * lado * 0.62; ox, oy = px + np.cos(t) * lar * 0.75, py + np.sin(t) * lar * 0.75
                a = (X - ox) * np.cos(t) + (Y - oy) * np.sin(t); b = -(X - ox) * np.sin(t) + (Y - oy) * np.cos(t)
                q = 1 - np.abs(a / lar) ** 1.7 - (b / (lar * 0.36)) ** 2
                l.pon(ss(0, 0.10, q), base + 0.07 * np.sqrt(np.maximum(q, 0)) - 0.02 * np.exp(-(b / 0.008) ** 2), color, 1.0, 0.3, True)
def bala(l, cx, cy, largo, giro=0.0, base=0.10, punta=(0.86, 0.46, 0.24), casco=ORO):
    a = (X - cx) * np.cos(giro) + (Y - cy) * np.sin(giro); b = -(X - cx) * np.sin(giro) + (Y - cy) * np.cos(giro); a /= largo; b /= largo
    ra = np.where(a < 0.12, 0.155, np.where(a < 0.20, mez(0.155, 0.115, ss(.12, .20, a)), 0.115 * np.sqrt(np.clip(1 - ((a - 0.20) / 0.30) ** 2, 0, 1))))
    ra = np.where((a < -0.44) & (a > -0.47), 0.125, ra); d = np.maximum(np.abs(b) - ra, np.abs(a) - 0.5) * largo
    z = np.sqrt(np.clip(1 - (b / np.maximum(ra, 1e-3)) ** 2, 0, 1)) * ra * largo
    c = np.where((a > 0.19)[..., None], np.asarray(punta), np.asarray(casco)); l.pon(borde(d), base + z, c, 1.0, 0.25, True)
def flecha_aro(l, cx, cy, r, color, base=0.08):
    an = np.degrees(np.arctan2(Y - cy, X - cx)) % 180; q = np.hypot(X - cx, Y - cy)
    d = np.maximum(np.abs(q - r) - 0.036, (np.abs(an - 82) - 62) * np.pi / 180 * r)
    for s in (0, np.pi):
        t = np.radians(144) + s; px, py = cx + r * np.cos(t), cy + r * np.sin(t); dx, dy = -np.sin(t), np.cos(t)
        a = (X - px) * dx + (Y - py) * dy; b = (X - px) * -dy + (Y - py) * dx
        d = np.minimum(d, poli([(-.02, -.105), (.15, 0), (-.02, .105)], a, b))
    plano(l, d, color, base, 0.05, 0.025)
def infla(k, s=16):
    d = nd.distance_transform_edt(k > .5) * PX; d = d / d.max(); z = np.sqrt(np.clip(1 - (1 - np.clip(d, 0, 1)) ** 2, 0, 1)); return nd.gaussian_filter(z, s) * ss(0, .25, d) ** .5
def gota(l, cx, cy, e):
    u, v = (X - cx) / e, (Y - cy) / e; ra = np.where(v < -.40, np.sqrt(np.clip(.36 - (v + .40) ** 2, 0, 1)), .60 * np.clip((1 - v) / 1.40, 0, 1) ** 1.25)
    k = borde((np.abs(u) - ra) * e * .8) * (v < 1); l.pon(k, .05 + .30 * e / .6 * infla(k), (.80, .015, .015), .30, .10, True)
    b = np.exp(-((u + .26) / .085) ** 2 - ((v + .32) / .24) ** 2); l.brilla(k * b * .55, (1.0, .55, .50))
def llama(l, cx, cy, e, color, base, ico=True):
    p = [(0, -1), (.42, -.93), (.68, -.62), (.70, -.22), (.52, .10), (.44, -.12), (.30, .32), (.10, .62), (.06, 1.05), (-.16, .72), (-.34, .42), (-.30, .10), (-.50, .34), (-.68, -.08), (-.68, -.58), (-.42, -.93)]
    m = 60; P = np.array(p); q = []
    for i in range(len(P)):
        a, b, c, dd = P[i - 1], P[i], P[(i + 1) % len(P)], P[(i + 2) % len(P)]
        for t in np.linspace(0, 1, 8, endpoint=False): q.append(0.5 * ((2 * b) + (-a + c) * t + (2 * a - 5 * b + 4 * c - dd) * t * t + (-a + 3 * b - 3 * c + dd) * t ** 3))
    d = poli(np.array(q) * e + (cx, cy)); k = borde(d); l.pon(k, base + 0.08 * ss(0, 0.13 * e / 0.5, -d), color, 0.15, 0.25, ico); return k
def cuchillo(l, cx, cy, e, giro):
    a = ((X - cx) * np.cos(giro) + (Y - cy) * np.sin(giro)) / e; b = (-(X - cx) * np.sin(giro) + (Y - cy) * np.cos(giro)) / e
    hoja = poli([(-.05, -.13), (.72, -.13), (1.0, .06), (.80, .13), (-.05, .13)], a, b) * e
    filo = ss(-.13, -.02, b); l.pon(borde(hoja), 0.10 + 0.055 * filo - 0.02 * ss(.05, .06, b) * ss(.70, .6, a) * ss(.10, .09, b), PLATA, 1.0, 0.2, True)
    plano(l, caja(a + .075, b, .035, .22, .02) * e, ACERO, 0.12, 0.06, 0.02)
    man = caja(a + .50, b, .40, .115, .06) * e; l.pon(borde(man), 0.10 + 0.07 * ss(0, .06, -man) - 0.02 * (np.cos(a * 46) > 0.35), (0.16, 0.17, 0.19), 0.3, 0.5, True)
    plano(l, caja(a + .92, b, .045, .13, .02) * e, ACERO, 0.12, 0.05, 0.02)
def muro(l, cx, cy, w, h, e):
    fila = np.floor((Y - cy) / .185); a = (X - cx + .19 * (fila % 2)) % .38; b = (Y - cy) % .185
    junta = np.minimum(np.minimum(a, .38 - a), np.minimum(b, .185 - b)); an = np.arctan2(Y - cy, X - cx)
    hu = np.hypot(X - cx, Y - cy) + .050 * np.sin(5 * an + .6) + .026 * np.sin(11 * an) + .012 * np.sin(23 * an)
    k = borde(caja(X - cx, Y - cy, w, h, .02)) * l.campo; t = .84 + .16 * np.sin(fila * 7.3 + np.floor((X - cx + .19 * (fila % 2)) / .38) * 3.1); R = .33 * e
    l.pon(k, .03 + .055 * ss(.006, .030, junta) + .0035 * GRANO, np.asarray((.42, .17, .10)) * t[..., None] * (.55 + .45 * ss(.95, .3, np.hypot(X - cx, Y - cy)))[..., None], 0.0, .85, True)
    p = ss(R + .03, R - .03, hu); l.h -= .10 * p * k; l.c *= 1 - .96 * (p * k)[..., None]; l.ico *= ss(R - .01, R + .01, hu) * ss(.006, .016, junta)
    gri = ss(.035, .012, np.abs(np.sin(an * 3.5 + .4)) * np.hypot(X - cx, Y - cy)) * ss(R + .30, R, hu) * ss(R - .02, R, hu); l.h -= .03 * gri * k; l.c *= 1 - .6 * (gri * k)[..., None]
    l.brilla(np.exp(-((hu - R + .03) / .05) ** 2) * k * 1.0, (1.0, .34, .04))

# ------------------------------------------------------------------------------------------------ los dibujos (centro 0,0 · radio ~0,6)
def d_kill(l, x, y, e): foto(l, 'op_cae0', x - .085 * e, y - .02 * e, 1.10 * e, PLATA, r=0.45, recorte=(150, 190, 800, 920))
def d_headshot(l, x, y, e): anillo(l, x, y, .53 * e, .034 * e, PLATA, 0.05, .11 * e); calavera(l, x, y + .02 * e, .46 * e)
def d_doble(l, x, y, e):
    calavera(l, x + .27 * e, y + .10 * e, .40 * e, (.70, .67, .62), 0.02); calavera(l, x - .20 * e, y - .05 * e, .50 * e, base=0.12)
def d_triple(l, x, y, e):
    for s in (-1, 1): calavera(l, x + s * .41 * e, y + .13 * e, .35 * e, (.70, .67, .62), 0.02)
    calavera(l, x, y - .05 * e, .52 * e, base=0.12)
def d_multi(l, x, y, e):
    for s in (-1, 1): calavera(l, x + s * .24 * e, y + .36 * e, .29 * e, (.55, .52, .48), 0.0)
    for s in (-1, 1): calavera(l, x + s * .47 * e, y + .02 * e, .32 * e, (.72, .69, .64), 0.04)
    calavera(l, x, y - .13 * e, .48 * e, ORO, 0.12, m=1.0)
def d_racha5(l, x, y, e): laurel(l, x, y, .53 * e); letras(l, '5', x, y + .05 * e, .70 * e, (1.0, .90, .66), .08, .08, .46 * e, ico=True, bisel=.035)
def d_racha10(l, x, y, e): laurel(l, x, y, .53 * e); letras(l, '10', x, y + .05 * e, .62 * e, (1.0, .90, .66), .08, .08, .64 * e, ico=True, bisel=.035)
def d_venganza(l, x, y, e): flecha_aro(l, x, y, .57 * e, (1.0, .30, .20)); calavera(l, x, y + .01 * e, .42 * e, ojos=(1.3, .12, .03))
def d_sangre(l, x, y, e): gota(l, x, y - .02 * e, .60 * e)
def d_quemarropa(l, x, y, e): foto(l, 'shotgun_sawed', x - .06 * e, y - .08 * e, 1.34 * e, PLATA, giro=.38, espejo=True, alto=.16); chispazo(l, x + .53 * e, y + .24 * e, .34 * e)
def chispazo(l, x, y, e):
    an = np.arctan2(Y - y, X - x); q = np.hypot(X - x, Y - y) / e; f = np.exp(-q * (3.2 - 1.8 * np.abs(np.cos(an * 4 + .5)) ** 6)); l.brilla(np.clip(f * 1.7, 0, 1.6), (1.0, .55, .14))
def d_lejano(l, x, y, e):
    foto(l, 'op_cae1', x, y - .02 * e, .27 * e, HUESO, base=.05, alto=.03, recorte=(370, 110, 830, 910))
    q = np.hypot(X - x, Y - y); anillo(l, x, y, .55 * e, .045 * e, PLATA, .10)
    for a, b in ((X - x, Y - y), (Y - y, X - x)):
        plano(l, caja(np.abs(a) - .40 * e, b, .12 * e, .018 * e), PLATA, .09, .02, .012, halo=False)
        for m in (.34, .43): plano(l, caja(np.abs(a) - m * e, b, .013 * e, .05 * e), PLATA, .09, .02, .01, halo=False)
def d_granada(l, x, y, e): foto(l, 'g_frag', x - .04 * e, y, .90 * e, (.52, .60, .36), m=.55, r=.42, giro=-.12)
def d_silencioso(l, x, y, e): cuchillo(l, x, y + .02 * e, .66 * e, np.radians(52))
def d_colateral(l, x, y, e):
    calavera(l, x + .24 * e, y - .05 * e, .42 * e, (.72, .69, .64), 0.03); calavera(l, x - .32 * e, y - .05 * e, .42 * e, base=0.05)
    t = np.exp(-((Y - y - .15 * e) / (.026 * e)) ** 2) * ss(-.72 * e, -.1 * e, X - x) * ss(.56 * e, .50 * e, X - x); l.brilla(t * 1.7, (1.0, .50, .10)); bala(l, x + .56 * e, y + .15 * e, .27 * e, 0, .24)
def d_atraves(l, x, y, e): muro(l, x, y, .74 * e, .60 * e, e); bala(l, x + .06 * e, y + .03 * e, .78 * e, np.radians(30), .16)
def d_fuego(l, x, y, e):
    k = llama(l, x, y - .02 * e, .60 * e, (.95, .24, .03), .06); l.brilla(k * ss(.7, -.6, (Y - y) / e) * .55, (1.0, .30, .02)); k = llama(l, x + .01 * e, y - .20 * e, .36 * e, (1.0, .72, .22), .13); l.brilla(k * .55, (1.0, .62, .12))
LISTA = [("kill", "KILL", "acero", 1), ("headshot", "HEADSHOT", "ambar", 2), ("quemarropa", "QUEMARROPA", "ambar", 2), ("lejano", "TIRO LEJANO", "ambar", 2),
    ("granada", "GRANADA", "ambar", 2), ("fuego", "FUEGO", "ambar", 2), ("silencioso", "SILENCIOSO", "ambar", 2), ("atraves", "TRASPASADO", "ambar", 2),
    ("sangre", "PRIMERA SANGRE", "rojo", 3), ("venganza", "VENGANZA", "rojo", 3), ("doble", "DOBLE KILL", "rojo", 2), ("triple", "TRIPLE KILL", "rojo", 3),
    ("multi", "MULTI KILL", "oro", 4), ("racha5", "RACHA DE 5", "oro", 4), ("racha10", "RACHA DE 10", "oro", 4), ("colateral", "COLATERAL", "oro", 4)]

# ------------------------------------------------------------------------------------------------ los tres cuerpos
PLACA = [(-.50, 1.0), (.50, 1.0), (.80, .70), (.80, -.60), (0, -1.0), (-.80, -.60), (-.80, .70)]
def cuerpo_a(l, tono, nivel, nombre):
    luz, osc, lin = map(np.asarray, TONO[tono]); d = poli(PLACA); t = -d; l.a = borde(d); mar = ORO if tono == "oro" else ACERO
    l.pon(l.a, .13 * ss(0, .045, t) - .105 * ss(.095, .120, t) + .0016 * RAYAS * ss(.12, .10, t), mar, 1.0, .30)
    ran = ss(.050, .056, t) * ss(.076, .070, t); l.h -= .03 * ran; l.c = mez(l.c, lin, ran[..., None]); l.m *= 1 - ran; l.brilla(ran * .55, lin)
    f = ss(.116, .124, t); q = np.hypot(X, (Y - .22) * .95); rad = np.exp(-(q / .46) ** 2)
    c = mez(osc, luz, (rad * .92)[..., None]); tr = .5 + .5 * np.sin((X + Y) * 95); c = c * (1 - .16 * (tr > .72)[..., None] * (1 - rad)[..., None])
    l.pon(f, .025 + .003 * MANCHA * .3, c, .15, .30); l.brilla(f * rad ** 1.6 * (.40 if tono != 'oro' else .16), luz)
    l.campo = f * (Y > -.36)
    b = caja(X, Y + .475, .80, .150); kb = borde(np.maximum(b, d + .055)); tb = np.minimum(-b, t - .055)
    l.pon(kb, .10 + .035 * ss(0, .02, tb) + .0012 * RAYAS, OSCURO, 1.0, .38)
    letras(l, nombre, 0, -.475, .185, (1, 1, 1) if tono != "oro" else (1.0, .86, .52), .13, .02, 1.36, .35, .4); l.luz += (kb * (l.h > .1355))[..., None] * np.array((.34, .33, .31))
    for i in range(nivel):                                       # galones: cuánto vale
        y0 = -.715; x0 = (i - (nivel - 1) / 2) * .115; v = np.abs(X - x0) * .75 + (Y - y0); k = borde(np.maximum(np.abs(v) - .017, np.abs(X - x0) - .044)); l.pon(k * f, .06, lin, .4, .3); l.brilla(k * f * .6, lin)
def cuerpo_b(l, tono, nivel, nombre):
    luz, osc, lin = map(np.asarray, TONO[tono]); d = caja(X, Y, .66, 1.0, .30); t = -d; ag = np.hypot(X, Y - .82); d = np.maximum(d, .062 - ag); l.a = borde(d); mar = ORO if tono == "oro" else (.66, .69, .73)
    l.pon(l.a, .10 * ss(0, .05, t), osc * 2.2 + .02, .0, .5); l.brilla(l.a * ss(.075, .05, t) * .10, lin); l.c = mez(l.c, lin * .8, (ss(.075, .05, t))[..., None])
    p = ss(.070, .078, t); l.pon(p * l.a, .10 + .05 * ss(.075, .13, t) - .045 * ss(.135, .19, t) + .0024 * RAYAS + .004 * np.exp(-((ag - .10) / .02) ** 2), np.asarray(mar) * .82, 1.0, .40)
    letras(l, nombre, 0, -.60, .18, (.04, .045, .05), 0, .03, 1.00, hunde=True)
    for i in range(nivel): k = borde(caja(X - (i - (nivel - 1) / 2) * .13, Y + .80, .045, .016)); l.pon(k, .10, lin, 0, .4); l.brilla(k * .5, lin)
def sombrea(l):
    h = l.h; hs = nd.gaussian_filter(h, 0.9); gy, gx = np.gradient(hs, PX); n = np.stack([-gx * 1.05, gy * 1.05, np.ones_like(h)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
    n = n * (1 - l.nk[..., None]) + l.n * l.nk[..., None]; n[..., 0] += .012 * GRANO * l.m; n[..., 1] += .012 * RAYAS * l.m; n /= np.linalg.norm(n, axis=-1, keepdims=True)
    ao = np.ones_like(h)
    for s, f in ((5, 5.5), (14, 3.8), (34, 2.0)): ao *= np.clip(1 - f * np.maximum(nd.gaussian_filter(h, s) - h, 0), .25, 1)
    som = np.zeros_like(h)
    for i in range(1, 9): som = np.maximum(som, np.clip((nd.shift(h, (i * 3.2, i * 2.2), order=1) - h - i * .011) * 16, 0, 1))
    som = 1 - .55 * nd.gaussian_filter(som, 3.0)
    rx, ry = 2 * n[..., 2] * n[..., 0], 2 * n[..., 2] * n[..., 1]; r = l.r
    u = ry * .85 - rx * .50
    def entorno(b): return .16 + 1.55 * ss(.18 - b, .62 + b, u) + .55 * np.exp(-((u + .06) / (.10 + b)) ** 2) + .50 * np.exp(-((rx - .72) / (.13 + b)) ** 2)
    env = entorno(.0) * (1 - r)[...] + entorno(.45) * r; cal = ss(.15, .9, -ry * .8 + rx * .35)[..., None] * np.array((.62, .36, .15))
    dif = np.clip(n @ np.array((-.42, .62, .66)), 0, 1); met = l.c * (env[..., None] + cal * .8) * .92; no = l.c * (.34 + .95 * dif)[..., None]
    v = n @ np.array((-.27, .40, .876)); esp = np.clip(v, 0, 1) ** (6 + 90 * (1 - r)) * (1 - r) * .85
    c = met * l.m[..., None] + no * (1 - l.m)[..., None] + esp[..., None] * (1 - l.m * .65)[..., None]
    cur = np.clip((h - nd.gaussian_filter(h, 3)) * 26, 0, 1) * l.m; c = c * (1 + .45 * cur[..., None]); c *= (ao * som)[..., None]; c += l.luz * (.35 + .65 * ao[..., None])
    c = 1 - np.exp(-c * 1.42); return np.clip(c, 0, 1) ** .88
def guarda(c, a, ruta, lado=256):
    im = np.dstack([c * a[..., None], a]); im = np.stack([np.asarray(Image.fromarray(im[..., i].astype('f4')).resize((lado, lado), Image.LANCZOS)) for i in range(4)], -1)
    al = np.clip(im[..., 3:], 0, 1); rgb = np.where(al > .003, im[..., :3] / np.maximum(al, .003), 0); Image.fromarray((np.clip(np.dstack([rgb, al]), 0, 1) * 255 + .5).astype('u1')).save(ruta)
def haz(q, sal):
    i, nom, tono, niv = q
    l = Lienzo(); cuerpo_a(l, tono, niv, nom); globals()['d_' + i](l, 0, .265, .95); guarda(sombrea(l), l.a, f'{sal}/a_{i}.png')
    l = Lienzo(); cuerpo_b(l, tono, niv, nom); a = l.a; l.campo = borde(caja(X, Y - .06, .52, .50, .04)); globals()['d_' + i](l, 0, .08, .86)
    k = l.obj[..., None]; gris = (l.c @ np.array((.3, .55, .15)))[..., None]; met = np.asarray(ORO if tono == "oro" else (.80, .83, .87)); l.c = l.c * (1 - k) + (gris * .55 + .42) * met * k; l.m = np.maximum(l.m, l.obj); l.luz *= 1 - .8 * k
    guarda(sombrea(l), a, f'{sal}/b_{i}.png')
    l = Lienzo(); l.campo = borde(caja(X, Y - .20, .62, .50)); globals()['d_' + i](l, 0, .20, .95); ico = np.clip(l.ico, 0, 1); luz, osc, lin = map(np.asarray, TONO[tono]); d = poli(PLACA)
    c = np.broadcast_to(np.array((.035, .047, .062)), (W, W, 3)).copy(); al = borde(d) * .66; ln = borde(np.abs(d + .022) - .020); c = mez(c, lin, ln[..., None]); al = np.maximum(al, ln)
    fr = borde(np.maximum(caja(X, Y + .76, .8, .30), d + .04)) * 0; x = Lienzo(); letras(x, nom, 0, -.49, .185, (1, 1, 1), 0, ancho=1.38, ico=True); t = np.maximum(ico, x.ico)
    ti = np.where((x.ico > ico)[..., None], np.array((.93, .95, .97)), np.array((.95, .96, .98)) if tono == "acero" else lin * .55 + .45); c = mez(c, ti, t[..., None]); al = np.maximum(al, t)
    for j in range(niv): k = borde(caja(X - (j - (niv - 1) / 2) * .13, Y + .73, .045, .016)); c = mez(c, lin, k[..., None]); al = np.maximum(al, k)
    guarda(c, al, f'{sal}/c_{i}.png'); print(i, flush=True)
CELDA = (176, 212)                                                  # de los 220 px de la medalla entera; 4 × 4 en el orden de LISTA (systems/modes/medallas.gd, ORDEN)
def celda(q):
    i, nom, tono, niv = q; l = Lienzo(); cuerpo_a(l, tono, niv, nom); globals()['d_' + i](l, 0, .265, .95); c = sombrea(l)
    im = np.dstack([c * l.a[..., None], l.a]); im = np.stack([np.asarray(Image.fromarray(im[..., k].astype('f4')).resize((220, 220), Image.LANCZOS)) for k in range(4)], -1)
    im = np.clip(im[4:216, 22:198], 0, 1); al = im[..., 3]; som = np.clip(nd.gaussian_filter(nd.shift(al, (2, 0)), 2.6) * .62, 0, 1); a2 = al + som * (1 - al)      # sombra finita: se lee sobre fondos claros
    return np.dstack([np.where(a2[..., None] > .003, im[..., :3] / np.maximum(a2, .003)[..., None], 0), a2])
def lamina(ruta):
    from multiprocessing import Pool
    with Pool(4) as p: t = p.map(celda, LISTA, chunksize=1)
    f = np.vstack([np.hstack(t[k:k + 4]) for k in range(0, 16, 4)]); Image.fromarray((np.clip(f, 0, 1) * 255 + .5).astype('u1')).save(ruta, quality=94, method=6, exact=False); print(ruta, f.shape)
if __name__ == '__main__':
    if sys.argv[1] == 'lamina': lamina(AQ + '/../../systems/ui/medallas.webp'); sys.exit()
    sal = sys.argv[1]; os.makedirs(sal, exist_ok=True); pide = sys.argv[2:]
    from multiprocessing import Pool
    with Pool(4) as p: p.starmap(haz, [(q, sal) for q in LISTA if not pide or q[0] in pide], chunksize=1)
