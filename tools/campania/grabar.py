#!/usr/bin/env python3
"""Graba las voces de data/campania/voces.json con ElevenLabs (la clave la pone el entorno, nunca va acá).
Uso: grabar.py [--tope N créditos] [prefijo ...]   Sólo graba lo que falta. Cruda → tools/campania/crudas/*.opus; lista → assets/voces/*.ogg
La radio va ya mezclada en el archivo; los mercenarios van secos (el eco lo pone el juego según el lugar).
`grabar.py --remezclar` rehace todos los .ogg desde las crudas (el original), nunca desde otro .ogg. Formato elegido por medición (docs/VOCES_CAMPANIA.md):
la radio no tiene nada por encima de 7 kHz → 16 kHz q3; las demás, 32 kHz q0. Frases con lugar: comienzo + lugar, se arman acá y el juego recibe la frase entera."""
import concurrent.futures as cf, zlib, json, os, subprocess, sys, time, urllib.request, urllib.error
import numpy as np
A = os.path.dirname(os.path.abspath(__file__)); R = os.path.join(A, '..', '..')
CR = os.path.join(A, 'crudas'); OUT = os.path.join(R, 'assets', 'voces'); S = 44100
VOZ = {'oliver': 'x3VvCTOrOImnliuxR9Pq', 'alex': '0oTMoyM0wBOiv66gewih', 'bruno': 'iwNksRcTU0mglXb8PAk5', 'dante': 'D7I2HwFziMijSEmGmxxN',
       'merc_a': 'ZmOvXLYy49UISWCUznMW', 'merc_b': 'RwzBDEn5f6FIgpAjH9YN', 'merc_c': 'N6aRe3hk1YqaHDtQpTAH',
       'merc_m': 'EPhJll7J81Wbv4SfWgUi', 'merc_r': 'UIpxaF16lrY2GZ0nnitH', 'merc_h': 'y80tTbaJlZYGD1zrIR8w'}
def tono(v, t):
    if v['modo'] == 'radio': return '[whispers urgently] ' if '¡' in t else '[whispers] '
    if v['modo'] == 'grito': return '[shouting over loud engine] '
    if v['modo'] == 'guardia': return '[shouting] ' if '¡' in t else '[low, gruff] '
    return '[calm, serious] '
def pedir(voz, t):
    r = urllib.request.Request('https://api.elevenlabs.io/v1/text-to-speech/%s?output_format=mp3_44100_128' % voz, json.dumps({'text': t, 'model_id': 'eleven_v3', 'language_code': 'es', 'voice_settings': {'stability': 0.5}}).encode(), {'Content-Type': 'application/json', 'xi-api-key': os.environ.get('ELEVENLABS_API_KEY', 'x')})
    for k in range(4):
        try:
            q = urllib.request.urlopen(r, timeout=90); return q.read(), int(q.headers.get('character-cost') or 0)
        except urllib.error.HTTPError as e:
            if e.code not in (429, 500, 502, 503): raise
            time.sleep(3 * (k + 1))
    raise RuntimeError('sin respuesta')
def leer(f): return np.frombuffer(subprocess.run(['ffmpeg', '-v', 'error', '-i', f, '-f', 'f32le', '-ac', '1', '-ar', str(S), '-'], capture_output=True).stdout, np.float32).astype(float)
def filt(x, lo, hi):
    F = np.fft.rfft(x); w = np.fft.rfftfreq(len(x), 1 / S); return np.fft.irfft(F / (1 + (max(lo, 1) / np.maximum(w, 1)) ** 4) ** .5 / (1 + (w / hi) ** 4) ** .5, len(x))
def recortar(x):
    m = int(.02 * S); e = np.sqrt(np.convolve(x * x, np.ones(m) / m, 'same')); k = np.where(e > max(e.max() * .035, 1e-4))[0]
    return x[max(0, k[0] - int(.03 * S)):min(len(x), k[-1] + int(.10 * S))] if len(k) else x
def nivel(x, r): return x * r / np.sqrt((x[np.abs(x) > np.abs(x).max() * .06] ** 2).mean())
def radio(x, rng):                # la que aprobó el dueño: voz casi limpia, clic corto, sin interferencias
    d = filt(x, 110, 7000); d /= np.abs(d).max(); r = filt(x, 260, 4300); r /= np.abs(r).max(); m = int(.03 * S); y = r * .8 + d * .3
    e = np.sqrt(np.convolve(y * y, np.ones(m) / m, 'same')) + .04; y = nivel(y * e ** -.3, .15)
    def clic(dur, f):
        q = np.arange(int(dur * S)) / S; z = filt(rng.normal(size=len(q)), 900, 3200); return z / z.std() * .014 * np.exp(-q * 45) + np.sin(2 * np.pi * f * q) * np.exp(-q * 90) * .036
    a, b = clic(.12, 1250), clic(.16, 900); i = int(.13 * S); o = np.zeros(i + len(y) + len(b) + int(.06 * S)); o[:len(a)] += a; o[i:i + len(y)] += y
    z = filt(rng.normal(size=len(y)), 500, 2600); o[i:i + len(y)] += z / z.std() * .0019; k = i + len(y) + int(.04 * S); o[k:k + len(b)] += b; return o
def mezclar(clave, v, n):
    x = recortar(leer(os.path.join(CR, '%s_%d.opus' % (clave, n)))); rng = np.random.default_rng(abs(zlib.crc32(clave.encode())) % 9999)
    x = radio(x, rng) if v['modo'] == 'radio' else nivel(filt(x, 80, 12000), .17)
    x = np.tanh(x * 1.15); x[-400:] *= np.linspace(1, 0, 400)
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 's16le', '-ar', str(S), '-ac', '1', '-i', '-', '-ar', '16000' if v['modo'] == 'radio' else '32000', '-c:a', 'libvorbis', '-q:a', '3' if v['modo'] == 'radio' else '0', os.path.join(OUT, '%s_%d.ogg' % (clave, n))], input=(np.clip(x, -1, 1) * 32767).astype('<i2').tobytes(), check=True); return len(x) / S
if __name__ == '__main__':
    if '--remezclar' in sys.argv:
        V = json.load(open(os.path.join(R, 'data', 'campania', 'voces.json')))
        l = [(c, v, n) for c, v in V.items() for n in range(len(v['textos'])) if os.path.exists(os.path.join(CR, '%s_%d.opus' % (c, n)))]
        with cf.ThreadPoolExecutor(4) as p: print(len(l), 'frases,', round(sum(p.map(lambda z: mezclar(*z), l)), 1), 's')
        sys.exit()
    os.makedirs(CR, exist_ok=True); os.makedirs(OUT, exist_ok=True); ar = sys.argv[1:]; tope = 1500
    if '--tope' in ar: k = ar.index('--tope'); tope = int(ar[k + 1]); del ar[k:k + 2]
    V = json.load(open(os.path.join(R, 'data', 'campania', 'voces.json'))); gasto = [0]
    fa = [(c, v, n) for c, v in V.items() for n in range(len(v['textos'])) if v['modo'] != 'armada' and v['quien'] in VOZ and str(n) not in v.get('de', {}) and (not ar or any(c.startswith(p) for p in ar)) and not os.path.exists(os.path.join(CR, '%s_%d.opus' % (c, n)))]
    def uno(z):
        c, v, n = z
        if gasto[0] >= tope: return
        t = v['textos'][n]; b, g = pedir(VOZ[v['quien']], tono(v, t) + t); gasto[0] += g; f = os.path.join(CR, '%s_%d.opus' % (c, n))
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', '-', '-ac', '1', '-c:a', 'libopus', '-b:a', '48k', f], input=b, check=True); mezclar(c, v, n); print(c, n, g, flush=True)
    try:
        with cf.ThreadPoolExecutor(4) as p: list(p.map(uno, fa))
    finally:
        if gasto[0]: open(os.path.join(R, 'docs', 'audio', 'elevenlabs_ledger.jsonl'), 'a').write(json.dumps({'t': time.strftime('%Y-%m-%dT%H:%M:%S', time.gmtime()), 'name': 'campania_voces', 'text': '%d frases de data/campania/voces.json' % len(fa), 'model': 'eleven_v3', 'credits': gasto[0]}, ensure_ascii=False) + '\n')
        print('GASTO', gasto[0], 'FALTABAN', len(fa), flush=True)
