#!/usr/bin/env python3
"""avion_liviano.py <avion.tar | carpeta> [--ppm 50] — el AVIÓN para el teléfono: las caras planas de assets/mapas/avion/liviano.json (las escribe avion.py) con la foto de lo horneado
en Cinema3DSHR. Es la misma técnica de MERIDIANO LIVIANO (liviano.hornear): un rayo por píxel desde 6 cm afuera de la cara; tornillos, tablas, cinchas y pliegues quedan en la foto.
Sale en assets/mapas/avion/h/ (lo lee systems/map/mapa_horneado.gd):
  <zona>.webp    50 px/m, WebP que Godot importa comprimida para la placa (ETC2) · <zona>_b.webp  1/8, siempre en memoria · <zona>.bin  triángulos
  <zona>_r.webp  cuánto queda de cada punto cuando las balizas rojas se apagan (0…1, a media resolución): el juego hace girar la luz roja mezclando con esto, sin luces del motor."""
import glob, gzip, io, json, os, sys, tarfile
import numpy as np
from PIL import Image, ImageFilter
import liviano as L
ID = "avion"; D = os.path.join(L.BASE, ID)
def leer(src):
    if os.path.isdir(src): return {os.path.basename(f): open(f, "rb").read() for f in glob.glob(src + "/*")}
    t = tarfile.open(src); return {os.path.basename(q.name): t.extractfile(q).read() for q in t.getmembers() if q.isfile()}
def aclarar(a, g=0.82):
    """Un toque de luz para jugar en el teléfono al sol: levanta las sombras y deja las luces como están."""
    x = a / 255.0; m = x.max(2, keepdims=True) * 0.6 + x.mean(2, keepdims=True) * 0.4 + 1e-4; return (np.clip(x * m ** (g - 1.0), 0, 1) * 255).astype(np.float32)
def main():
    a = sys.argv[1:]; ppm = float(a[a.index("--ppm") + 1]) if "--ppm" in a else 50.0; F = leer(a[0]); M = json.load(open(D + "/mapa.json")); T, U, Zt, IMG, IX = [], [], [], {}, {}
    img = lambda n: aclarar(np.asarray(Image.open(io.BytesIO(F[n])).convert("RGB"), np.float32))
    for n in sorted(F):
        if not n.endswith(".json.gz"): continue
        d = json.loads(gzip.decompress(F[n])); z = n[:-8]
        if d.get("vacia"): continue
        m = d.pop("malla"); d.pop("det", None); k = len(IX); IX[z] = {q: d[q] for q in ("ambiente", "rect", "y0", "y1", "y", "esc", "movil", "muestras")}; v = np.array(m["v"], float).reshape(-1, 3, 3)
        T.append(v); U.append(np.array(m["uv"], float).reshape(-1, 3, 2)); Zt.append(np.full(len(v), k)); IMG[k] = [img(z + ".webp"), img(z + "_x.webp") if z + "_x.webp" in F else None]
    T, U, Zt = np.concatenate(T), np.concatenate(U), np.concatenate(Zt); C = json.load(open(D + "/liviano.json")); TR, ID_, HO, DE = [], [], [], []
    for c in C:
        p = np.array(c["p"], float); t = np.array([[p[0], p[k], p[k + 1]] for k in range(1, len(p) - 1)]); t = t[np.linalg.norm(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), axis=1) > 1e-8]
        if len(t): TR.append(t); ID_.append("casco" if c["n"] in ("piso", "mamparo", "techo", "rampa") else c["n"]); HO.append(c["ho"]); DE.append(c["de"])
    nor = np.array([np.cross(t[0, 1] - t[0, 0], t[0, 2] - t[0, 0]) for t in TR]); nor /= np.linalg.norm(nor, axis=1)[:, None]; cen = np.array([t.mean((0, 1)) for t in TR]); ar = np.array([np.linalg.norm(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), axis=1).sum() / 2 for t in TR])
    # lo horneado viene repartido en 86 zonas (una por máquina); al juego va en los sectores de mapa.json, un atlas por sector
    Zs = M["zonas"]; IX = {z["id"]: dict(ambiente=z["n"], rect=z["rect"], y0=z["y0"], y1=z["y1"], y=z.get("y", z["y0"]), esc=False, movil=False) for z in Zs}; dst = D + "/h"; os.makedirs(dst, exist_ok=True); FIJO = {n: open(f"{dst}/{n}", "rb").read() for n in os.listdir(dst) if n.startswith(("cielo.", "nubes."))}      # (los hace avion_cielo.py; hornear() vacía la carpeta)
    print("horneado: %d triángulos · mínima: %d" % (len(T), sum(len(t) for t in TR)), flush=True)
    L.hornear(ID, TR, [None] * len(TR), [None] * len(TR), ID_, HO, np.array(DE), nor, cen, ar, Zs, M["ambientes"], IX, T, U, Zt, IMG, L.Rayos(T), ppm, None, dst=dst)
    for n, b in FIJO.items(): open(f"{dst}/{n}", "wb").write(b)
    for z in IX:                                                         # _x (balizas apagadas) → _r (proporción)
        fx = f"{dst}/{z}_x.webp"
        if not os.path.exists(fx): continue
        x = Image.open(fx).convert("RGB"); s = lambda im: np.asarray(im.filter(ImageFilter.GaussianBlur(1.6)), np.float32); r = (s(x) + 3) / (s(Image.open(f"{dst}/{z}.webp").convert("RGB").resize(x.size, Image.BOX)) + 3)
        o = f"{dst}/{z}_r.webp"; Image.fromarray(np.uint8(np.clip(r, 0, 1) * 255)).save(o, "WEBP", quality=88, method=6); L.importar(o, 2); [os.remove(q) for q in glob.glob(f"{dst}/{z}_x*")]
    print("listo ·", sum(os.path.getsize(q) for q in glob.glob(dst + "/*")) // 1024, "KB")
if __name__ == "__main__": main()
