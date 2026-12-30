extends RefCounted
## CURARSE (incursión). Cada cosa sirve para lo suyo, tarda lo suyo y se ve en la mano. Las heridas las pone systems/actor/c90_heridas.gd.
## LA REGLA (dueño 27/12/2026): unas cosas PARAN la sangre y otras SUBEN la vida. La venda y el torniquete son para no morirte: la vida se queda donde está.
## Curan el botiquín, el kit quirúrgico y la inyección de vida.
##   venda      2,4 s   para TODO lo que sangra (menos el cuello, que sigue goteando); no repone nada
##   torniquete 1,7 s   lo más rápido: para el peor sangrado de un brazo o una pierna y ese miembro no vuelve a sangrar en la partida; no repone nada
##   botiquín   5,5 s   100 puntos: cierra todos los sangrados (12 cada uno) y repone vida con el resto; si se interrumpe, queda lo que no se usó
##   quirúrgico 8 s     lo anterior completo y además los huesos: te deja entero
##   analgésico 1,3 s   60 s sin renguear y con el pulso firme (la fractura sigue ahí)
##   cuello: sólo quirúrgico; la venda lo frena un rato · estamina 90 s sin cansarse
##   inyección de vida +50 · adrenalina 15 s corriendo más · placa de repuesto: la peor placa del chaleco queda nueva
## Lo que está en el cinturón o el chaleco se saca enseguida; lo de la mochila tarda 1,2 s más. La inyección y las pastillas no frenan: se camina y se corre.
## La venda y el torniquete, caminando (la pierna, despacio); lo largo, de rodillas. Se corta con el gatillo o tocando CURAR otra vez; lo largo, además, si soltás el
## joystick y lo empujás a fondo para salir. Sin class_name.

const EQUIPO := preload("res://systems/actor/equipo.gd")
const GESTO := preload("res://systems/actor/gesto.gd")
const MV := preload("res://systems/actor/c90_moves.gd")
const DOTACION := preload("res://systems/modes/dotacion.gd")
const ESPACIO := preload("res://systems/audio/espacio.gd")
const T := {"torniquete": 1.7, "bandage": 2.4, "medkit": 5.5, "surgical_kit": 8.0, "analgesico": 1.3, "inj_life": 1.6, "inj_adrenaline": 1.6, "inj_stamina": 1.6, "placa_rep": 4.2}
const DE_PIE := ["torniquete", "bandage", "analgesico", "inj_life", "inj_adrenaline", "inj_stamina"]
const SUELTO := ["analgesico", "inj_life", "inj_adrenaline", "inj_stamina"]      ## no frenan nada: se camina y se corre (dueño 30/12/2026)
const PASO_VENDA := 2.0                                     ## m/s con la venda o el torniquete en el brazo o el torso
const SON := {"torniquete": "nf_torniquete", "analgesico": "nf_pastillas", "inj_life": "nf_inyeccion", "inj_adrenaline": "nf_inyeccion", "inj_stamina": "nf_inyeccion", "placa_rep": "nf_placa_pone"}
const NOMBRE := {"torniquete": "TORNIQUETE", "bandage": "VENDA", "medkit": "BOTIQUÍN", "surgical_kit": "OPERAR", "analgesico": "ANALGÉSICO", "inj_life": "INYECCIÓN", "inj_adrenaline": "ADRENALINA", "inj_stamina": "ESTAMINA", "placa_rep": "PLACA"}
const MOCHILA_S := 1.2
const DOLOR_S := 60.0
const PUNTOS := 100.0
const PARTES := {"medkit": 3.5, "surgical_kit": 3.0}        ## lo que trae entero cada uno (en `Actor.charge` queda lo que le falta gastar)

## CONSUMIBLES NUEVOS: no llevan código. En data/items.json: `como` (a cuál se parece: gesto, sonido, modelo y tiempo) y `da` (qué hace). Se pueden juntar varios efectos:
##   vida: puntos que repone · sangre: 1 = corta los sangrados (menos el cuello) · corre: segundos corriendo más · aire: segundos sin cansarse · dolor: segundos sin renguear
## `s` cambia el tiempo que tarda; `precio` y `nivel`, la tienda; `t`, lo que dice la ficha. Cómo se carga: docs/SERVIDOR.md.
static func da(id: String) -> Dictionary:
	var d = Inventory.def(id).get("da")
	return d if d is Dictionary else {}

static func es(id: String) -> bool:
	return T.has(id) or not da(id).is_empty()
static func nombre(id: String) -> String:
	return str(NOMBRE.get(id, str(Inventory.def(id).get("corto", NOMBRE.get(EQUIPO.como(id), "CURAR"))).to_upper()))

static func _sirve(a, d: Dictionary) -> String:
	var h = a.injuries
	if float(d.get("vida", 0)) > 0.0 and a.health < a.max_health - 4.0 or int(d.get("sangre", 0)) > 0 and not h.bleeds.is_empty() and not _solo_cuello_vendado(h):
		return ""
	if float(d.get("dolor", 0)) > 0.0 and h.dolor_t < 8.0 and (h.fractura() or not h.bleeds.is_empty()):
		return ""
	if float(d.get("corre", 0)) > 0.0 and a.boost_t < 3.0 or float(d.get("aire", 0)) > 0.0 and a.estamina_t < 5.0:
		return ""
	return "Todavía te hace efecto" if d.has("corre") or d.has("aire") or d.has("dolor") else "Estás entero"

## "" = sirve ahora; si no, por qué no.
static func motivo(a, id: String) -> String:
	var h = a.injuries
	if a.inventory.count(id) <= 0:
		return "No te quedan"
	match id:
		"torniquete": return "" if not h.peor(true).is_empty() else "No sangrás de un brazo ni de una pierna"
		"bandage": return "La herida del cuello ya está vendada: buscá un kit quirúrgico" if _solo_cuello_vendado(h) else ("" if not h.bleeds.is_empty() else "No estás sangrando: la venda no repone vida")
		"medkit": return "Lo del cuello pide un kit quirúrgico" if h.cuello() and h.bleeds.size() == 1 and a.health >= a.max_health - 4.0 else "" if not h.bleeds.is_empty() or a.health < a.max_health - 4.0 else "Estás entero"
		"surgical_kit": return "" if h.fractura() or not h.bleeds.is_empty() or a.health < a.max_health - 4.0 else "Estás entero"
		"analgesico": return "" if h.dolor_t < 8.0 and (h.fractura() or not h.bleeds.is_empty()) else ("Todavía te hace efecto" if h.dolor_t >= 8.0 else "No te duele nada")
		"inj_life": return "" if a.health < a.max_health - 4.0 else "Estás entero"
		"inj_adrenaline": return "" if a.boost_t < 3.0 else "Todavía te hace efecto"
		"inj_stamina": return "" if a.estamina_t < 5.0 else "Todavía te hace efecto"
		"placa_rep": return "" if _placa(a) != "" else ("Tus placas están bien" if a.armor.get("vest") is Dictionary else "No tenés chaleco")
	return _sirve(a, da(id)) if not da(id).is_empty() else "Eso no cura"

static func _solo_cuello_vendado(h) -> bool:
	return h.bleeds.size() == 1 and h.cuello() and float(h.bleeds[0].rate) <= Injuries.CUELLO_VENDADO

## La placa más gastada del chaleco («df» o «dt»), si le falta al menos un cuarto.
static func _placa(a) -> String:
	var v = a.armor.get("vest")
	if not v is Dictionary or int(Gear.def(str(v.id)).get("lvl", 1)) < 2:
		return ""
	var m := float(Gear.def(str(v.id)).get("dur", 60.0))
	var f := float(v.get("df", v.get("dur", m)))
	var t := float(v.get("dt", v.get("dur", m)))
	var q := "df" if f <= t else "dt"
	return q if minf(f, t) < m * 0.75 else ""

## Lo que haría alguien con cabeza: primero lo que mata más rápido, y no gastar un botiquín en un rasguño. "" = no hace falta nada (o no hay con qué).
static func mejor(a) -> String:
	var h = a.injuries
	var hay := func(id: String) -> bool: return a.inventory.count(id) > 0
	var p: Dictionary = h.peor()
	var vida: float = a.health / a.max_health
	if h.cuello():                                                # nada más lo cierra; si no hay, la venda te compra tiempo
		if hay.call("surgical_kit"):
			return "surgical_kit"
		if hay.call("bandage") and float(p.rate) > Injuries.CUELLO_VENDADO:
			return "bandage"
		p = h.peor(false, true)
	if not p.is_empty():
		if h.bleeds.size() == 1 and float(p.rate) >= 1.0 and hay.call("torniquete") and motivo(a, "torniquete") == "":
			return "torniquete"
		for id in (["medkit", "bandage", "torniquete", "surgical_kit"] if vida < 0.45 else ["bandage", "torniquete", "medkit", "surgical_kit"]):
			if hay.call(id) and motivo(a, id) == "":
				return id
	if vida < 0.40 and hay.call("inj_life"):
		return "inj_life"
	if vida < 0.55:
		for id in a.inventory.items:
			if float(da(str(id)).get("vida", 0)) > 0.0 and hay.call(str(id)):
				return str(id)
	if vida < 0.72 and hay.call("medkit"):
		return "medkit"
	if h.fractura() and h.dolor_t < 8.0:
		for id in ["surgical_kit", "analgesico"]:
			if hay.call(id):
				return id
	if vida < 0.55:
		for id in ["inj_life", "medkit", "surgical_kit"]:
			if hay.call(id):
				return id
	return ""

## ¿Está sólo en la mochila? (cinturón y chaleco: a mano)
static func en_mochila(a, id: String) -> bool:
	for k in ["belt", "vest", "caja"]:
		for e in a.layout.get(k, []):
			if e is Dictionary and str(e.id) == id:
				return false
	for e in a.layout.get("pack", []):
		if e is Dictionary and str(e.id) == id:
			return true
	return false

static func usar(a, id: String) -> bool:
	if not es(id) or motivo(a, id) != "" or a.busy() or a.state != Actor.State.GROUND:
		return false
	var ojos: bool = a.is_player and a.brazos != null and a.brazos.activo
	var co: String = EQUIPO.como(id)
	var parado_: bool = co in DE_PIE
	var parado: bool = ojos and parado_
	var s: float = float(Inventory.def(id).get("s", T.get(co, 1.6))) * float(a.get_meta("cura_k", 1.0)) * a.mej.cura          # la enfermería del refugio (systems/modes/refugio.gd)
	var busca := MOCHILA_S if en_mochila(a, id) else 0.0
	var dur := s + busca
	var k0 := busca / dur
	var ev := [[k0 + 0.001, func(): ESPACIO.sonar(str(SON.get(co, "nf_madera")) if SON.has(co) else "bandage", a.global_position + Vector3.UP, -6.0, 1.0, 5.0, a) if SON.has(co) else Sfx.play("bandage", a.global_position + Vector3.UP, -6.0)]]
	if busca > 0.0:
		ev.append([0.0, func(): ESPACIO.sonar("nf_mochila", a.global_position + Vector3.UP, -8.0, 1.0, 4.0, a)])
	if id in ["medkit", "surgical_kit"]:
		for i in 20:
			var k := k0 + (1.0 - k0) * (i + 1) / 21.0
			ev.append([k, func(): _de_a_poco(a, id, i)])
	var h: Dictionary = a.injuries.peor(true) if id == "torniquete" else a.injuries.peor()
	var lugar := str(h.get("lugar", "")) if id in ["torniquete", "bandage", "medkit", "surgical_kit"] else ""
	var g := {} if ojos else _gesto(a, co, lugar, busca > 0.0)
	var o := {"anim": "" if parado else "kneel_work", "speed": 1.0, "lock": not parado, "busy": not parado, "stow_first": not parado and not ojos, "events": ev,
		"done": func():
			_puesto(a, id, lugar)
			_listo(a, id)
			a.ESP.curo(a)}
	if not g.is_empty():
		var w = a.weapon()
		var guarda: bool = g.dos or bool(g.guarda)
		var quieto: bool = g.agachado and not co in SUELTO                # con la inyección se sigue andando, también agachado
		o.merge({"anim": "crouch_aim" if quieto else "", "lock": quieto, "busy": guarda, "stow_first": guarda}, true)
		if not guarda and w != null:
			o.pose = func(k: float): return MV.una_mano_pose(a, w, k, a._zurdo(w))
	a._start_proc("curar", dur, o)
	a._proc["gesto"] = g
	a._proc["busy"] = not g.is_empty() and (bool(g.dos) or bool(g.guarda))          # el fusil, a la espalda
	a._proc["que"] = id
	a._proc["lugar"] = lugar
	a._proc["paso"] = PASO_VENDA if parado_ else 0.8
	if co in SUELTO:
		a._proc["paso"] = 99.0
	elif lugar.begins_with("pierna"):
		a._proc["paso"] = 0.8
	a._proc["anda"] = co in DE_PIE                                   # lo rápido no se corta por caminar ni correr
	a._proc["solto"] = false
	a._proc["k0"] = k0
	if not parado and not ojos and g.is_empty():
		a._objeto_mano(id)
	return true

## Qué gesto le toca. La mano libre atiende su mismo lado: si la herida está en el otro, primero guarda el fusil. Lo largo, con una rodilla en el piso.
static func _gesto(a, id: String, lugar: String, de_mochila: bool) -> Dictionary:
	var w = a.weapon()
	var zur: bool = w != null and a._zurdo(w)
	var lado := lugar.get_slice("_", 1)
	var donde := lugar.get_slice("_", 0)
	if not donde in ["brazo", "pierna"]:
		donde = "torso"
		lado = ""
	var j: bool = zur if lado == "" else lado == "d"
	var g: Dictionary = GESTO.plan(id, donde, a.posture == "crouch" or id in ["medkit", "surgical_kit"], j, de_mochila)
	if not g.is_empty():
		g.guarda = w != null and j != zur
	return g

## La venda o el torniquete quedan a la vista donde se pusieron (assets/equipo/oliver/cu_puesto.res: nueve partes, un bit cada una).
static func _puesto(a, id: String, lugar: String) -> void:
	if not id in ["torniquete", "bandage", "medkit", "surgical_kit"]:
		return
	var n := ["brazo_i", "brazo_d", "pierna_i", "pierna_d"].find(lugar)
	if n < 0 and (id == "torniquete" or not lugar in ["torso", "abdomen"]):
		return
	EQUIPO.poner_venda(a, 5 + n if id == "torniquete" else (4 if n < 0 else n))

## Botiquín y kit quirúrgico: 20 partes. Primero cierra los sangrados, después repone vida. Lo gastado queda gastado aunque se corte.
static func _de_a_poco(a, id: String, i: int) -> void:
	var h = a.injuries
	var entero: bool = id == "surgical_kit"
	var full := float(PARTES[id])
	var pts := float(a.charge.get(id, full)) / full * PUNTOS
	if i >= 2 and i % 3 == 2 and not h.peor().is_empty():
		if entero or not h.peor(false, true).is_empty():
			h.cerrar(h.peor() if entero else h.peor(false, true))
		pts -= 0.0 if entero else 12.0
	var sube: float = minf((a.max_health - a.health) / maxf(20.0 - i, 1.0), 100.0) if entero else minf(minf(5.0, a.max_health - a.health), maxf(pts, 0.0))
	a.heal(sube)
	pts -= 0.0 if entero else sube
	a.charge[id] = maxf(pts, 0.0) / PUNTOS * full

static func _listo(a, id: String) -> void:
	var h = a.injuries
	if a.is_player:                                              # para los encargos: qué usaste y cuántas veces
		var c: Dictionary = a.get_meta("curas", {})
		c[id] = int(c.get(id, 0)) + 1
		a.set_meta("curas", c)
	match id:
		"torniquete":
			var t: Dictionary = h.peor(true)
			if not t.is_empty():
				h.atado[str(t.lugar)] = true
				h.cerrar(t)
		"bandage":
			h.cerrar_todo(false)
			if h.cuello():
				h._poner_ritmo(h.peor(), Injuries.CUELLO_VENDADO)
				h.peor().treat = "surgical"
				if a.is_player:
					a.get_tree().call_group("hud", "toast", "EL CUELLO SIGUE GOTEANDO: BUSCÁ UN KIT QUIRÚRGICO")
			elif a.is_player:
				a.get_tree().call_group("hud", "toast", "SANGRADO DETENIDO" + (" · PARA SUBIR LA VIDA: INYECCIÓN O BOTIQUÍN" if a.health < a.max_health * 0.7 else ""))
		"medkit":
			if float(a.charge.get(id, 0.0)) > 0.12 * float(PARTES[id]):
				return                                                     # le queda: sigue en la mochila («Botiquín 40 %»)
			a.charge.erase(id)
		"surgical_kit":
			h.cerrar_todo()
			h.atado = {}
			h.leg_broken = false
			h.arm = 0.0
			h.hand = 0.0
			h.head = 0.0
			a.heal(a.max_health)
			a.charge.erase(id)
		"analgesico": h.dolor_t = DOLOR_S
		"inj_life":
			a.heal(50.0)
			if a.is_player and not Injuries.real:
				var q: int = DOTACION.quedan(a, id) - 1
				a.get_tree().call_group("hud", "toast", "+50 DE VIDA" + (" · TE QUEDAN %d JERINGAS" % q if q >= 0 else ""))
		"inj_adrenaline": a.boost_t = maxf(a.boost_t, 15.0)
		"inj_stamina":
			a.estamina_t = 90.0
			a.aire = 1.0
		"placa_rep":
			var v: Dictionary = a.armor.vest
			var q := _placa(a)
			if q == "":
				return
			var m := float(Gear.def(str(v.id)).get("dur", 60.0))
			v[q] = m
			v["dt" if q == "df" else "df"] = float(v.get("dt" if q == "df" else "df", v.get("dur", m)))
			v["dur"] = (float(v.df) + float(v.dt)) * 0.5
		_:
			var d := da(id)
			if float(d.get("vida", 0)) > 0.0:
				a.heal(float(d.vida))
			if int(d.get("sangre", 0)) > 0:
				h.cerrar_todo(false)
			if float(d.get("corre", 0)) > 0.0:
				a.boost_t = maxf(a.boost_t, float(d.corre))
			if float(d.get("aire", 0)) > 0.0:
				a.estamina_t = maxf(a.estamina_t, float(d.aire))
				a.aire = 1.0
			if float(d.get("dolor", 0)) > 0.0:
				h.dolor_t = maxf(h.dolor_t, float(d.dolor))
	a.inventory.remove(id)

## Cortar lo que se está haciendo.
static func cortar(a) -> bool:
	if str(a._proc.get("id", "")) != "curar":
		return false
	a._proc = {}
	a._anim = ""
	a._objeto_mano("")
	return true
