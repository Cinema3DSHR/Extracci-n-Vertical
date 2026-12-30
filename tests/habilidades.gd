extends Node
## HABILIDADES, ESPECIALIDADES y DATOS: que se paguen y se abran como dicen, que cada una cambie de verdad lo que promete (medido en el cuerpo, en partida), que las ocho
## especialidades hagan lo suyo y den experiencia sólo por usarlas, que los rivales las tengan y las usen, y que el promedio de bajas mueva su nivel.
##   godot --headless --fixed-fps 60 --path . tests/habilidades.tscn           · con carpeta (xvfb, 1600x720): fotos
const HAB := preload("res://systems/actor/habilidades.gd")
const ESP := preload("res://systems/actor/especialidades.gd")
const DATOS := preload("res://systems/modes/datos.gd")
const REJ := preload("res://systems/inventory/rejilla.gd")
const RIV := preload("res://systems/ai/rivales.gd")
const TRAMPA := preload("res://systems/weapons/trampa.gd")
const O := Vector3(0, 200, 0)
var g
var p
var riv
var fallas := 0
var out := ""

func ok(c: bool, t: String) -> void:
	print(("  ok    " if c else "  FALLA ") + t)
	fallas += 0 if c else 1
func _f(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
func _foto(n: String) -> void:
	if out == "":
		return
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])

func _ready() -> void:
	seed(7)
	Profile.set_process(false)
	var l := OS.get_cmdline_user_args()
	if not l.is_empty():
		out = l[0]
		DirAccess.make_dir_recursive_absolute(out)
	Profile.reset()
	Profile.selected.erase("habilidades")
	Profile.selected.erase("esp_xp")
	Profile.selected.erase("esp_elegida")
	Profile.selected.erase("datos")
	REJ.al_dia()
	_arbol()
	_datos()
	_carga()
	await _pantallas()
	await _partida()
	print("HABILIDADES: %d FALLAS" % fallas)
	get_tree().quit(1 if fallas else 0)

func _arbol() -> void:
	Profile.xp = 0
	ok(HAB.falta("mira") == "Te falta 1 punto" and not HAB.hay(), "recién empezado no hay puntos")
	Profile.xp = 399
	ok(HAB.libre() == 0, "sin subir de nivel, tampoco")
	Profile.xp = 400
	ok(HAB.hay() and HAB.libre() == 1 and HAB.subir("mira") and HAB.paso("mira") == 1 and HAB.libre() == 0, "al llegar al nivel 2, un punto; con él, el primer paso")
	ok(Profile.xp == 400 and Progression.level() == 2, "la experiencia y el nivel no se tocan")
	ok(HAB.falta("punteria").begins_with("Se abre"), "la segunda de la rama está cerrada hasta el paso 3 de la primera")
	Profile.xp = 4000
	HAB.subir("mira")
	ok(HAB.falta("mira").begins_with("Pide nivel") or HAB.subir("mira"), "cada paso pide su nivel (%s)" % HAB.falta("mira"))
	Profile.xp = 700000
	while HAB.subir("mira"):
		pass
	ok(HAB.paso("mira") == 10 and HAB.falta("mira") == "AL MÁXIMO", "llega a 10 y ahí termina")
	ok(HAB.falta("punteria") == "", "con la primera en 3 o más, la segunda se abre")
	var t := 0
	for c in HAB.CUESTA:
		t += int(c)
	var x := 0
	for lv in range(1, 50):
		x += Progression.xp_need(lv)
	ok(HAB.H.size() == 16 and HAB.puntos(x) == 149 and HAB.puntos(x + 3000) == 151, "una entera cuesta %d puntos; en el nivel 50 se juntan %d y siguen de a uno cada %d XP" % [t, HAB.puntos(x), HAB.PASADO])
	ok(HAB.puntos(700000) >= t * 16, "con mucho juego alcanza para las 16")
	var ant := 0
	for y in range(0, 300000, 997):
		if HAB.puntos(y) < ant:
			ok(false, "los puntos nunca bajan")
		ant = HAB.puntos(y)
	for k in 9:
		if HAB.CUESTA[k + 1] < HAB.CUESTA[k] or HAB.PIDE[k + 1] <= HAB.PIDE[k]:
			ok(false, "cada paso cuesta igual o más que el anterior")
	# de ida y vuelta por el archivo (los enteros vuelven con coma)
	var d = JSON.parse_string(JSON.stringify(Profile.to_dict()))
	Profile.from_dict(d)
	ok(HAB.paso("mira") == 10, "queda guardado")
	Profile.selected.erase("habilidades")
	Profile.xp = 0

func _datos() -> void:
	ok(DATOS.nivel("rap") <= 4, "el que recién empieza: rivales de nivel %d" % DATOS.nivel("rap"))
	DATOS.sumar("duelo", 6, 3, 2, true)
	DATOS.sumar("incursion", 1, 1, 0, false)
	ok(is_equal_approx(DATOS.kdr("rap"), 2.0) and is_equal_approx(DATOS.kdr("ext"), 1.0), "cada modo lleva su promedio (rápidas %s, extracción %s)" % [DATOS.kdr_texto("rap"), DATOS.kdr_texto("ext")])
	for i in 12:
		DATOS.sumar("duelo", 12, 3, 4, true)
	var alto := DATOS.nivel("rap")
	for i in 12:
		DATOS.sumar("duelo", 1, 9, 0, false)
	var bajo := DATOS.nivel("rap")
	ok(alto >= 8 and bajo <= 2, "si venís muy bien te tocan mejores (%d) y si venís mal, peores (%d)" % [alto, bajo])
	ok(DATOS.nivel("ext") < 5 and int(DATOS.de("rap").p) == 25 and DATOS.de("rap").ult.size() == 12, "un modo no mueve al otro; se guardan las doce últimas")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var v := {}
	for i in 60:
		v[DATOS.reparte(5, rng)] = true
	ok(v.size() >= 5, "con nivel 5 hay rivales de %d niveles distintos (%s)" % [v.size(), str(v.keys())])
	RIV.datos().erase("apr")
	RIV.aprende("radar", 0.35)
	RIV.aprende("radar", 0.35)
	RIV.aprende("veloz", -0.15)
	ok(RIV.aprendio("radar") > 0.6 and RIV.aprendio("veloz") < 0.0, "los rivales aprenden de lo que les sale y aflojan con lo que no")
	RIV.datos().erase("apr")
	Profile.selected.erase("datos")

## La CARGA: casillas de más que sobreviven a guardar y abrir, y que al dejarla devuelven al alijo lo que ya no entra.
func _carga() -> void:
	var antes := REJ.casillas("bolsa")
	ESP.elegir("carga")
	ok(REJ.casillas("bolsa") == antes + 1, "CARGA nivel 1: una casilla más (%d → %d)" % [antes, REJ.casillas("bolsa")])
	Profile.selected["esp_xp"] = {"carga": 9500}
	ok(ESP.nivel("carga") == 10 and REJ.casillas("bolsa") == antes + 4, "en nivel 10, cuatro")
	REJ.al_dia()
	for i in REJ.casillas("bolsa"):
		Profile.contents.bolsa[i] = {"id": "bandage", "n": 1, "r": 0}
	Profile.from_dict(JSON.parse_string(JSON.stringify(Profile.to_dict())))
	REJ.al_dia()
	var n: int = Profile.contents.bolsa.filter(func(e): return e is Dictionary).size()
	ok(n == antes + 4, "lo que va en las casillas de más queda guardado (%d)" % n)
	var hay := int(Profile.supplies.get("bandage", 0))
	ESP.elegir("radar")
	var q := 0
	for e in Profile.contents.bolsa:
		q += int(e.n) if e is Dictionary else 0
	ok(REJ.casillas("bolsa") == antes and q + int(Profile.supplies.get("bandage", 0)) - hay == antes + 4, "al dejarla no se pierde nada: lo que no entra va al alijo")
	Profile.selected.erase("esp_xp")

func _pantallas() -> void:
	Profile.xp = 9000
	for i in 4:
		HAB.subir("mira")
	HAB.subir("punteria")
	HAB.subir("paso_mira")
	HAB.subir("oido")
	Profile.selected["esp_xp"] = {"radar": 620, "fantasma": 160, "medico": 40}
	for q in [[3, 1], [0, 1], [5, 1], [2, 1], [1, 0], [4, 1]]:
		DATOS.sumar("incursion", q[0], q[1], 1 if q[0] > 1 else 0, q[1] == 0)
	for q in [[8, 5], [11, 7], [4, 9], [14, 6], [9, 8]]:
		DATOS.sumar("duelo", q[0], q[1], q[0] / 4, q[0] > q[1])
	var h = load("res://systems/ui/operador_ui.gd").new()
	add_child(h)
	await _f(3)
	ok(h.find_children("H_*", "", true, false).size() == 16, "el árbol muestra las 16")
	await _foto("op_habilidades")
	h.hoja = "esp"
	h.armar()
	await _f(3)
	ok(h.find_children("E_*", "", true, false).size() == 8, "y las 8 especialidades")
	await _foto("op_especialidades")
	h.hoja = "dat"
	h.armar()
	await _f(3)
	await _foto("op_datos")
	h.hoja = "hab"
	h.queue_free()
	for id in ESP.ORDEN:
		for n in [1, 10]:
			if ESP.siempre(id, n) == "" or ESP.boton(id, n) == "" or "%" in ESP.boton(id, n).replace(" %", ""):
				ok(false, "%s nivel %d: los textos" % [id, n])
	Profile.selected.erase("habilidades")
	Profile.selected.erase("esp_xp")
	Profile.selected.erase("datos")
	await _f(2)

# ------------------------------------------------------------------------------------------------ en partida

func _nivel10() -> Dictionary:
	var d := {}
	for id in HAB.H:
		d[id] = 10
	return d

func _partida() -> void:
	g = load("res://systems/core/c90_game.gd").new()
	g.map_script = load("res://systems/map/laboratorio_map.gd")
	g.map_estilo = "laboratorio"
	g.modo = "duelo"
	g.modo_n = 3
	add_child(g)
	await _f(40)
	g.controller.set_physics_process(false)
	g.partida.sin_premio = true
	p = g.player
	var bots: Array = g.partida.gente.filter(func(b): return b != g.partida.yo)
	ok(bots.all(func(b): return b.a.mej.esp != "" and b.a.mej.hab.size() == 16), "los %d de la partida tienen habilidades y especialidad: %s" % [bots.size(), ", ".join(bots.map(func(b): return "%s %d" % [b.a.mej.esp, b.a.mej.n]))])
	g.partida.set_process(false)
	g.partida.set_physics_process(false)
	for b in bots:
		b.a.process_mode = Node.PROCESS_MODE_DISABLED
		b.a.global_position = O + Vector3(60 + randf() * 9, 0, 60)
	riv = bots.filter(func(b): return b.eq != 1)[0].a
	var st := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = Vector3(200, 1, 200)
	st.add_child(c)
	add_child(st)
	st.global_position = O - Vector3(0, 0.5, 0)
	preload("res://systems/audio/c90_pasos.gd").pisos.append([-100.0, -100.0, 100.0, 100.0, O.y, "concrete"])
	p.global_position = O
	riv.process_mode = Node.PROCESS_MODE_INHERIT
	riv.visible = true
	await _f(5)
	await _cuerpo()
	await _especialidades()

func _pone(h := {}, e := "", n := 0) -> void:
	p.mej = ESP.efecto(h, e, n)
	p.spec_cd = 0.0
	p.injuries.cerrar_todo()
	p.health = p.max_health
	p.protegido = 0.0

## Cuánto anda en un segundo con la entrada `mv`.
func _anda(mv: Vector2, agacha := false, mira := 0.0) -> float:
	p.global_position = O
	p.inp.move = mv
	p.inp.crouch = agacha
	p.crouching = agacha
	p.posture = "crouch" if agacha else "stand"
	for i in 40:
		p.inp.move = mv
		p.inp.crouch = agacha
		p.apunta_mira = mira
		await get_tree().physics_frame
	var a: Vector3 = p.global_position
	for i in 60:
		p.inp.move = mv
		p.inp.crouch = agacha
		p.apunta_mira = mira
		await get_tree().physics_frame
	var d: float = p.global_position.distance_to(a)
	_ruido = p.noise_level
	p.inp.move = Vector2.ZERO
	p.inp.crouch = false
	await _f(15)
	return d
var _ruido := 0.0

func _recarga() -> float:
	var w = p.weapon()
	w.reload_t = 0.0
	w.reloading = false
	w.mag = 5
	w.reserve = 90
	w.start_reload()
	var t := 0.0
	while w.reloading and t < 9.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
	return t

func _cuerpo() -> void:
	var t := _nivel10()
	var r := {}
	for q in [["antes", {}], ["después", t]]:
		_pone(q[1])
		var x := {"corre": await _anda(Vector2(0, 1))}
		x["ruido"] = _ruido
		x["agachado"] = await _anda(Vector2(0, 0.7), true)
		x["apuntando"] = await _anda(Vector2(0, 0.7), false, 1.0)
		x["recarga"] = await _recarga()
		x["mira"] = g.camera._presteza()
		r[q[0]] = x
		p.mej.apaga()
		p.injuries.sangrar(p, "torso", 1.5, "", p.global_position, Vector3.FORWARD)
		p.health = 100.0
		await _f(60)
		r[q[0]]["sangra"] = 100.0 - p.health
		p.injuries.cerrar_todo()
		p.supresion = 0.0
		p.rozo(0.2)
		r[q[0]]["susto"] = p.supresion
	var a: Dictionary = r["antes"]
	var b: Dictionary = r["después"]
	for k in a:
		var mas: bool = k in ["corre", "agachado", "apuntando", "mira"]
		ok(b[k] > a[k] * 1.03 if mas else b[k] < a[k] * 0.92, "%s: %.2f → %.2f" % [k, a[k], b[k]])
	ok(b.agachado < 1.7 and b.corre < a.corre * 1.12, "nadie se vuelve un superhéroe (agachado %.2f m/s)" % b.agachado)

## El joystick: hasta el borde corre normal; más allá, a fondo; al soltar, nada.
func _palanca() -> void:
	var j = g.hud.left_stick
	var c: Vector2 = j.global_position + j.size * 0.5
	var r: float = j.radius()
	j.touch_event(7, c, true, false)
	j.touch_event(7, c + Vector2(0, -r * 1.05), true, true)
	var a: bool = j.pasado
	var va: float = j.value.length()
	j.touch_event(7, c + Vector2(0, -r * 1.4), true, true)
	var b: bool = j.pasado
	var vb: float = j.value.length()
	await _foto("hud_pique")
	j.touch_event(7, c + Vector2(0, -r * 1.05), true, true)
	var d: bool = j.pasado
	j.touch_event(7, c + Vector2(0, -r * 1.05), false, false)
	ok(not a and b and not d and not j.pasado and is_equal_approx(va, 1.0) and is_equal_approx(vb, 1.0), "joystick: al borde corre normal, más estirado corre a fondo, y vuelve")

func _especialidades() -> void:
	var yo = g.partida.yo
	g.hud.touch_mode = true
	g.hud._layout()
	# RADAR: muestra también a los quietos y a los que la cámara no ve (ésos están con `visible` apagado); no a los de lejos ni a los de otro piso
	_pone({}, "radar", 5)
	p.aim_dir = Vector2(0, 1)
	riv.global_position = O + Vector3(3, 0, -7)
	riv.inp.move = Vector2.ZERO
	await _f(20)
	g.set_process(false)
	riv.visible = false
	var tx: String = p.use_specialty()
	ok(tx == "RADAR: 1 CERCA" and p.mej.ecos.size() == 1 and p.mej.gano > 0, "RADAR: marca enseguida al que está quieto y detrás de una pared (%s, +%d XP)" % [tx, p.mej.gano])
	var co: float = p.mej.ecos[0].pos.distance_to(riv.global_position)
	ok(co > 0.2 and co < 1.3, "RADAR: la zona, no el punto (%.2f m)" % co)
	await _f(60)
	await _foto("hud_radar")
	riv.process_mode = Node.PROCESS_MODE_DISABLED
	riv.global_position = O + Vector3(3, 6, -7)
	await _f(100)
	riv.process_mode = Node.PROCESS_MODE_INHERIT
	ok(p.mej.ecos.is_empty(), "RADAR: el de otro piso no sale")
	riv.global_position = O + Vector3(3, 0, -7)
	riv.visible = true
	g.set_process(true)
	ok(p.spec_cd > 0.0 and "en" in p.use_specialty(), "no se puede usar otra vez enseguida")
	for i in 700:
		await get_tree().physics_frame
	ok(not p.mej.prendida() and p.mej.ecos.is_empty(), "se apaga solo")
	# TRAMPERO
	_pone({}, "trampero", 1)
	p.global_position = O
	await _f(5)
	var t: String = p.use_specialty()
	ok(TRAMPA.puestas.size() == 1, "TRAMPERO: %s" % t)
	p.pitch = -0.75
	await _f(40)
	await _foto("trampa")
	p.pitch = 0.0
	var tr = TRAMPA.puestas[0]
	await _f(110)
	riv.health = 400.0                                     # que no muera: lo que sigue lo necesita
	var vida: float = riv.health
	riv.protegido = 0.0
	riv.mej = ESP.efecto({}, "veloz", 1)
	tr._pasan[riv] = false
	g.set_process(false)
	riv.visible = false                                   # sin nadie mirando también tiene que saltar
	riv.global_position = tr.global_position + Vector3(0, 0, -1.6)
	riv.crouching = true
	for i in 150:
		riv.inp.move = Vector2(0, -0.6)
		riv.inp.crouch = true
		riv.posture = "crouch"
		await get_tree().physics_frame
	ok(is_instance_valid(tr) and riv.health == vida, "agachado se la pasa por arriba")
	riv.inp.crouch = false
	riv.posture = "stand"
	p.global_position = O + Vector3(0, 0, 14)
	riv.global_position = tr.global_position + Vector3(0, 0, -1.8)
	for i in 120:
		riv.inp.crouch = false
		riv.inp.move = Vector2(0, -0.9)
		await get_tree().physics_frame
	riv.inp.move = Vector2.ZERO
	ok(TRAMPA.puestas.is_empty() and riv.health < vida, "corriendo la salta (vida %.0f → %.0f)" % [vida, riv.health])
	riv.visible = true
	g.set_process(true)
	# MÉDICO
	_pone({}, "medico", 1)
	ok(p.use_specialty().begins_with("No tenés") and p.spec_cd <= 0.0, "MÉDICO: sano no gasta el botón")
	p.health = 50.0
	p.use_specialty()
	ok(is_equal_approx(p.health, 65.0) and p.mej.gano > 0, "en las rápidas recupera 15 (%.0f)" % p.health)
	Injuries.real = true
	_pone({}, "medico", 1)
	p.health = 50.0
	p.injuries.sangrar(p, "torso", 1.5, "", p.global_position, Vector3.FORWARD)
	p.use_specialty()
	ok(p.injuries.bleeding <= 0.0 and p.health < 51.0, "en la extracción cierra la hemorragia y no te cura")
	Injuries.real = false
	# VELOZ
	riv.global_position = O + Vector3(30, 0, 30)
	await _f(3)
	_pone()
	var v0: float = await _anda(Vector2(0, 1))
	p.aire = 1.0
	p.estira = true
	var v1: float = await _anda(Vector2(0, 1))
	ok(v1 > v0 * 1.15 and p.aire < 0.95, "PIQUE con el joystick, sin especialidad: %.2f → %.2f m/s y gasta aire (%.2f)" % [v0, v1, p.aire])
	var dur := []
	for id in ["", "veloz"]:
		_pone({}, id, 1 if id != "" else 0)
		p.aire = 1.0
		p._sin_aire = false
		var tt := 0
		while not p._sin_aire and tt < 1500:
			p.global_position = O
			p.inp.move = Vector2(0, 1)
			await get_tree().physics_frame
			tt += 1
		dur.append(tt / 60.0)
	ok(p.mej.gano > 0 and dur[1] > dur[0] * 1.25 and dur[0] > 6.0 and dur[0] < 10.0, "sin aire a los %.1f s; con VELOZ, a los %.1f s (+%d XP)" % [dur[0], dur[1], p.mej.gano])
	var v2: float = await _anda(Vector2(0, 1))
	ok(absf(v2 - v0) < v0 * 0.08, "cansado sigue corriendo normal (%.2f)" % v2)
	p.inp.move = Vector2.ZERO
	await _f(60 * 5)
	ok(not p._sin_aire, "descansa y puede de nuevo")
	p.estira = false
	_pone({}, "veloz", 1)
	ok(p.use_specialty() == "" and p.spec_cd <= 0.0 and not g.hud.buttons.spec.visible, "VELOZ no tiene botón")
	await _palanca()
	# CARGA
	p.set_meta("paso", 0.8)
	_pone()
	v0 = await _anda(Vector2(0, 1))
	_pone({}, "carga", 1)
	v1 = await _anda(Vector2(0, 1))
	p.use_specialty()
	v2 = await _anda(Vector2(0, 1))
	p.set_meta("paso", 1.0)
	ok(v1 < v0 * 0.95 and v2 > v0 * 1.1, "CARGA: con peso va %.2f (sin ella %.2f) y a pulso %.2f" % [v1, v0, v2])
	# TIRADOR
	_pone({}, "tirador", 1)
	p.use_specialty()
	ok(p.mej.a_spread < 0.8 and p.mej.a_retro < 1.0, "TIRADOR: aguantando la respiración los tiros se abren un %d %% menos" % roundi(100 - p.mej.a_spread * 100))
	riv.health = 100.0
	riv.damaged.emit({"shooter": p, "type": "bullet", "zone": "torso", "distance": 30.0})
	ok(p.mej.gano == 9, "acertar así da experiencia (%d)" % p.mej.gano)
	# FANTASMA
	_pone()
	await _anda(Vector2(0, 0.7))
	var r0 := _ruido
	_pone({}, "fantasma", 1)
	p.use_specialty()
	await _anda(Vector2(0, 0.7))
	ok(_ruido < r0 * 0.4 and p.mej.nota() < 0.8, "FANTASMA: el paso suena %.1f en vez de %.1f" % [_ruido, r0])
	# ESCUCHA
	_pone()
	var oido := []
	g.partida.ruido.connect(func(d, _x, _t): oido.append(d))
	yo.vivo = true
	p.global_position = O
	await _f(3)
	NoiseBus.emit_noise(O + Vector3(9, 0, 0), 10.0, riv)
	ok(oido.is_empty(), "sin auriculares ni ESCUCHA, en las rápidas no hay arcos")
	_pone({}, "escucha", 1)
	NoiseBus.emit_noise(O + Vector3(10.5, 0, 0), 10.0, riv)
	ok(oido.size() == 1, "ESCUCHA: oye a 10,5 m lo que otro oye a 10")
	p.use_specialty()
	await _f(5)
	NoiseBus.emit_noise(O + Vector3(14, 0, 0), 10.0, riv)
	ok(oido.size() == 2 and p.mej.gano > 0 and ESP.fino(p, 0) == 2, "concentrado, a 14, con los metros y experiencia")
	await _foto("hud_escucha")
	# la experiencia va a la especialidad que usaste
	Profile.selected["esp_xp"] = {"radar": 145}
	_pone({}, "radar", 1)
	ESP.gana(p, 10.0)
	ok(ESP.xp("radar") == 155 and ESP.nivel("radar") == 2 and p.mej.n == 2 and ESP.xp("escucha") == 0, "sube sola la que usás y en el momento")
	# los rivales la usan
	var usan := {}
	for id in ESP.ORDEN:
		var b = g.partida.gente.filter(func(x): return x.a == riv)[0]
		riv.mej = ESP.efecto({}, id, 5)
		riv.spec_cd = 0.0
		riv.health = 40.0
		riv.global_position = O + Vector3(20, 0, 0)
		b.vivo = true
		b.alerta = 5.0
		b.ve = id in ["veloz", "tirador"]
		b.blanco = yo if b.ve else null
		b.ruta = PackedVector3Array()
		riv.gait = "run" if id in ["veloz", "carga"] else "idle"
		p.global_position = O
		riv.velocity = Vector3.ZERO
		for i in 200:
			ESP.bot(b, 0.2)
			if riv.spec_cd > 0.0:
				usan[id] = true
				break
	ok(usan.size() == 8, "los rivales usan las ocho (%s)" % ", ".join(usan.keys()))
