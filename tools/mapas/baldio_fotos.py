"""El cielo y el roce del pasto del TERRENO BALDÍO (el roce, hecho con cuentas). El cielo es el de Represa.
Uso: python3 tools/mapas/baldio_fotos.py → assets/mapas/s_baldio/h/"""
import os, shutil, wave
import numpy as np
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../.."); D = f"{R}/assets/mapas/s_baldio/h"; os.makedirs(D, exist_ok=True)
shutil.copy(f"{R}/assets/mapas/represa/h/cielo.webp", f"{D}/cielo.webp")
# ROCE: muchos golpecitos de ruido agudo (hojas que se tocan) con una envolvente que sube y baja
S = 32000
for k in range(4):
    r = np.random.default_rng(40 + k); n = int(S * 0.55); s = np.zeros(n)
    for _ in range(90):
        p = int(np.clip(r.normal(0.42, 0.2), 0, 0.92) * n); m = min(int(S * r.uniform(0.006, 0.05)), n - p); q = r.normal(size=m); s[p:p + m] += q * np.exp(-np.arange(m) / (m * 0.25)) * r.uniform(0.1, 1)
    F = np.fft.rfft(s); h = np.fft.rfftfreq(n, 1 / S); F *= (h / 1800) ** 1.2 / (1 + (h / 1800) ** 1.2) / (1 + (h / 6500) ** 2.5); s = np.fft.irfft(F, n) * np.sin(np.pi * np.arange(n) / n) ** 0.6; s *= 0.5 / abs(s).max()
    w = wave.open(f"{D}/roce_{k}.wav", "wb"); w.setparams((1, 2, S, 0, "NONE", "")); w.writeframes((s * 32767).astype("<i2").tobytes()); w.close()
