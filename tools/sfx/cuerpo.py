"""PESO de los disparos: a cada assets/sonidos/tiro_*.wav le suma el golpe grave (una nota que cae de ~250 a ~100 Hz, saturada para que también se note en el parlante
del teléfono) y una cola corta de ambiente, para que no suene seco. Se corre UNA vez, después de procesar_tomas.py (parte de los limpios):
  python3 tools/sfx/cuerpo.py [carpeta de los limpios] → pisa assets/sonidos/tiro_*.wav e imprime cuánto grave tenía y cuánto quedó."""
import sys, glob, os, wave
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve
A = os.path.dirname(os.path.abspath(__file__)) + "/../../assets/sonidos"; DE = sys.argv[1] if len(sys.argv) > 1 else A
#            nota inicial, final, cuánto dura, cuánto se oye, cola (s), nivel de la cola
TIPO = {"tiro_556": (260, 112, .070, .34, .34, .16), "tiro_762": (250, 98, .085, .37, .40, .18), "tiro_9mm": (280, 136, .050, .36, .26, .13), "tiro_pistola": (280, 130, .055, .39, .30, .14),
        "tiro_magnum": (250, 94, .105, .56, .45, .19), "tiro_escopeta": (235, 84, .110, .42, .48, .20), "tiro_sniper": (235, 80, .130, .55, .65, .22), "tiro_dmr": (245, 91, .110, .58, .50, .19),
        "tiro_silenciado": (220, 122, .045, .27, .16, .08)}
def leer(f):
    w = wave.open(f); x = np.frombuffer(w.readframes(w.getnframes()), "<i2").reshape(-1, w.getnchannels()).mean(1) / 32768; return x, w.getframerate()
def grave(x, sr):
    X = np.abs(np.fft.rfft(x * 1.0)) ** 2; f = np.fft.rfftfreq(len(x), 1 / sr); return 100 * X[f < 250].sum() / X.sum()
for f in sorted(glob.glob(DE + "/tiro_*.wav")):
    n = os.path.basename(f).rsplit("_", 1)[0]
    if n not in TIPO: continue
    x, sr = leer(f); x = sosfilt(butter(2, 75, "high", fs=sr, output="sos"), x)          # abajo de eso el teléfono no suena y sólo empuja al limitador
    f0, f1, tau, niv, cola, nc = TIPO[n]; p = np.abs(x).max(); t0 = int(np.argmax(np.abs(x) > 0.45 * p)); rng = np.random.default_rng(len(n))
    y = np.concatenate([x, np.zeros(max(0, int(t0 + sr * (cola + .12)) - len(x)))]); t = np.arange(len(y) - t0) / sr
    golpe = np.sin(2 * np.pi * np.cumsum(f1 + (f0 - f1) * np.exp(-t / .020)) / sr) * np.exp(-t / tau) * np.minimum(t / .0025, 1); golpe = np.tanh(golpe * 2.2) / np.tanh(2.2)
    ruido = rng.normal(size=int(sr * cola)) * np.exp(-np.arange(int(sr * cola)) / sr / (cola / 5)); ruido = sosfilt(butter(2, [160, 2600], "band", fs=sr, output="sos"), ruido); ruido[:int(sr * .012)] = 0; ruido /= np.sqrt((ruido ** 2).sum())
    z = y.copy(); z[t0:] += golpe * p * niv; z += fftconvolve(y, ruido)[:len(y)] / max(np.abs(fftconvolve(y, ruido)).max(), 1e-6) * p * nc * 1.6
    z = np.tanh(z / p * 1.15) / np.tanh(1.15 * 1.6); z *= 0.95 / np.abs(z).max(); k = int(sr * .03); z[-k:] *= np.linspace(1, 0, k)
    print("%-20s grave %4.1f %% → %4.1f %%   largo %.2f → %.2f s" % (os.path.basename(f), grave(x, sr), grave(z, sr), len(x) / sr, len(z) / sr))
    w = wave.open(A + "/" + os.path.basename(f), "wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr); w.writeframes((z * 32767).astype("<i2").tobytes()); w.close()
