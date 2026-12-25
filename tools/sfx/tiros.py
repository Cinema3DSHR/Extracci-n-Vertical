#!/usr/bin/env python3
"""DISPAROS, IMPACTOS Y BALAS QUE PASAN (dueño 25/12/2026: «sonidos de las armas con silenciador y sin, por tipo de arma, los disparos que pasan cerca, los impactos en pared, madera, chapa, suelo y cuerpos»).
   tiros.py <carpeta de tomas crudas> [salida]        → assets/sonidos/{tiro,sil,imp,pasa,rebote}_*_<i>.wav
Las tomas salen de tomas_eleven.py (d_, w_, u_ = disparos; i_, j_ = impactos; c_, k_ = cuerpos; p_, q_ = balas que pasan). De cada una se usa un golpe entero y limpio, nunca una ráfaga pegada.
DISPARO = tres capas de grabaciones: CHASQUIDO (el golpe, 5 variantes de una misma sesión), CUERPO (la misma onda más grave) y COLA (el eco del campo de tiro). El calibre se da con el tono
del golpe (más grande = más grave y más largo). SILENCIADO = el mismo golpe sin explosión: opaco y corto, con el gas y el cierre del arma; en los supersónicos queda el chasquido de la bala."""
import glob, os, sys, wave
os.environ.setdefault("OMP_NUM_THREADS", "1"); os.environ.setdefault("OPENBLAS_NUM_THREADS", "1")
import numpy as np
from scipy.signal import butter, sosfiltfilt, sosfilt
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pasos import leer, env, SR
SAL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "sonidos")
OIDO = butter(2, [300, 5000], "band", fs=SR, output="sos")
RNG = np.random.default_rng(7)
_c = {}
def golpes(f, sep=.06, um=.18):
    """[(desde, muestras libres hasta el siguiente)]"""
    if f in _c: return _c[f]
    x = leer(f"{CRUDO}/{f}.mp3"); e = env(x, 3)[::44]; m = np.percentile(e, 99.8); g = []
    for i in np.argsort(-e):
        if e[i] < um * m: break
        if all(abs(i - j) > sep * 1000 for j in g): g.append(int(i))
    g.sort(); r = []
    for k, i in enumerate(g):
        a = i
        while a > max(0, i - 25) and e[a] > .07 * e[i]: a -= 1
        fin = g[k + 1] if k + 1 < len(g) else len(e)
        if k + 1 < len(g):
            while fin > i + 30 and e[fin] > .10 * e[g[k + 1]]: fin -= 1
        r.append((a * 44, (fin - a) * 44))
    _c[f] = (x, r); return _c[f]
def toma(f, k, seg=2.0):
    x, r = golpes(f); a, n = r[k]; y = x[max(0, a - 40):a + min(n, int(SR * seg))].copy(); c = min(len(y) // 3, int(SR * .06)); y[-c:] *= np.cos(np.linspace(0, np.pi / 2, c)) ** 2; return y / abs(y).max()
def tono(y, k):                                                                             # k < 1 = más grave y más largo (más calibre)
    n = np.arange(0, len(y) - 1, k); return np.interp(n, np.arange(len(y)), y)
def filtro(y, lo=None, hi=None, o=2):
    if lo: y = sosfilt(butter(o, lo, "high", fs=SR, output="sos"), y)
    if hi: y = sosfilt(butter(o, hi, "low", fs=SR, output="sos"), y)
    return y
def db(v): return 10 ** (v / 20)
def cae(y, tau, desde=0.0): t = np.maximum(np.arange(len(y)) / SR - desde, 0); return y * np.exp(-t / tau)
def junta(seg, *capas):                                                                       # capas = (onda, dB, segundos de retraso)
    r = np.zeros(int(SR * seg))
    for y, g, t in capas:
        a = int(SR * t); n = min(len(y), len(r) - a)
        if n > 0: r[a:a + n] += y[:n] * db(g)
    return r
def deja(y, nivel, fin=.12, techo=.97):
    """Nivel por lo que se oye en los primeros 90 ms; el pico se redondea (como un compresor), nunca se corta."""
    o = sosfilt(OIDO, y)[:int(SR * .09)]; y = y * db(nivel) / (np.sqrt((o * o).mean()) + 1e-9)
    s = .55; y = np.where(abs(y) < s, y, np.sign(y) * (s + (techo - s) * np.tanh((abs(y) - s) / (techo - s) * .8)))
    c = min(int(SR * fin), len(y) // 2); y[-c:] *= np.linspace(1, 0, c) ** 1.6; y[:12] *= np.linspace(0, 1, 12); return y

# ---- disparos: nombre → (golpes, tono, cuerpo dB, cola (toma, golpe, dB, tono), segundos, nivel)
P9 = [("d_9mm_b__0", k) for k in range(5)]; R5 = [("w_556_b__0", k) for k in range(5)]; G5 = [("d_50_a__0", k) for k in (2, 4, 6)]
TIRO = {
 "tiro_pistola": (P9, 1.00, -9, ("w_45_a__0", 1, -9, 1.15), .80, -10), "tiro_45": (P9, .80, -4, ("d_45_b__0", 12, -11, .95), .85, -9.5),
 "tiro_9mm": ([("d_smg_b__0", 3), ("d_smg_b__0", 17), ("d_9mm_b__0", 1), ("d_9mm_b__0", 2)], 1.07, -11, ("d_smg_b__0", 17, -9, 1.0), .70, -10.5), "tiro_57": (R5, 1.30, -14, ("w_556_b__1", 0, -12, 1.2), .65, -10.5),
 "tiro_556": (R5, 1.00, -7, ("w_556_b__1", 0, -5, 1.0), .95, -9), "tiro_762": (R5, .80, -3, ("w_762_a__0", 7, -9, .95), 1.05, -8.5), "tiro_dmr": (R5, .72, -2, ("w_dmr_a__0", 23, -8, .9), 1.25, -8.5),
 "tiro_magnum": (P9, .66, -1, ("w_mag_a__0", 2, -8, .85), 1.15, -8.5), "tiro_escopeta": (P9, .58, 1, ("w_esc_a__0", 11, -5, 1.0), 1.25, -8),
 "tiro_sniper": (G5, .84, -2, ("w_snip_a__1", 14, -9, .95), 1.9, -8), "tiro_50": (G5, .62, 2, ("d_mag_b__0", 0, -7, .8), 2.2, -7.5)}
# ---- silenciados: nombre → (golpes, tono, corta (s), brillo Hz, chasquido de la bala dB, gas dB, cierre (archivo, dB, retraso, tono), segundos, nivel)
SIL = {
 "sil_pistola": (P9, .92, .016, 2300, None, -13, ("rec_p_corredera", -13, .055, 1.25), .34, -15), "sil_9mm": (P9, 1.0, .014, 2600, None, -15, ("rec_cerrojo", -12, .040, 1.45), .30, -15),
 "sil_556": (R5, .92, .018, 2800, -10, -13, ("rec_cerrojo", -13, .045, 1.25), .42, -14), "sil_762": (R5, .74, .024, 2200, -11, -12, ("rec_cerrojo", -14, .055, 1.05), .48, -13.5),
 "sil_sniper": (G5, .70, .034, 2000, -8, -11, None, .75, -12.5), "sil_escopeta": (P9, .52, .040, 1700, None, -10, None, .60, -12.5)}
# ---- golpes sueltos: nombre → ([(toma, golpe)], capa de abajo o None, segundos, nivel, pasa altos)
SUELTO = {
 "imp_hormigon": ([("j_horm_a__0", 0), ("j_horm_a__2", 0), ("j_horm_b__0", 0), ("j_horm_b__1", 0), ("j_horm_b__3", 0), ("i_horm_b__0", 1)], None, .55, -14, 110),
 "imp_yeso": ([("i_yeso_a__0", k) for k in range(5)], None, .30, -15, 110), "imp_madera": ([("i_mad_a__0", k) for k in range(5)], None, .34, -14, 110),
 "imp_chapa": ([("j_chapa_b__0", 0), ("j_chapa_b__1", 0), ("j_chapa_b__2", 0), ("j_chapa_b__3", 0)], [("j_chapa_a__%d" % k, 0, -1) for k in range(4)], .45, -15, 120),
 "imp_acero": ([("j_acero_a__%d" % k, 0) for k in range(4)], None, .42, -14, 110), "imp_piso": ([("j_piso_a__1", 0), ("j_piso_a__3", 0), ("j_piso_a__2", 0), ("j_piso_a__0", 0)], [("i_horm_b__0", 2, -5)], .50, -15, 120),
 "imp_tierra": ([("j_tierra_a__1", 0), ("j_tierra_a__3", 0), ("i_tierra_a__0", 1), ("i_tierra_a__0", 3)], None, .45, -16, 90), "imp_tela": ([("i_tela_a__0", k) for k in range(4)], None, .25, -17, 80),
 "imp_vidrio": ([("i_vidrio_a__0", k) for k in range(4)], [("j_piso_a__0", 0, -7)], .45, -14, 150),
 "imp_cuerpo": ([("k_torso_a__0", 0), ("k_torso_a__1", 0), ("k_torso_a__2", 0), ("k_torso_a__3", 0), ("c_torso_a__0", 2)], None, .32, -13, 75), "imp_miembro": ([("c_torso_a__0", k) for k in (0, 1, 3, 4)], None, .22, -15, 100),
 "imp_cabeza": ([("k_cabeza_a__2", 0), ("k_cabeza_a__1", 0), ("c_cabeza_a__0", 0), ("c_cabeza_a__0", 1)], None, .36, -12.5, 80), "imp_chaleco": ([("k_chaleco_a__2", 0), ("k_chaleco_a__0", 0), ("k_chaleco_a__1", 0)], None, .30, -14, 70),
 "pasa_super": ([("q_super_b__0", 0), ("p_super_a__0", 0), ("p_super_a__0", 1), ("q_super_b__1", 0), ("q_super_b__2", 0)], None, .40, -12, 250), "pasa_sub": ([("q_super_b__3", 0), ("q_sub_a__2", 0), ("q_sub_a__1", 0), ("q_sub_b__2", 0)], None, .30, -15, 300),
 "rebote": ([("q_reb_a__0", 0), ("q_reb_b__0", 0), ("q_reb_b__1", 0), ("q_reb_b__2", 0), ("q_reb_a__1", 0)], None, .75, -16, 300)}

def tiro(n):
    gs, k, cu, (cf, ck, cd, ct), seg, niv = TIRO[n]; cola = filtro(tono(toma(cf, ck), ct), 180); r = []
    e = env(cola, 20); p = int(np.argmax(e)); cola = cola[max(0, p - int(SR * .004)):]; cola *= np.clip(np.arange(len(cola)) / SR / .035, 0, 1) ** 1.2                       # la cola entra cuando el golpe ya pasó
    for f, i in gs:
        y = toma(f, i, .9); y = tono(y, k); cuerpo = cae(filtro(tono(y, .58), 55, 420), .055); r.append(deja(junta(seg, (y, 0, 0), (cuerpo / abs(cuerpo).max(), cu, .001), (cola / abs(cola).max(), cd, .012)), niv, seg * .4))
    return r
def _foley(n): return [leer(f) for f in sorted(glob.glob(f"{SAL}/{n}_*.wav"))]
def silenciado(n):
    gs, k, tau, brillo, chas, gas, cierre, seg, niv = SIL[n]; fo = _foley(cierre[0]) if cierre else []; r = []
    for j, (f, i) in enumerate(gs):
        y = tono(toma(f, i, .5), k); golpe = cae(filtro(y, 70, brillo), tau, .004); g = RNG.normal(0, 1, int(SR * .25)); g = cae(filtro(g, 900, 5200), .045) * np.clip(np.arange(len(g)) / SR / .003, 0, 1); capas = [(golpe / abs(golpe).max(), 0, 0), (g / abs(g).max(), gas, .002)]
        if chas is not None: c = cae(filtro(y, 1800, 7500), .020, .002); capas.append((c / abs(c).max(), chas, 0))
        if cierre: z = tono(fo[j % len(fo)], cierre[3]); a = int(np.argmax(env(z, 4) > .15 * env(z, 4).max())); z = cae(filtro(z[a:a + int(SR * .16)], 500), .06); capas.append((z / abs(z).max(), cierre[1], cierre[2]))
        r.append(deja(junta(seg, *capas), niv, seg * .4))
    return r
def suelto(n):
    gs, abajo, seg, niv, hp = SUELTO[n]; r = []
    for j, (f, k) in enumerate(gs):
        capas = [(toma(f, k, seg), 0, 0)]
        if abajo: b = abajo[j % len(abajo)]; capas.append((toma(b[0], b[1], seg), b[2], 0))
        r.append(deja(filtro(junta(seg, *capas), hp), niv, seg * .35))
    return r

if __name__ == "__main__":
    CRUDO = sys.argv[1]; out = sys.argv[2] if len(sys.argv) > 2 else SAL; os.makedirs(out, exist_ok=True); tot = 0
    for q, fn in ((TIRO, tiro), (SIL, silenciado), (SUELTO, suelto)):
        for n in q:
            for v in glob.glob(f"{out}/{n}_[0-9].wav"): os.remove(v)
            for i, y in enumerate(fn(n)):
                d = (np.clip(y, -1, 1) * 32700).astype("<i2"); tot += len(d) * 2
                with wave.open(f"{out}/{n}_{i}.wav", "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(d.tobytes())
    print("total %.2f MB sin comprimir" % (tot / 1e6))
