extends Injuries
## Daño de las balas SIN anatomía. Actor.take_damage (congelado en la APK) resta la mitad del daño de la bala y la otra mitad la sumaba la
## anatomía según el órgano que rompía. Al sacar la anatomía (0.91) esa mitad se perdió: un operador aguantaba 7 balas de fusil en el pecho.
## Acá se repone: 4 balas de fusil en el pecho, 1 en la cabeza (3,5×), 6–7 en brazos y piernas. Sin class_name (paquete de código).
##
## HERIDAS POR LUGAR (0.99, sólo en la incursión: `real`). La bala que ENTRA (la que frenó una placa no) deja un sangrado leve o fuerte en ese lugar y a veces
## quiebra una pierna o un brazo. Un lugar sangra una sola vez: si ya sangraba y vuelve a entrar, pasa a fuerte. Lo que gotea queda en el piso: es un rastro.
## Cómo se cura cada cosa: systems/actor/curar.gd.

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
var atado := {}                             ## brazos y piernas con torniquete: no vuelven a sangrar hasta operarse
var dolor_t := 0.0                          ## s que faltan del analgésico: sin rengueo y con pulso firme

func process(actor: Actor, info: Dictionary) -> Dictionary:
	var res := super.process(actor, info)
	if float(res.get("hp", 0.0)) <= 0.0 and str(info.get("type", "")) in ["bullet", "fragment", "knife"]:
		var k := float(Actor.ZONE_MULT.get(str(info.get("zone", "torso")), 1.0)) if str(info.type) != "knife" else 1.0
		res["hp"] = float(info.get("damage", 10.0)) * k * (1.0 - float(info.get("armor_block", 0.0))) * 0.5
	if real and str(info.get("type", "")) in ["bullet", "fragment", "knife"] and int(info.get("freno", 0)) != 2:
		_herir(actor, info)
	return res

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
	_actor = a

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
func aim_penalty() -> float:
	return 1.0 if dolor_t > 0.0 else super.aim_penalty()
func speed_mult() -> float:
	return 1.0 if dolor_t > 0.0 else super.speed_mult()
