"""Mochilas, cascos y miras: de la carpeta de equipo.py / miras.py (glb + _d.png + _n.png) a assets/equipo (webp para la placa, con mipmaps).   python3 tools/equipo/importar_equipo.py <carpeta>"""
import glob, os, shutil, sys
from PIL import Image
AQUI = os.path.dirname(os.path.abspath(__file__)); R = os.path.join(AQUI, "..", ".."); D = os.path.join(R, "assets", "equipo"); os.makedirs(D, exist_ok=True)
s = open(os.path.join(AQUI, "..", "mapas", "preparar.py")).read(); exec("import os\n" + s[s.index("IMP = "):s.index("if sys.argv[1]")])
def imp(f, normal=False):
    if os.path.exists(f + ".import"): return                            # ya importado: conserva su identificador
    importar(f, 2); t = open(f + ".import").read()
    if normal: t = t.replace("compress/normal_map=2", "compress/normal_map=1")
    open(f + ".import", "w").write(t)
for g in sorted(glob.glob(os.path.join(sys.argv[1], "*.glb"))):
    n = os.path.basename(g)[:-4]; shutil.copy(g, os.path.join(D, n + ".glb"))
    for q in ("d", "n"):
        p = "%s/%s_%s.png" % (sys.argv[1], n, q)
        if os.path.exists(p): f = os.path.join(D, "%s_%s.webp" % (n, q)); Image.open(p).convert("RGB").save(f, "WEBP", quality=93, method=6); imp(f, q == "n")
    j = os.path.join(D, n + ".glb.import")                             # sin versiones simplificadas: rompen el dibujo en las costuras (y ya es liviana)
    if not os.path.exists(j): open(j, "w").write('[remap]\n\nimporter="scene"\nimporter_version=1\ntype="PackedScene"\n\n[deps]\n\n[params]\n\nmeshes/ensure_tangents=true\nmeshes/generate_lods=false\nmeshes/create_shadow_meshes=false\nmeshes/light_baking=0\nanimation/import=false\n')
    print(n)
for f in glob.glob(os.path.join(D, "camo_*.webp")): imp(f)
