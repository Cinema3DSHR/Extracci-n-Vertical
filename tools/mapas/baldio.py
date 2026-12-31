"""TERRENO BALDÍO (dueño 31/12/2026): lote cerrado con cerco de bloques, pastizal alto que esconde a los operadores, claros con el pasto a la cintura y pilas finas
de tablones atravesadas a las bases (su dibujo). No se hornea: lo arma systems/map/mapa_armado.gd con lo que dice armado.json. Es un MAPA SUELTO (docs/MAPAS_SUELTOS.md): se publica con tools/mapas/soltar.py.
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
M.extra = {"centro": "B", "rutas_min": 2, "jugadores": [2, 10], "sin_cielo": True, "tema": "Baldío", "lema": "Pasto más alto que vos y claros a la cintura. El que se apura se deja ver; el que se queda quieto, no.",
           "grupo": "operaciones", "lugar": "Conurbano · siesta", "patron": "Lo alto esconde, lo bajo apura: elegí por dónde cruzar."}
# CÓMO SE VE (lo lee mapa_armado.gd): material → imagen repetida y cuántos metros mide; el pasto, sus claros y sus colores
ARMADO = {"texturas": {"bloques": ["bloques", 1.6], "madera_pila": ["tablones", 2.0], "tierra": ["tierra", 3.0]}, "cielo": "cielo", "pilas": "madera_pila",
          "pasto": {"densidad": 5.0, "alto": 1.72, "bajo": 0.80, "claros": CL, "roce": ["roce_0", "roce_1", "roce_2", "roce_3"], "colores": ["7f8a4e", "989758", "6b7943", "aaa26b", "5d6b3f", "b5ab78"], "punta": "dccb95"}}
if __name__ == "__main__":
    M.guardar(); d = os.path.join(RAIZ, "assets", "mapas", "s_baldio"); T = os.path.dirname(os.path.abspath(__file__))
    r = subprocess.run([sys.executable, os.path.join(T, "validar.py"), "s_baldio", "--nav"]).returncode
    subprocess.run([sys.executable, os.path.join(T, "juego_rapidas.py"), "s_baldio"], check=True); json.dump(ARMADO, open(os.path.join(d, "armado.json"), "w"), ensure_ascii=False)
    os.makedirs(os.path.join(d, "h"), exist_ok=True); open(os.path.join(d, "h", "indice.json"), "w").write("{}")
    sys.exit(r)
