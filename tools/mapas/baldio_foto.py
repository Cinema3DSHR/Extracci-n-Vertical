"""Las imágenes del TERRENO BALDÍO → assets/mapas/s_baldio/h/
  python3 tools/mapas/baldio_foto.py hoja <carpeta>   hoja.webp: el pasto, de hojas de verdad (grass_medium_02 de Poly Haven, CC0, se baja sola a esa carpeta). 1024²: a la izquierda 8 hojas de 64 px
                                                      estiradas; a la derecha 4 manojos de 128 px para las matas lejanas. Todo opaco: la forma la da el triángulo.
  python3 tools/mapas/baldio_foto.py foto <carpeta>   foto.webp: el atlas de 4096 px de ancho con las caras que horneó Cinema3DSHR (prerender/baldio, Release baldio-<n>)"""
import json, os, sys, urllib.request
import numpy as np
from PIL import Image
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../.."); D = f"{R}/assets/mapas/s_baldio"
def hoja(C):
    f = C + "/hojas.jpg"
    if not os.path.exists(f):
        g = lambda x: urllib.request.urlopen(urllib.request.Request(x, headers={"User-Agent": "prerender-tool/1.0"}), timeout=60).read()
        open(f, "wb").write(g(json.loads(g("https://api.polyhaven.com/files/grass_medium_02"))["gltf"]["2k"]["gltf"]["include"]["textures/grass_medium_02_diff_2k.jpg"]["url"]))
    im = np.asarray(Image.open(f).convert("RGB"), np.float32); k = im.shape[0] / 1024; H = 1024; O = np.zeros((H, 1024, 3), np.float32)
    def estirar(x0, x1, y0, y1, w):                                      # endereza una hoja: cada fila, de borde a borde
        s = im[int(y0 * k):int(y1 * k), int(x0 * k):int(x1 * k)]; o = np.zeros((H, w, 3), np.float32); b = []
        for r in s: m = np.nonzero(r.max(1) > 42)[0]; b.append((m[0] + 1.5 * k / 2, m[-1] - 1.5 * k / 2) if len(m) > 4 else (b[-1] if b else (0, 1)))
        b = np.array(b); b = np.stack([np.convolve(np.pad(b[:, q], 8, "edge"), np.ones(17) / 17, "valid") for q in (0, 1)], 1)
        for y in range(H):
            q = y / (H - 1) * (len(s) - 1); i = int(q); x = np.linspace(b[i][0], b[i][1], w); a = np.floor(x).astype(int); t = (x - a)[:, None]; o[y] = s[i][a] * (1 - t) + s[i][np.minimum(a + 1, s.shape[1] - 1)] * t
        return o
    V = [estirar(28, 78, 420, 940, 64), estirar(148, 192, 300, 800, 64), estirar(366, 418, 300, 730, 64), estirar(925, 962, 300, 900, 64), estirar(690, 716, 260, 890, 64), estirar(816, 870, 290, 610, 64), estirar(925, 962, 250, 800, 64)[:, ::-1], estirar(366, 418, 330, 700, 64)[:, ::-1]]
    y = np.linspace(1, 0, H)[:, None, None]; r = np.random.default_rng(4); seco = np.array([182, 168, 132], np.float32); res = []
    for i, v in enumerate(V):
        x = np.linspace(-1, 1, 64)[None, :, None]; v = np.clip(v, 14, 255); v = v * (1 + 0.13 * np.tanh(x * 5)) * (1 - 0.22 * np.exp(-(x / 0.10) ** 2)) * (1 - 0.18 * np.abs(x) ** 6)      # el doblez: un lado más claro, el nervio hundido
        n = np.convolve(r.normal(size=H + 80), np.ones(81) / 9, "valid")[:, None, None]; s = np.clip((y - (0.70 + 0.10 * r.uniform(-1, 1)) + n * 0.05) / 0.28, 0, 1) ** 1.3 * (0.9 if i != 5 else 0.3)
        g = v.mean(2, keepdims=True) / max(v.mean(), 1); v = v * (1 - s) + seco * g * s; v = v * np.array([0.93, 0.97, 0.86]) * (0.74 if i == 5 else 1); res.append(np.clip(v, 0, 255))                                                                              # las puntas, secas
    for i, v in enumerate(res): O[:, i * 64:(i + 1) * 64] = v
    for m in range(4):                                                  # manojos: hojas finas una sobre otra, las de atrás oscuras
        o = np.linspace(1, 0, H)[:, None, None] * np.array([92, 84, 50]) * np.ones((1, 128, 1)) + np.array([22, 26, 12]); N = 40
        for q in range(N):
            v = res[r.integers(0, 8)]; w = r.integers(9, 17); luz = 0.38 + 0.72 * (q / N) ** 0.9; cx = r.uniform(-6, 134); inc = r.uniform(-16, 16); al = r.uniform(0.80, 1.0) if q > 8 else 1.0; s = np.asarray(Image.fromarray(v.astype("uint8")).resize((int(w), int(H * al)), Image.LANCZOS), np.float32) * luz
            for j in range(len(s)):
                yy = H - len(s) + j; t = 1 - j / len(s); x0 = int(cx + inc * t * t - w / 2); a = int(w * (0 if t < 0.55 else (t - 0.55) / 0.45 * 0.45)); xs = (np.arange(x0 + a, x0 + w - a)) % 128; o[yy, xs] = s[j, a:w - a]
        O[:, 512 + m * 128:512 + (m + 1) * 128] = o
    Image.fromarray(np.clip(O * 1.12, 0, 255).astype("uint8")).save(f"{D}/h/hoja.webp", quality=88, method=6)
def foto(C):
    A = json.load(open(D + "/armado.json")); o = np.zeros(((max(c[7] + c[9] for c in A["caras"]) + 7) // 4 * 4, 4096, 3), np.uint8)
    for c in A["caras"]:
        i = np.array(Image.open(f"{C}/{c[0]}.png").convert("RGB")); q = i.astype(int)
        if c[0][0] == "p": i[(q[..., 2] > q[..., 0] + 2) & (q[..., 2] > 60)] = (24, 19, 13)      # el cielo que se cuela entre los tablones: adentro es oscuro
        x, y, w, h = c[6:]; assert i.shape[:2] == (h, w), (c[0], i.shape, h, w); o[y - 4:y + h + 4, x - 4:x + w + 4] = np.pad(i, ((4, 4), (4, 4), (0, 0)), "edge")
    Image.fromarray(o).save(f"{D}/h/foto.webp", quality=88, method=6)
{"hoja": hoja, "foto": foto}[sys.argv[1]](sys.argv[2])
for n in ("hoja", "foto"):
    f = f"{D}/h/{n}.webp"
    if os.path.exists(f): print(n, os.path.getsize(f) // 1024, "KB")
    if os.path.exists(f) and not os.path.exists(f + ".import"): open(f + ".import", "w").write("[remap]\n\nimporter=\"texture\"\ntype=\"CompressedTexture2D\"\n\n[deps]\n\n[params]\n\ncompress/mode=2\ncompress/high_quality=false\nmipmaps/generate=true\nmipmaps/limit=-1\ndetect_3d/compress_to=0\n")
