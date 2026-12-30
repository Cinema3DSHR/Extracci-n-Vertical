"""El cielo del AVIÓN para el juego (assets/mapas/avion/h): cielo.webp = la foto de cielo CC0 con la que se horneó (Poly Haven), con el sol en el mismo lugar; nubes.webp = el mar de nubes
visto desde arriba, que se repite sin costura y corre hacia la cola (systems/map/vuelo.gd). Uso: blender -b --factory-startup -P tools/mapas/avion_cielo.py -- <kloofendal….hdr>"""
import bpy, json, os, subprocess, sys
import numpy as np
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../.."); D = R + "/assets/mapas/avion/h"; os.makedirs(D, exist_ok=True)
def guardar(a, n, q):
    h, w = a.shape[:2]; im = bpy.data.images.new("s", w, h); b = np.ones((h, w, 4), "f4"); b[:, :, :3] = np.clip(a, 0, 1)[::-1]; im.pixels.foreach_set(b.ravel()); im.file_format = "PNG"; im.filepath_raw = "/tmp/_s.png"; im.save()
    subprocess.run(["python3", "-c", "import sys; from PIL import Image; Image.open('/tmp/_s.png').convert('RGB').save(sys.argv[1], 'WEBP', quality=int(sys.argv[2]), method=6)", f"{D}/{n}.webp", str(q)], check=True); os.remove("/tmp/_s.png")
im = bpy.data.images.load(sys.argv[-1]); W, H = im.size; a = np.empty(W * H * 4, "f4"); im.pixels.foreach_get(a); a = a.reshape(H, W, 4)[::-1, :, :3]; sol = int(np.unravel_index(a.sum(2).argmax(), (H, W))[1])
az = json.load(open(R + "/assets/mapas/avion/mapa.json"))["cielo"]["azimut"]; n = 2048; k = W // n; a = a[:k * n // 2, :k * n].reshape(n // 2, k, n, k, 3).mean((1, 3)); a = np.roll(a, int(round(((az + 180) % 360 / 360 - sol / W) * n)), 1)
a = a * 1.5; a = a * (1 + a / 9) / (1 + a); g = np.clip(a, 0, 1) ** (1 / 2.2); m = g.mean(2, keepdims=True); g = m + (g - m) * 1.25                 # tono limpio y vivo, sin velo
hor = g[n // 4 - 12:n // 4 - 2].mean((0, 1)); hor = hor * .35 + np.array([.80, .88, .97]) * .65; y = (np.arange(n // 2) - n // 4) / (n // 4); t = np.clip((y + .06) / .06, 0, 1)[:, None, None]; g = g * (1 - t) + hor * t; guardar(g, "cielo", 88)
N = 1024; rng = np.random.default_rng(5); f = np.fft.fftfreq(N)[:, None] * N; r = np.hypot(f, f.T); r[0, 0] = 1
def ruido(b, lo, hi): e = r ** -b * (r >= lo) * (r <= hi); x = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * e).real; return (x - x.mean()) / x.std()
grande = ruido(1.9, 2, 14); h = np.zeros((N, N)); yy, xx = np.mgrid[0:N, 0:N]                                                                        # copos: medias esferas apoyadas una sobre otra
for r0, r1, cuantas, piso in ((34, 70, 420, -.15), (16, 34, 1900, -.35), (7, 15, 5200, -.5)):
    for _ in range(cuantas):
        x, y = rng.integers(0, N, 2); g_ = grande[y, x]
        if g_ < piso: continue
        q = rng.uniform(r0, r1) * min(1, .55 + .5 * (g_ - piso)); m = int(q) + 1; jy = np.arange(y - m, y + m + 1) % N; jx = np.arange(x - m, x + m + 1) % N; d = np.arange(-m, m + 1) ** 2; e = q * q - d[:, None] - d[None]
        z = np.where(e > 0, np.sqrt(np.maximum(e, 0)) * .85 + 14 * max(g_, -.4) + (0 if r0 > 30 else h[y, x] * .55), 0); a_ = h[np.ix_(jy, jx)]; h[np.ix_(jy, jx)] = np.maximum(a_, z)
wx, wy = ruido(1.7, 5, 160) * 7, ruido(1.7, 5, 160) * 7; h = h[(yy + wy).astype(int) % N, (xx + wx).astype(int) % N]; h = np.where(h > 2, np.maximum(h + ruido(1.5, 14, 250) * 2.6, 2.1), h)      # que no parezcan bolitas
F2 = lambda x, sg: np.fft.ifft2(np.fft.fft2(x) * np.exp(-2 * (np.pi * sg * r / N) ** 2)).real
al = np.clip(F2((h > 2).astype(float), 3.0) * 1.5 - .25, 0, 1)[..., None]; b1 = F2(h, 2.6); b2 = F2(h, 14); dx = np.roll(b1, -1, 1) - np.roll(b1, 1, 1); dy = np.roll(b1, -1, 0) - np.roll(b1, 1, 0); s = np.clip(.62 + (dx * .5 + dy * .7) * .28 + (b1 - b2) * .010, 0, 1)
som = np.array([.66, .76, .92]); blanco = np.array([1, 1, 1.0]); mar = np.array([.24, .46, .74]); c = som + (blanco - som) * s[..., None]; guardar(mar * (1 - al) + c * al, "nubes", 86); print("HOR", [round(float(v), 3) for v in hor])
