#!/usr/bin/env python3
"""Trae el horneado de la Hacienda (release hb-<...> de Cinema3DSHR: hb_fila_NN.tar + hb_luz.webp + hb_layout.json) a assets/hacienda/horneado:
webp + json por región (prefijo hb_), manifiesto y los .import (compresión de GPU con mipmaps). La red de luz queda como luz.webp.
Uso:  python3 tools/hacienda/importar_horneado.py <carpeta_con_lo_descargado> [tag]   (después:  godot --headless --import --path .)"""
import sys, os, glob, shutil, json, tarfile
src = sys.argv[1]; tag = sys.argv[2] if len(sys.argv) > 2 else "hb-nocturno-v1"
raiz = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
dst = os.path.join(raiz, "assets", "hacienda", "horneado")
shutil.rmtree(dst, ignore_errors=True); os.makedirs(dst)
for t in sorted(glob.glob(os.path.join(src, "hb_fila_*.tar"))):
    with tarfile.open(t) as tf:
        tf.extractall(dst, filter="data")
for p in glob.glob(os.path.join(src, "hb_luz.*")):
    shutil.copy(p, os.path.join(dst, "luz" + os.path.splitext(p)[1]))
D = json.load(open(os.path.join(raiz, "data", "maps", "hacienda.json")))
r = D["rect"]
json.dump({"rect": r, "tile_m": 4.0, "cols": int(r[2] // 4), "filas": int(r[3] // 4), "tag": tag, "prefijo": "hb"}, open(os.path.join(dst, "manifiesto.json"), "w"))
T = open(os.path.join(raiz, "tools", "c90", "importar_horneado.py")).read().split('T = """')[1].split('"""')[0].replace("assets/c90/horneado", "assets/hacienda/horneado")
n = 0
for w in glob.glob(os.path.join(dst, "hb_*.webp")):
    open(w + ".import", "w").write(T % os.path.basename(w)); n += 1
print("regiones/imágenes", n, "→", dst, "· luz:", os.path.exists(os.path.join(dst, "luz.webp")))
