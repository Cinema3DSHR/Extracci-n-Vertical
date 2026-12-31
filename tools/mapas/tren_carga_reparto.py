#!/usr/bin/env python3
"""El TREN DE CARGA al horno: el de 8 vagones (cada tipo una sola vez), repartido en pedazos parejos entre las 60 máquinas.
Lo que se repite igual en varios vagones (techo, mamparas, costillas, fuelle, tubos) se hornea en UNO solo (REF) y comparte su lugar en la imagen del juego.
Escribe Cinema3DSHR/prerender/mapas/datos/tren_carga{,_nav}.json y assets/mapas/tren_carga/liviano.json (caras mínimas; «com»: número de cara compartida).
Uso: python3 tools/mapas/tren_carga_reparto.py   (después: hornear.py … revisar, para ver que los pedazos salgan parejos)"""
import json, os, subprocess, sys
import numpy as np
import tren_carga as T
AQUI = os.path.dirname(os.path.abspath(__file__)); D = os.path.join(AQUI, "../../../Cinema3DSHR/prerender/mapas/datos"); A = os.path.join(T.RAIZ, "assets/mapas/tren_carga")
P, REF = T.PASO, 3                                                    # vagón de referencia: el depósito (tiene los dos portales y el fuelle)
def propia(f, X0):
    """El piso lleva la sombra de la carga, la pared su número y su matafuego, y la mampara del este el nombre: eso no se comparte."""
    x = [q[0] for q in f["p"]]; y = [q[1] for q in f["p"]]; z = [q[2] for q in f["p"]]
    return f["n"] in ("piso", "pared") and max(x) - min(x) > 3.0 or f["n"] == "mampara" and min(z) < 0 < max(z) and max(y) > 3.0 and max(x) - min(x) < 1e-3 and abs((x[0] - X0) % P - 17.518) < 0.01
def descubierta(f, Z):
    """Cuántos puntos de la cara quedan fuera de los pedazos que se hornean."""
    p = np.array(f["p"], float); nn = np.cross(p[1] - p[0], p[2] - p[0]); nn /= np.linalg.norm(nn); c = p.mean(0); n = 0
    for q in [c] + [c + (w - c) * 0.97 for w in p]: q = q + nn * 0.02; n += not any(z["rect"][0] <= q[0] < z["rect"][2] and z["rect"][1] <= q[2] < z["rect"][3] and z["y0"] <= q[1] < z["y1"] for z in Z)
    return n
def compartir(L, X0, Z):
    K = {}
    for f in L:
        v = int((np.mean([q[0] for q in f["p"]]) - X0) // P); f["v"] = v
        if not propia(f, X0): K.setdefault((f["n"], tuple((round(q[0] - X0 - P * v + 1e-5, 3), round(q[1] + 1e-5, 3), round(q[2] + 1e-5, 3)) for q in f["p"])), []).append(f)
    n = 0
    for g in K.values():
        if len(g) > 1:
            g.sort(key=lambda f: (descubierta(f, Z), f["v"] != REF, f["v"])); n += 1; g[0]["ref"] = 1
            for f in g: f["com"] = n                                  # la primera de cada número es la que se hornea
    return n
def zonas(X0, N):
    Z = []
    def z(n, x0, x1, z0, z1, y0, y1): Z.append({"id": "z%03d" % len(Z), "rect": [round(X0 + x0, 3), z0, round(X0 + x1, 3), z1], "y0": y0, "y1": y1, "y": 0.0, "ppm": 100, "n": n})
    for v in range(N):
        x = v * P; fin = T.CAJA if v < N - 1 else T.FRENTE + 0.3; n = "v%d" % v; ini = -0.3 if v == 0 else 0.0
        X = [ini, 4.4, 8.8, 13.2, fin]
        for a, b in zip(X, X[1:]):
            for z0, z1 in ((-6.4, -3.75), (-3.75, 0.0), (0.0, 3.75), (3.75, 6.4)): z(n, x + a, x + b, z0, z1, -0.6, 4.80)
        if v in (REF, N - 1) or v == 0:                                # techo entero
            for a, b in ((ini, 8.8), (8.8, fin)):
                for z0, z1 in ((-6.4, 0.0), (0.0, 6.4)): z(n, x + a, x + b, z0, z1, 4.80, 7.2)
        else: z(n, x, x + fin, -5.3, 5.3, 4.80, 5.5)                  # sólo la grúa y lo que cuelga
        if v == 6: z(n, x + 6.3, x + 8.4, -0.4, 0.4, 5.5, 6.35)       # los caños de la turbina llegan al techo
        if v == REF:
            for z0, z1 in ((-6.6, -2.0), (-2.0, 2.0), (2.0, 6.6)): z("fuelle", x + T.CAJA, x + P, z0, z1, -0.6, 4.80)
            z("fuelle", x + T.CAJA, x + P, -6.6, 6.6, 4.80, 7.2)
    return Z
def main():
    M = T.armar(T.LARGOS[8]); L = T.L; X0 = M.extra["x0"]; Z = zonas(X0, 8); n = compartir(L, X0, Z); M.zonas_fijas = Z; M.extra["solo_zonas"] = True; os.makedirs(A, exist_ok=True)
    falta = {}
    for f in L:                                                        # cada cara mínima que va a la imagen tiene que tener su pedazo horneado
        if ("com" not in f or f.get("ref")) and descubierta(f, Z): falta[f["n"], f["v"]] = falta.get((f["n"], f["v"]), 0) + descubierta(f, Z)
    print("compartidas: %d · zonas: %d · puntos sin horno: %s" % (n, len(Z), falta or "ninguno")); json.dump(L, open(A + "/liviano.json", "w"), separators=(",", ":"))
    M.guardar("mapa_horno.json"); subprocess.run([sys.executable, AQUI + "/validar.py", A + "/mapa_horno.json", "--nav"], stdout=open("/tmp/val_tren_carga.txt", "w")); print(open("/tmp/val_tren_carga.txt").read().strip().splitlines()[-1])
    os.replace(A + "/mapa_horno.json", D + "/tren_carga.json"); os.replace(A + "/nav_horno.json", D + "/tren_carga_nav.json")
if __name__ == "__main__": main()
