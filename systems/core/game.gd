class_name Game
extends Node3D
## Una partida en la Torre Alfa: arma el mapa, el jugador, la cámara, el HUD, la cámara lenta y el captador de
## rendimiento; revela sectores, oculta pisos lejanos (ahorro de dibujo), ajusta la reverberación según el lugar,
## registra tirones y termina con la extracción o la muerte.

signal match_over(result: Dictionary)

var mesh: NetMesh                 ## tiempo real por cuadrantes (sólo con el modo en línea encendido)
var map_id := "torre"             ## "torre" (Torre Alfa), "alfa_full" (Torre Alfa realista en 3D), "alfa_full_bake" (la misma, prerenderizada) o "abismo" (Abismo Vertical)
var mode := "extraccion"          ## "extraccion" (con riesgo: lo que llevás se pierde al morir) o "rapida" (PARTIDA RÁPIDA: equipo prestado, sin riesgo)
var bot_level := 1                ## nivel de los rivales de esta partida (para el resumen)
var _quick_t := 0.0
var _hunt_t := 0.0
const AlfaFullBuilderS := preload("res://systems/map/alfa_full_builder.gd")
const AlfaFullBakeS := preload("res://systems/map/alfa_full_bake.gd")
var tower: TowerBuilder
var overlay: NoiseOverlay
var player: Actor
var controller: PlayerController
var camera: SideCamera
var hud: Hud
var hud_layer: CanvasLayer
var bullet_time: BulletTime
var ballistics: Ballistics
var probe: PerfProbe
var pause_menu: Control
var settings_menu: SettingsMenu
var _player_floor := -1
var _room := ""
var _t := 0.0
var _kills := 0
var probe_mode := false
var injury_stats: Array = []          ## lesiones causadas y recibidas (para estadísticas)
var over := false

func _ready() -> void:
	_start_online.call_deferred()
	PlayerController.setup_input_map()
	Fx.attach(self)
	ballistics = Ballistics.new()
	ballistics.name = "Ballistics"
	add_child(ballistics)
	if map_id == "alfa_full":
		map_id = "alfa_full_bake"          # la versión 3D se retiró del juego: Alfa Full es SIEMPRE el mapa prerenderizado
	tower = AlfaFullBuilderS.new() if map_id == "alfa_full_bake" else TowerBuilder.new()
	if map_id == "alfa_full_bake":
		tower.baked = true                 # nunca cae a 3D con luces y sombras del motor
	tower.name = "TorreAlfa"
	add_child(tower)
	match map_id:
		"abismo": tower.build(AbismoVertical.data())
		"alfa_full", "alfa_full_bake": tower.build(AlfaFull.data())
		_: tower.build(TorreAlfa.data())
	tower.extracted.connect(_on_extracted)
	_spawn_player()
	# la anatomía de calidad máxima se prepara en segundo plano (un hilo por tipo de personaje)
	var ids := {player.character_id: true}
	for e in tower.enemies:
		ids[e.character_id] = true
	for id in ids:
		AnatomyBody.warm(str(id))
	camera = SideCamera.new()
	camera.target = player
	camera.bounds = Rect2(0, -1, float(tower.data.width), float(tower.data.floor_h) * float(tower.data.floors.size() + 1))
	add_child(camera)
	camera.make_current()
	hud_layer = CanvasLayer.new()
	add_child(hud_layer)
	hud = Hud.new()
	hud.player = player
	hud.tower = tower
	hud.camera = camera
	hud.game = self
	hud_layer.add_child(hud)
	overlay = NoiseOverlay.new()
	overlay.player = player
	overlay.camera = camera
	hud_layer.add_child(overlay)
	hud.pause_pressed.connect(toggle_pause)
	hud.inventory_pressed.connect(toggle_inventory)
	controller = PlayerController.new()
	controller.actor = player
	controller.hud = hud
	controller.camera = camera
	add_child(controller)
	bullet_time = BulletTime.new()
	bullet_time.add_to_group("bullet_time")
	add_child(bullet_time)
	bullet_time.setup(camera, player)
	# las lesiones no se muestran en pantalla durante la partida: se guardan para las estadísticas del jugador
	bullet_time.injury_report.connect(func(v, lines): injury_stats.append({"t": _t, "victim": str(v.name), "lines": lines}))
	probe = PerfProbe.new()
	probe.game = self
	add_child(probe)
	for e in tower.enemies:
		e.died.connect(func(info):
			if info.get("shooter") == player:
				_kills += 1)
	Settings.changed.connect(func(): tower.apply_settings(maxi(_player_floor, 0)); hud._layout())
	tower.apply_settings(0)
	Sfx.ambient("amb_generator", -18.0)
	Sfx.ambient("amb_wind", -22.0)
	Sfx.ambient("amb_rain", -28.0)

func _spawn_player() -> void:
	player = Actor.new()
	player.name = "Jugador"
	player.character_id = Settings.character_id if CharacterModel.find(Settings.character_id).id == Settings.character_id else "alfa"
	player.is_player = true
	player.team = 0
	player.max_health = 100.0
	add_child(player)
	player.global_position = tower.data.start
	for g in player.grenades:
		player.grenades[g] = 0                  # el operador sólo lleva lo que guardó en sus contenedores
	player.mines = 0
	player.pack_id = str((Profile.worn.get("pack", {}) as Dictionary).get("id", ""))      # mochila puesta (se ve en la espalda)
	bot_level = tower.bot_level
	if mode == "rapida":
		_spawn_quick_kit()
		player.add_to_group("perf_personajes_jugador")
		player.died.connect(_on_player_died)
		return
	Profile.begin_batch()                       # abrir la partida y sacar el equipo del depósito: un solo guardado
	Profile.begin_raid(map_id)
	Profile.deploy(player)                      # lo guardado en chaleco, cinturón y mochila sale con él; casco y chaleco protegen
	for slot in ["primary", "secondary"]:
		var wid := str(Profile.equipped.get(slot, "m4a1" if slot == "primary" else "m1911"))
		if wid == "":
			continue                                  # puesto de arma vacío
		Profile.load_weapon(player.give_weapon(slot, wid), player)        # arma y munición del perfil (Armería)
	BackGear.update(player)
	player.equip("primary" if player.weapons.has("primary") else ("secondary" if player.weapons.has("secondary") else "fists"))
	player.specialty = Profile.specialty
	Profile.end_batch()
	player.add_to_group("perf_personajes_jugador")
	player.died.connect(_on_player_died)

## PARTIDA RÁPIDA: el operador sale con sus armas equipadas, 5 cargadores estándar, vendas, botiquín y una granada PRESTADOS. No sale nada del
## depósito ni vuelve nada: lo que se encuentra se usa en la partida y se deja. Casco y chaleco son copias (su desgaste no se guarda).
func _spawn_quick_kit() -> void:
	var q := Progression.cfg("quick")
	for slot in ["primary", "secondary"]:
		var wid := str(Profile.equipped.get(slot, ""))
		if wid == "" or not Firearm.all_stats().has(wid):
			wid = "m4a1" if slot == "primary" else "m1911"
		var w := player.give_weapon(slot, wid)
		w.mag_mult = 1.0 + 0.2 * Profile.mag_level(wid)
		w.mag = w.mag_cap()
		w.reserves.clear()
		w.ammo_type = "__ninguno"
		w.reserves["std"] = w.mag_cap() * (8 if Ammo.is_shotgun(wid) else int(q.mags))
		w.set_ammo("std")
		w.reserves.erase("__ninguno")
	for id in [["bandage", int(q.bandages)], ["medkit", int(q.medkit)], ["g_frag", int(q.frag)]]:
		if int(id[1]) > 0:
			Inventory.apply_pickup(player, str(id[0]), int(id[1]))
	for k in ["helmet", "vest"]:
		if Profile.worn.get(k) is Dictionary:
			player.armor[k] = (Profile.worn[k] as Dictionary).duplicate()
	BackGear.update(player)
	player.equip("primary")
	player.specialty = Profile.specialty
	_quick_t = float(q.seconds)
	_hunt_t = float(q.hunt_every)

func _quick_tick(delta: float) -> void:
	if mode != "rapida" or over or player == null:
		return
	_quick_t -= delta
	_hunt_t -= delta
	if _hunt_t <= 0.0:
		_hunt_t = float(Progression.cfg("quick").hunt_every)
		NoiseBus.emit_noise(player.global_position, 60.0, null)      # te buscan: los rivales se enteran más o menos dónde estás
	var alive := tower.enemies.filter(func(e): return is_instance_valid(e) and not e.is_dead()).size()
	if hud and hud._lbl.has("objective"):
		hud._lbl.objective.text = "◆ PARTIDA RÁPIDA · rivales %d · bajas %d · %d:%02d" % [alive, _kills, int(maxf(_quick_t, 0.0)) / 60, int(maxf(_quick_t, 0.0)) % 60]
	if alive == 0:
		_end_quick(true, "Eliminaste a todos los rivales")
	elif _quick_t <= 0.0:
		_end_quick(true, "Sobreviviste hasta el final")

func _end_quick(win: bool, why: String) -> void:
	if over:
		return
	over = true
	var prog := Progression.record({"mode": "rapida", "result": "ganada" if win else "perdida", "kills": _kills, "win": win, "map": map_id})
	Sfx.play_ui("ui_confirm", 0.0)
	if not win:
		await get_tree().create_timer(2.5).timeout
	match_over.emit({"result": "rapida", "win": win, "why": why, "kills": _kills, "time": _t, "map": map_id, "mode": mode,
		"bot_level": bot_level, "progress": prog})

func _process(delta: float) -> void:
	_t += delta
	_room_tick(delta)
	if player == null:
		return
	_quick_tick(delta)
	var rd := delta / maxf(Engine.time_scale, 0.05)
	if rd > 0.05 and _t > 3.0 and not probe_mode:
		probe.hitches.append({"t": _t, "ms": rd * 1000.0, "info": _hitch_context()})
		if probe.hitches.size() > 200:
			probe.hitches.pop_front()
	if probe_mode:
		return
	var room := tower.room_id_at(player.global_position + Vector3.UP * 0.5)
	tower.update_covers(room, rd)
	if room != _room:
		_room = room
		var r := tower.graph.room(room)
		var w := float(r.get("x1", 10.0)) - float(r.get("x0", 0.0))
		var in_crater := room in ["1:3", "2:3", "3:3"]
		Sfx.set_room(clampf(w / 20.0, 0.15, 1.0) if not in_crater else 0.95, not in_crater and int(r.get("floor", 0)) < 5)
	var pf := tower.floor_at(player.global_position.y + 0.5)
	if pf != _player_floor:
		_player_floor = pf
		_update_floor_visibility()
		tower.apply_settings(pf)

func _hitch_context() -> String:
	var ex := get_tree().get_nodes_in_group("smoke").size()
	return "piso %d · %d proyectiles · %d efectos · humo activo %d · %d dibujos" % [_player_floor, ballistics.stats.fired, Fx.stats.emitted, ex,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]

## Oclusión por piso: sólo se dibujan el piso actual y los vecinos que pide la configuración.
func _update_floor_visibility() -> void:
	var keep := Settings.view_floors + 1
	for i in tower.floors_nodes.size():
		var n := tower.floors_nodes[i]
		var vis := absi(i - _player_floor) <= keep or (i == _player_floor + 1)
		n.visible = vis
		for c in n.get_children():
			if c is Actor and c != player:
				# enemigos de pisos que no se ven: dormidos (sin IA, sin animación, sin física propia)
				(c as Actor).process_mode = Node.PROCESS_MODE_INHERIT if vis else Node.PROCESS_MODE_DISABLED

func reveal_all_near(pos: Vector3) -> void:
	var room := tower.room_id_at(pos)
	for i in 30:
		tower.update_covers(room, 0.1)
	_player_floor = tower.floor_at(pos.y)
	for n in tower.floors_nodes:
		n.visible = true
	tower.apply_settings(_player_floor)

func set_probe_mode(on: bool) -> void:
	probe_mode = on
	hud.visible = not on
	controller.set_physics_process(not on)
	for e in tower.enemies:
		if is_instance_valid(e):
			e.set_physics_process(not on)
			var b := e.get_node_or_null("BotBrain")
			for c in e.get_children():
				if c is BotBrain:
					c.set_physics_process(not on)
	player.set_physics_process(not on)
	if not on:
		_player_floor = -1

func toggle_pause() -> void:
	if over:
		return
	if pause_menu and is_instance_valid(pause_menu):
		pause_menu.queue_free()
		pause_menu = null
		get_tree().paused = false
		return
	get_tree().paused = true
	pause_menu = _make_pause()
	hud_layer.add_child(pause_menu)

var inventory_screen: RaidInventory

## Inventario sobre el mapa: el juego SIGUE corriendo; la cámara se acerca al operador (de frente) y el operador queda quieto.
## Con él se ven y tratan las lesiones (rayos X), se cambia de arma y se reacomoda o descarta lo que lleva.
## Partida en línea (Buscar partida): sala de 10 asignada por el servidor. Se completa con rellenos de la IA hasta 10 y se van sacando a medida que
## entran humanos. Si algo falla, la partida sigue sin red.
var match_info := {}              ## {room_id, seed, capacity, humans, mode, map} de find_match (vacío = partida sin conexión)
var roster: OperatorBots
var _room_t := 0.0

func _start_online() -> void:
	if match_info.is_empty() or not Online.signed or player == null or probe_mode:
		return
	var cap := int(match_info.get("capacity", 10))
	var fill: bool = bool(Online.server_cfg.get("bots", true))
	var live: bool = bool(Online.server_cfg.get("realtime", false))      # humanos contra humanos: apagado hasta que el dueño lo encienda
	roster = OperatorBots.new()
	add_child(roster)
	roster.setup(tower, player, int(match_info.get("seed", 1)), cap, int(match_info.get("humans", 1)) if live else 1, fill)
	if not live:
		return                                                               # cada uno juega su partida; al final sólo se informa el resultado
	mesh = NetMesh.new()
	add_child(mesh)
	mesh.start(Online, player, self, map_id, float(tower.data.floor_h), float(tower.data.width), (tower.data.floors as Array).size() + 1, int(match_info.get("room_id", 1)))

func _stop_online() -> void:
	if mesh and is_instance_valid(mesh):
		mesh.stop()
		mesh.queue_free()
		mesh = null
	if not match_info.is_empty() and Online.signed and bool(Online.server_cfg.get("realtime", false)):
		Online.leave_room(int(match_info.get("room_id", 0)))
		match_info = {}

func _exit_tree() -> void:
	_stop_online()

## Cada ~30 s: avisa que seguís en la sala y se entera de cuántos humanos hay (entre el servidor y lo que se ve en la red).
func _room_tick(delta: float) -> void:
	if match_info.is_empty() or roster == null or mesh == null:
		return
	_room_t -= delta
	if _room_t <= 0.0:
		_room_t = 30.0
		var n: int = await Online.room_ping(int(match_info.get("room_id", 0)))
		if n > 0 and roster and is_instance_valid(roster):
			roster.set_humans(maxi(n, mesh.humans_seen() if mesh else 1))

## Manda el resultado al ranking y evalúa los logros (el servidor limita valores y frecuencia). No bloquea ni falla si no hay red.
func _report(result: String, loot: int, raid_id := "") -> void:
	if not Online.signed:
		return
	var keys := Achievements.evaluate({"result": result, "kills": _kills, "loot": loot, "secs": int(_t)})
	var fresh: Array = await Online.submit_report({"uid": raid_id, "map": map_id, "result": result, "kills": _kills, "loot": loot, "secs": int(_t), "keys": keys})
	for k in fresh:
		get_tree().call_group("hud", "toast", "Logro desbloqueado: %s" % Achievements.name_of(str(k)))

## Si el teléfono pierde el foco (llamada, otra app, pantalla apagada) la partida se pausa sola: no te matan mientras no mirás.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not over and player and not (pause_menu and is_instance_valid(pause_menu)):
		toggle_pause()

func toggle_inventory() -> void:
	if over:
		return
	if inventory_screen and is_instance_valid(inventory_screen):
		inventory_screen.close()
		inventory_screen.queue_free()
		inventory_screen = null
		controller.set_physics_process(true)
		hud.inventory_open = false
		return
	if pause_menu and is_instance_valid(pause_menu):
		return
	controller.set_physics_process(false)
	player.inp.move = Vector2.ZERO
	player.inp.fire = false
	player.inp.jump = false
	player.inp.grenade = false
	hud.inventory_open = true
	inventory_screen = RaidInventory.new()
	inventory_screen.setup(player, camera)
	inventory_screen.closed.connect(toggle_inventory)
	hud_layer.add_child(inventory_screen)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory"):
		toggle_inventory()
	elif event.is_action_pressed("pause"):
		if inventory_screen and is_instance_valid(inventory_screen):
			toggle_inventory()
		else:
			toggle_pause()
	elif event.is_action_pressed("perf_overlay"):
		Settings.set_value("show_fps", not Settings.show_fps)

func _make_pause() -> Control:
	var p := PanelContainer.new()
	p.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.82)
	p.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 40)
	p.add_child(h)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	h.add_child(v)
	var t := Label.new()
	t.text = "PAUSA"
	t.add_theme_font_size_override("font_size", 40)
	v.add_child(t)
	for d in [["Continuar", toggle_pause], ["Inventario", func():
			toggle_pause()
			toggle_inventory()], ["Configuración", open_settings], ["Analizar rendimiento", func():
			toggle_pause()
			run_probe()], ["Abandonar partida", func():
			get_tree().paused = false
			var prog := {}
			if not over:
				over = true
				if mode == "rapida":
					prog = Progression.record({"mode": "rapida", "result": "perdida", "kills": _kills, "win": false, "map": map_id})
				else:
					_report("abandono", 0, Profile.end_raid("abandono"))
					prog = Progression.record({"mode": mode, "result": "abandono", "kills": _kills, "map": map_id})
			match_over.emit({"result": "abandono", "mode": mode, "map": map_id, "kills": _kills, "time": _t, "bot_level": bot_level, "progress": prog})]]:
		var b := Button.new()
		b.text = d[0]
		b.custom_minimum_size = Vector2(320, 58)
		b.add_theme_font_size_override("font_size", 24)
		b.pressed.connect(d[1])
		v.add_child(b)
	return p

func open_settings() -> void:
	if settings_menu and is_instance_valid(settings_menu):
		return
	settings_menu = SettingsMenu.new()
	settings_menu.process_mode = Node.PROCESS_MODE_ALWAYS
	hud_layer.add_child(settings_menu)
	settings_menu.closed.connect(func():
		settings_menu.queue_free()
		settings_menu = null)
	settings_menu.probe_requested.connect(func():
		settings_menu.queue_free()
		settings_menu = null
		if pause_menu:
			toggle_pause()
		run_probe())

func run_probe() -> void:
	var lbl := Label.new()
	lbl.add_theme_font_size_override("font_size", 22)
	lbl.position = Vector2(30, 30)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 6)
	hud_layer.add_child(lbl)
	probe.progress.connect(func(t: String, k: float): lbl.text = "CAPTADOR DE RENDIMIENTO %d%%\n%s" % [int(k * 100.0), t])
	await probe.run()
	lbl.queue_free()
	open_settings()
	settings_menu.set_report(probe.report_text)
	settings_menu.set_probe_status("Informe listo (copiado al portapapeles y guardado en informe_rendimiento.txt)")

func _on_extracted(a: Actor, label: String) -> void:
	if over:
		return
	if mode == "rapida":
		_end_quick(false, "Te retiraste por la extracción")       # en la partida rápida salir no paga el premio de ganar
		return
	over = true
	Profile.begin_batch()                        # todo lo de la extracción se guarda junto: o entra todo o no entra nada
	for slot in player.weapons:
		Profile.store_weapon(player.weapons[slot] as Firearm)        # lo que sobró de munición vuelve al depósito
	var found := Profile.keep_found_weapons(a)   # las armas encontradas pasan al depósito (o se cobran si ya las tenías o no hay lugar)
	Profile.undeploy(a)                          # lo que no se usó vuelve al depósito
	var items := a.inventory.items.duplicate()
	var earned := a.inventory.total_value()
	Profile.add_credits(earned)                  # el botín extraído se cobra en créditos
	var raid_id := Profile.end_raid("extraido")
	var prog := Progression.record({"mode": mode, "result": "extraido", "kills": _kills, "loot": earned + int(found.cr), "map": map_id})
	Profile.end_batch()
	Sfx.play_ui("ui_confirm", 0.0)
	_report("extraido", earned, raid_id)
	match_over.emit({"result": "extraido", "where": label, "value": earned, "kills": _kills, "time": _t,
		"items": items, "found": found, "mode": mode, "map": map_id, "bot_level": bot_level, "progress": prog})

func _on_player_died(info: Dictionary) -> void:
	if over:
		return
	if mode == "rapida":
		_end_quick(false, "Caíste")
		return
	over = true
	Profile.begin_batch()
	Profile.save()                               # el desgaste del casco y del chaleco queda guardado aunque se muera
	var raid_id := Profile.end_raid("muerto")
	var prog := Progression.record({"mode": mode, "result": "muerto", "kills": _kills, "map": map_id})
	Profile.end_batch()
	_report("muerto", 0, raid_id)
	if inventory_screen and is_instance_valid(inventory_screen):
		inventory_screen.close()
		inventory_screen.queue_free()
		inventory_screen = null
		hud.inventory_open = false
	await get_tree().create_timer(2.5).timeout
	match_over.emit({"result": "muerto", "cause": str(info.get("type", "")), "value": 0, "kills": _kills, "time": _t,
		"lost": player.inventory.total_value(), "mode": mode, "map": map_id, "bot_level": bot_level, "progress": prog})
