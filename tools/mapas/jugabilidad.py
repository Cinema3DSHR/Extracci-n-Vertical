"""LO QUE SE JUEGA en cada mapa, sin tocar la imagen: dónde arranca cada equipo, qué zonas usa cada modo y dónde se planta (docs/REGLAMENTO_MAPAS.md). Se escribe en
mapa*.json después de medirlo (tests/medir_mapa, tests/medir_partidas) y después se corre juego_rapidas.py. Es repetible: correrlo dos veces deja lo mismo.
Un mapa nuevo puede traer todo esto en su propio generador; acá están los que ya estaban horneados, para no volver a hacer la imagen.
  python3 tools/mapas/jugabilidad.py && python3 tools/mapas/juego_rapidas.py
Claves que lee systems/modes/partida.gd (en la raíz del mapa o adentro de tamanos.<id>, que manda):
  equipos.A/B.puntos  dónde se para cada uno al empezar (A ataca primero)      bombas  los dos sitios      captura  todas las zonas del mapa
  juego.conquista     las tres zonas A, B, C, en orden                          juego.colina  las posiciones de la colina y del cuartel, en el orden en que rotan"""
import json, os

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
EQ = lambda y, a, b, ya=90, yb=270: {"A": {"yaw": ya, "y": y, "puntos": a}, "B": {"yaw": yb, "y": y, "puntos": b}}

# zonas agrandadas hasta la pared del ambiente (adentro de 5 × 5 m no entran dos equipos: la zona se tomaba o se perdía, nunca se peleaba): {mapa: {zona: rect}}
ZONAS = {
    "represa": {"A": [-17.6, 9.5, -10.4, 15.1], "C": [10.4, 9.5, 17.6, 15.1], "B": [-4.4, 0.6, 4.4, 8.6]},
    "petrolera": {"A": [-15.3, 8.2, -5.9, 13.3], "C": [5.9, -13.3, 15.3, -8.2]},
    "barco": {"A": [-23.5, -3.8, -10.5, 3.8], "C": [10.5, -3.8, 23.5, 3.8]},
    "hospital": {"A": [-12.5, -15.5, -0.7, -10.1], "C": [0.7, 10.1, 12.5, 15.5], "D": [-6.5, -15.5, 6.5, -7.5], "E": [-6.5, 7.5, 6.5, 15.5]},
    "laboratorio": {"A": [11.5, 19.5, 22.5, 28.0], "C": [51.5, 19.5, 62.5, 28.0]},
}
# mapa → {raíz: {…}, chico: {…}}
QUE = {
    "represa": {
        # las bases se veían de punta a punta por los patios (4 de 64 pares): corridas atrás del galpón
        "raiz": {"equipos": EQ(0.0, [[-34.0, 8.1], [-32.0, 8.1], [-33.0, 9.1], [-34.0, 6.1], [-32.0, 6.1], [-36.0, 6.1], [-32.0, 10.1], [-34.0, 10.1]],
                                    [[34.0, 8.1], [32.0, 8.1], [33.0, 9.1], [34.0, 6.1], [32.0, 6.1], [36.0, 6.1], [32.0, 10.1], [34.0, 10.1]]),
                 "juego": {"conquista": ["A", "D", "C"], "colina": ["B", "D", "A", "C", "F"]}},
        # el tamaño chico arrancaba con un solo punto por equipo y los dos se veían: seis personas empezaban a los tiros antes de moverse
        "chico": {"equipos": EQ(0.0, [[-17.0, 17.0], [-15.9, 16.1], [-15.9, 18.0], [-17.0, 19.0]], [[14.9, 17.0], [15.9, 15.9], [16.3, 18.0], [13.9, 16.0]]),
                  "juego": {"conquista": ["A", "B", "C"], "colina": ["B", "D", "A", "C", "F"]}},
    },
    "petrolera": {
        # de donde arrancaban se los veía desde casi la mitad de la plataforma: corridos a los lugares más tapados de la misma playa
        "raiz": {"equipos": EQ(0.0, [[-24.0, 1.0], [-22.0, 0.9], [-23.0, 2.0], [-24.0, -0.9], [-22.0, 3.0], [-20.0, 3.0], [-21.0, 4.1], [-25.0, 0.1]],
                                    [[24.0, -2.0], [22.6, -0.9], [23.0, -3.0], [24.0, 0.1], [21.0, -3.0], [19.5, -5.1], [22.0, -4.1], [25.0, -0.9]]),
                 "bombas": [{"id": "A", "c": [6.0, 0.4], "y": 0.0}, {"id": "B", "c": [2.0, -0.1], "y": 4.0}],
                 "juego": {"conquista": ["A", "B", "C"], "colina": ["B", "A", "D", "C", "E"]}},
        "chico": {"equipos": EQ(0.0, [[-12.9, 0.1], [-12.9, -1.5], [-13.9, 1.0], [-11.9, 1.0]], [[13.9, 0.9], [14.1, 3.0], [11.9, 0.9], [12.9, 2.0]]),
                  "juego": {"conquista": ["A", "B", "C"], "colina": ["B", "A", "D", "C"]}},
    },
    "barco": {
        # el sitio B estaba en el puente de mando, a la misma distancia de los dos y con tres entradas
        "raiz": {"bombas": [{"id": "A", "c": [6.4, 2.2], "y": -4.0}, {"id": "B", "c": [8.1, -3.5], "y": 0.0}],
                 "juego": {"conquista": ["A", "D", "C"], "colina": ["B", "D", "A", "C"]}},
        "chico": {"equipos": EQ(0.0, [[-9.9, -2.0], [-10.6, 0.1], [-10.6, -4.0], [-11.4, 2.0]], [[9.9, 2.0], [9.9, 4.3], [11.1, 0.1], [7.7, 4.7]]),
                  "juego": {"colina": ["B", "D"]}},
    },
    "hospital": {
        "raiz": {"juego": {"conquista": ["A", "B", "C"], "colina": ["B", "A", "C", "D", "E"]}},
        "chico": {"equipos": EQ(0.0, [[0.9, -10.9], [2.0, -13.1], [1.0, -15.1], [-1.0, -12.9]], [[-0.9, 11.1], [-0.9, 12.9], [-0.9, 15.1], [-3.2, 13.1]], 0, 180),
                  "bombas": [{"id": "A", "c": [-9.9, 3.0], "y": 0.0}, {"id": "B", "c": [9.9, 6.1], "y": 0.0}],
                  "juego": {"conquista": ["A", "B", "C"], "colina": ["B", "A", "C", "D", "E"]}},
    },
    "contenedores": {
        # las bases quedaban a la vista de más de la mitad del patio; ahora arrancan detrás de la primera fila
        "raiz": {"equipos": EQ(0.0, [[-16.0, 0.1], [-15.9, -2.0], [-14.9, 1.0], [-17.0, -0.9], [-17.0, 1.0], [-15.9, 2.0]], [[15.8, 0.1], [15.9, -2.0], [17.0, 1.0], [17.0, -0.9], [15.8, 2.0], [14.6, 1.0]]),
                 # el sitio B quedaba más cerca de los que atacan que de los que defienden
                 "bombas": [{"id": "A", "c": [4.7, -6.9], "y": 0.0}, {"id": "B", "c": [4.1, 8.4], "y": 0.0}],
                 "juego": {"conquista": ["A", "B", "C"], "colina": ["B", "A", "C"]}},
    },
    "laboratorio": {"raiz": {"bombas": [{"id": "A", "c": [43.5, 12.9], "y": 0.0}, {"id": "B", "c": [57.0, 9.9], "y": 0.0}],   # estaban a la misma distancia de los dos, uno con dos entradas
                             "juego": {"conquista": ["A", "B", "C"], "colina": ["B", "A", "D", "C", "E"]}}},
}

# el tren tiene un solo pasillo y las dos bases se veían de punta a punta por él (49 de 49 pares): arrancan del lado de los asientos, fuera de esa línea
TREN = [[29.0, -1.1], [29.0, -0.1], [27.0, -0.1], [27.0, -1.1], [31.0, -0.1], [25.0, -1.6], [32.0, -0.1]]
def tren(vagones):
    s = (vagones - 5) * 7.5
    return {"raiz": {"equipos": EQ(0.0, [[-x - s, z] for x, z in TREN], [[x + s, z] for x, z in TREN])}}


def poner(f, q, zonas):
    b = open(f).read(); d = json.loads(b)
    d.update(q.get("raiz", {}))
    for t, x in q.items():
        if t != "raiz": d["tamanos"][t].update(x)
    for z in d["captura"]:
        if str(z["id"]) in zonas: z["rect"] = zonas[str(z["id"])]
    ids = {str(z["id"]) for z in d["captura"]}
    for x in [d] + list(d.get("tamanos", {}).values()):
        for k, l in x.get("juego", {}).items():
            assert set(l) <= ids, (f, k, l, ids)
            assert k != "conquista" or len(l) == 3, (f, "la conquista es de tres zonas")
    n = json.dumps(d, ensure_ascii=False, separators=(",", ":"))
    if n != b: open(f, "w").write(n)
    print("%-14s %s" % (d.get("id", "laboratorio"), "cambió" if n != b else "igual"))


if __name__ == "__main__":
    for m, q in QUE.items():
        poner(f"{RAIZ}/data/maps/laboratorio.json" if m == "laboratorio" else f"{RAIZ}/assets/mapas/{m}/mapa.json", q, ZONAS.get(m, {}))
    for v in (5, 7, 9, 11):
        poner(f"{RAIZ}/assets/mapas/tren/mapa_{v}.json", tren(v), {})
    poner(f"{RAIZ}/assets/mapas/tren/mapa.json", tren(7), {})
