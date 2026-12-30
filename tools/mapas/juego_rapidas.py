"""Datos de los mapas de partidas rápidas PARA EL JUEGO: de mapa*.json (lo que se hornea: miles de tubos, letras, mallas y luces que ya están en la imagen) saca
juego*.json con lo que se usa jugando: los choques, los vidrios, pisos, rampas, zonas y apariciones. LAB-02: data/maps/laboratorio.json → laboratorio_juego.json.
El paquete lleva sólo juego*.json (export_presets.cfg deja afuera mapa*.json). Correrlo después de cambiar un mapa; la suite avisa si quedó viejo («fuente» = sha1).
  python3 tools/mapas/juego_rapidas.py [id…]"""
import glob, hashlib, json, os, sys

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "../..")); M = os.path.join(RAIZ, "assets", "mapas")


def sacar(src, dst):
    b = open(src, "rb").read(); d = json.loads(b)
    d["partes"] = [p for p in d["partes"] if p.get("solid") or str(p["m"]).startswith("vidrio")]       # el orden no cambia: data/materiales.json va por número de choque
    d.pop("luces", None); d["fuente"] = hashlib.sha1(b).hexdigest()
    json.dump(d, open(dst, "w"), ensure_ascii=False, separators=(",", ":"))
    print("%-34s %5d → %4d KB" % (os.path.relpath(dst, RAIZ), len(b) // 1024, os.path.getsize(dst) // 1024))


ids = sys.argv[1:] or ["contenedores", "represa", "petrolera", "tren", "barco", "hospital", "laboratorio", "avion"]
for i in ids:
    if i == "laboratorio": sacar(f"{RAIZ}/data/maps/laboratorio.json", f"{RAIZ}/data/maps/laboratorio_juego.json"); continue
    for f in sorted(glob.glob(f"{M}/{i}/mapa*.json")):
        if i == "tren" and f.endswith("mapa.json"): continue                                       # el tren va por cantidad de vagones
        sacar(f, os.path.join(os.path.dirname(f), "juego" + os.path.basename(f)[4:]))
