#!/usr/bin/env python3
"""Importa el render de estilos de la Hacienda (Release hacienda-estilos-vN de Cinema3DSHR) al juego.

De cada estilo toma las franjas ortográficas (hacienda_<estilo>_orto_<k>.png) y la red de luz (hacienda_<estilo>_luz.png)
y escribe assets/hacienda/<estilo>/orto_<k>.webp (con pérdida, liviano), luz.webp (casi sin pérdida: son valores de luz)
y manifiesto.json. Las fotos inclinadas (general, cuadrantes) no van al juego.

Uso: python3 tools/hacienda/importar_estilos.py <carpeta_con_los_png> [--calidad 82]
"""
import json, re, sys
from pathlib import Path
from PIL import Image

src = Path(sys.argv[1])
cal = int(sys.argv[sys.argv.index("--calidad") + 1]) if "--calidad" in sys.argv else 82
raiz = Path(__file__).resolve().parents[2]
mapa = json.loads((raiz / "data/maps/hacienda.json").read_text())
estilos = {}
for f in sorted(src.glob("hacienda_*_*.png")):
    m = re.match(r"hacienda_([a-z]+)_(orto_(\d+)|luz)\.png$", f.name)
    if m:
        estilos.setdefault(m.group(1), []).append((f, m.group(2), m.group(3)))
for est, archivos in estilos.items():
    dst = raiz / "assets/hacienda" / est
    dst.mkdir(parents=True, exist_ok=True)
    n = 0
    tam = 0
    for f, que, k in archivos:
        im = Image.open(f).convert("RGB")
        if que == "luz":
            out = dst / "luz.webp"
            im.save(out, "WEBP", quality=95, method=6)
            lum = [max(p) for p in im.getdata()]
            print(f"{est}: red de luz {im.size} · media {sum(lum)/len(lum)/255:.3f} · máx {max(lum)/255:.3f}")
        else:
            out = dst / f"orto_{k}.webp"
            im.save(out, "WEBP", quality=cal, method=6)
            n += 1
        tam += out.stat().st_size
    (dst / "manifiesto.json").write_text(json.dumps({"estilo": est, "orto_n": n, "rect": mapa["rect"],
        "origen": f"Cinema3DSHR · fotos_hacienda.yml ({src.name})"}, ensure_ascii=False, indent=1))
    print(f"{est}: {n} franjas · {tam/1024:.0f} KB en {dst.relative_to(raiz)}")
