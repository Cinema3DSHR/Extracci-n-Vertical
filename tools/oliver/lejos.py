"""VERSIONES PARA LEJOS del operador y sus piezas, sin perder partes (dueño 27/12/2026). El reductor del motor borraba lo chico: gorras rotas y, bien lejos, sin cabeza
ni manos. Acá se JUNTAN puntos (nunca se borra una parte suelta) y sólo se usan puntos que ya existen: el resultado son listas de triángulos sobre la misma malla.
  Hay que repetirlo si cambia una pieza (tools/oliver/traer.gd).
  1) godot --headless --path . tools/oliver/lejos.tscn -- saca <carpeta>      2) python3 -I tools/oliver/lejos.py <carpeta>
  3) godot --headless --path . tools/oliver/lejos.tscn -- junta <carpeta>     → assets/piezas/lejos.res y assets/piezas/puesto.res"""
import sys, json, heapq, glob, os
from multiprocessing import Pool
import numpy as np
NIVEL = [0.45, 0.20, 0.10]
PISO = [0.94, 0.85, 0.85]                                      # superficie que tiene que quedar: si no se llega al número, se frena acá

def reduce(f):
    d = json.load(open(f)); V = np.array(d["v"], float).reshape(-1, 3); T = np.array(d["i"], int).reshape(-1, 3).tolist()
    UV = np.array(d["uv"], float).reshape(-1, 2); C = [tuple(c) for c in np.round(np.array(d["c"]).reshape(-1, 4)[:, 1:] * 255).astype(int).tolist()]
    llave = {}; P = [llave.setdefault(tuple(k), len(llave)) for k in np.round(V * 20000).astype(int).tolist()]
    n = len(llave); X = np.zeros((n, 3)); X[P] = V
    de = [set() for _ in range(n)]; Q = np.zeros((n, 4, 4)); bordes = {}
    vivos = []
    for t, tr in enumerate(T):
        a, b, c = (P[k] for k in tr)
        if a == b or b == c or a == c: vivos.append(False); continue
        vivos.append(True); [de[k].add(t) for k in (a, b, c)]
        N = np.cross(X[b] - X[a], X[c] - X[a]); L = np.linalg.norm(N)
        if L > 1e-12:
            N /= L; p = np.append(N, -N @ X[a]); K = np.outer(p, p) * L * 0.5
            for k in (a, b, c): Q[k] += K
        for i, j in ((a, b), (b, c), (c, a)): bordes.setdefault((min(i, j), max(i, j)), []).append((t, N))
    for (i, j), l in bordes.items():
        if len(l) == 1:                                        # borde abierto (visera, solapa): que no se achique
            e = X[j] - X[i]; m = np.cross(e, l[0][1]); L = np.linalg.norm(m)
            if L > 1e-12:
                m /= L; p = np.append(m, -m @ X[i]); K = np.outer(p, p) * (e @ e) * 3.0; Q[i] += K; Q[j] += K
    ver = [0] * n; heap = []
    vec = lambda p: {P[k] for t in de[p] for k in T[t]} - {p}
    def costo(p, q):
        h = np.append(X[q], 1.0); e = X[q] - X[p]
        return float(h @ (Q[p] + Q[q]) @ h) + 1e-7 * float(e @ e)
    def poner(p, q): heapq.heappush(heap, (costo(p, q), p, q, ver[p], ver[q]))
    for (i, j) in bordes: poner(i, j); poner(j, i)
    holgura = [0.04]                                            # cuánto puede correrse el dibujo de la tela: bien lejos no se nota
    def juntar(p, q):
        comunes = [t for t in de[p] if any(P[k] == q for k in T[t])]
        if not comunes or len(vec(p) & vec(q)) != len(comunes): return False
        queda = [t for t in de[p] if t not in comunes]
        if not queda: return False                              # se perdería una parte
        par = {}
        for t in comunes:
            a = [k for k in T[t] if P[k] == p][0]; b = [k for k in T[t] if P[k] == q][0]; par.setdefault(a, b)
        mapa = {}; dq = {k for t in de[q] for k in T[t] if P[k] == q}
        for t in queda:
            for k in T[t]:
                if P[k] == p and k not in mapa:
                    if k in par: m = par[k]
                    else:
                        m = min(dq, key=lambda w: (C[w] != C[k], abs(UV[w] - UV[k]).sum()))
                        if abs(UV[m] - UV[k]).sum() > holgura[0]: return False
                    if C[m] != C[k]: return False
                    mapa[k] = m
        for t in queda:
            v0 = [X[P[k]] for k in T[t]]; v1 = [X[q] if P[k] == p else X[P[k]] for k in T[t]]
            a = np.cross(v0[1] - v0[0], v0[2] - v0[0]); b = np.cross(v1[1] - v1[0], v1[2] - v1[0]); lb = np.linalg.norm(b)
            if lb < 1e-10 or a @ b < 0.25 * np.linalg.norm(a) * lb: return False
        for t in comunes:
            vivos[t] = False
            for k in T[t]: de[P[k]].discard(t)
        for t in queda: T[t] = [mapa.get(k, k) for k in T[t]]; de[q].add(t)
        de[p] = set(); Q[q] += Q[p]; ver[p] += 1; ver[q] += 1
        for w in vec(q): poner(w, q); poner(q, w)
        return len(comunes)
    total = sum(vivos); quedan = total; sal = []
    area = lambda: sum(np.linalg.norm(np.cross(X[P[b]] - X[P[a]], X[P[c]] - X[P[a]])) for (a, b, c), z in zip(T, vivos) if z)
    a0 = area(); info = []
    for k, piso in zip(NIVEL, PISO):
        if k == NIVEL[2]:
            holgura[0] = 0.25
            for i in range(n):
                if de[i]: [poner(i, j) for j in vec(i)]
        pasos = 0; sigue = area() > a0 * piso
        while sigue and quedan > total * k and heap:
            _, p, q, vp, vq = heapq.heappop(heap)
            if ver[p] == vp and ver[q] == vq and de[p] and de[q]:
                menos = juntar(p, q) or 0; quedan -= menos; pasos += menos > 0
                if menos and pasos % max(10, total // 50) == 0: sigue = area() > a0 * piso
        sal.append([k for t, z in zip(T, vivos) if z for k in t]); info.append("%d(%d%%, %d puntos)" % (quedan, round(100 * area() / a0), len(set(sal[-1]))))
    json.dump(sal, open(f[:-5] + ".sal", "w")); return "%s %d → %s" % (os.path.basename(f)[:-5], total, " ".join(info))

if __name__ == "__main__":
    l = sorted(glob.glob(sys.argv[1] + "/*.json"), key=os.path.getsize, reverse=True)
    with Pool(3) as po:
        for r in po.imap_unordered(reduce, l): print(r, flush=True)
