class_name ControlsEditor
extends Control
## Editor de los controles táctiles: se arrastra cada botón o joystick adonde se quiera y se cambia su tamaño con − y +. Muestra los mismos
## dibujos que la partida (Hud.BOTONES). Se guarda en Settings (ctl_pos / ctl_scale). Con dedo y con mouse.

signal closed

const K := preload("res://systems/ui/kit_ui.gd")
const STICKS := {"stick_l": "Joystick de movimiento"}

var _sel := "fire"
var _drag := false
var _touch := -1
var _nom: Label
var _tam: Label

func _ready() -> void:
	theme = UiTheme.make()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS          # también con el juego en pausa
	add_to_group("editing_controls")
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	c.offset_top = 96
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	c.add_child(v)
	_nom = K.texto("", 26, K.FUERTE, 700)
	_nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_nom)
	var sub := K.texto("Arrastrá los botones adonde te queden cómodos", 18, K.SUAVE, 500)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)
	for sg in [-1.0, 1.0]:
		var b := K.boton("−" if sg < 0.0 else "+", "", Vector2(60, 50), "", 28)
		b.pressed.connect(func():
			Settings.ctl_scale[_sel] = clampf(float(Settings.ctl_scale.get(_sel, 1.0)) + sg * 0.1, 0.6, 2.0)
			_elegir(_sel))
		h.add_child(b)
		if sg < 0.0:
			_tam = K.texto("", 22, K.TEXTO, 700)
			_tam.custom_minimum_size = Vector2(80, 0)
			_tam.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			h.add_child(_tam)
	var h2 := HBoxContainer.new()
	h2.alignment = BoxContainer.ALIGNMENT_CENTER
	h2.add_theme_constant_override("separation", 10)
	v.add_child(h2)
	var r := K.boton("DE FÁBRICA", "recargar", Vector2(200, 50))
	r.pressed.connect(func():
		Settings.ctl_pos = {}
		Settings.ctl_scale = {}
		_elegir(_sel))
	h2.add_child(r)
	var ok := K.boton("LISTO", "listo", Vector2(200, 50), "fuerte")
	ok.pressed.connect(func():
		Settings.save_settings()
		Settings.changed.emit()
		closed.emit())
	h2.add_child(ok)
	_elegir("fire")

func _nombres() -> Array:
	return STICKS.keys() + Hud.BOTONES.keys().filter(func(n): return n != "fire2" or Hud.Opt.fire2)

func _elegir(n: String) -> void:
	_sel = n
	_nom.text = str(STICKS.get(n, "")) if STICKS.has(n) else str(Hud.BOTONES[n][3])
	_tam.text = "%d %%" % roundi(float(Settings.ctl_scale.get(n, 1.0)) * 100.0)
	queue_redraw()

func _frac(n: String) -> Vector2:
	var p: Vector2 = Settings.ctl_pos.get(n, Hud.pos_fabrica(n))
	return Vector2(1.0 - p.x, p.y) if Settings.ctl_mirror else p

func _radio(n: String) -> float:
	return (90.0 if STICKS.has(n) else float(Hud.BOTONES[n][1])) * Settings.joystick_size * float(Settings.ctl_scale.get(n, 1.0))

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(K.NOCHE, 0.98))
	for i in range(1, 12):
		draw_line(Vector2(size.x * i / 12.0, 0), Vector2(size.x * i / 12.0, size.y), Color(K.LINEA, 0.07), 1.0)
	for i in range(1, 7):
		draw_line(Vector2(0, size.y * i / 7.0), Vector2(size.x, size.y * i / 7.0), Color(K.LINEA, 0.07), 1.0)
	for n in _nombres():
		var c := _frac(n) * size
		var r := _radio(n)
		var sel: bool = n == _sel
		var col: Color = K.FUERTE if sel else K.TEXTO
		draw_circle(c, r, Color(col, 0.20 if sel else 0.05))
		draw_arc(c, r, 0, TAU, 44, Color(col, 1.0 if sel else 0.6), 2.5 if sel else 1.5, true)
		if STICKS.has(n):
			draw_circle(c, r * 0.34, Color(col, 0.35))
		else:
			K.pinta_icono(self, Hud.BOTONES[n][0], c, r * 1.2, col)
			K.pinta(self, Hud.BOTONES[n][2], c + Vector2(0, r + 12), 11, Color(col, 0.85), 1, 600, false)

func _toca(p: Vector2) -> String:
	var mejor := ""
	var md := INF
	for n in _nombres():
		var d := (_frac(n) * size).distance_to(p) / maxf(_radio(n), 1.0)
		if d <= 1.3 and d < md:
			mejor = n
			md = d
	return mejor

## Dedo (teléfono): se procesa antes que todo, así el HUD del juego no se queda con el toque.
func _input(e: InputEvent) -> void:
	if not visible:
		return
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if t.pressed:
			for c in find_children("*", "BaseButton", true, false):
				if (c as Control).get_global_rect().has_point(t.position):
					return
			var n := _toca(t.position - global_position)
			if n != "":
				_elegir(n)
				_drag = true
				_touch = t.index
				get_viewport().set_input_as_handled()
		elif t.index == _touch:
			_drag = false
			_touch = -1
			get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag and _drag and (e as InputEventScreenDrag).index == _touch:
		_mover((e as InputEventScreenDrag).position - global_position)
		get_viewport().set_input_as_handled()

func _mover(p: Vector2) -> void:
	var f: Vector2 = p / size
	f = Vector2(clampf(f.x, 0.025, 0.975), clampf(f.y, 0.05, 0.95))
	Settings.ctl_pos[_sel] = Vector2(1.0 - f.x, f.y) if Settings.ctl_mirror else f
	queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if _touch >= 0:
		return                       # ya lo maneja el dedo (evita doble movimiento con el mouse emulado)
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var n := _toca(e.position) if e.pressed else ""
		if n != "":
			_elegir(n)
		_drag = n != ""
	elif e is InputEventMouseMotion and _drag:
		_mover(e.position)
