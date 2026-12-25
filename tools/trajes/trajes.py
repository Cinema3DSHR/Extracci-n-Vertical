"""TRAJES CON TELA (assets/equipo/traje_<id>.webp): para cada operador, qué parte de su textura es uniforme, qué parte es chaleco y equipo de tela, y dónde cae el dibujo del
camuflaje, para que se le pueda poner cualquiera de las telas de data/camuflajes.json conservando pliegues, costuras y sombras.
  R,G = posición sobre la tela (metros / 1,2 + 0,5; la tela da la vuelta a cada brazo, pierna y torso) · B = 0 uniforme, 0,5 nada (piel, botas, goma, metal), 1 chaleco y equipo de tela
  A = tono respecto de la tela lisa (0,5 = neutro)
También saca la PISTOLERA ESCULPIDA del muslo derecho (la de verdad es assets/equipo/funda_1): aplana esa parte copiando la forma del otro muslo (data/pistolera.json, vértices
corregidos + medidas de cintura y muslo) y la pinta con la tela del otro pantalón (assets/equipo/parche_<id>.webp).
  godot --headless --path . -s tools/trajes/volcar.gd -- <carpeta>   y   python3 tools/trajes/trajes.py <carpeta> [ver:<carpeta de fotos>] [id …]"""
import base64, json, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial import cKDTree
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."); CAR = sys.argv[1]
VER = next((a[4:] for a in sys.argv if a.startswith("ver:")), None)
IDS = [a for a in sys.argv[2:] if ":" not in a] or ["alfa", "vigia", "doc", "fantasma", "mortero", "zapador"]
N = 1024
s = open(os.path.join(R, "tools", "mapas", "preparar.py")).read(); exec(s[s.index("IMP = "):s.index("if sys.argv[1]")]); del s

def leer(i):
    d = np.fromfile("%s/%s.bin" % (CAR, i), "<f4").reshape(-1, 9); ix = np.fromfile("%s/%s_i.bin" % (CAR, i), "<i4").reshape(-1, 3); j = json.load(open("%s/%s.json" % (CAR, i)))
    im = np.asarray(Image.open(os.path.join(R, "assets", "characters_tex", i + "_color.webp")).convert("RGB")).astype("f4") / 255
    return d, ix, j, im

def pintar(d, ix):                                        # cada texel → posición, normal y hueso
    P = np.zeros((N, N, 3), "f4"); Q = np.zeros((N, N, 3), "f4"); H = np.full((N, N), -1, "i2")
    for t in ix:
        uv = d[t, 6:8] * N - 0.5; x0, y0 = np.floor(uv.min(0)).astype(int); x1, y1 = np.ceil(uv.max(0)).astype(int); x0 = max(x0, 0); y0 = max(y0, 0); x1 = min(x1, N - 1); y1 = min(y1, N - 1)
        a, b, c = uv; de = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(de) < 1e-9 or x1 < x0 or y1 < y0: continue
        X, Y = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1)); w1 = ((X - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (Y - a[1])) / de; w2 = ((b[0] - a[0]) * (Y - a[1]) - (X - a[0]) * (b[1] - a[1])) / de; w0 = 1 - w1 - w2
        e = -0.6 / max(np.sqrt(abs(de)), 1.0); m = (w0 >= e) & (w1 >= e) & (w2 >= e)
        if not m.any(): continue
        W = np.stack([w0, w1, w2], -1)[m]; yy, xx = Y[m], X[m]; P[yy, xx] = W @ d[t, 0:3]; Q[yy, xx] = W @ d[t, 3:6]; H[yy, xx] = d[t, 8].astype(int)[W.argmax(1)]
    return P, Q / np.maximum(np.linalg.norm(Q, axis=-1, keepdims=True), 1e-6), H

def hsv(c):
    mx = c.max(-1); mn = c.min(-1); d = np.maximum(mx - mn, 1e-6); r, g, b = c[..., 0], c[..., 1], c[..., 2]
    h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60; return h, (mx - mn) / np.maximum(mx, 1e-6), mx

def vista(P, Q, H, col, esc=420):                       # frente y espalda, desde los texels
    o = np.zeros((int(1.85 * esc), int(1.9 * esc) * 2, 3), "f4"); z = np.full(o.shape[:2], -9.0); ok = H >= 0
    for k, s in enumerate((1, -1)):
        m = ok & (Q[..., 2] * s > 0.0); p = P[m]; x = ((p[:, 0] * -s + 0.95) * esc).astype(int) + k * int(1.9 * esc); y = ((1.82 - p[:, 1]) * esc).astype(int); y = np.clip(y, 0, o.shape[0] - 2); x = np.clip(x, 0, o.shape[1] - 2); f = p[:, 2] * s; q = np.argsort(f)
        for dx in (0, 1):
            for dy in (0, 1): o[y[q] + dy, x[q] + dx] = col[m][q]
    return Image.fromarray((np.clip(o, 0, 1) * 255).astype("u1"))

def zonas(i, P, Q, H, j, im):
    """0 = nada · 1 = uniforme · 2 = chaleco, bolsillos y funda del casco"""
    no = j["nombres"]; h, s, v = hsv(im); x, y, z = P[..., 0], P[..., 1], P[..., 2]; hu = np.array([n for n in no] + ["-"])[H]
    es = lambda *l: np.isin(hu, [n for n in no if any(n.replace("Left", "").replace("Right", "").startswith(q) for q in l)])
    brazo = es("Arm", "ForeArm", "Hand") | (es("Shoulder") & (np.abs(x) > .185)); pierna = es("UpLeg", "Leg", "Foot") & (y > {"vigia": .165, "mortero": .13}.get(i, .235)); torso = es("Spine", "Shoulder") & ~brazo; cad = es("Hips")
    piel = (((h < 27) | (h > 345)) & (s > .34) & (v > .12)) if i not in ("mortero", "fantasma") else ((h < 24) & (s > .40) & (v > .2))
    b = j["huesos"]; cx = np.where(x > 0, b["LeftLeg"][0], b["RightLeg"][0]); cz = b["LeftLeg"][2]
    rod = pierna & (y > .375) & (y < .56) & (z - cz > .040) & (np.hypot(x - cx, z - cz) > .060) & (i in ("doc", "zapador"))                   # rodilleras
    fund = pierna & (x < -.215) & (y > .56) | (pierna | cad) & (x < -.245) & (y > .5)                                         # pistolera
    caja = (torso | cad) & (y > 1.015) & (y < 1.43) & (np.abs(x) < .26)                                                     # placas y bolsillos
    tir = torso & (y >= 1.40) & (np.abs(x) > .045) & (np.abs(x) < .125) & (y > 1.435 - np.abs(z) * .1)               # tirantes
    casco = es("Head") & ((y > 1.655) | (y > 1.61) & (z < b["Head"][2])) & ~piel
    m = np.zeros(H.shape, "u1"); ropa = (brazo | pierna | torso | (cad & (y < .955))) & ~piel & ~rod & ~fund
    if i == "alfa":
        suave = np.stack([nd.uniform_filter(im[..., c] * (H >= 0), 7) / np.maximum(nd.uniform_filter((H >= 0).astype("f4"), 7), .1) for c in range(3)], -1); azr = suave[..., 2] - suave[..., 0]; az = np.where(brazo, True, np.where(pierna | cad, np.where(Q[..., 2] < 0, azr > np.where((x < -.02) & (y > .60) & (y < .80), -.010, -.045), azr > -.018), azr > -.004)); parche = ((s > .50) & (v > .33) & (h > 190)) | (v > .62); m[ropa & az & ~parche] = 1; m[(caja | tir | (torso & (y > 1.40))) & ~az & ~piel] = 2
    elif i == "vigia":
        verde = (h > 80) & (s > .30); m[ropa & ~verde] = 1; gris = pierna & (s < .28); m[gris] = 0; m[(caja | tir) & (s > .02)] = 2; m[torso & (y > 1.36) & (s < .27) & (np.abs(x) > .10)] = 1; m[brazo & verde & (v > .10)] = 0
    elif i == "doc":
        suave = np.stack([nd.uniform_filter(im[..., c] * (H >= 0), 7) / np.maximum(nd.uniform_filter((H >= 0).astype("f4"), 7), .1) for c in range(3)], -1); az = suave[..., 2] - suave[..., 1] > .004; m[ropa & (v < .42) & (az | brazo)] = 1; m[(caja | tir)] = 2; m[(v > .42) | ((h > 120) & (h < 175) & (s > .3))] = 0; m[torso & (y > 1.36) & (np.abs(x) > .125) & az & ~piel] = 1
    elif i == "fantasma":
        gris = (s < .22); m[ropa & ~gris] = 1; m[(caja | tir) & ~gris] = 2; m[casco & ~gris] = 2; m[torso & (y > 1.38) & (np.abs(x) > .125) & ~gris] = 1
    elif i == "mortero":
        m[ropa & (h > 22) & (h < 44) & (s > .30)] = 1; m[(caja | tir) & (s > .25)] = 2; m[torso & (h > 25) & (h < 42) & (s > .32) & (np.abs(x) > .10) & (y > 1.33)] = 1; m[((h < 14) | (h > 340)) & (s > .6)] = 0
    elif i == "zapador":
        nar = (s > .45) & (h < 40); m[ropa & ~nar] = 1; m[(caja | tir) & ~nar] = 2; m[torso & (y > 1.38) & (np.abs(x) > .125) & ~nar] = 1
    if i != "fantasma": m[casco & (v < .75)] = 2
    m[es("Head", "Neck") & ~(casco & (m == 2))] = 0; m[H < 0] = 0
    lis = np.stack([nd.uniform_filter((m == k).astype("f4"), 5) for k in range(3)]).argmax(0); m = np.where(H >= 0, lis, 0).astype("u1")     # sin granitos sueltos
    return m, brazo, pierna

def coord(P, H, j, brazo, pierna):                        # la tela alrededor de cada parte del cuerpo, en metros
    b = {k: np.array(v) for k, v in j["huesos"].items()}; x, y, z = P[..., 0], P[..., 1], P[..., 2]; iz = x > 0; U = np.zeros(H.shape, "f4"); V = np.zeros(H.shape, "f4")
    t = np.arctan2(x, z - b["Spine1"][2]); U[:] = t * .17; V[:] = y - 1.25
    for L, m in (("Left", iz), ("Right", ~iz)):
        ax = np.array([b[L + n] for n in ("Arm", "ForeArm", "Hand")]); o = np.argsort(np.abs(ax[:, 0])); q = np.abs(x); yc = np.interp(q, np.abs(ax[o, 0]), ax[o, 1]); zc = np.interp(q, np.abs(ax[o, 0]), ax[o, 2])
        k = brazo & m; U[k] = (np.arctan2(y - yc, z - zc) * .055 + (.12 if L == "Left" else -.15))[k]; V[k] = (q - .45)[k]
        ax = np.array([b[L + n] for n in ("Foot", "Leg", "UpLeg")]); xc = np.interp(y, ax[:, 1], ax[:, 0]); zc = np.interp(y, ax[:, 1], ax[:, 2]); s = 1 if L == "Left" else -1
        k = pierna & m; U[k] = (np.arctan2(z - zc, (x - xc) * s) * .078 + (.18 if L == "Left" else -.2))[k]; V[k] = (y - .6)[k]
    return U, V

def tono(i, m, im):
    lu = im @ np.array([.30, .59, .11], "f4"); o = np.full(lu.shape, .5, "f4")
    for k in (1, 2):
        z = m == k
        if not z.any(): continue
        if (i == "fantasma" and k == 1) or i == "zapador":     # ya traía camuflaje: se divide por el color de cada mancha y quedan sólo los pliegues
            su = np.stack([nd.gaussian_filter(im[..., c] * z, 1.2) / np.maximum(nd.gaussian_filter(z.astype("f4"), 1.2), .05) for c in range(3)], -1); f = np.stack([su[..., 0] - su[..., 1], su[..., 1] - su[..., 2], su @ np.array([.3, .59, .11]) * (1.6 if i == "zapador" else .9)], -1)[z]
            rng = np.random.default_rng(3); C = f[rng.choice(len(f), 5, False)]
            for _ in range(25):
                q = ((f[:, None] - C[None]) ** 2).sum(-1).argmin(1); C = np.stack([f[q == c].mean(0) if (q == c).any() else C[c] for c in range(5)])
            l = lu[z]; ref = np.array([np.median(l[q == c]) if (q == c).any() else .1 for c in range(5)]); g = np.zeros(lu.shape, "f4"); g[z] = np.log(np.maximum(l, .004) / ref[q]) * .42; g = nd.gaussian_filter(g * z, 1.0) / np.maximum(nd.gaussian_filter(z.astype("f4"), 1.0), .05) * z
        else: g = np.zeros(lu.shape, "f4"); g[z] = np.log(np.maximum(lu[z], .004) / np.median(lu[z])) * .72
        g = nd.gaussian_filter(g * z, .6) / np.maximum(nd.gaussian_filter(z.astype("f4"), .6), .05); o[z] = (np.exp(np.clip(g, -1.4, .36)) * .5)[z]
    return o

def muslo(j, lado):                                       # marco del muslo: origen, hacia abajo, hacia afuera, hacia adelante
    a, b = np.array(j["huesos"][lado + "UpLeg"]), np.array(j["huesos"][lado + "Leg"]); ab = (b - a) / np.linalg.norm(b - a); fu = np.array([1. if lado == "Left" else -1., 0, 0]); fu -= ab * fu.dot(ab); fu /= np.linalg.norm(fu); ad = np.cross(ab, fu); return a, ab, fu, ad * np.sign(ad[2])
def cil(p, F): q = p - F[0]; l, f = q @ F[2], q @ F[3]; return np.degrees(np.arctan2(f, l)), q @ F[1], np.hypot(l, f)
D0, DP = -.10, .012                                        # rejilla del contorno: 12° × 12 mm
def pistolera(i, d, P, Q, H, j, m, T, im):
    no = np.array(j["nombres"] + ["-"]); hu = no[H]; iz, de = muslo(j, "Left"), muslo(j, "Right"); k = (H >= 0) & np.isin(hu, ["Hips", "LeftUpLeg", "LeftLeg"]) & (P[..., 0] > .015); th, D, r = cil(P[k], iz); C = np.full((30, 46), np.nan)
    for a in range(30):
        for b in range(46):
            q = r[(np.abs((th - (a * 12 - 180) + 180) % 360 - 180) < 9) & (np.abs(D - D0 - b * DP) < .010)]
            if len(q) > 6: C[a, b] = np.percentile(q, 62)
    ii = nd.distance_transform_edt(np.isnan(C), return_distances=False, return_indices=True); C = nd.gaussian_filter(C[ii[0], ii[1]], 1.0, mode=("wrap", "nearest"))
    con = lambda th, D: nd.map_coordinates(C, [((th + 180) / 12) % 30, np.clip((D - D0) / DP, 0, 45)], order=1, mode="wrap")
    M = np.fromfile("%s/%s_m.bin" % (CAR, i), "<f4").reshape(-1, 4, 3); n = no[d[:, 8].astype(int)]; p = d[:, :3].astype("f8"); th, D, r = cil(p, de); R1 = con(th, D)
    z = np.isin(n, ["Hips", "RightUpLeg"]) & (p[:, 0] < -.015) & (np.abs(th) < 128) & (D > -.040) & (D < .37) & (r > R1 + .004); L, F = np.cos(np.radians(th)), np.sin(np.radians(th)); a, ab, fu, ad = de; rad = L[:, None] * fu + F[:, None] * ad; tan = -F[:, None] * fu + L[:, None] * ad
    nu = a + D[:, None] * ab + (R1 + .0015)[:, None] * rad; dth = (con(th + 6, D) - con(th - 6, D)) / np.radians(12); dD = (con(th, D + .008) - con(th, D - .008)) / .016; nn = rad - (dth / R1)[:, None] * tan - dD[:, None] * ab; nn /= np.linalg.norm(nn, axis=1)[:, None]
    inv = np.linalg.inv(M[z][:, :3].astype("f8")); pm = np.einsum("ni,nij->nj", nu[z] - M[z][:, 3], inv); nm = np.einsum("ni,nij->nj", nn[z], inv); nm /= np.linalg.norm(nm, axis=1)[:, None]
    # pintura: lo que no es pantalón en ese muslo y todo lo que se movió toma el color y los pliegues del otro, en espejo
    k = (H >= 0) & np.isin(hu, ["Hips", "RightUpLeg"]) & (P[..., 0] < -.012); th, D, r = cil(P, de); k &= (D > -.035) & (D < .355) & ((m != 1) | (r > con(th, D) + .006)); L, F = np.cos(np.radians(th[k])), np.sin(np.radians(th[k])); q = a + D[k][:, None] * ab + con(th[k], D[k])[:, None] * (L[:, None] * fu + F[:, None] * ad); q[:, 0] *= -1; q[:, 0] += iz[0][0] + a[0]
    s = (H >= 0) & np.isin(hu, ["Hips", "LeftUpLeg", "LeftLeg"]) & (P[..., 0] > .012) & (m == 1); _, v = cKDTree(P[s]).query(q, 5); pa = np.zeros((N, N, 4), "f4"); pa[k, :3] = im[s][v].mean(1); pa[k, 3] = 1; ii = nd.distance_transform_edt(~k, return_distances=False, return_indices=True); al = nd.binary_dilation(k, iterations=2) & ((H < 0) | k); pa[..., :3] = pa[ii[0], ii[1], :3]; pa[..., 3] = al
    f = os.path.join(R, "assets", "equipo", "parche_%s.webp" % i); Image.fromarray((pa.reshape(N // 2, 2, N // 2, 2, 4).mean((1, 3)) * 255 + .5).astype("u1"), "RGBA").save(f, "WEBP", quality=88, method=6, exact=True); importar(f, 2)
    m = m.copy(); T = T.copy(); m[k] = 1; T[k] = T[s][v].mean(1); im = im.copy(); im[k] = pa[k, :3]
    # medidas para el cinturón y las correas
    c = (H >= 0) & np.isin(hu, ["Hips", "Spine", "LeftUpLeg", "RightUpLeg"]) & (P[..., 1] > .965) & (P[..., 1] < 1.015); q = P[c]; ce = np.abs(q[:, 0]) < .05; me = np.abs(q[:, 2]) < .05; e = [np.percentile(q[me & (q[:, 0] > .05), 0], 97), -np.percentile(q[me & (q[:, 0] < -.05), 0], 3)]; hx = min(e); z1, z0 = np.percentile(q[ce, 2], 97), np.percentile(q[ce, 2], 3)
    tt = np.arange(-90., 91, 15); es = [float(con(tt, np.full(len(tt), y)).mean()) for y in (.125, .215)]
    b = lambda v, t: base64.b64encode(v.astype(t).tobytes()).decode()
    return m, T, im, nu, z, {"v": len(d), "i": b(np.nonzero(z)[0], "<i4"), "p": b(pm, "<f4"), "n": b(nm, "<f4"), "cintura": [round(float(v), 4) for v in (hx, (z1 - z0) / 2, (z1 + z0) / 2)], "muslo": [round(v, 4) for v in es]}

def hacer(i):
    d, ix, j, im = leer(i); P, Q, H = pintar(d, ix); m, br, pi = zonas(i, P, Q, H, j, im); U, V = coord(P, H, j, br, pi); T = tono(i, m, im); m, T, im, nu, z, dat = pistolera(i, d, P, Q, H, j, m, T, im)
    json.dump(dat, open("%s/%s_pist.json" % (CAR, i), "w"))
    if VER: d = d.copy(); d[z, :3] = nu[z]; P, Q, H = pintar(d, ix)
    B = np.choose(m, [.5, 0., 1.]); o = np.stack([U / 1.2 + .5, V / 1.2 + .5, B, T], -1); ii = nd.distance_transform_edt(H < 0, return_distances=False, return_indices=True); o = o[ii[0], ii[1]]          # sin bordes negros entre los parches
    Image.fromarray((np.clip(o[::2, ::2], 0, 1) * 255 + .5).astype("u1"), "RGBA").save(os.path.join(R, "assets", "equipo", "traje_%s.webp" % i), "WEBP", lossless=True, method=6, exact=True); importar(os.path.join(R, "assets", "equipo", "traje_%s.webp" % i), 0, False)
    if VER:
        te = np.asarray(Image.open(os.path.join(R, "assets", "equipo", "camo_%s.webp" % os.environ.get("TELA", "bosque"))).convert("RGB")).astype("f4") / 255; n = te.shape[0]
        c = te[((V * 1.7) % 1 * n).astype(int) % n, ((U * 1.7) % 1 * n).astype(int) % n] * T[..., None] * 2; e = te[((V * 1.7 + .3) % 1 * n).astype(int) % n, ((U * 1.7 + .4) % 1 * n).astype(int) % n] * T[..., None] * 1.5
        k = np.where((m == 1)[..., None], c, np.where((m == 2)[..., None], e, im)); vista(P, Q, H, np.clip(k * 1.6, 0, 1)).save("%s/t_%s.png" % (VER, i)); vista(P, Q, H, np.array([[.25, .25, .25], [.2, .5, 1.], [1., .6, .1]])[m] * (.4 + .6 * np.clip(T, 0, 1))[..., None]).save("%s/z_%s.png" % (VER, i))
    return "%s: %d vértices de la pistolera aplanados · cintura %s · muslo %s · uniforme %d %% · equipo %d %%" % (i, z.sum(), dat["cintura"], dat["muslo"], 100 * (m == 1).sum() / (H >= 0).sum(), 100 * (m == 2).sum() / (H >= 0).sum())

if __name__ == "__main__":
    from multiprocessing import Pool
    with Pool(4) as p:
        for t in p.imap(hacer, IDS): print(t)
    f = os.path.join(R, "data", "pistolera.json"); o = json.load(open(f)) if os.path.exists(f) else {}
    for i in IDS: o[i] = json.load(open("%s/%s_pist.json" % (CAR, i)))
    json.dump(o, open(f, "w"), separators=(",", ":"))
