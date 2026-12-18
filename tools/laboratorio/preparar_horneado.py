"""Prepara las zonas horneadas de LAB-02 para el juego (assets/laboratorio/horneado/), a partir de lo que publica Cinema3DSHR
(lab_zNN[_k].webp + lab_zNN[_k].json.gz):
  · lab_<id>.webp     atlas en ALTA (70 px/m), se carga cerca / a la vista
  · lab_<id>_b.webp   el mismo atlas en BAJA (1/8): siempre cargado, para que nunca se vea negro lo que está lejos
  · lab_<id>.bin      mallado en gzip con dos Variant de Godot seguidos (PackedVector3Array de vértices + PackedVector2Array de UV):
                      el teléfono lo lee con bytes_to_var, en C++, sin recorrer JSON (sin tirones). indice.json trae «bytes» (tamaño sin comprimir)
  · indice.json       encabezados de las zonas (rect, y, nivel, ambiente)
Uso: python3 tools/laboratorio/preparar_horneado.py <carpeta_publicada> [destino]"""
import glob, gzip, json, os, shutil, struct, sys
from PIL import Image
src = sys.argv[1]
dst = sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(__file__), "..", "..", "assets", "laboratorio", "horneado")
os.makedirs(dst, exist_ok=True)
for f in glob.glob(os.path.join(dst, "lab_z*.json.gz")):
    os.remove(f)                                            # formato viejo
idx = {}
for f in sorted(glob.glob(os.path.join(src, "lab_z*.json.gz"))):
    zid = os.path.basename(f)[4:-8]
    d = json.load(gzip.open(f))
    m = d.pop("malla")
    v, uv = m["v"], m["uv"]
    n = len(v) // 3
    raw = struct.pack("<II", 36, n) + struct.pack(f"<{n * 3}f", *v) + struct.pack("<II", 35, n) + struct.pack(f"<{n * 2}f", *uv)
    with open(os.path.join(dst, f"lab_{zid}.bin"), "wb") as o:
        o.write(gzip.compress(raw, 6, mtime=0))
    d["bytes"] = len(raw)
    im = Image.open(os.path.join(src, f"lab_{zid}.webp")).convert("RGB")
    if os.path.abspath(src) != os.path.abspath(dst):
        shutil.copyfile(os.path.join(src, f"lab_{zid}.webp"), os.path.join(dst, f"lab_{zid}.webp"))     # byte a byte (sin recomprimir)
    b = im.resize((max(64, im.width // 8), max(64, im.height // 8)), Image.LANCZOS)
    b.save(os.path.join(dst, f"lab_{zid}_b.webp"), "WEBP", quality=88, method=6)
    d["tri"] = n // 3
    idx[zid] = d
json.dump(idx, open(os.path.join(dst, "indice.json"), "w"), separators=(",", ":"), ensure_ascii=False)
print(len(idx), "zonas ·", sum(z["tri"] for z in idx.values()), "triángulos →", os.path.abspath(dst))
