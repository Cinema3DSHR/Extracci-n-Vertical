#!/usr/bin/env python3
"""DE QUÉ ESTÁ HECHO CADA CHOQUE (para que cada impacto suene a lo que pega): data/materiales.json = {mapa: "hhymc…"}, una letra por choque, en el orden en que el juego los arma.
h hormigón · y yeso (tabique, cartón) · m madera · c chapa · a acero macizo · p cerámica o mármol · t tierra o arena · s tela, colchón, sillón · v vidrio
Sale de las piezas que SE VEN: un mueble o un auto, de sus piezas (mismo grupo «g»); una pared, de sus hojas. No toca los mapas (sus paquetes no se vuelven a bajar).
Uso: python3 tools/mapas/materiales.py   (después de generar o cambiar un mapa)"""
import collections, glob, json, math, os
RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."); MAPAS = os.path.join(RAIZ, "assets", "mapas")
DE_CHAPA = ("barco", "petrolera", "tren", "contenedores")                                   # sin otro dato, ahí todo es de chapa
REGLA = [("v", ("vidrio", "espejo", "ventana", "mampara")), ("p", ("azulejo", "marmol", "piso_marmol", "ceramica", "porcelana", "resina")),
 ("a", ("acero_estructura", "acero_brillo", "puerta_blindada", "baranda", "amarillo_grua", "riel", "oro", "gas_", "cobre", "caño")),
 ("c", ("chapa", "auto_", "cont_", "metal", "equipo", "marco_acero", "acero", "locker", "rack", "gris_", "maquina", "verde_maquina", "verde_militar", "heli", "cubierta", "oxido", "rejilla", "tanque", "caja_verde", "amarillo_bio")),
 ("t", ("tierra", "arpillera", "nieve", "arena", "bolsa_cemento", "pasto")), ("s", ("tela", "sabana", "cuero", "lona", "cortina", "goma", "nylon", "alfombra", "salvavidas")),
 ("m", ("madera", "panel_madera", "laminado", "tronco", "libro", "parquet")), ("h", ("hormigon", "ladrillo", "pared_ext", "pared_gris", "pared_baja", "fachada", "roca", "peldano", "isla", "losa")),
 ("y", ("pared", "durlock", "friso", "cielorraso", "carton", "caja_carton", "papel"))]
GLB = [("h", ("concrete",)), ("s", ("sofa", "life")), ("m", ("wooden", "dining", "bench", "Chair")), ("y", ("cardboard",)), ("t", ("potted",))]       # el resto de los modelos sueltos es de chapa
TAG = {"baranda": "a", "auto": "c", "ambulancia": "c", "contenedor": "c", "ventana": "v", "vidrio": "v", "mampara": "v", "sillon": "s", "cama": "s", "planta": "t", "cantero": "t", "palet": "m", "cucheta": "s", "rack": "c", "tablero": "c", "maquina": "c",
 "tanque": "a", "columna": "h", "bajo_escalera": "h", "camilla": "s", "reja": "a", "andamio": "a", "luminaria": "c", "armario": "c", "lector": "c", "preventor": "a", "grua": "a", "tubos": "a", "bobina": "m", "torreta": "a", "mostrador": "m", "consola": "c", "mueble": "m", "biombo": "s"}
FIJO = ("baranda", "auto", "ambulancia", "contenedor", "ventana", "vidrio", "mampara", "sillon", "cama", "cucheta", "camilla", "rack")      # la pieza más grande no manda: un auto es chapa aunque tenga más vidrio
def letra(m):
    for l, q in REGLA:
        if m.startswith(q): return l
    return ""
def area(p):
    t = p.get("t") or [0, 0, 0]; t = [abs(float(v)) for v in (list(t) + [0, 0, 0])[:3]]; return 2 * (t[0] * t[1] + t[1] * t[2] + t[0] * t[2])
def gana(ps):
    c = collections.Counter()
    for p in ps:
        if p["s"] == "glb": q = str(p.get("glb") or p.get("modelo") or p.get("n") or ""); l = next((l for l, k in GLB if any(w in q for w in k)), "c"); c[l] += 9
        else:
            l = letra(p.get("m", ""))
            if l: c[l] += area(p)
    return c.most_common(1)[0][0] if c else ""
def tabla(d, mapa, vale):
    P = d["partes"]; vis = [p for p in P if not p.get("invis")]; G = collections.defaultdict(list)
    for p in vis:
        if "g" in p: G[p["g"]].append(p)
    hojas = [p for p in vis if "g" not in p and p.get("tag") in ("pared", "dintel", "columna", "bajo_escalera") and p["s"] == "box" and p.get("m")]; r = ""
    for p in P:
        if not vale(p): continue
        t = p.get("tag", ""); l = letra(p.get("m", ""))
        if t in FIJO and t in TAG: l = TAG[t]
        if not l and "g" in p: l = gana(G[p["g"]])
        if not l and t in ("pared", "dintel", "columna", "bajo_escalera"):
            a = math.radians(float(p.get("rot", 0))); q = []
            for h in hojas:
                dx, dz = h["c"][0] - p["c"][0], h["c"][1] - p["c"][1]; x, z = abs(dx * math.cos(a) + dz * math.sin(a)), abs(-dx * math.sin(a) + dz * math.cos(a))
                if x < p["t"][0] / 2 + .08 and z < p["t"][2] / 2 + .08 and h["y0"] < p["y0"] + p["t"][1] and h["y0"] + h["t"][1] > p["y0"]: q.append(h)
            ls = [letra(h["m"]) for h in q]; l = gana(q)
            if l == "y" and "h" in ls: l = "h"                                              # de afuera es de material: suena a material de los dos lados
        if mapa in DE_CHAPA and (l in ("", "h", "y")) and t not in ("cantero",) and not p.get("m", "").startswith("hormigon"): l = "c"
        r += l or TAG.get(t, "h")
    return r
sol = lambda p: p.get("solid") and p["s"] != "seg"
if __name__ == "__main__":
    S = {}
    for f in sorted(glob.glob(os.path.join(MAPAS, "*", "mapa*.json"))):
        n = os.path.basename(os.path.dirname(f)); d = json.load(open(f))
        if "materiales" in d: continue                                                  # las formaciones del tren de carga llevan la suya
        v = os.path.basename(f)[4:-5]                                                           # el tren viene en varios largos: mapa_7.json
        if d.get("partes"): S[(n[3:] if n.startswith("nf_") else n) + v] = tabla(d, n, sol)
    S["laboratorio"] = tabla(json.load(open(os.path.join(RAIZ, "data", "maps", "laboratorio.json"))), "laboratorio", lambda p: p["solid"] and p.get("tag") not in ("losa", "descanso", "techo_losa"))
    json.dump(S, open(os.path.join(RAIZ, "data", "materiales.json"), "w"), indent=0)
    for k, v in S.items(): print("%-13s %4d  %s" % (k, len(v), " ".join("%s:%d" % x for x in collections.Counter(v).most_common())))
