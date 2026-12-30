#!/usr/bin/env python3
"""Ambiente del AVIÓN y MÚSICA de los menús con ElevenLabs (dueño 30/12/2026). Uso: avion_y_musica.py <carpeta de tomas> <nombre …>
La clave la pone el entorno. Cada gasto queda en docs/audio/elevenlabs_ledger.jsonl. Recortar, unir el lazo y nivelar: el bloque LAZO de procesar_tomas.py."""
import json, os, sys, time, urllib.error, urllib.request
RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."); A = "https://api.elevenlabs.io/v1/"
S = {   # nombre: (camino, segundos, texto)
    "avion_motores": ("sound-generation", 22.0, "Inside the cargo hold of a huge military transport aircraft in flight, deep steady turbofan engine drone, low airframe rumble and constant air rush, seamless loop, no music, no voices, no alarms"),
    "avion_viento": ("sound-generation", 22.0, "Strong high altitude wind roaring past the open rear cargo ramp of a flying aircraft, steady turbulent rush with low buffeting, seamless loop, no music, no voices"),
    "avion_cruje": ("sound-generation", 12.0, "Cargo straps creaking and metal airframe groaning softly in turbulence, chains and buckles rattling now and then, sparse, realistic, no engines, no music, no voices"),
    "musica_menu_a": ("music", 90.0, "Instrumental menu theme for a realistic tactical extraction shooter. Dark cinematic hybrid: slow pulsing low synth bass, tense muted percussion, distant metallic hits, a memorable four-note motif on processed cello and low brass, restrained and confident, 84 BPM, D minor. Builds gently, never explosive, loops naturally. No vocals."),
    "musica_menu_b": ("music", 90.0, "Instrumental main menu music for a modern special operations game. Atmospheric electronic score: warm analog arpeggio, deep sub pulses, soft tactical snare rolls, wide airy pads, melancholic piano motif over a city at night, steady 92 BPM, F minor, elegant and addictive, loops naturally. No vocals."),
}
def pide(c, d=None):
    r = urllib.request.Request(A + c, data=json.dumps(d).encode() if d else None, headers={"xi-api-key": "x", "Content-Type": "application/json"})
    return urllib.request.urlopen(r, timeout=280).read()
def gasto(): return json.loads(pide("user/subscription"))["character_count"]
out = sys.argv[1]
for n in sys.argv[2:]:
    c, s, t = S[n]; g = gasto()
    try: b = pide("music?output_format=mp3_44100_128", {"prompt": t, "music_length_ms": int(s * 1000), "force_instrumental": True}) if c == "music" else pide("sound-generation?output_format=mp3_44100_128", {"text": t, "duration_seconds": s, "prompt_influence": 0.55})
    except urllib.error.HTTPError as e: print(n, "ERROR", e.code, e.read()[:300]); continue
    open(os.path.join(out, n + ".mp3"), "wb").write(b); time.sleep(3); g1 = gasto()
    open(os.path.join(RAIZ, "docs/audio/elevenlabs_ledger.jsonl"), "a").write(json.dumps({"t": time.strftime("%Y-%m-%dT%H:%M:%S"), "name": n, "seconds": s, "text": t, "bytes": len(b), "credits_before": g, "credits_after": g1}, ensure_ascii=False) + "\n"); print(n, len(b), "bytes · créditos", g, "→", g1, flush=True)
