"""Pasa lo que hornea objetos.py (o_<id>.glb + _c.png + _n.png) a la carpeta del juego: imágenes a la mitad, en webp, con los ajustes de importación de las demás piezas.
  python3 tools/objetos/importar.py <carpeta de objetos.py> <assets/equipo | assets/piezas>          después: godot --headless --path . --import"""
import glob, os, re, shutil, sys
from PIL import Image
import numpy as np
from scipy import ndimage as nd
def marcar(c, n, fz=1.0):
    """Filos claros y rincones oscuros bien marcados (dueño 27/12/2026), sacados de la imagen de relieve; las armas llevan lo mismo (retoque_armas.py)."""
    k = max(c.width, 256); f = np.asarray(c.convert("RGB")) / 255.0; r = np.asarray(n.convert("RGB").resize(c.size, Image.BICUBIC)) / 127.5 - 1; q = 0
    for s, w in ((.8, .6), (2.0, 1.0)): q = q + w * s * (nd.gaussian_filter(np.gradient(r[..., 0], axis=1) - np.gradient(r[..., 1], axis=0), s * k / 384))
    q = np.clip(q * 2.6 * k / 384, -.6, .75); q = np.where(q > 0, q * fz, q); col = (f.max(2) - f.min(2)) / (f.max(2) + .02) > .35          # vidrios, letras y botones de color quedan como son
    f = np.where((q > 0)[..., None], f * (1 + q[..., None] * .75) + q[..., None] * .10, f * (1 + q[..., None] * .85)) * (~col)[..., None] + f * col[..., None]; return Image.fromarray((np.clip(f, 0, 1) * 255 + .5).astype("u1"))
if sys.argv[1] == "--marcar":          # una sola vez, sobre las que se importaron antes de este paso
    for f in sorted(glob.glob(os.path.join(sys.argv[2], "o_*_c.webp"))): marcar(Image.open(f), Image.open(f[:-7] + "_n.webp")).save(f, quality=92, method=6)
    sys.exit()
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
        im = Image.open("%s_%s.png" % (g[:-4], q)).convert("RGB"); im = marcar(im, Image.open(g[:-4] + "_n.png"), .3 if "kit_" in n else 1.0) if q == "c" and "piezas" in a else im; f = os.path.join(a, "%s_%s.webp" % (n, q)); im.resize((im.width // 2, im.height // 2), Image.BOX).save(f, quality=90, method=6); ajustes("assets/equipo/o_mira_holo_%s.webp" % q, f)
    print(n, end=" ")
print()
