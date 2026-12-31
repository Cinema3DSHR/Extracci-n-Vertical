#!/usr/bin/env python3
"""Avisos con lugar («He oído algo... en la escalera»): cada voz graba UNA vez sus comienzos y UNA vez los lugares; acá se cortan y se arman todas las combinaciones.
El juego recibe la frase entera ya armada (nada se pega en el teléfono). Uso: armar.py [a b c ...]   La clave de ElevenLabs la pone el entorno.
Cruda (el original) → crudas/banco_<voz>_{comienzos,lugares}.{opus,json}; lista → assets/voces/merc_<voz>.en_<lugar>_<n>.ogg"""
import base64, json, os, subprocess, sys, time, urllib.request
import numpy as np
A = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, A)
import grabar as g, guion
S = g.S
def pedir(voz, t):
    r = urllib.request.Request('https://api.elevenlabs.io/v1/text-to-speech/%s/with-timestamps?output_format=mp3_44100_128' % voz, json.dumps({'text': t, 'model_id': 'eleven_v3', 'language_code': 'es', 'voice_settings': {'stability': 0.5}}).encode(), {'Content-Type': 'application/json', 'xi-api-key': os.environ.get('ELEVENLABS_API_KEY', 'x')})
    q = urllib.request.urlopen(r, timeout=120); d = json.load(q); return base64.b64decode(d['audio_base64']), d['alignment'], int(q.headers.get('character-cost') or 0)
def traer(q, que, textos):
    f = os.path.join(g.CR, 'banco_%s_%s' % (q, que)); c = 0
    if not os.path.exists(f + '.opus'):
        b, a, c = pedir(g.VOZ['merc_' + q], '[low, gruff] ' + ' '.join(x + '...' if que == 'comienzos' else '... ' + x + '.' for x in textos))
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', '-', '-ac', '1', '-c:a', 'libopus', '-b:a', '64k', f + '.opus'], input=b, check=True); json.dump(a, open(f + '.json', 'w'), ensure_ascii=False)
    a = json.load(open(f + '.json')); return g.leer(f + '.opus'), ''.join(a['characters']).lower(), a['character_start_times_seconds'], a['character_end_times_seconds'], c
def corte(b, t, desde):
    """El pedazo que suena en el hueco entre dos silencios, alrededor de donde la alineación dice que está `t`."""
    x, s, i0, i1, _ = b; k = s.index(t.lower(), desde); m = int(.012 * S); e = np.sqrt(np.convolve(x * x, np.ones(m) / m, 'same')); u = e.max() * .03
    a, z = int(i0[k] * S), int(i1[k + len(t) - 1] * S)
    while a > 0 and e[max(0, a - int(.05 * S)):a].max(initial=0) > u: a -= int(.01 * S)
    while z < len(x) and e[z:z + int(.05 * S)].max(initial=0) > u: z += int(.01 * S)
    a = max(0, a - int(.02 * S)); y = x[a:z].copy(); q = np.where(e[a:z] > u)[0]
    y = y[max(0, q[0] - int(.01 * S)):q[-1] + int(.04 * S)]; f = int(.006 * S); y[:f] *= np.linspace(0, 1, f); y[-f:] *= np.linspace(1, 0, f); return y, k + len(t)
if __name__ == '__main__':
    gasto = 0
    for q in sys.argv[1:] or list(guion.COMIENZOS):
        if 'merc_' + q not in g.VOZ: print(q, 'sin voz elegida todavía'); continue
        co, lu = guion.COMIENZOS[q], guion.LUGARES
        bc, bl = traer(q, 'comienzos', co), traer(q, 'lugares', lu.values()); gasto += bc[4] + bl[4]
        C = []; d = 0
        for t in co: y, d = corte(bc, t, d); C.append(g.nivel(g.filt(y, 80, 12000), .17))
        d = 0; dur = []
        for k, t in lu.items():
            y, d = corte(bl, t, d); y = g.nivel(g.filt(y, 80, 12000), .17); dur.append(len(y) / S)
            for n, c in enumerate(C):
                x = np.tanh(np.concatenate([c, np.zeros(int(.22 * S)), y]) * 1.15); f = os.path.join(g.OUT, 'merc_%s.en_%s_%d.ogg' % (q, k, n))
                subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 's16le', '-ar', str(S), '-ac', '1', '-i', '-', '-ar', '32000', '-c:a', 'libvorbis', '-q:a', '0', f], input=(np.clip(x, -1, 1) * 32767).astype('<i2').tobytes(), check=True)
        print(q, 'comienzos', [round(len(c) / S, 2) for c in C], 'lugares', [round(x, 2) for x in dur])
    if gasto: open(os.path.join(g.R, 'docs', 'audio', 'elevenlabs_ledger.jsonl'), 'a').write(json.dumps({'t': time.strftime('%Y-%m-%dT%H:%M:%S', time.gmtime()), 'name': 'campania_banco_lugares', 'text': 'comienzos y lugares', 'model': 'eleven_v3', 'credits': gasto}, ensure_ascii=False) + '\n')
    print('GASTO', gasto)
