"""Oclusión por vértice del guante en reposo (rayos cortos contra la propia mano y la manga): entre los dedos y debajo de la manga queda oscuro.
  blender -b --python oclusion.py -- <carpeta de crear_brazos>"""
import sys, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
S = sys.argv[sys.argv.index("--") + 1]
G = np.load(S + "/uv_guante.npz"); m = np.load(S + "/uv_manga.npz")
V, F, N = G["V"], G["F"], G["N"]
T = BVHTree.FromPolygons([tuple(p) for p in np.r_[V, m["V"]]], [tuple(int(i) for i in f) for f in np.r_[F, m["F"] + len(V)]])
rng = np.random.default_rng(1); d = rng.normal(size=(40, 3)); d /= np.linalg.norm(d, axis=1, keepdims=True)
o = np.ones(len(V)); LAR = 0.03
for i, (p, n) in enumerate(zip(V, N)):
    s = 0; w = 0
    for r in d:
        c = r @ n
        if c < 0: r, c = -r, -c
        if c < 0.1: continue
        h = T.ray_cast(Vector(p + n * 0.0008), Vector(r), LAR); w += c
        if h[0] is not None: s += c * (1 - h[3] / LAR)
    o[i] = 1 - 0.85 * s / w
np.save(S + "/oclusion.npy", o); print("oclusión", o.min(), o.mean())
