class_name CampaignHud
extends Control
## Pantalla de la HISTORIA: la mira del francotirador (máscara circular, retícula con marcas, aumento), las órdenes a Lobo
## (MARCAR puntos tocando la escena, AVANZAR, ALTO, SIGILO, BORRAR, LOBO = centrar la mira en él), el rifle (DISPARAR,
## AUMENTO, CONTENER la respiración, RECARGAR), el objetivo, los subtítulos de la radio y el resumen final.
## Arrastrar mueve la mira; tocar (sin arrastrar) con MARCAR activo agrega un punto a la ruta. En las tomas de la bala se
## esconde todo y un toque salta la toma. Teclado (escritorio): espacio dispara, Z aumento, R recarga, Shift contiene.

var game: CampaignGame
var marking := false
var _press := Vector2.ZERO
var _dragged := false
var _pressed := false
var _cine := false
var _sub_t := 0.0
var _miss_t := 0.0
var _mask: ColorRect
var _lbl := {}
var _btn := {}
var _end: Control
var _bars: Array[ColorRect] = []
var _bars_k := 0.0
var _title: Label
var _title2: Label
var _title_t := 0.0
var _title_len := 0.0
var letterbox := false              ## franjas negras de cine (apertura, tomas de la bala, final)

const GREEN := Color(0.35, 1.0, 0.5)

func _ready() -> void:
	add_to_group("hud")
	theme = UiTheme.make()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_mask = ColorRect.new()
	_mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform vec2 px = vec2(1280.0, 720.0);
void fragment() {
	vec2 p = (UV - 0.5) * px;
	float r = min(px.x, px.y) * 0.47;
	float d = length(p);
	float out_k = smoothstep(r - 2.0, r + 2.0, d);
	float vig = smoothstep(r * 0.55, r, d) * 0.55;
	float ring = smoothstep(r - 10.0, r - 2.0, d) * (1.0 - out_k);
	COLOR = vec4(0.0, 0.0, 0.0, max(max(out_k, vig), ring * 0.9));
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	_mask.material = m
	add_child(_mask)
	for k in ["objective", "sub", "ammo", "zoom", "hint", "skip"]:
		var l := Label.new()
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_color_override("font_color", Color.WHITE)
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 6)
		l.add_theme_font_size_override("font_size", 20)
		add_child(l)
		_lbl[k] = l
	(_lbl.sub as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	(_lbl.sub as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	(_lbl.sub as Label).add_theme_font_size_override("font_size", 24)
	(_lbl.objective as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	(_lbl.skip as Label).text = "Toca para saltar"
	for i in 2:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bar)
		_bars.append(bar)
	_title = Label.new()
	_title2 = Label.new()
	for l in [_title, _title2]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_color", Color.WHITE)
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 8)
		l.modulate.a = 0.0
		add_child(l)
	_title.add_theme_font_size_override("font_size", 64)
	_title2.add_theme_font_size_override("font_size", 26)
	_title2.add_theme_color_override("font_color", Color(0.85, 0.85, 0.8))
	(_lbl.skip as Label).visible = false
	for d in [["marcar", "MARCAR"], ["avanzar", "AVANZAR"], ["alto", "ALTO"], ["sigilo", "SIGILO"], ["borrar", "BORRAR"], ["lobo", "LOBO"],
			["fire", "DISPARAR"], ["zoom", "AUMENTO"], ["breath", "CONTENER"], ["reload", "RECARGAR"], ["exit", "SALIR"]]:
		var b := Button.new()
		b.text = d[1]
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 19)
		add_child(b)
		_btn[d[0]] = b
	_btn.marcar.toggle_mode = true
	_btn.sigilo.toggle_mode = true
	_btn.marcar.toggled.connect(func(on: bool): marking = on)
	for o in ["avanzar", "alto", "sigilo", "borrar"]:
		var oo: String = o
		_btn[o].pressed.connect(func(): game.order(oo))
	_btn.lobo.pressed.connect(func(): game.camera.aim = game.lobo.global_position + Vector3(0, 1.3, 0))
	_btn.fire.pressed.connect(func(): game.fire())
	_btn.zoom.pressed.connect(func(): game.camera.cycle_zoom())
	_btn.breath.button_down.connect(func(): game.camera.hold_breath = true)
	_btn.breath.button_up.connect(func(): game.camera.hold_breath = false)
	_btn.reload.pressed.connect(func(): game.sniper.reload())
	_btn.exit.pressed.connect(func(): game.quit({}))
	_btn.fire.add_theme_font_size_override("font_size", 26)
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	var s := size if size.x > 10.0 else get_viewport_rect().size
	(_mask.material as ShaderMaterial).set_shader_parameter("px", s)
	var bw := 150.0
	var bh := 54.0
	var i := 0
	for k in ["marcar", "avanzar", "alto", "sigilo", "borrar", "lobo"]:
		var b: Button = _btn[k]
		b.size = Vector2(bw, bh)
		b.position = Vector2(16, 70 + i * (bh + 10))
		i += 1
	_btn.fire.size = Vector2(190, 150)
	_btn.fire.position = Vector2(s.x - 206, s.y - 166)
	_btn.zoom.size = Vector2(bw, bh)
	_btn.zoom.position = Vector2(s.x - bw - 16, 70)
	_btn.breath.size = Vector2(bw, bh)
	_btn.breath.position = Vector2(s.x - bw - 16, 134)
	_btn.reload.size = Vector2(bw, bh)
	_btn.reload.position = Vector2(s.x - bw - 16, 198)
	_btn.exit.size = Vector2(110, 44)
	_btn.exit.position = Vector2(16, 12)
	(_lbl.objective as Label).position = Vector2(s.x * 0.2, 14)
	(_lbl.objective as Label).size = Vector2(s.x * 0.6, 30)
	(_lbl.sub as Label).position = Vector2(s.x * 0.18, s.y - 112)
	(_lbl.sub as Label).size = Vector2(s.x * 0.64, 90)
	(_lbl.ammo as Label).position = Vector2(s.x - 206, s.y - 206)
	(_lbl.zoom as Label).position = Vector2(s.x - bw - 16, 262)
	(_lbl.hint as Label).position = Vector2(184, 76)
	(_lbl.skip as Label).position = Vector2(s.x - 220, s.y - 46)
	_title.position = Vector2(0, s.y * 0.38)
	_title.size = Vector2(s.x, 80)
	_title2.position = Vector2(0, s.y * 0.38 + 84)
	_title2.size = Vector2(s.x, 40)

func set_objective(t: String) -> void:
	(_lbl.objective as Label).text = "◆ " + t

func show_subtitle(who: String, text: String) -> void:
	(_lbl.sub as Label).text = "%s: %s" % [who, text]
	(_lbl.sub as Label).add_theme_color_override("font_color", Color(0.75, 0.95, 1.0) if who == "SOMBRA" else (Color(1.0, 0.9, 0.6) if who == "CÓNDOR" else Color.WHITE))
	_sub_t = 3.0 + text.length() * 0.05

## Placa de título de película (aparece, queda y se va).
func show_title(big: String, small: String, secs := 4.5) -> void:
	_title.text = big
	_title2.text = small
	_title_t = 0.0
	_title_len = secs

func flash_miss() -> void:
	_miss_t = 0.5

func set_cinematic(on: bool) -> void:
	if _end:
		return                               # con el resumen en pantalla nada vuelve a mostrar la mira
	_cine = on
	_mask.visible = not on
	for b in _btn.values():
		(b as Control).visible = not on
	for k in ["ammo", "zoom", "hint", "objective"]:
		(_lbl[k] as Control).visible = not on
	(_lbl.skip as Label).visible = on
	queue_redraw()

func _process(delta: float) -> void:
	var rd := delta / maxf(Engine.time_scale, 0.05)
	var want := 1.0 if (letterbox or _cine) else 0.0
	_bars_k = move_toward(_bars_k, want, rd * 2.5)
	var bh := size.y * 0.11 * (1.0 - pow(1.0 - _bars_k, 3.0))
	_bars[0].position = Vector2.ZERO
	_bars[0].size = Vector2(size.x, bh)
	_bars[1].position = Vector2(0, size.y - bh)
	_bars[1].size = Vector2(size.x, bh)
	if _title_len > 0.0:
		_title_t += rd
		var a := clampf(minf(_title_t / 0.8, (_title_len - _title_t) / 0.8), 0.0, 1.0)
		_title.modulate.a = a
		_title2.modulate.a = clampf(a * 1.2 - 0.2, 0.0, 1.0)
		if _title_t >= _title_len:
			_title_len = 0.0
	_sub_t -= rd
	(_lbl.sub as Label).visible = _sub_t > 0.0
	_miss_t -= rd
	if game == null or game.sniper == null:
		return
	var sn := game.sniper
	var cyc := sn.cycle_left()
	(_lbl.ammo as Label).text = "%d / %d%s" % [sn.mag, sn.reserve, ("   ⟳ %.1f" % cyc) if cyc > 0.0 else ""]
	(_lbl.zoom as Label).text = "×%d" % [2, 4, 8][game.camera.zoom_i]
	var st := "SIGILO" if game.brain.stealth else "DE PIE"
	(_lbl.hint as Label).text = ("Toca la escena para marcar puntos" if marking else "") + "\nLobo: %s · %d puntos · %s" % [
		"avanzando" if game.brain.moving else "quieto", game.brain.points.size(), st]
	_btn.fire.disabled = not sn.can_fire()
	_btn.sigilo.set_pressed_no_signal(game.brain.stealth)
	if Input.is_key_pressed(KEY_SHIFT) != game.camera.hold_breath and not _btn.breath.button_pressed:
		game.camera.hold_breath = Input.is_key_pressed(KEY_SHIFT)
	queue_redraw()

func _unhandled_key_input(e: InputEvent) -> void:
	if not (e is InputEventKey) or not e.pressed or e.echo:
		return
	match (e as InputEventKey).keycode:
		KEY_SPACE:
			game.fire()
		KEY_Z:
			game.camera.cycle_zoom()
		KEY_R:
			game.sniper.reload()
		KEY_M:
			_btn.marcar.button_pressed = not _btn.marcar.button_pressed

func _gui_input(e: InputEvent) -> void:
	if _end:
		return
	if _cine:
		if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
			game.bullet_time.skip()
			game.skip_intro()
		return
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			game.camera.set_zoom(game.camera.zoom_i + 1)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			game.camera.set_zoom(game.camera.zoom_i - 1)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			_touch(mb.pressed, mb.position)
	elif e is InputEventMouseMotion and _pressed:
		_drag((e as InputEventMouseMotion).relative, (e as InputEventMouseMotion).position)

func _touch(pressed: bool, pos: Vector2) -> void:
	if pressed:
		_pressed = true
		_press = pos
		_dragged = false
		return
	_pressed = false
	if not _dragged and marking:
		var p := screen_to_plane(pos)
		if game.mark(p):
			Sfx.play_ui("ui_click", -6.0)
			game.radio.say("sombra/copy", 20.0)

func _drag(rel: Vector2, pos: Vector2) -> void:
	if pos.distance_to(_press) > 12.0:
		_dragged = true
	if _dragged:
		game.camera.pan(rel)

## Punto del plano de juego (z = 0) bajo un punto de la pantalla.
func screen_to_plane(pos: Vector2) -> Vector3:
	var cam := game.camera
	var o := cam.project_ray_origin(pos)
	var n := cam.project_ray_normal(pos)
	if absf(n.z) < 0.0001:
		return cam.reticle_point()
	return o + n * (-o.z / n.z)

func _draw() -> void:
	if game == null or _cine or game.camera == null:
		return
	var cam := game.camera
	var s := size
	var c := s * 0.5
	var r := minf(s.x, s.y) * 0.47
	# ruta marcada: puntos numerados y línea desde Lobo
	var prev := Vector2.INF
	if is_instance_valid(game.lobo) and not cam.is_position_behind(game.lobo.global_position):
		prev = cam.unproject_position(game.lobo.global_position + Vector3.UP * 0.2)
	var i := 1
	for p in game.brain.points:
		if cam.is_position_behind(p):
			continue
		var sp := cam.unproject_position(p as Vector3 + Vector3.UP * 0.1)
		if prev != Vector2.INF:
			draw_dashed_line(prev, sp, Color(GREEN, 0.8), 3.0, 12.0)
		draw_circle(sp, 13.0, Color(0, 0, 0, 0.6))
		draw_arc(sp, 13.0, 0, TAU, 24, GREEN, 3.0)
		draw_string(get_theme_default_font(), sp + Vector2(-5, 7), str(i), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, GREEN)
		prev = sp
		i += 1
	# Lobo: marca verde sobre la cabeza (o flecha en el borde de la mira si está fuera)
	if is_instance_valid(game.lobo) and not game.lobo.is_dead():
		var hp := cam.unproject_position(game.lobo.global_position + Vector3.UP * 2.2)
		var v := hp - c
		if v.length() < r - 20.0:
			draw_colored_polygon(PackedVector2Array([hp + Vector2(-10, -14), hp + Vector2(10, -14), hp]), GREEN)
			draw_string(get_theme_default_font(), hp + Vector2(-20, -20), "LOBO", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GREEN)
			var hb := game.lobo.health / maxf(game.lobo.max_health, 1.0)
			draw_rect(Rect2(hp + Vector2(-22, -44), Vector2(44, 5)), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(hp + Vector2(-22, -44), Vector2(44 * clampf(hb, 0, 1), 5)), GREEN.lerp(Color.RED, 1.0 - hb))
		else:
			var dir := v.normalized()
			var e := c + dir * (r - 26.0)
			draw_colored_polygon(PackedVector2Array([e + dir * 16.0, e + dir.orthogonal() * 10.0, e - dir.orthogonal() * 10.0]), GREEN)
	# retícula: cruz fina con marcas (mil-dots) y aberturas en el centro
	var col := Color(0.02, 0.02, 0.02) if _miss_t <= 0.0 else Color(0.9, 0.1, 0.1)
	var gap := 10.0
	draw_line(c + Vector2(-r, 0), c + Vector2(-gap, 0), col, 2.0)
	draw_line(c + Vector2(gap, 0), c + Vector2(r, 0), col, 2.0)
	draw_line(c + Vector2(0, -r), c + Vector2(0, -gap), col, 2.0)
	draw_line(c + Vector2(0, gap), c + Vector2(0, r), col, 2.0)
	for k in range(1, 6):
		var o := k * r * 0.11
		for dv in [Vector2(o, 0), Vector2(-o, 0), Vector2(0, o), Vector2(0, -o)]:
			draw_circle(c + dv, 3.0, col)
	draw_line(c + Vector2(-r, 0), c + Vector2(-r * 0.62, 0), col, 6.0)
	draw_line(c + Vector2(r * 0.62, 0), c + Vector2(r, 0), col, 6.0)
	draw_line(c + Vector2(0, r * 0.62), c + Vector2(0, r), col, 6.0)
	draw_circle(c, 2.0, Color(0.9, 0.1, 0.1))

func show_end(res: Dictionary) -> void:
	_cine = true                         # el resumen queda sobre la toma final (franjas de cine, sin mira ni botones)
	letterbox = true
	_mask.visible = false
	for b in _btn.values():
		(b as Control).visible = false
	for k in ["ammo", "zoom", "hint", "objective", "skip"]:
		(_lbl[k] as Control).visible = false
	_end = PanelContainer.new()
	_end.add_theme_stylebox_override("panel", UiTheme.box(Color(0.06, 0.07, 0.08, 0.92), 14, GREEN if res.win else Color(0.8, 0.2, 0.15), 2))
	_end.custom_minimum_size = Vector2(560, 0)
	add_child(_end)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_end.add_child(v)
	var h := Label.new()
	h.text = "CAPÍTULO 1 · " + ("MISIÓN CUMPLIDA" if res.win else "MISIÓN FALLIDA")
	h.add_theme_font_size_override("font_size", 34)
	h.add_theme_color_override("font_color", GREEN if res.win else Color(1, 0.45, 0.4))
	v.add_child(h)
	var t := int(res.time)
	var acc := 100.0 * float(res.hits) / maxf(float(res.shots), 1.0)
	for line in [str(res.why), "Tiempo %d:%02d · Bajas %d · Trampas %d · Dos de un tiro %d" % [t / 60, t % 60, res.kills, res.traps, res.doubles],
			"Disparos %d · Impactos %d (%.0f %%) · Dificultad %s" % [res.shots, res.hits, acc, str(res.difficulty).to_upper()]]:
		var l := Label.new()
		l.text = line
		l.add_theme_font_size_override("font_size", 20)
		l.add_theme_color_override("font_color", Color.WHITE)
		v.add_child(l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	for d in [["REINTENTAR", {"again": true}], ["HISTORIA", {}]]:
		var b := Button.new()
		b.text = d[0]
		b.custom_minimum_size = Vector2(220, 56)
		b.add_theme_font_size_override("font_size", 22)
		var rr: Dictionary = (d[1] as Dictionary).merged(res)
		b.pressed.connect(func(): game.quit(rr))
		row.add_child(b)
	await get_tree().process_frame
	_end.position = Vector2((size.x - _end.size.x) * 0.5, size.y * 0.62)
