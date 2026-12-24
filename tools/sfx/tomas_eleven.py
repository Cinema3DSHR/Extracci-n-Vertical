#!/usr/bin/env python3
"""TOMAS de los sonidos del juego con ElevenLabs (dueño 24/12/2026: «no queremos más sonidos genéricos, usá ElevenLabs»).
Uso: tomas_eleven.py <carpeta de tomas crudas> [nombre …]      Baja varias tomas de cada sonido (las que falten). Elegir, recortar y nivelar: procesar_tomas.py.
La clave la pone el entorno. Cada tanda queda anotada en docs/audio/elevenlabs_ledger.jsonl (cuesta unos 10 créditos por segundo pedido)."""
import concurrent.futures as cf, json, os, sys, time, urllib.request
RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
API = "https://api.elevenlabs.io/v1/sound-generation?output_format=mp3_44100_128"
T = ", one shot only, close microphone, loud sharp transient, realistic field recording, no music, no voices"
F = ", close realistic foley, dry, no reverb, no music, no voices"
P = "One single footstep of a heavy tactical combat boot "
# nombre: (segundos, tomas, texto)
S = {
    "tiro_556": (1.4, 6, "Single gunshot of a 5.56 AR-15 assault rifle, hard crack with deep punch and mechanical bolt, short tail" + T),
    "tiro_762": (1.5, 6, "Single gunshot of a 7.62 AK-47 battle rifle, heavy booming crack with strong low end, short tail" + T),
    "tiro_9mm": (1.1, 6, "Single gunshot of a 9mm submachine gun, tight snappy crack, light punch, short tail" + T),
    "tiro_pistola": (1.2, 6, "Single gunshot of a 9mm Glock pistol, sharp snappy crack with body, short tail" + T),
    "tiro_magnum": (1.5, 5, "Single gunshot of a .44 magnum revolver, huge heavy boom, powerful" + T),
    "tiro_escopeta": (1.6, 5, "Single 12 gauge shotgun blast, thick heavy boom, wide punch" + T),
    "tiro_sniper": (2.2, 5, "Single gunshot of a .338 bolt action sniper rifle, enormous crack and boom with long rolling tail" + T),
    "tiro_dmr": (1.6, 5, "Single gunshot of a 7.62 semi automatic marksman rifle, powerful crisp crack with deep boom" + T),
    "tiro_silenciado": (0.9, 6, "Single gunshot of a suppressed assault rifle with silencer, muted dry thump with mechanical bolt click" + T),
    "tiro_lejos": (2.4, 5, "Single rifle gunshot heard from far away outdoors, distant dull boom with echo rolling across the valley, one shot only, realistic, no music"),
    "impact_concrete": (0.6, 7, "Single rifle bullet hitting a concrete wall, dull hard smack with small debris crumbling, not glass" + F),
    "impact_metal": (0.7, 6, "Single rifle bullet hitting a thick steel plate, short heavy metallic thunk" + F),
    "impact_wood": (0.6, 5, "Single rifle bullet hitting a wooden plank, dry woody thwack with splinter" + F),
    "impact_dirt": (0.6, 5, "Single rifle bullet hitting packed dirt, soft dull thud with dirt spray" + F),
    "impact_flesh": (0.6, 7, "Single bullet impact into a body wearing a tactical vest, wet dull thud" + F),
    "bullet_whoosh": (0.6, 7, "Single supersonic bullet passing right by the ear, very fast sharp whip crack and zip, near miss" + F),
    "casing": (0.7, 7, "One empty brass rifle cartridge case dropping on a concrete floor, small dull metallic clink with two short bounces, not glass, not coins" + F),
    "rec_saca": (0.6, 5, "Assault rifle magazine release: button click and magazine sliding out, polymer and metal" + F),
    "rec_mete": (0.6, 6, "Assault rifle magazine slammed into the magazine well, solid clack" + F),
    "rec_cerrojo": (0.7, 6, "Assault rifle charging handle pulled back and released, bolt slamming forward, two metallic clacks" + F),
    "rec_p_saca": (0.5, 5, "Pistol magazine release click and magazine sliding out" + F),
    "rec_p_mete": (0.5, 5, "Pistol magazine inserted and slapped home, firm click" + F),
    "rec_p_corredera": (0.5, 5, "Pistol slide released and snapping forward, sharp metallic clack" + F),
    "shell_in": (0.5, 6, "One shotgun shell pushed into the tube magazine, click and spring" + F),
    "pump": (0.7, 6, "Pump action shotgun racked once, back and forward, heavy chack-chack" + F),
    "bolt": (1.0, 5, "Bolt action rifle cycled once: bolt up, back, forward and down, precise metallic clicks" + F),
    "dry_fire": (0.5, 5, "Empty gun trigger pull, single dry hammer click" + F),
    "equip": (0.6, 5, "Rifle brought up to the shoulder, sling and tactical gear rustle with a small metal click" + F),
    "gear_rattle": (0.6, 5, "Short tactical vest and pouches rustle while moving, soft nylon and buckles" + F),
    "body_fall": (0.9, 6, "Body of a soldier with gear collapsing on a concrete floor, heavy dull thud with equipment rattle" + F),
    "grenade_pin": (0.6, 4, "Hand grenade safety pin pulled out, small metallic ping" + F),
    "grenade_bounce": (0.6, 5, "Steel hand grenade bouncing once on concrete, heavy metallic clunk" + F),
    "explosion": (2.8, 5, "Hand grenade explosion close by, massive punchy blast with debris falling, realistic, no music, no voices"),
    "bandage": (1.6, 4, "Tearing open a bandage wrapper and wrapping gauze tightly" + F),
    "door_open": (0.9, 5, "Heavy metal door opening, handle click and hinge" + F),
    "door_close": (0.8, 5, "Heavy metal door closing, solid latch thud" + F),
    "extract_beep": (0.5, 5, "Single short electronic beep of a timed bomb, clean digital tone, one beep only, no music"),
    "hitmarker": (0.5, 6, "Tiny short dry tick, muted snap, game hit confirmation feedback, very short, no music"),
    "pickup": (0.6, 4, "Picking up a small tactical item, soft gear click and cloth rustle" + F),
    "ui_click": (0.5, 6, "Short soft mechanical click of a military radio button, interface tap, very short, dry, no music"),
    "ui_confirm": (0.6, 5, "Short solid confirm sound, metallic rifle safety switch click with low thump, interface, no music"),
    "breath_fast": (2.6, 4, "Soldier breathing fast and tense, close male breaths through the nose and mouth, no words, no music"),
    "step_concrete": (0.5, 8, P + "on a bare concrete floor, dull and dry" + F),
    "step_tile": (0.5, 8, P + "on a polished tile floor indoors, firm heel" + F),
    "step_wood": (0.5, 8, P + "on a wooden plank floor, hollow knock" + F),
    "step_asphalt": (0.5, 8, P + "on rough asphalt with fine grit" + F),
    "step_dirt": (0.5, 8, P + "on packed dirt and gravel, soft crunch" + F),
    "step_grass": (0.5, 8, P + "on thick carpet and grass, very soft muffled" + F),
    "fs_metal": (0.5, 8, P + "on a steel plate deck, dull hollow metallic thump" + F),
}

def pedir(q):
    n, i, seg, txt, dst = q
    for intento in range(4):
        try:
            r = urllib.request.Request(API, json.dumps({"text": txt, "duration_seconds": seg, "prompt_influence": 0.55}).encode(), {"xi-api-key": os.environ.get("ELEVENLABS_API_KEY", "x"), "Content-Type": "application/json"})
            with urllib.request.urlopen(r, timeout=90) as h:
                b, c = h.read(), int(h.headers.get("character-cost") or 0)
            open(dst, "wb").write(b)
            return n, c
        except Exception as e:
            err = e
            time.sleep(3 * (intento + 1))
    print("FALLA", n, i, err)
    return n, 0

if __name__ == "__main__":
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    cola = [(n, i, S[n][0], S[n][2], f"{out}/{n}__{i}.mp3") for n in (sys.argv[2:] or S) for i in range(S[n][1])]
    cola = [q for q in cola if not os.path.exists(q[4])]
    tot = {}
    with cf.ThreadPoolExecutor(4) as ex:
        for n, c in ex.map(pedir, cola):
            tot.setdefault(n, [0, 0]); tot[n][0] += 1; tot[n][1] += c
    with open(f"{RAIZ}/docs/audio/elevenlabs_ledger.jsonl", "a") as f:
        for n, (k, c) in tot.items():
            f.write(json.dumps({"t": time.strftime("%Y-%m-%dT%H:%M:%S"), "name": n, "seconds": S[n][0], "takes": k, "credits": c, "text": S[n][2]}, ensure_ascii=False) + "\n")
    print("tomas", len(cola), "créditos", sum(v[1] for v in tot.values()))
