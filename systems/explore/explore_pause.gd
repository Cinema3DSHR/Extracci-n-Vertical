class_name ExplorePause
extends Control
## Pausa y configuración del modo explorable (1.ª y 3.ª persona): continuar, reiniciar, salir; ajustes de mira, cámara, gráficos
## (resolución 3D, líneas, distancia de dibujo, FPS en pantalla), controles táctiles y audio; y el registro de rendimiento.

signal resume
signal restart
signal exit_game
signal record_perf

var report_label: Label
var menu_mode := false               ## abierto desde el menú principal: sólo ajustes y volver
var _panel: PanelContainer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	size = get_viewport_rect().size
	get_viewport().size_changed.connect(func(): size = get_viewport_rect().size)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.93, 0.94, 0.96, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var root := HBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 30
	root.offset_right = -30
	root.offset_top = 20
	root.offset_bottom = -20
	root.add_theme_constant_override("separation", 30)
	add_child(root)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(330, 0)
	left.add_theme_constant_override("separation", 12)
	root.add_child(left)
	var title := Label.new()
	title.text = "PAUSA"
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Color(0.08, 0.08, 0.1))
	left.add_child(title)
	var items := [["CONTINUAR", func(): resume.emit()], ["REINICIAR", func(): restart.emit()], ["REGISTRAR RENDIMIENTO (20 s)", func(): record_perf.emit()],
		["GRÁFICOS: BAJA", func(): _preset(0)], ["GRÁFICOS: MEDIA", func(): _preset(1)], ["GRÁFICOS: ALTA", func(): _preset(2)], ["SALIR AL MENÚ", func(): exit_game.emit()]]
	if menu_mode:
		title.text = "CONFIGURACIÓN"
		items = [["VOLVER", func(): resume.emit()], ["GRÁFICOS: BAJA", func(): _preset(0)], ["GRÁFICOS: MEDIA", func(): _preset(1)], ["GRÁFICOS: ALTA", func(): _preset(2)]]
	for it in items:
		var b := Button.new()
		b.text = it[0]
		b.custom_minimum_size = Vector2(0, 54)
		b.add_theme_font_size_override("font_size", 19)
		b.pressed.connect(it[1])
		left.add_child(b)
	report_label = Label.new()
	report_label.add_theme_font_size_override("font_size", 14)
	report_label.add_theme_color_override("font_color", Color(0.08, 0.08, 0.1))
	report_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	report_label.custom_minimum_size = Vector2(330, 0)
	left.add_child(report_label)
	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(sc)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	sc.add_child(box)
	_section(box, "MIRA Y CÁMARA")
	_slider(box, "Sensibilidad de la mira", "sens", 0.3, 2.5, 0.05)
	_slider(box, "Campo de visión (primera persona)", "fov", 60.0, 100.0, 1.0)
	_check(box, "Invertir eje vertical", "invert_y")
	_check(box, "Empezar en tercera persona", "third")
	_section(box, "GRÁFICOS")
	_slider(box, "Resolución 3D (bajar mejora los FPS)", "scale", 0.4, 1.0, 0.05)
	_slider(box, "Distancia de dibujo (m)", "far", 25.0, 120.0, 5.0)
	_check(box, "Contornos y líneas dibujadas", "lines")
	_check(box, "Mostrar FPS", "fps")
	_section(box, "CONTROLES TÁCTILES")
	_slider(box, "Tamaño de los botones", "ui_scale", 0.6, 1.5, 0.05)
	_slider(box, "Opacidad de los botones", "ui_alpha", 0.15, 0.9, 0.05)
	_section(box, "AUDIO")
	_slider(box, "Volumen general", "vol", 0.0, 1.0, 0.05)

func _section(box: Node, t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color(0.25, 0.35, 0.55))
	box.add_child(l)

func _slider(box: Node, txt: String, key: String, lo: float, hi: float, step: float) -> void:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = txt
	l.custom_minimum_size = Vector2(340, 0)
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_color", Color(0.08, 0.08, 0.1))
	h.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(ExploreConfig.get_v(key))
	s.custom_minimum_size = Vector2(300, 34)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := Label.new()
	v.custom_minimum_size = Vector2(70, 0)
	v.text = "%.2f" % s.value
	v.add_theme_color_override("font_color", Color(0.08, 0.08, 0.1))
	s.value_changed.connect(func(x: float):
		ExploreConfig.d[key] = x
		v.text = "%.2f" % x
		_apply())
	h.add_child(s)
	h.add_child(v)
	box.add_child(h)
	_sliders[key] = s

func _check(box: Node, txt: String, key: String) -> void:
	var c := CheckButton.new()
	c.text = txt
	c.button_pressed = bool(ExploreConfig.get_v(key))
	c.add_theme_font_size_override("font_size", 17)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		c.add_theme_color_override(k, Color(0.08, 0.08, 0.1))
	c.toggled.connect(func(on: bool):
		ExploreConfig.d[key] = on
		_apply())
	box.add_child(c)
	_checks[key] = c

var _sliders := {}
var _checks := {}

func _apply() -> void:
	ExploreConfig.apply(get_viewport())
	ExploreConfig.save_cfg()
	get_tree().call_group("explore_hud", "_layout")

func _preset(i: int) -> void:
	var p: Dictionary = [{"scale": 0.6, "lines": false, "far": 40.0}, {"scale": 0.8, "lines": true, "far": 60.0}, {"scale": 1.0, "lines": true, "far": 90.0}][i]
	for k in p:
		ExploreConfig.d[k] = p[k]
		if _sliders.has(k):
			(_sliders[k] as HSlider).set_value_no_signal(float(p[k]))
		if _checks.has(k):
			(_checks[k] as CheckButton).set_pressed_no_signal(bool(p[k]))
	_apply()
