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
    # --- torre NIGHTFALL: puertas, cofres, ascensor, helicóptero (los rivales también los escuchan)
    "nf_puerta_madera": (1.1, 5, "Solid office wooden door opening: handle turned down, latch click, short soft hinge creak" + F),
    "nf_puerta_metal": (1.1, 5, "Heavy fire exit steel door opening: push bar clunk, thick latch and hinge" + F),
    "nf_puerta_boveda": (2.6, 4, "Massive bank vault door unlocking and opening: heavy steel bolts retracting one after another, deep metallic clunk and slow heavy hinge" + F),
    "nf_puerta_cierra": (0.8, 5, "Office door closing gently, solid latch click with a short wooden thud" + F),
    "nf_tarjeta": (0.8, 4, "Electronic keycard reader accepting a card: one short clean beep and an electric door strike unlocking clack" + F),
    "nf_tarjeta_no": (0.6, 4, "Electronic keycard reader denied: two short low buzzes, electronic" + F),
    "nf_boton": (0.5, 4, "Elevator call button pressed, one firm plastic click" + F),
    "nf_asc_puerta": (1.6, 4, "Elevator sliding doors moving, smooth motor whir and soft metal rollers, ends with a gentle bump" + F),
    "nf_asc_viaje": (4.0, 3, "Inside a moving modern elevator, low electric motor hum with light cable rumble, constant" + F),
    "nf_asc_campana": (1.3, 4, "Elevator arrival ding, single soft bell tone, real lobby elevator" + F),
    "nf_llave_luz": (0.5, 4, "Wall light switch flipped once, crisp plastic click" + F),
    "nf_corte": (2.2, 4, "Building power failure: heavy electrical breaker slams off, lights and ventilation die winding down to silence, deep, no music"),
    "nf_radio": (1.6, 4, "Military radio handset: push to talk click, short burst of static and squelch tail, no words, no voices"),
    "nf_madera": (0.9, 4, "Opening a wooden crate lid, dry wood creak and nails giving way" + F),
    "nf_baul": (1.0, 4, "Opening a hard plastic military case: two metal latches snap open, lid lifts" + F),
    "nf_armario": (0.9, 4, "Opening a wooden wardrobe cabinet door, magnetic catch pop and small hinge creak" + F),
    "nf_teclado": (1.2, 4, "Fast short typing on an office computer keyboard, about six key presses and an enter" + F),
    "nf_cajon": (0.8, 4, "Office desk drawer pulled open, metal rails sliding and a soft stop, papers shift" + F),
    "nf_carton": (0.8, 4, "Hands rummaging through a cardboard box and papers, quick" + F),
    "nf_lata": (0.8, 4, "Thin metal locker door opened, sheet metal rattle and latch" + F),
    "nf_caja_fuerte": (1.8, 4, "Steel safe opened: keypad motor bolt whirs, thick handle turned, heavy steel door swings" + F),
    "nf_heladera": (0.9, 4, "Kitchen refrigerator door opened, rubber seal pops, bottles clink softly" + F),
    "nf_billetes": (0.8, 4, "Grabbing a thick stack of banknotes and flicking through it with the thumb" + F),
    "nf_oro": (0.8, 4, "Heavy gold bar lifted and set on another gold bar, dense dull metallic clunk" + F),
    "nf_registradora": (0.9, 4, "Old cash register drawer popping open, mechanical clack and coins shift, small bell" + F),
    "nf_mochila": (0.9, 4, "Nylon backpack zipper opened quickly and gear shoved inside, fabric rustle" + F),
    "nf_heli": (12.0, 1, "Helicopter hovering very close above a rooftop, deep rotor blade thumps and turbine, constant steady loop, no music, no voices"),
    "nf_ambiente": (18.0, 1, "Empty office building at night, very quiet room tone, faint air conditioning, distant muffled city hum, seamless ambience, no music, no voices"),
    "me_dan": (0.7, 6, "Bullet slamming into a ballistic vest plate heard from inside the body, deep punchy chest thud with a short breath knocked out" + F),
    "me_dan_casco": (0.7, 4, "Bullet glancing off a ballistic helmet heard from inside, hard hollow crack with a short metallic ring" + F),
    # --- protección, vidrios, curación y sucesos del edificio
    "placa_frena": (0.7, 5, "Rifle bullet stopped by a ceramic body armor plate on a person a few meters away, hard dense clack with a dull thump, no ricochet whine" + F),
    "placa_rota": (0.9, 5, "Ceramic ballistic plate shattering, sharp dry crack and small tile fragments crumbling inside fabric" + F),
    "casco_frena": (0.6, 5, "Bullet striking an aramid combat helmet from a few meters away, short hard knock, hollow composite tock" + F),
    "nf_vidrio": (1.6, 6, "Large office window pane shattering from a gunshot, bright burst of glass and shards raining on a tiled floor" + F),
    "nf_vidrio_raja": (0.6, 4, "Bullet punching a hole in thick window glass, sharp crack with spiderweb fracture, glass stays in the frame" + F),
    "nf_vidrio_pisa": (0.5, 6, "One boot step crunching on broken window glass shards on a hard floor" + F),
    "nf_viento": (12.0, 1, "Wind on the outside ledge of a very tall building at night, low steady gusts, far city hum below, constant, no music, no voices"),
    "nf_telefono": (3.0, 3, "Office desk phone ringing in an empty office at night, two rings, realistic electronic ringer" + F),
    "nf_alarma": (3.0, 3, "Building security alarm siren indoors, slow two tone electronic wail, slightly distant" + F),
    "nf_crujido": (2.0, 5, "Tall building structure settling at night, low distant metallic creak and a soft knock in the pipes" + F),
    "nf_torniquete": (1.6, 4, "Combat tourniquet applied: strap pulled tight, velcro ripping and a plastic windlass rod turned and locked" + F),
    "nf_inyeccion": (0.8, 4, "Auto-injector used: plastic cap pops off, spring loaded click and a tiny hiss" + F),
    "nf_pastillas": (0.8, 4, "Pill blister opened, two pills popped out of foil quickly" + F),
    "nf_placa_pone": (1.4, 4, "Sliding a ballistic plate into a plate carrier, velcro flap ripped open, dense plate pushed in and flap pressed closed" + F),
    "nf_pieza": (1.0, 4, "Mounting an optic on a rifle rail: metal clamp slides on and a small lever snaps locked" + F),
}

# SESIONES DE PASOS (dueño 25/12/2026: «los pasos se escuchan horribles… 100 % AAA»): nada de un golpe suelto por toma. Una grabación larga de la misma persona en el mismo piso, a ritmo
# parejo; pasos.py la corta paso por paso y así las variantes suenan a la misma bota. Se probaron 36 pedidos (135 tomas, docs/audio/elevenlabs_ledger.jsonl): los que describen la escena con
# pocas palabras dieron mejores pasos que los de estudio «seco y limpio». Quedan los que se usan. Una capa de roce de ropa se probó y se descartó: tapaba el paso.
B, B0 = "Footsteps of a man in military combat boots ", "Studio foley recording of a soldier wearing heavy rubber-soled combat boots "
C0 = ", steady even rhythm with a clear short silence between footsteps, each step has a full heel strike and toe roll, natural weight, close microphone, dry, clean, detailed, no reverb, no music, no voices, no background noise"
R0 = ", steady running rhythm, every footfall separate and clear, strong weight and push off, close microphone, dry, clean, detailed, no reverb, no music, no voices, no breathing, no background noise"
for n, (seg, k, t) in {"ses2a_concreto_camina": (10.0, 2, B + "walking on a concrete floor in an empty parking garage, realistic foley, close up"),
        "ses2a_ceramica_camina": (10.0, 2, B + "walking on hard tile floor in an office hallway, realistic foley, close up"), "ses2a_ceramica_corre": (10.0, 2, B + "running on hard tile floor in an office hallway, realistic foley, close up"),
        "ses3a_madera_camina": (10.0, 3, B + "walking on a wooden floor in an old house, realistic field recording, close up"), "ses3b_metal_corre": (10.0, 3, B + "running on a thick metal floor inside a ship corridor, realistic field recording, close up"),
        "ses_metal_corre": (10.0, 3, B0 + "running on a thick solid steel deck plate" + R0), "ses3a_tierra_corre": (10.0, 3, B + "running on a dry dirt path with small gravel, crunchy, realistic foley, close up"),
        "ses_asfalto_camina": (14.0, 3, B0 + "walking slowly on outdoor asphalt with a little fine grit" + C0), "ses_asfalto_corre": (10.0, 3, B0 + "running on outdoor asphalt with a little fine grit" + R0),
        "ses_alfombra_camina": (14.0, 3, B0 + "walking slowly on thick office carpet, soft and muffled" + C0), "ses3b_alfombra_corre": (10.0, 3, B + "jogging on carpet, soft footfalls and light sole scuff, realistic foley, close up"),
        "ses2a_duro_sigilo": (10.0, 2, B + "sneaking slowly on a concrete floor, soft careful steps with light sole scuff, realistic foley, close up")}.items(): S[n] = (seg, k, t)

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
