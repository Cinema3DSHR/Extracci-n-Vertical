"""Pasa lo que hornea objetos.py (o_<id>.glb + _c.png + _n.png) a la carpeta del juego: imágenes a la mitad, en webp, con los ajustes de importación de las demás piezas.
  python3 tools/objetos/importar.py <carpeta de objetos.py> <assets/equipo | assets/piezas>          después: godot --headless --path . --import"""
import glob, os, re, shutil, sys
from PIL import Image
de, a = sys.argv[1], sys.argv[2]; os.makedirs(a, exist_ok=True)
def ajustes(ref, f):
    """El .import de una pieza ya importada, sin su identificador ni sus rutas: Godot los vuelve a poner."""
    if os.path.exists(f + ".import"): return
    s = open(ref + ".import").read(); p = s[s.index("[params]"):]; imp, tipo = re.search(r'importer="(.*?)"', s).group(1), re.search(r'type="(.*?)"', s).group(1)
    open(f + ".import", "w").write('[remap]\n\nimporter="%s"\ntype="%s"\n\n[deps]\n\nsource_file="res://%s"\n\n%s' % (imp, tipo, f, p))
for f in sorted(glob.glob(os.path.join(de, "ic_*.webp"))): q = os.path.join(a, os.path.basename(f)); shutil.copyfile(f, q); ajustes("assets/equipo/ic_pz_mira_holo.webp", q)          # íconos de tools/objetos/iconos.tscn
for g in sorted(glob.glob(os.path.join(de, "o_*.glb"))):
    n = os.path.basename(g)[:-4]; f = os.path.join(a, n + ".glb"); shutil.copyfile(g, f); ajustes("assets/equipo/o_mira_holo.glb", f)
    for q in "cn":
        im = Image.open("%s_%s.png" % (g[:-4], q)).convert("RGB"); f = os.path.join(a, "%s_%s.webp" % (n, q)); im.resize((im.width // 2, im.height // 2), Image.BOX).save(f, quality=90, method=6); ajustes("assets/equipo/o_mira_holo_%s.webp" % q, f)
    print(n, end=" ")
print()
