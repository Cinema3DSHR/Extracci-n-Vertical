"""Datos de Nightfall para el juego: de assets/mapas/nf_<módulo>/mapa.json (lo que se hornea, pesado) saca assets/mapas/nightfall/<módulo>/modulo.json
(sólo lo que se usa jugando: choques, pisos, rampas, ambientes, botín, puertas, llaves de luz) y copia nav.json. El paquete del mapa es assets/mapas/nightfall.
Uso: python3 tools/mapas/torre_juego.py   (después de torre.py + validar.py; lo horneado lo agrega preparar.py en la misma carpeta, h/)"""
import math, json, os, shutil
import torre
AQUI = os.path.dirname(os.path.abspath(__file__)); MAPAS = os.path.join(AQUI, "..", "..", "assets", "mapas"); DST = os.path.join(MAPAS, "nightfall")
MUROS = ("pared", "dintel", "marco_mina")
def sup(p):
    m, t = p.get("m", ""), p.get("tag", "")
    if t in ("ventana", "mampara") or m.startswith("vidrio") or m == "espejo": return "glass"
    if m.startswith(("chapa", "acero", "metal")) or t in ("auto", "rack", "caja_fuerte", "baranda", "tablero", "maquina", "tanque", "andamio", "reja", "camilla", "lector", "luminaria"): return "metal"
    if m.startswith(("madera", "carton")) or t in ("mueble", "cama", "biombo", "palet", "planta", "sillon", "consola", "mostrador"): return "wood"
    return "concrete"
n = lambda x: round(float(x), 3)
os.makedirs(DST, exist_ok=True); mods = []
for m in torre.MODULOS:
    src = os.path.join(MAPAS, "nf_" + m); d = json.load(open(os.path.join(src, "mapa.json"))); o = os.path.join(DST, m); os.makedirs(o, exist_ok=True)
    P = [[n(p["c"][0]), n(p["c"][1]), n(p["y0"]), n(p["t"][0]), n(p["t"][1]), n(p["t"][2]), n(p.get("rot", 0)), 1 if p["s"] == "cyl" or p.get("col") == "cyl" else 0, 1 if p.get("solo_jugador") else 0, sup(p), 1 if p.get("tag") in MUROS else 0]
         for p in d["partes"] if p.get("solid") and p["s"] != "seg"]
    # ambientes que son un mismo espacio (se tocan y casi no hay pared entre los dos): la luz se prende y se apaga en todos juntos
    J = []; A = d["ambientes"]
    for i in range(len(A)):
        for k in range(i + 1, len(A)):
            p, q = A[i]["rect"], A[k]["rect"]; x0, x1, z0, z1 = max(p[0], q[0]), min(p[2], q[2]), max(p[1], q[1]), min(p[3], q[3])
            if abs(A[i]["y"] - A[k]["y"]) > 0.5 or max(x1 - x0, z1 - z0) < 2.0 or min(x1 - x0, z1 - z0) > 0.05 or min(x1 - x0, z1 - z0) < -0.3: continue
            libre = 0
            for t in range(60):
                u = (t + 0.5) / 60; x, z = x0 + (x1 - x0) * u, z0 + (z1 - z0) * u; y = A[i]["y"] + 1.3
                libre += not any(abs((x - b[0]) * math.cos(math.radians(b[6])) - (z - b[1]) * math.sin(math.radians(b[6]))) < b[3] / 2 + 0.06 and abs((x - b[0]) * math.sin(math.radians(b[6])) + (z - b[1]) * math.cos(math.radians(b[6]))) < b[5] / 2 + 0.06 and b[2] <= y <= b[2] + b[4] for b in P if len(b) > 6)
            if libre > 33: J.append([i, k])
    j = {"juntos": J, "id": m, "nombre": d["nombre"], "modulo": d["modulo"], "tema": d.get("tema", ""), "choques": P, "pisos": d["pisos"], "rampas": d["rampas"], "ambientes": d["ambientes"], "zonas": [{k: z[k] for k in ("id", "n", "rect", "y")} for z in d["zonas"]]}
    for k in ("botines", "vivas", "llaves", "portales"): j[k] = d.get(k, [])
    json.dump(j, open(os.path.join(o, "modulo.json"), "w"), separators=(",", ":"), ensure_ascii=False); shutil.copyfile(os.path.join(src, "nav.json"), os.path.join(o, "nav.json")); mods.append(m)
    print("%-12s %4d choques %3d botines %3d puertas  %d KB" % (m, len(P), len(j["botines"]), len(j["vivas"]), (os.path.getsize(os.path.join(o, "modulo.json")) + os.path.getsize(os.path.join(o, "nav.json"))) // 1024))
json.dump({"modulos": mods}, open(os.path.join(DST, "modulos.json"), "w"))
