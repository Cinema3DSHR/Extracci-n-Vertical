"""RETOQUE DE LAS TEXTURAS DE LAS ARMAS (dueño 27/12/2026: «retoques, contornos, detalles bien visibles y marcados»). Sin render y sin sumar triángulos ni imágenes: se
pinta sobre lo ya horneado (Release `armas-texturas-v3` de Cinema3DSHR) midiendo la forma del arma en milímetros:
  · aristas vivas: filo gastado y claro (metal a la vista en lo metálico) con su línea de sombra al lado; rincones: junta oscura
  · contorno: una ranura fina a 5 mm del borde en las caras grandes de chapa y plástico, con relieve de verdad (imagen de normales)
  · grabado: modelo y calibre de los dos lados, tornillos en las esquinas de los paños grandes, veta más marcada en la madera, tono que cambia de paño a paño
  godot --headless --path . -s tools/objetos/mallas_armas.gd -- <mallas>
  python3 tools/objetos/retoque_armas.py <texturas horneadas> <mallas> <salida> [id,id…]          después: godot --headless --path . --import"""
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd
TEX, MAL, SAL = sys.argv[1:4]; AQUI = os.path.dirname(os.path.abspath(__file__)); W = json.load(open(AQUI + "/../../data/weapons.json"))
FU = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
MARCA = {"m1911": "M1911 A1", "mp7": "MP7", "p90": "P90", "vector": "VECTOR", "cqbm4": "CQB M4", "g36c": "G36C", "m16": "M16", "m4supp": "M4 SD", "ak47": "AK-47", "aug": "AUG A1", "scarh": "SCAR-H", "m4dmr": "M4 DMR", "m16_1": "M16", "scar": "SCAR-L", "m4a1": "M4A1", "m4a1_1": "M4A1", "mp5_1": "MP5", "mp5_2": "MP5"}

def malla(i):          # todas las partes del arma (cuerpo, cargador, lo que se mueve) comparten la misma imagen
    b = open("%s/%s.bin" % (MAL, i), "rb").read(); o = 4; Ps, Us, Fs, k = [], [], [], 0
    for _ in range(np.frombuffer(b, "<u4", 1, 0)[0]):
        nv, ni = (int(x) for x in np.frombuffer(b, "<u4", 2, o)); o += 8; Ps.append(np.frombuffer(b, "<f4", nv * 3, o).reshape(-1, 3).astype(float)); o += nv * 12; Us.append(np.frombuffer(b, "<f4", nv * 2, o).reshape(-1, 2).astype(float)); o += nv * 8
        Fs.append(np.frombuffer(b, "<i4", ni, o).reshape(-1, 3) + k); o += ni * 4; k += nv
    return np.concatenate(Ps), np.concatenate(Us), np.concatenate(Fs)

def mapas(P, U, F, L):
    """Por punto de la imagen: posición, cara y distancia en mm a la arista viva y al rincón más cercanos de la misma cara (en el dibujo desplegado)."""
    T = P[F]; n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); A = np.linalg.norm(n, axis=1); n = -n / np.maximum(A, 1e-12)[:, None]          # Godot: caras en sentido horario
    pos = np.zeros((L, L, 3), "f4"); fa = np.full((L, L), -1); Q = U[F] * L - .5
    for t in range(len(F)):
        a, b, c = Q[t]; d = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(d) < 1e-9: continue
        x0, x1 = max(int(np.floor(min(a[0], b[0], c[0]))) - 1, 0), min(int(np.ceil(max(a[0], b[0], c[0]))) + 2, L); y0, y1 = max(int(np.floor(min(a[1], b[1], c[1]))) - 1, 0), min(int(np.ceil(max(a[1], b[1], c[1]))) + 2, L)
        if x1 <= x0 or y1 <= y0: continue
        y, x = np.mgrid[y0:y1, x0:x1]; w1 = ((x - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (y - a[1])) / d; w2 = ((b[0] - a[0]) * (y - a[1]) - (x - a[0]) * (b[1] - a[1])) / d; w0 = 1 - w1 - w2
        e = -.75 / max(np.sqrt(abs(d)), .8); m = (w0 >= e) & (w1 >= e) & (w2 >= e)
        dentro = (w0 >= 0) & (w1 >= 0) & (w2 >= 0); m &= dentro | (fa[y0:y1, x0:x1] < 0)
        if m.any(): pos[y0:y1, x0:x1][m] = (w0[..., None] * T[t, 0] + w1[..., None] * T[t, 1] + w2[..., None] * T[t, 2])[m]; fa[y0:y1, x0:x1][m] = t
    # aristas: puntos iguales (0,05 mm) aunque el despliegue los corte
    k = np.unique(np.round(P * 20000).astype(int), axis=0, return_inverse=True)[1].ravel()[F]; ar = {}
    for t in range(len(F)):
        for j in range(3): p, q = k[t, j], k[t, (j + 1) % 3]; ar.setdefault((min(p, q), max(p, q)), []).append((t, j))
    vi, ri = Image.new("L", (L, L)), Image.new("L", (L, L)); dv, dr = ImageDraw.Draw(vi), ImageDraw.Draw(ri); cen = T.mean(1); par = np.arange(len(F))
    def raiz(i):
        while par[i] != i: par[i] = par[par[i]]; i = par[i]
        return i
    for l in ar.values():
        if len(l) == 2:
            (a, i), (b, j) = l; c = float(n[a] @ n[b])
            if c > .94: par[raiz(a)] = raiz(b); continue
            hueco = float((cen[b] - cen[a]) @ n[a]) > 0
        elif len(l) == 1: hueco = False
        else: hueco = True
        for t, j in l:
            p, q = Q[t, j], Q[t, (j + 1) % 3]; (dr if hueco else dv).line([tuple(p), tuple(q)], fill=255)
    den = np.sqrt(np.abs((Q[:, 1, 0] - Q[:, 0, 0]) * (Q[:, 2, 1] - Q[:, 0, 1]) - (Q[:, 2, 0] - Q[:, 0, 0]) * (Q[:, 1, 1] - Q[:, 0, 1])).sum() / max(A.sum(), 1e-9)) / 1000.0          # puntos por mm
    lado = np.where(fa < 0, 0, 1); f = lambda im: nd.distance_transform_edt(np.asarray(im) < 128) / den
    return pos, fa, n, f(vi), f(ri), np.array([raiz(i) for i in range(len(F))]), den, A / 2, lado

def ruido(L, f, s):
    g = np.random.default_rng(s); fy = np.fft.fftfreq(L) * L; fx = np.fft.rfftfreq(L) * L; k = np.hypot(fx[None], fy[:, None]); a = np.exp(-((k - f) / (f * .45)) ** 2) * np.exp(2j * np.pi * g.random(k.shape)); r = np.fft.irfft2(a, (L, L)); return r / r.std()

def lin(x): return np.where(x <= .04045, x / 12.92, ((x + .055) / 1.055) ** 2.4)
def srgb(x): x = np.clip(x, 0, 1); return np.where(x <= .0031308, x * 12.92, 1.055 * x ** (1 / 2.4) - .055)
sua = lambda a, b, x: np.clip((x - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((x - a) / (b - a), 0, 1))

def grabar(i, pos, fa, n, dv, dr, den, area, reg, ao, dibujo):
    """Modelo y calibre, de los dos lados: el lugar más despejado de la cara que mira al costado."""
    st = W.get(i, {}); marca = MARCA.get(i, str(st.get("caliber", "")).split(" postas")[0].replace(",", ".")); cal = str(st.get("caliber", "")).replace(" postas", "").replace(",", ".")
    L = fa.shape[0]; h = np.zeros((L, L)); K = 24
    for s in (1, -1):
        m = (fa >= 0) & (n[np.maximum(fa, 0)][..., 0] * s > .93) & (ao > .62) & (np.minimum(dv, dr) > 1.1) & ~dibujo
        if m.sum() < 60: continue
        z, y = pos[..., 2][m] * 1000, pos[..., 1][m] * 1000; z0, y0 = z.min(), y.min(); G = np.zeros((int((y.max() - y0)) + 2, int((z.max() - z0)) + 2)); np.add.at(G, ((y - y0).astype(int), (z - z0).astype(int)), 1); G = nd.binary_closing(G > 0, iterations=1)
        for alto in (6.0, 5.0, 4.0, 3.2):
            for tx in (("%s   CAL. %s" % (marca, cal), marca) if i in MARCA else ("CAL. %s" % cal,)):
                fo = ImageFont.truetype(FU, int(alto * K)); bb = fo.getbbox(tx); an, al = (bb[2] - bb[0]) / K, alto; box = np.ones((int(al * 1.15) + 1, int(an) + 2)); libre = nd.uniform_filter(G.astype(float), (box.shape[0] + 1, box.shape[1] + 2), mode="constant") > .985
                if not libre.any(): continue
                d = nd.distance_transform_edt(G) * libre; cy, cz = np.unravel_index(np.argmax(d), d.shape); im = Image.new("L", (int(an * K) + 8, int(alto * 1.3 * K))); ImageDraw.Draw(im).text((4 - bb[0], (im.height - bb[1] - bb[3]) // 2), tx, font=fo, fill=255); im = np.asarray(im.resize((im.width // 2, im.height // 2), Image.BOX)) / 255.0
                # visto desde afuera: si se mira la cara +X, la derecha del que mira es −Z
                u = ((pos[..., 2] * 1000 - z0 - cz - .5) * -s + im.shape[1] / K) * K / 2; v = (-(pos[..., 1] * 1000 - y0 - cy - .5) + im.shape[0] / K) * K / 2; e = m & (u > 0) & (v > 0) & (u < im.shape[1] - 1) & (v < im.shape[0] - 1); h[e] = np.maximum(h[e], nd.map_coordinates(im, [v[e], u[e]], order=1)); break
            else: continue
            break
    return h

def retocar(i):
    c0 = np.asarray(Image.open("%s/%s_color.webp" % (TEX, i)).convert("RGB")) / 255.0; L = len(c0); P, U, F = malla(i); pos, fa, n, dv, dr, reg, den, area, hay = mapas(P, U, F, L); esc = lambda im, k=1: np.asarray(im.resize((L, L), Image.BICUBIC)) / 255.0
    nor = Image.open("%s/%s_normal.webp" % (TEX, i)).convert("RGB"); orm = Image.open("%s/%s_orm.webp" % (TEX, i)).convert("RGB"); N, O = esc(nor), esc(orm); c = lin(c0); g = c.mean(2); sat = (c0.max(2) - c0.min(2)) / (c0.max(2) + .01); dentro = fa >= 0; mm = np.minimum(dv, dr)
    madera = sua(.24, .34, sat) * (c0[..., 0] > c0[..., 2]) * sua(.30, .40, c0.max(2)); vivo = (sat > .55) & (c0.max(2) > .45) & (madera < .3); metal = O[..., 2]; sem = sum(map(ord, i))
    r1, r2, r3 = ruido(L, 9, sem), ruido(L, 60, sem + 1), ruido(L, L / 9, sem + 2)
    # tono: cada paño un poco distinto, manchas grandes de uso y grano
    az = np.random.default_rng(sem).normal(size=len(F))[reg]; tono = 1 + .045 * az[np.maximum(fa, 0)] * dentro + .050 * r1 + .030 * r2 * (1 - madera) + .030 * r3
    # curvatura de la imagen de normales: lo que sobresale, más claro; lo hundido, más oscuro
    nx, ny = N[..., 0] * 2 - 1, N[..., 1] * 2 - 1; cur = 0
    for q, k in ((.9, .55), (2.6, .9)): cur = cur + k * (nd.gaussian_filter(np.gradient(nx, axis=1) - np.gradient(ny, axis=0), q * L / 1536) * (L / 1536) * q)
    cur = np.clip(cur * dentro * 5.0, -.55, .55); tono = tono * (1 + np.where(cur > 0, cur * .9, cur * .75))
    # contorno: ranura a 5 mm del borde en las caras con lugar (chapa y plástico)
    ancha = nd.maximum_filter(np.where(dentro, mm, 0), int(10 * den) | 1) > 8.5; e = mm - 5.0; px = 1 / den; ga = max(.30, .75 * px); ran = np.exp(-(e / ga) ** 2) * ancha * dentro * (1 - madera) * (~vivo) * sua(.35, .6, O[..., 0])
    # tornillos: donde la ranura dobla (rincones de los paños grandes)
    # grabado
    let = grabar(i, pos, fa, n, dv, dr, den, area, reg, O[..., 0], (ran > .3) | (madera > .3)) * (1 - madera)
    # aristas y rincones
    corte = sua(-1.1, .5, r2 + .6 * r1); an = np.maximum(.50, 1.05 * px); filo = np.exp(-(dv / an) ** 2) * dentro * (.45 + .55 * corte); halo = np.exp(-((dv - 2.2) / 1.3) ** 2) * dentro; junta = np.exp(-(dr / np.maximum(.8, 1.2 * px)) ** 2) * dentro; mugre = np.exp(-dr / 3.2) * dentro
    raya = (ruido(L, 26, sem + 5) > 2.35) * sua(6, 1.5, dv) * (1 - madera)
    c = c * (1 + .95 * sua(.055, .012, nd.gaussian_filter(g, 3)))[..., None] * tono[..., None]          # lo casi negro se aclara: si no, el detalle no se ve
    if madera.max() > .5: v = nd.gaussian_filter(g, 1.2) - nd.gaussian_filter(g, 9); c = c * (1 + np.clip(v / (nd.gaussian_filter(g, 9) + 1e-3), -.4, .4) * 1.5 * madera)[..., None]
    c = c * (1 - .20 * halo - .62 * junta - .24 * mugre - .66 * ran - .10 * np.exp(-((mm - 6.2) / 1.0) ** 2) * ancha * (1 - madera))[..., None]
    acero = np.array([.40, .41, .43]); claro = np.where((metal > .5)[..., None], acero, np.where(madera[..., None] > .5, c * 1.9 + .05, c * 1.7 + .055)); k = np.clip(filo * np.where(metal > .5, .84, .74) + raya * .28, 0, .85)[..., None] * (~vivo)[..., None]; c = c * (1 - k) + claro * k
    c = c * (1 - .15 * let)[..., None] + (np.array([.62, .63, .62]) * let[..., None] * .62) * (1 - .15 * r2[..., None].clip(-1, 1))
    # relieve de la ranura y del grabado
    H = nd.gaussian_filter(-ran * .9 - let * .35, .6); dx, dy = np.gradient(H, axis=1), np.gradient(H, axis=0); f = .95 * L / 1024; nx = np.clip(nx - dx * f, -.95, .95); ny = np.clip(ny + dy * f, -.95, .95); nz = np.sqrt(np.clip(1 - nx ** 2 - ny ** 2, .02, 1))
    guarda = lambda im, q, t: im.resize(t, Image.BOX if t[0] < im.width else Image.BICUBIC).save("%s/%s_%s.webp" % (SAL, i, q), quality=93, method=6)
    fuera = ~dentro; ix = nd.distance_transform_edt(fuera, return_distances=False, return_indices=True); lejos_ = nd.distance_transform_edt(fuera) > 24 * L / 1536; med = lambda x: x[dentro].mean(0); rel = lambda x: np.where(lejos_[..., None], med(x), x[tuple(ix)])          # se estira el color hacia afuera del despliegue: sin costuras oscuras de lejos
    guarda(Image.fromarray((srgb(rel(c)) * 255 + .5).astype("u1")), "color", (L, L)); guarda(Image.fromarray((rel(np.stack([nx, ny, nz], -1)) * 127.5 + 127.5).clip(0, 255).astype("u1")), "normal", nor.size)
    R = O[..., 0] * (1 - .30 * junta - .25 * ran); Gg = np.clip(O[..., 1] - .22 * filo * (metal > .5) - .10 * filo + .12 * mugre + .10 * ran + .05 * r1, .08, 1); guarda(Image.fromarray((rel(np.stack([R, Gg, O[..., 2]], -1)) * 255).clip(0, 255).astype("u1")), "orm", orm.size)
    print("RETOQUE", i, L, "%.2f puntos por mm" % den, "letras" if let.max() > .5 else "sin lugar para letras", flush=True)
if __name__ == "__main__":
    os.makedirs(SAL, exist_ok=True)
    for i in (sys.argv[4].split(",") if len(sys.argv) > 4 else sorted(f[:-4] for f in os.listdir(MAL))): retocar(i)
