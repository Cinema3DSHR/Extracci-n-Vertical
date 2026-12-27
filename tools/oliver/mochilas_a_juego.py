"""La malla horneada (.npz de hornear.py) → números sueltos que lee mochilas.gd.   blender -b --factory-startup -P mochilas_a_juego.py -- <carpeta horneada>
Le suma la sombra propia (rayos contra la misma pieza) y la segunda UV: las manchas del camuflaje, a 50 cm el cuadro, según para dónde mira cada cara."""
import sys, os, json, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
D = sys.argv[sys.argv.index("--") + 1]; AQUI = os.path.dirname(os.path.abspath(__file__))
FILA = {"pintura": 17, "goma": 3, "tela": 17, "cinta": 13, "felpa": 18, "malla": 18, "plast": 19, "polimero": 20, "metal": 2, "blanco": 23}          # filas de la tabla de materiales de Nexus (de a dos: color y desgaste)
LAM = json.load(open(AQUI + "/colores.json"))["laminas"]
K = 48; g = np.arange(K) + .5; ph = np.arccos(1 - 2 * g / K); th = np.pi * (1 + 5 ** .5) * g; DIR = np.stack([np.cos(th) * np.sin(ph), np.sin(th) * np.sin(ph), np.cos(ph)], 1)
DE = {"mo_asalto": "mochilas_a", "mo_travesia": "mochilas_b", "mo_recta": "mochilas_c", "mo_portafusil": "mochilas_d", "mo_carguera": "mochilas_e"}
for q in sorted(f[:-4] for f in os.listdir(D) if f.endswith(".npz")):
    l = DE.get(q, q)
    Z = np.load(D + "/%s.npz" % q); V, N, U = (Z[k].astype(float) for k in "VNU"); T = V.reshape(-1, 3, 3); fn = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-12)
    c = [k.split("_")[0] for k in Z["clase"].tolist()]; falta = set(c) - set(FILA); assert not falta, falta
    e = np.repeat(np.argmax(np.abs(fn), 1), 3); U2 = np.stack([np.where(e == 0, V[:, 1], V[:, 0]), np.where(e == 2, V[:, 1], V[:, 2])], 1) / .50
    fi = np.repeat([FILA[k] for k in c], 3); _, a, b = np.unique(np.c_[np.round(V * 1e5), np.round(N * 200), np.round(U * 1e5), np.round(U2 * 1e4), fi].astype(int), axis=0, return_index=True, return_inverse=True); F = b.ravel().reshape(-1, 3); F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]; V, N, U, U2, fi = V[a], N[a], U[a], U2[a], fi[a]
    A = BVHTree.FromPolygons(V.tolist(), F.tolist(), all_triangles=True); s = np.empty(len(V))
    for i in range(len(V)):
        co = DIR @ N[i]; o = Vector(V[i] + N[i] * .006); r = w = 0.0
        for k in np.flatnonzero(co > .08): h = A.ray_cast(o, Vector(DIR[k]), .9)[3]; w += co[k]; r += co[k] * (1.0 if h is None else (h / .9) ** 1.5 * .8)
        s[i] = r / max(w, 1e-6)
    gd = lambda x: np.stack([x[:, 0], x[:, 2], -x[:, 1]], 1)
    C = np.c_[s, np.full(len(V), LAM.index(l) / 255), fi / 255, np.zeros(len(V))]
    with open(D + "/%s.bin" % q, "wb") as f:
        f.write(np.array([len(V), len(F)], "<i4").tobytes())
        for x in (gd(V), gd(N), U * [1, -1] + [0, 1], U2, C): f.write(x.astype("<f4").tobytes())
        f.write(F[:, ::-1].astype("<i4").tobytes())
    print("MOCHILA", q, len(V), "puntos", len(F), "triángulos", "sombra %.2f" % s.mean(), sorted(set(c)), flush=True)
