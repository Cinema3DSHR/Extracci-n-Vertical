"""Pinta (sin renderizar nada) las texturas del brazo de 1.ª persona a partir de los atributos que deja crear_brazos.py.
  python3 -I pintar_brazos.py <carpeta de crear_brazos> <carpeta de salida> [lado px]
Por malla (guante, manga):
  *_normal.png  relieve fino: trama, costuras con puntadas, ranuras de la goma, grano del cuero, pliegues de las articulaciones
  *_detalle.png R = tono (0,5 = color tal cual), G = rugosidad, B = oclusión
  *_zonas.png   R = goma, G = cuero (palma y puntas), B = puño / abrojo; lo que queda es la tela. En la manga: R, G, B = manchas del camuflaje.
Los COLORES no van en la textura: los pone el material por personaje (así un guante sirve para todos los uniformes sin más memoria)."""
import sys, os
import numpy as np
from PIL import Image
SRC, OUT = sys.argv[1], sys.argv[2]; R = int(sys.argv[3]) if len(sys.argv) > 3 else 2048
os.makedirs(OUT, exist_ok=True)
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
rng = np.random.default_rng(11)

def caja(a, r):
    if r < 1: return a
    for eje in (0, 1):
        p = np.pad(a, [(r + 1, r) if e == eje else (0, 0) for e in range(2)], mode="wrap").astype(np.float64)
        c = np.cumsum(p, axis=eje); n = a.shape[eje]
        a = ((np.take(c, np.arange(2 * r + 1, 2 * r + 1 + n), axis=eje) - np.take(c, np.arange(0, n), axis=eje)) / (2 * r + 1)).astype(np.float32)
    return a
gauss = lambda a, r: caja(caja(a, r), r)
def ruido(r, semilla=0):
    a = gauss(np.random.default_rng(semilla).random((R, R)).astype(np.float32), r)
    return (a - a.mean()) / (a.std() + 1e-9)

def raster(UV, F, atr, pasos=10):
    """Atributos por vértice (dict) → imágenes R×R interpoladas por triángulo; máscara y relleno de bordes."""
    n = list(atr); A = np.stack([atr[k] for k in n], 1).astype(np.float32)
    C = np.zeros((R, R, len(n)), np.float32); M = np.zeros((R, R), bool)
    for f, u in zip(F, UV):
        for tri in ((0, 1, 2), (0, 2, 3)):
            t = u[list(tri)] * R; q = A[f[list(tri)]]
            x0, y0 = np.maximum(np.floor(t.min(0)).astype(int) - 1, 0); x1, y1 = np.minimum(np.ceil(t.max(0)).astype(int) + 1, R)
            (ax, ay), (bx, by), (cx, cy) = t
            den = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
            if abs(den) < 1e-9 or x1 <= x0 or y1 <= y0: continue
            xs, ys = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5)
            w0 = ((by - cy) * (xs - cx) + (cx - bx) * (ys - cy)) / den; w1 = ((cy - ay) * (xs - cx) + (ax - cx) * (ys - cy)) / den; w2 = 1 - w0 - w1
            m = (w0 >= -.03) & (w1 >= -.03) & (w2 >= -.03)
            if not m.any(): continue
            yy, xx = (ys[m] - .5).astype(int), (xs[m] - .5).astype(int)
            C[yy, xx] = np.stack([w0[m], w1[m], w2[m]], 1) @ q; M[yy, xx] = True
    C = dilatar(C, M, pasos)
    return {k: C[..., i] for i, k in enumerate(n)}, M

def dilatar(img, M, pasos):
    img = img.copy(); M = M.copy()
    for _ in range(pasos):
        acc = np.zeros_like(img); cnt = np.zeros(M.shape, np.float32)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            m2 = np.roll(M, (dy, dx), (0, 1)); acc += np.roll(img, (dy, dx), (0, 1)) * m2[..., None]; cnt += m2
        nu = (~M) & (cnt > 0); img[nu] = acc[nu] / cnt[nu][:, None]; M |= nu
    return img

def guardar(nombre, h_mm, px_mm, tono, rug, ao, zonas, M, fuerza=1.0, nbase=None):
    gx = (np.roll(h_mm, -1, 1) - np.roll(h_mm, 1, 1)) * 0.5 * px_mm; gy = (np.roll(h_mm, -1, 0) - np.roll(h_mm, 1, 0)) * 0.5 * px_mm
    n = np.stack([-gx * fuerza, -gy * fuerza, np.ones_like(gx)], -1)
    if nbase is not None: n = np.stack([n[..., 0] + nbase[..., 0], n[..., 1] + nbase[..., 1], nbase[..., 2]], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    cav = np.clip((gauss(h_mm, max(int(px_mm * 0.9), 2)) - h_mm) * 1.1, 0, 0.5)                    # el fondo de costuras y ranuras, más oscuro
    ao = np.clip(ao * (1 - cav), 0, 1)
    f = lambda a: Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)[::-1])
    f(dilatar(n * 0.5 + 0.5, M, 8)).save("%s/%s_normal.png" % (OUT, nombre))
    f(dilatar(np.stack([tono * 0.5, rug, ao], -1), M, 8)).save("%s/%s_detalle.png" % (OUT, nombre))
    f(dilatar(zonas, M, 8)).resize((R // 2, R // 2), Image.LANCZOS).save("%s/%s_zonas.png" % (OUT, nombre))

def linea(d, ancho):                                                   # d = distancia (mm) a la línea
    return np.exp(-(d / ancho) ** 2)

def area(V, F, UV):
    a = V[F]; ar = np.linalg.norm(np.cross(a[:, 2] - a[:, 0], a[:, 3] - a[:, 1]), axis=1).sum() / 2
    u = UV; au = np.abs((u[:, 2, 0] - u[:, 0, 0]) * (u[:, 3, 1] - u[:, 1, 1]) - (u[:, 2, 1] - u[:, 0, 1]) * (u[:, 3, 0] - u[:, 1, 0])).sum() / 2
    return np.sqrt(au * R * R / (ar * 1e6))

# ==================================================================================================== guante
def guante():
    G = np.load(SRC + "/uv_guante.npz"); V, F, UV = G["V"], G["F"], G["UV"]
    px = area(V, F, UV); print("guante: %.1f px por mm" % px)
    ocl = np.load(SRC + "/oclusion.npy") if os.path.exists(SRC + "/oclusion.npy") else np.ones(len(V))
    kk = G["kk"]
    a, M = raster(UV, F, dict(dedo=G["dedo"], T=G["T"], DV=G["DV"], LT=G["LT"] * 1000, X=G["X"], Y=G["Y"] * 1000, KN=G["KN"] * 1000, SA=G["SA"] * 1000, ocl=ocl,
        x=V[:, 0] * 1000, y=V[:, 1] * 1000, z=V[:, 2] * 1000))
    T, DV, LT, X, Y, KN, SA = (a[k] for k in ("T", "DV", "LT", "X", "Y", "KN", "SA"))
    # el índice de dedo es discreto: se rasteriza por cara
    dd = np.zeros((R, R), np.float32)
    votos = np.array([np.bincount(G["dedo"][f], minlength=6).argmax() for f in F])
    d2, _ = raster(UV, np.arange(len(F) * 4).reshape(-1, 4), dict(d=np.repeat(votos, 4)))
    dedo = np.round(d2["d"]).astype(int)
    ii, jj = np.meshgrid(np.arange(R), np.arange(R))
    es = dedo > 0; mano = ~es & (SA > -4)
    n1, n3, n8, n40 = ruido(1, 1), ruido(3, 2), ruido(10, 3), ruido(48, 4)
    # mm por unidad de T en cada falange (para medir distancias a lo largo del dedo)
    LF = np.array([[1, 1, 1], [34, 38, 30], [31, 27, 30], [38, 31, 30], [34, 28, 30], [22, 18, 22]], np.float32)
    lf = LF[np.clip(dedo, 0, 5), np.clip(T, 0, 2).astype(int)]
    h = np.zeros((R, R), np.float32); tono = np.ones((R, R), np.float32); rug = np.full((R, R), 0.9, np.float32)
    # ---- tela del dorso: punto elástico (dos hilos cruzados, 0,9 mm)
    q = 2 * np.pi / (0.95 * px)
    tr = np.sin((ii + jj) * q * 0.707) * np.sin((ii - jj) * q * 0.707)
    h += 0.055 * tr; tono += 0.07 * tr + 0.03 * n3 + 0.05 * n40
    # ---- cuero de la palma, el costado de los dedos (yema) y los capuchones de las puntas
    yema = es & (DV < -0.18)
    punta = es & (T > np.where(dedo == 1, 2.42, 2.34))
    palma = mano & (DV < -0.22) & (SA > 3)
    # el pulgar y la horqueta (donde apoya la empuñadura) también son de cuero
    cuero = yema | punta | palma
    c_m = gauss(cuero.astype(np.float32), 2)
    grano = np.clip(gauss(np.abs(n1), 1) * 1.0 - 0.6, 0, 1)
    h_c = 0.05 * n3 * 0.5 + 0.07 * grano + 0.12
    h = h * (1 - c_m) + h_c * c_m
    tono = tono * (1 - c_m) + (1 + 0.05 * n8 + 0.05 * n40 - 0.05 * grano) * c_m
    rug = rug * (1 - c_m) + (0.60 + 0.05 * n8) * c_m
    # almohadillas de agarre: parche en la palma con rombos + puntos en las yemas
    parche = palma & (KN > -34) & (KN < -7) & (Y > kk[0, 0] * 1000 - 6) & (Y < kk[3, 0] * 1000 + 6)
    parche |= palma & (X > 0.10) & (X < 0.46) & (Y < 6)
    parche |= es & (dedo > 1) & (DV < -0.45) & (np.abs((T % 1) - 0.5) < 0.27) & (T < 2)
    p_m = gauss(parche.astype(np.float32), 2)
    rq = 2 * np.pi / (3.1 * px)
    rombo = np.maximum(np.cos((ii + jj) * rq * 0.707) ** 24, np.cos((ii - jj) * rq * 0.707) ** 24)
    h += p_m * (0.42 - 0.26 * rombo); tono *= 1 - p_m * 0.12 * (1 - rombo); rug = rug * (1 - p_m) + 0.72 * p_m
    # ---- panel del dorso: malla ventilada (hoyitos en panal de 2,3 mm) cosida, y dos costuras que van a los costados
    cy = (kk[0, 0] + kk[3, 0]) * 500; an = 25 + 5 * ss(-70, -28, KN)
    panel = mano & (DV > 0.25) & (SA > 14) & (KN < -29) & (np.abs(Y - cy) < an); m_d = gauss(panel.astype(np.float32), 2)
    e_ = 2 * np.pi / (2.3 * px); hoyo = (np.cos(ii * e_) + np.cos((ii * 0.5 + jj * 0.866) * e_) + np.cos((ii * 0.5 - jj * 0.866) * e_)) / 3
    hoyo = ss(0.15, 0.6, hoyo)
    h = h * (1 - m_d) + m_d * (0.18 - 0.40 * hoyo + 0.02 * tr); tono = tono * (1 - m_d) + m_d * (0.92 - 0.30 * hoyo + 0.05 * n40 + 0.03 * n3)
    # ---- goma: nudillos (una pieza) y protectores de falange
    y0, y1 = kk[0, 0] * 1000, kk[3, 0] * 1000
    nud = (DV > 0.30) & (KN > -24) & (KN < 9.5) & (Y > y0 - 10.5) & (Y < y1 + 10.5) & (~es | (T < 0.42))
    goma = nud.copy()
    for d in range(1, 6):
        for t0, t1 in (((0.44, 0.85), (1.22, 1.80)) if d > 1 else ((1.14, 1.84),)):
            goma |= (dedo == d) & (DV > 0.40) & (T > t0) & (T < t1)
    g_m = gauss(goma.astype(np.float32), 2)
    h = h * (1 - g_m) + g_m * 0.75
    tono = tono * (1 - g_m) + (1 + 0.03 * n8) * g_m; rug = rug * (1 - g_m) + (0.44 + 0.03 * n3) * g_m
    # ranuras: en los nudillos, tres nervios que siguen la línea; en las falanges, dos cruzadas
    for c in (-18.5, -14.5):
        l = linea(KN - c, 0.75) * nud * (Y > y0 - 6) * (Y < y1 + 6); h -= 0.6 * l; tono -= 0.22 * l
    for yk in (kk[:-1, 0] + kk[1:, 0]) * 500:                          # separación entre cúpulas
        l = linea(Y - yk, 0.9) * nud * ss(-13, -9, KN); h -= 0.65 * l; tono -= 0.25 * l
    for d in range(1, 6):
        for c in ((0.58, 0.70, 1.42, 1.60) if d > 1 else (1.38, 1.60)):
            l = linea((T - c) * lf, 0.6) * (dedo == d) * goma * (np.abs(LT) < 5.2); h -= 0.5 * l; tono -= 0.2 * l
    filo = np.clip(gauss(goma.astype(np.float32), 1) - gauss(goma.astype(np.float32), 5), 0, 1); tono += 0.32 * filo   # canto gastado
    # ---- pliegues de las articulaciones (dorso: tela que se junta; yema: arrugas del cuero)
    for c, k in ((1.02, 1.0), (2.04, 0.9)):
        for o, f_ in ((-0.085, .7), (-0.03, 1.), (0.03, .9), (0.09, .6)):
            l = linea((T - c - o + 0.012 * n8) * lf, 0.55) * es * (~goma) * f_ * k
            h -= 0.20 * l; tono -= 0.10 * l
    # líneas de la palma (horqueta y base de los dedos)
    l = linea(KN + 1.5 + 1.2 * n40, 0.8) * palma; h -= 0.16 * l; tono -= 0.08 * l
    # ---- costuras: borde entre materiales → surco + puntadas a 1,3 mm del borde
    def costura(m, dist=1.35, fondo=0.42, hilo=True):
        nonlocal h, tono
        g = gauss(m.astype(np.float32), max(int(round(px * 0.7)), 1)); b = np.exp(-((g - 0.5) / 0.20) ** 2)
        h -= fondo * b; tono -= 0.30 * b
        if hilo:
            g2 = gauss(m.astype(np.float32), max(int(round(px * dist)), 2)); s = np.exp(-((g2 - 0.93) / 0.032) ** 2)
            paso = (np.sin((ii * 0.83 + jj) * 2 * np.pi / (2.5 * px)) > -0.25) & (np.sin((ii - jj * 0.83) * 2 * np.pi / (2.5 * px)) > -0.97)
            h += 0.20 * s * paso - 0.12 * s * ~paso; tono += 0.42 * s * paso
    costura(cuero & ~punta); costura(punta & (DV > -0.18), 1.2); costura(parche, 1.1, 0.25); costura(panel, 1.4, 0.35)
    # ---- puño: neopreno acanalado, cinta de abrojo que da la vuelta y lengüeta con el color del equipo
    puno = ~es & (SA <= -4); m_p = gauss(puno.astype(np.float32), 2)
    canal = np.sin(Y * 0) + np.sin(SA * 2 * np.pi / 2.6)
    h = h * (1 - m_p) + m_p * (0.10 * canal + 0.03 * tr); tono = tono * (1 - m_p) + m_p * (1 + 0.08 * canal + 0.04 * n8)
    cinta = ~es & (SA > -35) & (SA < -7.5); m_c = gauss(cinta.astype(np.float32), 2)
    h = h * (1 - m_c) + m_c * (0.55 + 0.10 * n1); tono = tono * (1 - m_c) + m_c * (0.92 + 0.07 * n1 + 0.04 * n8); rug = rug * (1 - m_p) + 0.93 * m_p
    leng = cinta & (DV > 0.15) & (SA > -31) & (SA < -11.5) & (Y > -17) & (Y < 26); m_l = gauss(leng.astype(np.float32), 2)
    cinta_rib = np.sin(SA * 2 * np.pi / 1.5)
    h = h * (1 - m_l) + m_l * (1.05 + 0.06 * cinta_rib); tono = tono * (1 - m_l) + m_l * (1 + 0.06 * cinta_rib + 0.05 * n8); rug = rug * (1 - m_l) + 0.62 * m_l
    pul = leng & (Y > 15); m_u = gauss(pul.astype(np.float32), 2); h += m_u * 0.35; rug = rug * (1 - m_u) + 0.42 * m_u
    for c in (18, 20.5, 23): h -= 0.4 * linea(Y - c, 0.5) * m_u
    costura(cinta, 1.5, 0.3); costura(leng, 1.5, 0.35)
    # ---- polvo y uso: apenas más claro en lo que sobresale, manchas grandes
    tono += 0.06 * np.clip(n40, -1, 1) + 0.035 * n8
    ao = a["ocl"] * (1 - 0.22 * ss(0.0, 0.8, -DV) * ~puno)               # la palma siempre está contra el arma: menos luz
    zonas = np.stack([np.maximum(g_m, m_u), np.clip(c_m - g_m, 0, 1), m_l * (1 - m_u)], -1)
    guardar("guante", h, px, np.clip(tono, 0.25, 1.95), np.clip(rug, 0.2, 1), ao, zonas, M)

# ==================================================================================================== manga
def manga():
    G = np.load(SRC + "/uv_manga.npz"); TF = np.load(SRC + "/manga_fina.npz")["T"]
    V, F, UV = G["V"], G["F"], G["UV"][G["F"]]
    NV, NU, _ = TF.shape; nu = NU // 2
    px_u = R / (np.linalg.norm(np.diff(np.r_[TF[NV // 2], TF[NV // 2][:1]], axis=0), axis=1).sum() * 1000)
    px_v = R * 0.93 / (np.linalg.norm(np.diff(TF, axis=0), axis=2).sum(0).mean() * 1000)
    print("manga: %.1f × %.1f px por mm" % (px_u, px_v))
    jj, ii = np.meshgrid(np.arange(R), np.arange(R))                    # jj = columna (u), ii = fila (v desde 0)
    u = (jj + .5) / R; v = 1 - (ii + .5) / R                             # v = 0 hombro … 1 puño
    norm = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-12)
    # normales finas (tela simulada) y gruesas (malla del juego) en la misma grilla → la diferencia, en el espacio tangente
    def muestrear(g, fu, fv):
        nf, nc = g.shape[:2]; x = (fu * nc) % nc; y = np.clip(fv, 0, nf - 1.001)
        x0 = np.floor(x).astype(int); y0 = np.floor(y).astype(int); dx = (x - x0)[..., None]; dy = (y - y0)[..., None]; x1 = (x0 + 1) % nc; y1 = np.minimum(y0 + 1, nf - 1)
        return (g[y0, x0 % nc] * (1 - dx) + g[y0, x1] * dx) * (1 - dy) + (g[y1, x0 % nc] * (1 - dx) + g[y1, x1] * dx) * dy
    du = np.roll(TF, -1, 1) - np.roll(TF, 1, 1); dv = np.gradient(TF, axis=0); nf = norm(np.cross(dv, du)); cen = TF.mean(1, keepdims=True)
    if (nf * (TF - cen)).sum(2).mean() < 0: nf = -nf
    nv = len(G["v_de"]); NG = G["N"].reshape(nv, nu + 1, 3)[:, :nu]; VG = G["V"].reshape(nv, nu + 1, 3)[:, :nu]
    fil_g = np.interp(v, G["v_de"], np.arange(nv)); 
    nfino = norm(muestrear(nf, u, np.clip(v / 0.93, 0, 1) * (NV - 1)))
    ngr = norm(muestrear(NG, u, fil_g))
    tg = np.roll(VG, -1, 1) - np.roll(VG, 1, 1); tgr = muestrear(tg, u, fil_g); tgr = norm(tgr - ngr * (tgr * ngr).sum(-1, keepdims=True))
    bt = -np.gradient(VG, axis=0); btr = muestrear(bt, u, fil_g); b_ = np.cross(ngr, tgr); b_ *= np.sign((b_ * btr).sum(-1, keepdims=True))
    nb = np.stack([(nfino * tgr).sum(-1), (nfino * b_).sum(-1), np.maximum((nfino * ngr).sum(-1), 0.2)], -1).astype(np.float32)
    nb[v > 0.93] = (0, 0, 1)
    n1, n3, n8, n40 = ruido(1, 21), ruido(3, 22), ruido(12, 23), ruido(56, 24)
    # tela antidesgarro (ripstop): sarga fina + cuadrícula de 5 mm
    mm_u, mm_v = jj / px_u, ii / px_v
    sarga = np.sin((mm_u + mm_v) * 2 * np.pi / 0.9)
    rip = np.maximum(np.cos(mm_u * np.pi / 5.0) ** 60, np.cos(mm_v * np.pi / 5.0) ** 60)
    h = 0.035 * sarga + 0.05 * rip + 0.02 * n1; tono = 1 + 0.05 * sarga + 0.07 * rip + 0.03 * n3 + 0.05 * n8 + 0.05 * n40; rug = np.full((R, R), 0.93, np.float32)
    # oclusión de los pliegues: cuánto se hunde respecto del promedio
    rr = np.linalg.norm(TF - cen, axis=2)
    suav = rr.copy()
    for _ in range(40): suav = suav * .5 + (np.roll(suav, 1, 1) + np.roll(suav, -1, 1)) * .125 + (np.r_[suav[:1], suav[:-1]] + np.r_[suav[1:], suav[-1:]]) * .125
    hund = muestrear(((rr - suav) * 1000)[..., None], u, np.clip(v / 0.93, 0, 1) * (NV - 1))[..., 0].astype(np.float32)
    ao = np.clip(1.0 + hund * 0.20, 0.45, 1.08); tono += np.clip(hund, 0, 2) * 0.05
    # costura a lo largo (por debajo) y puño con dobladillo y abrojo
    def cost(d, m, fondo=0.35):
        nonlocal h, tono
        h = h - fondo * linea(d, 0.7) * m; tono = tono - 0.25 * linea(d, 0.8) * m
        for o in (-2.0, 2.0):
            s = linea(d - o, 0.42) * m; p_ = np.sin((mm_v + mm_u) * 2 * np.pi / 2.6) > -0.3; h = h + 0.16 * s * p_ - 0.1 * s * ~p_; tono = tono + 0.22 * s * p_
    per = R / px_u; du_ = (mm_u - per * 0.75 + per / 2) % per - per / 2
    cost(du_, (v < 0.885) * 1.0)
    vc = G["v_de"][-4]; cost((v - vc) * R / px_v, 1.0); 
    banda = v > vc; tono = np.where(banda, tono * 0.97, tono)
    ab = banda & (v < 0.94) & (np.abs((u - 0.30)) < 0.11); m_a = gauss(ab.astype(np.float32), 2); h += 0.6 * m_a; tono = tono * (1 - m_a) + m_a * (0.95 + 0.06 * n1); costd = np.exp(-((gauss(ab.astype(np.float32), 6) - .5) / .2) ** 2); tono -= 0.2 * costd
    # camuflaje: tres capas de manchas grandes con borde quebrado (los colores los pone el material)
    def manchas(sem, umbral, r):
        a = ruido(r, sem) + 0.35 * ruido(max(r // 3, 1), sem + 50) + 0.16 * ruido(max(r // 9, 1), sem + 90); return ss(umbral - 0.03, umbral + 0.03, a / a.std())
    zonas = np.stack([manchas(31, 0.35, 70), manchas(33, 0.75, 60), manchas(35, 1.15, 46)], -1).astype(np.float32)
    guardar("manga", h.astype(np.float32), (px_u + px_v) / 2, np.clip(tono, .3, 1.9), rug, ao, zonas, np.ones((R, R), bool), 1.0, nb)
guante() if len(sys.argv) < 5 or sys.argv[4] == "guante" else None
manga() if len(sys.argv) < 5 or sys.argv[4] == "manga" else None
