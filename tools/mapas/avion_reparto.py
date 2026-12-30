#!/usr/bin/env python3
"""El AVIÓN repartido en zonas de horneado parejas (unos 100 m² como mucho: la tanda 42 esperó dos horas por un solo pedazo de 376). Reescribe sólo Cinema3DSHR/prerender/mapas/datos/avion.json;
el juego sigue con sus 6 sectores (assets/mapas/avion/mapa.json): avion_liviano.py junta todo en un atlas por sector. Correr después de enviar.sh avion."""
import json, os
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../Cinema3DSHR/prerender/mapas/datos/avion.json"); S = json.load(open(D)); Z = []
def tajo(n, x0, x1, nx, zs, y0, y1, y):
    for i in range(nx):
        for z0, z1 in zip(zs, zs[1:]): Z.append({"id": "z%02d" % len(Z), "rect": [round(x0 + (x1 - x0) * i / nx, 3), z0, round(x0 + (x1 - x0) * (i + 1) / nx, 3), z1], "y0": y0, "y1": y1, "y": y, "ppm": 100, "n": n})
tajo("Rampa", -33.2, -28.1, 2, (-9.8, 0.0, 9.8), -2.2, 7.2, -1.8)
tajo("Rampa", -28.1, -23.0, 3, (-9.8, -4.9, 0.0, 2.45, 4.9, 7.35, 9.8), -2.2, 7.2, -1.8)
tajo("Bodega", -23.0, 23.0, 14, (-9.8, -4.6, 0.0, 4.6, 9.8), -0.6, 7.2, 0.0)
tajo("Cabina", 23.0, 32.3, 4, (-9.8, 0.0, 9.8), -0.6, 7.2, 0.0)
# el piso de la rampa viene de una sola pieza (172 m²: iba entero a una máquina): en paneles, con la misma superficie
p = next(q for q in S["partes"] if q["s"] == "malla" and q["tag"] == "escalon" and q["m"] == "avion_piso"); i = S["partes"].index(p); x0, x1 = p["v"][0][0], p["v"][2][0]; a, b = p["v"][0][2], p["v"][1][2]; ya, yb = p["v"][0][1], p["v"][2][1]; N = []
for u in range(4):
    for w in range(6):
        X = [x0 + (x1 - x0) * k / 4 for k in (u, u + 1)]; ZZ = [a + (b - a) * k / 6 for k in (w, w + 1)]; Y = [ya + (yb - ya) * k / 4 for k in (u, u + 1)]
        v = [[X[0], Y[0], ZZ[0]], [X[0], Y[0], ZZ[1]], [X[1], Y[1], ZZ[1]], [X[1], Y[1], ZZ[0]]]; N.append(dict(p, v=[[round(c, 4) for c in q] for q in v], f=[[0, 1, 2, 3]]))
S["partes"][i:i + 1] = N
S["zonas"] = Z; json.dump(S, open(D, "w"), ensure_ascii=False, separators=(",", ":")); print(len(Z), "zonas")
