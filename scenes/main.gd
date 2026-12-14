extends Node
## Pantalla principal: JUGAR (Torre Alfa), CONFIGURACIÓN, ANALIZAR RENDIMIENTO, SALIR; y el resumen al terminar.
## Argumentos (para pruebas y capturas): -- --play  (entra directo a la partida) · --probe [--quick] (corre el captador y sale) · --practica (modo práctica)
## · --baja / --media / --alta (fuerza ese preset de calidad)

var game: Game
var practice: PracticeGame
var c90: Node3D
var anim_lab: Node3D
var campaign: CampaignGame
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

func show_menu(notice := "") -> void:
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
	# columna izquierda: título, nivel y créditos, y los botones (todo entra en 720 px de alto)
	var shade := ColorRect.new()
	shade.color = Color(1, 1, 1, 0.86)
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
	v.position = Vector2(40, 22)
	v.custom_minimum_size = Vector2(380, 0)
	v.add_theme_constant_override("separation", 7)
	menu.add_child(v)
	var t := Label.new()
	t.text = "EXTRACCIÓN\nVERTICAL"
	t.add_theme_font_size_override("font_size", 46)
	t.add_theme_constant_override("line_spacing", -12)
	t.add_theme_color_override("font_color", UiTheme.TEXT)
	v.add_child(t)
	v.add_child(_player_strip())
	var kit := Progression.emergency_kit()                     # contra la bancarrota: nunca quedás sin poder salir
	var notes: Array[String] = []
	if notice != "":
		notes.append(notice)
	if kit != "":
		notes.append(kit)
	if not Profile.recovered.is_empty():
		notes.append("La partida anterior se interrumpió (el juego se cerró o se cortó): se perdió lo que llevabas, como si hubieras abandonado.")
		Online.report_interrupted(Profile.recovered)
		Profile.recovered = {}
	if not notes.is_empty():
		var rc := Label.new()
		rc.text = "\n".join(notes)
		rc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rc.custom_minimum_size = Vector2(380, 0)
		rc.add_theme_font_size_override("font_size", 14)
		rc.add_theme_color_override("font_color", Color(0.7, 0.12, 0.1) if kit == "" else Color(0.1, 0.45, 0.2))
		v.add_child(rc)
	_online_lbl = Label.new()
	_online_lbl.add_theme_font_size_override("font_size", 14)
	_online_lbl.add_theme_color_override("font_color", Color(0.1, 0.45, 0.2))
	_online_lbl.text = _online_text()
	v.add_child(_online_lbl)
	_refresh_online_label()
	v.add_child(_mk("BUSCAR PARTIDA · EXTRACCIÓN", _search, "primary", Vector2(380, 50), 22))
	v.add_child(_mk("PARTIDA RÁPIDA · 5 min · sin riesgo", func(): start_game(["torre", "abismo"][randi() % 2], {}, "rapida"), "", Vector2(380, 42), 17))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	row.add_child(_mk("SIN RED · Torre", func(): _go_raid("torre"), "", Vector2(122, 38), 13))
	row.add_child(_mk("ALFA FULL", func(): _go_raid("alfa_full_bake"), "accent", Vector2(122, 38), 14))
	row.add_child(_mk("SIN RED · Abismo", func(): _go_raid("abismo"), "", Vector2(122, 38), 13))
	v.add_child(_mk("C90 · CQB CENITAL (mapa de prueba)", start_c90, "accent", Vector2(380, 38), 15))
	v.add_child(_mk("LABORATORIO DE ANIMACIONES", start_anim_lab, "", Vector2(380, 34), 14))
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	v.add_child(row2)
	row2.add_child(_mk("DEPÓSITO / EQUIPO", _loadout, "", Vector2(186, 46), 16))
	row2.add_child(_mk("TIENDA  ★ OFERTAS", _market, "accent", Vector2(186, 46), 17))
	v.add_child(_mk("HISTORIA · capítulo 1 jugable · 3 gratis", _story, "", Vector2(380, 36), 15))
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	v.add_child(g)
	for d in [["ARMERÍA", _armory], ["RANKING", _ranking], ["CUENTA", _account], ["PRÁCTICA", start_practice],
			["ESP. · " + Specialty.name_of(Profile.specialty).to_upper(), _cycle_spec], ["AJUSTES", _settings], ["RENDIMIENTO", _probe], ["SALIR", func(): get_tree().quit()]]:
		g.add_child(_mk(d[0], d[1], "", Vector2(122, 34), 13))
	menu.add_child(_contracts_card())
	var credits := Label.new()
	credits.text = "Animaciones: Mixamo · Personajes y armas: Operación Nexus · Anatomía: BodyParts3D (DBCLS, CC BY 4.0) · Modelos: bibliotecas libres de Sweet Home 3D"
	credits.add_theme_font_size_override("font_size", 11)
	credits.add_theme_color_override("font_color", UiTheme.MUTED)
	credits.anchor_left = 0.37
	credits.anchor_top = 1.0
	credits.anchor_bottom = 1.0
	credits.offset_top = -20
	credits.offset_left = 8
	menu.add_child(credits)

func _mk(text: String, cb: Callable, style := "", size := Vector2(380, 46), fs := 22, enabled := true) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = size
	b.clip_text = true
	b.add_theme_font_size_override("font_size", fs)
	b.disabled = not enabled
	var sb := func(c: Color, bc: Color) -> StyleBoxFlat:
		var x := UiTheme.box(c, 10, bc, 2)
		x.content_margin_left = 12
		x.content_margin_right = 8
		x.content_margin_top = 4
		x.content_margin_bottom = 4
		return x
	b.add_theme_stylebox_override("normal", sb.call(UiTheme.PANEL_HI, UiTheme.TEXT))
	b.add_theme_stylebox_override("hover", sb.call(Color(0.93, 0.93, 0.92), UiTheme.TEXT))
	b.add_theme_stylebox_override("pressed", sb.call(UiTheme.ACCENT_DIM, UiTheme.TEXT))
	b.add_theme_stylebox_override("disabled", sb.call(Color(0.9, 0.9, 0.9), UiTheme.MUTED))
	if style == "primary" or style == "accent":
		var c := UiTheme.TEXT if style == "primary" else Color(0.85, 0.55, 0.08)
		b.add_theme_stylebox_override("normal", sb.call(c, UiTheme.TEXT))
		b.add_theme_stylebox_override("hover", sb.call(c.lightened(0.15), UiTheme.TEXT))
		b.add_theme_color_override("font_color", Color.WHITE)
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.pressed.connect(cb)
	return b

## Nivel, barra de experiencia y créditos (siempre a la vista: es lo que se persigue).
func _player_strip() -> Control:
	var info := Progression.level_info(Profile.xp)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	var h := HBoxContainer.new()
	v.add_child(h)
	var l := Label.new()
	l.text = "NIVEL %d" % int(info.level)
	l.add_theme_font_size_override("font_size", 20)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var c := Label.new()
	c.text = "%d CR" % Profile.credits
	c.add_theme_font_size_override("font_size", 22)
	h.add_child(c)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(380, 10)
	bar.show_percentage = false
	bar.max_value = float(info.need)
	bar.value = float(info.into)
	bar.add_theme_stylebox_override("background", UiTheme.box(UiTheme.ACCENT_DIM, 4))
	bar.add_theme_stylebox_override("fill", UiTheme.box(UiTheme.ACCENT, 4))
	v.add_child(bar)
	var x := Label.new()
	x.text = "%d / %d XP · rivales nivel %d" % [int(info.into), int(info.need), Progression.bot_level()]
	x.add_theme_font_size_override("font_size", 13)
	x.add_theme_color_override("font_color", UiTheme.MUTED)
	v.add_child(x)
	return v

## Tarjeta de contratos del día (arriba a la derecha, sobre la torre): el motivo para jugar una partida más.
func _contracts_card() -> Control:
	var p := PanelContainer.new()
	p.anchor_left = 1.0
	p.anchor_right = 1.0
	p.offset_left = -430
	p.offset_right = -18
	p.offset_top = 18
	p.add_theme_stylebox_override("panel", UiTheme.box(Color(1, 1, 1, 0.9), 12, UiTheme.TEXT, 2))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var h := Label.new()
	h.text = "CONTRATOS DE HOY · nuevos en " + Progression.time_left_text()
	h.add_theme_font_size_override("font_size", 14)
	h.add_theme_color_override("font_color", UiTheme.MUTED)
	v.add_child(h)
	for c in Progression.contracts():
		var row := HBoxContainer.new()
		v.add_child(row)
		var a := Label.new()
		a.text = ("✔ " if bool(c.done) else "") + Progression.contract_text(c)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		a.add_theme_font_size_override("font_size", 15)
		a.add_theme_color_override("font_color", Color(0.1, 0.45, 0.2) if bool(c.done) else UiTheme.TEXT)
		row.add_child(a)
		var r := Label.new()
		r.text = ("%d/%d · " % [int(c.prog), int(c.goal)] if not bool(c.done) else "") + "+%d CR" % int(c.cr)
		r.add_theme_font_size_override("font_size", 15)
		r.add_theme_color_override("font_color", Color(0.1, 0.45, 0.2))
		row.add_child(r)
	return p

## Antes de salir a una extracción: si los contenedores están vacíos se sale sólo con el cargador puesto. Se avisa y se ofrece cargar.
func _go_raid(map: String, info := {}) -> void:
	if not Profile.carry_empty():
		start_game(map, info)
		return
	var dim := ColorRect.new()                                 # tapa el menú de atrás mientras se decide
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(dim)
	var dlg := PanelContainer.new()
	dlg.theme = UiTheme.make()
	dlg.set_anchors_preset(Control.PRESET_CENTER)
	dlg.add_theme_stylebox_override("panel", UiTheme.box(Color.WHITE, 14, UiTheme.TEXT, 3))
	ui.add_child(dlg)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	dlg.add_child(v)
	var l := Label.new()
	l.text = "Tu chaleco, cinturón y mochila están vacíos.\nSalís sólo con el cargador puesto: sin munición de repuesto ni curas."
	l.add_theme_font_size_override("font_size", 20)
	v.add_child(l)
	var close := func():
		dim.queue_free()
		dlg.queue_free()
	v.add_child(_mk("CARGAR AUTOMÁTICO Y SALIR", func():
		close.call()
		Profile.auto_fill()
		start_game(map, info), "primary", Vector2(560, 48), 20))
	v.add_child(_mk("SALIR ASÍ (sólo arriesgo lo que encuentre)", func():
		close.call()
		start_game(map, info), "", Vector2(560, 44), 18))
	v.add_child(_mk("IR AL DEPÓSITO", func():
		close.call()
		_loadout(), "", Vector2(560, 44), 18))
	dlg.position = (get_viewport().get_visible_rect().size - Vector2(600, 260)) * 0.5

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
		_go_raid(str(info.map), info))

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

func start_game(map := "torre", info := {}, mode := "extraccion") -> void:
	_free_stage()
	if menu:
		menu.queue_free()
		menu = null
	if game:
		game.queue_free()
	game = Game.new()
	game.map_id = map
	game.mode = mode
	game.match_info = info if mode != "rapida" else {}
	add_child(game)
	game.match_over.connect(func(r: Dictionary):
		get_tree().paused = false
		Engine.time_scale = 1.0
		Sfx.stop_ambient()
		game.queue_free()
		game = null
		if r.has("progress"):
			show_result(r, map, info, mode)
		else:
			show_menu())

## Resumen de la partida con JUGAR OTRA (mismo modo y mapa; la extracción en línea vuelve a buscar sala).
func show_result(r: Dictionary, map: String, info: Dictionary, mode: String) -> void:
	_free_stage()
	if menu:
		menu.queue_free()
		menu = null
	var rs := ResultScreen.new()
	rs.result = r
	ui.add_child(rs)
	rs.again.connect(func():
		rs.queue_free()
		if mode == "rapida":
			start_game(["torre", "abismo"][randi() % 2], {}, "rapida")
		elif not info.is_empty():
			_search()
		else:
			_go_raid(map))
	rs.go.connect(func(w: String):
		rs.queue_free()
		if w == "deposito":
			_loadout()
		elif w == "tienda":
			_market()
		else:
			show_menu())

func _story() -> void:
	_free_stage()
	var c := CampaignScreen.new()
	ui.add_child(c)
	c.closed.connect(func():
		c.queue_free()
		show_menu())
	c.play.connect(func(_n: int, dif: String):
		c.queue_free()
		start_campaign(dif))

## HISTORIA capítulo 1: la mira del francotirador (CampaignGame). Al terminar: REINTENTAR o volver a la lista de capítulos.
func start_campaign(difficulty := "normal") -> void:
	_free_stage()
	if menu:
		menu.queue_free()
		menu = null
	if campaign:
		campaign.queue_free()
	campaign = CampaignGame.new()
	campaign.difficulty = difficulty
	add_child(campaign)
	campaign.match_over.connect(func(r: Dictionary):
		get_tree().paused = false
		Engine.time_scale = 1.0
		Sfx.stop_ambient()
		campaign.queue_free()
		campaign = null
		if r.get("again", false):
			start_campaign(difficulty)
		else:
			_story())

func start_c90() -> void:
	_free_stage()
	if menu:
		menu.queue_free()
		menu = null
	if c90:
		c90.queue_free()
	c90 = load("res://systems/core/c90_game.gd").new()
	add_child(c90)
	c90.match_over.connect(func(_r: Dictionary):
		get_tree().paused = false
		Engine.time_scale = 1.0
		Sfx.stop_ambient()
		c90.queue_free()
		c90 = null
		show_menu())

func start_anim_lab() -> void:
	_free_stage()
	if menu:
		menu.queue_free()
		menu = null
	if anim_lab:
		anim_lab.queue_free()
	anim_lab = load("res://systems/core/anim_lab.gd").new()
	add_child(anim_lab)
	anim_lab.match_over.connect(func(_r: Dictionary):
		anim_lab.queue_free()
		anim_lab = null
		show_menu())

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
