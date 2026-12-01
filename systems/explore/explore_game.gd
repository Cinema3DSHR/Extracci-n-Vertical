class_name ExploreGame
extends Node3D
## Modo «Torre explorable»: Torre Alfa en primera / tercera persona, dos pisos (S2 y P1) con enemigos y amigos con IA, cajas de
## suministros, armas y objetos en el suelo, granadas, pausa y configuración, registro de rendimiento y cámara de muerte de frente
## con rayos X. Reutiliza armas, balística, anatomía, sonidos y sangre del juego; cambian el mundo (3D real), los controles y las cámaras.

signal match_over(result: Dictionary)

const ENEMY_CHARS := ["vigia", "mortero", "fantasma", "zapador"]
const ENEMY_GUNS := ["ak47", "mp7", "ar_2", "smg_3", "m16", "ak47"]
const DEATH_SECONDS := 1.5

var player: ExplorePlayer
var camera: ExploreCamera
var map: ExploreMap
var hud: ExploreHud
var pause_ui: ExplorePause
var ballistics: Ballistics
var nav: ExploreNav
var enemy: Actor                     ## primer enemigo (para pruebas)
var enemies: Array = []
var friends: Array = []
var ai_enabled := true
var perf := ExplorePerf.new()
var ready_done := false
var _hud_layer: CanvasLayer
var _death_t := 0.0
var _death_victim: Actor
var _cell_t := 0.0
var _kills := 0
var _rng := RandomNumberGenerator.new()
var _player_dead := false
var _anat_t := 0.0

func _ready() -> void:
	_rng.randomize()
	ExploreConfig.load_cfg()
	PlayerController.setup_input_map()
	Fx.attach(self)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.93, 0.93, 0.92)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color.WHITE
	env.environment = e
	add_child(env)
	ballistics = Ballistics.new()
	ballistics.name = "Ballistics"
	ballistics.free_world = true
	add_child(ballistics)
	map = ExploreMap.new()
	map.name = "TorreAlfa"
	add_child(map)
	player = ExplorePlayer.new()
	player.name = "Jugador"
	player.character_id = "alfa"
	player.is_player = true
	player.team = 0
	player.max_health = 100.0
	player.health = 100.0
	add_child(player)
	player.global_position = Vector3(28.9, 0.05, 17.0)
	player.look_yaw = 0.0
	player.give_weapon("primary", "m4a1")
	player.give_weapon("secondary", "m1911")
	player.equip("primary")
	player.weapon().reserve = 180
	player.grenades = {"frag": 2, "smoke": 1, "stun": 0, "incendiary": 0, "c4": 0}
	player.died.connect(_on_player_died)
	camera = ExploreCamera.new()
	camera.player = player
	camera.target = player
	add_child(camera)
	camera.make_current()
	_hud_layer = CanvasLayer.new()
	add_child(_hud_layer)
	hud = ExploreHud.new()
	hud.player = player
	hud.camera = camera
	hud.game = self
	hud.add_to_group("explore_hud")
	_hud_layer.add_child(hud)
	hud.pause_pressed.connect(_toggle_pause)
	pause_ui = ExplorePause.new()
	pause_ui.visible = false
	_hud_layer.add_child(pause_ui)
	pause_ui.resume.connect(_toggle_pause)
	pause_ui.restart.connect(_restart)
	pause_ui.exit_game.connect(_exit)
	pause_ui.record_perf.connect(_start_perf)
	ExploreConfig.apply(get_viewport())
	_set_ambience(0)
	player.damaged.connect(func(_i): _hurt_sound())
	await get_tree().physics_frame
	await get_tree().physics_frame
	nav = ExploreNav.new()
	var rids: Array = []
	for d in get_tree().get_nodes_in_group("explore_doors"):
		if not (d as ExploreDoor).locked:
			rids.append((d as ExploreDoor).body_rid())
	await nav.build(get_world_3d(), ExploreMap.W, ExploreMap.D, [0.0, ExploreMap.FH], rids)
	_spawn_world()
	ready_done = true
	map.update_cells(player.global_position)
	hud.show_message("TORRE ALFA · S2  —  limpiá el piso y subí por las escaleras", 4.0)

func sector_label() -> String:
	var alive := 0
	for b in enemies:
		if is_instance_valid(b) and not (b as Actor).is_dead():
			alive += 1
	return "%s   ·   enemigos: %d   ·   bajas: %d" % [map.room_label(player.global_position), alive, _kills]

var _amb_floor := -1
var _hurt_t := 0.0

func _set_ambience(fl: int) -> void:
	if fl == _amb_floor:
		return
	_amb_floor = fl
	Sfx.stop_ambient()
	if fl == 0:
		Sfx.ambient("amb_underground", -22.0)
		Sfx.ambient("amb_pipes", -30.0)
	else:
		Sfx.ambient("amb_offices", -24.0)
		Sfx.ambient("amb_pipes", -34.0)

func _hurt_sound() -> void:
	if Time.get_ticks_msec() - _hurt_t > 700.0:
		_hurt_t = Time.get_ticks_msec()
		Sfx.play_ui("hurt", -2.0)

# ------------------------------------------------------------------ población

func _spawn_world() -> void:
	var S := ExploreMap.S
	var fy := ExploreMap.FH
	var s2 := [[5, 3], [14, 3], [29, 3], [4, 8], [29, 8], [4, 12], [29, 12], [4, 17], [27, 17]]
	var p1 := [[5, 3], [14, 3], [29, 3], [4, 8], [17, 8], [29, 12], [4, 17], [26, 17], [31, 17]]
	var i := 0
	for p in s2:
		_spawn_enemy(nav.snap(Vector3(float(p[0]) * S, 0.05, float(p[1]) * S)), i)
		i += 1
	for p in p1:
		_spawn_enemy(nav.snap(Vector3(float(p[0]) * S, fy + 0.05, float(p[1]) * S)), i)
		i += 1
	_spawn_friend("doc", Vector3(27.0, 0.05, 18.0), "m4a1")
	_spawn_friend("zapador", Vector3(30.5, 0.05, 18.0), "ar_2")
	enemy = enemies[0]
	# cajas de suministros y objetos del suelo
	var crates := [
		[0, 31, 3.2, ["ammo", "medkit", "grenade"]], [0, 4, 24, ["ammo", "weapon:smg_3"]], [0, 52, 10.5, ["medkit", "ammo", "grenade"]], [0, 12, 31, ["weapon:shotgun_1", "ammo"]],
		[1, 6, 7, ["ammo", "medkit", "weapon:ar_2"]], [1, 32, 7, ["grenade", "ammo", "medkit"]], [1, 50, 21, ["weapon:sniper_1", "ammo", "grenade"]], [1, 20, 28, ["weapon:mp7", "medkit"]],
	]
	for c in crates:
		var cr := ExploreCrate.new()
		cr.contents = c[3]
		add_child(cr)
		cr.global_position = nav.snap(Vector3(float(c[1]), float(ExploreMap.FH if int(c[0]) == 1 else 0.0) + 0.05, float(c[2])))
	var loose := [
		[0, 28.9, 20.5, "weapon", "ak47"], [0, 26.0, 14.0, "medkit", ""], [0, 31.0, 14.0, "ammo", ""], [0, 40.0, 14.0, "weapon", "scar"], [0, 15.0, 14.0, "grenade", ""],
		[1, 28.9, 20.5, "weapon", "m4a1"], [1, 26.0, 14.0, "medkit", ""], [1, 31.0, 14.0, "ammo", ""], [1, 12.0, 20.0, "weapon", "sniper_2"], [1, 45.0, 14.0, "grenade", ""],
	]
	for l in loose:
		var pos := nav.snap(Vector3(float(l[1]), float(ExploreMap.FH if int(l[0]) == 1 else 0.0) + 0.05, float(l[2])))
		ExplorePickup.make(self, str(l[3]), pos, str(l[4]))

func _make_bot(char_id: String, pos: Vector3, gun: String, team: int, friendly: bool, skill: float) -> ExploreBot:
	var b := ExploreBot.new()
	b.character_id = char_id
	b.team = team
	b.friendly = friendly
	b.skill = skill
	b.nav = nav
	b.ai_on = ai_enabled
	b.max_health = 100.0
	add_child(b)
	b.global_position = pos
	b.look_yaw = _rng.randf() * TAU
	b.give_weapon("primary", gun)
	b.equip("primary")
	if b.weapon():
		b.weapon().reserve = 9999
	return b

func _spawn_enemy(pos: Vector3, idx: int) -> void:
	var b := _make_bot(ENEMY_CHARS[idx % ENEMY_CHARS.size()], pos, ENEMY_GUNS[idx % ENEMY_GUNS.size()], 1, false, _rng.randf_range(0.7, 1.1))
	b.died.connect(_on_enemy_died.bind(b, pos))
	enemies.append(b)

func _spawn_friend(char_id: String, pos: Vector3, gun: String) -> void:
	var b := _make_bot(char_id, nav.snap(pos), gun, 0, true, 1.1)
	b.leader = player
	b.bstate = ExploreBot.B.FOLLOW
	friends.append(b)

func set_ai(on: bool) -> void:
	ai_enabled = on
	for b in enemies + friends:
		if is_instance_valid(b):
			(b as ExploreBot).ai_on = on

# ------------------------------------------------------------------ muertes

## Cámara de muerte: rápida (sin cámara lenta). Pasa a la vista de FRENTE de la víctima, muestra los rayos X (impactos, hueso
## roto, sangre) un instante y vuelve al jugador. Sólo cuando el jugador mata a un enemigo.
func _on_enemy_died(info: Dictionary, victim: Actor, spawn_pos: Vector3) -> void:
	if not is_instance_valid(victim):
		return
	if info.get("shooter") == player:
		_kills += 1
		_death_victim = victim
		_death_t = DEATH_SECONDS
		var anat := AnatomyBody.for_actor(victim)
		if anat != null and anat.available and Settings.xray > 0:
			anat.show_killcam(str(info.get("anatomy_main", "")), 0.36)
		hud.visible = false
	# reaparece otro enemigo lejos del jugador pasado un rato (para seguir probando)
	get_tree().create_timer(45.0).timeout.connect(func():
		if not is_instance_valid(self) or nav == null:
			return
		if is_instance_valid(victim):
			victim.queue_free()
		var fl := 1 if spawn_pos.y > 1.0 else 0
		var p := nav.random_free(fl, _rng)
		for k in 8:
			if p.distance_to(player.global_position) > 20.0:
				break
			p = nav.random_free(fl, _rng)
		_spawn_enemy(p, _rng.randi()))

func _on_player_died(_info: Dictionary) -> void:
	if _player_dead:
		return
	_player_dead = true
	hud.show_message("HAS MUERTO", 3.0)
	get_tree().create_timer(2.5).timeout.connect(func():
		if is_instance_valid(self):
			_toggle_pause(true))

func _process(delta: float) -> void:
	if perf.running:
		if perf.tick(delta):
			pause_ui.report_label.text = perf.report
			_toggle_pause(true)
	if ready_done:
		_cell_t -= delta
		if _cell_t <= 0.0:
			_cell_t = 0.25
			map.update_cells(player.global_position)
			_set_ambience(1 if player.global_position.y > ExploreMap.FH * 0.6 else 0)
	_anat_t -= delta
	if _anat_t <= 0.0 and ready_done and Settings.xray > 0:
		_anat_t = 0.8
		var best: ExploreBot = null
		var bd := 32.0
		for b in enemies + friends:
			if is_instance_valid(b) and not (b as Actor).is_dead() and not (b as Actor).has_meta("anat_ok"):
				var d := (b as Node3D).global_position.distance_to(player.global_position)
				if d < bd:
					bd = d
					best = b
		if best != null:
			best.set_meta("anat_ok", true)
			AnatomyBody.for_actor(best)
	if _death_t > 0.0:
		_death_t -= delta
		if is_instance_valid(_death_victim):
			var focus := _death_victim.global_position + Vector3(0, 1.15, 0)
			var to_player := player.global_position - _death_victim.global_position
			to_player.y = 0.0
			to_player = to_player.normalized() if to_player.length() > 0.1 else Vector3.RIGHT
			var side := to_player.cross(Vector3.UP) * 0.5
			camera.override_target(focus + to_player * 3.0 + side + Vector3(0, 0.25, 0), focus, 42.0)
		if _death_t <= 0.0:
			camera.release_override()
			if is_instance_valid(_death_victim):
				var anat := AnatomyBody.for_actor(_death_victim)
				if anat != null:
					anat.hide_all()
			hud.visible = true

# ------------------------------------------------------------------ pausa, reinicio, salida, rendimiento

func _toggle_pause(force := false) -> void:
	var on := force or not get_tree().paused
	if force == false and get_tree().paused:
		on = false
	get_tree().paused = on
	pause_ui.visible = on
	hud.visible = not on
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _start_perf() -> void:
	pause_ui.report_label.text = "Registrando 20 s… caminá y mirá a tu alrededor (también por las puertas y las escaleras)."
	perf.start(20.0)
	_toggle_pause()
	hud.show_message("REGISTRANDO RENDIMIENTO (20 s)", 3.0)

func _restart() -> void:
	get_tree().paused = false
	match_over.emit({"result": "reiniciar"})

func _exit() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Engine.time_scale = 1.0
	match_over.emit({"result": "explorable"})

func _exit_tree() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Engine.time_scale = 1.0
