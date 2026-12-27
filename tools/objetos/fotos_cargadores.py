"""FOTO DE CADA CARGADOR para la rejilla (dueño 27/12/2026: «que los cargadores sean el que va»): los triángulos del cargador de verdad del arma (la caja medida en data/montajes.json),
de costado, con su textura. La bala de arriba la dibuja el juego con el color de su punta (systems/ui/cargador_dib.gd).
  godot --headless --path . -s tools/objetos/mallas_armas.gd -- <mallas>;  python3 tools/objetos/fotos_cargadores.py <mallas>          → assets/equipo/cg_<cargador>.webp"""
import json, os, re, shutil, sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd
AQUI = os.path.dirname(os.path.abspath(__file__)); R = AQUI + "/../../"; J = lambda f: json.load(open(R + "data/" + f + ".json")); H = 160; K = 4
def malla(f):
    b = open(f, "rb").read(); o = 4; Ps, Us, Fs, k = [], [], [], 0
    for _ in range(np.frombuffer(b, "<u4", 1, 0)[0]):
        nv, ni = (int(x) for x in np.frombuffer(b, "<u4", 2, o)); o += 8; Ps.append(np.frombuffer(b, "<f4", nv * 3, o).reshape(-1, 3).astype(float)); o += nv * 12; Us.append(np.frombuffer(b, "<f4", nv * 2, o).reshape(-1, 2).astype(float)); o += nv * 8; Fs.append(np.frombuffer(b, "<i4", ni, o).reshape(-1, 3) + k); o += ni * 4; k += nv
    return np.concatenate(Ps), np.concatenate(Us), np.concatenate(Fs)
def foto(t, arma):
    m = J("montajes").get(arma, {})
    if "caja" not in m: return print("sin caja", t, arma)
    P, U, F = malla("%s/%s.bin" % (sys.argv[1], arma)); c, h = np.array(m["caja"][0]), np.array(m["caja"][1]); a, b = c - h - [0, .01, 0], c + h - [0, .003, 0]; col = ((P[:, [0, 2]] >= a[[0, 2]]) & (P[:, [0, 2]] <= b[[0, 2]])).all(1); den = np.where(col & (P[:, 1] > a[1]) & (P[:, 1] < b[1]), 2, col.astype(int))[F]
    F = F[(den.min(1) > 0) & (den.max(1) == 2)]
    if len(F) < 4: return print("sin triángulos", t, arma)
    T = P[F]; x, y = -T[..., 2] * 1000 * (-1 if t in ("bull", "vector") else 1), -T[..., 1] * 1000; arriba = -b[1] * 1000 + (6 if t != "mac" else 0); al = y.max() - arriba; e = H * K / al          # lo que entra en el arma no se ve; todos doblan para el mismo lado
    W = int((x.max() - x.min()) * e) + 2; tx = np.asarray(Image.open(R + "assets/weapons_tex/%s_color.webp" % arma).convert("RGB")) / 255.0; L = len(tx)
    Z = np.full((H * K, W), -1e9); C = np.zeros((H * K, W, 3)); x, y = (x - x.min()) * e, (y - arriba) * e; n = np.cross(P[F][:, 1] - P[F][:, 0], P[F][:, 2] - P[F][:, 0]); n = -n / np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]
    for i in range(len(F)):
        d = (x[i, 1] - x[i, 0]) * (y[i, 2] - y[i, 0]) - (x[i, 2] - x[i, 0]) * (y[i, 1] - y[i, 0])
        if abs(d) < 1e-6: continue
        x0, x1, y0, y1 = int(max(x[i].min(), 0)), int(min(x[i].max() + 2, W)), int(max(y[i].min(), 0)), int(min(y[i].max() + 2, H * K))
        if x1 <= x0 or y1 <= y0: continue
        v, u = np.mgrid[y0:y1, x0:x1]
        w1 = ((u - x[i, 0]) * (y[i, 2] - y[i, 0]) - (x[i, 2] - x[i, 0]) * (v - y[i, 0])) / d; w2 = ((x[i, 1] - x[i, 0]) * (v - y[i, 0]) - (u - x[i, 0]) * (y[i, 1] - y[i, 0])) / d; w0 = 1 - w1 - w2; z = w0 * T[i, 0, 0] + w1 * T[i, 1, 0] + w2 * T[i, 2, 0]; q = (w0 >= -.01) & (w1 >= -.01) & (w2 >= -.01) & (z > Z[y0:y1, x0:x1])
        if not q.any(): continue
        uv = (w0[..., None] * U[F[i, 0]] + w1[..., None] * U[F[i, 1]] + w2[..., None] * U[F[i, 2]]) * L - .5; ix = np.clip(uv.round().astype(int), 0, L - 1); luz = .62 + .55 * max(n[i, 0], 0) + .30 * n[i, 1] - .25 * n[i, 2]
        Z[y0:y1, x0:x1][q] = z[q]; C[y0:y1, x0:x1][q] = (tx[ix[..., 1], ix[..., 0]] * max(luz, .25))[q]
    hay = Z > -1e8; hay = nd.binary_opening(nd.binary_closing(hay, iterations=4), iterations=8); an = np.convolve(np.pad(hay.sum(1), 4, 'edge'), np.ones(9) / 9, 'valid'); r0 = int(np.argmax(an >= .86 * np.median(an[an > 0]))); Z, C, hay = Z[r0:], C[r0:], hay[r0:]; cs = np.where(hay.any(0))[0];          # arranca donde ya está entero: arriba lo tapa el arma
    Z, C, hay = Z[:, cs[0]:cs[-1] + 1], C[:, cs[0]:cs[-1] + 1], hay[:, cs[0]:cs[-1] + 1]; W = hay.shape[1]; med = C[hay].mean(); C = np.clip(C * np.clip(.40 / max(med, .02), 1, 3.2), 0, 1); u = np.linspace(-1, 1, W)[None, :, None]; C = C * (1.08 - .28 * u ** 2)
    M = 2 * K; hay = np.pad(hay, M); C = np.pad(C, ((M, M), (M, M), (0, 0))); borde = nd.binary_dilation(hay, iterations=int(1.4 * K)); A = np.concatenate([np.where(hay[..., None], C, .03), borde[..., None].astype(float)], 2); im = Image.fromarray((A * 255).astype("u1"), "RGBA"); im = im.resize((round(im.width * H / im.height), H), Image.LANCZOS)
    guardar(t, im); print("CARGADOR", t, arma, im.size)
def guardar(t, im):
    f = R + "assets/equipo/cg_%s.webp" % t; im.save(f, quality=88, method=6); g = f + ".import"
    if not os.path.exists(g):
        s = open(R + "assets/equipo/ic_c4.webp.import").read(); s = re.sub(r'uid="[^"]*"\n', "", s); s = re.sub(r'uid=.*\n', "", s); s = s.replace("ic_c4.webp", os.path.basename(f)); s = re.sub(r'-[0-9a-f]{32}', "-" + "0" * 32, s); open(g, "w").write(s)
for t, (_, arma) in J("cargadores")["tipos"].items(): foto(t, arma)
q = Image.open(R + "assets/equipo/ic_pz_carg_tambor.webp").convert("RGBA"); q = q.crop(q.getchannel("A").point(lambda a: 255 * (a > 40)).getbbox()); q = q.crop((0, round(q.height * .20), q.width, q.height)); guardar("tambor", q.resize((round(q.width * H / q.height), H), Image.LANCZOS))          # el tambor, de su ícono: sin lo que entra en el arma
