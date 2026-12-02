extends Node
## Pantalla principal: JUGAR (Torre Alfa), CONFIGURACIÓN, ANALIZAR RENDIMIENTO, SALIR; y el resumen al terminar.
## Argumentos (para pruebas y capturas): -- --play  (entra directo a la partida) · --probe [--quick] (corre el captador y sale) · --practica (modo práctica)
## · --baja / --media / --alta (fuerza ese preset de calidad)

var game: Game
var practice: PracticeGame
var menu: Control
var stage: Node3D                 ## fondo 3D del menú (la Torre dibujada en línea y el operador)
var ui: CanvasLayer

func _ready() -> void:
	_smooth_motion()
	Profile.recover_raid()                       # ¿quedó una partida abierta de la vez anterior? (se perdió lo que se llevaba)
	ui = CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	var args := OS.get_cmdline_user_args()
	for lv in ["baja", "media", "alta"]:
		if "--" + lv in args:
			Settings.preset(["baja", "media", "alta"].find(lv))
	if "--practica" in args:
		start_practice()
		return
	if "--play" in args or "--probe" in args:
		start_game()
		if "--probe" in args:
			await get_tree().create_timer(1.0).timeout
			game.probe.quick = "--quick" in args
			await game.probe.run()
			print(game.probe.report_text)
			get_tree().quit()
		return
	show_menu()

func show_menu(result := {}) -> void:
	if menu:
		menu.queue_free()
	menu = Control.new()
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE          # el fondo 3D de la portada recibe el arrastre (girar y acercar)
	menu.theme = UiTheme.make()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(menu)
	if stage == null:
		stage = MenuTower.new()
		add_child(stage)
	# columna izquierda: título y botones
	var shade := ColorRect.new()
	shade.color = Color(1, 1, 1, 0.82)
	shade.anchor_right = 0.36
	shade.anchor_bottom = 1.0
	menu.add_child(shade)
	var stripe := ColorRect.new()
	stripe.color = UiTheme.ACCENT
	stripe.anchor_left = 0.36
	stripe.anchor_right = 0.36
	stripe.anchor_bottom = 1.0
	stripe.offset_right = 4
	menu.add_child(stripe)
	var v := VBoxContainer.new()
	v.position = Vector2(56, 44)
	v.custom_minimum_size = Vector2(400, 0)
	v.add_theme_constant_override("separation", 12)
	menu.add_child(v)
	var t := Label.new()
	t.text = "EXTRACCIÓN\nVERTICAL"
	t.add_theme_font_size_override("font_size", 64)
	t.add_theme_color_override("font_color", UiTheme.TEXT)
	v.add_child(t)
	var s := Label.new()
	s.text = "EXPLORA · SAQUEA · SOBREVIVE · EXTRAE"
	s.add_theme_font_size_override("font_size", 17)
	s.add_theme_color_override("font_color", UiTheme.MUTED)
	v.add_child(s)
	if not result.is_empty():
		var r := Label.new()
		match str(result.get("result", "")):
			"extraido":
				r.text = "EXTRACCIÓN EXITOSA (%s)\nBotín: $%d · Bajas: %d · Tiempo: %d s" % [result.get("where", ""), result.value, result.kills, int(result.time)]
				r.add_theme_color_override("font_color", Color(0.1, 0.45, 0.2))
			"muerto":
				r.text = "CAÍSTE EN LA TORRE\nBotín perdido: $%d · Bajas: %d" % [result.get("lost", 0), result.kills]
				r.add_theme_color_override("font_color", Color(0.7, 0.12, 0.1))
			_:
				r.text = ""
		r.add_theme_font_size_override("font_size", 20)
		v.add_child(r)
	if not Profile.recovered.is_empty():
		var rc := Label.new()
		rc.text = "La partida anterior se interrumpió (el juego se cerró o se cortó).\nSe perdió lo que llevabas, como si hubieras abandonado."
		rc.add_theme_font_size_override("font_size", 16)
		rc.add_theme_color_override("font_color", Color(0.7, 0.12, 0.1))
		v.add_child(rc)
		Online.report_interrupted(Profile.recovered)
		Profile.recovered = {}
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	v.add_child(gap)
	_online_lbl = Label.new()
	_online_lbl.add_theme_font_size_override("font_size", 16)
	_online_lbl.add_theme_color_override("font_color", Color(0.1, 0.45, 0.2))
	_online_lbl.text = _online_text()
	v.add_child(_online_lbl)
	_refresh_online_label()
	var mk := func(text: String, cb: Callable, primary := false, size := Vector2(380, 46), fs := 24, enabled := true) -> Button:
		var b := Button.new()
		b.text = text
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = size
		b.add_theme_font_size_override("font_size", fs)
		b.disabled = not enabled
		if primary:
			b.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.TEXT, 10, UiTheme.TEXT, 2))
			b.add_theme_color_override("font_color", Color.WHITE)
			b.add_theme_color_override("font_hover_color", Color.WHITE)
			b.add_theme_stylebox_override("hover", UiTheme.box(Color(0.25, 0.25, 0.28), 10, UiTheme.TEXT, 2))
		b.pressed.connect(cb)
		return b
	v.add_child(mk.call("BUSCAR PARTIDA", _search, true))
	v.add_child(mk.call("SIN CONEXIÓN · Torre Alfa", func(): start_game("torre"), false, Vector2(380, 38), 19))
	v.add_child(mk.call("SIN CONEXIÓN · Abismo Vertical", func(): start_game("abismo"), false, Vector2(380, 38), 19))
	v.add_child(mk.call("DEPÓSITO Y EQUIPO", _loadout, false, Vector2(380, 42), 21))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 6)
	v.add_child(g)
	for d in [["ARMERÍA", _armory], ["MERCADO", _market], ["RANKING", _ranking], ["CUENTA", _account], ["MODO PRÁCTICA", start_practice],
			["ESPECIALIDAD · " + Specialty.name_of(Profile.specialty), _cycle_spec], ["CONFIGURACIÓN", _settings], ["ANALIZAR RENDIMIENTO", _probe]]:
		g.add_child(mk.call(d[0], d[1], false, Vector2(186, 38), 15))
	var story: Button = mk.call("HISTORIA · próximamente", func(): pass, false, Vector2(186, 38), 15, false)
	g.add_child(story)
	g.add_child(mk.call("SALIR", func(): get_tree().quit(), false, Vector2(186, 38), 15))
	var credits := Label.new()
	credits.text = "Animaciones: Mixamo · Personajes y armas: Operación Nexus · Anatomía: BodyParts3D (DBCLS, CC BY 4.0) · Modelos: bibliotecas libres de Sweet Home 3D"
	credits.add_theme_font_size_override("font_size", 12)
	credits.add_theme_color_override("font_color", UiTheme.MUTED)
	credits.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	credits.position = Vector2(20, 696)
	menu.add_child(credits)

var _online_lbl: Label

func _online_text() -> String:
	if Online.signed:
		if bool(Online.server_cfg.get("show_count", false)):
			return "● EN LÍNEA: %d jugadores · %s" % [Online.online_count, Online.player_name]
		return "● EN LÍNEA · %s · ID %d" % [Online.player_name, Online.player_no]
	return "○ Sin cuenta: creá una en CUENTA para jugar en línea"

func _refresh_online_label() -> void:
	if not Online.available():
		return
	if not Online.signed:
		await Online.restore()
	if Online.signed and bool(Online.server_cfg.get("show_count", false)):
		await Online.refresh_count()
	if _online_lbl and is_instance_valid(_online_lbl):
		_online_lbl.text = _online_text()

## BUSCAR PARTIDA: pide cuenta si falta; si no, elige el modo y busca sala.
func _search() -> void:
	_free_stage()
	if not Online.signed:
		_account(true)
		return
	var m := MatchmakingScreen.new()
	ui.add_child(m)
	m.closed.connect(func():
		m.queue_free()
		show_menu())
	m.found.connect(func(info: Dictionary):
		m.queue_free()
		start_game(str(info.map), info))

func _account(then_search := false) -> void:
	_free_stage()
	var a := AccountScreen.new()
	ui.add_child(a)
	a.closed.connect(func():
		a.queue_free()
		if then_search and Online.signed:
			_search()
		else:
			show_menu())

func _free_stage() -> void:
	if stage:
		stage.queue_free()
		stage = null

func start_game(map := "torre", info := {}) -> void:
	_free_stage()
	if menu:
		menu.queue_free()
		menu = null
	if game:
		game.queue_free()
	game = Game.new()
	game.map_id = map
	game.match_info = info
	add_child(game)
	game.match_over.connect(func(r: Dictionary):
		get_tree().paused = false
		Engine.time_scale = 1.0
		Sfx.stop_ambient()
		game.queue_free()
		game = null
		show_menu(r))

func start_practice() -> void:
	_free_stage()
	if menu:
		menu.queue_free()
		menu = null
	if practice:
		practice.queue_free()
	practice = PracticeGame.new()
	add_child(practice)
	practice.match_over.connect(func(_r: Dictionary):
		get_tree().paused = false
		Engine.time_scale = 1.0
		Sfx.stop_ambient()
		practice.queue_free()
		practice = null
		show_menu())

## Movimiento parejo: la física corre a 120 Hz (90 si la pantalla es de 90 Hz) y se apaga la interpolación de la física. La interpolación
## se confundía con todo lo que se mueve cuadro a cuadro (esqueleto, brazos con IK, arma, mira): el arma y las animaciones «vibraban».
## Con más pasos de física por cuadro no hace falta interpolar.
func _smooth_motion() -> void:
	var hz := DisplayServer.screen_get_refresh_rate()
	var ticks := 120
	if hz > 70.0 and hz < 100.0:
		ticks = 90
	Engine.physics_ticks_per_second = ticks
	Engine.max_physics_steps_per_frame = 8
	get_tree().root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func _cycle_spec() -> void:
	var i := Specialty.ORDER.find(Profile.specialty)
	Profile.specialty = Specialty.ORDER[(i + 1) % Specialty.ORDER.size()]
	Profile.save()
	show_menu()

func _armory() -> void:
	_free_stage()
	var a := Armory.new()
	ui.add_child(a)
	a.closed.connect(func():
		a.queue_free()
		show_menu())

func _loadout() -> void:
	_free_stage()
	var m := StashScreen.new()
	ui.add_child(m)
	m.closed.connect(func():
		m.queue_free()
		show_menu())

func _ranking() -> void:
	_free_stage()
	var r := RankingScreen.new()
	ui.add_child(r)
	r.closed.connect(func():
		r.queue_free()
		show_menu())

func _market() -> void:
	_free_stage()
	var m := Market.new()
	ui.add_child(m)
	m.closed.connect(func():
		m.queue_free()
		show_menu())

func _settings() -> void:
	var sm := SettingsMenu.new()
	ui.add_child(sm)
	sm.closed.connect(sm.queue_free)
	sm.probe_requested.connect(func():
		sm.queue_free()
		_probe())

func _probe() -> void:
	start_game()
	await get_tree().create_timer(1.0).timeout
	game.run_probe()
