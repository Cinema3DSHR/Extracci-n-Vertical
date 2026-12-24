"""Saca de la malla humana libre de MakeHuman (CC0: base.obj, default.mhskel, default_weights.mhw y dos «targets» de hombre joven) SÓLO el brazo
derecho, con sus pesos por hueso y las articulaciones, y lo guarda en brazo_base.npz (lo que usa crear_brazos.py).
  python3 -I extraer_base.py <carpeta con los archivos de MakeHuman> brazo_base.npz
Espacio de salida (metros): el de MakeHuman (+Y arriba, +Z adelante; la derecha del cuerpo es −X)."""
import json, sys
import numpy as np
src, out = sys.argv[1], sys.argv[2]
V, F, FU, UV, g = [], [], [], [], None
for l in open(src + "/base.obj"):
    p = l.split()
    if l.startswith("v "):
        V.append([float(x) for x in p[1:4]])
    elif l.startswith("vt "):
        UV.append([float(x) for x in p[1:3]])
    elif l.startswith("g "):
        g = p[1]
    elif l.startswith("f ") and g == "body":
        q = [x.split("/") for x in p[1:]]
        F.append([int(x[0]) - 1 for x in q])
V = np.array(V)
for t, k in (("caucasian-male-young", 1.0), ("universal-male-young-maxmuscle-averageweight", 0.55)):
    for l in open(src + "/" + t + ".target"):
        if l[:1].isdigit():
            i, x, y, z = l.split()
            V[int(i)] += k * np.array([float(x), float(y), float(z)])
W = json.load(open(src + "/default_weights.mhw"))["weights"]
sk = json.load(open(src + "/default.mhskel"))
HUESOS = ["upperarm01", "upperarm02", "lowerarm01", "lowerarm02", "wrist", "metacarpal1", "metacarpal2", "metacarpal3", "metacarpal4"] + \
    ["finger%d-%d" % (d, f) for d in range(1, 6) for f in (1, 2, 3)]
P = np.zeros((len(V), len(HUESOS)), np.float32)
for h, n in enumerate(HUESOS):
    for i, x in W[n + ".R"]:
        P[i, h] = x
suma = P.sum(1)
ok = suma > 0.35
caras = [f for f in F if all(ok[i] for i in f)]
usados = sorted({i for f in caras for i in f})
mapa = {v: k for k, v in enumerate(usados)}
P = P[usados]; P /= P.sum(1, keepdims=True)
J = {}
for n in HUESOS:
    b = sk["bones"][n + ".R"]
    J[n] = [V[sk["joints"][b["head"]]].mean(0) * 0.1, V[sk["joints"][b["tail"]]].mean(0) * 0.1]
np.savez_compressed(out, V=(V[usados] * 0.1).astype(np.float32), F=np.array([[mapa[i] for i in (f if len(f) == 4 else f + [f[-1]])] for f in caras], np.int32), P=P,
    huesos=np.array(HUESOS), J=np.array([J[n] for n in HUESOS], np.float32))
print("vértices", len(usados), "caras", len(caras), "alto del cuerpo", (V[:13380, 1].max() - V[:13380, 1].min()) * 0.1)
a = J["wrist"][0]; print("muñeca → punta del mayor", np.linalg.norm(J["finger3-3"][1] - a), "antebrazo", np.linalg.norm(J["wrist"][0] - J["lowerarm01"][0]), "brazo", np.linalg.norm(J["lowerarm01"][0] - J["upperarm01"][0]))
for n in HUESOS: print(n, np.round(J[n][0], 3), np.round(J[n][1], 3))
