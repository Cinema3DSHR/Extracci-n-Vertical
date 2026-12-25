#!/usr/bin/env python3
"""De las tomas crudas de ElevenLabs (tomas_eleven.py) a los archivos del juego: assets/sonidos/<nombre>_<i>.wav.
   procesar_tomas.py <carpeta de tomas crudas> [ver]
Saca el retumbe de menos de 70 Hz (el parlante del teléfono no lo reproduce y le come volumen al resto), mide cada toma, descarta las que traen varios golpes, ruido o el
ataque blando, recorta al instante del golpe y nivela por lo que se oye en el parlante (300 Hz – 5 kHz)."""
import glob, os, subprocess, sys, wave
import numpy as np
from concurrent.futures import ThreadPoolExecutor
from scipy.signal import butter, sosfiltfilt, sosfilt
SR = 44100
SAL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "sonidos")
HP = butter(4, 70, "high", fs=SR, output="sos"); HP_CHICO = butter(3, 170, "high", fs=SR, output="sos"); OIDO = butter(2, [300, 5000], "band", fs=SR, output="sos")
# nombre: (cuántas quedan, segundos, nivel, brillo buscado en Hz [desde, hasta], un solo golpe)   nivel = dB de lo que se oye en los primeros 90 ms
R = {
 "tiro_556": (3, 1.10, -9, (300, 2600), 1), "tiro_762": (3, 1.25, -8.5, (250, 2200), 1), "tiro_9mm": (3, 0.85, -10, (350, 3000), 1), "tiro_pistola": (3, 0.95, -9.5, (350, 3000), 1),
 "tiro_magnum": (2, 1.4, -8, (200, 2200), 1), "tiro_escopeta": (3, 1.4, -8, (200, 2200), 1), "tiro_sniper": (2, 2.1, -7.5, (200, 2400), 1), "tiro_dmr": (3, 1.4, -8.5, (250, 2400), 1),
 "tiro_silenciado": (3, 0.55, -13, (200, 2500), 1), "tiro_lejos": (2, 2.2, -15, (80, 1200), 0),
 "impact_concrete": (3, 0.40, -14, (150, 2500), 1), "impact_metal": (3, 0.45, -14, (300, 3000), 1), "impact_wood": (2, 0.4, -14, (200, 2500), 1), "impact_dirt": (2, 0.4, -16, (100, 2000), 1), "impact_flesh": (3, 0.35, -13, (100, 1800), 1),
 "bullet_whoosh": (3, 0.35, -13, (400, 5000), 1), "casing": (2, 0.45, -20, (800, 3800), 0),
 "rec_saca": (2, 0.4, -16, (800, 6000), 1), "rec_mete": (2, 0.35, -14, (600, 4500), 1), "rec_cerrojo": (2, 0.5, -14, (800, 6000), 0), "rec_p_saca": (2, 0.35, -17, (800, 8000), 1), "rec_p_mete": (2, 0.3, -15, (600, 6000), 1), "rec_p_corredera": (2, 0.3, -14, (800, 6000), 1),
 "shell_in": (3, 0.35, -16, (600, 6000), 1), "pump": (2, 0.6, -13, (600, 6500), 0), "bolt": (2, 0.9, -14, (600, 6500), 0), "dry_fire": (2, 0.2, -18, (800, 9000), 1),
 "equip": (2, 0.5, -20, (600, 9000), 0), "gear_rattle": (3, 0.5, -22, (600, 8000), 0), "body_fall": (3, 0.8, -14, (150, 2500), 0),
 "grenade_pin": (1, 0.4, -20, (1500, 12000), 0), "grenade_bounce": (2, 0.4, -15, (300, 4000), 1), "explosion": (2, 2.6, -7, (60, 1500), 0), "bandage": (1, 1.5, -20, (600, 9000), 0),
 "door_open": (2, 0.8, -15, (200, 5000), 0), "door_close": (2, 0.7, -14, (100, 3000), 0), "extract_beep": (1, 0.25, -14, (600, 4000), 1), "hitmarker": (1, 0.09, -15, (500, 6000), 1), "pickup": (2, 0.4, -17, (300, 5000), 0),
 "ui_click": (1, 0.12, -17, (400, 6000), 1), "ui_confirm": (1, 0.3, -15, (300, 5000), 1), "breath_fast": (1, 2.5, -21, (500, 7000), 0),
 "step_concrete": (4, 0.28, -19, (90, 2200), 1), "step_tile": (4, 0.28, -18, (120, 2800), 1), "step_wood": (4, 0.30, -18, (90, 1800), 1), "step_asphalt": (4, 0.28, -19, (100, 2600), 1), "step_dirt": (4, 0.32, -20, (150, 3500), 1), "step_grass": (4, 0.28, -22, (80, 2200), 1), "fs_metal": (4, 0.34, -18, (100, 2200), 1),
 "nf_puerta_madera": (2, 1.0, -17, (300, 4000), 0), "nf_puerta_metal": (2, 1.0, -15, (200, 3500), 0), "nf_puerta_boveda": (1, 2.5, -13, (100, 2500), 0), "nf_puerta_cierra": (2, 0.6, -16, (150, 3000), 0),
 "nf_tarjeta": (1, 0.7, -17, (600, 4500), 0), "nf_tarjeta_no": (1, 0.5, -18, (200, 3000), 0), "nf_boton": (1, 0.2, -18, (600, 6000), 1), "nf_asc_puerta": (2, 1.5, -20, (150, 4000), 0), "nf_asc_viaje": (1, 3.8, -24, (80, 2500), 0),
 "nf_asc_campana": (1, 1.2, -17, (500, 4000), 0), "nf_llave_luz": (2, 0.2, -17, (800, 7000), 1), "nf_corte": (1, 2.1, -13, (80, 2000), 0), "nf_radio": (2, 1.4, -19, (500, 5000), 0),
 "nf_madera": (2, 0.8, -17, (300, 4000), 0), "nf_baul": (2, 0.9, -16, (500, 5000), 0), "nf_armario": (2, 0.8, -17, (250, 4000), 0), "nf_teclado": (2, 1.1, -19, (800, 7000), 0), "nf_cajon": (2, 0.7, -17, (300, 5000), 0),
 "nf_carton": (2, 0.7, -19, (500, 7000), 0), "nf_lata": (2, 0.7, -17, (500, 6000), 0), "nf_caja_fuerte": (1, 1.7, -15, (200, 4000), 0), "nf_heladera": (1, 0.8, -18, (300, 5000), 0), "nf_billetes": (2, 0.7, -18, (800, 8000), 0),
 "nf_oro": (2, 0.6, -15, (400, 5000), 0), "nf_registradora": (1, 0.8, -17, (600, 7000), 0), "nf_mochila": (2, 0.8, -19, (800, 8000), 0),
 "me_dan": (3, 0.5, -11, (100, 1800), 1), "me_dan_casco": (2, 0.5, -12, (300, 4000), 1),
 "placa_frena": (3, 0.45, -11, (200, 4000), 1), "placa_rota": (2, 0.7, -11, (500, 7000), 0), "casco_frena": (2, 0.4, -12, (300, 4500), 1), "nf_vidrio": (3, 1.5, -10, (1200, 10000), 0), "nf_vidrio_raja": (2, 0.5, -12, (900, 9000), 0),
 "nf_vidrio_pisa": (4, 0.35, -17, (900, 9000), 0), "nf_telefono": (1, 2.9, -18, (500, 5000), 0), "nf_alarma": (1, 2.9, -17, (300, 4000), 0), "nf_crujido": (3, 1.9, -20, (80, 2500), 0), "nf_torniquete": (1, 1.5, -18, (500, 8000), 0),
 "nf_inyeccion": (1, 0.6, -18, (800, 9000), 0), "nf_pastillas": (1, 0.7, -19, (900, 9000), 0), "nf_placa_pone": (1, 1.3, -17, (400, 7000), 0), "nf_pieza": (2, 0.8, -17, (600, 7000), 0),
}
# lazos (OGG): se cruza el final con el principio, así el corte no se oye.   nombre: (segundos de cruce, nivel RMS en dB, corte de graves)
LAZO = {"nf_heli": (1.5, -17, 45), "nf_ambiente": (3.0, -30, 90), "nf_viento": (2.0, -25, 60)}
def lazo(src, n, cruce, nivel, grave):
    x = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", f"{src}/{n}__0.mp3", "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True).stdout, np.float32).astype(np.float64)
    x = sosfiltfilt(butter(2, grave, "high", fs=SR, output="sos"), x)[int(SR * 0.4):-int(SR * 0.4)]; c = int(SR * cruce); t = np.linspace(0, np.pi / 2, c)
    y = np.concatenate([x[-c:] * np.cos(t) + x[:c] * np.sin(t), x[c:-c]]); y *= 10 ** (nivel / 20) / np.sqrt((y * y).mean()); y = np.tanh(y * 1.02) / 1.02
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "3", f"{SAL}/{n}.ogg"], input=y.astype("<f4").tobytes(), check=True); print(f"{n}: lazo de {len(y) / SR:.1f} s")

def leer(p):
    x = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", p, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True).stdout, np.float32).astype(np.float64)
    return sosfiltfilt(HP, x - x.mean()) if len(x) > 2000 else np.zeros(4000)

def rms(x, w): return np.sqrt(np.convolve(x * x, np.ones(w) / w, "same"))

def medir(p, seg):
    x = leer(p); e = rms(x, 130); m = e.max()
    if m < 1e-3: return None
    pico = int(np.argmax(e)); on = pico
    while on > 0 and e[on] > 0.12 * m and pico - on < SR * 0.25: on -= 1       # del golpe más fuerte para atrás: así un ruidito previo no cuenta como comienzo
    y = x[on:on + int(SR * seg)]
    g = rms(y, 900)[::200]; g = g / (g.max() + 1e-9); go = []
    for i in range(len(g)):
        if g[i] > 0.4 and g[i] == g[max(0, i - 8):i + 9].max() and (not go or (i - go[-1] > 16 and g[go[-1]:i + 1].min() < 0.55 * g[i])): go.append(i)
    X = np.abs(np.fft.rfft(y[:int(SR * 0.3)], SR)) ** 2; f = np.arange(len(X)); t = X.sum()
    return {"p": p, "on": on, "x": x, "golpes": len(go), "cen": float((X * f).sum() / t), "ag": float(X[f > 4000].sum() / t), "sube": (pico - on) / SR * 1000, "cola": float(e[min(on + int(SR * seg), len(e) - 1)] / m), "voz": float(X[(f > 300) & (f < 4000)].sum() / t)}

def nota(q, r):
    lo, hi = r[3]; n = 0.0
    n -= 3.0 * max(0, np.log2(lo / q["cen"])) + 3.0 * max(0, np.log2(q["cen"] / hi))
    n -= (2.5 if r[4] else 0.4) * max(0, q["golpes"] - 1)
    n -= min(q["sube"], 120) / (20.0 if r[4] else 90.0)
    n -= 4.0 * max(0, q["cola"] - 0.08) - 1.5 * min(q["voz"], 0.7)
    return n

if __name__ == "__main__":
    src, ver = sys.argv[1], "ver" in sys.argv
    os.makedirs(SAL, exist_ok=True); tot = 0
    for n, q in LAZO.items():
        if not ver and os.path.exists(f"{src}/{n}__0.mp3"): lazo(src, n, *q)
    for n, r in R.items():
        if not glob.glob(f"{src}/{n}__*.mp3"): continue                     # sólo lo que se volvió a tomar
        with ThreadPoolExecutor(4) as ex: qs = [q for q in ex.map(lambda p: medir(p, r[1]), sorted(glob.glob(f"{src}/{n}__*.mp3"))) if q]
        qs.sort(key=lambda q: -nota(q, r)); el = qs[:r[0]]
        print(f"{n:16s}", "  ".join(f"[{q['p'][-5]}] {nota(q, r):5.1f} g{q['golpes']} {q['cen']:.0f}Hz s{q['sube']:.0f} v{q['voz']:.2f}" for q in (qs if ver else el)))
        if ver: continue
        for v in glob.glob(f"{SAL}/{n}_*.wav"): os.remove(v)
        for i, q in enumerate(el):
            if n.startswith(("step_", "fs_", "impact_", "door_close")): q["x"] = sosfiltfilt(HP_CHICO, q["x"])       # pisadas e impactos: casi todo era grave que el teléfono no reproduce
            a = max(q["on"] - int(SR * 0.002), 0); y = q["x"][a:a + int(SR * r[1])].copy()
            k = min(int(SR * (0.004 if q["sube"] < 60 else 0.012)), len(y)); y[:k // 4 + 1] *= np.linspace(0, 1, k // 4 + 1)
            c = min(int(SR * min(0.35 * r[1], 0.5)), len(y)); y[-c:] *= np.linspace(1, 0, c) ** 1.6
            o = sosfilt(OIDO, y)[:int(SR * max(0.09, q["sube"] / 1000 + 0.05))]
            y *= 10 ** (r[2] / 20) / (np.sqrt((o * o).mean()) + 1e-9)
            y = np.where(abs(y) < 0.6, y, np.sign(y) * (0.6 + 0.36 * np.tanh((abs(y) - 0.6) / 0.36)))       # el pico se redondea en vez de cortarse
            d = (y * 32767 * (0.985 if abs(y).max() < 0.99 else 0.98 / abs(y).max())).astype("<i2")
            with wave.open(f"{SAL}/{n}_{i}.wav", "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(d.tobytes())
            tot += len(d) * 2
    print("total %.2f MB sin comprimir" % (tot / 1e6))
