#!/usr/bin/env python3
"""techos.py <carpeta de techos.tscn> — junta las fotos desde arriba en assets/mapas/nightfall/h/techos.webp (120 × 52 m, 10 px/m): arriba, los techos del shopping a los
costados de la torre (con la foto de la azotea); abajo, la terraza. Lo dibuja systems/torre/mundo_map.gd (`_hacer_ciudad`)."""
import os, sys
from PIL import Image, ImageOps
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "mapas"))
from preparar_torre import importar
S = sys.argv[1]; t = Image.open(os.path.join(S, "terraza.png")).convert("RGBA"); a = Image.open(os.path.join(S, "azotea.png")).convert("RGBA")
im = Image.new("RGBA", (1200, 520), (30, 38, 52, 255)); w = Image.new("RGBA", (300, 260), (30, 38, 52, 255))
o = a.crop((8, 0, 246, 260)); w.paste(o, (62, 0), o); m = ImageOps.mirror(o.crop((0, 0, 62, 260))); w.paste(m, (0, 0), m)
im.paste(w, (0, 0)); im.paste(w.rotate(180), (900, 0)); im.paste(t, (0, 260), t)
f = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "mapas", "nightfall", "h", "techos.webp"); im.convert("RGB").save(f, "WEBP", quality=88, method=6); importar(f, 2); print("techos", im.size, os.path.getsize(f) // 1024, "KB")
