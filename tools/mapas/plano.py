"""El PLANO en líneas finas que dibuja el menú (ambientes, paredes, zonas y bases), sacado de mapa.json. Lo usan catalogo_menu.py y soltar.py."""
import math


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
