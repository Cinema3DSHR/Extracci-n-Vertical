extends Node
## Pantalla principal. Desde el 22/12/2026 el ÚNICO mapa es el laboratorio LAB-02 (punto de partida del juego): se borraron C90 y la Hacienda.
## Argumentos (pruebas y capturas): --laboratorio (entra directo al laboratorio) · --baja / --media / --alta (fuerza ese preset de calidad)

var partida: Node3D
var anim_lab: Node3D
var menu: Control
var stage: Node3D                 ## (sin uso: la portada ya no dibuja la Torre; queda por compatibilidad con _free_stage)
var ui: CanvasLayer

func _ready() -> void:
	_smooth_motion()
	_borrar_paquetes_viejos()
	Profile.recover_raid()                       # ¿quedó una partida abierta de la vez anterior? (se perdió lo que se llevaba)
	ui = CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	var args := OS.get_cmdline_user_args()
	for lv in ["baja", "media", "alta"]:
		if "--" + lv in args:
			Settings.preset(["baja", "media", "alta"].find(lv))
	if "--laboratorio" in args or "--c90" in args:
		start_partida()
		return
	show_menu()

## Paquetes de mapas que ya no existen (el cargador de la APK monta todo .pck que encuentre y nunca borra): se borran del teléfono para
## liberar lugar (C90 ≈ 338 MB, Hacienda ≈ 295 MB, Alfa Full). Si están montados en esta sesión, el espacio se libera al cerrar el juego.
const PAQUETES_VIEJOS := ["c90_prerender", "hacienda_prerender", "mapa_alfa_full", "alfa_full_prerender"]
func _borrar_paquetes_viejos() -> void:
	var dir := DirAccess.open("user://content")
	if dir == null:
		return
	var inst = JSON.parse_string(FileAccess.get_file_as_string("user://content/instalado.json")) if FileAccess.file_exists("user://content/instalado.json") else null
	var cambio := false
	for f in dir.get_files():
		for n in PAQUETES_VIEJOS:
			if f == n + ".pck" or f.begins_with(n + ".pck.") or f.begins_with(n + ".seg") or f == n + ".ver":   # paquete y partes a medio bajar
				dir.remove(f)
		if f.ends_with(".pck") and inst is Dictionary and inst.has(f.get_basename()) and f.get_basename() in PAQUETES_VIEJOS:
			inst.erase(f.get_basename())
			cambio = true
	if cambio:
		var fl := FileAccess.open("user://content/instalado.json", FileAccess.WRITE)
		if fl:
			fl.store_string(JSON.stringify(inst))

func show_menu(notice := "") -> void:
	if menu:
		menu.queue_free()
	menu = Control.new()
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE          # el fondo 3D de la portada recibe el arrastre (girar y acercar)
	menu.theme = UiTheme.make()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(menu)
	var fondo := ColorRect.new()
	fondo.color = Color(0.93, 0.93, 0.91)
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(fondo)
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
	v.add_child(_mk("JUGAR · LABORATORIO LAB-02", start_partida, "accent", Vector2(380, 50), 20))
	v.add_child(_mk("PARTIDAS EN LÍNEA · próximamente", func(): show_menu("Las partidas en línea vuelven más adelante, en el laboratorio."), "", Vector2(380, 38), 15, false))
	v.add_child(_mk("LABORATORIO DE ANIMACIONES", start_anim_lab, "", Vector2(380, 34), 14))
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	v.add_child(row2)
	row2.add_child(_mk("DEPÓSITO / EQUIPO", _loadout, "", Vector2(186, 46), 16))
	row2.add_child(_mk("TIENDA  ★ OFERTAS", _market, "accent", Vector2(186, 46), 17))
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	v.add_child(g)
	for d in [["ARMERÍA", _armory], ["RANKING", _ranking], ["CUENTA", _account],
			["ESP. · " + Specialty.name_of(Profile.specialty).to_upper(), _cycle_spec], ["AJUSTES", _settings], ["SALIR", func(): get_tree().quit()]]:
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

func _account() -> void:
	_free_stage()
	var a := AccountScreen.new()
	ui.add_child(a)
	a.closed.connect(func():
		a.queue_free()
		show_menu())

func _free_stage() -> void:
	if stage:
		stage.queue_free()
		stage = null

func start_partida() -> void:      ## laboratorio LAB-02
	_free_stage()
	if menu:
		menu.queue_free()
		menu = null
	if partida:
		partida.queue_free()
	partida = load("res://systems/core/c90_game.gd").new()
	partida.map_script = load("res://systems/map/laboratorio_map.gd")
	partida.map_estilo = "laboratorio"
	add_child(partida)
	partida.match_over.connect(func(_r: Dictionary):
		get_tree().paused = false
		Engine.time_scale = 1.0
		Sfx.stop_ambient()
		partida.queue_free()
		partida = null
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
