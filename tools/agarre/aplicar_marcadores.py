#!/usr/bin/env python3
# NO SE USA: models.json queda intacto (cambiarlo obliga a rebajar el paquete «personajes»). Los marcadores corregidos viven en data/agarres.json.
"""Copia el marcador Grip ajustado (data/agarres.json, campo "grip") a assets/weapons/models.json, por modelo.
Uso: python3 tools/agarre/aplicar_marcadores.py   (después de correr tools/agarre/ajustar_agarre.tscn)"""
import json, pathlib
R = pathlib.Path(__file__).resolve().parents[2]
ag = json.loads((R / "data/agarres.json").read_text())
st = json.loads((R / "data/weapons.json").read_text()) if (R / "data/weapons.json").exists() else {}
mp = R / "assets/weapons/models.json"
models = json.loads(mp.read_text())
n = 0
for wid, a in ag.items():
    if "grip" not in a:
        continue
    model = a.get("model", wid)
    if model not in models:
        print("sin modelo:", wid, model)
        continue
    old = models[model]["markers"].get("Grip")
    models[model]["markers"]["Grip"] = [round(float(v), 4) for v in a["grip"]]
    if old != models[model]["markers"]["Grip"]:
        n += 1
mp.write_text(json.dumps(models, indent=1, ensure_ascii=True))
print("marcadores Grip actualizados:", n)
