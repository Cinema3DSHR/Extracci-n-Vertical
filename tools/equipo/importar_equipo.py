"""Mochilas, cascos y miras: de la carpeta de equipo.py / miras.py (glb + _d.png + _n.png) a assets/equipo (webp para la placa, con mipmaps).   python3 tools/equipo/importar_equipo.py <carpeta> [objetos id,id,…]
Con «objetos»: los de tools/objetos/objetos.py (glb + _c.png + _n.png) que se ven en la mano o en el piso; los demás sólo existen como foto (ic_<id>.webp)."""
import glob, os, shutil, sys
from PIL import Image
AQUI = os.path.dirname(os.path.abspath(__file__)); R = os.path.join(AQUI, "..", ".."); D = os.path.join(R, "assets", "equipo"); os.makedirs(D, exist_ok=True)
s = open(os.path.join(AQUI, "..", "mapas", "preparar.py")).read(); exec("import os\n" + s[s.index("IMP = "):s.index("if sys.argv[1]")])
def imp(f, normal=False):
    if os.path.exists(f + ".import"): return                            # ya importado: conserva su identificador
    importar(f, 2); t = open(f + ".import").read()
    if normal: t = t.replace("compress/normal_map=2", "compress/normal_map=1")
    open(f + ".import", "w").write(t)
SOLO = sys.argv[3].split(",") if len(sys.argv) > 3 and sys.argv[2] == "objetos" else None
for g in sorted(glob.glob(os.path.join(sys.argv[1], "*.glb"))):
    if SOLO is not None and os.path.basename(g)[2:-4] not in SOLO: continue
    n = os.path.basename(g)[:-4]; shutil.copy(g, os.path.join(D, n + ".glb"))
    for q in ("d", "n", "c"):
        p = "%s/%s_%s.png" % (sys.argv[1], n, q)
        if os.path.exists(p):
            f = os.path.join(D, "%s_%s.webp" % (n, q)); im = Image.open(p).convert("RGB"); k = p[:-5] + "m.png"
            if q == "d" and os.path.exists(k): im.putalpha(Image.open(k).convert("L"))          # dónde está la cruz roja del botiquín
            if SOLO is not None: im = im.resize((im.width // 2, im.height // 2), Image.LANCZOS)
            im.save(f, "WEBP", quality=93, method=6, exact=True); imp(f, q == "n" and SOLO is None)
    j = os.path.join(D, n + ".glb.import")                             # sin versiones simplificadas: rompen el dibujo en las costuras (y ya es liviana)
    if not os.path.exists(j): open(j, "w").write('[remap]\n\nimporter="scene"\nimporter_version=1\ntype="PackedScene"\n\n[deps]\n\n[params]\n\nmeshes/ensure_tangents=true\nmeshes/generate_lods=false\nmeshes/create_shadow_meshes=false\nmeshes/light_baking=0\nanimation/import=false\n')
    print(n)
for f in glob.glob(os.path.join(D, "camo_*.webp")): imp(f)
