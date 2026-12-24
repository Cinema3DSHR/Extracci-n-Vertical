"""Arma data/agarres_1p.json con lo resuelto: python3 juntar.py <carpeta con <arma>.json de resolver_agarre> <objetos.json de resolver_objetos> <carpeta de exportar_armas>
Por arma: r (mano que dispara), r_gatillo (índice en el gatillo), l (mano de apoyo, en el espejo), m (mano en el cargador, en el espejo) «ajuste» (postura a mano, posturas.json)
y «tapa»: medida del cargador donde entra al brocal [x, z, medio ancho, medio largo, y] para dibujar la punta que el modelo no trae."""
import json, sys, glob, os
import numpy as np
A = os.path.dirname(os.path.abspath(__file__)); out = {}
lim = lambda q: {"xf": q["xf"], "d": q["d"]}
for f in sorted(glob.glob(sys.argv[1] + "/*.json")):
    for id, v in json.load(open(f)).items(): out[id] = {"r": lim(v["r"]), "r_gatillo": v["r_gatillo"], "l": lim(v["l"])}
for id, v in json.load(open(sys.argv[2])).items(): out.setdefault(id, {})["m"] = lim(v["m"])
ag = json.load(open(A + "/../../data/agarres.json"))
for id, v in out.items():
    m = ag.get(id, {}).get("mag")
    if not m: continue
    T = np.fromfile("%s/%s.bin" % (sys.argv[3], id), np.float32).reshape(-1, 3, 3); c, h = m["c"], m["h"]; y = c[1] + h[1] - 0.008; q = []
    for a, b in ((0, 1), (1, 2), (2, 0)):
        P, Q = T[:, a], T[:, b]; k = (P[:, 1] - y) * (Q[:, 1] - y) < 0; P, Q = P[k], Q[k]; q.append(P + (Q - P) * ((y - P[:, 1]) / (Q[:, 1] - P[:, 1]))[:, None])
    q = np.concatenate(q); q = q[(abs(q[:, 2] - c[2]) < h[2]) & (abs(q[:, 0]) < 0.03)]
    if len(q) < 4: continue
    x0, x1, z0, z1 = q[:, 0].min(), q[:, 0].max(), q[:, 2].min(), q[:, 2].max(); v["tapa"] = [round(float(w), 4) for w in ((x0 + x1) / 2, (z0 + z1) / 2, (x1 - x0) / 2, (z1 - z0) / 2, c[1] + h[1])]
# «ojo»: a qué distancia detrás de la mira va el ojo al apuntar. Lo normal, o más atrás si ahí quedaría a menos de 6 cm de cualquier parte del arma.
def cerca(T, p):
    a, b, c = T[:, 0], T[:, 1], T[:, 2]; k = np.random.default_rng(1).dirichlet((1, 1, 1), 60)
    q = np.concatenate([a[:, None] * k[None, :, :1] + b[:, None] * k[None, :, 1:2] + c[:, None] * k[None, :, 2:], T], 1).reshape(-1, 3)
    return np.sqrt(((q - p) ** 2).sum(1).min())
for id, w in json.load(open(sys.argv[3] + "/armas.json")).items():
    T = np.fromfile("%s/%s.bin" % (sys.argv[3], id), np.float32).reshape(-1, 3, 3); m = np.array(w["sight"]); T = T[(np.abs(T - m).max(2) < 0.7).any(1)]
    d = 0.33 if w["pistola"] or w["clase"] == "pistol" else float(np.clip(T[:, :, 2].max() - 0.055 - m[2], 0.15, 0.30))
    while d < 0.62 and cerca(T, m + [0, 0, d]) < 0.060: d += 0.01
    out[id]["ojo"] = round(d, 3)
aj = A + "/posturas.json"
for id, v in (json.load(open(aj)) if os.path.exists(aj) else {}).items():
    if id in out: out[id]["ajuste"] = v
s = json.dumps(out, separators=(",", ":"), ensure_ascii=False); s = s.replace('},"', '},\n"')
open(A + "/../../data/agarres_1p.json", "w").write(s); print(len(out), "entradas", len(s) // 1024, "KB")
