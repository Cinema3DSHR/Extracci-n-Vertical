#!/usr/bin/env python3
"""tren_carga_liviano.py <tren_carga.tar | carpeta> [--ppm N] — el TREN DE CARGA para el teléfono: una sola imagen (≤ 4096²) para los ocho vagones.
Misma técnica que avion_liviano.py (liviano.hornear: un rayo por píxel hasta lo horneado). Las caras con el mismo «com» usan el mismo pedazo de imagen.
Se pueden dar varios .tar: los pedazos del último pisan a los de antes (para rehacer sólo algunos). Sale en assets/mapas/tren_carga/h/:  z00.webp (y _b 1/8, y _r = balizas apagadas) · v_<tipo>.bin  los triángulos de cada vagón, con x desde su punta · indice.json
La densidad es la más alta que entra en 4096²; --ppm la fija."""
import glob, gzip, io, json, os, sys
import numpy as np
from PIL import Image, ImageFilter
import alcance, liviano as L, tren_carga as T
from avion_liviano import aclarar, leer
ID = "tren_carga"; D = os.path.join(L.BASE, ID); CASCO = ("piso", "pared", "mampara", "techo", "fuelle")
L.OSCURO, L.SOMBRAS, L.OTRA = 0.8, True, (0.16, 0.2)
def entra(tam, de, ppm):
    px = np.maximum(np.ceil(tam * (ppm * de)[:, None]).astype(int), 2); mg = np.where(px.min(1) > 60, 4, 2); c = (px + 2 * mg[:, None] + 3) // 4 * 4; s = np.where((c[:, 1] > c[:, 0])[:, None], c[:, ::-1], c)
    if s.prod(1).sum() > 4096 ** 2: return False
    return any((L.acomodar(s, W)[1] + 15) // 16 * 16 <= 4096 for W in {min(4096, int(np.ceil(max(np.sqrt(s.prod(1).sum() * 1.04) * k, s[:, 0].max(), 64) / 64) * 64)) for k in (.9, 1.0, 1.1, 1.25, 1.5)})
def main():
    a = sys.argv[1:]; F = {}; [F.update(leer(q)) for q in a if q.endswith(".tar") or os.path.isdir(q)]; C = json.load(open(D + "/liviano.json")); X0 = -80.0; Ts, U, Zt, IMG, k = [], [], [], {}, 0
    img = lambda n: aclarar(np.asarray(Image.open(io.BytesIO(F[n])).convert("RGB"), np.float32))
    for n in sorted(F):
        if not n.endswith(".json.gz"): continue
        d = json.loads(gzip.decompress(F[n])); z = n[:-8]
        if d.get("vacia"): continue
        m = d["malla"]; v = np.array(m["v"], float).reshape(-1, 3, 3); Ts.append(v); U.append(np.array(m["uv"], float).reshape(-1, 3, 2)); Zt.append(np.full(len(v), k)); IMG[k] = [img(z + ".webp"), img(z + "_x.webp") if z + "_x.webp" in F else None]; k += 1
    Ts, U, Zt = np.concatenate(Ts), np.concatenate(U), np.concatenate(Zt); TR, ID_, HO, DE, dueno, tria = [], [], [], [], {}, {}
    def tri(c): p = np.array(c["p"], float); t = np.array([[p[0], p[j], p[j + 1]] for j in range(1, len(p) - 1)]); return t[np.linalg.norm(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), axis=1) > 1e-8]
    for i, c in enumerate(C):
        tria[i] = tri(c)
        if len(tria[i]) and ("com" not in c or c.get("ref")): dueno[c.get("com", -1 - i)] = len(TR); TR.append(tria[i]); ID_.append("casco" if c["n"] in CASCO else c["n"]); HO.append(c["ho"]); DE.append(c["de"])
    cr = [np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]) for t in TR]; nor = np.array([q[0] for q in cr]); nor /= np.linalg.norm(nor, axis=1)[:, None]; cen = np.array([t.mean((0, 1)) for t in TR]); ar = np.array([np.linalg.norm(q, axis=1).sum() / 2 for q in cr]); DE = np.array(DE)
    tam = []
    for i, t in enumerate(TR):                                          # el rectángulo de cada cara, como lo mide liviano.hornear
        nn = nor[i]; p = t.reshape(-1, 3); u = (np.array([1.0, 0, 0]) if abs(nn[0]) < .5 else np.array([0, 0, 1.0])) if max(abs(nn)) > .9999 and (ID_[i] == "casco" or len(p) > 6) else t[0, 1] - t[0, 0]; u = u - nn * (u @ nn); u /= np.linalg.norm(u); tam.append([np.ptp(p @ u), np.ptp(p @ np.cross(nn, u))])
    ppm = float(a[a.index("--ppm") + 1]) if "--ppm" in a else next(q / 2 for q in range(120, 40, -1) if entra(np.array(tam), DE, q / 2))
    print("horneado: %d triángulos · mínima: %d (%d con imagen propia) · %.1f px/m" % (len(Ts), sum(len(t) for t in tria.values()), sum(len(t) for t in TR), ppm), flush=True)
    if "--medir" in a: return
    Zs = [{"id": "z00", "n": "Tren", "rect": [-84, -8, 84, 8], "y0": -1, "y1": 8, "y": 0.0}]; IX = {"z00": dict(ambiente="Tren", rect=Zs[0]["rect"], y0=-1, y1=8, y=0.0, esc=False, movil=False)}; dst = D + "/h"; os.makedirs(dst, exist_ok=True); A = [{"n": "Tren", "rect": Zs[0]["rect"], "y": 0.0, "alto": 7}]
    L.hornear(ID, TR, [None] * len(TR), [None] * len(TR), ID_, HO, DE, nor, cen, ar, Zs, A, IX, Ts, U, Zt, IMG, L.Rayos(Ts), ppm, None, dst=dst)
    ix = json.load(open(dst + "/indice.json")); cab = ix.pop("z00"); r = alcance.leer(dst + "/z00.bin", cab["cortes"]); uv = r[1].reshape(-1, 3, 2); ini = np.cumsum([0] + [len(t) for t in TR]); os.remove(dst + "/z00.bin"); assert ini[-1] == len(uv)
    assert np.abs(r[0].reshape(-1, 3, 3) - np.concatenate(TR)[:, ::-1]).max() < 1e-3      # el mismo orden que mandamos
    tipos = ["cola"] + T.LARGOS[8] + ["loco"]; tot = 0
    for v, tipo in enumerate(tipos):
        P, Q = [], []
        for i, c in enumerate(C):
            if c["v"] != v or not len(tria[i]): continue
            j = dueno[c.get("com", -1 - i)]; assert len(tria[i]) == ini[j + 1] - ini[j]; P.append(tria[i][:, ::-1].reshape(-1, 3) - [X0 + T.PASO * v, 0, 0]); Q.append(uv[ini[j]:ini[j + 1]].reshape(-1, 2))
        P, Q = np.concatenate(P), np.concatenate(Q); pt = [L.var(36, P.reshape(-1), 3), L.var(35, Q.reshape(-1), 2)]; raw = b"".join(pt); open(f"{dst}/v_{tipo}.bin", "wb").write(gzip.compress(raw, 9, mtime=0)); tot += len(P) // 3
        ix["v_" + tipo] = dict(cab, bytes=len(raw), cortes=[len(q) for q in pt], tri=len(P) // 3, tex="z00", rect=[0, -6.2, T.PASO, 6.2]); print("  %-13s %5d triángulos" % (tipo, len(P) // 3))
    json.dump(ix, open(dst + "/indice.json", "w"), separators=(",", ":"), ensure_ascii=False)
    fx = dst + "/z00_x.webp"
    if os.path.exists(fx):                                             # _x (balizas apagadas) → _r (proporción)
        x = Image.open(fx).convert("RGB"); s = lambda im: np.asarray(im.filter(ImageFilter.GaussianBlur(1.6)), np.float32); q = (s(x) + 3) / (s(Image.open(dst + "/z00.webp").convert("RGB").resize(x.size, Image.BOX)) + 3); o = dst + "/z00_r.webp"
        Image.fromarray(np.uint8(np.clip(q, 0, 1) * 255)).save(o, "WEBP", quality=88, method=6); L.importar(o, 2); [os.remove(w) for w in glob.glob(dst + "/z00_x*")]
    import tren_carga_tunel                                            # la carpeta se vacía al hornear: la pared del túnel se rehace
    print("listo ·", tot, "triángulos ·", sum(os.path.getsize(q) for q in glob.glob(dst + "/*")) // 1024, "KB")
if __name__ == "__main__": main()
