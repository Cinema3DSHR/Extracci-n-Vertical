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
def plano(d):
    amb = [[round(v, 1) for v in a["rect"]] + [a["y"], 1 if a.get("ext") else 0] for a in d["ambientes"]]
    niv = sorted(set(d["niveles"].values())); mur = []
    for q in d["partes"]:
        if not q.get("solid") or q.get("s", "box") != "box": continue
        t = q["t"]; y0 = q.get("y0", 0.0)
        if t[1] < 1.5 or min(t[0], t[2]) > 0.6 or max(t[0], t[2]) < 1.2: continue
        a = math.radians(q.get("rot", 0)); e = (math.cos(a), math.sin(a)) if t[0] >= t[2] else (-math.sin(a), math.cos(a)); h = max(t[0], t[2]) / 2
        n = min(range(len(niv)), key=lambda i: abs(niv[i] - y0) + (0.01 if niv[i] > y0 + 1 else 0))
        mur.append([round(v, 1) for v in (q["c"][0] - e[0] * h, q["c"][-1] - e[1] * h, q["c"][0] + e[0] * h, q["c"][-1] + e[1] * h)] + [n])
    for q in d["partes"]:                             # contenedores y otros bultos grandes: su contorno
        t = q.get("t")
        if not q.get("solid") or q.get("esc") or q.get("zona_esc") or not t or t[1] < 1.4 or min(t[0], t[2]) < 1.6 or t[0] * t[2] < 6 or t[0] * t[2] > 90: continue
        a = math.radians(q.get("rot", 0)); cs, sn = math.cos(a), math.sin(a); n = min(range(len(niv)), key=lambda i: abs(niv[i] - q.get("y0", 0)))
        e = [(q["c"][0] + x * t[0] / 2 * cs - z * t[2] / 2 * sn, q["c"][-1] + x * t[0] / 2 * sn + z * t[2] / 2 * cs) for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        for k in range(4): mur.append([round(v, 1) for v in e[k] + e[(k + 1) % 4]] + [n])
    return {"rect": d["rect"], "amb": amb, "muros": mur, "niv": niv, "zonas": [[c["id"]] + [round(v, 1) for v in c["rect"]] for c in d["captura"]],
            "bases": {e: [round(sum(p[i] for p in d["equipos"][e]["puntos"]) / len(d["equipos"][e]["puntos"]), 1) for i in (0, 1)] for e in "AB"}}
out = {"_doc": "Generado por tools/mapas/catalogo_menu.py: no editar a mano.", "orden": list(FICHA), "mapas": {}}
for i, (lugar, patron, tapa, modo) in FICHA.items():
    d = json.load(open(os.path.join(M, i, "mapa.json") if i != "laboratorio" else os.path.join(R, "data", "maps", "laboratorio.json")))
    fotos = sorted(os.path.basename(f)[len(i) + 1:-5] for f in glob.glob(os.path.join(F, i + "_*.webp")))
    pedidas = [f["id"] if "id" in f else f["n"] for f in d.get("fotos", [])]
    fotos.sort(key=lambda f: (f != tapa, pedidas.index(f) if f in pedidas else 99))
    m = {"nombre": NOMBRE.get(i, d["nombre"]), "lema": d["lema"], "lugar": lugar, "patron": patron, "modo": modo, "jugadores": d["jugadores"], "fotos": fotos[:6], "plano": plano(d),
         "ambientes": len(d["ambientes"]), "niveles": len(d["niveles"]), "bombas": len(d.get("bombas", [])), "zonas": len(d["captura"])}
    if d.get("tamanos"): m["tamanos"] = {k: {"n": v["n"], "max": v["max"], "rect": v["rect"]} for k, v in d["tamanos"].items()}
    vs = sorted(int(os.path.basename(f)[5:-5]) for f in glob.glob(os.path.join(M, i, "mapa_*.json")))
    if vs: m["vagones"] = vs
    out["mapas"][i] = m
tor = os.path.join(M, "nightfall", "modulos.json")                    # la torre no es un mapa fijo: se arma por contrato (systems/torre/plan.gd)
if os.path.exists(tor):
    fotos = sorted((os.path.basename(f)[10:-5] for f in glob.glob(os.path.join(F, "nightfall_*.webp"))), key=lambda f: (f != "portada", f))
    out["orden"].insert(0, "nightfall")
    out["mapas"]["nightfall"] = {"nombre": "NIGHTFALL", "lema": "Entrás por el estacionamiento, subís piso por piso y salís en helicóptero desde la azotea. Con lo que puedas cargar.",
        "lugar": "Centro financiero · medianoche", "patron": "Lo que se escucha arriba también te escucha a vos.", "modo": "incursion", "jugadores": [6, 15], "fotos": fotos or ["portada"], "torre": True,
        "plano": {"rect": [-34, -18, 68, 36], "amb": [], "muros": [], "niv": [0], "zonas": [], "bases": {}}, "ambientes": 25, "niveles": 30, "bombas": 0, "zonas": 0}
p = os.path.join(R, "data", "mapas.json"); json.dump(out, open(p, "w"), ensure_ascii=False, separators=(",", ":"))
print("data/mapas.json · %.0f KB ·" % (os.path.getsize(p) / 1024), ", ".join("%s %d muros %d fotos" % (k, len(v["plano"]["muros"]), len(v["fotos"])) for k, v in out["mapas"].items()))
