"""Texturas repetidas y el roce del pasto del TERRENO BALDÍO, hechos con cuentas (sin imágenes ni sonidos de nadie). El cielo es el de Represa.
Uso: python3 tools/mapas/baldio_fotos.py → assets/mapas/s_baldio/h/"""
import os, shutil, wave
import numpy as np
from PIL import Image
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../.."); D = f"{R}/assets/mapas/s_baldio/h"; os.makedirs(D, exist_ok=True); N = 512
def ruido(sem, ex=1.6, ax=1.0, ay=1.0):                                 # que se repite sin costura
    r = np.random.default_rng(sem); f = np.fft.fft2(r.normal(size=(N, N))); k = np.fft.fftfreq(N) * N; q = np.sqrt((k[None] * ax) ** 2 + (k[:, None] * ay) ** 2); q[0, 0] = 1
    g = np.real(np.fft.ifft2(f / q ** ex)); return (g - g.mean()) / g.std()
def guardar(n, v, c): Image.fromarray((np.clip(v[..., None] * np.array(c), 0, 1) * 255).astype("uint8")).save(f"{D}/{n}.webp", quality=88)
y, x = np.mgrid[0:N, 0:N]
# bloques: 1,6 × 1,6 m = 4 × 8 bloques de 40 × 20 cm, trabados
f = y // 64; u = (x + (f % 2) * 64) % 512; col = u // 128; r = np.random.default_rng(3); tono = r.uniform(-0.05, 0.05, (8, 4))[f, col]
bx = np.minimum(u % 128, 127 - u % 128); by = np.minimum(y % 64, 63 - y % 64); j = np.minimum(bx, by)
v = 0.50 + tono + ruido(1) * 0.028 + ruido(2, 0.5) * 0.028; poro = ruido(4, 0.7) > 2.1; v = np.where(poro, v - 0.10, v)
v = np.where(j < 3, 0.36 + ruido(5, 0.6) * 0.02, v + np.where(j == 3, 0.06, 0)); v *= 1 - 0.10 * np.clip(ruido(6, 2.0), 0, 2)          # chorreaduras y manchas
guardar("bloques", v, (1.0, 0.99, 0.95))
# tablones de pino: 2 × 2 m; cada fila de 12,5 cm es un tablón
f = y // 32; r = np.random.default_rng(8); t = r.uniform(-0.09, 0.09, 16)[f]; veta = ruido(9, 1.3, 7.0, 0.5); corr = np.take_along_axis(veta, (x + f * 97) % N, axis=1)
v = 0.70 + t + corr * 0.055 + ruido(10, 0.5, 4, 0.4) * 0.02; b = np.minimum(y % 32, 31 - y % 32); v = np.where(b < 2, 0.20, np.where(b < 4, v * 0.84, v))
for k in range(26):
    cx, cy = r.integers(0, N), r.integers(0, 16) * 32 + r.integers(9, 23); d = np.hypot(np.minimum(abs(x - cx), N - abs(x - cx)) / 1.5, y - cy); v = np.where((d < 5) & (b > 2), v * (0.52 + 0.08 * d), v)
guardar("tablones", v, (1.0, 0.78, 0.52))
v = 0.33 + ruido(11, 1.4) * 0.045 + ruido(12, 0.6) * 0.035; guardar("tierra", v, (1.05, 0.90, 0.66))
shutil.copy(f"{R}/assets/mapas/represa/h/cielo.webp", f"{D}/cielo.webp")
# ROCE: muchos golpecitos de ruido agudo (hojas que se tocan) con una envolvente que sube y baja
S = 32000
for k in range(4):
    r = np.random.default_rng(40 + k); n = int(S * 0.55); s = np.zeros(n)
    for _ in range(90):
        p = int(np.clip(r.normal(0.42, 0.2), 0, 0.92) * n); m = min(int(S * r.uniform(0.006, 0.05)), n - p); q = r.normal(size=m); s[p:p + m] += q * np.exp(-np.arange(m) / (m * 0.25)) * r.uniform(0.1, 1)
    F = np.fft.rfft(s); h = np.fft.rfftfreq(n, 1 / S); F *= (h / 1800) ** 1.2 / (1 + (h / 1800) ** 1.2) / (1 + (h / 6500) ** 2.5); s = np.fft.irfft(F, n) * np.sin(np.pi * np.arange(n) / n) ** 0.6; s *= 0.5 / abs(s).max()
    w = wave.open(f"{D}/roce_{k}.wav", "wb"); w.setparams((1, 2, S, 0, "NONE", "")); w.writeframes((s * 32767).astype("<i2").tobytes()); w.close()
