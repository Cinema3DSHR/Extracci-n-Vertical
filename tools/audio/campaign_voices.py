#!/usr/bin/env python3
"""Voces de radio de la HISTORIA (capítulo 1) con ElevenLabs (texto a voz, multilingual v2, voces argentinas de la biblioteca).

Uso:  python3 tools/audio/campaign_voices.py            → plan: lista lo que falta y cuántos caracteres cuesta (no gasta)
      python3 tools/audio/campaign_voices.py --generar [--max N] [--ids lobo/now,sombra/nothing]
La clave NO va en el repo: la inyecta el proxy de la sesión. Cada generación queda en docs/audio/elevenlabs_ledger.jsonl con el saldo
antes y después. Los textos viven en data/campaign/voices.json (el juego muestra los subtítulos desde ahí).
"""
import json, os, subprocess, sys, time, urllib.error, urllib.request

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
DATA = os.path.join(ROOT, "data", "campaign", "voices.json")
OUT = os.path.join(ROOT, "assets", "audio", "story")
LEDGER = os.path.join(ROOT, "docs", "audio", "elevenlabs_ledger.jsonl")
KEY = os.environ.get("ELEVENLABS_API_KEY", "x")
API = "https://api.elevenlabs.io/v1"
MODEL = "eleven_multilingual_v2"
RADIO_FX = "highpass=f=300,lowpass=f=3400,acompressor=threshold=-18dB:ratio=4,volume=1.6"
RESERVE = 9000          # nunca bajar de este saldo libre (créditos)


def req(path, body=None, tries=5):
    for i in range(tries):
        try:
            return _req(path, body)
        except urllib.error.HTTPError as e:
            if e.code != 429 or i == tries - 1:
                raise
            time.sleep(4 * (i + 1))


def _req(path, body=None):
    r = urllib.request.Request(API + path, data=json.dumps(body).encode() if body is not None else None,
                               headers={"xi-api-key": KEY, "Content-Type": "application/json"}, method="POST" if body is not None else "GET")
    with urllib.request.urlopen(r, timeout=120) as f:
        return f.read()


def left():
    s = json.loads(req("/user/subscription"))
    return int(s["character_limit"]) - int(s["character_count"]), int(s["character_count"])


def main():
    d = json.load(open(DATA, encoding="utf-8"))
    voices = d["voices"]
    gen = "--generar" in sys.argv
    mx = int(sys.argv[sys.argv.index("--max") + 1]) if "--max" in sys.argv else 999
    ids = sys.argv[sys.argv.index("--ids") + 1].split(",") if "--ids" in sys.argv else None
    todo = []
    for lid, ln in d["lines"].items():
        path = os.path.join(OUT, lid + ".mp3")
        if os.path.exists(path[:-4] + ".ogg") or (ids and lid not in ids):
            continue
        todo.append((lid, ln, path))
    chars = sum(len(t[1]["text"]) for t in todo)
    print("faltan %d frases, %d caracteres" % (len(todo), chars))
    if not gen:
        for lid, ln, _ in todo:
            print(" ", lid, "|", ln["text"])
        return
    free, start = left()
    print("saldo libre", free)
    done = 0
    for lid, ln, path in todo[:mx]:
        free, used0 = left()
        if free - len(ln["text"]) < RESERVE:
            print("se frena: llegaría a la reserva de", RESERVE)
            break
        v = voices[lid.split("/")[0]]
        body = {"text": ln["text"], "model_id": MODEL,
                "voice_settings": {"stability": v.get("stability", 0.45), "similarity_boost": 0.8, "style": v.get("style", 0.35), "use_speaker_boost": True}}
        audio = req("/text-to-speech/%s?output_format=mp3_44100_128" % v["id"], body)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        open(path, "wb").write(audio)
        # radio: banda telefónica + compresión, a OGG (lo que carga el juego)
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", path, "-af", RADIO_FX, "-c:a", "libvorbis", "-q:a", "4", path[:-4] + ".ogg"], check=True)
        os.remove(path)
        rec = {"t": time.strftime("%Y-%m-%dT%H:%M:%S"), "name": "story/" + lid, "kind": "tts", "voice": v["name"], "text": ln["text"],
               "chars": len(ln["text"]), "bytes": len(audio), "credits_before": used0}
        open(LEDGER, "a", encoding="utf-8").write(json.dumps(rec, ensure_ascii=False) + "\n")
        print("ok", lid, len(ln["text"]), "car.")
        time.sleep(1.5)
        done += 1
    if done:
        time.sleep(8)          # el contador de la cuenta se actualiza con demora: el gasto real del lote se anota al final
        _, used = left()
        rec = {"t": time.strftime("%Y-%m-%dT%H:%M:%S"), "name": "story/lote", "kind": "tts_batch", "lines": done, "credits_before": start, "credits_after": used}
        open(LEDGER, "a", encoding="utf-8").write(json.dumps(rec, ensure_ascii=False) + "\n")
        print("gasto del lote", used - start, "créditos")
    print("generadas", done)


if __name__ == "__main__":
    main()
