#!/usr/bin/env python3
"""Mete en el juego las armas texturizadas en Cinema3DSHR (Release armas-texturas-vN: un <arma>.tar por arma).

Uso: python3 tools/weapon_skin/importar_texturas.py <carpeta con los .tar o con los archivos sueltos> [id ...]

Por arma:
  1. TEXTURAS LIVIANAS (pedido del dueño: «que no sean muchos MB»): se achican según el tamaño del arma y se importan
     comprimidas para la placa (ETC2 en Android; tamaño fijo de 4 bits por píxel):
        armas largas (≥ 0,6 m):  color 1536 · normales 1024 · ORM 512   (≈ 2,4 MB en el paquete)
        cortas (pistolas, etc.): color 1024 · normales 512  · ORM 256   (≈ 0,9 MB)
     El ORM (oclusión, rugosidad, metal) casi no tiene detalle fino: va chico. Los mipmaps ya bajan la textura de lejos.
  2. MALLA: tools/weapon_skin/textura_real.gd reemplaza la piel (assets/lined/weapons_skin/<id>.scn) con la forma completa, las
     versiones livianas para la distancia (LOD) y el shader arma_textura; conserva marcadores y metadatos.
"""
import json, os, subprocess, sys, tarfile, tempfile
from PIL import Image

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TEX = os.path.join(RAIZ, "assets", "weapons_tex")
IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=2
compress/high_quality=false
compress/lossy_quality=0.92
compress/uastc_level=0
compress/rdo_quality_loss=0.0
compress/hdr_compression=1
compress/normal_map={nm}
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/channel_remap/red=0
process/channel_remap/green=1
process/channel_remap/blue=2
process/channel_remap/alpha=3
process/fix_alpha_border=false
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=0
"""

def main():
    src = os.path.abspath(sys.argv[1])
    pedidos = sys.argv[2:]
    modelos = json.load(open(os.path.join(RAIZ, "assets", "weapons", "models.json")))
    trabajo = tempfile.mkdtemp(prefix="armas_")
    for f in sorted(os.listdir(src)):
        if f.endswith(".tar"):
            with tarfile.open(os.path.join(src, f)) as t:
                for m in t.getmembers():
                    if m.isfile() and "/" not in m.name and ".." not in m.name:
                        t.extract(m, trabajo)
        elif os.path.isfile(os.path.join(src, f)):
            subprocess.run(["cp", os.path.join(src, f), trabajo], check=True)
    ids = sorted(f[:-len("_real.glb")] for f in os.listdir(trabajo) if f.endswith("_real.glb"))
    if pedidos:
        ids = [i for i in ids if i in pedidos]
    os.makedirs(TEX, exist_ok=True)
    total = 0
    for i in ids:
        largo = float(modelos.get(i, {}).get("length", 0.8)) >= 0.6
        lados = {"color": 1536, "normal": 1024, "orm": 512} if largo else {"color": 1024, "normal": 512, "orm": 256}
        for p, lado in lados.items():
            im = Image.open(os.path.join(trabajo, "%s_%s.png" % (i, p))).convert("RGB").resize((lado, lado), Image.LANCZOS)
            dst = os.path.join(TEX, "%s_%s.webp" % (i, p))
            im.save(dst, quality=95 if p == "color" else 92)
            if not os.path.exists(dst + ".import"):
                open(dst + ".import", "w").write(IMPORT.format(nm=2 if p == "normal" else 0))
            total += lado * lado * 0.5 * 4 / 3
        print("texturas", i, "largas" if largo else "cortas", lados)
    print("memoria de video / paquete estimado: %.0f MB (ETC2 con mipmaps)" % (total / 1e6))
    subprocess.run(["godot", "--headless", "--path", RAIZ, "--import"], check=False, capture_output=True)
    for i in ids:
        r = subprocess.run(["godot", "--headless", "--path", RAIZ, "--script", "tools/weapon_skin/textura_real.gd", "--", i,
                            os.path.join(trabajo, i + "_real.glb")], capture_output=True, text=True)
        print("\n".join(l for l in r.stdout.splitlines() if l.startswith(("ARMA", "  versiones", "AABB"))) or r.stdout[-400:])

if __name__ == "__main__":
    main()
