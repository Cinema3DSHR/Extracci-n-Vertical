#!/usr/bin/env python3
"""alcance.py [módulo…] — desde qué ambientes se ve cada pieza horneada de MERIDIANO (lo usa systems/torre/torre_visibles.gd). Se anota en h/indice.json:
  «amb»: los ambientes que tienen al frente alguna parte de sus caras (un caño de 20 m pasa por tres andenes; el color del vértice guarda uno solo).
  «fuera»: [x, y, z] de las caras que quedan en el espesor de la pared entre dos sectores: el marco que se ve alrededor de una puerta cerrada, desde el sector vecino.
preparar_torre.py lo llama al terminar cada módulo; sin argumentos, todos los que estén horneados."""
import glob, gzip, json, os, struct, sys
import numpy as np
RAIZ = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "assets", "mapas", "nightfall")

def leer(f, cortes):
    raw = gzip.open(f).read(); o = 0; r = []
    for n in cortes:
        t, k = struct.unpack("<II", raw[o:o + 8]); w = {35: 2, 36: 3, 37: 4}[t]; r.append(np.frombuffer(raw[o + 8:o + 8 + k * w * 4], "<f4").reshape(-1, w)); o += n
    return r

def modulo(mod, raiz=RAIZ):
    d = os.path.join(raiz, mod); fi = os.path.join(d, "h", "indice.json"); idx = json.load(open(fi)); A = json.load(open(os.path.join(RAIZ, mod, "modulo.json")))["ambientes"]
    R = np.array([a["rect"] for a in A], float); Y = np.array([a["y"] for a in A], float); T = Y + np.array([a.get("alto", 3.0) for a in A], float); mas = 0
    def dentro(P):                                                              # puntos → [punto, ambiente]
        return (P[:, None, 0] > R[None, :, 0]) & (P[:, None, 0] < R[None, :, 2]) & (P[:, None, 2] > R[None, :, 1]) & (P[:, None, 2] < R[None, :, 3]) & (P[:, None, 1] > Y[None] - 0.6) & (P[:, None, 1] < T[None] + 0.4)
    for zid, z in idx.items():
        if zid == "tonos": continue
        r = leer(os.path.join(d, "h", zid + ".bin"), z["cortes"]); V = r[0].reshape(-1, 3, 3).astype(float); S = set(np.unique((r[2][:, 0] * 255 + 0.5).astype(int) & 31).tolist()) if len(r) > 2 else set(); antes = len(S)
        n = np.cross(V[:, 1] - V[:, 0], V[:, 2] - V[:, 0]); n /= np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]
        L = np.linalg.norm(V - np.roll(V, 1, axis=1), axis=2).max(1)
        for k in range(2, 21):                                                  # una muestra cada 1,2 m, un poco despegada de la cara
            q = (np.ceil(L / 1.2).astype(int).clip(1, 20) == k); 
            if not q.any(): continue
            B = np.array([(i, j, k - i - j) for i in range(k + 1) for j in range(k + 1 - i)], float) / k * 0.94 + 0.02
            P = (np.einsum("ab,tbc->tac", B, V[q]) + n[q][:, None] * 0.10).reshape(-1, 3); S |= set(np.nonzero(dentro(P).any(0))[0].tolist())
        c = V.mean(1) + n * 0.02; f = c[~((c[:, None, 0] > R[None, :, 0] - 0.02) & (c[:, None, 0] < R[None, :, 2] + 0.02) & (c[:, None, 2] > R[None, :, 1] - 0.02) & (c[:, None, 2] < R[None, :, 3] + 0.02)).any(1)]
        z["amb"] = sorted(S); z["fuera"] = sorted({tuple(round(float(x) * 2) / 2 for x in p) for p in f}); mas += len(S) - antes
        if not z["fuera"]: z.pop("fuera")
    json.dump(idx, open(fi, "w"), separators=(",", ":"), ensure_ascii=False); return mas, sum(len(z.get("fuera", [])) for z in idx.values() if isinstance(z, dict))

if __name__ == "__main__":
    for m in sys.argv[1:] or sorted(os.path.basename(os.path.dirname(os.path.dirname(f))) for f in glob.glob(os.path.join(RAIZ, "*", "h", "indice.json"))):
        if os.path.exists(os.path.join(RAIZ, m, "modulo.json")): print("%-18s +%d ambientes · %d puntos de marco" % ((m,) + modulo(m)))
