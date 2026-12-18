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
const Style := preload("res://systems/map/c90_style.gd")
const BakeOpt := preload("res://systems/map/bake_options.gd")
const ShotsS := preload("res://systems/map/c90_shots.gd")
const HacesS := preload("res://systems/map/c90_haces.gd")
const NieblaS := preload("res://systems/map/c90_niebla.gd")
const CamRotS := preload("res://systems/core/c90_camrot.gd")
const LuzS := preload("res://systems/map/hacienda_luz.gd")

var map
var map_script: Script = MapS          ## otro mapa con la misma interfaz (p. ej. systems/map/hacienda_map.gd); se fija antes de agregar el nodo
var map_estilo := ""                   ## estilo del render del mapa (hacienda: luna / roja / fuego / amanecer)
var style_script = Style               ## estilo de personajes (hacienda: hacienda_luz.gd, la red de luz del render)
var style_always := false              ## true = el estilo de personajes va siempre (no depende de la opción de C90)
var player
var camera
var hud: Hud
var mirar                       ## mirar libre táctil en 1.ª/3.ª persona (c90_mirar.gd)
var hud_layer: CanvasLayer
var controller: PlayerController
var npcs: Array = []
var kills := 0
var _lbl: Label
var _panel: PanelContainer
var _shade0 := 1.0
var _respawn := {}
var _slow_kill := false
var haces_node: Node3D
var niebla: Node3D
var _lean_hold := 0             ## -1 / +1 mientras se mantiene apretado un botón (o Q / E)
var _lean_val := 0.0            ## inclinación actual -1..1: sube de a poco mientras se mantiene y SE QUEDA donde la dejás
var _vis_t := 0.0
var _style_t := 0.0
var _styled := {}
var _btn_ctx: Button            ## botón de contexto: VOLAR (cerca de una puerta cerrada) · ARRASTRAR / SOLTAR (cerca de un compañero caído)
var _btn_ctx2: Button           ## REANIMAR (cerca de un compañero caído)
var _btn_prone: Button
var _btn_sh: Button
var _keys_prev := {}

func _ready() -> void:
	PlayerController.setup_input_map()
	Opt.load_opts()
	BakeOpt.load_opts()
	Fx.attach(self)
	child_entered_tree.connect(_hijo_nuevo)
	_environment()
	map = map_script.new()
	map.name = "C90" if map_script == MapS else "Mapa"
	if map_estilo != "":
		map.estilo = map_estilo
	add_child(map)
	map.build()
	preload("res://systems/audio/c90_pasos.gd").set_mapa(map.d)
	if map.get("luz_ok"):                       # emergencia roja: los personajes toman la luz de la red de luz del render
		style_script = LuzS
		style_always = true
	map.radius = Opt.radio
	_apply_clean()
	_spawn_player()
	for n in map.npcs:
		_spawn_npc(n)
	camera = CamS.new()
	camera.target = player
	camera.area = map.rect
	camera.tilt_enabled = map.baked
	ShotsS.baked = map.baked
	if map.get("luz_ok") and map.d.has("haces") and Opt.haces == 1:
		haces_node = HacesS.new()
		add_child(haces_node)
		haces_node.setup(map.d.haces, player)
		haces_node.activo = Opt.haces == 1
	add_child(camera)
	camera.make_current()
	_fx_sin_interpolacion()
	camera.rotar = Opt.camrot == 1
	var cr := CamRotS.new()
	cr.juego = self
	add_child(cr)
	niebla = NieblaS.new()
	add_child(niebla)
	niebla.setup(player, camera, map.rect, map.d.partes)
	niebla.marcos = Opt.marcos
	niebla.modo = Opt.vmodo if NieblaS.MODOS.has(Opt.vmodo) else "rivales"
	niebla.memoria = Opt.memoria
	niebla.activo = Opt.vision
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
	mirar = preload("res://systems/core/c90_mirar.gd").new()
	add_child(mirar)
	mirar.setup(hud, camera, player)
	controller = PlayerController.new()
	controller.actor = player
	controller.hud = hud
	controller.camera = camera
	add_child(controller)
	_build_ui()
	_build_lean_buttons()
	_build_operator_buttons()
	_build_vista_button()
	map.set_focus(player.global_position)
	Sfx.ambient("amb_wind", -30.0)

func _exit_tree() -> void:
	TechView.set_param("shade", _shade0)
	Engine.time_scale = 1.0

func _environment() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.64, 0.66, 0.66) if map_estilo == "" else Color(0.02, 0.026, 0.05)     # Hacienda nocturna: cielo de noche (se ve en 1.ª/3.ª persona)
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
	player.with_pack = true                             # mochila a la espalda (acción MOCHILA: bajarla, revisar, cerrar, colgarla)
	player.equip("primary")
	player.died.connect(func(_i): get_tree().create_timer(2.5, true, false, true).timeout.connect(_respawn_player))

func _respawn_player() -> void:
	if player and is_instance_valid(player):
		player.queue_free()
	_spawn_player()
	camera.target = player
	hud.player = player
	controller.actor = player
	if mirar:
		mirar.player = player
	_btn_prone.text = "TENDERSE"
	_btn_sh.text = "HOMBRO D"

func _spawn_npc(n: Dictionary) -> void:
	var a = ActorS.new()
	a.name = "NPC_" + str(n.get("n", "x"))
	a.character_id = "vigia"
	a.team = 1
	a.max_health = 100.0
	add_child(a)
	var c: Array = n.c
	a.global_position = Vector3(float(c[0]), float(n.get("y", 0.0)), float(c[1]))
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
			var anat := _anatomia_kill(a, info)
			get_tree().create_timer(2.0, true, false, true).timeout.connect(func():
				camera.end_kill()
				if anat != null and is_instance_valid(anat):
					anat.hide_all()
				_slow_kill = false)
	get_tree().create_timer(6.0, true, false, true).timeout.connect(func():
		if is_instance_valid(a):
			a.queue_free()
		npcs.erase(a)
		_spawn_npc(n))

## Cámara de muerte: rayos X de la anatomía (como la toma de Black Veil, BulletTime._killcam): la ropa se abre alrededor de la herida
## principal (y hasta 3 más) y se ven huesos, órganos y vasos rotos durante la cámara lenta. La ropa que queda conserva los colores del
## personaje: el material de rayos X de AnatomyBody lee una textura (los personajes ya no tienen: el color va en los vértices), así que
## se le cambia el sombreador por una copia que usa el color de los vértices, sin luces del motor (regla de mapas prerenderizados).
static var _zvc: Shader
func _anatomia_kill(a: Actor, info: Dictionary) -> AnatomyBody:
	if a == null or not is_instance_valid(a) or a.skel == null:
		return null
	var anat := AnatomyBody.for_actor(a)
	if anat.wounds.is_empty():
		return null
	anat.show_killcam(str(info.get("anatomy_main", "")), 0.3)
	if _zvc == null:
		_zvc = Shader.new()
		_zvc.code = AnatomyBody._zshader().code.replace("render_mode cull_disabled;", "render_mode cull_disabled, unshaded;") \
			.replace("if (tech_on > 0.5) {", "if (false) {") \
			.replace("vec4 t = texture(albedo_tex, UV) * albedo_color;", "vec4 t = vec4(vcol * (0.68 + 0.32 * smoothstep(-0.7, 0.9, dot(NORMAL, VIEW))), 1.0);")
	for m in anat._skin_saved:
		if is_instance_valid(m) and (m as MeshInstance3D).material_override is ShaderMaterial:
			((m as MeshInstance3D).material_override as ShaderMaterial).shader = _zvc
	return anat

## Miembro cortado (Limb, lo crea Dismember junto al actor): la piel del personaje guarda debajo un material «papel» del dibujo técnico
## (tech_surface_vc) y Dismember copia ése, por eso los miembros salían blancos. Se lo reemplaza por el color real de los vértices
## (tech_color_vc), con el mismo estilo que el resto del cuerpo (red de luz de la Hacienda o estilo C90).
static var _vc_shader: Shader
func _hijo_nuevo(n: Node) -> void:
	if n is Limb:
		_colorear_miembro.call_deferred(n)

func _colorear_miembro(l: Limb) -> void:
	if not is_instance_valid(l) or l.suit == null or not (l.suit.mesh is ArrayMesh):
		return
	if _vc_shader == null:
		_vc_shader = load("res://systems/render/tech_color_vc.gdshader")
	var am := l.suit.mesh as ArrayMesh
	var on: bool = Opt.estilo == 1 or style_always
	for i in am.get_surface_count():
		var src := am.surface_get_material(i) as ShaderMaterial
		if src == null or src.shader == null or not src.shader.resource_path.ends_with("tech_surface_vc.gdshader"):
			continue
		var vm := ShaderMaterial.new()
		vm.shader = _vc_shader
		var mat: Material = vm
		if on and style_script == LuzS:
			var cm = LuzS._convert(vm, 0.1, false)
			if cm != null:
				mat = cm
		am.surface_set_material(i, mat)

## Aplica el estilo a los actores nuevos (reaparecen NPC, cambia el equipo del jugador, se equipa otra arma).
func _restyle_new() -> void:
	if Opt.estilo != 1 and not style_always:
		return
	_restyle()

## Con la interpolación de física activa, los emisores reutilizados (fogonazos, polvo, chispas, marcas) se veían «viajar» desde donde estuvieron la vez anterior:
## la ráfaga salía lejos de la boca del arma. Los efectos de Fx se colocan a mano en el punto exacto, así que se les apaga la interpolación (sin tocar fx.gd, que está congelado).
func _fx_sin_interpolacion() -> void:
	for arr in Fx._pools.values():
		for n in arr:
			if is_instance_valid(n):
				(n as Node).physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for lst in [Fx._marks, Fx._lights, Fx._debris]:
		for n in lst:
			if is_instance_valid(n):
				(n as Node).physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func _restaurar_opciones() -> void:
	Opt.reset()
	map.radius = Opt.radio
	if niebla:
		niebla.modo = Opt.vmodo
		niebla.memoria = Opt.memoria
		niebla.marcos = Opt.marcos
		niebla.activo = Opt.vision and Opt.vista == 0
	camera.rotar = false
	_haces_conmutar(false)
	_restyle()
	_toggle_panel()                                         # se cierra y se vuelve a abrir con los valores nuevos
	_toggle_panel()

func _haces_conmutar(on: bool) -> void:
	if on and haces_node == null and map.get("luz_ok") and map.d.has("haces"):
		haces_node = HacesS.new()
		add_child(haces_node)
		haces_node.setup(map.d.haces, player)
	if haces_node:
		haces_node.activo = on
		haces_node.visible = on

func _restyle() -> void:
	if player and is_instance_valid(player):
		style_script.apply(player, Opt.estilo == 1 or style_always)
	for a in npcs:
		if is_instance_valid(a):
			style_script.apply(a, Opt.estilo == 1 or style_always)

## Mapas grandes (Hacienda): los NPC lejos del jugador se duermen (sin animación, física ni IA) y se despiertan al acercarse.
## Medido en el contenedor: 16 NPC activos cuestan ≈ 7 ms de script y ≈ 3 ms de física por cuadro (cada NPC: 73 nodos, 18 hitbox en huesos, 2 modificadores de esqueleto).
const NPC_DESPIERTA_M := 15.0
var _dormir_t := 0.0
func _dormir_lejanos(dt: float) -> void:
	_dormir_t -= dt
	if _dormir_t > 0.0 or player == null or not is_instance_valid(player):
		return
	_dormir_t = 0.3
	var pp: Vector3 = player.global_position
	for a in npcs + [player]:                                  # armas guardadas (espalda/funda) creadas después de aplicar el estilo: mismo color que la empuñada
		if is_instance_valid(a) and a.get("_stowed") is Dictionary:
			for n in a._stowed.values():
				if is_instance_valid(n) and not n.has_meta("estilo_ok"):
					style_script.apply(n, Opt.estilo == 1 or style_always)
					n.set_meta("estilo_ok", true)
	for a in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(a) or a == player:
			continue
		var lejos: bool = a.global_position.distance_to(pp) > NPC_DESPIERTA_M + (4.0 if a.process_mode == Node.PROCESS_MODE_DISABLED else 0.0)
		a.process_mode = Node.PROCESS_MODE_DISABLED if lejos else Node.PROCESS_MODE_INHERIT
	for dr in map.get("doors") if map.get("doors") != null else []:        # puertas vivas lejanas: sin física hasta que alguien se acerque
		if is_instance_valid(dr):
			var dl: bool = (dr as Node3D).global_position.distance_to(pp) > NPC_DESPIERTA_M + 6.0
			dr.process_mode = Node.PROCESS_MODE_DISABLED if dl else Node.PROCESS_MODE_INHERIT

func _process(dt: float) -> void:
	_dormir_lejanos(dt)
	if player and is_instance_valid(player):
		player.ads = Opt.vista == 2 and ((_btn_ads != null and _btn_ads.button_pressed) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))
	if haces_node:
		haces_node.actores = npcs + [player]
	if player and is_instance_valid(player):
		map.set_focus(player.global_position)
		var h := _lean_hold
		if Input.is_key_pressed(KEY_Q):
			h -= 1
		if Input.is_key_pressed(KEY_E):
			h += 1
		_lean_val = clampf(_lean_val + float(clampi(h, -1, 1)) * dt * 0.8, -1.0, 1.0)
		player.lean_in = _lean_val
		_operator_keys()
		_update_ctx()
		_vis_t -= dt
		if _vis_t <= 0.0:
			_vis_t = 0.08
			_update_vision()
		_style_t -= dt
		if _style_t <= 0.0:
			_style_t = 1.0
			_restyle_new()
			_fx_sin_interpolacion()
	RenderingServer.global_shader_parameter_set("flash_c", Vector4(0, 0, 0, 1))      # sin destello global del motor

# ---------------------------------------------------------------------------------------------- visión

## El operador sólo ve lo que está dentro de su cono (centrado en hacia dónde apunta; no ve hacia atrás) y con línea de visión libre
## (paredes, puertas y muebles altos la cortan). Lo que no ve se oculta, así que NPC en otra habitación sólo aparecen al cruzar una abertura delante de él.
func _update_vision() -> void:
	if player == null or not is_instance_valid(player):
		return
	var eye: Vector3 = player.global_position + Vector3(0, 1.45, 0) + player._lean_vec()
	var fwd: Vector3 = player.aim_world()
	var half: float = deg_to_rad(Opt.cono if (niebla == null or niebla.modo == "rivales") else niebla.cono_deg()) * 0.5
	var near_r: float = 1.3 if (niebla == null or niebla.modo == "rivales") else niebla.cerca_m()
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	for a in get_tree().get_nodes_in_group("enemies"):
		var n := a as Node3D
		if n == null or not is_instance_valid(n):
			continue
		if not Opt.vision:
			n.visible = true
			continue
		var to: Vector3 = n.global_position + Vector3(0, 1.2, 0)
		var flat := Vector3(to.x - eye.x, 0.0, to.z - eye.z)
		var dist := flat.length()
		var ok: bool = dist < near_r
		if not ok and dist > 0.01 and acos(clampf(flat.normalized().dot(fwd), -1.0, 1.0)) <= half:
			var q := PhysicsRayQueryParameters3D.create(eye, to, 1)
			ok = space.intersect_ray(q).is_empty()
		n.visible = ok

## Asomarse / inclinarse: se mantiene el botón y el tronco se va inclinando DE A POCO hacia ese lado (para «cortar la torta» en una puerta o esquina); al soltar queda
## donde está. Para volver, se mantiene el botón del lado contrario o se toca RECTO.

func _build_lean_buttons() -> void:
	var vp := get_viewport().get_visible_rect().size
	for side in [-1, 0, 1]:
		var b := Button.new()
		b.text = "◀ INCLINAR" if side < 0 else ("RECTO" if side == 0 else "INCLINAR ▶")
		b.focus_mode = Control.FOCUS_NONE
		b.size = Vector2(150 if side != 0 else 100, 70)
		b.position = Vector2(vp.x * 0.09 + (0 if side < 0 else (160 if side == 0 else 270)), vp.y * 0.50)
		b.modulate = Color(1, 1, 1, 0.75)
		if side == 0:
			b.pressed.connect(func(): _lean_val = 0.0)
		else:
			b.button_down.connect(func(): _lean_hold = side)
			b.button_up.connect(func(): _lean_hold = 0)
		hud_layer.add_child(b)

## Botones del operador (debajo de los de inclinarse). Teclado: Z tenderse · X hombro · B mochila · V volar puerta / arrastrar.
## ABRIR una puerta es el botón USAR de siempre; PATEARLA es GOLPE cerca de la puerta (c90_actor._melee).
func _build_operator_buttons() -> void:
	var vp := get_viewport().get_visible_rect().size
	var x0 := vp.x * 0.09
	var y0 := vp.y * 0.50 + 80.0
	_btn_prone = _op_button("TENDERSE", Vector2(x0, y0), func(): _toggle_prone())
	_btn_sh = _op_button("HOMBRO D", Vector2(x0 + 140, y0), func(): _toggle_shoulder())
	_op_button("MOCHILA", Vector2(x0 + 280, y0), func(): if player and is_instance_valid(player): player.backpack())
	_btn_ctx = _op_button("VOLAR", Vector2(x0 + 420, y0), func(): _ctx_action())
	_btn_ctx.visible = false
	_btn_ctx2 = _op_button("REANIMAR", Vector2(x0 + 560, y0), func():
		var c: Array = _ctx_target()
		if c[0] == "ARRASTRAR":
			player.revive(c[1]))
	_btn_ctx2.visible = false

func _op_button(text: String, pos: Vector2, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.size = Vector2(130, 60)
	b.position = pos
	b.modulate = Color(1, 1, 1, 0.75)
	b.pressed.connect(cb)
	hud_layer.add_child(b)
	return b

func _toggle_prone() -> void:
	if player and is_instance_valid(player):
		player.prone_in = not player.prone_in
		_btn_prone.text = "PARARSE" if player.prone_in else "TENDERSE"

## HOMBRO: elige el hombro de tiro cuando el tronco está recto (con la inclinación automática, asomarse a la izquierda lo pasa solo al izquierdo).
func _toggle_shoulder() -> void:
	if player and is_instance_valid(player):
		player.shoulder_left = not player.shoulder_left
		_btn_sh.text = "HOMBRO I" if player.shoulder_left else "HOMBRO D"

func _operator_keys() -> void:
	for k in [KEY_Z, KEY_X, KEY_B, KEY_V]:
		var on := Input.is_key_pressed(k)
		if on and not _keys_prev.get(k, false):
			match k:
				KEY_Z: _toggle_prone()
				KEY_X: _toggle_shoulder()
				KEY_B: player.backpack()
				KEY_V: _ctx_action()
		_keys_prev[k] = on

func _ctx_target():
	if player._drag != null:
		return ["SOLTAR", null]
	var d = player._door_near()
	if d != null and d.can_kick():
		return ["VOLAR", d]
	for a in get_tree().get_nodes_in_group("actors"):
		if a != player and is_instance_valid(a) and a.state == Actor.State.DOWN and a.team == player.team and (a as Node3D).global_position.distance_to(player.global_position) < 1.6:
			return ["ARRASTRAR", a]
	return ["", null]

func _update_ctx() -> void:
	if _btn_ctx == null:
		return
	var c: Array = _ctx_target()
	_btn_ctx.visible = c[0] != ""
	_btn_ctx.text = c[0]
	_btn_ctx2.visible = c[0] == "ARRASTRAR"

func _ctx_action() -> void:
	if player == null or not is_instance_valid(player):
		return
	var c: Array = _ctx_target()
	match c[0]:
		"SOLTAR": player.drag_stop()
		"VOLAR": player.door_breach(c[1])
		"ARRASTRAR": player.drag_start(c[1])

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

## CÁMARA: cenital (la de siempre) / tercera persona / primera persona (prueba). En primera y tercera persona la visión limitada
## (niebla vista desde arriba) se apaga: la propia cámara ya limita lo que se ve.
const VISTAS := ["CENITAL", "3.ª PERSONA", "1.ª PERSONA"]
var _btn_vista: Button
var _btn_ads: Button              ## APUNTAR (sólo en primera persona): mantener apretado o tocar para fijar; también el botón derecho del mouse
func _aplicar_vista(v: int) -> void:
	Opt.vista = clampi(v, 0, 2)
	if Opt.vista == 0 and map and map.get("zonas") != null:
		Opt.vista = 1                                  # laboratorio: sólo 1.ª y 3.ª persona
	Opt.save()
	if camera:
		camera.vista = Opt.vista
	if niebla:
		niebla.activo = Opt.vision and Opt.vista == 0
	if _btn_vista:
		_btn_vista.text = "VISTA: " + VISTAS[Opt.vista]
	if _btn_ads:
		_btn_ads.visible = Opt.vista == 2
		if Opt.vista != 2:
			_btn_ads.button_pressed = false

func _build_vista_button() -> void:
	var vp := get_viewport().get_visible_rect().size
	_btn_vista = Button.new()
	_btn_vista.focus_mode = Control.FOCUS_NONE
	_btn_vista.size = Vector2(190, 52)
	_btn_vista.position = Vector2(vp.x * 0.5 - 95.0, 8.0)
	_btn_vista.modulate = Color(1, 1, 1, 0.8)
	_btn_vista.pressed.connect(func(): _aplicar_vista(_vista_sig()))
	hud_layer.add_child(_btn_vista)
	_btn_ads = Button.new()
	_btn_ads.text = "APUNTAR"
	_btn_ads.toggle_mode = true                       # un toque fija la mira, otro la suelta (el pulgar sigue en el stick)
	_btn_ads.focus_mode = Control.FOCUS_NONE
	_btn_ads.size = Vector2(170, 78)
	_btn_ads.position = Vector2(vp.x - 190.0, vp.y * 0.36)
	_btn_ads.modulate = Color(1, 1, 1, 0.85)
	hud_layer.add_child(_btn_ads)
	_aplicar_vista(Opt.vista)

## Siguiente vista. El laboratorio se juega sólo en 1.ª y 3.ª persona (sin la cenital).
func _vista_sig() -> int:
	if map.get("zonas") != null:
		return 2 if Opt.vista == 1 else 1
	return (Opt.vista + 1) % 3

func _toggle_panel() -> void:
	if _panel and is_instance_valid(_panel):
		_panel.queue_free()
		_panel = null
		return
	_panel = PanelContainer.new()
	_panel.position = Vector2(60, 50)
	hud_layer.add_child(_panel)
	var scr := ScrollContainer.new()                       # el panel crece con las opciones: se desplaza con el dedo (o la barra de la derecha)
	scr.custom_minimum_size = Vector2(620, maxf(get_viewport().get_visible_rect().size.y - 110.0, 240.0))
	scr.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(scr)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scr.add_child(v)
	var rst := Button.new()
	rst.text = "RESTAURAR VALORES POR DEFECTO"
	rst.custom_minimum_size = Vector2(0, 60)
	rst.pressed.connect(_restaurar_opciones)
	v.add_child(rst)
	var t1 := Label.new()
	t1.text = "CÁMARA Y MIRA · 1.ª / 3.ª PERSONA"
	t1.add_theme_font_size_override("font_size", 20)
	v.add_child(t1)
	var vs := OptionButton.new()
	var solo_persona: bool = map.get("zonas") != null
	for i in VISTAS.size():
		vs.add_item("Cámara: " + VISTAS[i])
		if solo_persona and i == 0:
			vs.set_item_disabled(0, true)
	vs.select(Opt.vista)
	vs.item_selected.connect(func(i): _aplicar_vista(i); vs.select(Opt.vista))
	v.add_child(vs)
	_slider(v, "Sensibilidad horizontal (girar)", 0.2, 2.5, 0.05, Settings.aim_sens_h, func(x): Settings.aim_sens_h = x; Settings.save_settings())
	_slider(v, "Sensibilidad vertical (subir / bajar)", 0.2, 2.5, 0.05, Settings.aim_sens_v, func(x): Settings.aim_sens_v = x; Settings.save_settings())
	var iy := CheckButton.new()
	iy.text = "Invertir el eje vertical"
	iy.button_pressed = Opt.invertir_y
	iy.toggled.connect(func(on): Opt.invertir_y = on; Opt.save())
	v.add_child(iy)
	_slider(v, "Campo visual 1.ª persona (°)", 55.0, 95.0, 1.0, Opt.fov_1p, func(x): Opt.fov_1p = x; Opt.save())
	_slider(v, "Campo visual 3.ª persona (°)", 50.0, 90.0, 1.0, Opt.fov_3p, func(x): Opt.fov_3p = x; Opt.save())
	_slider(v, "Distancia de la cámara en 3.ª persona (m)", 1.4, 4.5, 0.1, Opt.dist_3p, func(x): Opt.dist_3p = x; Opt.save())
	_slider(v, "Cámara corrida al hombro en 3.ª persona (m)", 0.0, 0.9, 0.05, Opt.lado_3p, func(x): Opt.lado_3p = x; Opt.save())
	var lz := CheckButton.new()
	lz.text = "Láser del arma"
	lz.button_pressed = Settings.laser
	lz.toggled.connect(func(on): Settings.laser = on; Settings.save_settings())
	v.add_child(lz)
	var t2 := Label.new()
	t2.text = "CONTROLES"
	t2.add_theme_font_size_override("font_size", 20)
	v.add_child(t2)
	var f2 := CheckButton.new()
	f2.text = "Segundo botón de disparo"
	f2.button_pressed = Opt.fire2
	f2.toggled.connect(func(on): Opt.fire2 = on; Opt.save())
	v.add_child(f2)
	_slider(v, "Botón de disparo 2 · posición horizontal", 0.5, 0.97, 0.01, Opt.fire2_x, func(x): Opt.fire2_x = x; Opt.save())
	_slider(v, "Botón de disparo 2 · posición vertical", 0.1, 0.95, 0.01, Opt.fire2_y, func(x): Opt.fire2_y = x; Opt.save())
	_slider(v, "Velocidad de marcha (m/s)", 0.8, 4.0, 0.1, Opt.vel, func(x): Opt.vel = x)
	_slider(v, "Inclinación al asomarse (m)", 0.05, 0.5, 0.01, Opt.inclina, func(x): Opt.inclina = x)
	var t3 := Label.new()
	t3.text = "MAPA Y RENDIMIENTO"
	t3.add_theme_font_size_override("font_size", 20)
	v.add_child(t3)
	if solo_persona:
		_slider(v, "Zonas del mapa en alta calidad (más = más memoria)", 6.0, 24.0, 1.0, float(Opt.zonas_alta), func(x): Opt.zonas_alta = int(x); map.max_alta = int(x); Opt.save())
	_slider(v, "Radio de alta calidad alrededor tuyo (m)", 8.0, 30.0, 1.0, Opt.radio, func(x): Opt.radio = x; map.radius = x)
	var sc := CheckButton.new()
	sc.text = "Personajes: color con la luz del render"
	sc.button_pressed = Opt.estilo == 1
	sc.toggled.connect(func(on): Opt.estilo = 1 if on else 0; Opt.save(); _restyle())
	v.add_child(sc)
	if map.get("zonas") == null:
		var t := Label.new()
		t.text = "VISTA CENITAL (sólo mapas de ejemplo C90 / Hacienda)"
		t.add_theme_font_size_override("font_size", 20)
		v.add_child(t)
		_slider(v, "Altura de la cámara (m)", Opt.ALT_MIN, Opt.ALT_MAX, 0.5, Opt.altura, func(x): Opt.altura = x)
		if map.baked:
			_slider(v, "Inclinación de la cámara (90 = recta)", 55.0, 90.0, 1.0, Opt.tilt, func(x): Opt.tilt = x)
		_slider(v, "Campo visual (°)", 20.0, 70.0, 1.0, Opt.fov, func(x): Opt.fov = x)
		_slider(v, "Adelanto hacia donde apunta", 0.0, 0.5, 0.02, Opt.lead, func(x): Opt.lead = x)
		_slider(v, "Cono de visión (°)", 60.0, 220.0, 5.0, Opt.cono, func(x): Opt.cono = x)
		var vc := CheckButton.new()
		vc.text = "Visión limitada (oculta lo que no ve)"
		vc.button_pressed = Opt.vision
		vc.toggled.connect(func(on): Opt.vision = on; Opt.save(); if niebla: niebla.activo = on and Opt.vista == 0)
		v.add_child(vc)
		var vo := OptionButton.new()
		for k in NieblaS.ORDEN:
			vo.add_item(NieblaS.MODOS[k].nombre)
		vo.select(maxi(NieblaS.ORDEN.find(Opt.vmodo), 0))
		vo.item_selected.connect(func(i): Opt.vmodo = NieblaS.ORDEN[i]; Opt.save(); niebla.modo = Opt.vmodo)
		v.add_child(vo)
		var cg := CheckButton.new()
		cg.text = "Cámara que GIRA con el apuntado (prueba; sticks relativos a la pantalla)"
		cg.button_pressed = Opt.camrot == 1
		cg.toggled.connect(func(on): Opt.camrot = 1 if on else 0; Opt.save(); camera.rotar = on)
		v.add_child(cg)
		var mk := CheckButton.new()
		mk.text = "Ver marcos de paredes en lo oculto (saber qué habitaciones hay)"
		mk.button_pressed = Opt.marcos
		mk.toggled.connect(func(on): Opt.marcos = on; Opt.save(); niebla.marcos = on)
		v.add_child(mk)
		var mc := CheckButton.new()
		mc.text = "Recordar lo explorado (queda menos oscuro)"
		mc.button_pressed = Opt.memoria
		mc.toggled.connect(func(on): Opt.memoria = on; Opt.save(); niebla.memoria = on)
		v.add_child(mc)
		var hz := CheckButton.new()
		hz.text = "Haces de luz en el aire (pesado: baja los FPS; apagado por defecto)"
		hz.button_pressed = Opt.haces == 1
		hz.toggled.connect(func(on): Opt.haces = 1 if on else 0; Opt.save(); _haces_conmutar(on))
		v.add_child(hz)
		var amb := CheckButton.new()
		amb.text = "Ambiente: EMERGENCIA ROJA (puertas vivas; se aplica al reiniciar el mapa)"
		amb.button_pressed = Opt.ambiente == 1
		amb.toggled.connect(func(on): Opt.ambiente = 1 if on else 0; Opt.save())
		v.add_child(amb)
	var kc := CheckButton.new()
	kc.text = "Cámara de muerte (acerca y cámara lenta)"
	kc.button_pressed = Opt.killcam
	kc.toggled.connect(func(on): Opt.killcam = on)
	v.add_child(kc)
	var ac := CheckButton.new()
	ac.text = "Cambio de hombro automático al inclinarse"
	ac.button_pressed = player.shoulder_auto
	ac.toggled.connect(func(on): player.shoulder_auto = on)
	v.add_child(ac)
	var mrow := HBoxContainer.new()
	v.add_child(mrow)
	var ml := Label.new()
	ml.text = "Arma blanca: "
	mrow.add_child(ml)
	var mo := OptionButton.new()
	for it in ["Cuchillo", "Machete", "Espada"]:
		mo.add_item(it)
	mo.selected = ["", "machete", "espada"].find(player.melee_style)
	mo.item_selected.connect(func(i): player.melee_style = ["", "machete", "espada"][i])
	mrow.add_child(mo)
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

## Ajuste por botones − / + (nada de deslizadores: en el celu se movían solos al tocar o al hacer scroll). Cada toque cambia un paso fijo.
func _slider(parent: Node, text: String, lo: float, hi: float, step: float, val: float, on_change: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var l := Label.new()
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(300, 0)
	row.add_child(l)
	var st := maxf(step, (hi - lo) / 20.0)
	var cur := [val]
	var show := func(): l.text = "%s: %s" % [text, str(snappedf(cur[0], 0.01))]
	show.call()
	for sgn in [-1, 1]:
		var b := Button.new()
		b.text = "−" if sgn < 0 else "+"
		b.custom_minimum_size = Vector2(72, 56)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func():
			cur[0] = clampf(snappedf(cur[0] + sgn * st, step), lo, hi)
			on_change.call(cur[0])
			show.call()
			Opt.save())
		row.add_child(b)
