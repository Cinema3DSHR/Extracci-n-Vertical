class_name ExploreHud
extends Control
## Controles táctiles y de teclado/mouse del modo explorable. Izquierda: joystick de movimiento (más estirado = más rápido, suave =
## sigilo) y un botón de FUEGO arriba del joystick. Derecha: mira libre (se arrastra el dedo y la mira sigue) y botones: FUEGO
## (arrastrándolo también se mueve la mira mientras se dispara), saltar, agacharse, mirar por la mira, recargar, granada, USAR,
## cambio de cámara y pausa. Mira de punto en el centro (se quita al apuntar).

signal pause_pressed

var player: ExplorePlayer
var camera: ExploreCamera
var game: Node
var _stick_id := -1
var _stick_o := Vector2.ZERO
var _stick_v := Vector2.ZERO
var _look_id := -1
var _btn := {}                       ## nombre → {pos, r, id, txt}
var _fire_held := false
var _mouse_look := false
var _touch_mode := false
var _msg := ""
var _msg_t := 0.0
var _flash := 0.0
var _info: Label
var _fps: Label
var _sector: Label
var _prompt: Label
var _hp_prev := 100.0
const LOOK_SENS := 0.0042

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_PAUSABLE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	size = get_viewport_rect().size
	_touch_mode = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	_info = _label(Vector2(14, 8), 20)
	_fps = _label(Vector2(14, 70), 16)
	_sector = _label(Vector2(14, 98), 16)
	_prompt = _label(Vector2(0, 0), 22)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_layout()
	get_viewport().size_changed.connect(_layout)

func _label(pos: Vector2, size: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_color_override("font_color", Color(0.08, 0.08, 0.1))
	l.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.9))
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_font_size_override("font_size", size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l

func show_message(t: String, secs := 2.0) -> void:
	_msg = t
	_msg_t = secs

func hit_flash() -> void:
	_flash = 0.6

func _layout() -> void:
	var s := get_viewport_rect().size
	size = s
	var k := minf(s.x / 1600.0, s.y / 720.0) * float(ExploreConfig.get_v("ui_scale"))
	_btn = {
		"fire": {"pos": Vector2(s.x - 170 * k, s.y - 170 * k), "r": 95.0 * k, "id": -1, "txt": "FUEGO"},
		"fire2": {"pos": Vector2(190 * k, s.y - 470 * k), "r": 70.0 * k, "id": -1, "txt": "FUEGO"},
		"jump": {"pos": Vector2(s.x - 370 * k, s.y - 110 * k), "r": 55.0 * k, "id": -1, "txt": "SALTAR"},
		"crouch": {"pos": Vector2(s.x - 70 * k, s.y - 350 * k), "r": 50.0 * k, "id": -1, "txt": "AGACH."},
		"ads": {"pos": Vector2(s.x - 215 * k, s.y - 360 * k), "r": 52.0 * k, "id": -1, "txt": "MIRA"},
		"reload": {"pos": Vector2(s.x - 375 * k, s.y - 245 * k), "r": 46.0 * k, "id": -1, "txt": "RECARG."},
		"grenade": {"pos": Vector2(s.x - 480 * k, s.y - 130 * k), "r": 46.0 * k, "id": -1, "txt": "GRANADA"},
		"use": {"pos": Vector2(s.x - 500 * k, s.y - 270 * k), "r": 50.0 * k, "id": -1, "txt": "USAR"},
		"view": {"pos": Vector2(s.x - 70 * k, 70 * k), "r": 45.0 * k, "id": -1, "txt": "1ª/3ª"},
		"pause": {"pos": Vector2(s.x - 185 * k, 70 * k), "r": 42.0 * k, "id": -1, "txt": "PAUSA"},
	}
	_prompt.position = Vector2(s.x * 0.5 - 300, s.y * 0.62)
	_prompt.size = Vector2(600, 40)
	queue_redraw()

func _hit_btn(p: Vector2) -> String:
	for k in _btn:
		if k == "use" and (player == null or player.use_target == null):
			continue
		if p.distance_to(_btn[k].pos) <= float(_btn[k].r) * 1.1:
			return k
	return ""

func _press(name: String, down: bool) -> void:
	match name:
		"fire", "fire2":
			_fire_held = down
		"jump":
			if down: player.want_jump = true
		"crouch":
			if down: player.inp.crouch = not player.inp.crouch
		"ads":
			if down: player.ads = not player.ads
		"reload":
			if down: player.inp.reload = true
		"grenade":
			if down: player.throw_grenade_3d()
		"use":
			if down: player.use_pressed()
		"view":
			if down: camera.toggle_view()
		"pause":
			if down: pause_pressed.emit()

func _input(ev: InputEvent) -> void:
	if player == null or get_tree().paused:
		return
	var s := get_viewport_rect().size
	if ev is InputEventScreenTouch:
		var t := ev as InputEventScreenTouch
		if t.pressed:
			var b := _hit_btn(t.position)
			if b != "":
				_btn[b].id = t.index
				_press(b, true)
			elif t.position.x < s.x * 0.42 and _stick_id < 0:
				_stick_id = t.index
				_stick_o = t.position
				_stick_v = Vector2.ZERO
			elif _look_id < 0 and t.position.x >= s.x * 0.3:
				_look_id = t.index
		else:
			for k in _btn:
				if int(_btn[k].id) == t.index:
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
			_stick_v = ((d.position - _stick_o) / 110.0).limit_length(1.0)
			queue_redraw()
		elif d.index == _look_id:
			_look(d.relative)
		else:
			# el dedo que sostiene un botón de FUEGO también mueve la mira (se dispara y se apunta a la vez)
			for k in ["fire", "fire2"]:
				if int(_btn[k].id) == d.index:
					_look(d.relative)
	elif _touch_mode:
		return                           # en el teléfono los toques ya llegan como eventos táctiles (no se duplican con el mouse emulado)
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
		if k.echo or not k.pressed:
			return
		match k.keycode:
			KEY_SPACE: player.want_jump = true
			KEY_C: player.inp.crouch = not player.inp.crouch
			KEY_R: player.inp.reload = true
			KEY_V: camera.toggle_view()
			KEY_G: player.throw_grenade_3d()
			KEY_E: player.use_pressed()
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				_mouse_look = false
				pause_pressed.emit()

func _look(rel: Vector2) -> void:
	var k := LOOK_SENS * float(ExploreConfig.get_v("sens")) * (0.5 if player.ads else 1.0) * (0.45 if player.ads and camera != null and str(camera.sight_info.get("type", "")) == "scope" else 1.0)
	player.look_yaw -= rel.x * k
	var inv := -1.0 if bool(ExploreConfig.get_v("invert_y")) else 1.0
	player.look_pitch = clampf(player.look_pitch - rel.y * k * inv, deg_to_rad(-80.0), deg_to_rad(80.0))

func _process(delta: float) -> void:
	if player == null:
		return
	var mv := Vector2(float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)), float(Input.is_key_pressed(KEY_W)) - float(Input.is_key_pressed(KEY_S)))
	var stick := Vector2(_stick_v.x, -_stick_v.y)
	if player.state != Actor.State.DEAD:
		player.move_in = stick if stick.length() > 0.05 else mv * (0.6 if Input.is_key_pressed(KEY_CTRL) else 1.0)
		player.inp.fire = _fire_held
	_msg_t = maxf(_msg_t - delta, 0.0)
	_flash = maxf(_flash - delta * 1.5, 0.0)
	if player.health < _hp_prev - 0.5:
		hit_flash()
	_hp_prev = player.health
	var w := player.weapon()
	_info.text = ("%s   %d / %d     ♦ %d" % [w.display_name(), w.mag, w.reserve, int(player.grenades.get("frag", 0))]) if w else ""
	_fps.visible = bool(ExploreConfig.get_v("fps"))
	_fps.text = "%d FPS" % Engine.get_frames_per_second()
	if game != null and game.has_method("sector_label"):
		_sector.text = game.sector_label()
	_prompt.text = ("USAR · " + str(player.use_target.label())) if player.use_target != null and player.use_target.has_method("label") else ""
	queue_redraw()

func _draw() -> void:
	var s := get_viewport_rect().size
	var ak := camera._ads_k if (camera != null and not camera.third) else 0.0
	var typ: String = str(camera.sight_info.get("type", "")) if (camera != null and ak > 0.0 and not camera.sight_info.is_empty()) else ""
	var alpha := float(ExploreConfig.get_v("ui_alpha"))
	if _flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, s), Color(0.8, 0.1, 0.1, _flash * 0.35))
	if typ == "scope" and ak > 0.5:
		_draw_scope(s)
	elif typ == "holo" and ak > 0.5:
		draw_arc(s * 0.5, 26.0, 0, TAU, 40, Color(0.95, 0.12, 0.1, 0.9), 2.0)
		draw_circle(s * 0.5, 3.5, Color(0.95, 0.12, 0.1, 1.0))
	elif typ == "iron" and ak > 0.5:
		pass
	elif ak > 0.3 and camera != null and not camera.third:
		pass
	else:
		draw_circle(s * 0.5, 5.0, Color(1, 1, 1, 0.95))
		draw_circle(s * 0.5, 3.0, Color(0.1, 0.1, 0.12))
	# barra de vida
	var hp := clampf(player.health / maxf(player.max_health, 1.0), 0.0, 1.0)
	draw_rect(Rect2(14, 44, 260, 16), Color(0.1, 0.1, 0.12, 0.35))
	draw_rect(Rect2(14, 44, 260.0 * hp, 16), Color(0.35, 0.75, 0.45, 0.9) if hp > 0.35 else Color(0.85, 0.3, 0.3, 0.9))
	if _stick_id >= 0:
		draw_arc(_stick_o, 70.0, 0, TAU, 40, Color(0.15, 0.15, 0.2, 0.5), 3.0)
		draw_circle(_stick_o + _stick_v * 70.0, 30.0, Color(0.15, 0.15, 0.2, 0.45))
	else:
		draw_arc(Vector2(190, s.y - 190), 70.0, 0, TAU, 40, Color(0.15, 0.15, 0.2, 0.18), 3.0)
	var f := ThemeDB.fallback_font
	for k in _btn:
		if k == "use" and player.use_target == null:
			continue
		var b: Dictionary = _btn[k]
		var on: bool = int(b.id) >= 0 or (k.begins_with("fire") and _fire_held) or (k == "ads" and player.ads)
		draw_circle(b.pos, b.r, Color(0.2, 0.22, 0.28, alpha + (0.25 if on else 0.0)))
		draw_arc(b.pos, b.r, 0, TAU, 32, Color(0.15, 0.15, 0.2, 0.7), 2.0)
		draw_string(f, b.pos + Vector2(-b.r, 6), str(b.txt), HORIZONTAL_ALIGNMENT_CENTER, b.r * 2.0, 15, Color(1, 1, 1, 0.95))
	if _msg_t > 0.0:
		draw_string(f, Vector2(0, s.y * 0.3), _msg, HORIZONTAL_ALIGNMENT_CENTER, s.x, 30, Color(0.08, 0.08, 0.1, minf(_msg_t, 1.0)))

## Visor de francotirador: todo negro menos un círculo con la retícula (cruz fina, marcas de distancia y punto rojo).
func _draw_scope(s: Vector2) -> void:
	var c := s * 0.5
	var r := s.y * 0.47
	var black := Color(0.02, 0.02, 0.03, 1.0)
	draw_rect(Rect2(0, 0, c.x - r, s.y), black)
	draw_rect(Rect2(c.x + r, 0, s.x - c.x - r, s.y), black)
	var pts := PackedVector2Array()
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	for i in 97:
		var a := TAU * i / 96.0
		pts.append(c + Vector2(cos(a), sin(a)) * r)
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
