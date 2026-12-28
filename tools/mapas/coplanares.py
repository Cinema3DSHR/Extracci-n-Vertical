"""Caras ENCIMADAS EN EL MISMO PLANO (la tapa de una pared sobre la cara de otra): pelean por el mismo píxel y se ve un rayado negro.
Se buscan muestreando cada triángulo cada 4 cm; donde dos miran para el mismo lado a menos de 1,5 mm, la negra (o, si ninguna lo es, la más chica) se hunde 2 mm (la chapa más fina del kit tiene 6; no se borra nada:
no quedan agujeros). Además, en esa franja las dos se hornearon tapándose entre sí y la que queda a la vista también salió negra: se rellena con la
textura sana más cercana del mismo plano (corrida, no estirada), aunque sea del paño de al lado. Lo usa preparar.py con todas las zonas juntas."""
import numpy as np
from scipy.spatial import cKDTree
from scipy import ndimage
PASO, TOL, HUNDE, LEJOS, SUB, NEGRO = 0.04, 0.0015, 0.002, 0.7, 4, 6

def _celdas(P):
    """Centros de celda (enteros) dentro de un triángulo 2D."""
    lo = np.ceil(P.min(0) / PASO - 0.5).astype(int); hi = np.floor(P.max(0) / PASO - 0.5).astype(int)
    if (hi < lo).any(): return None
    I, J = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1), indexing="ij"); X, Y = (I + 0.5) * PASO, (J + 0.5) * PASO
    d = [(P[(k + 1) % 3, 0] - P[k, 0]) * (Y - P[k, 1]) - (P[(k + 1) % 3, 1] - P[k, 1]) * (X - P[k, 0]) for k in range(3)]
    m = ((d[0] >= 0) & (d[1] >= 0) & (d[2] >= 0)) | ((d[0] <= 0) & (d[1] <= 0) & (d[2] <= 0)); return I[m], J[m]

def _vecinos(P, Q):
    """Comparten un borde y cada uno está de un lado."""
    m = np.abs(P[:, None] - Q[None]).max(2) < 1e-4; cp, cq = m.any(1), m.any(0)
    if cp.sum() != 2 or cq.sum() != 2: return False
    (u, v), p, q = P[cp], P[~cp][0], Q[~cq][0]; d = v - u; return (d[0] * (p - u)[1] - d[1] * (p - u)[0]) * (d[0] * (q - u)[1] - d[1] * (q - u)[0]) < 0

def _encimes(cajas):
    """Rectángulos donde dos cajas del plano del mapa terminan en la misma cara (aunque una ya no esté en la malla). {(eje, signo): [(cota, a0, a1, b0, b1)]}"""
    C = []
    for p in cajas:
        r = round(p.get("rot", 0.0)) % 360
        if abs(p.get("rot", 0.0) - round(p.get("rot", 0.0))) > 1e-3 or r % 90: continue
        w, h, d = p["t"]; w, d = (d, w) if r % 180 else (w, d); C.append([p["c"][0] - w / 2, p["y0"], p["c"][1] - d / 2, p["c"][0] + w / 2, p["y0"] + h, p["c"][1] + d / 2])
    C = np.array(C); out = {}
    for e in range(3):
        a, b = [k for k in range(3) if k != e]
        for sg in (-1, 1):
            h = C[:, e + (3 if sg > 0 else 0)]; o = np.argsort(h, kind="stable"); R = []
            for i in range(len(o)):
                for k in range(i + 1, len(o)):
                    if h[o[k]] - h[o[i]] > TOL: break
                    P, Q = C[o[i]], C[o[k]]; r = (max(P[a], Q[a]), min(P[a + 3], Q[a + 3]), max(P[b], Q[b]), min(P[b + 3], Q[b + 3]))
                    if r[1] - r[0] > 0.02 and r[3] - r[2] > 0.02: R.append((h[o[i]], *r))
            out[(e, sg)] = np.array(R).reshape(-1, 5)
    return out

def _franjas(V, UV, cual, zonas, ids, cajas):
    """REPASO FINAL: tiras negras angostas (hasta 32 cm) que quedan en una pared porque ahí se mete otra. Se rellenan con la textura del MISMO material
    en el mismo plano (el zócalo pintado con zócalo, la pared con pared); si en ese plano no hay, no se toca. Las que quedan atrás de algo no se ven: da igual rellenarlas."""
    gris = [zonas[z][2].mean(2) for z in ids]; tam = np.array([[g.shape[1], g.shape[0]] for g in gris]); mats = {}; C, M = [], []; tocado = [np.zeros(g.shape, bool) for g in gris]
    for p in cajas:
        r = round(p.get("rot", 0.0)) % 360
        if abs(p.get("rot", 0.0) - round(p.get("rot", 0.0))) > 1e-3 or r % 90: continue
        w, h, d = p["t"]; w, d = (d, w) if r % 180 else (w, d); C.append([p["c"][0] - w / 2, p["y0"], p["c"][1] - d / 2, p["c"][0] + w / 2, p["y0"] + h, p["c"][1] + d / 2]); M.append(mats.setdefault(p["m"], len(mats)))
    if not C: return np.zeros(len(ids), int)
    C, M = np.array(C), np.array(M); n = np.cross(V[:, 1] - V[:, 0], V[:, 2] - V[:, 0]); ar = np.linalg.norm(n, axis=1); n /= np.maximum(ar, 1e-9)[:, None]
    val = lambda k, p: np.array([gris[z][y, x] for z, x, y in zip(k, p[:, 0], p[:, 1])]) if len(k) < 50 else _leer(gris, k, p)
    def pix(k, uv): return np.clip((uv * tam[k]).astype(int), 0, tam[k] - 1)
    for e in (0, 2):
        a, b = [k for k in range(3) if k != e]
        for sg in (-1, 1):
            T = np.nonzero((n[:, e] * sg > 0.9999) & (ar > 0.002))[0]; ci, cj, cq = [], [], []
            for t in T:
                r = _celdas(V[t][:, [a, b]])
                if r is not None and len(r[0]): ci.append(r[0]); cj.append(r[1]); cq.append(np.full(len(r[0]), t))
            if not ci: continue
            I, J, q = map(np.concatenate, (ci, cj, cq)); o = np.argsort(I, kind="stable"); I, J, q = I[o], J[o], q[o]; h = V[q, :, e].mean(1); X, Y = (I + 0.5) * PASO, (J + 0.5) * PASO; mat = np.full(len(q), -1); If = I.astype(float)
            for c, m in zip(C, M):
                i0, i1 = np.searchsorted(If, [c[a] / PASO - 1, c[a + 3] / PASO + 1]); r = slice(i0, i1); mat[r] = np.where((np.abs(h[r] - c[e + (3 if sg > 0 else 0)]) < 0.004) & (X[r] > c[a]) & (X[r] < c[a + 3]) & (Y[r] > c[b]) & (Y[r] < c[b + 3]), m, mat[r])
            E = np.zeros((len(V), 3, 2)); E[T] = np.linalg.solve(np.concatenate([V[T][:, :, [a, b]], np.ones((len(T), 3, 1))], 2), UV[T]); uno = np.ones(len(q))
            uv = lambda i, dx=0.0, dy=0.0: np.einsum("ij,ijk->ik", np.stack([X[i] + dx, Y[i] + dy, uno[i]], 1), E[q[i]]); todo = np.arange(len(q)); L = val(cual[q], pix(cual[q], uv(todo)))
            for m in np.unique(mat[mat >= 0]):
                s = np.nonzero(mat == m)[0]; negra = L[s] <= NEGRO + 2
                if not negra.any() or negra.all(): continue
                # angosta = la mancha entra en 8 celdas de ancho o de alto; por cada plano (1 cm)
                R = np.round(h[s] / 0.01).astype(int); ang = np.zeros(len(s), bool)
                for r in np.unique(R[negra]):
                    k = np.nonzero((R == r) & negra)[0]; i0, j0 = I[s[k]].min(), J[s[k]].min(); G = np.zeros((I[s[k]].max() - i0 + 1, J[s[k]].max() - j0 + 1), bool); G[I[s[k]] - i0, J[s[k]] - j0] = True
                    lab, _ = ndimage.label(G); lados = [min(x.stop - x.start for x in sl) for sl in ndimage.find_objects(lab)]; ang[k] = np.array([0] + lados)[lab[I[s[k]] - i0, J[s[k]] - j0]] <= 8
                pos = np.stack([X[s], Y[s] * 4.0, h[s] * 50], 1); cruda = np.stack([X[s], Y[s], h[s] * 50], 1); lejos = ~np.isfinite(cKDTree(cruda[negra]).query(cruda, distance_upper_bound=PASO * 1.6)[0]); sana = np.nonzero(lejos & (L[s] > 20))[0]
                if not ang.any() or not len(sana): continue
                borde = np.isfinite(cKDTree(cruda[ang]).query(cruda, distance_upper_bound=PASO * 1.6)[0]); mal = np.nonzero(borde)[0]
                d, c = cKDTree(pos[sana]).query(pos[mal], distance_upper_bound=1.2); f = np.isfinite(d); de, a_ = s[sana[c[f]]], s[mal[f]]; f = L[a_] < 0.6 * L[de]; de, a_ = de[f], a_[f]
                if not len(de): continue
                tono = []; N = SUB * 2                                              # media celda más para cada lado: el filo de la cara también quedó negro
                for ou in range(N):
                    for ov in range(N):
                        dx, dy = ((ou + 0.5) / SUB - 1.0) * PASO, ((ov + 0.5) / SUB - 1.0) * PASO; dentro = abs(dx) < PASO / 2 and abs(dy) < PASO / 2
                        kd, ks = cual[q[a_]], cual[q[de]]; pd, ps = pix(kd, uv(a_, dx, dy)), pix(ks, uv(de, dx if dentro else 0.0, dy if dentro else 0.0)); vd, vs = val(kd, pd), val(ks, ps); w = (vd < 0.6 * vs) if dentro else ((vd <= NEGRO) & (vs > 20))
                        for z in np.unique(kd[w]):
                            i = w & (kd == z); col = np.zeros((i.sum(), 3), np.uint8)
                            for y in np.unique(ks[i]): g = ks[i] == y; col[g] = zonas[ids[y]][2][ps[i][g, 1], ps[i][g, 0]]
                            zonas[ids[z]][2][pd[i, 1], pd[i, 0]] = col; tono.append((z, pd[i], col)); tocado[z][pd[i, 1], pd[i, 0]] = True
                for (z, p_, c_) in tono: gris[z][p_[:, 1], p_[:, 0]] = c_.mean(1)
    return np.array([t.sum() for t in tocado])

def _solapar(V, n, recta, eje, cara, hundir):
    """JUNTAS: dos caras vecinas que apenas se tocan (o una hundida al lado de otra que no) dejan ver puntitos de lo que hay atrás. Cada cara a escuadra se agranda
    1 mm en su plano; la hundida, 5 mm del lado donde sigue otra pared."""
    T = np.nonzero(recta)[0]; g, inv = np.unique(cara[T], return_inverse=True); lo, hi = np.full((len(g), 3), 1e9), np.full((len(g), 3), -1e9)
    np.minimum.at(lo, inv, V[T].min(1)); np.maximum.at(hi, inv, V[T].max(1)); e = eje[g]; sg = np.sign(n[g, e]); hun = hundir[g]; mas = np.full((len(g), 3, 2), 0.001); mas[np.arange(len(g)), e] = 0.0
    for ee in range(3):
        a, b = [k for k in range(3) if k != ee]
        for s in (-1, 1):
            G = np.nonzero((e == ee) & (sg == s))[0]; H = G[hun[G]]
            for (u, w) in ((a, b), (b, a)):
                for lado in (0, 1):
                    x = hi[H, u] + 0.01 if lado else lo[H, u] - 0.01; y = (lo[H, w] + hi[H, w]) / 2
                    for i in range(0, len(H), 500):
                        k = slice(i, i + 500); sigue = ((lo[G, u] < x[k, None]) & (hi[G, u] > x[k, None]) & (lo[G, w] < y[k, None]) & (hi[G, w] > y[k, None]) & (np.abs(lo[G, ee] - lo[H[k], ee][:, None]) < 0.004)).any(1)
                        mas[H[k][sigue], u, lado] = 0.005
    for k in range(3):
        v = V[T, :, k]; v = np.where(np.abs(v - lo[inv, k][:, None]) < 1e-5, v - mas[inv, k, 0][:, None], np.where(np.abs(v - hi[inv, k][:, None]) < 1e-5, v + mas[inv, k, 1][:, None], v)); V[T, :, k] = v

def _leer(gris, k, p):
    v = np.zeros(len(k))
    for z in np.unique(k): m = k == z; v[m] = gris[z][p[m, 1], p[m, 0]]
    return v

def corregir(zonas, cajas=(), negra=0.35):
    """zonas: {id: (vértices Nx3, uv Nx2, imagen RGB uint8 que se cambia en el lugar)}; cajas: las partes "box" de mapa.json. negra: cuánto más oscura tiene que ser una para que se hunda ella (0: siempre la más chica). Devuelve {id: vértices}, triángulos hundidos, m² en conflicto, {id: píxeles}."""
    plano = _encimes(cajas) if len(cajas) else {}
    ids = list(zonas); V = np.concatenate([zonas[z][0] for z in ids]).reshape(-1, 3, 3).astype(np.float64); UV = np.concatenate([zonas[z][1] for z in ids]).reshape(-1, 3, 2).astype(np.float64)
    cual = np.concatenate([np.full(len(zonas[z][0]) // 3, k) for k, z in enumerate(ids)]); gris = [zonas[z][2].mean(2) for z in ids]; tam = np.array([[g.shape[1], g.shape[0]] for g in gris])
    def pix(k, uv): return np.clip((uv * tam[k]).astype(int), 0, tam[k] - 1)                    # k: zona de cada punto
    W = np.array([[1/3, 1/3, 1/3], [.6, .2, .2], [.2, .6, .2], [.2, .2, .6], [.45, .45, .1], [.1, .45, .45], [.45, .1, .45]]); luz = np.zeros(len(V))
    for k in range(len(ids)):
        s = np.nonzero(cual == k)[0]; p = np.einsum("kj,tji->tki", W, UV[s]).reshape(-1, 2); q = pix(np.full(len(p), k), p); luz[s] = np.median(gris[k][q[:, 1], q[:, 0]].reshape(-1, len(W)), axis=1)
    n = np.cross(V[:, 1] - V[:, 0], V[:, 2] - V[:, 0]); ar = np.linalg.norm(n, axis=1); ok = ar > 1e-6; n[ok] /= ar[ok][:, None]; ar /= 2
    # los dos triángulos de un rectángulo se deciden juntos: misma zona, mismo plano, seguidos y con un borde en común
    cara = np.arange(len(V)); arc = ar.copy(); lz = luz.copy()
    par = np.nonzero((cual[1:] == cual[:-1]) & ok[1:] & ok[:-1] & ((n[1:] * n[:-1]).sum(1) > 0.9999) & (np.abs(((V[1:, 0] - V[:-1, 0]) * n[:-1]).sum(1)) < 1e-4))[0]; usado = np.zeros(len(V), bool)
    for t in par:
        if not usado[t] and (np.abs(V[t][:, None] - V[t + 1][None]).max(2) < 1e-4).any(1).sum() == 2: usado[t + 1] = True; cara[t + 1] = t; arc[t] = arc[t + 1] = ar[t] + ar[t + 1]; lz[t] = lz[t + 1] = (luz[t] * ar[t] + luz[t + 1] * ar[t + 1]) / arc[t]
    luz, ar = lz, arc; hundir = np.zeros(len(V), bool); m2 = 0.0; cuenta = np.zeros(len(ids), int); escribir = []
    eje = np.abs(n).argmax(1); cand = np.nonzero(ok & (np.abs(n)[np.arange(len(n)), eje] > 0.9999) & (ar > 0.002) & (np.ptp(V, axis=1)[np.arange(len(n)), eje] < 3e-4))[0]             # sólo caras a escuadra: las paredes y los pisos
    pend, pool = [], []
    def gris_en(z, p):
        v = np.zeros(len(z))
        for k in np.unique(z): m = z == k; v[m] = gris[k][p[m, 1], p[m, 0]]
        return v
    def anotar(e, bi, si, pos, q, mapa, a, b, lee):
        neg = lee(bi) < 0.6 * lee(si); bi, si = bi[neg], si[neg]; H1 = np.ones((len(bi), 1))
        for ou in range(SUB):
            for ov in range(SUB):
                off = np.array([(ou + 0.5) / SUB - 0.5, (ov + 0.5) / SUB - 0.5]) * PASO
                dst = np.einsum("ij,ijk->ik", np.concatenate([pos[bi, :2] + off, H1], 1), mapa[q[bi]]); fue = np.einsum("ij,ijk->ik", np.concatenate([pos[si, :2] + off, H1], 1), mapa[q[si]])
                escribir.append((cual[q[bi]], pix(cual[q[bi]], dst), cual[q[si]], pix(cual[q[si]], fue)))
    def ficha(e, sg, i, pos, h, q, mapa, a, b):
        """x, y, z, zona, uv del centro, cambio de uv por metro de costado y hacia arriba"""
        F = np.zeros((len(i), 10)); F[:, a] = pos[i, 0]; F[:, b] = pos[i, 1]; F[:, e] = h[i]; F[:, 3] = cual[q[i]]; F[:, 4:6] = np.einsum("ij,ijk->ik", np.concatenate([pos[i, :2], np.ones((len(i), 1))], 1), mapa[q[i]])
        c, r = (0, 1) if b == 1 else (1, 0); F[:, 6:8] = mapa[q[i]][:, c]; F[:, 8:10] = mapa[q[i]][:, r]; return F
    for e in range(3):
        a, b = [k for k in range(3) if k != e]
        for sg in (-1, 1):
            T = cand[(eje[cand] == e) & (np.sign(n[cand, e]) == sg)]; ci, cj, cq = [], [], []
            for t in T:
                r = _celdas(V[t][:, [a, b]])
                if r is not None and len(r[0]): ci.append(r[0]); cj.append(r[1]); cq.append(np.full(len(r[0]), t))
            if not ci: continue
            I, J, q = map(np.concatenate, (ci, cj, cq)); h = V[q, :, e].mean(1); c = (I.astype(np.int64) + 20000) * 40000 + J + 20000; o = np.lexsort((h, c)); I, J, q, h, c = I[o], J[o], q[o], h[o], c[o]
            j = np.nonzero((c[1:] == c[:-1]) & (np.abs(h[1:] - h[:-1]) < TOL) & (q[1:] != q[:-1]))[0]
            A, B = q[j], q[j + 1]; mismo = np.zeros(len(j), bool)
            for i, (x, y) in enumerate(zip(A, B)):                                 # dos triángulos que sólo se tocan en un borde no están encimados
                mismo[i] = _vecinos(V[x][:, [a, b]], V[y][:, [a, b]])
            j, A, B = j[~mismo], A[~mismo], B[~mismo]; X, Y = (I + 0.5) * PASO, (J + 0.5) * PASO; tapada = np.zeros(len(q), bool); tapada[j] = True
            If = I.astype(float)
            for (c0, a0, a1, b0, b1) in plano.get((e, sg), ()): i0, i1 = np.searchsorted(If, [a0 / PASO - 1, a1 / PASO + 1]); r = slice(i0, i1); tapada[r] |= (np.abs(h[r] - c0) < TOL) & (X[r] > a0) & (X[r] < a1) & (Y[r] > b0) & (Y[r] < b1)
            if not tapada.any(): continue
            m2 += len(j) * PASO * PASO; peor = np.where(luz[A] < negra * luz[B], A, np.where(luz[B] < negra * luz[A], B, np.where(ar[A] < ar[B], A, B))); hundir[np.isin(cara, np.unique(cara[peor]))] = True
            # relleno: celdas a la vista, a una celda o menos del conflicto, con la sana más cercana del mismo plano; en las paredes se busca primero de costado (el zócalo pintado se copia del zócalo)
            M = np.concatenate([V[T][:, :, [a, b]], np.ones((len(T), 3, 1))], 2); mapa = np.zeros((len(V), 3, 2)); mapa[T] = np.linalg.solve(M, UV[T]); pos = np.stack([X, Y, h * 50], 1)
            lee = lambda i: gris_en(cual[q[i]], pix(cual[q[i]], np.einsum("ij,ijk->ik", np.concatenate([pos[i, :2], np.ones((len(i), 1))], 1), mapa[q[i]])))
            doble = np.zeros(len(q), bool); doble[j] = doble[j + 1] = True; solo = np.nonzero(hundir[q] & ~doble)[0]; tapada[solo[lee(solo) <= NEGRO]] = True; vis = ~(hundir[q] & doble)
            if not tapada.any(): continue
            d, _ = cKDTree(pos[tapada]).query(pos, distance_upper_bound=PASO * 1.5); mala = vis & np.isfinite(d); sana = vis & ~np.isfinite(d)
            if not mala.any() or not sana.any(): continue
            bi = np.nonzero(mala)[0]; ss = np.nonzero(sana)[0]
            esc = [1.0, 1.0, 1.0] if e == 1 else ([1.0, 4.0, 1.0] if b == 1 else [4.0, 1.0, 1.0]); ds, cerca = cKDTree(pos[ss] * esc).query(pos[bi] * esc, distance_upper_bound=LEJOS); m = np.isfinite(ds)
            anotar(e, bi[m], ss[cerca[m]], pos, q, mapa, a, b, lee)
            if e != 1:                                                  # en este plano no hay de dónde: queda para después (la cara de la vuelta de la esquina, a la misma altura)
                pend.append(ficha(e, sg, bi[~m], pos, h, q, mapa, a, b)); pool.append(ficha(e, sg, ss, pos, h, q, mapa, a, b))
    if pend and sum(len(x) for x in pend):
        P, Q = np.concatenate(pend), np.concatenate(pool); esc = [1.0, 4.0, 1.0]; ds, cerca = cKDTree(Q[:, :3] * esc).query(P[:, :3] * esc, distance_upper_bound=LEJOS); m = np.isfinite(ds); P, Q = P[m], Q[cerca[m]]
        val = lambda F: gris_en(F[:, 3].astype(int), pix(F[:, 3].astype(int), F[:, 4:6])); neg = val(P) < 0.6 * val(Q); P, Q = P[neg], Q[neg]
        for ou in range(SUB):
            for ov in range(SUB):
                o_, v_ = ((ou + 0.5) / SUB - 0.5) * PASO, ((ov + 0.5) / SUB - 0.5) * PASO; f = lambda F: (F[:, 3].astype(int), pix(F[:, 3].astype(int), F[:, 4:6] + F[:, 6:8] * o_ + F[:, 8:10] * v_)); escribir.append((*f(P), *f(Q)))
    if escribir:
        kd, pd, ks, ps = (np.concatenate([x[i] for x in escribir]) for i in range(4)); col = np.zeros((len(kd), 3), np.uint8)
        for k in np.unique(ks): s = ks == k; col[s] = zonas[ids[k]][2][ps[s, 1], ps[s, 0]]
        for k in np.unique(kd): s = kd == k; zonas[ids[k]][2][pd[s, 1], pd[s, 0]] = col[s]; cuenta[k] = len(np.unique(pd[s, 1].astype(np.int64) * 100000 + pd[s, 0]))
    V[hundir] -= (n[hundir] * HUNDE)[:, None, :]
    _solapar(V, n, ok & (np.abs(n)[np.arange(len(n)), eje] > 0.9999), eje, cara, hundir)
    cuenta = cuenta + _franjas(V, UV, cual, zonas, ids, cajas)
    return {z: V[cual == k].reshape(-1, 3) for k, z in enumerate(ids)}, int(hundir.sum()), m2, {z: int(cuenta[k]) for k, z in enumerate(ids)}
