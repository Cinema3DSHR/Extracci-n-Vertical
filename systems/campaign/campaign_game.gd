class_name CampaignGame
extends Node3D
## HISTORIA · Capítulo 1. El jugador es SOMBRA, francotirador en el edificio de enfrente: la vista es siempre su mira.
## Guía a LOBO (OperatorBrain) desde el patio hasta la caja fuerte del P3 y la azotea, donde lo levanta el helicóptero.
## Arma el edificio (TowerBuilder + Chapter1), el exterior, los guardias con rutinas, las trampas, la radio y el guion de la
## misión (momentos, avisos y reacciones). Secuencia completa: docs/CAMPANA_CAP1.md.

signal match_over(result: Dictionary)

const DIFF := {"normal": {"bot": 3, "hp": 140.0, "ammo": 20}, "veterano": {"bot": 7, "hp": 100.0, "ammo": 12}}
var difficulty := "normal"
var tower: TowerBuilder
var ext: CampaignExterior
var lobo: Actor
var brain: OperatorBrain
var camera: SniperCamera
var sniper: Sniper
var radio: Radio
var bullet_time: BulletTime
var hud: CampaignHud
var traps: Array[CampaignTrap] = []
var guards := {}                      ## id → Actor
var stage := "intro"                  ## intro · exterior · edificio · boveda · escape · techo · fin
var objective := ""
var kills := 0
var trap_kills := 0
var doubles := 0
var heli: Node3D
var heli_t := -1.0
var vault_t := 0.0
var over := false
var _t := 0.0
var _idle_t := 0.0
var _flags := {}
var _found := {}
var _scan_t := 0.0
var _foot_t := -1.0

func _ready() -> void:
	PlayerController.setup_input_map()
	Fx.attach(self)
	var bal := Ballistics.new()
	bal.name = "Ballistics"
	add_child(bal)
	var dd: Dictionary = DIFF.get(difficulty, DIFF.normal)
	tower = TowerBuilder.new()
	tower.name = "Meridiano"
	tower.bot_level = int(dd.bot)
	add_child(tower)
	tower.build(Chapter1.tower())
	if tower.world_env:
		tower.world_env.environment.background_color = Color(0.60, 0.79, 0.95)     # cielo de día (exterior)
	for c in tower.covers.values():
		(c as Node3D).visible = false          # la mira ve todo el edificio (sin velos de sectores)
	ext = CampaignExterior.new()
	ext.name = "Exterior"
	add_child(ext)
	ext.build(Chapter1.exterior())
	for td in Chapter1.traps():
		var tr := CampaignTrap.new()
		add_child(tr)
		tr.setup(td)
		tr.fell.connect(_on_trap_fell.bind(tr))
		traps.append(tr)
	_spawn_lobo(float(dd.hp))
	_spawn_guards()
	camera = SniperCamera.new()
	camera.origin = Chapter1.SNIPER_POS
	camera.aim = lobo.global_position + Vector3(4.0, 1.4, 0)
	add_child(camera)
	camera.make_current()
	bullet_time = BulletTime.new()
	bullet_time.add_to_group("bullet_time")
	bullet_time.sniper_mode = true
	bullet_time.bullet_replay = true
	add_child(bullet_time)
	bullet_time.setup(camera, lobo)
	sniper = Sniper.new()
	sniper.camera = camera
	sniper.reserve = int(dd.ammo)
	add_child(sniper)
	sniper.impact.connect(_on_impact)
	sniper.landed.connect(_on_landed)
	radio = Radio.new()
	add_child(radio)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = CampaignHud.new()
	hud.game = self
	layer.add_child(hud)
	radio.subtitle.connect(hud.show_subtitle)
	Sfx.ambient("amb_wind", -16.0)
	Sfx.ambient("amb_rain", -30.0)
	_set_objective("Cubre a Lobo: guíalo por el patio hasta la entrada del edificio")
	_start_intro()

func _spawn_lobo(hp: float) -> void:
	lobo = Actor.new()
	lobo.name = "Lobo"
	lobo.character_id = "alfa"
	lobo.is_player = true
	lobo.team = 0
	lobo.max_health = hp
	lobo.laser_enabled = false
	add_child(lobo)
	lobo.health = hp
	lobo.global_position = Chapter1.tower().start
	lobo.give_weapon("secondary", "m1911")
	lobo.equip("secondary")
	brain = OperatorBrain.new()
	brain.actor = lobo
	brain.ladders = Chapter1.tower().ladders
	brain.floor_h = Chapter1.FH
	lobo.add_child(brain)
	brain.arrived.connect(func(last: bool):
		if last:
			radio.say("lobo/arrived", 6.0))
	brain.no_route.connect(func(): radio.say("lobo/no_route", 5.0))
	brain.spotted.connect(func(_by): radio.say("lobo/spotted", 6.0, true))
	lobo.damaged.connect(func(info):
		if not lobo.is_dead() and float(info.get("final_damage", 0.0)) > 4.0:
			radio.say("lobo/hurt", 10.0))
	lobo.died.connect(func(_i): _fail("Lobo cayó"))

func _spawn_guards() -> void:
	for g in Chapter1.guards():
		var fi := int(round(float(g.y) / Chapter1.FH))
		var parent: Node3D = tower.floors_nodes[mini(fi, tower.floors_nodes.size() - 1)]
		tower._enemy(parent, Vector3(float(g.x), float(g.y) + 0.05, 0), str(g.char), str(g.w), fi)
		var a: Actor = tower.enemies[-1]
		a.name = "Guardia_" + str(g.id)
		a.set_meta("guard_id", str(g.id))
		a.set_meta("pair", str(g.get("pair", "")))
		a.plane_shift = Vector3(0, 0, float(g.get("lane", 0.0)))      # carril de profundidad (uno detrás del otro para la mira)
		var face := float((g.route[0] as Array)[2]) if (g.route[0] as Array).size() > 2 else -1.0
		a.facing = face
		a.aim_dir = Vector2(face, -0.05).normalized()
		var b := OperatorBrain._brain(a)
		b.route = g.route
		b.roams = false
		b.greed = 0.0
		b.home_x = float(g.x)
		a.died.connect(_on_guard_died.bind(a))
		a.damaged.connect(_on_guard_damaged.bind(a))
		guards[str(g.id)] = a

func _set_objective(t: String) -> void:
	objective = t
	if hud:
		hud.set_objective(t)

func alive_guards() -> Array:
	return tower.enemies.filter(func(e): return is_instance_valid(e) and not e.is_dead())

func lobo_floor() -> int:
	return int(round(lobo.global_position.y / Chapter1.FH))

# ---------------------------------------------------------------- apertura y cierre de película

## Planos de la apertura: [segundo, posición de cámara, punto que mira, campo de visión]. Detrás de Sombra en su azotea (la
## torre a 300 m) → vuelo hasta el edificio entero → patio con el reflector y la patrulla → Lobo detrás del primer árbol. Después la mira «se cierra» sobre él.
const INTRO := [
	[0.0, Vector3(16.5, 28.4, 304.5), Vector3(4.0, 9.0, 0.0), 9.0],
	[4.5, Vector3(14.0, 27.6, 301.5), Vector3(4.0, 9.0, 0.0), 6.0],
	[9.0, Vector3(16.0, 34.0, 78.0), Vector3(4.0, 9.0, 0.0), 46.0],
	[15.0, Vector3(-4.0, 9.0, 34.0), Vector3(-20.0, 3.0, 0.0), 40.0],
	[20.0, Vector3(-33.5, 2.4, 9.0), Vector3(-38.0, 1.3, 0.0), 36.0],
	[24.0, Vector3(-33.5, 2.4, 9.0), Vector3(-38.0, 1.3, 0.0), 36.0],
]
var intro_t := -1.0
var _outro_t := -1.0

func _start_intro() -> void:
	stage = "intro"
	intro_t = 0.0
	hud.letterbox = true
	hud.set_cinematic(true)
	camera.override_target(INTRO[0][1], INTRO[0][2], INTRO[0][3])
	camera.global_position = INTRO[0][1]
	Sfx.play_ui("cine_intro", -2.0)
	get_tree().create_timer(1.2).timeout.connect(func(): hud.show_title("OPERACIÓN MERIDIANO", "Capítulo 1 · Llegada a la Torre", 5.5))
	radio.say("condor/intro", 0.0)
	radio.say("lobo/intro", 0.0)

func skip_intro() -> void:
	if stage == "intro":
		intro_t = float(INTRO[-1][0])

func _intro(delta: float) -> void:
	intro_t += delta
	var k := 0
	while k < INTRO.size() - 2 and intro_t > float(INTRO[k + 1][0]):
		k += 1
	var a: Array = INTRO[k]
	var b: Array = INTRO[k + 1]
	var u := smoothstep(float(a[0]), float(b[0]), intro_t)
	camera.override_target((a[1] as Vector3).lerp(b[1], u), (a[2] as Vector3).lerp(b[2], u), lerpf(float(a[3]), float(b[3]), u))
	if intro_t >= float(INTRO[-1][0]):
		intro_t = -1.0
		stage = "exterior"
		camera.aim = lobo.global_position + Vector3(4.0, 1.4, 0)
		camera.release_override()
		hud.letterbox = false
		hud.set_cinematic(false)
		radio.say("condor/brief", 0.0)
		radio.say("lobo/brief_ready", 0.0)

## Cierre: Lobo sube, el helicóptero despega y la cámara se abre sobre la torre.
func _outro(delta: float) -> void:
	_outro_t += delta
	if is_instance_valid(heli):
		heli.position.y += delta * minf(_outro_t, 3.0) * 1.6
		heli.position.x += delta * maxf(_outro_t - 2.0, 0.0) * 2.0
	var hp := heli.global_position if is_instance_valid(heli) else Vector3(Chapter1.HELI_X, 22.0, 0)
	camera.override_target(Vector3(Chapter1.HELI_X + 14.0, 23.0 + _outro_t * 0.8, 26.0 + _outro_t * 2.0), hp, 40.0)

# ---------------------------------------------------------------- órdenes (desde el HUD)

func order(what: String) -> void:
	if over or lobo.is_dead():
		return
	match what:
		"avanzar":
			if brain.points.is_empty():
				radio.say("lobo/no_route", 3.0)
				return
			brain.moving = true
			radio.say("lobo/ack_move" if randf() < 0.6 else "lobo/ack_move2", 2.0)
			radio.say("sombra/go", 25.0)
		"alto":
			brain.moving = false
			radio.say("lobo/ack_hold", 2.0)
		"sigilo":
			brain.stealth = not brain.stealth
			radio.say("lobo/ack_crouch" if brain.stealth else "lobo/ack_move2", 2.0)
		"borrar":
			brain.clear_points()

func mark(p: Vector3) -> bool:
	return brain.add_point(p)

func fire() -> void:
	if over or bullet_time.phase != "" or sniper.flying:
		return
	sniper.fire()

# ---------------------------------------------------------------- reacciones

## Cada cosa que alcanza la bala (Sniper.impact): ruido de los tambores, impacto cerca de un guardia, barril.
func _on_impact(r: Dictionary) -> void:
	match str(r.kind):
		"noise":
			_drums_noise(r)
		"world", "soft":
			var near := _nearest_guard(r.point, 3.0)
			if near and not near.is_dead():
				OperatorBrain._brain(near).alert_at(r.point)
		"barrel":
			radio.say("lobo/explosion", 4.0)

## La bala terminó (Sniper.landed): si no tocó a nadie, la mira parpadea y, si pegó cerca de un guardia, Lobo lo dice.
func _on_landed(sum: Dictionary) -> void:
	if int(sum.get("bodies", 0)) > 0:
		return
	hud.flash_miss()
	var p: Vector3 = sum.get("point", Vector3.INF)
	if p != Vector3.INF and _nearest_guard(p, 3.0) != null:
		radio.say("lobo/miss", 6.0)

func _nearest_guard(p: Vector3, r: float) -> Actor:
	var best: Actor = null
	var bd := r
	for a in alive_guards():
		var d := (a as Actor).global_position.distance_to(p)
		if d < bd:
			bd = d
			best = a
	return best

## Tambores vacíos derribados: estrépito metálico que se oye en todo el patio; los guardias de afuera van a mirar.
func _drums_noise(r: Dictionary) -> void:
	if not _once("drums"):
		return
	var cp := ext.knock_drums(r.get("dir", Vector3.LEFT))
	Sfx.play("heavy_crash", cp, 2.0, 1.0, 0.0)
	for i in 4:
		get_tree().create_timer(0.25 + i * 0.33).timeout.connect(func(): Sfx.play("impact_metal", cp + Vector3(i * 0.8, 0, 0), 0.0, randf_range(0.7, 0.9), 0.0))
	for a in alive_guards():
		if (a as Actor).global_position.y < 1.0 and absf((a as Actor).global_position.x - cp.x) < 26.0:
			OperatorBrain._brain(a).alert_at(cp + Vector3(1.5, 0, 0))

func _on_guard_damaged(info: Dictionary, a: Actor) -> void:
	if bool(info.get("sniper", false)) and not bool(info.get("lethal", false)) and str(info.get("type", "")) == "bullet":
		radio.say("lobo/wounded", 4.0)
		OperatorBrain._brain(a).alert_at(lobo.global_position)

func _on_guard_died(info: Dictionary, a: Actor) -> void:
	kills += 1
	var t := str(info.get("type", ""))
	if info.has("trap"):
		return                                # lo comenta la trampa (una sola frase por caída)
	if t == "blast":
		radio.say("lobo/explosion", 4.0)
		return
	if not bool(info.get("sniper", false)):
		return
	if int(info.get("chain", 0)) > 0:
		doubles += 1                                     # la bala (o lo que quedó de ella) venía de atravesar a otro
		radio.say("lobo/double", 1.0, true)            # dos de un tiro (la bala atravesó a la pareja)
	elif str(info.get("zone", "")) == "head":
		radio.say("lobo/headshot", 8.0)
	else:
		radio.say("lobo/good_shot" if randf() < 0.7 else "sombra/one_down", 6.0)

func _on_trap_fell(victims: Array, tr: CampaignTrap) -> void:
	trap_kills += victims.filter(func(v): return v != lobo).size()
	if victims.has(lobo):
		return
	radio.say("lobo/trap" if not victims.is_empty() else "lobo/explosion", 1.0, true)
	for a in alive_guards():
		if absf((a as Actor).global_position.y - tr.floor_y) < 1.0 and absf((a as Actor).global_position.x - tr.global_position.x) < 14.0:
			OperatorBrain._brain(a).alert_at(tr.global_position)

# ---------------------------------------------------------------- guion

func _process(delta: float) -> void:
	if _outro_t >= 0.0:
		_outro(delta / maxf(Engine.time_scale, 0.05))
	if over:
		return
	_t += delta
	if stage == "intro":
		_intro(delta)
		return
	if lobo == null or lobo.is_dead():
		return
	_script(delta)
	_scan_t -= delta
	if _scan_t <= 0.0:
		_scan_t = 0.4
		_scan_bodies()
		_hints()

func _once(k: String) -> bool:
	if _flags.has(k):
		return false
	_flags[k] = true
	return true

func _script(delta: float) -> void:
	var lx := lobo.global_position.x
	var fl := lobo_floor()
	if not brain.moving and brain.points.is_empty() and not brain.busy:
		_idle_t += delta
		if _idle_t > 45.0:
			_idle_t = 0.0
			radio.say("lobo/hurry", 60.0)
	else:
		_idle_t = 0.0
	if stage == "exterior" and lx > 0.6 and fl == 0:
		stage = "edificio"
		radio.say("lobo/door_in", 0.0)
		_set_objective("Lleva a Lobo hasta la caja fuerte del último piso (P3)")
	if lobo.state == Actor.State.LADDER and _once("climb_%d" % fl):
		radio.say("lobo/climb", 0.0)
	# P2: «escucho pasos a las doce»
	if fl == 2 and lx > 7.0 and _once("footsteps"):
		radio.say("lobo/footsteps", 0.0)
		_foot_t = 4.0
	if _foot_t > 0.0:
		_foot_t -= delta
		if _foot_t <= 0.0:
			var near := false
			for a in alive_guards():
				var ac := a as Actor
				if int(round(ac.global_position.y / Chapter1.FH)) == 2 and absf(ac.global_position.x - lx) < 12.0:
					near = true
			radio.say("lobo/enemy" if near else "sombra/nothing", 0.0)
	# bóveda
	if stage == "edificio" and fl == 3 and absf(lx - Chapter1.VAULT_X) < 1.3:
		stage = "boveda"
		brain.clear_points()
		brain.busy = true
		vault_t = 0.0
		radio.say("lobo/vault_reach", 0.0)
		_set_objective("Cubre a Lobo mientras abre la caja fuerte")
	if stage == "boveda":
		if brain.engaged == null:
			vault_t += delta
			if fmod(vault_t, 2.6) < delta:
				Sfx.play("vault_dial", lobo.global_position + Vector3.UP, -2.0)
		if vault_t >= Chapter1.VAULT_SECONDS:
			stage = "escape"
			brain.busy = false
			Sfx.play("vault_open", lobo.global_position + Vector3.UP, 0.0, 1.0, 6.0)
			radio.say("lobo/package", 0.0)
			heli_t = Chapter1.HELI_DELAY
			get_tree().create_timer(4.0).timeout.connect(func(): radio.say("condor/heli_inbound", 0.0))
			_set_objective("Lleva a Lobo a la azotea: el helicóptero viene en camino")
	if heli_t > 0.0:
		heli_t -= delta
		if heli_t <= 0.0:
			_spawn_heli()
	if fl == 4 and stage in ["escape", "techo"] and _once("roof"):
		stage = "techo"
		radio.say("lobo/roof", 0.0)
		_set_objective("Despeja la azotea y lleva a Lobo al helicóptero" if heli == null else "¡Al helicóptero!")
	if heli and fl == 4 and absf(lx - Chapter1.HELI_X) < 2.2 and lobo.is_on_floor():
		_win()

func _spawn_heli() -> void:
	var roof: Node3D = tower.floors_nodes[-1]
	var before := roof.get_child_count()
	tower._helicopter(roof, Vector3(Chapter1.HELI_X, Chapter1.FH * 4.0 + 3.2, -3.5))
	heli = roof.get_child(before) as Node3D if roof.get_child_count() > before else roof
	Sfx.ambient("heli_rotor", -6.0)
	radio.say("condor/heli_arrive", 0.0, true)
	if stage == "techo":
		_set_objective("¡Al helicóptero!")

## Un guardia que ve un cuerpo (a menos de 9 m, en su piso, con vista libre) va a mirar; la primera vez Lobo avisa.
func _scan_bodies() -> void:
	var dead := tower.enemies.filter(func(e): return is_instance_valid(e) and e.is_dead())
	if dead.is_empty():
		return
	var ws := get_world_3d().direct_space_state
	for a in alive_guards():
		var ac := a as Actor
		var b := OperatorBrain._brain(ac)
		if b == null or b.state != BotBrain.S.PATROL:
			continue
		for d in dead:
			var dp := (d as Actor).global_position
			if _found.has(d.get_instance_id()) and float(_found[d.get_instance_id()]) > _t:
				continue
			var dx := dp.x - ac.global_position.x
			if absf(dp.y - ac.global_position.y) > 1.0 or absf(dx) > 9.0 or (signf(dx) != ac.facing and absf(dx) > 2.5):
				continue
			var q := PhysicsRayQueryParameters3D.create(ac.global_position + Vector3.UP * 1.5, dp + Vector3.UP * 0.3, BotBrain.VISION_MASK)
			q.exclude = ac.hitbox_rids() + (d as Actor).hitbox_rids()
			if not ws.intersect_ray(q).is_empty():
				continue
			_found[d.get_instance_id()] = _t + 20.0
			b.alert_at(dp)
			radio.say("lobo/body_found", 30.0)
			break

## Avisos de Lobo según lo que mira el jugador (pareja junta / separada, alineados, trampa con un guardia debajo).
func _hints() -> void:
	var lx := lobo.global_position.x
	for pair in ["puerta", "p0"]:
		var ms := alive_guards().filter(func(e): return str(e.get_meta("pair", "")) == pair)
		if ms.size() < 2:
			continue
		var a := ms[0] as Actor
		var b := ms[1] as Actor
		var near := absf(a.global_position.x - lx) < 16.0 and absf(a.global_position.y - lobo.global_position.y) < 1.0
		if not near:
			continue
		var gap := absf(a.global_position.x - b.global_position.x)
		if gap < 2.0:
			_flags["wait_" + pair] = true
		elif gap > 5.0 and _flags.has("wait_" + pair) and _once("now_" + pair):
			radio.say("lobo/now", 0.0)
	if bullet_time.phase != "" or sniper.flying:
		return
	var r := sniper.preview()
	if str(r.kind) == "hit" and r.actor != lobo and not (r.actor as Actor).is_dead():
		if r.get("behind") != null:
			radio.say("lobo/aligned", 20.0)               # uno detrás del otro en la línea de la bala
	for tr in traps:
		if tr.fallen:
			continue
		if camera.reticle_point().distance_to(tr.global_position + Vector3.UP * tr.hang_h) < 4.0:
			if _once("trap_hint"):
				radio.say("lobo/lamp", 0.0)
			if not tr.under(alive_guards()).is_empty():
				radio.say("lobo/now", 12.0)

# ---------------------------------------------------------------- final

func _win() -> void:
	if over:
		return
	over = true
	_set_objective("Misión cumplida")
	radio.say("condor/mission_ok", 0.0, true)
	lobo.visible = false                       # subió al helicóptero
	brain.set_physics_process(false)
	hud.letterbox = true
	hud.set_cinematic(true)
	_outro_t = 0.0
	Sfx.play_ui("cine_win", -2.0)
	get_tree().create_timer(2.0).timeout.connect(func(): hud.show_title("MISIÓN CUMPLIDA", "Operación Meridiano · Capítulo 1", 4.0))
	_finish(true, "Extracción completa: el disco está a bordo")

func _fail(why: String) -> void:
	if over:
		return
	over = true
	radio.say("condor/mission_fail", 0.0, true)
	_finish(false, why)

func _finish(win: bool, why: String) -> void:
	var r := {"result": "campaign", "chapter": 1, "win": win, "why": why, "time": _t, "kills": kills, "shots": sniper.shots,
		"hits": sniper.hits, "traps": trap_kills, "doubles": doubles, "difficulty": difficulty}
	await get_tree().create_timer(7.0 if win else 3.5, true, false, true).timeout
	hud.show_end(r)

func quit(r := {}) -> void:
	Sfx.stop_ambient()
	match_over.emit(r)
