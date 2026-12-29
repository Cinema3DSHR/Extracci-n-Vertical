"""DÓNDE VA CADA PIEZA EN CADA ARMA: mide la malla (sin tocarla) y escribe data/montajes.json.
  godot --headless --path . tools/brazos_1p/exportar_armas.tscn -- <carpeta>     (saca las mallas)
  python3 tools/piezas/montajes.py <carpeta> [salida.json]
Espacio del arma: −Z adelante, +X derecha, +Y arriba. Por arma:
  riel [y de arriba, z de adelante, z de atrás, 1 = trae picatinny] · saca [cajas x0 y0 z0 x1 y1 z1: la mira que traía y que se quita al poner otra]
  boca [y, z, radio de la punta] · abajo [y, z] (empuñadura, delante de la mano; en 18 armas largas corrida a mano hacia atrás el 27/12/2026 para que llegue el brazo: no pisar) · frente [y, z] (láser, arriba del guardamanos) · lado [x, y, z] (linterna)
  carg [x, y, z, medio ancho, medio largo, inclinación en grados] (el fondo del cargador) · pozo [lo mismo, en la boca del brocal] + caja [c, h] del cargador de fábrica: con el tambor se saca entero · culata [y, z, medio alto] · cano [y, z, radio] (caño a la vista) · sin_culata"""
import json, os, sys
import numpy as np
AQUI = os.path.dirname(os.path.abspath(__file__)); D = os.path.join(AQUI, "..", "..", "data"); SRC = sys.argv[1]; SAL = sys.argv[2] if len(sys.argv) > 2 else os.path.join(D, "montajes.json")
A = json.load(open(os.path.join(SRC, "armas.json"))); AG = json.load(open(os.path.join(D, "agarres.json"))) if os.path.exists(os.path.join(D, "agarres.json")) else {}
MANO = json.load(open(os.path.join(AQUI, "a_mano.json"))) if os.path.exists(os.path.join(AQUI, "a_mano.json")) else {}
PASO = 0.003
from PIL import Image
def tono(i, a, T, r, cerca=None):
    """Color del metal de ESTA arma alrededor del riel y del caño (su propia textura) dividido por el gris de las piezas."""
    f = os.path.join(D, "..", "assets", "weapons_tex", a["model"] + "_color.webp"); u = os.path.join(SRC, i + ".uv")
    if not (os.path.exists(f) and os.path.exists(u)): return [.3, .3, .3]
    im = np.asarray(Image.open(f).convert("RGB")).astype(float) / 255; orm = np.asarray(Image.open(f.replace("_color", "_orm")).convert("RGB")).astype(float) / 255; U = np.fromfile(u, "<f4").reshape(-1, 3, 2).mean(1); c = T.mean(1)
    ar = np.linalg.norm(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]), axis=1); k = (c[:, 1] > r["boca"][0] - 0.02) & (c[:, 2] < a["grip"][2] + 0.02) & (ar > 0)
    if cerca is not None: k = (np.abs(c - cerca) < (.03, .07, .05)).all(1) & (ar > 0)
    if not k.any(): return None
    y = lambda I, v: I[np.clip((v[:, 1] % 1 * I.shape[0]).astype(int), 0, I.shape[0] - 1), np.clip((v[:, 0] % 1 * I.shape[1]).astype(int), 0, I.shape[1] - 1)]
    q, o = y(im, U[k]), y(orm, U[k]); p = ar[k] * (.15 + o[:, 2]); lin = np.where(q <= .04045, q / 12.92, ((q + .055) / 1.055) ** 2.4); j = np.argsort(lin.mean(1)); w = np.cumsum(p[j]) / p.sum(); m = lin[j][(w > .25) & (w < .80)]; mp = p[j][(w > .25) & (w < .80)]
    v = (m * mp[:, None]).sum(0) / mp.sum(); sa = (v.max() - v.min()) / v.max(); v = v if sa > .5 else v + (v.mean() - v) * .75          # negros y grises: sin el pardo del desgaste
    return [float(x) for x in np.clip(np.where(v <= .0031308, v * 12.92, 1.055 * np.maximum(v, 1e-9) ** (1 / 2.4) - .055) / .50, .30, 1.7)]
def perfil(T, dx, arriba=True, x0=0.0, z_=None):
    """Altura de arriba (o de abajo) a lo largo del arma, en una franja de ±dx alrededor del medio: rasteriza los triángulos."""
    P = T.reshape(-1, 3); z0, z1 = P[:, 2].min(), P[:, 2].max(); n = int((z1 - z0) / PASO) + 2; out = np.full(n, -9.0 if arriba else 9.0)
    for t in T:
        if t[:, 0].min() > x0 + dx or t[:, 0].max() < x0 - dx: continue
        # puntos sobre los lados del triángulo cada 2 mm y el interior por bandas
        for a, b in ((0, 1), (1, 2), (2, 0)):
            m = max(2, int(np.linalg.norm(t[b] - t[a]) / 0.002) + 1); q = t[a] + (t[b] - t[a]) * np.linspace(0, 1, m)[:, None]; q = q[np.abs(q[:, 0] - x0) <= dx]
            if not len(q) and (t[a][0] - x0) * (t[b][0] - x0) < 0: u = (x0 - t[a][0]) / (t[b][0] - t[a][0]); q = (t[a] + (t[b] - t[a]) * u)[None]
            if not len(q): continue
            i = ((q[:, 2] - z0) / PASO).astype(int); (np.maximum if arriba else np.minimum).at(out, i, q[:, 1])
    return z0, out
def casco2d(Q):
    P = sorted(set(map(tuple, np.round(Q, 5)))); cr = lambda o, a, b: (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0]); r = []
    for S in (P, P[::-1]):
        h = []
        for p in S:
            while len(h) > 1 and cr(h[-2], h[-1], p) <= 1e-9: h.pop()
            h.append(p)
        r += h[:-1]
    return np.array(r)
def tramos(T, y, chicas=False):
    """Los triángulos de las partes sueltas (unidas por vértices) que son la mira telescópica: [desde, cuántos]… en el orden de la malla."""
    u, inv = np.unique(np.round(T.reshape(-1, 3), 4), axis=0, return_inverse=True); I = inv.reshape(-1, 3); par = np.arange(len(u))
    def f(x):
        while par[x] != x: par[x] = par[par[x]]; x = par[x]
        return x
    for a, b, c in I: par[f(b)] = f(a); par[f(c)] = f(a)
    r = np.array([f(k) for k in range(len(u))]); E = {c: (u[r == c].min(0), u[r == c].max(0)) for c in np.unique(r)}
    malos = {c for c, (a, b) in E.items() if (b[1] > y + .03 if not chicas else (b[1] > y + .020 and a[1] > y - .012 and b[2] - a[2] < .09 and b[0] - a[0] < .06))}
    if chicas and malos:                                                          # lo que cuelga de esas miras (tornillos, tapas): piezas chicas metidas en su caja
        cj = [E[c] for c in malos]; malos |= {c for c, (a, b) in E.items() if a[1] > y - .004 and any((a >= p - .004).all() and (b <= q + .004).all() for p, q in cj)}
    m = np.array([r[t[0]] in malos for t in I]); d = np.flatnonzero(np.diff(np.r_[0, m.astype(int), 0]))
    return [[int(a), int(b - a)] for a, b in zip(d[::2], d[1::2])]
def llenar(v, malo):
    w = v.copy(); ok = np.abs(v) < 8; idx = np.arange(len(v)); 
    if ok.any(): w[~ok] = np.interp(idx[~ok], idx[ok], v[ok])
    return w
CON_MIRA = {"sniper_1": .0725, "sniper_2": .0725, "sniper_3": .0725, "sniper_4": .0800, "sniper_5": .1285, "sniper_6": .0690, "m4dmr": .0920, "cqbm4": .1240}        # el riel que está debajo de la mira de fábrica (medido)
R = {}
for i, a in A.items():
    T = np.fromfile(os.path.join(SRC, i + ".bin"), "<f4").reshape(-1, 3, 3).astype(float); P = T.reshape(-1, 3); gz, sz, mz, my = a["grip"][2], a["support"][2], a["muzzle"][2], a["muzzle"][1]; r = {}
    z0, up = perfil(T, 0.010); up = llenar(up, -9); _, lo = perfil(T, 0.012, False); lo = llenar(lo, 9); Z = z0 + (np.arange(len(up)) + 0.5) * PASO; pist = a["pistola"] or a["clase"] == "pistol"
    c = P[(P[:, 2] < mz + 0.012)]; r["boca"] = [my, mz, float(np.clip(np.abs(c[:, 0]).max() if len(c) else 0.011, 0.006, 0.03))]
    # riel: la altura que más se repite arriba del cajón de mecanismos
    if pist: k = (Z > gz - 0.06) & (Z < gz + 0.012)
    elif a["clase"] == "rifle" and gz - sz < 0.10: k = (Z > sz - 0.02) & (Z < gz + 0.03)
    else: k = (Z > max(sz + 0.02, gz - 0.24)) & (Z < gz + 0.02)
    if k.sum() < 12: k = (Z > gz - 0.20) & (Z < gz + 0.03)
    u = up[k]; h, b = np.histogram(u, bins=np.arange(u.min(), u.max() + 0.008, 0.004)); j = int(np.argmax(h)); y = float(np.percentile(u[(u >= b[j] - 0.002) & (u <= b[j] + 0.006)], 85)); zk = Z[k]
    plano = np.abs(u - y) < 0.007; r["riel"] = [y, float(zk[0]), float(zk[-1]), 0]
    dientes = up[(Z > zk[0] - 0.05) & (Z < zk[-1])]; s = np.sign(np.diff(dientes)); s = s[s != 0]; r["riel"][3] = int((np.diff(s) != 0).sum() > 14)
    L = 0.05 if pist else 0.10; ideal = float(Z[(up > y - 0.007) & (Z < gz + 0.08)].max() - 0.036) if pist else gz - 0.075; mejor = None
    for zc in np.arange(zk[0] + L / 2, zk[-1] - L / 2 + 1e-6, PASO):                      # el tramo más despejado, cerca de donde queda bien para el ojo
        q = (Z > zc - L / 2) & (Z < zc + L / 2); mal = np.maximum(up[q] - y - 0.004, 0).mean() * 30 + np.maximum(y - 0.012 - up[q], 0).mean() * 12 + abs(zc - ideal) * 1.0
        if mejor is None or mal < mejor[0]: mejor = (mal, zc)
    r["mira_z"] = float(mejor[1] if mejor else ideal)
    if i.startswith("revolver"): q = (Z > gz - 0.115) & (Z < gz - 0.06); r["riel"] = [float(np.median(up[q])), float(gz - 0.115), float(gz - 0.06), 0]; y = r["riel"][0]; r["mira_z"] = float(gz - 0.085)
    if i in CON_MIRA: y = r["riel"][0] = CON_MIRA[i]; r["riel"][3] = 1; r["mira_z"] = float(gz - 0.085)
    # lo que sobresale del riel en ese lugar (mira de fábrica, alza): una caja que lo contiene
    alto = up > y + 0.0045; q = (Z > r["mira_z"] - L * 0.62) & (Z < r["mira_z"] + L * 0.62); saca = []
    if (alto & q).any():
        ii = np.where(alto & q)[0]; i0, i1 = ii[0], ii[-1]
        while i0 > 0 and alto[max(i0 - 5, 0):i0].any(): i0 -= 1
        while i1 < len(alto) - 1 and alto[i1 + 1:i1 + 6].any(): i1 += 1
        w = P[(P[:, 2] >= Z[i0] - 0.004) & (P[:, 2] <= Z[i1] + 0.004) & (P[:, 1] > y + 0.002)]; saca = [[float(w[:, 0].min() - .002), y + 0.0012, float(Z[i0] - 0.004), float(w[:, 0].max() + .002), float(w[:, 1].max() + .004), float(Z[i1] + 0.004)]]
    if i in CON_MIRA and i.startswith("sniper"): saca = []; r["quita"] = tramos(T, y); k = np.ones(len(T), bool); [k.__setitem__(slice(a_, a_ + n_), False) for a_, n_ in r["quita"]]; _, u2 = perfil(T[k], 0.008); q = (Z[:len(u2)] > gz - 0.150) & (Z[:len(u2)] < gz - 0.03) & (u2[:len(Z)] > -8); r["riel"][0] = float(np.percentile(u2[:len(Z)][q], 88)) if q.any() else y; print(i, "riel", round(r["riel"][0], 4))             # la mira entera, triángulo por triángulo (su campana baja más que el riel)
    r["saca"] = [] if i.startswith("revolver") else saca
    if not pist:
        # guardamanos: por delante de la mano, con cuerpo suficiente
        g = up - lo
        for d_ in (0.062, 0.050, 0.040, -0.062, -0.075):
            zz = sz - d_; q = (Z > zz - 0.016) & (Z < zz + 0.016)
            if q.any() and g[q].min() > 0.020 and np.ptp(lo[q]) < 0.012 and lo[q].min() > my - 0.075: r["abajo"] = [float(np.median(lo[q])), float(zz)]; break
        for d_ in (0.070, 0.055, 0.040, 0.02):
            zz = sz - d_; q = (Z > zz - 0.026) & (Z < zz + 0.026)
            if q.any() and g[q].min() > 0.018 and np.ptp(up[q]) < 0.012: r["frente"] = [float(np.percentile(up[q], 80)), float(zz)]; break
        for d_ in (0.075, 0.060, 0.045, 0.03):
            zz = sz - d_; q = P[(np.abs(P[:, 2] - zz) < 0.03)]; yc = my
            t = T[(T[:, :, 2].min(1) < zz + .02) & (T[:, :, 2].max(1) > zz - .02) & (T[:, :, 1].min(1) < yc) & (T[:, :, 1].max(1) > yc)]
            if len(t) and t[:, :, 0].max() > 0.012: r["lado"] = [float(t[:, :, 0].max()), float(yc), float(zz)]; break
    else:
        q = (Z > mz + 0.012) & (Z < mz + 0.055)
        if q.any(): r["abajo"] = [float(np.median(lo[q])), float(mz + min(0.036, a["largo"] * 0.13))]
    mb = AG.get(i, {}).get("mag")
    if mb:
        c, h = np.array(mb["c"]), np.array(mb["h"]); S_ = T[(np.abs(T.mean(1) - c) <= h + 0.001).all(1)].reshape(-1, 3)
        if len(S_) > 30:
            Q = S_[:, [2, 1]]; B = casco2d(Q); mejor = None                                       # el fondo = el lado de la silueta que mira hacia abajo, el más bajo y largo
            for p, q in zip(B, np.roll(B, -1, 0)):
                e = q - p; l = np.linalg.norm(e)
                if l < 0.009: continue
                n_ = np.array([e[1], -e[0]]) / l
                if n_[1] > 0: n_ = -n_ if ((B.mean(0) - p) @ n_) > 0 else n_
                if n_[1] > -0.62: continue
                v_ = min(l, 0.05) * 2.0 - ((p[1] + q[1]) / 2 - Q[:, 1].min()) * 2.2
                if mejor is None or v_ > mejor[0]: mejor = (v_, p, q, -n_, l)
            _, p, q, u, l = mejor; c = (p + q) / 2; x = S_[((S_[:, [2, 1]] - c) @ u) < 0.02][:, 0]; w = np.array([0, l])
            def corte(y):                                                                 # la sección del cargador a esa altura
                t = T[(np.abs(T.mean(1) - np.array(mb["c"])) <= np.array(mb["h"]) + .012).all(1)]; s = []
                for a_, b_ in ((0, 1), (1, 2), (2, 0)):
                    p_, q_ = t[:, a_], t[:, b_]; k = (p_[:, 1] - y) * (q_[:, 1] - y) < 0; f_ = (y - p_[k, 1]) / (q_[k, 1] - p_[k, 1]); s.append(p_[k] + (q_[k] - p_[k]) * f_[:, None])
                s = np.concatenate(s); return s[np.abs(s[:, 2] - mb["c"][2]) < mb["h"][2] + .002]
            yb = mb["c"][1] + mb["h"][1]; s1, s2 = corte(yb - .014), corte(yb - .040)
            if len(s1) > 3 and len(s2) > 3 and not pist:
                m1, m2 = [(s[:, 2].min() + s[:, 2].max()) / 2 for s in (s1, s2)]; inc = float(np.degrees(np.arctan2(m1 - m2, .026)))
                r["pozo"] = [float((s1[:, 0].min() + s1[:, 0].max()) / 2), float(yb), float(m1 + (m1 - m2) * .5), float(np.ptp(s1[:, 0]) / 2), float(np.ptp(s1[:, 2]) / 2), float(np.clip(inc, -20, 20))]; r["caja"] = [list(map(float, mb["c"])), list(map(float, mb["h"]))]
            r["carg"] = [float((x.min() + x.max()) / 2), float(c[1]), float(c[0]), float(np.ptp(x) / 2), float(l / 2), float(np.degrees(np.arctan2(u[0], u[1])))]
    zf = P[:, 2].max(); at = P[P[:, 2] > zf - 0.02]; r["culata"] = [float((at[:, 1].min() + at[:, 1].max()) / 2), float(zf), float(np.ptp(at[:, 1]) / 2), float(np.abs(at[:, 0]).max())]; r["sin_culata"] = int(not pist and zf - gz < 0.13)
    # caño a la vista: desde la boca hacia atrás mientras siga fino
    g = []; z = mz + 0.02
    while z < sz:
        q = P[np.abs(P[:, 2] - z) < 0.004]; t = T[(T[:, :, 2].min(1) < z) & (T[:, :, 2].max(1) > z)]; w = np.abs(t[:, :, 0]).max() if len(t) else 0
        if w > 0.0165: break
        g.append(w); z += 0.004
    r["cano"] = [my, float(mz + 0.02), float(z), float(max(g) if g else 0)]
    if i in ("bullpup_2", "bullpup_3"): r["saca"] = []; r["riel"][0] += 0.0085; r["riel"][3] = 1
    if not pist and i not in CON_MIRA and not i.startswith("revolver"):            # guion y alza plegables montados sobre el riel: se quitan con la mira de fábrica
        q = tramos(T, r["riel"][0], True)
        if q: r["quita"] = q; print(i, "plegables", sum(n_ for _, n_ in q), "triángulos")
    if i == "flat_shotgun_p": r["boca"][0] = float(up[(Z > mz + .01) & (Z < mz + .03)].min() - 0.0125); r["cano"][0] = r["boca"][0]
    if a["apoyo"] == "vgrip": r.pop("abajo", None)
    if r["sin_culata"]:                                                            # la culata plegable va detrás del cajón, no de la empuñadura
        q = P[(P[:, 1] > my - 0.022) & (P[:, 1] < my + 0.012)]; r["culata"] = [float(my - 0.006), float(q[:, 2].max()), 0.03, 0.015]
    if pist and not i.startswith("revolver"):                                      # el fondo del cargador es el fondo de la empuñadura
        y0 = P[:, 1].min(); f = P[P[:, 1] < y0 + 0.012]; g = P[(P[:, 1] > y0 + 0.025) & (P[:, 1] < y0 + 0.055)]; c0 = (f[:, 2].min() + f[:, 2].max()) / 2; c1 = (g[:, 2].min() + g[:, 2].max()) / 2 if len(g) > 3 else c0 - .008
        r["carg"] = [0.0, float(y0 + 0.002), float(c0), float(min(np.abs(f[:, 0]).max(), 0.013)), float(np.ptp(f[:, 2]) * 0.42), float(np.degrees(np.arctan2(c1 - c0, 0.0315)))]
    r["tono"] = tono(i, a, T, r)
    if "carg" in r:
        q = tono(i, a, T, r, np.array(r["carg"][:3]) + (0, .035, 0))
        if q: r["tono_c"] = q
    r.update(MANO.get(i, {})); R[i] = r
red = lambda v: [red(q) for q in v] if isinstance(v, list) else (round(v, 4) if isinstance(v, float) else v)
sys.path.insert(0, AQUI); import laser, rieles; laser.todas(R, SRC); rieles.todas(R, SRC)
json.dump({"_doc": "tools/piezas/montajes.py: dónde va cada pieza en cada arma (metros, espacio del arma).", **{i: {k: red(v) for k, v in r.items()} for i, r in R.items()}}, open(SAL, "w"), separators=(",", ":"))
print(len(R), "armas ·", sum("abajo" in r for r in R.values()), "con empuñadura ·", sum("frente" in r for r in R.values()), "láser ·", sum("carg" in r for r in R.values()), "cargador ·", sum(bool(r["saca"]) for r in R.values()), "con mira para sacar ·", sum(r["riel"][3] for r in R.values()), "con riel")
