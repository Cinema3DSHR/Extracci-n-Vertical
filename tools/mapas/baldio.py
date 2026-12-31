"""TERRENO BALDÍO (dueño 31/12/2026): lote cerrado con cerco de bloques, pastizal alto que esconde a los operadores, claros con el pasto a la cintura y pilas finas
de tablones atravesadas a las bases (su dibujo). Las caras llevan la foto del render (prerender/baldio de Cinema3DSHR, baldio_foto.py) y lo arma systems/map/mapa_armado.gd con lo que dice armado.json. Es un MAPA SUELTO (docs/MAPAS_SUELTOS.md): se publica con tools/mapas/soltar.py.
  A al oeste (x −) · B al este (x +) · todo igual girando 180° · 36 × 24 m
Uso: python3 tools/mapas/baldio.py   (traza, valida, escribe juego, nav y armado .json)  ·  python3 tools/mapas/baldio_fotos.py (texturas y roce)"""
import json, os, subprocess, sys
from kit import Mapa, RAIZ
L, A = 36.0, 24.0; X, Z = L / 2, A / 2
M = Mapa("s_baldio", "TERRENO BALDÍO", [-X - 1, -Z - 1, L + 2, A + 2], {"PB": 0.0}, 3.0, semilla=31)
M.piso(-X, -Z, X, Z, 0.0, "tierra", "Baldío")
for s in (-1, 1):
    M.caja(s * (X + 0.1), 0, 0, 0.2, 2.6, A + 0.4, "bloques", True, 0, "cerco"); M.caja(0, s * (Z + 0.1), 0, L, 2.6, 0.2, "bloques", True, 0, "cerco")
# las pilas: x, z, largo (a lo ancho del lote), alto
PILAS = [(-7.9, -5.7, 4.0, 1.9), (-7.9, 5.7, 4.0, 1.9), (0, -2.3, 2.8, 1.3), (0, -10.2, 3.6, 1.9), (-14.2, 0, 4.2, 2.1)]
for x, z, w, h in PILAS:
    for s in (1, -1): M.caja(s * x, s * z, 0, 0.6, h, w, "madera_pila", True, 0, "pila", a_proposito=True)
M.ambiente("Baldío oeste", -X, -Z, -4, Z, 0.0, 3.0, 8, ext=True, partir=(1, 1)); M.ambiente("Medio", -4, -Z, 4, Z, 0.0, 3.0, 6, ext=True, partir=(1, 1)); M.ambiente("Baldío este", 4, -Z, X, Z, 0.0, 3.0, 8, ext=True, partir=(1, 1))
P = [(16.6, 0), (16.6, -1.6), (16.6, 1.6), (15.7, -0.8), (15.7, 0.8), (17.2, -3.0), (17.2, 3.0), (17.2, -4.4)]
M.equipo("A", 90, 0, [(-x, -z) for x, z in P]); M.equipo("B", 270, 0, P)
M.objetivo("B", "El claro", -3.0, -3.6, 3.0, 3.6, 0)
for s in (-1, 1):
    M.aparicion(*[(s * 16.6, z, 0) for z in (-10.2, -7.6, -5.0, -2.4, 0, 2.4, 5.0, 7.6, 10.2)]); M.aparicion(*[(s * 13.2, z, 0) for z in (-10.4, -7, 7, 10.4)])
    M.aparicion(*[(s * 9.4, z, 0) for z in (-10.6, -5.7, 0, 5.7, 10.6)]); M.aparicion(*[(s * 4.6, z, 0) for z in (-10.4, 10.4)]); M.aparicion(*[(s * 1.6, z, 0) for z in (-10.2, 10.2)])
# CLAROS: elipses [x, z, radio x, radio z] con el pasto a la cintura; lo demás, alto. Un camino rápido por el medio, y uno que cruza cada costado
CL = [(0, 0, 4.6, 4.0), (-7.6, 0, 5.0, 1.9), (-11.6, 0.2, 2.2, 3.0), (-3.4, -7.6, 3.2, 1.8), (-11.8, 8.6, 3.0, 2.0)]
CL += [(-a, -b, c, d) for a, b, c, d in CL[1:]]
M.extra = {"centro": "B", "rutas_min": 2, "jugadores": [2, 10], "sin_cielo": True, "motor": 2, "tema": "Baldío", "lema": "Pasto más alto que vos y claros a la cintura. El que se apura se deja ver; el que se queda quieto, no.",
           "grupo": "operaciones", "lugar": "Conurbano · siesta", "patron": "Lo alto esconde, lo bajo apura: elegí por dónde cruzar."}
# CÓMO SE VE (lo lee mapa_armado.gd): la foto de cada cara; el pasto, sus claros y sus colores
ARMADO = {"cielo": "cielo",
          "pasto": {"densidad": 5.0, "alto": 1.72, "bajo": 0.80, "claros": CL, "roce": ["roce_0", "roce_1", "roce_2", "roce_3"], "hoja": "hoja"},
          "foto": "foto"}
def caras():
    """La FOTO del lote (tanda «baldio» de Cinema3DSHR): cada cara visible, vista de frente (ninguna pasa de 270 mil píxeles: así las 60 máquinas terminan juntas), con su lugar en un solo atlas de 4096². [id, esquina de arriba a la izquierda, derecha, abajo, ancho m, alto m, px x, px y, px ancho, px alto]"""
    C = []
    def cara(i, o, d, b, w, h, ppm): C.append([i, o, d, b, round(w, 4), round(h, 4), 0, 0, round(w * ppm), max(round(h * ppm), 6)])
    for k in range(6):
        x = -X + 6 * k; cara(f"n{k}", [x, 2.6, -Z], [1, 0, 0], [0, -1, 0], 6, 2.6, 130); cara(f"s{k}", [x + 6, 2.6, Z], [-1, 0, 0], [0, -1, 0], 6, 2.6, 130)
        cara(f"tn{k}", [x, 2.6, -Z - 0.2], [1, 0, 0], [0, 0, 1], 6, 0.2, 40); cara(f"ts{k}", [x, 2.6, Z], [1, 0, 0], [0, 0, 1], 6, 0.2, 40)
    for k in range(4):
        z = -Z + 6 * k; cara(f"o{k}", [-X, 2.6, z + 6], [0, 0, -1], [0, -1, 0], 6, 2.6, 130); cara(f"e{k}", [X, 2.6, z], [0, 0, 1], [0, -1, 0], 6, 2.6, 130)
        cara(f"to{k}", [-X, 2.6, z], [0, 0, 1], [-1, 0, 0], 6, 0.2, 40); cara(f"te{k}", [X + 0.2, 2.6, z], [0, 0, 1], [-1, 0, 0], 6, 0.2, 40)
    for k in range(6): cara(f"g{k}", [-X + 12 * (k % 3), 0, -Z + 12 * (k // 3)], [1, 0, 0], [0, 0, 1], 12, 12, 42)
    q = 0
    for x, z, w, h in PILAS:
        for s in (1, -1):
            x0, x1, z0, z1 = s * x - 0.3, s * x + 0.3, s * z - w / 2, s * z + w / 2
            cara(f"p{q}o", [x0, h, z0], [0, 0, 1], [0, -1, 0], w, h, 182); cara(f"p{q}e", [x1, h, z1], [0, 0, -1], [0, -1, 0], w, h, 182)
            cara(f"p{q}n", [x1, h, z0], [-1, 0, 0], [0, -1, 0], 0.6, h, 182); cara(f"p{q}s", [x0, h, z1], [1, 0, 0], [0, -1, 0], 0.6, h, 182); cara(f"p{q}t", [x1, h, z0], [0, 0, 1], [-1, 0, 0], w, 0.6, 182); q += 1
    x = y = f = 0                                                        # estantes, de la más alta a la más baja, con 8 px de aire
    est = []
    for c in sorted(C, key=lambda c: -c[9]):
        for e in est:
            if c[8] + 8 <= 4096 - e[0] and c[9] <= e[2]: c[6], c[7] = e[0] + 4, e[1] + 4; e[0] += c[8] + 8; break
        else: est.append([c[8] + 8, f, c[9]]); c[6], c[7] = 4, f + 4; f += c[9] + 8
    assert f <= 4096, f; print("atlas de la foto: %d de 4096 px de alto · %d caras" % (f, len(C))); return C
if __name__ == "__main__":
    M.guardar(); d = os.path.join(RAIZ, "assets", "mapas", "s_baldio"); T = os.path.dirname(os.path.abspath(__file__))
    r = subprocess.run([sys.executable, os.path.join(T, "validar.py"), "s_baldio", "--nav"]).returncode
    ARMADO["caras"] = caras(); subprocess.run([sys.executable, os.path.join(T, "juego_rapidas.py"), "s_baldio"], check=True); json.dump(ARMADO, open(os.path.join(d, "armado.json"), "w"), ensure_ascii=False)
    os.makedirs(os.path.join(d, "h"), exist_ok=True); open(os.path.join(d, "h", "indice.json"), "w").write("{}")
    sys.exit(r)
