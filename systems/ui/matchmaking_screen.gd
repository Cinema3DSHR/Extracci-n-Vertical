class_name MatchmakingScreen
extends Control
## BUSCAR PARTIDA: elegís el modo y el servidor te mete en una sala de 10 (la más llena que tenga lugar, en un mapa al azar, o crea una).
## Para el jugador es una búsqueda normal; la sala se completa con la IA si hace falta (ver OperatorBots).

signal closed
signal found(info: Dictionary)

var _box: VBoxContainer
var _status: Label
var _searching := false

func _ready() -> void:
	theme = UiTheme.make()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UiTheme.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_box = VBoxContainer.new()
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
	_box.add_theme_constant_override("separation", 10)
	add_child(_box)
	var top := HBoxContainer.new()
	_box.add_child(top)
	var t := Label.new()
	t.text = "BUSCAR PARTIDA"
	t.add_theme_font_size_override("font_size", 36)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(t)
	var back := Button.new()
	back.text = "VOLVER"
	back.custom_minimum_size = Vector2(140, 0)
	back.pressed.connect(func(): if not _searching: closed.emit())
	top.add_child(back)
	var n := Label.new()
	n.text = ("● En línea: %d jugadores" % Online.online_count) if bool(Online.server_cfg.get("show_count", false)) else "● Conectado · rivales de nivel %d" % BotLevel.current()
	n.add_theme_color_override("font_color", Color(0.1, 0.45, 0.2))
	_box.add_child(n)
	var modes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/modes.json"))
	var sc := SafeScroll.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_box.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	sc.add_child(list)
	for k in modes:
		if str(k).begins_with("_"):
			continue
		var m: Dictionary = modes[k]
		var b := Button.new()
		b.text = "%s\\n%s%s" % [str(m.name), str(m.desc), "" if bool(m.enabled) else "  ·  PRÓXIMAMENTE"]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 86)
		b.add_theme_font_size_override("font_size", 20)
		b.disabled = not bool(m.enabled)
		var mode: String = k
		b.pressed.connect(func(): _search(mode))
		list.add_child(b)
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 20)
	_box.add_child(_status)

func _search(mode: String) -> void:
	if _searching:
		return
	_searching = true
	_status.text = "Buscando partida…"
	var t0 := Time.get_ticks_msec()
	var info: Dictionary = await Online.find_match(mode)
	# una búsqueda siempre dura unos segundos (también se aprovecha para armar el mapa)
	var wait := maxf(2.2 - float(Time.get_ticks_msec() - t0) / 1000.0, 0.0) + randf_range(0.0, 1.8)
	await get_tree().create_timer(wait).timeout
	if info.is_empty():
		_status.text = "No se encontró partida (sin conexión). Probá de nuevo."
		_searching = false
		return
	_status.text = "Partida encontrada. Entrando…"
	await get_tree().create_timer(0.6).timeout
	found.emit(info)
