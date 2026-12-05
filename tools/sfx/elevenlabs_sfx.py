#!/usr/bin/env python3
"""Genera los efectos que faltan con la API de efectos de sonido de ElevenLabs.

Uso: python3 tools/sfx/elevenlabs_sfx.py [nombre ...]   (sin nombres: genera todos los que no existan)
La clave NO va en el repositorio: el entorno de la sesión la inyecta (o se usa la variable ELEVENLABS_API_KEY).
Cada generación queda anotada en docs/audio/elevenlabs_ledger.jsonl (nombre, duración, texto, créditos antes/después).
"""
import json, os, sys, time, urllib.error, urllib.request

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
OUT = os.path.join(ROOT, "assets", "sounds")
LEDGER = os.path.join(ROOT, "docs", "audio", "elevenlabs_ledger.jsonl")
KEY = os.environ.get("ELEVENLABS_API_KEY", "x")   # el proxy de la sesión reemplaza el valor
API = "https://api.elevenlabs.io/v1"

# nombre: (segundos, texto)
SOUNDS = {
    "punch_0": (0.8, "Hard bare-knuckle punch hitting a face, close-up realistic body impact, short meaty thud with slight slap, no music"),
    "punch_1": (0.7, "Heavy punch to the stomach, dull body blow thud with cloth rustle, realistic close foley, no music"),
    "kick_0": (0.8, "Powerful boot kick hitting a person's torso, deep heavy thump with gear rattle, realistic foley, no music"),
    "kick_1": (0.8, "Combat kick impact to the ribs, heavy thud and grunt-less body hit, tactical vest rattle, no music"),
    "swing": (0.5, "Fast arm swing whoosh through the air, short punch whoosh, close, no music"),
    "knife_stab": (0.8, "Combat knife stab into flesh through clothing, wet sharp puncture, realistic gritty foley, no music"),
    "knife_insert": (0.9, "Steel knife blade being wedged into the gap of a wooden crate lid, metal scraping on wood, quiet, close, no music"),
    "metal_scrape": (1.0, "Knife blade scraping and prying a metal case latch, short creepy metallic scratch, survival horror style, no music"),
    "wood_creak": (1.0, "Wooden crate lid creaking under pressure as it is pried open, slow tense creak, no music"),
    "lock_rattle": (0.7, "Small metal padlock and latch rattling while being forced, close quiet clicks, no music"),
    "lock_open": (0.7, "Metal latch snapping open with a satisfying clack, case lock released, no music"),
    "lid_open": (1.0, "Heavy lid of a supply crate being lifted open, wood and hinge creak with dust, no music"),
    "wood_crack": (0.6, "Wooden crate cracking from a bullet impact, splintering crack, no music"),
    "wood_break": (1.2, "Wooden crate smashing apart into splinters and planks falling on concrete, no music"),
    "glass_crack": (0.6, "Thick glass panel cracking from impact, sharp spiderweb crack, no music"),
    "glass_break": (1.5, "Large glass window shattering, shards falling on a metal floor, no music"),
    "metal_fall": (1.4, "Heavy metal sheet panel tearing off and clanging onto a concrete floor, no music"),
    "ladder_step": (0.5, "Hand and boot on a steel ladder rung, short metallic clank, close, no music"),
    "elevator_start": (2.0, "Industrial freight elevator motor starting with a heavy clunk and rising electric hum, no music"),
    "elevator_hum": (1.0, "Steady industrial elevator motor and cable hum while moving, mechanical rattle, no music"),
    "elevator_stop": (1.5, "Industrial elevator stopping with a heavy metal clank and brake hiss, no music"),
    "button": (0.5, "Industrial push button press, chunky plastic click with small beep, no music"),
    "denied": (0.6, "Security keycard reader access denied error buzz, two short low beeps, no music"),
    "flashbang": (1.5, "Stun grenade flashbang detonation, extremely loud sharp bang followed by high pitched tinnitus ringing, no music"),
    "smoke_hiss": (2.0, "Smoke grenade ignition and continuous gas hissing, no music"),
    "fire_loop": (3.0, "Burning fire on the floor, crackling flames, steady loopable, no music"),
    "steam_burst": (1.2, "Pressurized steam pipe burst, sudden loud hiss, industrial, no music"),
    "heartbeat": (1.5, "Slow heavy heartbeat in slow motion, deep cinematic thumps, no music"),
    # --- modo explorable (1.ª / 3.ª persona), 01/12/2026 ---
    "fs_concrete_0": (0.5, "Single footstep of a tactical combat boot on a concrete floor indoors, one step only, dry close realistic foley, no reverb, no music"),
    "fs_concrete_1": (0.5, "One footstep of a heavy soldier boot on bare concrete, single step, slightly different weight, dry close foley, no music"),
    "fs_concrete_2": (0.5, "Single boot footstep on dusty concrete, one step, short scuff and heel strike, dry realistic foley, no music"),
    "fs_tile_0": (0.5, "Single footstep of a hard boot on glossy ceramic tile floor, one step, crisp heel click with light echo, no music"),
    "fs_tile_1": (0.5, "One boot step on polished tile in a corridor, single step, sharp clean click, no music"),
    "fs_tile_2": (0.5, "Single footstep on tile floor, boot heel and sole, one step, close realistic foley, no music"),
    "fs_metal_0": (0.5, "Single footstep of a boot on a steel grating floor, one step only, hollow metallic clank, industrial, no music"),
    "fs_metal_1": (0.5, "One boot step on a metal plate floor, single step, dull metallic thump with ring, no music"),
    "fs_sneak_0": (0.5, "Very quiet careful sneaking footstep, soft rubber sole on concrete, one single step, barely audible, close foley, no music"),
    "fs_sneak_1": (0.5, "Soft stealth step crouching on concrete floor, single step, gentle cloth and sole, no music"),
    "fs_sneak_2": (0.5, "One quiet tiptoe footstep on concrete, subtle, close microphone, no music"),
    "jump_up": (0.6, "Soldier jumping up, boot push off the floor with tactical gear and vest rattle, short, realistic foley, no music"),
    "land_soft": (0.6, "Soldier landing from a small jump on concrete, both boots impact with gear rattle, short, realistic foley, no music"),
    "land_hard": (0.9, "Soldier landing hard from a high fall on concrete, heavy boot impact, body thud and gear clatter, realistic foley, no music"),
    "door_slide_open": (1.1, "Futuristic automatic sliding metal door opening in an industrial facility, smooth motor slide with short pneumatic hiss, clean, no music"),
    "door_slide_close": (1.1, "Futuristic automatic sliding metal door closing, smooth motor slide ending in a soft solid latch thud, industrial, no music"),
    "door_unlock": (0.7, "Electronic door lock releasing, keycard beep followed by a heavy bolt clunk, security door, no music"),
    "pickup_item": (0.5, "Short satisfying pickup of a small tactical item, soft gear click and cloth rustle, no music"),
    "pickup_ammo": (0.7, "Picking up a box of ammunition magazines, metal clack and rustle of pouches, short, no music"),
    "pickup_medkit": (0.8, "Opening a first aid kit and taking a bandage, zipper and plastic rustle, short, no music"),
    "pickup_weapon": (0.9, "Picking up a rifle from a metal floor, sling strap rattle and a solid metallic clack, short, no music"),
    "grenade_throw": (0.6, "Overhand grenade throw, quick arm swing whoosh with cloth rustle and a small metal spoon ping, short, no music"),
    "reload_rifle": (2.3, "Assault rifle magazine reload: magazine release click, empty magazine drop, new magazine inserted, charging handle pull, tight realistic close foley, no music"),
    "reload_pistol": (1.8, "Pistol reload: magazine release, magazine slides in with a firm click, slide release snaps forward, close realistic foley, no music"),
    "hurt_0": (0.7, "Short male grunt of pain from being shot, tactical soldier, close, no words, no music"),
    "hurt_1": (0.7, "Short sharp exhale and grunt of pain, male soldier hit, no words, no music"),
    "amb_underground": (22.0, "Underground industrial facility room tone, deep low ventilation hum, distant machinery rumble, faint electrical buzz, subtle air movement, seamless loop, no music, no voices"),
    "amb_offices": (22.0, "Quiet office floor room tone, soft air conditioning airflow, fluorescent light buzz, faint computer fans, very subtle, seamless loop, no music, no voices"),
    "amb_pipes": (20.0, "Distant metal pipes creaking and water dripping in a large concrete industrial building, sparse and atmospheric, low rumble, no music, no voices"),
    "bullet_whoosh": (1.5, "Cinematic slow motion bullet flying past, deep stretched whoosh with air ripple, no music"),
    # HISTORIA cap. 1
    "car_alarm": (3.0, "Car alarm going off outdoors at night, classic siren wail alternating tones, distant parking lot, no music"),
    "heli_rotor": (4.0, "Military helicopter hovering close overhead, steady thumping rotor blades and turbine whine, seamless loop, no music"),
    "chain_snap": (1.0, "Heavy steel chain snapping under load, sharp metallic crack and links rattling, no music"),
    "heavy_crash": (1.5, "Huge heavy metal floodlight crashing onto concrete from a height, violent metal impact with glass shattering, no music"),
    "vault_dial": (2.5, "Bank safe combination dial being turned with precise clicks, tumblers falling into place, quiet tense close foley, no music"),
    "vault_open": (1.5, "Heavy steel vault door unlocking with a clunk and swinging open on big hinges, no music"),
    "cine_intro": (9.0, "Cinematic military thriller opening: low tense synth drone, distant war drums building slowly, deep braam hit at the end, film trailer style"),
    "cine_win": (6.0, "Cinematic victory stinger for a military thriller: powerful orchestral brass swell with drums, triumphant but dark, film ending"),
    "radio_click": (0.5, "Military radio push-to-talk click with a short burst of static squelch, no music"),
}

def _open(req, timeout=120):
    """Reintenta ante 429 (límite de pedidos) con espera creciente."""
    for i in range(6):
        try:
            return urllib.request.urlopen(req, timeout=timeout)
        except urllib.error.HTTPError as e:
            if e.code != 429 or i == 5:
                raise
            time.sleep(4 * (i + 1))

def credits():
    r = urllib.request.Request(API + "/user/subscription", headers={"xi-api-key": KEY})
    return json.load(_open(r))["character_count"]

def gen(name, secs, text):
    body = json.dumps({"text": text, "duration_seconds": secs, "prompt_influence": 0.6}).encode()
    r = urllib.request.Request(API + "/sound-generation?output_format=mp3_44100_128", data=body, method="POST",
                               headers={"xi-api-key": KEY, "Content-Type": "application/json"})
    data = _open(r).read()
    with open(os.path.join(OUT, name + ".mp3"), "wb") as f:
        f.write(data)
    return len(data)

def main():
    names = sys.argv[1:] or [n for n in SOUNDS if not any(os.path.exists(os.path.join(OUT, n + e)) for e in (".mp3", ".ogg", ".wav"))]
    os.makedirs(os.path.dirname(LEDGER), exist_ok=True)
    for n in names:
        secs, text = SOUNDS[n]
        c0 = credits()
        size = gen(n, secs, text)
        time.sleep(3.0)
        c1 = credits()
        entry = {"t": time.strftime("%Y-%m-%dT%H:%M:%S"), "name": n, "seconds": secs, "text": text, "bytes": size, "credits_before": c0, "credits_after": c1}
        open(LEDGER, "a").write(json.dumps(entry, ensure_ascii=False) + "\n")
        print(f"{n}: {size} bytes, créditos {c0} → {c1}")

if __name__ == "__main__":
    main()
