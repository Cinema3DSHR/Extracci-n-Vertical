class_name ResultScreen
extends Control
## Resumen al terminar una partida: qué pasó, qué ganaste o perdiste (botín, armas, contratos, premio de nivel), la experiencia y el
## nivel de los rivales de la próxima. «JUGAR OTRA» vuelve a salir al toque con el mismo modo y mapa (el ciclo del juego).

signal again
signal go(where: String)          ## "deposito" · "tienda" · "menu"

var result := {}

const MAP_NAME := {"torre": "Torre Alfa", "alfa_full": "Alfa Full", "alfa_full_bake": "Alfa Full · prerender", "abismo": "Abismo Vertical"}

func _ready() -> void:
	theme = UiTheme.make()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UiTheme.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var res := str(result.get("result", ""))
	var win := res == "extraido" or (res == "rapida" and bool(result.get("win", false)))
	var band := ColorRect.new()
	band.color = Color(0.13, 0.5, 0.27) if win else Color(0.62, 0.14, 0.12)
	band.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	band.offset_bottom = 122
	add_child(band)
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 0)
	root.offset_left = 40
	root.offset_right = -40
	root.offset_top = 14
	root.offset_bottom = -16
	root.add_theme_constant_override("separation", 10)
	add_child(root)
	var h := Label.new()
	h.add_theme_font_size_override("font_size", 44)
	h.add_theme_color_override("font_color", Color.WHITE)
	match res:
		"extraido":
			h.text = "EXTRACCIÓN EXITOSA"
		"muerto":
			h.text = "CAÍSTE EN COMBATE"
		"rapida":
			h.text = "PARTIDA RÁPIDA · " + ("GANADA" if win else "PERDIDA")
		_:
			h.text = "PARTIDA ABANDONADA"
	root.add_child(h)
	var sub := Label.new()
	var t := int(result.get("time", 0.0))
	var bits: Array[String] = [str(MAP_NAME.get(str(result.get("map", "torre")), "")), "%d:%02d" % [t / 60, t % 60], "%d bajas" % int(result.get("kills", 0)),
		"rivales nivel %d" % int(result.get("bot_level", 1))]
	if result.has("why"):
		bits.push_front(str(result.why))
	if result.has("where") and str(result.where) != "":
		bits.push_front("salida: " + str(result.where))
	sub.text = " · ".join(bits)
	sub.add_theme_font_size_override("font_size", 18)
	sub.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
	root.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 14)
	root.add_child(gap)
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 24)
	root.add_child(cols)
	cols.add_child(_money_panel(res))
	cols.add_child(_progress_panel())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	root.add_child(row)
	var again_b := _btn("JUGAR OTRA", true)
	again_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	again_b.pressed.connect(func(): again.emit())
	row.add_child(again_b)
	for d in [["DEPÓSITO", "deposito"], ["TIENDA", "tienda"], ["MENÚ", "menu"]]:
		var b := _btn(d[0])
		b.custom_minimum_size.x = 200
		var w: String = d[1]
		b.pressed.connect(func(): go.emit(w))
		row.add_child(b)

func _btn(text: String, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 58)
	b.add_theme_font_size_override("font_size", 24)
	if primary:
		b.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.TEXT, 10, UiTheme.TEXT, 2))
		b.add_theme_stylebox_override("hover", UiTheme.box(Color(0.25, 0.25, 0.28), 10, UiTheme.TEXT, 2))
		b.add_theme_color_override("font_color", Color.WHITE)
		b.add_theme_color_override("font_hover_color", Color.WHITE)
	return b

func _panel(title: String) -> Array:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", UiTheme.box(Color.WHITE, 12, UiTheme.TEXT, 2))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var l := Label.new()
	l.text = title
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", UiTheme.MUTED)
	v.add_child(l)
	return [p, v]

func _line(v: VBoxContainer, left: String, right: String, col := UiTheme.TEXT) -> void:
	var h := HBoxContainer.new()
	var a := Label.new()
	a.text = left
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.add_theme_font_size_override("font_size", 19)
	a.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(a)
	var b := Label.new()
	b.text = right
	b.add_theme_font_size_override("font_size", 21)
	b.add_theme_color_override("font_color", col)
	h.add_child(b)
	v.add_child(h)

func _money_panel(res: String) -> Control:
	var pv := _panel("CRÉDITOS")
	var v: VBoxContainer = pv[1]
	var prog: Dictionary = result.get("progress", {})
	var green := Color(0.1, 0.45, 0.2)
	var total := 0
	if res == "extraido":
		var val := int(result.get("value", 0))
		_line(v, "Botín vendido", "+%d CR" % val, green)
		total += val
		var found: Dictionary = result.get("found", {})
		for wid in found.get("kept", []):
			_line(v, "Al depósito: " + _wname(str(wid)), "nueva")
		if int(found.get("cr", 0)) > 0:
			_line(v, "Armas usadas cobradas (%d)" % (found.get("sold", []) as Array).size(), "+%d CR" % int(found.cr), green)
			total += int(found.cr)
	elif res == "muerto":
		_line(v, "Perdiste lo que llevabas en los contenedores y lo saqueado", "-%d CR" % int(result.get("lost", 0)), Color(0.62, 0.14, 0.12))
		_line(v, "Tus armas equipadas, casco y chaleco quedan en el depósito", "")
	elif res == "rapida":
		_line(v, "Premio de la partida rápida (equipo prestado: no se pierde nada)", "+%d CR" % int(prog.get("cr_quick", 0)), green)
		total += int(prog.get("cr_quick", 0))
	else:
		_line(v, "Lo que llevabas se perdió al abandonar", "")
	if int(prog.get("contract_cr", 0)) > 0:
		_line(v, "Contratos cumplidos", "+%d CR" % int(prog.contract_cr), green)
		total += int(prog.contract_cr)
	if int(prog.get("level_cr", 0)) > 0:
		_line(v, "Premio por subir de nivel", "+%d CR" % int(prog.level_cr), green)
		total += int(prog.level_cr)
	var sep := HSeparator.new()
	v.add_child(sep)
	_line(v, "TOTAL GANADO", "+%d CR" % total, green if total > 0 else UiTheme.TEXT)
	_line(v, "Tenés ahora", "%d CR" % Profile.credits)
	return pv[0]

func _progress_panel() -> Control:
	var pv := _panel("PROGRESO")
	var v: VBoxContainer = pv[1]
	var prog: Dictionary = result.get("progress", {})
	var info := Progression.level_info(Profile.xp)
	var lv := Label.new()
	lv.text = "NIVEL %d   +%d XP" % [int(info.level), int(prog.get("xp", 0))]
	lv.add_theme_font_size_override("font_size", 28)
	v.add_child(lv)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 18)
	bar.show_percentage = false
	bar.max_value = float(info.need)
	bar.value = float(info.into)
	bar.add_theme_stylebox_override("background", UiTheme.box(UiTheme.ACCENT_DIM, 6))
	bar.add_theme_stylebox_override("fill", UiTheme.box(UiTheme.ACCENT, 6))
	v.add_child(bar)
	var xl := Label.new()
	xl.text = "%d / %d XP para el nivel %d" % [int(info.into), int(info.need), int(info.level) + 1]
	xl.add_theme_font_size_override("font_size", 15)
	xl.add_theme_color_override("font_color", UiTheme.MUTED)
	v.add_child(xl)
	for l in prog.get("levels", []):
		var up := Label.new()
		up.text = "▲ ¡SUBISTE AL NIVEL %d! (+%d CR)" % [int(l), Progression.level_reward(int(l))]
		up.add_theme_color_override("font_color", Color(0.1, 0.45, 0.2))
		up.add_theme_font_size_override("font_size", 20)
		v.add_child(up)
	var ch := Label.new()
	ch.text = "CONTRATOS DE HOY"
	ch.add_theme_font_size_override("font_size", 16)
	ch.add_theme_color_override("font_color", UiTheme.MUTED)
	v.add_child(ch)
	for c in Progression.contracts():
		_line(v, ("✔ " if bool(c.done) else "• ") + Progression.contract_text(c), ("%d/%d" % [int(c.prog), int(c.goal)]) if not bool(c.done) else "+%d CR" % int(c.cr),
			Color(0.1, 0.45, 0.2) if bool(c.done) else UiTheme.TEXT)
	var nb := Label.new()
	nb.text = "Próxima partida: rivales de nivel %d (según tu nivel y cómo venís jugando)" % Progression.bot_level()
	nb.add_theme_font_size_override("font_size", 15)
	nb.add_theme_color_override("font_color", UiTheme.MUTED)
	nb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(nb)
	return pv[0]

static func _wname(id: String) -> String:
	return str(Firearm.all_stats().get(id, {}).get("name", id))
