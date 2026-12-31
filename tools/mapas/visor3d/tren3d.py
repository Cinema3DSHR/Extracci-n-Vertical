"""El tren para caminarlo en el navegador, antes de hornear (geometría real, luces de prueba). Correr desde Cinema3DSHR/prerender/mapas, con SALIDA = carpeta que tiene malla/ (hornear.py modo malla).
   SALIDA=<carpeta> python3 <juego>/tools/mapas/visor3d/tren3d.py"""
import base64, io, json, math, os, sys, zlib
import numpy as np
from PIL import Image, ImageFilter
T = os.environ["SALIDA"]; AQUI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, ".")
import materiales as Q
d = json.load(open(T + "/malla/tren_carga.json")); A = np.fromfile(T + "/malla/tren_carga.bin", np.float32).reshape(-1, 3, 5); S = json.load(open("datos/tren_carga.json"))
tex, sig, mats, bl, k, n0 = [], [], [], [], 0, 0
def capa(l, x):
    if x not in l: l.append(x)
    return l.index(x)
for m in d["mats"]:
    t = A[k:k + m["tri"]]; k += m["tri"]; b, _, x = m["n"].partition("#")
    if b == "acero_brillo": t = t[np.linalg.norm(t - np.roll(t, 1, 1), axis=2).max(1) > 0.052]      # remaches y tornillos: fuera, sólo en este visor
    if not len(t): continue
    f = "recursos/textos/%s.png" % x.split("_")[1].split("@")[0] if x.startswith("pint") else m["tex"]
    o = {"c": [round(float(v), 3) for v in m["c"]], "n": len(t) * 3, "o": n0, "t": -1, "s": -1, "r": 1, "e": m["em"], "k": 0.3 if b in ("acero_brillo", "acero_cepillado", "alu_bandeja") else 0.06 if b.startswith("tren_") else 0, "roja": {"baliza_roja": 1, "lucarna": 2}.get(b, 0), "fr": int(b == "franja_peligro")}
    if f and os.path.exists(f): o["s"] = capa(sig, f); o["pint"] = int(x.startswith("pint"))
    elif b in Q.T: o["t"] = capa(tex, Q.T[b][0]); o["r"] = Q.T[b][2]
    elif b in Q.COL: o["c"] = [round(v ** 1.6, 3) for v in o["c"]]
    n0 += len(t) * 3; mats.append(o); v = np.zeros((len(t) * 3, 6), np.int16); v[:, :3] = np.round(t[:, :, :3].reshape(-1, 3) * 400); v[:, 4:] = np.round(np.clip(t[:, :, 3:].reshape(-1, 2), -1, 2) * 10000); bl.append(v)
V = np.concatenate(bl); print("triángulos", len(V) // 3)
X0, W, H, C = S["x0"], int(S["rect"][2] * 10), 160, 0.1; XX, ZZ = np.meshgrid(X0 - 2 + (np.arange(W) + .5) * C, -8 + (np.arange(H) + .5) * C)
alt = np.zeros((H, W), np.float32); ram = np.zeros((H, W), np.float32); arr = np.zeros((H, W), bool); aba = np.zeros((H, W), bool)
for f in S["pisos"]:
    g = (XX >= f["x"]) & (XX <= f["x"] + f["w"]) & (ZZ >= f["z"]) & (ZZ <= f["z"] + f["d"]); (arr if f["y"] > 1 else aba)[g] = True
for r in S["rampas"]:
    a, b = r["desde"], r["hasta"]; x0, z0, x1, z1 = r["rect"]; g = (XX >= x0) & (XX <= x1) & (ZZ >= z0) & (ZZ <= z1); ram[g] = (a[1] + (XX - a[0]) / (b[0] - a[0]) * (b[1] - a[1]))[g]
b0, b1, br = ~aba, ~arr, ram <= 0
for p in S["partes"]:
    if not p.get("solid") or "t" not in p: continue
    r = math.radians(p.get("rot", 0)); x, z = XX - p["c"][0], ZZ - p["c"][1]; a = np.abs(x * math.cos(r) + z * math.sin(r)); c = np.abs(-x * math.sin(r) + z * math.cos(r)); w, h, q = p["t"]; y0, y1 = p["y0"], p["y0"] + h; g = (a < w / 2 + .26) & (c < q / 2 + .26)
    for bb, y in ((b0, 0), (b1, 2.75)):
        if y0 < y + 1.6 and y1 > y + .4: bb |= g
    br |= g & (y0 < ram + 1.6) & (y1 > ram + .4)
    if not p.get("solo_jugador") and y0 < 2.2 and h > .3: g = (a < w / 2) & (c < q / 2); alt[g] = np.maximum(alt[g], min(y1, 3))
bor = lambda a, r: np.asarray(Image.fromarray(np.uint8(np.clip(a / 3, 0, 1) * 255)).filter(ImageFilter.GaussianBlur(r))); som = np.dstack([bor(alt, 3.2), bor(alt, 11), bor(arr * 3.0, 7)]); pas = np.dstack([b0 * 255, b1 * 255, np.where(br, 0, np.clip(ram * 80, 1, 255))]).astype(np.uint8)
def b64(im, f, **k): o = io.BytesIO(); im.save(o, f, **k); return "data:image/%s;base64," % f.lower() + base64.b64encode(o.getvalue()).decode()
P = lambda n: next(p for p in ("recursos/tex/%s/diff.jpg" % n, "../hacienda/tex/%s/diff.jpg" % n) if os.path.exists(p))
def lum(n): a = np.asarray(Image.open(P(n)).convert("L").resize((1024, 1024)), np.float32); return Image.fromarray(np.uint8(np.clip(a / a.mean() * 110, 0, 255)))
po = []                                                                # portón abierto de cada vagón: +x al sur, −x al norte
for i in range(8):
    q = [p for p in S["partes"] if p.get("solo_jugador") and abs(p["t"][0] - 4.0) < .01 and abs(abs(p["c"][1]) - 6.09) < .02 and i * 20 <= p["c"][0] - X0 < i * 20 + 18]; po += [math.copysign(q[0]["c"][0] - X0 - i * 20, q[0]["c"][1]) if q else 0, 0]
J = {"mats": mats, "tex": [b64(lum(n), "JPEG", quality=78) for n in tex], "sig": [b64(Image.open(f).convert("RGBA").resize((512, 256)), "WEBP", quality=82) for f in sig], "som": b64(Image.fromarray(som), "PNG"), "pasos": b64(Image.fromarray(pas), "PNG"), "w": W, "x0": X0, "po": po, "vag": [a["n"].upper() for a in S["ambientes"]]}
h = open(AQUI + "/tren3d.html").read().replace("/*DATOS*/", "const J=" + json.dumps(J, separators=(",", ":")) + ';const B="' + base64.b64encode(zlib.compress(V.tobytes(), 9)).decode() + '";'); open(T + "/tren_3d.html", "w").write(h); print(len(h) // 1024, "KB", len(tex), "texturas", len(sig), "carteles", po)
