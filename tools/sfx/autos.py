"""Sonidos de los AUTOS PARA ESCAPAR, hechos con las capas de motor del SimCars del dueño (sintéticas: SimCars-Extreme/tools/godot/make_engine_audio.py) y burro de arranque
sintetizado. Sin gasto de créditos.   python3 tools/sfx/autos.py <carpeta samples de SimCars-Extreme>   → assets/sonidos/nf_auto_*.wav (mono, 32 kHz)"""
import os, sys, wave
import numpy as np
SR = 32000; SAL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "sonidos"); REF = [32, 55, 95, 160, 270, 450, 750]; rg = np.random.default_rng(47)
def leer(f):
    w = wave.open(f); a = np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(float) / 32768; a = a.reshape(-1, w.getnchannels()).mean(1); return a, w.getframerate()
ON = [leer(os.path.join(sys.argv[1], "eng_on%d.wav" % i)) for i in range(7)]; OFF = [leer(os.path.join(sys.argv[1], "eng_off%d.wav" % i)) for i in range(7)]; CHI = leer(os.path.join(sys.argv[1], "squeal.wav"))
def motor(f, carga):
    """f = frecuencia de encendido por muestra (Hz), carga 0…1: mezcla las dos capas vecinas, cada una leída a la velocidad que toca."""
    y = np.zeros(len(f)); lf = np.log2(np.clip(f, REF[0], REF[-1])); lr = np.log2(REF)
    for i in range(7):
        g = np.clip(1 - np.abs(lf - lr[i]) / np.where(lf < lr[i], lr[i] - lr[max(i - 1, 0)] or 1, lr[min(i + 1, 6)] - lr[i] or 1), 0, 1) ** 0.5
        if g.max() == 0: continue
        for capa, k in ((ON, carga), (OFF, 1 - carga)):
            a, sr = capa[i]; p = np.cumsum(f / REF[i] * sr / SR) % (len(a) - 1); n = p.astype(int); y += g * k * (a[n] * (1 - p + n) + a[n + 1] * (p - n))
    return y
def pasa(x, lo, hi): X = np.fft.rfft(x); q = np.fft.rfftfreq(len(x), 1 / SR); X[(q < lo) | (q > hi)] = 0; return np.fft.irfft(X, len(x))
def burro(s, final):
    """El burro de arranque girando sin que prenda: el zumbido del piñón y las compresiones."""
    t = np.arange(int(s * SR)) / SR; vel = 1 - 0.18 * np.exp(-t * 6) - 0.10 * t / s; giro = np.cumsum(9.2 * vel) / SR; comp = 0.5 + 0.5 * np.sin(2 * np.pi * giro) ** 3; tono = np.cumsum(212 * vel * (1 - 0.12 * comp)) / SR
    y = 0.34 * (2 * (tono % 1) - 1) + 0.2 * np.sign(np.sin(4 * np.pi * tono)) + 0.35 * pasa(rg.normal(0, 1, len(t)), 500, 2600); y = pasa(y, 90, 3600) * (0.42 + 0.58 * comp)
    e = np.minimum(1, t / 0.03) * np.minimum(1, (s - t) / 0.12); g = 0.35 * np.sin(2 * np.pi * 74 * t) * np.exp(-t * 26)          # el golpe del solenoide
    if final: y *= np.where(t > s - 0.25, np.clip((s - t) / 0.25, 0, 1), 1)
    return y * e * 0.55 + g
def guardar(n, y, db):
    y = pasa(y, 35, 15000); m = np.sqrt(np.mean(y ** 2)); y = y * 10 ** (db / 20) / m; y = np.tanh(y * 1.05) / 1.05; y *= min(1, 0.94 / np.abs(y).max()); y[:64] *= np.linspace(0, 1, 64); y[-400:] *= np.linspace(1, 0, 400)
    w = wave.open(os.path.join(SAL, n + "_0.wav"), "wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((y * 32767).astype("<i2").tobytes()); w.close(); print("%-18s %.2f s  pico %.2f  rms %.1f dB" % (n, len(y) / SR, np.abs(y).max(), 20 * np.log10(np.sqrt(np.mean(y ** 2)))))
def en(y, x, t): i = int(t * SR); y[i:i + len(x)] += x[:len(y) - i]
# arranque: dos intentos que no agarran, silencio… y el tercero prende. Dura lo mismo que auto_escape.gd ARRANCA_S
D = 8.6; y = np.zeros(int(D * SR)); en(y, burro(1.55, False), 0.15); en(y, burro(1.9, False), 2.35); en(y, burro(1.15, True), 5.0)
t = np.arange(int((D - 6.0) * SR)) / SR; rpm = 700 + 2300 * np.clip(t / 0.35, 0, 1) * np.exp(-np.clip(t - 0.45, 0, 9) * 2.6) + 260 * np.clip(t / 0.3, 0, 1) + 1500 * np.exp(-((t - 1.75) / 0.22) ** 2); m = motor(rpm / 60 * 2.6, np.clip(0.35 + (np.gradient(rpm) * SR / 9000), 0, 1)); en(y, m / np.abs(m).max() * 0.95 * np.clip(t / 0.12, 0, 1), 6.0); guardar("nf_auto_arranque", y, -17)
# salida: primera, segunda y tercera, con la goma chillando al arrancar y en la curva; se va alejando
D = 8.0; t = np.arange(int(D * SR)) / SR; cambios = [0, 1.75, 4.1, D]; rpm = np.zeros(len(t))
for i in range(3): k = (t >= cambios[i]) & (t < cambios[i + 1]); u = (t[k] - cambios[i]) / (cambios[i + 1] - cambios[i]); rpm[k] = [1500, 3100, 3300][i] + [4000, 2500, 1700][i] * u ** 0.8
corte = np.ones(len(t))
for c in cambios[1:3]: corte *= 1 - 0.7 * np.exp(-((t - c) / 0.07) ** 2)
r = np.convolve(np.pad(rpm, 600, "edge"), np.ones(1201) / 1201, "valid"); y = motor(r / 60 * 2.6, corte); y = y / np.abs(y).max() * corte * 0.9; a, sr = CHI; p = (np.arange(len(t)) * sr / SR).astype(int) % len(a); y += a[p] / max(np.abs(a).max(), 1e-6) * 0.28 * (np.exp(-((t - 0.45) / 0.38) ** 2) + 0.7 * np.exp(-((t - 1.55) / 0.3) ** 2)); y *= np.clip((D - t) / 2.6, 0, 1) ** 0.7; guardar("nf_auto_sale", y, -16)
# el portón de chapa que revienta: golpe grave, chapa que resuena y pedazos que caen
t = np.arange(int(2.4 * SR)) / SR; y = 1.6 * np.sin(2 * np.pi * (62 * t + 9 * np.exp(-t * 18))) * np.exp(-t * 9) + 1.3 * pasa(rg.normal(0, 1, len(t)), 200, 5200) * np.exp(-t * 11)
for f in (187, 263, 411, 598, 877, 1240, 1733, 2310): y += 0.3 * (400 / (f + 250)) ** 0.5 * np.sin(2 * np.pi * f * (1 + rg.uniform(-0.01, 0.01)) * t + rg.uniform(0, 6)) * np.exp(-t * rg.uniform(3.2, 7.5))
for c in rg.uniform(0.18, 1.7, 13): k = t > c; u = t[k] - c; y[k] += (0.5 * pasa(rg.normal(0, 1, k.sum()), 900, 6500) + 0.35 * np.sin(2 * np.pi * rg.uniform(700, 2600) * u)) * np.exp(-u * rg.uniform(28, 60)) * (1.9 - c) * 0.5
guardar("nf_auto_porton", y, -15)
# la llave: dos pitidos cortos de bocina de alarma y los seguros
t = np.arange(int(0.75 * SR)) / SR; y = np.zeros(len(t))
for c in (0.02, 0.2): k = (t > c) & (t < c + 0.085); u = t[k] - c; e = np.minimum(1, np.minimum(u, 0.085 - u) / 0.006); y[k] += e * (0.5 * np.sign(np.sin(2 * np.pi * 1860 * u)) + 0.4 * np.sin(2 * np.pi * 2480 * u))
k = t > 0.33; u = t[k] - 0.33; y[k] += 1.3 * pasa(rg.normal(0, 1, k.sum()), 300, 2200) * np.exp(-u * 60) + 0.7 * np.sin(2 * np.pi * 120 * u) * np.exp(-u * 40); guardar("nf_auto_llave", pasa(y, 100, 6000), -18)
