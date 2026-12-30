#!/usr/bin/env python3
"""Tomas de avion_y_musica.py → lazos OGG sin corte (el final se cruza con el principio) y nivelados. Uso: avion_lazos.py <tomas> <salida>"""
import subprocess, sys, numpy as np
SR = 44100; F = ["-ac", "2", "-ar", str(SR), "-f", "f32le"]
Q = {"avion_motores": (3.0, -24, 1, 3, 0), "avion_viento": (3.0, -24, 1, 3, 0), "avion_cruje": (1.5, -27, 1, 3, 0), "musica_menu_a": (3.0, -20, 2, 4, 1), "musica_menu_b": (3.0, -20, 2, 4, 1)}      # cruce, nivel, canales, calidad, ¿recortar silencio?
for n, (cr, ni, ca, q, rec) in Q.items():
    x = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", f"{sys.argv[1]}/{n}.mp3", *F, "-"], capture_output=True, check=True).stdout, np.float32).reshape(-1, 2).astype(float)
    if rec:
        e = np.sqrt(np.convolve((x ** 2).mean(1), np.ones(SR // 2) / (SR // 2), "same")); s = np.nonzero(e > 0.12 * np.percentile(e, 90))[0]; x = x[s[0]:s[-1]]
    else: x = x[int(SR * .4):-int(SR * .4)]
    c = int(SR * cr); t = np.linspace(0, np.pi / 2, c)[:, None]; y = np.concatenate([x[-c:] * np.cos(t) + x[:c] * np.sin(t), x[c:-c]]); y *= 10 ** (ni / 20) / np.sqrt((y * y).mean()); p = abs(y).max(); y = np.where(abs(y) < .7, y, np.sign(y) * (.7 + .27 * np.tanh((abs(y) - .7) / .27)))
    o = f"{sys.argv[2]}/{n}.ogg"; subprocess.run(["ffmpeg", "-v", "error", "-y", *["-f", "f32le", "-ar", str(SR), "-ac", "2"], "-i", "-", "-ac", str(ca), "-c:a", "libvorbis", "-q:a", str(q), o], input=y.astype("<f4").tobytes(), check=True)
    print(n, "%.1f s · pico %.2f · %d KB" % (len(y) / SR, p, len(open(o, "rb").read()) // 1024))
