"""RETOPOLOGÍA DE LAS ARMAS, paso 4 (tools/armas/README.md):   python3 tools/armas/datos.py
Desde que cada malla guarda de qué parte es cada triángulo (meta «partes»), sobran las listas de triángulos por número, que además quedaron corridas:
data/partes_1p.json › tramos (corredera y bombeo) · data/montajes.json › quita (la mira de fábrica). Las borra."""
import json, os
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../data"); n = 0
for f, k in (("partes_1p.json", "tramos"), ("montajes.json", "quita")):
    d = json.load(open(os.path.join(R, f)))
    for v in d.values(): n += isinstance(v, dict) and v.pop(k, None) is not None
    json.dump(d, open(os.path.join(R, f), "w"), separators=(",", ":"))
print("LISTO", n)
