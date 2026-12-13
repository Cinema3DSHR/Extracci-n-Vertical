extends Node3D
## MAPA C90 — práctica CQB con cámara cenital 90°. Casa de 20 × 14 m con NPC de entrenamiento estáticos. Mismo manejo del juego: joystick izquierdo
## mueve, derecho apunta (la mira queda fija donde se la deja); el operador lleva láser en el fusil. Cámara de muerte: baja sobre la víctima en cámara lenta.
## Todo lo estático lo dibujó Blender (mosaicos en círculo alrededor del operador); aquí sólo hay colisiones y lo vivo, sin luces ni sombreado del motor.
## Sin class_name (se carga con preload desde scenes/main.gd): viaja en el paquete de código.

signal match_over(result: Dictionary)

const MapS := preload("res://systems/map/c90_map.gd")
const ActorS := preload("res://systems/actor/c90_actor.gd")
const CamS := preload("res://systems/camera/c90_camera.gd")
const Opt := preload("res://systems/map/c90_options.gd")
const BakeOpt := preload("res://systems/map/bake_options.gd")

var map
var player
var camera
var hud: Hud
var hud_layer: CanvasLayer
var controller: PlayerController
var npcs: Array = []
var kills := 0
var _lbl: Label
var _panel: PanelContainer
var _shade0 := 1.0
var _respawn := {}
var _slow_kill := false

func _ready() -> void:
	PlayerController.setup_input_map()
	Opt.load_opts()
	BakeOpt.load_opts()
	Fx.attach(self)
	_environment()
	map = MapS.new()
	map.name = "C90"
	add_child(map)
	map.build()
	map.radius = Opt.radio
	_apply_clean()
	_spawn_player()
	for n in map.npcs:
		_spawn_npc(n)
	camera = CamS.new()
	camera.target = player
	camera.area = map.rect
	add_child(camera)
	camera.make_current()
	hud_layer = CanvasLayer.new()
	add_child(hud_layer)
	hud = Hud.new()
	hud.player = player
	hud.camera = camera
	hud.game = self
	hud_layer.add_child(hud)
	for k in ["objective", "loot", "floor"]:
		(hud._lbl[k] as Label).visible = false
		(hud._lbl[k] as Label).text = ""
	hud.pause_pressed.connect(_toggle_panel)
	controller = PlayerController.new()
	controller.actor = player
	controller.hud = hud
	controller.camera = camera
	add_child(controller)
	_build_ui()
	map.set_focus(player.global_position)
	Sfx.ambient("amb_wind", -30.0)

func _exit_tree() -> void:
	TechView.set_param("shade", _shade0)
	Engine.time_scale = 1.0

func _environment() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.64, 0.66, 0.66)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color.WHITE
	e.ambient_light_energy = 1.0
	env.environment = e
	add_child(env)

## Sin sombreado de 4 tonos, sin luces ni sombras del motor (el mapa ya trae su luz): regla permanente del dueño para mapas prerenderizados.
func _apply_clean() -> void:
	_shade0 = TechView.shade
	TechView.set_param("shade", 0.0)
	Settings.shadows = 0
	Settings.lights = 0
	for l in get_tree().root.find_children("*", "Light3D", true, false):
		_mute(l as Light3D)
	get_tree().node_added.connect(func(n: Node): if n is Light3D: _mute(n as Light3D))

func _mute(l: Light3D) -> void:
	l.light_cull_mask = 0
	l.shadow_enabled = false

func _spawn_player() -> void:
	player = ActorS.new()
	player.name = "Jugador"
	player.character_id = Settings.character_id if CharacterModel.find(Settings.character_id).id == Settings.character_id else "alfa"
	player.is_player = true
	player.team = 0
	player.max_health = 100.0
	add_child(player)
	player.global_position = map.start
	player.aim_dir = Vector2(0, 1)                      # norte (hacia la casa)
	player._yaw = 0.0
	player.add_to_group("perf_personajes_jugador")
	for slot in ["primary", "secondary"]:
		var wid := str(Profile.equipped.get(slot, ""))
		if wid == "" or not Firearm.all_stats().has(wid):
			wid = "m4a1" if slot == "primary" else "m1911"
		var w: Firearm = player.give_weapon(slot, wid)
		w.mag = w.mag_cap()
		w.reserves.clear()
		w.ammo_type = "__ninguno"
		w.reserves["std"] = w.mag_cap() * (8 if Ammo.is_shotgun(wid) else 12)
		w.set_ammo("std")
		w.reserves.erase("__ninguno")
	BackGear.update(player)
	player.equip("primary")
	player.died.connect(func(_i): get_tree().create_timer(2.5, true, false, true).timeout.connect(_respawn_player))

func _respawn_player() -> void:
	if player and is_instance_valid(player):
		player.queue_free()
	_spawn_player()
	camera.target = player
	hud.player = player
	controller.actor = player

func _spawn_npc(n: Dictionary) -> void:
	var a = ActorS.new()
	a.name = "NPC_" + str(n.get("n", "x"))
	a.character_id = "vigia"
	a.team = 1
	a.max_health = 100.0
	add_child(a)
	var c: Array = n.c
	a.global_position = Vector3(float(c[0]), 0.0, float(c[1]))
	var yaw := deg_to_rad(float(n.get("yaw", 0.0)))              # brújula: 0 = norte, 90 = este
	a.aim_dir = Vector2(sin(yaw), cos(yaw))
	a._yaw = atan2(sin(yaw), -cos(yaw))
	a.add_to_group("enemies")
	var w: Firearm = a.give_weapon("primary", "m4a1")
	w.mag = w.mag_cap()
	a.equip("primary")
	a.died.connect(func(info: Dictionary): _on_npc_died(a, n, info))
	npcs.append(a)

func _on_npc_died(a: Node3D, n: Dictionary, info: Dictionary) -> void:
	if info.get("shooter") == player:
		kills += 1
		_update_label()
		if Opt.killcam and not _slow_kill:
			_slow_kill = true
			camera.start_kill(a.global_position)
			TimeFx.slowmo(0.2, 2.0, "c90_kill")
			get_tree().create_timer(2.0, true, false, true).timeout.connect(func():
				camera.end_kill()
				_slow_kill = false)
	get_tree().create_timer(6.0, true, false, true).timeout.connect(func():
		if is_instance_valid(a):
			a.queue_free()
		npcs.erase(a)
		_spawn_npc(n))

func _process(_dt: float) -> void:
	if player and is_instance_valid(player):
		map.set_focus(player.global_position)
	RenderingServer.global_shader_parameter_set("flash_c", Vector4(0, 0, 0, 1))      # sin destello global del motor

# ---------------------------------------------------------------------------------------------- interfaz

func _build_ui() -> void:
	_lbl = Label.new()
	_lbl.position = Vector2(14, 10)
	_lbl.add_theme_font_size_override("font_size", 18)
	_lbl.add_theme_color_override("font_color", Color(0.05, 0.1, 0.15))
	_lbl.add_theme_color_override("font_outline_color", Color(1, 1, 1))
	_lbl.add_theme_constant_override("outline_size", 6)
	hud_layer.add_child(_lbl)
	_update_label()

func _update_label() -> void:
	_lbl.text = "C90 · CQB · ABATIDOS %d    (☰ = cámara y opciones)" % kills

func _toggle_panel() -> void:
	if _panel and is_instance_valid(_panel):
		_panel.queue_free()
		_panel = null
		return
	_panel = PanelContainer.new()
	_panel.position = Vector2(60, 50)
	_panel.custom_minimum_size = Vector2(520, 0)
	hud_layer.add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_panel.add_child(v)
	var t := Label.new()
	t.text = "C90 · CÁMARA CENITAL"
	t.add_theme_font_size_override("font_size", 20)
	v.add_child(t)
	_slider(v, "Altura de la cámara (m)", Opt.ALT_MIN, Opt.ALT_MAX, 0.5, Opt.altura, func(x): Opt.altura = x)
	_slider(v, "Campo visual (°)", 20.0, 70.0, 1.0, Opt.fov, func(x): Opt.fov = x)
	_slider(v, "Adelanto hacia donde apunta", 0.0, 0.5, 0.02, Opt.lead, func(x): Opt.lead = x)
	_slider(v, "Radio de carga del mapa (m)", 8.0, 30.0, 1.0, Opt.radio, func(x): Opt.radio = x; map.radius = x)
	var kc := CheckButton.new()
	kc.text = "Cámara de muerte (baja y cámara lenta)"
	kc.button_pressed = Opt.killcam
	kc.toggled.connect(func(on): Opt.killcam = on)
	v.add_child(kc)
	var row := HBoxContainer.new()
	v.add_child(row)
	var b1 := Button.new()
	b1.text = "SEGUIR"
	b1.custom_minimum_size = Vector2(150, 44)
	b1.pressed.connect(_toggle_panel)
	row.add_child(b1)
	var b2 := Button.new()
	b2.text = "SALIR DEL MAPA"
	b2.custom_minimum_size = Vector2(200, 44)
	b2.pressed.connect(func():
		Opt.save()
		Engine.time_scale = 1.0
		match_over.emit({"result": "c90"}))
	row.add_child(b2)

func _slider(parent: Node, text: String, lo: float, hi: float, step: float, val: float, on_change: Callable) -> void:
	var l := Label.new()
	parent.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = val
	s.custom_minimum_size = Vector2(480, 30)
	l.text = "%s: %s" % [text, str(snappedf(val, 0.01))]
	s.value_changed.connect(func(x: float):
		on_change.call(x)
		l.text = "%s: %s" % [text, str(snappedf(x, 0.01))]
		Opt.save())
	parent.add_child(s)
