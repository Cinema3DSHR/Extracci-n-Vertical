"""REACOMODA los atlas ya horneados de los mapas de partidas rápidas: entre un tercio y dos tercios de cada imagen no lo usa ningún triángulo (huecos del
desplegado y caras que nunca se ven, ver_rapidas.py recortar). Cada isla de uv se copia tal cual, sin girar ni cambiar de tamaño, con su borde de MARGEN
píxeles, a un atlas ajustado (rectangular, lados múltiplos de 64 y 16). Lo que se ve es el mismo píxel; el mapa baja y ocupa menos memoria.
  python3 tools/mapas/reempaquetar.py <id|lab> [--contar]      (después: godot --headless --import)
  python3 tools/mapas/reempaquetar.py nightfall/<módulo> …      MERIDIANO: además la imagen con la luz apagada (_x, a la mitad), con las islas en el mismo lugar
Orden al rehacer un mapa: preparar.py → ver_rapidas.py recortar → esto → ver_rapidas.py celdas → juego_rapidas.py. Pasarlo dos veces no gana nada."""
import gzip, json, os, struct, sys
import numpy as np
from concurrent.futures import ProcessPoolExecutor
from PIL import Image
from scipy.ndimage import maximum_filter1d

MARGEN = {"lab": 5}                 # píxeles de borde de cada isla (los otros, 3): LAB-02 se horneó con 10 entre dos y los otros con 1 o 2; nunca menos que eso
GRANDE = 12                         # y una de 12 × 14 píxeles o más, 1/12 de su lado corto, hasta 14
RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))


def islas(uv, w, h):
    """qué isla es cada triángulo: los que comparten un vértice de uv (a 1/16 de píxel)"""
    k = np.round(uv * [w * 16, h * 16]).astype(np.int64); _, ix = np.unique(k[:, 0] * (1 << 24) + k[:, 1], return_inverse=True); t = ix.reshape(-1, 3); g = np.arange(ix.max() + 1)
    while True:
        n = g.copy(); np.minimum.at(n, t.reshape(-1), np.repeat(g[t].min(1), 3)); n = n[n]
        if (n == g).all(): return np.unique(g[t[:, 0]], return_inverse=True)[1]
        g = n


def acomodar(s, W, orden):
    """línea de horizonte, de la más alta a la más baja: dónde va cada caja y hasta dónde llega"""
    pos = np.zeros((len(s), 2), int); H = np.zeros(W, int)
    for i in orden:
        w, h = s[i]; m = maximum_filter1d(H, w, origin=-(w // 2))[:W - w + 1] if w > 1 else H; x = int(np.argmin(m)); y = m[x]; pos[i] = x, y; H[x:x + w] = y + h
    return pos, int(H.max())


def uno(a):
    d, pre, id, cab, margen, contar = a; f = f"{d}{pre}{id}"; im = Image.open(f + ".webp").convert("RGB"); w, h = im.size
    raw = bytearray(gzip.decompress(open(f + ".bin", "rb").read())); C = cab.get("cortes"); L = []
    if C:                                                          # vértices, uv y, por textura de detalle, vértices, uv del atlas y uv de la textura
        o = np.concatenate([[0], np.cumsum(C)]).astype(int); L = [o[1]] + [o[k] for k in range(3, len(C), 3)]
    else: L = [8 + struct.unpack_from("<I", raw, 4)[0] * 12]
    T = []
    for q in L:
        ti, n = struct.unpack_from("<II", raw, q); assert ti & 0xffff == 35, (id, ti); T.append((q + 8, n))
    uv = np.concatenate([np.frombuffer(raw, "<f4", n * 2, q).reshape(-1, 2) for q, n in T]).astype(float)
    if not len(uv): return id, w * h, w * h, None
    g = islas(uv, w, h); p = (uv * [w, h]).reshape(-1, 3, 2); N = g.max() + 1; lo = np.full((N, 2), 1e9); hi = np.full((N, 2), -1e9); np.minimum.at(lo, g, p.min(1)); np.maximum.at(hi, g, p.max(1))
    d0 = np.floor(lo + 1e-3).astype(int); d1 = np.maximum(np.ceil(hi - 1e-3).astype(int), d0 + 1)
    mg = np.clip((d1 - d0).min(1) // GRANDE, margen, 14)[:, None]        # las grandes (pisos y paredes, que se ven de lejos) llevan más borde
    X = Image.open(f + "_x.webp").convert("RGB") if os.path.exists(f + "_x.webp") else None; G = 4 if X else 2         # de a pares: el WebP guarda el color cada 2 píxeles; con luz apagada, de a cuatro (va a la mitad)
    if X and (X.width * 2, X.height * 2) != (w, h): return id, w * h, w * h, None
    lo = (np.floor(lo + 1e-3).astype(int) - mg) // G * G; s = (np.ceil(hi - 1e-3).astype(int) + mg - lo + G - 1) // G * G
    ar = np.prod(s, 1).sum(); mejor = None; A = np.asarray(im)
    tono = A[np.clip((d0[:, 1] + d1[:, 1]) // 2, 0, h - 1), np.clip((d0[:, 0] + d1[:, 0]) // 2, 0, w - 1)].astype(float); tono = np.floor(tono @ [.3, .59, .11] / 32) * 1000 + tono @ [1, 0, -1]
    orden = np.lexsort((tono, -(s[:, 1] // 6)))                       # las de alto parecido, juntas por color: lo poco que se mezcla de lejos no se nota
    for k in (.94, 1.0, 1.06, 1.14, 1.3, *([ar * q / s[:, 1].max() / np.sqrt(ar * 1.05) for q in (1.04, 1.12, 1.25)] if s[:, 1].max() > np.sqrt(ar) else [])):      # con una isla larguísima (un riel, un cable), angosto
        W = int(np.ceil(max(np.sqrt(ar * 1.05) * k, s[:, 0].max()) / 64) * 64)
        if W > 4096: continue
        P, H = acomodar(s, W, orden); H = (H + 15) // 16 * 16
        if H <= 4096 and (mejor is None or W * H < mejor[1] * mejor[2]): mejor = P, W, H
    P, W, H = mejor
    if W * H > w * h * .96: return id, w * h, w * h, None             # no vale la pena
    if not contar:
        B = np.zeros((H, W, 3), np.uint8); B[:] = A.reshape(-1, 3).mean(0)
        for i in range(N):
            x, y = P[i]; a_, b_ = s[i]; B[y:y + b_, x:x + a_] = A[np.clip(np.arange(lo[i, 1], lo[i, 1] + b_), max(d0[i, 1], 0), min(d1[i, 1], h) - 1)[:, None], np.clip(np.arange(lo[i, 0], lo[i, 0] + a_), max(d0[i, 0], 0), min(d1[i, 0], w) - 1)[None]]       # el borde repite el color de la isla: de lejos no se le mezcla la de al lado
        nu = ((p + (P - lo)[g][:, None]) / [W, H]).reshape(-1, 2).astype("<f4"); o = 0
        for q, n in T: raw[q:q + n * 8] = nu[o:o + n].tobytes(); o += n
        open(f + ".bin", "wb").write(gzip.compress(bytes(raw), 9, mtime=0)); im = Image.fromarray(B); im.save(f + ".webp", "WEBP", quality=96, method=4)
        im.resize((max(64, W // 8), max(64, H // 8)), Image.LANCZOS).save(f + "_b.webp", "WEBP", quality=88, method=6)
        if X:
            A = np.asarray(X); B = np.zeros((H // 2, W // 2, 3), np.uint8); B[:] = A.reshape(-1, 3).mean(0)
            for i in range(N):
                x, y = P[i] // 2; a_, b_ = s[i] // 2; r0 = np.maximum(d0[i] // 2, 0); r1 = np.minimum((d1[i] + 1) // 2, [w // 2, h // 2]); q = lo[i] // 2
                B[y:y + b_, x:x + a_] = A[np.clip(np.arange(q[1], q[1] + b_), r0[1], r1[1] - 1)[:, None], np.clip(np.arange(q[0], q[0] + a_), r0[0], r1[0] - 1)[None]]
            im = Image.fromarray(B); im.save(f + "_x.webp", "WEBP", quality=96, method=4)
            im.resize((max(64, W // 8), max(64, H // 8)), Image.LANCZOS).save(f + "_xb.webp", "WEBP", quality=88, method=6)
    return id, w * h, W * H, [W, H]


def mapa(m, contar=False):
    d, pre = (f"{RAIZ}/assets/laboratorio/horneado/", "lab_") if m == "lab" else (f"{RAIZ}/assets/mapas/{m}/h/", ""); I = json.load(open(d + "indice.json")); Zs = [k for k, v in I.items() if isinstance(v, dict) and "bytes" in v]
    with ProcessPoolExecutor(int(os.environ.get("PROC", 3))) as ex: R = list(ex.map(uno, [(d, pre, k, I[k], MARGEN.get(m, 3), contar) for k in Zs]))
    for id, _, _, t in R:
        if t: I[id]["atlas"] = max(t); I[id]["lados"] = t
    if not contar: json.dump(I, open(d + "indice.json", "w"), ensure_ascii=False, separators=(",", ":"))
    a, b = sum(r[1] for r in R), sum(r[2] for r in R); print(f"{m}: {a / 1e6:.0f} → {b / 1e6:.0f} millones de píxeles ({a * 2 / 3e6:.0f} → {b * 2 / 3e6:.0f} MB en la placa) · {sum(r[3] is not None for r in R)} de {len(R)}", flush=True)
    return a, b


if __name__ == "__main__":
    T = [mapa(m, "--contar" in sys.argv) for m in sys.argv[1:] if not m.startswith("--")]
    if len(T) > 1: print("total %.0f → %.0f millones de píxeles" % (sum(t[0] for t in T) / 1e6, sum(t[1] for t in T) / 1e6))
