#!/usr/bin/env python3
"""Trae el horneado de C90 (release c90h-vN de Cinema3DSHR) a assets/c90/horneado: webp + json por región, manifiesto y los .import (ASTC/BPTC con mipmaps).
Uso:  python3 tools/c90/importar_horneado.py <carpeta_con_los_archivos_descargados> [tag] [carpeta_destino]   (después:  godot --headless --import --path .)
carpeta_destino: horneado (de día, por defecto) | horneado_roja (emergencia roja: además trae c90b_luz.webp → luz.webp, la red de luz)"""
import sys, os, glob, shutil, json
src = sys.argv[1]; tag = sys.argv[2] if len(sys.argv) > 2 else "c90h-v1"
sub = sys.argv[3] if len(sys.argv) > 3 else "horneado"
dst = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "c90", sub)
os.makedirs(dst, exist_ok=True)
n = 0
for p in sorted(glob.glob(os.path.join(src, "c90b_*"))):
    if os.path.basename(p).startswith("c90b_luz"):          # la red de luz va aparte (sin compresión de GPU: se lee por vértice)
        shutil.copy(p, os.path.join(dst, "luz" + os.path.splitext(p)[1])); n += 1
        continue
    shutil.copy(p, dst); n += 1
D = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "data", "maps", "c90.json")))
r = D["rect"]
json.dump({"rect": r, "tile_m": 4.0, "cols": int(r[2] // 4), "filas": int(r[3] // 4), "tag": tag, "prefijo": "c90b"}, open(os.path.join(dst, "manifiesto.json"), "w"))
T = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://assets/c90/horneado/%s"

[params]

compress/mode=2
compress/high_quality=true
compress/lossy_quality=0.9
compress/uastc_level=0
compress/rdo_quality_loss=0.0
compress/hdr_compression=1
compress/normal_map=0
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/channel_remap/red=0
process/channel_remap/green=1
process/channel_remap/blue=2
process/channel_remap/alpha=3
process/fix_alpha_border=true
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=1
"""
for w in glob.glob(os.path.join(dst, "c90b_*.webp")):
    f = w + ".import"
    if not os.path.exists(f):
        open(f, "w").write(T % os.path.basename(w))
print("archivos", n, "→", dst)
