class_name Injuries
extends RefCounted
## LAS HERIDAS de un personaje. Una bala saca la mitad de su daño al pegar (Actor.take_damage) y la otra mitad es la herida que deja: 4 balas de fusil en el
## pecho, 1 en la cabeza (3,5×), 6–7 en brazos y piernas. Un puñetazo en la cabeza puede marear y una explosión cerca deja sordo un rato.
##
## HERIDAS POR LUGAR (sólo en la incursión: `real`). La bala que ENTRA (la que frenó una placa no) deja un sangrado leve o fuerte en ese lugar y a veces
## quiebra una pierna o un brazo. Un lugar sangra una sola vez: si ya sangraba y vuelve a entrar, pasa a fuerte. Lo que gotea queda en el piso: es un rastro.
## Cómo se cura cada cosa: systems/actor/curar.gd. (Hasta la 0.99.20 había además una anatomía entera, con huesos y órganos: se sacó.)

signal changed

static var real := false                    ## la partida es una incursión (lo pone c90_game al armarla)
const LEVE := 0.45                          ## vida por segundo
const FUERTE := 1.5
const NOMBRES := {"cabeza": "la cabeza", "cuello": "el cuello", "torso": "el torso", "abdomen": "el abdomen", "brazo_i": "el brazo izquierdo", "brazo_d": "el brazo derecho",
	"pierna_i": "la pierna izquierda", "pierna_d": "la pierna derecha"}
const P_FUERTE := {"cabeza": 0.15, "cuello": 0.85, "torso": 0.26, "abdomen": 0.42, "brazo": 0.24, "pierna": 0.32}      ## con una bala común de 30 de daño
const CUELLO := 2.1                        ## el cuello no perdona: sin operar te vas en menos de un minuto; con una venda apretada, en dos y medio
const CUELLO_VENDADO := 0.65
const P_LEVE := 0.50
const P_QUIEBRA := {"brazo": 0.24, "pierna": 0.30}
var bleeds: Array = []                     ## [{rate, treat, text, src: Blood.BleedSource, lugar}]
var leg_broken := false
var arm := 0.0                             ## 0..1 brazo
var hand := 0.0                            ## 0..1 mano
var head := 0.0                            ## 0..1 conmoción
var deaf := 0.0                            ## segundos de sordera (una explosión cerca)
var atado := {}                             ## brazos y piernas con torniquete: no vuelven a sangrar hasta operarse
var dolor_t := 0.0                          ## s que faltan del analgésico: sin rengueo y con pulso firme

var bleeding: float:                       ## vida por segundo que pierde en total
	get:
		var s := 0.0
		for b in bleeds:
			s += float(b.rate)
		return s

## Lo que hiere ese golpe además de lo que saca al pegar. Devuelve la vida que resta.
func process(a: Actor, info: Dictionary) -> float:
	var t := str(info.get("type", "bullet"))
	var zona := str(info.get("zone", "torso"))
	match t:
		"bullet", "fragment", "knife":
			if real and int(info.get("freno", 0)) != 2:
				_herir(a, info)
			return float(info.get("damage", 10.0)) * (float(Actor.ZONE_MULT.get(zona, 1.0)) if t != "knife" else 1.0) * (1.0 - float(info.get("armor_block", 0.0))) * 0.5
		"punch":
			if zona in ["head", "neck"] and randf() < 0.2:
				head = minf(head + 0.3, 1.0)
				changed.emit()
		"blast":
			if float(info.get("distance", 3.0)) < float(info.get("radius", 5.0)) * (0.7 if info.get("closed", false) else 0.5):
				deaf = maxf(deaf, 8.0)
				changed.emit()
	return 0.0

static func lugar(zona: String, hueso: String) -> String:
	var l := "_i" if "Left" in hueso else "_d"
	return {"head": "cabeza", "neck": "cuello", "pelvis": "abdomen", "arm": "brazo" + l, "leg": "pierna" + l}.get(zona, "torso")

func _herir(a: Actor, info: Dictionary) -> void:
	var l := lugar(str(info.get("zone", "torso")), str(info.get("bone", "")))
	var c := l.get_slice("_", 0)
	var fx: Dictionary = info.get("ammo_fx", {})
	var k := clampf(float(info.get("damage", 20.0)) / 30.0, 0.35, 1.6) * (0.5 if int(info.get("freno", 0)) == 1 else 1.0)
	var antes := en(l)
	if l == "cuello":                                          # siempre es grave y sólo la cierra el kit quirúrgico (dueño 27/12/2026)
		if antes.is_empty():
			sangrar(a, l, CUELLO, str(info.get("bone", "")), info.get("point", a.global_position + Vector3.UP * 1.5), info.get("dir", Vector3.FORWARD))
			antes = bleeds[-1]
			antes["cuello"] = true
		else:
			_poner_ritmo(antes, CUELLO)
		antes["treat"] = "surgical"
		if antes.src != null:
			antes.src.arterial = true
		if a.is_player:
			a.get_tree().call_group("hud", "toast", "TE DIERON EN EL CUELLO: NECESITÁS UN KIT QUIRÚRGICO")
		changed.emit()
		return
	if not antes.is_empty():
		if float(antes.rate) < FUERTE and randf() < 0.55:
			_poner_ritmo(antes, FUERTE)
	elif not atado.has(l):
		var az := randf()
		var f := float(P_FUERTE[c]) * k * float(fx.get("blood", 1.0))
		if az < f + P_LEVE * k:
			sangrar(a, l, FUERTE if az < f else LEVE, str(info.get("bone", "")), info.get("point", a.global_position + Vector3.UP * 1.1), info.get("dir", Vector3.FORWARD))
	if P_QUIEBRA.has(c) and randf() < float(P_QUIEBRA[c]) * k * float(fx.get("bone", 1.0)):
		if c == "pierna":
			leg_broken = true
		else:
			arm = maxf(arm, 0.7)
	changed.emit()

func sangrar(a: Actor, l: String, ritmo: float, hueso: String, punto: Vector3, dir: Vector3) -> void:
	var b := {"rate": ritmo, "treat": "bandage" if ritmo < 1.0 else "medkit", "text": "Sangra " + str(NOMBRES[l]), "src": null, "lugar": l}
	if a != null and a.skel != null and a.is_inside_tree() and a.skel.find_bone(hueso) >= 0:
		var s := Blood.BleedSource.new()
		s.rate = ritmo * 1.6
		s.setup(a, hueso, punto, -dir)
		b.src = s
	bleeds.append(b)

func en(l: String) -> Dictionary:
	for b in bleeds:
		if str(b.get("lugar", "")) == l:
			return b
	return {}

func _poner_ritmo(b: Dictionary, r: float) -> void:
	b.rate = r
	b.treat = "bandage" if r < 1.0 else "medkit"
	if b.src and is_instance_valid(b.src):
		b.src.rate = r * 1.6

func cerrar(b: Dictionary) -> void:
	if b.get("src") and is_instance_valid(b.src):
		b.src.queue_free()
	bleeds.erase(b)
	changed.emit()

## `opera`: el kit quirúrgico, lo único que cierra el cuello.
func cerrar_todo(opera := true) -> void:
	for b in bleeds.duplicate():
		if opera or not b.has("cuello"):
			cerrar(b)
func cuello() -> bool:
	return bleeds.any(func(b): return b.has("cuello"))

## La peor hemorragia (o {}): `miembro` = sólo brazos y piernas, que es donde sirve un torniquete.
func peor(miembro := false, sin_cuello := false) -> Dictionary:
	var m := {}
	for b in bleeds:
		if sin_cuello and b.has("cuello"):
			continue
		if (not miembro or str(b.get("lugar", "")).get_slice("_", 0) in ["brazo", "pierna"]) and float(b.rate) > float(m.get("rate", 0.0)):
			m = b
	return m

func fractura() -> bool:
	return leg_broken or arm > 0.0 or hand > 0.0

func renguea() -> bool:
	return leg_broken and dolor_t <= 0.0

## Cuánto abre los tiros y cuánto frena los pies (con el analgésico puesto, nada).
func aim_penalty() -> float:
	return 1.0 if dolor_t > 0.0 else 1.0 + arm * 1.6 + hand * 2.4 + head
func speed_mult() -> float:
	return 1.0 if dolor_t > 0.0 else clampf(1.0 - 0.035 * bleeds.size(), 0.6, 1.0)

## Al morir, lo que brotaba gotea un rato y se corta.
func on_death() -> void:
	for b in bleeds:
		if b.src and is_instance_valid(b.src):
			b.src.arterial = false
			b.src.rate = minf(float(b.rate), 1.5)
			var s: Node = b.src
			s.get_tree().create_timer(6.0).timeout.connect(func(): if is_instance_valid(s): s.queue_free())
