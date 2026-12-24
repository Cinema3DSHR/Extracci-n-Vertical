"""Hoja de contacto de los modelos libres (para saber cómo es y hacia dónde mira cada uno). Sólo fotos: python3 catalogo.py → datos/catalogo.json de Cinema3DSHR"""
import json, sys
from kit import Mapa, MODELOS
M = Mapa("catalogo", "Catálogo", [-20, -20, 40, 40], {"PB": 0}, 5)
ids = sorted(MODELOS, key=lambda k: (max(MODELOS[k]["t"]) > 2.2, max(MODELOS[k]["t"]) > 1.0, k)); hoja = 0; k = 0
while k < len(ids):
    g = max(MODELOS[ids[k]]["t"]); paso, nx = (1.6, 8) if g <= 1.0 else (2.9, 7) if g <= 2.2 else (9.0, 4); ox = hoja * 60; z = 0
    lote = ids[k:k + nx * 4]; M.caja(ox, 5, -0.05, 50, 0.05, 60, "hormigon_claro")
    for n, m in enumerate(lote):
        i, j = n % nx, n // nx; x = ox + (i - (nx - 1) / 2) * paso; zz = -j * paso * 1.25
        M.modelo(m, x, zz); M.pintado(m, x, zz + paso * 0.52, 0, paso * 0.9, paso * 0.12, 0, "zocalo"); M.caja(x - paso * 0.45, zz, 0, 0.04, 1.0, 0.04, "pintura_roja")
    M.foto("cat%d" % hoja, [ox, paso * 4.6, paso * 5.4], [ox, 0, -paso * 1.6], 30); hoja += 1; k += len(lote)
M.equipo("A", 0, 0, [(0, 0)]); M.extra = {"cielo": {"hdri": "kloofendal_48d_partly_cloudy_puresky", "azimut": 200}, "sol": {"az": 200, "alt": 50, "e": 3, "color": [1, 0.95, 0.88]}}
S = M.guardar(); json.dump(S, open("/home/user/Cinema3DSHR/prerender/mapas/datos/catalogo.json", "w"))
