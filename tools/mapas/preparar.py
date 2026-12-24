"""Pasa al juego lo que hornea Cinema3DSHR (Release mapas-<n>, un .tar por mapa): assets/mapas/<id>/h/
  · <zona>.webp      atlas en ALTA (70 px/m; en la placa va comprimido ETC2)        · <zona>_b.webp  el mismo a 1/8 (siempre en memoria: nada se ve negro)
  · <zona>.bin       gzip con Variant de Godot seguidos: vértices, UV y, por cada textura de detalle, vértices, UV del atlas y UV de la textura
  · det_<tex>.webp   textura de DETALLE de los exteriores (512², gris): lo horneado lejano va a 1–5 px/m y esto le da el grano de cerca, casi gratis
  · cielo.webp       panorama 2048×1024 (centro = norte, derecha = este)            · indice.json    encabezados
Uso: python3 tools/mapas/preparar.py <id> <mapa.tar | carpeta> [--texturas <Cinema3DSHR/prerender/mapas/recursos/tex>]
     python3 tools/mapas/preparar.py --fotos <carpeta con foto_<id>_<nombre>.webp>   (fotos del menú → systems/ui/fotos/)"""
import glob, gzip, json, os, shutil, struct, subprocess, sys, tempfile
import numpy as np
from PIL import Image
AQUI = os.path.dirname(os.path.abspath(__file__)); JUEGO = os.path.join(AQUI, "..", "..")
TEX = "/home/user/Cinema3DSHR/prerender/mapas/recursos/tex"
if "--texturas" in sys.argv: k = sys.argv.index("--texturas"); TEX = sys.argv[k + 1]; del sys.argv[k:k + 2]
IMP = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

[params]

compress/mode=%d
compress/high_quality=false
compress/lossy_quality=%s
compress/uastc_level=0
compress/rdo_quality_loss=0.0
compress/hdr_compression=1
compress/normal_map=2
compress/channel_pack=0
mipmaps/generate=%s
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
def importar(f, modo, mip=True, cal=0.88):          # modo 2 = comprimida para la placa (ETC2 / S3TC) · 1 = WebP que se descomprime
    if not os.path.exists(f + ".import"): open(f + ".import", "w").write(IMP % (modo, cal, "true" if mip else "false"))

if sys.argv[1] == "--fotos":
    dst = os.path.join(JUEGO, "systems", "ui", "fotos"); os.makedirs(dst, exist_ok=True); n = 0
    for f in sorted(glob.glob(os.path.join(sys.argv[2], "foto_*.webp"))):
        o = os.path.join(dst, os.path.basename(f)[5:]); im = Image.open(f).convert("RGB")
        if im.width > 1280: im = im.resize((1280, round(im.height * 1280 / im.width)), Image.LANCZOS)
        im.save(o, "WEBP", quality=84, method=6); importar(o, 1, False, 0.84); n += 1
    print(n, "fotos →", os.path.abspath(dst)); sys.exit(0)

mid, src = sys.argv[1], sys.argv[2]; tmp = None
if src.endswith(".tar"): tmp = tempfile.mkdtemp(); subprocess.run(["tar", "-xf", src, "-C", tmp], check=True); src = tmp
dst = os.path.join(JUEGO, "assets", "mapas", mid, "h"); os.makedirs(dst, exist_ok=True); idx = {}; dets = set(); px = 0
# REVELADO: curva pareja para todo el mapa (así no se notan uniones) que levanta las sombras de los mapas oscuros. Referencia: LAB-02, mediana 73–123 por zona.
CURVA = {"barco": 0.70, "tren": 0.78, "hospital": 0.90, "petrolera": 0.86, "contenedores": 0.90}.get(mid, 1.0)
LUT = [round(255 * (k / 255) ** CURVA) for k in range(256)] * 3
def var(tipo, datos, k): return struct.pack("<II", tipo, len(datos) // k) + np.asarray(datos, "<f4").tobytes()       # 36 = PackedVector3Array · 35 = PackedVector2Array
sys.path.insert(0, AQUI); import coplanares
Z = {}; crudo = {}
for f in sorted(glob.glob(os.path.join(src, "*.json.gz"))):
    zid = os.path.basename(f)[:-8]; d = json.load(gzip.open(f))
    if d.get("vacia"): continue
    crudo[zid] = d; m = d["malla"]; Z[zid] = (np.array(m["v"], float).reshape(-1, 3), np.array(m["uv"], float).reshape(-1, 2), np.array(Image.open(os.path.join(src, zid + ".webp")).convert("RGB")))
MAPA = json.load(open(os.path.join(JUEGO, "assets", "mapas", mid, "mapa.json")))
sanas, nh, m2, rep = coplanares.corregir(Z, [p for p in MAPA["partes"] if p["s"] == "box" and not p.get("invis")]); print(mid, "caras encimadas en el mismo plano:", nh, "triángulos, %.1f m² corregidos" % m2)
def reponer_nieve(zid, V, UV):
    """El horneado saca las caras que nadie ve; en algún montoncito de nieve sacó una de más y se notaba el hueco: vuelve con el color liso de la cara vecina."""
    if mid != "tren" or crudo[zid]["rect"][3] > 5: return V, UV
    T, U = V.reshape(-1, 3, 3), UV.reshape(-1, 3, 2); C = T.mean(1); r = crudo[zid]["rect"]; nv, nu = [], []; cerca = lambda t: np.abs(C - t.mean(0)).max(1)
    for p in MAPA["partes"]:
        if p["s"] != "malla" or p["m"] != "nieve": continue
        v = np.array(p["v"], float); c = v.mean(0)
        if not (r[0] < c[0] < r[2] and r[1] < c[2] < r[3]): continue
        falta = []
        for f in p["f"]:
            q = v[f]; tr = [q[[0, i, i + 1]] for i in range(1, len(f) - 1)]; otra = [q[[1, 2, 3]], q[[1, 3, 0]]] if len(f) == 4 else []
            if not any(cerca(t).min() < 0.012 for t in tr + otra): falta.append(tr)
        if len(falta) > 4: continue                                    # el montoncito entero no está: es de otro vagón
        for tr in falta:
            for t in tr: nv.append(t); nu.append(np.repeat(U[cerca(t).argmin()].mean(0)[None], 3, 0))
    if nv: print(mid, zid, "nieve repuesta:", len(nv), "triángulos")
    return (np.concatenate([V, np.array(nv).reshape(-1, 3)]), np.concatenate([UV, np.array(nu).reshape(-1, 2)])) if nv else (V, UV)
def reponer_zocalos():
    """El zócalo de piso se cortaba debajo de las ventanas: sigue con la pintura horneada del pedazo de al lado. {zona: (vértices, uv)}"""
    def caja(p): r = round(p.get("rot", 0)) % 180; w, h, d = p["t"]; w, d = (d, w) if r else (w, d); return np.array([p["c"][0] - w / 2, p["y0"], p["c"][1] - d / 2]), np.array([p["c"][0] + w / 2, p["y0"] + h, p["c"][1] + d / 2])
    Zo = [caja(p) for p in MAPA["partes"] if p["s"] == "box" and p.get("tag") == "zocalo" and p["t"][1] == 0.12]; Pa = [caja(p) for p in MAPA["partes"] if p["s"] == "box" and p.get("tag") == "pared" and not p.get("invis")]; nuevos = {}; n_ = 0
    if not Zo: return {}
    tri = {}
    for z in crudo:
        v = sanas[z].reshape(-1, 3, 3); tri[z] = (v, Z[z][1].reshape(-1, 3, 2), v.min(1), v.max(1), Z[z][2].mean(2))
    def pintura(l, h, e, u, sg, x):
        """zona y uv (abajo, arriba) del frente de ese zócalo en x"""
        c = h[e] if sg > 0 else l[e]
        for z, (v, t, lo, hi, g) in tri.items():
            for k in np.nonzero((np.abs(lo[:, e] - c) < 0.004) & (np.abs(hi[:, e] - c) < 0.004) & (lo[:, u] < x) & (hi[:, u] > x) & (lo[:, 1] > l[1] - 0.01) & (hi[:, 1] < h[1] + 0.01))[0]:
                M = np.linalg.lstsq(np.stack([v[k][:, u], v[k][:, 1], np.ones(3)], 1), t[k], rcond=None)[0]; a, b = np.array([x, l[1] + 0.012, 1]) @ M, np.array([x, h[1] - 0.012, 1]) @ M; q = (a + b) / 2
                if g[min(int(q[1] * g.shape[0]), g.shape[0] - 1), min(int(q[0] * g.shape[1]), g.shape[1] - 1)] > 9: return z, a, b
    for (pl, ph) in Pa:
        e = 0 if ph[0] - pl[0] < ph[2] - pl[2] else 2; u = 2 - e
        for sg in (-1, 1):
            f = ph[e] if sg > 0 else pl[e]; fila = [(l, h) for (l, h) in Zo if abs((l[e] if sg > 0 else h[e]) - f) < 0.002 and abs(l[1] - pl[1]) < 0.002 and h[u] - l[u] > 0.05]
            if not fila or any(l[u] < ph[u] - 0.01 and h[u] > pl[u] + 0.01 for (l, h) in fila): continue
            r = None
            for (l, h) in fila:
                if abs(h[u] - pl[u]) < 0.02 or abs(l[u] - ph[u]) < 0.02:
                    for d_ in (0.10, 0.25, 0.5, 0.9):
                        x = h[u] - d_ if abs(h[u] - pl[u]) < 0.02 else l[u] + d_
                        r = r or (pintura(l, h, e, u, sg, x) if l[u] < x < h[u] else None)
            if not r: continue
            z, a, b = r; y0, y1 = pl[1], pl[1] + 0.12; F = f + sg * 0.016; P = lambda uu, y, c: [c, y, uu] if e == 0 else [uu, y, c]
            frente = [P(pl[u], y0, F), P(ph[u], y0, F), P(ph[u], y1, F), P(pl[u], y1, F)]; tapa = [P(pl[u], y1, F), P(ph[u], y1, F), P(ph[u], y1, f), P(pl[u], y1, f)]
            for q, nor, tx in ((frente, np.eye(3)[e] * sg, (a, a, b, b)), (tapa, np.array([0, 1.0, 0]), (b, b, b, b))):
                for tr in ((0, 1, 2), (0, 2, 3)):
                    t = np.array([q[i] for i in tr]); w = np.array([tx[i] for i in tr])
                    if (np.cross(t[1] - t[0], t[2] - t[0]) @ nor) * GIRO < 0: t, w = t[::-1], w[::-1]
                    nuevos.setdefault(z, ([], [])); nuevos[z][0].append(t); nuevos[z][1].append(w)
            n_ += 1
    print(mid, "zócalos repuestos bajo ventanas:", n_); return {z: (np.array(v).reshape(-1, 3), np.array(t).reshape(-1, 2)) for z, (v, t) in nuevos.items()}
GIRO = 1.0                                                              # sentido de los triángulos del horneado (normal = (b − a) × (c − a) hacia afuera)
zoc = reponer_zocalos()
for zid, d in crudo.items():
    m = d.pop("malla"); v_, uv_ = reponer_nieve(zid, sanas[zid], Z[zid][1]);
    if zid in zoc: v_, uv_ = np.concatenate([v_, zoc[zid][0]]), np.concatenate([uv_, zoc[zid][1]])
    m["v"] = v_.reshape(-1); m["uv"] = uv_.reshape(-1); det = d.pop("det", []); partes = [var(36, m["v"], 3), var(35, m["uv"], 2)]; d["det"] = []
    for q in det: partes += [var(36, q["v"], 3), var(35, q["uv"], 2), var(35, q["uv2"], 2)]; d["det"].append(q["tex"]); dets.add(q["tex"])
    raw = b"".join(partes); open(os.path.join(dst, zid + ".bin"), "wb").write(gzip.compress(raw, 6, mtime=0)); d["bytes"] = len(raw); d["cortes"] = [len(p) for p in partes]
    im = Image.fromarray(Z[zid][2]); px += im.width * im.height
    o = os.path.join(dst, zid + ".webp"); importar(o, 2)
    if CURVA == 1.0 and not rep[zid]: shutil.copyfile(os.path.join(src, zid + ".webp"), o)          # byte a byte, sin recomprimir
    else: im = im.point(LUT); im.save(o, "WEBP", quality=92, method=4)
    b = os.path.join(dst, zid + "_b.webp"); im.resize((max(64, im.width // 8), max(64, im.height // 8)), Image.LANCZOS).save(b, "WEBP", quality=88, method=6); importar(b, 1)
    d["tri"] = (len(m["uv"]) + sum(len(q["uv"]) for q in det)) // 6; idx[zid] = {k: v for k, v in d.items() if k != "zona"}
if os.path.exists(os.path.join(src, "cielo.webp")):
    o = os.path.join(dst, "cielo.webp"); Image.open(os.path.join(src, "cielo.webp")).convert("RGB").resize((2048, 1024), Image.LANCZOS).save(o, "WEBP", quality=90, method=6); importar(o, 2)
# detalle: d = sqrt(razón / 4), razón = lineal(textura) / lineal(textura borrosa); en el juego: color = horneado · d² · 4
def borrosa(a, s):
    n = len(a); f = np.fft.fftfreq(n); g = np.exp(-2 * (np.pi * s) ** 2 * (f[:, None] ** 2 + f[None] ** 2)); return np.fft.ifft2(np.fft.fft2(a) * g).real
for t in sorted(dets):
    fu = next(f for f in (os.path.join(TEX, t, "diff.jpg"), os.path.join(TEX, "..", "..", "..", "hacienda", "tex", t, "diff.jpg")) if os.path.exists(f))
    a = np.asarray(Image.open(fu).convert("L").resize((512, 512), Image.LANCZOS), np.float64) / 255; lin = np.where(a > 0.04045, ((a + 0.055) / 1.055) ** 2.4, a / 12.92)
    r = lin / np.maximum(borrosa(lin, 40.0), 1e-4); r /= r.mean(); o = os.path.join(dst, "det_%s.webp" % t)
    Image.fromarray(np.uint8(np.clip(np.sqrt(np.clip(r, 0, 4) / 4) * 255, 0, 255))).convert("RGB").save(o, "WEBP", quality=90, method=6); importar(o, 2)
json.dump(idx, open(os.path.join(dst, "indice.json"), "w"), separators=(",", ":"), ensure_ascii=False)
if tmp: shutil.rmtree(tmp)
print(mid, "píxeles reparados:", sum(rep.values())); print(mid, len(idx), "zonas ·", sum(z["tri"] for z in idx.values()), "triángulos · %.0f Mpx ≈ %.0f MB en la placa · detalle: %s" % (px / 1e6, px / 1e6 * 0.667, ", ".join(sorted(dets)) or "no"))
