#!/usr/bin/env python3
"""PASOS: corta las sesiones largas de tomas_eleven.py (ses_*) paso por paso → assets/sonidos/paso_<piso>_<camina|corre|sigilo>_<i>.wav y ropa_<camina|corre>_<i>.wav.
   pasos.py <carpeta de sesiones> [ver]           (piso y ritmo se leen del nombre; gana el par caminar + correr de mejor nota)
Cada paso queda entero (talón, apoyo, punta y su cola), sin aplastar ni recortar picos; todos los de un piso salen de la MISMA sesión, así suenan a la misma bota.
La nota la pone YAMNet (el clasificador de sonidos de Google) escuchando los pasos ya cortados al ritmo del juego: cuánto de «Walk, footsteps / Run» y cuánto de golpe de puerta,
latido o música. Modelo y programa: `pip install ai-edge-litert` + yamnet.tflite de MediaPipe en $YAMNET (carpeta)."""
import glob, os, re, subprocess, sys, wave
os.environ.setdefault("OMP_NUM_THREADS", "1"); os.environ.setdefault("OPENBLAS_NUM_THREADS", "1")
import numpy as np
from scipy.signal import butter, sosfiltfilt, resample_poly
SR = 44100
SAL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "sonidos")
GRAVE = butter(2, 55, "high", fs=SR, output="sos"); OIDO = butter(2, [250, 6000], "band", fs=SR, output="sos")
RITMO = {"camina": .48, "corre": .34, "sigilo": .72}                                        # segundos entre pasos en el juego
LARGO = {"camina": .42, "corre": .32, "sigilo": .46}
NIVEL = {"camina": -20.0, "corre": -18.0, "sigilo": -21.0}                                   # dB de lo que se oye (250 Hz – 6 kHz) en el tramo fuerte del paso
CUANTOS = 8

def leer(p):
    x = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", p, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True).stdout, np.float32).astype(np.float64)
    return sosfiltfilt(GRAVE, x - x.mean())

def env(x, ms):                                                                             # potencia media en una ventana de ms (con sumas acumuladas: 100 veces más rápido que convolucionar)
    w = int(SR * ms / 1000); c = np.concatenate([[0], np.cumsum(x * x)]); i = np.arange(len(x)); a = np.clip(i - w // 2, 0, len(x)); b = np.clip(i - w // 2 + w, 0, len(x)); return np.sqrt(np.maximum(c[b] - c[a], 0) / w)

def pasos(x, ritmo):
    """[(desde, golpe, hasta)] de cada pisada: el pico más alto de cada una, separado de la anterior por lo menos 0,6 del ritmo de la grabación."""
    e = env(x, 12)[::44]; e = e / np.percentile(e, 99.5); q = e - e.mean(); ac = np.fft.irfft(abs(np.fft.rfft(q, 2 * len(q))) ** 2)[:len(q)]; lo, hi = (230, 520) if ritmo == "corre" else (380, 1100)
    per = lo + int(np.argmax(ac[lo:hi])); g = []
    for i in np.argsort(-e):
        if e[i] < .16: break
        if all(abs(i - j) > per * .6 for j in g): g.append(int(i))
    g.sort(); r = []
    for k, i in enumerate(g):
        ant, sig = g[k - 1] if k else -9999, g[k + 1] if k + 1 < len(g) else 10 ** 9
        a = i                                                                                  # hacia atrás hasta donde empieza el talón
        while a > max(0, i - 110, ant + 60) and e[a] > .035 * e[i] + .004: a -= 1
        r.append((a * 44, i * 44, min(sig - 14, len(e) - 1) * 44))
    return r, per / 1000

def medida(y): f = np.fft.rfftfreq(len(y), 1 / SR); X = np.abs(np.fft.rfft(y * np.hanning(len(y)))) ** 2; return float(np.exp((X * np.log(np.maximum(f, 20))).sum() / X.sum()))

def cortar(p, ritmo, como=None):
    x = leer(p); ps, per = pasos(x, como or ritmo); r = []; piso = np.percentile(env(x, 30)[::200], 4)
    for a, g, b in ps:
        a = max(a - int(SR * .004), 0); b = min(b, a + int(SR * LARGO[ritmo]), len(x)); y = x[a:b].copy()
        if len(y) < SR * .16: continue
        o = env(sosfiltfilt(OIDO, y), 40); m = o.max(); fin = np.where(o > m * .025)[0]; y = y[:min(len(y), (fin[-1] if len(fin) else len(y)) + int(SR * .03))]
        k = int(SR * .003); y[:k] *= np.linspace(0, 1, k); c = min(int(SR * .09), len(y) // 2); y[-c:] *= np.cos(np.linspace(0, np.pi / 2, c)) ** 2
        r.append({"y": y, "n": m, "cen": medida(y), "dura": len(y) / SR, "sucio": piso / (env(y, 30).max() + 1e-9)})
    if len(r) < 4: return [], per
    cen, niv = np.median([np.log2(q["cen"]) for q in r]), np.median([20 * np.log10(q["n"]) for q in r])                # los más parecidos a la mayoría: sin un paso raro
    for q in r: q["raro"] = abs(np.log2(q["cen"]) - cen) + abs(20 * np.log10(q["n"]) - niv) / 6
    r.sort(key=lambda q: q["raro"]); r = r[:CUANTOS]
    for q in r:                                                                                                      # nivel: el de la sesión, dejando un tercio de la diferencia natural entre pasos
        d = 20 * np.log10(q["n"]); q["y"] = q["y"] * 10 ** ((NIVEL[ritmo] + np.clip((d - niv) * .35, -1.5, 1.5) - d) / 20); m = abs(q["y"]).max(); q["pico"] = m; q["y"] *= min(1, .89 / m)
    return r, per

def fila(r, ritmo, n=24):
    g = np.random.default_rng(4); y = np.zeros(int(SR * (RITMO[ritmo] * n + 1))); u = -1
    for i in range(n):
        j = int(g.choice([k for k in range(len(r)) if k != u])); u = j; s = r[j]["y"]; t = g.uniform(.975, 1.025); s = np.interp(np.arange(0, len(s) - 1, t), np.arange(len(s)), s); a = int(SR * RITMO[ritmo] * i); y[a:a + len(s)] += s * 10 ** (g.uniform(-1.2, .6) / 20)
    return y

_I = None
def oir(y):
    global _I
    from ai_edge_litert.interpreter import Interpreter
    d = os.environ["YAMNET"]
    if _I is None:
        i = Interpreter(d + "/yamnet.tflite"); i.allocate_tensors(); L = [l.strip() for l in open(glob.glob(d + "/lab/*")[0])]; _I = (i, i.get_input_details()[0], i.get_output_details()[0]["index"], L)
    i, e, o, L = _I; x = resample_poly(y, 160, 441).astype(np.float32); x *= .5 / (abs(x).max() + 1e-9); n = e["shape"][-1]; r = []
    for k in range(0, len(x) - n + 1, n // 2): i.set_tensor(e["index"], x[k:k + n].reshape(e["shape"])); i.invoke(); r.append(i.get_tensor(o).ravel())
    m = np.mean(r, 0); v = lambda *q: sum(float(m[L.index(c)]) for c in q)
    si = v("Walk, footsteps", "Run", "Shuffle"); no = v("Music", "Drum machine", "Knock", "Door", "Heart sounds, heartbeat", "Beatboxing", "Horse", "Clip-clop", "Fart", "Wood block", "Bouncing", "Typing", "Computer keyboard")
    return si, no, " · ".join("%s %.2f" % (L[k], m[k]) for k in np.argsort(-m)[:3])

if __name__ == "__main__":
    src, ver = sys.argv[1], "ver" in sys.argv; G = {}
    for p in sorted(sum([glob.glob(d + "/ses*.mp3") for d in src.split(",")], [])):
        m = re.match(r"ses\w*?_(\w+?)_(camina|corre|sigilo)__(\d+)", os.path.basename(p)); G.setdefault((m[1], m[2]), []).append(p)
    N = {}
    for (piso, ritmo), ps in sorted(G.items()):
        if piso in ("ropa", "blando"): continue                                                    # el sigilo en alfombra, madera, tierra y chapa sale del paso de caminar, más flojo (c90_pasos.gd)
        c = []
        otras = [(p, k[1]) for k in G if k[0] == piso and k[1] != ritmo for p in G[k]]                # la misma bota y el mismo piso a otro ritmo también sirve (más fuerte o más flojo)
        for p, como in [(p, ritmo) for p in ps] + otras:
            r, per = cortar(p, ritmo, como)
            if len(r) < 6: continue
            si, no, t = oir(fila(r, ritmo)); des = np.std([np.log2(q["cen"]) for q in r]); suc = np.median([q["sucio"] for q in r]); c.append((si - .6 * no - 2 * max(0, suc - .05) - (.08 if como != ritmo else 0), si, no, t, os.path.basename(p), r, per, des, suc))
        c.sort(key=lambda q: -q[0]); N[piso, ritmo] = c
    tot = 0
    for piso in sorted({k[0] for k in N}):
        rs = [r for r in ("camina", "corre", "sigilo") if N.get((piso, r))]
        el = {rs[0]: N[piso, rs[0]][0]} if len(rs) == 1 else dict(zip(rs, max(((a, b) for a in N[piso, rs[0]] for b in N[piso, rs[1]] if a[4] != b[4]), key=lambda q: q[0][0] + q[1][0])))   # caminar y correr, de dos grabaciones distintas
        for ritmo in rs:
            print(f"{piso} {ritmo}")
            for q in N[piso, ritmo][:5] if ver else [el[ritmo]]: print(f"  {'*' if q is el[ritmo] else ' '}{q[0]:5.2f} paso {q[1]:.2f} otro {q[2]:.2f} | {q[4]:32s} {len(q[5])} pasos cada {q[6]:.2f} s, {np.median([k['dura'] for k in q[5]]):.2f} s, {np.median([k['cen'] for k in q[5]]):.0f} Hz ±{q[7]:.2f} oct, pico {max(k['pico'] for k in q[5]):.2f}, fondo {20 * np.log10(q[8] + 1e-9):.0f} dB | {q[3]}")
            if ver: continue
            for v in glob.glob(f"{SAL}/paso_{piso}_{ritmo}_*.wav"): os.remove(v)
            for i, k in enumerate(el[ritmo][5]):
                d = (k["y"] * 32767).astype("<i2"); tot += len(d) * 2
                with wave.open(f"{SAL}/paso_{piso}_{ritmo}_{i}.wav", "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(d.tobytes())
    if not ver: print("total %.2f MB sin comprimir" % (tot / 1e6))
