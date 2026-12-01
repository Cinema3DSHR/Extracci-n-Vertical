class_name ExploreGame
extends Node3D
## Modo «Torre explorable» (prueba): piso S2 de Torre Alfa en primera / tercera persona. Reutiliza armas, balística, anatomía,
## rayos X, sonidos y sangre del juego; sólo cambian el mundo (3D real), los controles y las cámaras.

signal match_over(result: Dictionary)

var player: ExplorePlayer
var camera: ExploreCamera
var map: ExploreMap
var hud: ExploreHud
var ballistics: Ballistics
var _death_t := 0.0
var _death_victim: Actor
var enemy: Actor
var _hud_layer: CanvasLayer

func _ready() -> void:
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
	map.name = "PisoS2"
	add_child(map)
	player = ExplorePlayer.new()
	player.name = "Jugador"
	player.character_id = "alfa"
	player.is_player = true
	player.team = 0
	player.max_health = 1000000.0
	player.health = 1000000.0
	add_child(player)
	player.global_position = Vector3(17.0, 0.05, 8.0)
	player.look_yaw = PI * 0.5                    # mira al oeste, por el túnel
	player.give_weapon("primary", "m4a1")
	player.give_weapon("secondary", "m1911")
	player.equip("primary")
	camera = ExploreCamera.new()
	camera.player = player
	camera.target = player
	add_child(camera)
	camera.make_current()
	_spawn_enemy()
	_hud_layer = CanvasLayer.new()
	add_child(_hud_layer)
	hud = ExploreHud.new()
	hud.player = player
	hud.camera = camera
	hud.game = self
	_hud_layer.add_child(hud)
	hud.exit_pressed.connect(_exit)
	Sfx.ambient("amb_wind", -30.0)

func _spawn_enemy() -> void:
	enemy = Actor.new()
	enemy.name = "Enemigo"
	enemy.character_id = "vigia"
	enemy.team = 1
	enemy.free_world = true
	enemy.laser_enabled = false
	enemy.max_health = 100.0
	add_child(enemy)
	enemy.global_position = Vector3(4.0, 0.05, 8.0)
	enemy.rotation.y = 0.0                        # su frente local (+X) mira al este, hacia el jugador
	enemy.give_weapon("primary", "ak47")
	enemy.equip("primary")
	enemy.facing = 1.0
	enemy.died.connect(_on_enemy_died.bind(enemy))

## Cámara de muerte: rápida (sin cámara lenta). Pasa a la vista de FRENTE de la víctima, muestra los rayos X (impactos, hueso
## roto, sangre) un instante y vuelve al jugador. Sólo en la muerte.
const DEATH_SECONDS := 1.5
func _on_enemy_died(info: Dictionary, victim: Actor) -> void:
	if not is_instance_valid(victim):
		return
	_death_victim = victim
	_death_t = DEATH_SECONDS
	var anat := AnatomyBody.for_actor(victim)
	if anat != null and anat.available and Settings.xray > 0:
		anat.show_killcam(str(info.get("anatomy_main", "")), 0.36)
	get_tree().call_group("hud", "set_cinematic", true)
	hud.visible = false
	# reaparece otro enemigo en el mismo lugar poco después
	get_tree().create_timer(5.0).timeout.connect(func():
		if is_instance_valid(victim):
			victim.queue_free()
		_spawn_enemy())

func _process(delta: float) -> void:
	if _death_t <= 0.0:
		return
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
		get_tree().call_group("hud", "set_cinematic", false)

func _exit() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Engine.time_scale = 1.0
	match_over.emit({"result": "explorable"})

func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Engine.time_scale = 1.0
