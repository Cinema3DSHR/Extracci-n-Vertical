"""DÓNDE VA EL LÁSER DE FÁBRICA (laser_r) EN CADA ARMA: busca en la malla un lugar plano, apoyado en todo el largo del aparato y con el frente despejado (el rayo sale de su
vidrio). Agrega a data/montajes.json el campo  laser [x, y, z, 1 = colgado abajo · 0 = acostado en el costado izquierdo]  y, si va al costado,  laser_d = la x del mismo
lugar en el costado derecho: en 1.ª persona el arma se dibuja en espejo con el hombro izquierdo y el aparato tiene que seguir viéndose de su lado.
  python3 tools/piezas/laser.py <carpeta de exportar_armas.tscn>          (montajes.py lo corre solo al terminar)"""
import json, os, sys
import numpy as np
F = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "data", "montajes.json")
LARGO, ANCHO, OJO = .036, .018, .020                                               # del aparato: apoyo a lo largo, a lo ancho, y altura del vidrio sobre la base
def rayos(T, eje, A, B):
    """Primer choque de rayos que van hacia + en `eje` (0 = desde la izquierda, 1 = desde abajo, 2 = desde adelante) en los puntos (A, B) de los otros dos ejes."""
    o = [k for k in (0, 1, 2) if k != eje]; p = T[:, :, o]; d = T[:, :, eje]; r = np.full(len(A), np.inf)
    lo, hi = np.array([min(A), min(B)]) - 1e-4, np.array([max(A), max(B)]) + 1e-4; k = ((p.max(1) > lo) & (p.min(1) < hi)).all(1); p, d = p[k], d[k]
    a, b, c = p[:, 0], p[:, 1], p[:, 2]; den = (b[:, 1] - c[:, 1]) * (a[:, 0] - c[:, 0]) + (c[:, 0] - b[:, 0]) * (a[:, 1] - c[:, 1]); k = np.abs(den) > 1e-12; a, b, c, d, den = a[k], b[k], c[k], d[k], den[k]
    for i, (x, y) in enumerate(zip(A, B)):
        u = ((b[:, 1] - c[:, 1]) * (x - c[:, 0]) + (c[:, 0] - b[:, 0]) * (y - c[:, 1])) / den; v = ((c[:, 1] - a[:, 1]) * (x - c[:, 0]) + (a[:, 0] - c[:, 0]) * (y - c[:, 1])) / den; w = 1 - u - v
        q = (u >= -1e-6) & (v >= -1e-6) & (w >= -1e-6)
        if q.any(): r[i] = (u[q] * d[q, 0] + v[q] * d[q, 1] + w[q] * d[q, 2]).min()
    return r
def sitio(T, r, pist):
    mz, my = r["boca"][1], r["boca"][0]; dz = np.linspace(-LARGO / 2, LARGO / 2, 7); da = np.linspace(-ANCHO / 2, ANCHO / 2, 5); DZ, DA = [q.ravel() for q in np.meshgrid(dz, da)]; mejor = None
    def prueba(lado, a, z, malo):
        nonlocal mejor
        h = rayos(T, 0, a + DA, z + DZ) if lado else rayos(T, 1, DA, z + DZ); ok = np.isfinite(h) & (h < (0 if lado else my))
        if ok.mean() < .5: return
        s = np.percentile(h[ok], 12); f = np.mean(np.where(ok, np.clip(h - s, 0, .03), .03)); malo += f * 60                                # f = cuánto queda en el aire, en promedio
        c = (s - OJO, a) if lado else (0.0, s - OJO); q = np.array([0, -.004, .004]); adel = rayos(T, 2, c[0] + np.r_[q, 0, 0], c[1] + np.r_[0, 0, 0, .004, -.004])
        if (adel < z - LARGO / 2 - .002).any(): malo += 3                                    # algo del arma tapa el rayo
        if mejor is None or malo < mejor[0]: mejor = (malo, [float(s) if lado else 0.0, float(a) if lado else float(s), float(z), 0 if lado else 1], f)
    if not pist:
        z0 = r["lado"][2] if "lado" in r else (r["abajo"][1] if "abajo" in r else r["cano"][2] + .03)
        for z in np.arange(max(z0 - .02, mz + LARGO / 2 + .004), z0 + .045, .004):
            for a in np.arange(my - .036, my + .0121, .004): prueba(True, a, z, abs(z - z0) * 3 + abs(a - my) * 6)
    if pist or mejor is None or mejor[0] > .9:
        z0 = r["abajo"][1] if "abajo" in r else mz + .04
        for z in np.arange(max(mz + LARGO / 2, z0 - .02), z0 + .03, .003): prueba(False, 0, z, abs(z - z0) * 4 + (0 if pist else .5))
    return mejor
def otro_lado(T, y, z):
    """La x (positiva) de apoyo a la misma altura y al mismo largo, pero en el costado derecho."""
    DZ, DA = [q.ravel() for q in np.meshgrid(np.linspace(-LARGO / 2, LARGO / 2, 7), np.linspace(-ANCHO / 2, ANCHO / 2, 5))]; h = rayos(T * [-1, 1, 1], 0, y + DA, z + DZ); ok = np.isfinite(h) & (h < 0)
    return -float(np.percentile(h[ok], 12)) if ok.mean() >= .3 else None
def todas(R, src):
    A = json.load(open(os.path.join(src, "armas.json")))
    for i, r in R.items():
        if i == "_doc": continue
        T = np.fromfile(os.path.join(src, i + ".bin"), "<f4").reshape(-1, 3, 3).astype(float); m = sitio(T, r, A[i]["pistola"] or A[i]["clase"] == "pistol")
        if m is None: r.pop("laser", None); print("SIN LUGAR", i); continue
        r["laser"] = [round(v, 4) for v in m[1]]; r.pop("laser_d", None); d = None if m[1][3] else otro_lado(T, m[1][1], m[1][2])
        if d is not None and abs(d + m[1][0]) > .0015: r["laser_d"] = round(d, 4)                                    # (casi igual que el izquierdo: no hace falta anotarlo)
        print("%-14s %s %-34s puntaje %.2f · en el aire %.1f mm" % (i, "abajo " if m[1][3] else "costado", r["laser"][:3], m[0], m[2] * 1000))
if __name__ == "__main__": R = json.load(open(F)); todas(R, sys.argv[1]); json.dump(R, open(F, "w"), separators=(",", ":"))
