#!/usr/bin/env python3
"""Alfa Full: descarga texturas PBR CC0 de Poly Haven (color, normal GL, «arm» = oclusión/rugosidad/metal) a
assets/alfa_full/tex/<material>/ y deja procedencia.json. Uso: python3 tools/alfa_full/fetch_textures.py [1k|2k]
Licencia CC0 (dominio público): https://polyhaven.com/license — no requiere atribución, igual se anota."""
import json, sys, urllib.request, pathlib, time
UA = {"User-Agent": "texture-fetch/1.0 (CC0 PBR textures)"}
ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/alfa_full/tex"
RES = sys.argv[1] if len(sys.argv) > 1 else "2k"
SET = {  # material del mapa -> textura de Poly Haven
    "concrete_wall": "concrete_wall_008",       # paredes de hormigón (P0, P2, P4)
    "concrete_struct": "concrete_slab_wall",    # columnas, vigas, cantos de losa, tabiques
    "concrete_floor": "concrete_floor_worn_001",# pisos de hormigón
    "garage_floor": "garage_floor",             # pisos con manchas (P0)
    "metal_wall": "corrugated_iron_02",         # paredes de chapa (P1, P3)
    "metal_plate": "metal_plate",               # chapa antideslizante (tarimas, escaleras, entrepisos)
    "painted_steel": "rusty_painted_metal",     # perfiles, marcos, barandas (se tiñen)
    "rust": "rusty_metal_02",                   # óxido (tuberías viejas, cajas)
    "grate": "metal_grate_rusty",               # rejillas
    "debris": "concrete_debris",                # escombros del cráter
    "painted_concrete": "painted_concrete",     # zócalos pintados
    "plywood": "plywood",                       # tableros, palés
}
def _open(u): return urllib.request.urlopen(urllib.request.Request(u, headers=UA), timeout=90)
def get(url, dest):
    for _ in range(4):
        try:
            with _open(url) as r: dest.write_bytes(r.read()); return True
        except Exception: time.sleep(3)
    return False
prov = {}
for mat, tex in SET.items():
    d = OUT / mat
    d.mkdir(parents=True, exist_ok=True)
    info = json.load(_open(f"https://api.polyhaven.com/files/{tex}"))
    for key, name in (("Diffuse", "diff"), ("nor_gl", "nor"), ("arm", "arm")):
        try: u = info[key][RES]["jpg"]["url"]
        except KeyError: print("sin", key, tex); continue
        if not (d / f"{name}.jpg").exists():
            print(("ok   " if get(u, d / f"{name}.jpg") else "FALLA"), mat, tex, name)
    prov[mat] = tex
(OUT / "procedencia.json").write_text(json.dumps({"fuente": "Poly Haven (https://polyhaven.com)", "licencia": "CC0 (dominio público)",
    "resolucion": RES, "materiales": prov}, indent=1, ensure_ascii=False))
print("listo:", len(prov), "materiales")
