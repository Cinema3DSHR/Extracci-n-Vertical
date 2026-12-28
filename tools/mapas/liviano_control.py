#!/usr/bin/env python3
"""liviano_control.py [módulo…] — nada que frene puede ser invisible en MERIDIANO LIVIANO. Por cada choque de modulo.json tira rayos contra sus cuatro costados y su tapa: si en el
mapa completo (out/completo, ver liviano.py) hay algo dibujado que se ve desde donde se camina, y en el liviano no hay nada, falla. Sin nombres, revisa todos los módulos que tienen versión liviana. También falla si hay
más de 0,25 por mil de la vista en negro donde el completo no es negro. Sale con 1 si hay fallas."""
import glob, json, math, os, sys
import numpy as np
from PIL import Image
AQUI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, AQUI)
import alcance, liviano as L
HOY = L.BASE + "/nightfall"
def malla(mod, base):
    s = f"{base}/{mod}/h/"; X = json.load(open(s + "indice.json")); T = np.concatenate([alcance.leer(s + z + ".bin", q["cortes"])[0].reshape(-1, 3, 3) for z, q in X.items() if z != "tonos"]).astype(float)
    return T[:, ::-1] if any(q.get("una_cara") for z, q in X.items() if z != "tonos") else T
def dado(r, O, D, l):                                                    # ¿hay algo dibujado en el rayo? (cualquiera de las dos caras)
    return r.tapa(O, D, l)
def controlar(mod, ver=True):
    J = json.load(open(f"{L.BASE}/nightfall/{mod}/modulo.json")); A, B = L.Rayos(malla(mod, L.COMPLETO)), L.Rayos(malla(mod, HOY)); O, D, F, I, W = [], [], [], [], []
    for i, c in enumerate(J["choques"]):
        x, z, y0, w, h, d, rot = [float(q) for q in c[:7]]; g = math.radians(-rot); X, Z = np.array([math.cos(g), 0, -math.sin(g)]), np.array([math.sin(g), 0, math.cos(g)])
        for n, m, u, a in ((X, w / 2, Z, d / 2), (-X, w / 2, Z, d / 2), (Z, d / 2, X, w / 2), (-Z, d / 2, X, w / 2)):
            nu, nv = max(2, min(12, int(a * 2 / .15))), max(2, min(12, int(h / .15)))
            for s in (np.arange(nu) + .47) / nu * 2 - 1:
                for v in (np.arange(nv) + .5) / nv: O.append(np.array([x, y0 + h * v, z]) + u * (a * s) + n * (m + .01)); D.append(-n); F.append(2 * m + .02); I.append(i); W.append(a * 2 / nu * h / nv)
    O, D, F, I = np.array(O), np.array(D), np.array(F), np.array(I); a, b = dado(A, O, D, F), dado(B, O - D * .09, D, F + .15); q = np.nonzero(a & ~b)[0]
    # de lo que falta, cuenta lo que en el mapa completo se ve desde tres puntos de los caminos (no lo enterrado entre dos paredes ni el dorso de algo pegado al muro)
    if len(q):
        P = np.array(json.load(open(f"{L.BASE}/nightfall/{mod}/nav.json"))["p"], float).reshape(-1, 3); r = A.s.run(O[q].astype("f4"), D[q].astype("f4"), dists=F[q].astype("f4"), output=1); H = O[q] + D[q] * r["tfar"].astype(float)[:, None]; N = A.N[r["primID"]]; ve = np.zeros(len(q), int); g = np.random.default_rng(1)
        for y in (.9, 1.7):
            OJ = P + [0, y, 0]; d = np.linalg.norm(OJ[None] - H[:, None], axis=2); cerca = np.argsort(d, 1)[:, :40]; lejos = np.argsort(d + (d > 14) * 99, 1)[:, :min(len(P), 400)][:, ::10]
            for k in np.concatenate([cerca, lejos], 1).T:
                e = OJ[k]; v = H - e; l = np.linalg.norm(v, axis=1); v = v / l[:, None]; ve += ~A.tapa(e, v, l - .003) & (np.abs((v * N).sum(1)) > .15)
        t = r["tfar"].astype(float); maciza = np.array([c[9] == "concrete" for c in J["choques"]])[I[q]] & (t > .04) & (t < F[q] - .03)          # adentro de una pared no hay nada que ver
        for i, c in enumerate(J["choques"]):                             # ni en el encuentro de dos paredes
            if c[9] == "concrete" and abs(float(c[6]) % 90) < .01: w, d = (c[3], c[5]) if abs(float(c[6]) % 180) < .01 else (c[5], c[3]); maciza |= (I[q] != i) & (np.abs(H[:, 0] - c[0]) < w / 2 + .005) & (np.abs(H[:, 2] - c[1]) < d / 2 + .005) & (H[:, 1] > c[2] - .01) & (H[:, 1] < c[2] + c[4] + .01)
        b[q[(ve < 3) | maciza]] = True
    falta = np.bincount(I, a & ~b, len(J["choques"])); m2 = np.bincount(I, (a & ~b) * np.array(W), len(J["choques"])); hay = np.bincount(I, a, len(J["choques"])); mal = []
    for i, c in enumerate(J["choques"]):
        if falta[i] > max(3, .15 * hay[i]) and m2[i] > .4: mal.append((falta[i] / hay[i], c, m2[i]))
    if ver: print("%-16s %4d choques · %d fallas" % (mod, len(J["choques"]), len(mal)))
    for f, c, a in sorted(mal, key=lambda q: -q[0])[:12]: print("   FALTA %3.0f%%  en %s  caja %s  piso %.2f  %s  %.2f m²" % (f * 100, c[:2], c[3:6], c[2], c[9], a))
    return len(mal)
def pintura(mod, base):
    s = f"{base}/{mod}/h/"; X = json.load(open(s + "indice.json")); T, U, Z, I = [], [], [], []
    for z, q in X.items():
        if z == "tonos": continue
        r = alcance.leer(s + z + ".bin", q["cortes"]); T.append(r[0].reshape(-1, 3, 3).astype(float)); U.append(r[1].reshape(-1, 3, 2).astype(float)); Z += [len(I)] * len(T[-1]); I.append(np.asarray(Image.open(s + z + ".webp").convert("RGB"), np.float32))
    return np.concatenate(T), np.concatenate(U), np.array(Z), I
def mirar(P, R, O, D):
    r = R.s.run(O.astype("f4"), D.astype("f4"), dists=np.full(len(O), 40, "f4"), output=1); k = r["primID"].astype(int); h = k >= 0; t = r["tfar"].astype(float); c = np.zeros((len(O), 3), np.float32); T, U, Z, I = P
    w = L.bari(T[k[h]], (O + D * t[:, None])[h]); uv = (U[k[h]] * w[..., None]).sum(1); z = Z[k[h]]; q = np.zeros((len(uv), 3), np.float32)
    for i in np.unique(z): q[z == i] = L.leer_img(I[i], uv[z == i])
    c[h] = q; return k, t, c.max(1)
def negro(mod, n=600000, ver=True):
    """Lo negro que en el completo no es negro, mirando para todos lados desde los caminos: parte de la vista (por mil) y dónde."""
    g = np.random.default_rng(3); N = np.array(json.load(open(f"{L.BASE}/nightfall/{mod}/nav.json"))["p"], float).reshape(-1, 3); O = N[g.integers(len(N), size=n)] + np.stack([0 * g.random(n), g.choice([.9, 1.6], n), 0 * g.random(n)], 1)
    D = g.normal(size=(n, 3)); D /= np.linalg.norm(D, axis=1)[:, None]; A, B = pintura(mod, L.COMPLETO), pintura(mod, HOY); ka, ta, ca = mirar(A, L.Rayos(A[0]), O, D); kb, tb, cb = mirar(B, L.Rayos(B[0]), O, D)
    d = np.abs(ta - tb); m = (ka >= 0) & (kb >= 0) & ((d < .12) & (cb < 12) & (ca > 45) | (d < .3) & (cb < 5) & (ca > 20))      # lo segundo: falta la tapa de algo oscuro y se ve el fondo sin luz (la tarima del auto)
    T = B[0][kb[m]]; pr = 1000 * m.sum() / n; v, c = np.unique(np.concatenate([T.min(1), T.max(1)], 1).round(2), axis=0, return_counts=True)
    if ver:
        print("%-16s negro de más: %.2f por mil de la vista" % (mod, pr))
        for i in np.argsort(-c)[:10]: print("   %5.2f  de %s a %s" % (1000 * c[i] / n, v[i][:3].tolist(), v[i][3:].tolist()))
    return pr
if __name__ == "__main__":
    M = sys.argv[1:] or sorted(os.path.basename(os.path.dirname(os.path.dirname(q))) for q in glob.glob(HOY + "/*/h/indice.json") if "una_cara" in open(q).read()); n = sum(controlar(m) + (negro(m) > .25) for m in M); print("CONTROL: %d fallas" % n); sys.exit(1 if n else 0)
