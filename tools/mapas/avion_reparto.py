#!/usr/bin/env python3
"""El AVIÓN repartido en 54 zonas de horneado (una máquina cada una; con las 6 fotos son 60). Reescribe sólo Cinema3DSHR/prerender/mapas/datos/avion.json;
el juego sigue con sus 6 sectores (assets/mapas/avion/mapa.json): avion_liviano.py junta todo en un atlas por sector. Correr después de enviar.sh avion."""
import json, os
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../Cinema3DSHR/prerender/mapas/datos/avion.json"); S = json.load(open(D)); Z = []
def tajo(n, x0, x1, nx, zs, y0, y1, y):
    for i in range(nx):
        for z0, z1 in zip(zs, zs[1:]): Z.append({"id": "z%02d" % len(Z), "rect": [round(x0 + (x1 - x0) * i / nx, 3), z0, round(x0 + (x1 - x0) * (i + 1) / nx, 3), z1], "y0": y0, "y1": y1, "y": y, "ppm": 100, "n": n})
tajo("Rampa", -33.2, -23.0, 2, (-9.8, 0.0, 9.8), -2.2, 7.2, -1.8)
tajo("Bodega", -23.0, 23.0, 12, (-9.8, -4.6, 0.0, 4.6, 9.8), -0.6, 7.2, 0.0)
tajo("Cabina", 23.0, 32.3, 2, (-9.8, 9.8), -0.6, 7.2, 0.0)
S["zonas"] = Z; json.dump(S, open(D, "w"), ensure_ascii=False, separators=(",", ":")); print(len(Z), "zonas")
