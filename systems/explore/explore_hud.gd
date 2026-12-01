class_name ExploreHud
extends Control
## Controles táctiles y de teclado/mouse del modo explorable: joystick izquierdo (más estirado = más rápido, suave = sigilo),
## mira libre a la derecha (se arrastra el dedo y la mira sigue), botones de disparar, saltar, agacharse, mirar por la mira,
## recargar y cambiar de cámara. Mira de punto en el centro.

signal exit_pressed

var player: ExplorePlayer
var camera: ExploreCamera
var game: Node
var _stick_id := -1
var _stick_o := Vector2.ZERO
var _stick_v := Vector2.ZERO
var _look_id := -1
var _btn := {}                       ## nombre → {pos, r, id}
var _fire_held := false
var _keys_move := Vector2.ZERO
var _mouse_look := false
const LOOK_SENS := 0.0042
var _info: Label

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_info = Label.new()
	_info.position = Vector2(12, 8)
	_info.add_theme_color_override("font_color", Color(0.1, 0.1, 0.12))
	_info.add_theme_font_size_override("font_size", 18)
	add_child(_info)
	_layout()
	get_viewport().size_changed.connect(_layout)

func _layout() -> void:
	var s := get_viewport_rect().size
	var k := minf(s.x / 1600.0, s.y / 720.0)
	_btn = {
		"fire": {"pos": Vector2(s.x - 170 * k, s.y - 170 * k), "r": 95.0 * k, "id": -1, "txt": "FUEGO"},
		"jump": {"pos": Vector2(s.x - 360 * k, s.y - 120 * k), "r": 55.0 * k, "id": -1, "txt": "SALTAR"},
		"crouch": {"pos": Vector2(s.x - 70 * k, s.y - 340 * k), "r": 50.0 * k, "id": -1, "txt": "AGACH."},
		"ads": {"pos": Vector2(s.x - 210 * k, s.y - 350 * k), "r": 50.0 * k, "id": -1, "txt": "MIRA"},
		"reload": {"pos": Vector2(s.x - 360 * k, s.y - 260 * k), "r": 45.0 * k, "id": -1, "txt": "RECARG."},
		"view": {"pos": Vector2(s.x - 70 * k, 70 * k), "r": 45.0 * k, "id": -1, "txt": "1ª/3ª"},
		"exit": {"pos": Vector2(s.x - 190 * k, 70 * k), "r": 40.0 * k, "id": -1, "txt": "SALIR"},
	}
	queue_redraw()

func _hit_btn(p: Vector2) -> String:
	for k in _btn:
		if p.distance_to(_btn[k].pos) <= float(_btn[k].r) * 1.1:
			return k
	return ""

func _press(name: String, down: bool) -> void:
	match name:
		"fire":
			_fire_held = down
		"jump":
			if down: player.want_jump = true
		"crouch":
			player.inp.crouch = down if not OS.has_feature("pc") else player.inp.crouch
			if down and OS.has_feature("pc"): player.inp.crouch = not player.inp.crouch
		"ads":
			if down: player.ads = not player.ads
		"reload":
			if down: player.inp.reload = true
		"view":
			if down: camera.toggle_view()
		"exit":
			if down: exit_pressed.emit()

func _input(ev: InputEvent) -> void:
	if player == null:
		return
	var s := get_viewport_rect().size
	if ev is InputEventScreenTouch:
		var t := ev as InputEventScreenTouch
		if t.pressed:
			var b := _hit_btn(t.position)
			if b != "":
				_btn[b].id = t.index
				_press(b, true)
			elif t.position.x < s.x * 0.45 and _stick_id < 0:
				_stick_id = t.index
				_stick_o = t.position
				_stick_v = Vector2.ZERO
			elif _look_id < 0:
				_look_id = t.index
		else:
			for k in _btn:
				if _btn[k].id == t.index:
					_btn[k].id = -1
					_press(k, false)
			if t.index == _stick_id:
				_stick_id = -1
				_stick_v = Vector2.ZERO
			if t.index == _look_id:
				_look_id = -1
		queue_redraw()
	elif ev is InputEventScreenDrag:
		var d := ev as InputEventScreenDrag
		if d.index == _stick_id:
			var v := (d.position - _stick_o) / 110.0
			_stick_v = v.limit_length(1.0)
			queue_redraw()
		elif d.index == _look_id:
			_look(d.relative * 0.9)
	elif ev is InputEventMouseMotion and _mouse_look:
		_look((ev as InputEventMouseMotion).relative)
	elif ev is InputEventMouseButton:
		var m := ev as InputEventMouseButton
		if m.button_index == MOUSE_BUTTON_LEFT:
			if m.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and _hit_btn(m.position) == "":
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				_mouse_look = true
			elif m.pressed:
				var b := _hit_btn(m.position)
				if b != "":
					_press(b, true)
				else:
					_fire_held = true
			else:
				_fire_held = false
		elif m.button_index == MOUSE_BUTTON_RIGHT and m.pressed:
			player.ads = not player.ads
	elif ev is InputEventKey:
		var k := ev as InputEventKey
		if k.echo:
			return
		match k.keycode:
			KEY_SPACE:
				if k.pressed: player.want_jump = true
			KEY_C:
				if k.pressed: player.inp.crouch = not player.inp.crouch
			KEY_R:
				if k.pressed: player.inp.reload = true
			KEY_V:
				if k.pressed: camera.toggle_view()
			KEY_ESCAPE:
				if k.pressed:
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
					_mouse_look = false

func _look(rel: Vector2) -> void:
	var k := LOOK_SENS * (0.55 if player.ads else 1.0)
	player.look_yaw -= rel.x * k
	player.look_pitch = clampf(player.look_pitch - rel.y * k, deg_to_rad(-80.0), deg_to_rad(80.0))

func _process(_d: float) -> void:
	if player == null:
		return
	var mv := Vector2(float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)), float(Input.is_key_pressed(KEY_W)) - float(Input.is_key_pressed(KEY_S)))
	var stick := Vector2(_stick_v.x, -_stick_v.y)
	player.move_in = stick if stick.length() > 0.05 else mv * (0.6 if Input.is_key_pressed(KEY_CTRL) else 1.0)
	player.inp.fire = _fire_held
	var w := player.weapon()
	_info.text = ("%s   %d / %d" % [w.display_name(), w.mag, w.reserve]) if w else ""
	queue_redraw()

## Visor de francotirador: todo negro menos un círculo con la retícula (cruz fina, marcas de distancia y punto rojo).
func _draw_scope(s: Vector2) -> void:
	var c := s * 0.5
	var r := s.y * 0.47
	var black := Color(0.02, 0.02, 0.03, 1.0)
	# máscara: cuatro rectángulos alrededor del círculo + anillo
	draw_rect(Rect2(0, 0, c.x - r, s.y), black)
	draw_rect(Rect2(c.x + r, 0, s.x - c.x - r, s.y), black)
	var pts := PackedVector2Array()
	for i in 97:
		var a := TAU * i / 96.0
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	for i in 49:
		var at: float = lerpf(PI, TAU, i / 48.0)
		top.append(c + Vector2(cos(at), sin(at)) * r)
		var ab: float = lerpf(0.0, PI, i / 48.0)
		bottom.append(c + Vector2(cos(ab), sin(ab)) * r)
	top.append(Vector2(c.x + r, 0.0))
	top.append(Vector2(c.x - r, 0.0))
	bottom.append(Vector2(c.x - r, s.y))
	bottom.append(Vector2(c.x + r, s.y))
	draw_colored_polygon(top, black)
	draw_colored_polygon(bottom, black)
	draw_polyline(pts, Color(0.0, 0.0, 0.0, 1.0), 6.0)
	var ink := Color(0.03, 0.03, 0.04, 0.95)
	draw_line(c + Vector2(-r, 0), c + Vector2(r, 0), ink, 1.5)
	draw_line(c + Vector2(0, -r), c + Vector2(0, r), ink, 1.5)
	for i in range(1, 6):
		var d := float(i) * r / 6.0
		draw_line(c + Vector2(-5, d), c + Vector2(5, d), ink, 1.5)
		draw_line(c + Vector2(-5, -d), c + Vector2(5, -d), ink, 1.5)
		draw_line(c + Vector2(d, -5), c + Vector2(d, 5), ink, 1.5)
		draw_line(c + Vector2(-d, -5), c + Vector2(-d, 5), ink, 1.5)
	draw_circle(c, 2.5, Color(0.95, 0.12, 0.1, 1.0))

func _draw() -> void:
	var s := get_viewport_rect().size
	var ak := camera._ads_k if (camera != null and not camera.third) else 0.0
	var typ: String = str(camera.sight_info.get("type", "")) if (camera != null and ak > 0.0 and not camera.sight_info.is_empty()) else ""
	if typ == "scope" and ak > 0.5:
		_draw_scope(s)
	elif typ == "holo" and ak > 0.5:
		# punto holográfico con su aro, rojo, en el centro de la mira
		draw_arc(s * 0.5, 26.0, 0, TAU, 40, Color(0.95, 0.12, 0.1, 0.9), 2.0)
		draw_circle(s * 0.5, 3.5, Color(0.95, 0.12, 0.1, 1.0))
	elif typ == "iron" and ak > 0.5:
		pass                                     # alza y guión: nada superpuesto, se apunta con el arma
	elif ak > 0.3 and camera != null and not camera.third:
		pass                                     # apuntando (pistolas incluidas): se quita el punto de mira
	else:
		# mira de punto
		draw_circle(s * 0.5, 5.0, Color(1, 1, 1, 0.95))
		draw_circle(s * 0.5, 3.0, Color(0.1, 0.1, 0.12))
	if _stick_id >= 0:
		draw_arc(_stick_o, 70.0, 0, TAU, 40, Color(0.15, 0.15, 0.2, 0.5), 3.0)
		draw_circle(_stick_o + _stick_v * 70.0, 30.0, Color(0.15, 0.15, 0.2, 0.45))
	else:
		draw_arc(Vector2(190, s.y - 190), 70.0, 0, TAU, 40, Color(0.15, 0.15, 0.2, 0.18), 3.0)
	var f := ThemeDB.fallback_font
	for k in _btn:
		var b: Dictionary = _btn[k]
		var on: bool = int(b.id) >= 0 or (k == "fire" and _fire_held) or (k == "ads" and player != null and player.ads)
		draw_circle(b.pos, b.r, Color(0.2, 0.22, 0.28, 0.55 if on else 0.28))
		draw_arc(b.pos, b.r, 0, TAU, 32, Color(0.15, 0.15, 0.2, 0.7), 2.0)
		draw_string(f, b.pos + Vector2(-b.r, 6), str(b.txt), HORIZONTAL_ALIGNMENT_CENTER, b.r * 2.0, 15, Color(1, 1, 1, 0.95))
