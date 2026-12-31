"""Catálogo de mapas del MENÚ (data/mapas.json, viaja en el paquete de código): nombre, lema, lugar, cuántos juegan, tamaños, fotos y el PLANO en
líneas finas (ambientes, paredes y zonas) sacado de assets/mapas/<id>/mapa.json. El menú lo necesita aunque el mapa todavía no esté bajado.
Uso: python3 tools/mapas/catalogo_menu.py   (correr después de cambiar un mapa o sus fotos)"""
import glob, json, math, os
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
M = os.path.join(R, "assets", "mapas"); F = os.path.join(R, "systems", "ui", "fotos")
# lugar · qué patrón de juego aprende el que lo juega (dato de diseño: docs/MAPAS_Y_MODOS.md) · foto de tapa · modo que mejor le va
FICHA = {
 "represa": ("Cordillera · mediodía", "Arriba se ve todo pero no hay dónde esconderse; abajo, las turbinas tapan los pasos.", "portada", "conquista"),
 "petrolera": ("Mar abierto · atardecer", "El que tiene la torre manda. La rejilla de abajo es la respuesta.", "portada", "colina"),
 "tren": ("Estepa nevada · última luz", "Empujar por adentro o saltar por los techos: siempre hay dos maneras de llegar.", "portada", "vagones"),
 "barco": ("Atlántico sur · noche de luna", "Escaleras cortas en cada punta: el que sube y baja manda sobre el que espera.", "portada", "maletin"),
 "hospital": ("Barrio viejo · madrugada", "Las alas claras son rápidas, las oscuras son tuyas.", "ambulancias", "bomba"),
 "laboratorio": ("Complejo subterráneo · sin hora", "Galería, puente o túnel: tres caminos que se cruzan en el núcleo.", "nucleo", "conquista"),
 "contenedores": ("Puerto seco · tarde", "Volvés a entrar y ya estás peleando. Los techos cortan camino, pero te dejan a la vista.", "portada", "duelo"),
}
NOMBRE = {"laboratorio": "LAB-02"}
from plano import plano
out = {"_doc": "Generado por tools/mapas/catalogo_menu.py: no editar a mano.", "orden": list(FICHA), "mapas": {}}
for i, (lugar, patron, tapa, modo) in FICHA.items():
    d = json.load(open(os.path.join(M, i, "mapa.json") if i != "laboratorio" else os.path.join(R, "data", "maps", "laboratorio.json")))
    fotos = sorted(os.path.basename(f)[len(i) + 1:-5] for f in glob.glob(os.path.join(F, i + "_*.webp")) if "tren_carga_" not in f)
    pedidas = [f["id"] if "id" in f else f["n"] for f in d.get("fotos", [])]
    fotos.sort(key=lambda f: (f != tapa, pedidas.index(f) if f in pedidas else 99))
    m = {"nombre": NOMBRE.get(i, d["nombre"]), "lema": d["lema"], "lugar": lugar, "patron": patron, "modo": modo, "jugadores": d["jugadores"], "fotos": fotos[:6], "plano": plano(d),
         "ambientes": len(d["ambientes"]), "niveles": len(d["niveles"]), "bombas": len(d.get("bombas", [])), "zonas": len(d["captura"])}
    if d.get("tamanos"): m["tamanos"] = {k: {"n": v["n"], "max": v["max"], "rect": v["rect"]} for k, v in d["tamanos"].items()}
    vs = sorted(int(os.path.basename(f)[5:-5]) for f in glob.glob(os.path.join(M, i, "mapa_*.json")))
    if vs: m["vagones"] = vs
    out["mapas"][i] = m
# las ARENAS de MERIDIANO (tools/mundo/arenas.py): van primero, con su foto si ya la tienen; qué se juega en cada una lo dice data/fichas.json
FD = json.load(open(os.path.join(R, "docs", "mapas", "descripciones.json"))); NIV = {-3: "Estación", -1: "Subsuelo", 0: "Planta baja", 1: "Primer piso", 2: "Terraza"}; SEC = {s["id"]: s for s in json.load(open(os.path.join(R, "data", "mundo.json")))["sectores"]}
MEJOR = {"mer_terraza": "franco", "mer_estacion": "conquista", "mer_expreso": "vagones", "mer_galeria": "conquista"}; are = []
for f in sorted(glob.glob(os.path.join(M, "nightfall", "mer_*", "mapa.json")), key=lambda f: FD.get(os.path.basename(os.path.dirname(f)), {}).get("ficha", "Z")):
    d = json.load(open(f)); i = d["id"]; nv = SEC[d["sectores"][0]]["nivel"]; fo = sorted((os.path.basename(x)[len(i) + 1:-5] for x in glob.glob(os.path.join(F, i + "_*.webp"))), key=lambda x: (x != "portada", x))
    out["mapas"][i] = {"nombre": d["nombre"], "lema": d["lema"], "lugar": "MERIDIANO · " + NIV.get(nv, "Piso %d" % nv), "patron": FD[i]["rasgos"][0] + ".", "modo": MEJOR.get(i, "duelo"), "jugadores": d["jugadores"], "fotos": fo or ["portada"], "plano": plano(d),
        "ambientes": len(d["ambientes"]), "niveles": len(d["niveles"]), "bombas": len(d["bombas"]), "zonas": len(d["captura"])}
    are.append(i)
RETIRADOS = True                                                       # los siete mapas de antes ya no se ofrecen (dueño 26/12/2026: el único mapa es MERIDIANO); sus archivos y sus datos quedan
out["orden"] = are + ([] if RETIRADOS else out["orden"])
# OPERACIONES (dueño 30/12/2026): mapas únicos, hechos para un modo; van aparte de los de la torre (opciones_partida.gd › mundos)
OPERACIONES = {"avion": ("En vuelo · mediodía", "El que ataca elige por cuál de los tres carriles entrar; el que defiende tiene que cubrirlos todos.", "toma"),
 "tren_carga": ("Bajo tierra · a toda máquina", "Abajo te cubre la carga; por la pasarela llegás antes, pero te ven todos.", "conflicto")}
for i, (lugar, patron, modo) in OPERACIONES.items():
    d = json.load(open(os.path.join(M, i, "mapa.json"))); fo = sorted((os.path.basename(x)[len(i) + 1:-5] for x in [q for q in glob.glob(os.path.join(F, i + "_*.webp")) if "_carga_v_" not in q]), key=lambda x: (x != "portada", x))
    out["mapas"][i] = {"nombre": d["nombre"], "lema": d["lema"], "lugar": lugar, "patron": patron, "modo": modo, "grupo": "operaciones", "jugadores": d["jugadores"], "fotos": fo or ["portada"], "plano": plano(d),
        "ambientes": len(d["ambientes"]), "niveles": len(d["niveles"]), "bombas": len(d["bombas"]), "zonas": len(d["captura"])}
    vs = sorted({int(q[6:-6]) for q in os.listdir(os.path.join(M, i)) if q.startswith("juego_")})
    if vs: out["mapas"][i]["vagones"] = vs
    out["orden"].append(i)
tor = os.path.join(M, "nightfall", "modulos.json")                    # MERIDIANO: se arma al entrar (data/mundo.json, systems/torre/mundo_map.gd)
if os.path.exists(tor):
    fotos = sorted((os.path.basename(f)[10:-5] for f in glob.glob(os.path.join(F, "nightfall_*.webp"))), key=lambda f: (f != "portada", f))
    out["orden"].insert(0, "nightfall")
    out["mapas"]["nightfall"] = {"nombre": "MERIDIANO", "lema": "Un centro comercial entero, una torre encima y una estación de tren abajo. Treinta niveles y seis maneras de salir.",
        "lugar": "Centro financiero · medianoche", "patron": "Elegí la salida antes de llenar la mochila.", "modo": "incursion", "jugadores": [9, 18], "fotos": fotos or ["portada"], "torre": True,
        "plano": {"rect": [-34, -18, 68, 36], "amb": [], "muros": [], "niv": [0], "zonas": [], "bases": {}}, "ambientes": 103, "niveles": 31, "bombas": 0, "zonas": 0}
p = os.path.join(R, "data", "mapas.json"); json.dump(out, open(p, "w"), ensure_ascii=False, separators=(",", ":"))
print("data/mapas.json · %.0f KB ·" % (os.path.getsize(p) / 1024), ", ".join("%s %d muros %d fotos" % (k, len(v["plano"]["muros"]), len(v["fotos"])) for k, v in out["mapas"].items()))
