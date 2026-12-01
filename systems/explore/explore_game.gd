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
var bullet_time: BulletTime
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
	bullet_time = BulletTime.new()
	bullet_time.add_to_group("bullet_time")
	add_child(bullet_time)
	bullet_time.setup(camera, player)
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

func _exit() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Engine.time_scale = 1.0
	match_over.emit({"result": "explorable"})

func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Engine.time_scale = 1.0
