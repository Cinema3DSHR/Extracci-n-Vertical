class_name CampaignHud
extends Control
## Pantalla de la HISTORIA: la mira del francotirador y los mandos.
##   * MIRA: lente con viñeta y anillo, retícula en MILÉSIMAS en el primer plano focal (crece con el aumento: las marcas
##     valen lo mismo a cualquier aumento) con postes gruesos, marcas cada 1 mil y números de compensación.
##   * REGLA GRADUADA DE AUMENTO (derecha): deslizar el cursor hacia ARRIBA acerca (×3…×20, escala logarítmica como el anillo
##     de una mira real); la rueda del ratón hace lo mismo.
##   * DATOS DE TIRO: distancia del telémetro, viento (dirección, fuerza y ráfaga), torreta de ELEVACIÓN (AJUSTAR la pone para
##     la distancia medida) y la corrección que falta en milésimas (caída y deriva). En NORMAL, al CONTENER la respiración se
##     marca dónde pegaría la bala.
##   * BOTONES REDONDOS DIBUJADOS con ícono (órdenes a Lobo a la izquierda; DISPARAR, CONTENER, RECARGAR y AJUSTAR abajo a la
##     derecha), cartuchos del cargador y cerrojo.
## Arrastrar mueve la mira; tocar (sin arrastrar) con MARCAR activo agrega un punto a la ruta. En las tomas de la bala se
## esconde todo y un toque salta la toma. Teclado: espacio dispara, Z aumento, R recarga, Shift contiene, E ajusta, M marca.

var game: CampaignGame
var marking := false
var _press := Vector2.ZERO
var _dragged := false
var _pressed := false
var _ruler_drag := false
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
var range_m := 0.0                  ## telémetro (m) al punto bajo la retícula
var hold_mil := Vector2.ZERO        ## corrección que falta (x: deriva, y: caída) en milésimas
var impact_mark := Vector3.INF      ## (NORMAL, conteniendo) dónde pegaría
var _calc_t := 0.0
var _ruler := Rect2()

const GREEN := Color(0.35, 1.0, 0.5)
const AMBER := Color(1.0, 0.78, 0.3)
const INK := Color(0.02, 0.02, 0.02)

# ---------------------------------------------------------------- botón redondo con ícono dibujado

class IconButton extends BaseButton:
	var icon := ""
	var label := ""
	var accent := Color(0.35, 1.0, 0.5)
	var ring := -1.0                       ## 0..1: arco de progreso alrededor (aire, cerrojo); < 0 sin arco
	func _init(i: String, l: String, acc: Color) -> void:
		icon = i
		label = l
		accent = acc
		focus_mode = Control.FOCUS_NONE
		for sg in ["button_down", "button_up", "toggled", "mouse_entered", "mouse_exited"]:
			connect(sg, func(_a = null): queue_redraw())
	func _draw() -> void:
		var d := size.x
		var c := Vector2(d * 0.5, d * 0.5)
		var r := d * 0.5 - 3.0
		var dm := get_draw_mode()
		var on := dm == DRAW_PRESSED or dm == DRAW_HOVER_PRESSED
		var a := 0.4 if disabled else 1.0
		draw_circle(c + Vector2(0, 3), r, Color(0, 0, 0, 0.35 * a))
		draw_circle(c, r, Color(accent, 0.88 * a) if on else Color(0.05, 0.07, 0.07, 0.78 * a))
		draw_arc(c, r, 0, TAU, 56, Color(accent, 0.95 * a), 3.0, true)
		draw_arc(c, r - 6.0, 0, TAU, 56, Color(1, 1, 1, 0.10 * a), 1.0, true)
		if ring >= 0.0:
			draw_arc(c, r + 5.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(ring, 0.0, 1.0), 48, Color(accent, 0.9), 4.0, true)
		CampaignHud.draw_icon(self, icon, c, r * 0.52, Color(0.03, 0.05, 0.04) if on else Color(1, 1, 1, a))
		if label != "":
			var f := get_theme_default_font()
			draw_string_outline(f, Vector2(-20, d + 15), label, HORIZONTAL_ALIGNMENT_CENTER, d + 40, 14, 4, Color(0, 0, 0, 0.9 * a))
			draw_string(f, Vector2(-20, d + 15), label, HORIZONTAL_ALIGNMENT_CENTER, d + 40, 14, Color(1, 1, 1, 0.95 * a))

## Íconos de línea (todos con el mismo trazo): se dibujan en `ci` centrados en `c`, de radio `s`.
static func draw_icon(ci: CanvasItem, id: String, c: Vector2, s: float, col: Color) -> void:
	var w := maxf(2.5, s * 0.16)
	match id:
		"pin":
			ci.draw_arc(c + Vector2(0, -s * 0.25), s * 0.5, PI * 0.85, TAU + PI * 0.15, 20, col, w, true)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-s * 0.44, -s * 0.0), c + Vector2(0, s * 0.85), c + Vector2(s * 0.44, -s * 0.0)]), col, w, true)
			ci.draw_circle(c + Vector2(0, -s * 0.25), s * 0.16, col)
		"go":
			for k in 2:
				var o := Vector2(-s * 0.45 + k * s * 0.6, 0)
				ci.draw_polyline(PackedVector2Array([c + o + Vector2(-s * 0.2, -s * 0.55), c + o + Vector2(s * 0.3, 0), c + o + Vector2(-s * 0.2, s * 0.55)]), col, w * 1.2, true)
		"hold":
			var pts := PackedVector2Array()
			for k in 9:
				pts.append(c + Vector2.from_angle(PI / 8.0 + k * TAU / 8.0) * s * 0.85)
			ci.draw_polyline(pts, col, w, true)
			ci.draw_line(c + Vector2(-s * 0.42, 0), c + Vector2(s * 0.42, 0), col, w * 1.3)
		"crouch":
			ci.draw_circle(c + Vector2(s * 0.18, -s * 0.62), s * 0.2, col)
			ci.draw_polyline(PackedVector2Array([c + Vector2(s * 0.05, -s * 0.38), c + Vector2(-s * 0.35, s * 0.05), c + Vector2(s * 0.15, s * 0.3),
				c + Vector2(-s * 0.1, s * 0.8)]), col, w * 1.15, true)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-s * 0.35, s * 0.05), c + Vector2(-s * 0.55, s * 0.55), c + Vector2(-s * 0.75, s * 0.8)]), col, w * 1.15, true)
			ci.draw_line(c + Vector2(-s * 0.12, -s * 0.15), c + Vector2(s * 0.55, -s * 0.05), col, w)
		"erase":
			ci.draw_line(c + Vector2(-s * 0.55, -s * 0.55), c + Vector2(s * 0.55, s * 0.55), col, w * 1.3)
			ci.draw_line(c + Vector2(s * 0.55, -s * 0.55), c + Vector2(-s * 0.55, s * 0.55), col, w * 1.3)
		"lobo":
			ci.draw_circle(c + Vector2(0, -s * 0.28), s * 0.26, col)
			ci.draw_arc(c + Vector2(0, s * 0.62), s * 0.52, PI, TAU, 16, col, w * 1.2, true)
			for q in 4:
				var dd := Vector2.from_angle(q * PI * 0.5 + PI * 0.25) * s * 0.95
				var e1 := Vector2(signf(dd.x), 0) * s * 0.3
				var e2 := Vector2(0, signf(dd.y)) * s * 0.3
				ci.draw_polyline(PackedVector2Array([c + dd - e1, c + dd, c + dd - e2]), col, w * 0.8, true)
		"fire":
			var body := Rect2(c + Vector2(-s * 0.2, -s * 0.15), Vector2(s * 0.4, s * 0.95))
			ci.draw_rect(body, col, false, w)
			ci.draw_polyline(PackedVector2Array([body.position, c + Vector2(-s * 0.12, -s * 0.62), c + Vector2(0, -s * 0.88),
				c + Vector2(s * 0.12, -s * 0.62), body.position + Vector2(body.size.x, 0)]), col, w, true)
			ci.draw_line(c + Vector2(-s * 0.28, s * 0.8), c + Vector2(s * 0.28, s * 0.8), col, w)
		"breath":
			for sx in [-1.0, 1.0]:
				var lobe := PackedVector2Array()
				for k in 13:
					var t := float(k) / 12.0
					lobe.append(c + Vector2(sx * (s * 0.12 + sin(t * PI) * s * 0.55), -s * 0.45 + t * s * 1.2))
				ci.draw_polyline(lobe, col, w, true)
			ci.draw_line(c + Vector2(0, -s * 0.9), c + Vector2(0, -s * 0.1), col, w)
			ci.draw_line(c + Vector2(0, -s * 0.15), c + Vector2(-s * 0.2, s * 0.1), col, w * 0.8)
			ci.draw_line(c + Vector2(0, -s * 0.15), c + Vector2(s * 0.2, s * 0.1), col, w * 0.8)
		"reload":
			ci.draw_arc(c, s * 0.7, -PI * 0.35, PI * 1.45, 28, col, w, true)
			var tip := c + Vector2.from_angle(-PI * 0.35) * s * 0.7
			ci.draw_colored_polygon(PackedVector2Array([tip + Vector2(-s * 0.32, -s * 0.12), tip + Vector2(s * 0.12, -s * 0.36), tip + Vector2(s * 0.12, s * 0.12)]), col)
			ci.draw_rect(Rect2(c + Vector2(-s * 0.14, -s * 0.3), Vector2(s * 0.28, s * 0.6)), col, false, w * 0.7)
		"dial":
			ci.draw_arc(c, s * 0.62, 0, TAU, 28, col, w, true)
			for k in 12:
				var a := k * TAU / 12.0
				ci.draw_line(c + Vector2.from_angle(a) * s * 0.75, c + Vector2.from_angle(a) * s * (0.95 if k % 3 == 0 else 0.85), col, w * 0.6)
			ci.draw_line(c, c + Vector2(0, -s * 0.5), col, w * 1.2)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 0.62), c + Vector2(-s * 0.16, -s * 0.38), c + Vector2(s * 0.16, -s * 0.38)]), col)
		"exit":
			ci.draw_line(c + Vector2(-s * 0.5, -s * 0.5), c + Vector2(s * 0.5, s * 0.5), col, w)
			ci.draw_line(c + Vector2(s * 0.5, -s * 0.5), c + Vector2(-s * 0.5, s * 0.5), col, w)

# ---------------------------------------------------------------- armado

func _ready() -> void:
	add_to_group("hud")
	theme = UiTheme.make()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_mask = ColorRect.new()
	_mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	# lente: borde negro, anillo del tubo, viñeta, un leve tinte frío y aberración en el borde, reflejo arriba a la izquierda
	sh.code = """shader_type canvas_item;
uniform vec2 px = vec2(1280.0, 720.0);
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
void fragment() {
	vec2 p = (UV - 0.5) * px;
	float r = min(px.x, px.y) * 0.47;
	float d = length(p);
	float out_k = smoothstep(r - 1.5, r + 1.5, d);
	float vig = smoothstep(r * 0.62, r, d);
	float ring = smoothstep(r - 9.0, r - 3.0, d) * (1.0 - out_k);
	vec2 dir = p / max(d, 1.0);
	float ab = vig * vig * 0.0025;
	vec3 col = vec3(texture(screen_tex, SCREEN_UV + dir * ab).r, texture(screen_tex, SCREEN_UV).g, texture(screen_tex, SCREEN_UV - dir * ab).b);
	col *= vec3(0.97, 1.0, 1.02);
	float glare = smoothstep(r * 0.95, r * 0.2, length(p - vec2(-r * 0.45, -r * 0.45))) * 0.05;
	col += glare;
	col = mix(col, vec3(0.0), vig * 0.5);
	col = mix(col, vec3(0.0), max(out_k, ring * 0.92));
	COLOR = vec4(col, 1.0);
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	_mask.material = m
	_mask.z_index = -1                     # la lente va debajo de la retícula, los datos y los botones
	add_child(_mask)
	for k in ["objective", "sub", "hint", "skip"]:
		var l := Label.new()
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_color_override("font_color", Color.WHITE)
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 6)
		l.add_theme_font_size_override("font_size", 19)
		add_child(l)
		_lbl[k] = l
	(_lbl.sub as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	(_lbl.sub as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	(_lbl.sub as Label).add_theme_font_size_override("font_size", 24)
	(_lbl.objective as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	(_lbl.hint as Label).add_theme_font_size_override("font_size", 15)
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
	for d in [["marcar", "pin", "MARCAR", GREEN], ["avanzar", "go", "AVANZAR", GREEN], ["alto", "hold", "ALTO", GREEN],
			["sigilo", "crouch", "SIGILO", GREEN], ["borrar", "erase", "BORRAR", GREEN], ["lobo", "lobo", "LOBO", GREEN],
			["fire", "fire", "", Color(1.0, 0.36, 0.28)], ["breath", "breath", "CONTENER", Color(0.55, 0.85, 1.0)],
			["reload", "reload", "RECARGAR", AMBER], ["dial", "dial", "AJUSTAR", AMBER], ["exit", "exit", "", Color(0.8, 0.8, 0.8)]]:
		var b := IconButton.new(d[1], d[2], d[3])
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
	_btn.breath.button_down.connect(func(): game.camera.hold_breath = true)
	_btn.breath.button_up.connect(func(): game.camera.hold_breath = false)
	_btn.reload.pressed.connect(func(): game.sniper.reload())
	_btn.dial.pressed.connect(adjust_elevation)
	_btn.exit.pressed.connect(func(): game.quit({}))
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	var s := size if size.x > 10.0 else get_viewport_rect().size
	(_mask.material as ShaderMaterial).set_shader_parameter("px", s)
	var d := 64.0
	var i := 0
	for k in ["marcar", "avanzar", "alto", "sigilo", "borrar", "lobo"]:
		var b: Control = _btn[k]
		b.size = Vector2(d, d)
		b.position = Vector2(26, 72 + i * (d + 30))
		i += 1
	_btn.fire.size = Vector2(132, 132)
	_btn.fire.position = Vector2(s.x - 160, s.y - 168)
	_btn.breath.size = Vector2(d, d)
	_btn.breath.position = Vector2(s.x - 262, s.y - 132)
	_btn.reload.size = Vector2(d, d)
	_btn.reload.position = Vector2(s.x - 252, s.y - 246)
	_btn.dial.size = Vector2(d, d)
	_btn.dial.position = Vector2(s.x - 150, s.y - 286)
	_btn.exit.size = Vector2(44, 44)
	_btn.exit.position = Vector2(s.x - 60, 12)
	_ruler = Rect2(s.x - 96, 70, 70, maxf(s.y - 380, 160))
	(_lbl.objective as Label).position = Vector2(s.x * 0.2, 14)
	(_lbl.objective as Label).size = Vector2(s.x * 0.6, 30)
	(_lbl.sub as Label).position = Vector2(s.x * 0.18, s.y - 112)
	(_lbl.sub as Label).size = Vector2(s.x * 0.64, 90)
	(_lbl.hint as Label).position = Vector2(104, 76)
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

## Torreta de elevación a la distancia del telémetro (redondeada a 0,1 mil, como los clics de una torreta real).
func adjust_elevation() -> void:
	if game == null or range_m <= 0.0:
		return
	game.sniper.elevation_mil = snappedf(game.sniper.dial_for(range_m), 0.1)
	Sfx.play_ui("ui_click", -4.0)

func set_cinematic(on: bool) -> void:
	if _end:
		return                               # con el resumen en pantalla nada vuelve a mostrar la mira
	_cine = on
	_mask.visible = not on
	for b in _btn.values():
		(b as Control).visible = not on
	for k in ["hint", "objective"]:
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
	var st := "SIGILO" if game.brain.stealth else "DE PIE"
	(_lbl.hint as Label).text = ("Toca la escena para marcar puntos\n" if marking else "") + "Lobo: %s · %d puntos · %s" % [
		"avanzando" if game.brain.moving else "quieto", game.brain.points.size(), st]
	_btn.fire.disabled = not sn.can_fire()
	_btn.sigilo.set_pressed_no_signal(game.brain.stealth)
	(_btn.breath as IconButton).ring = game.camera.breath
	var cyc := sn.cycle_left()
	(_btn.fire as IconButton).ring = (1.0 - cyc / Sniper.CYCLE) if cyc > 0.0 else -1.0
	if Input.is_key_pressed(KEY_SHIFT) != game.camera.hold_breath and not _btn.breath.button_pressed:
		game.camera.hold_breath = Input.is_key_pressed(KEY_SHIFT)
	_calc_t -= rd
	if _calc_t <= 0.0 and not _cine:
		_calc_t = 0.12
		_calc()
	for b in _btn.values():
		(b as Control).queue_redraw()
	queue_redraw()

## Telémetro, corrección en milésimas y (NORMAL, conteniendo) punto de impacto.
func _calc() -> void:
	var cam := game.camera
	var sn := game.sniper
	var aim := cam.reticle_point()
	var q := PhysicsRayQueryParameters3D.create(cam.origin, cam.origin + (aim - cam.origin).normalized() * 1200.0, 1 | 8 | 512)
	var h := game.get_world_3d().direct_space_state.intersect_ray(q)
	range_m = cam.origin.distance_to(h.position) if not h.is_empty() else cam.origin.distance_to(aim)
	var tgt: Vector3 = h.position if not h.is_empty() else aim
	var hit := sn.impact_on_plane(tgt, tgt.z)
	var k := 1000.0 / maxf(range_m, 1.0)
	hold_mil = Vector2((tgt.x - hit.x) * k, (tgt.y - hit.y) * k)
	impact_mark = Vector3.INF
	if game.difficulty == "normal" and cam.hold_breath and cam.breath > 0.0:
		var pv := sn.preview()
		impact_mark = pv.point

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
		KEY_E:
			adjust_elevation()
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
			game.camera.set_mag(game.camera.mag * 1.12)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			game.camera.set_mag(game.camera.mag / 1.12)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and _ruler.grow(14.0).has_point(mb.position):
				_ruler_drag = true
				_ruler_set(mb.position.y)
				return
			if not mb.pressed and _ruler_drag:
				_ruler_drag = false
				return
			_touch(mb.pressed, mb.position)
	elif e is InputEventMouseMotion:
		if _ruler_drag:
			_ruler_set((e as InputEventMouseMotion).position.y)
		elif _pressed:
			_drag((e as InputEventMouseMotion).relative, (e as InputEventMouseMotion).position)

## Regla de aumento: arriba = ×20, abajo = ×3 (logarítmica).
func _ruler_y(m: float) -> float:
	var u := log(m / SniperCamera.MAG_MIN) / log(SniperCamera.MAG_MAX / SniperCamera.MAG_MIN)
	return _ruler.end.y - 18.0 - u * (_ruler.size.y - 36.0)

func _ruler_set(y: float) -> void:
	var u := clampf((_ruler.end.y - 18.0 - y) / (_ruler.size.y - 36.0), 0.0, 1.0)
	game.camera.set_mag(SniperCamera.MAG_MIN * pow(SniperCamera.MAG_MAX / SniperCamera.MAG_MIN, u))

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

# ---------------------------------------------------------------- dibujo

func _txt(p: Vector2, t: String, sz: int, col: Color, w := -1.0, al := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var f := get_theme_default_font()
	draw_string_outline(f, p, t, al, w, sz, 5, Color(0, 0, 0, 0.85))
	draw_string(f, p, t, al, w, sz, col)

func _panel(r: Rect2) -> void:
	draw_rect(r, Color(0.03, 0.05, 0.05, 0.72))
	draw_rect(r, Color(GREEN, 0.35), false, 1.5)

func _draw() -> void:
	if game == null or _cine or game.camera == null:
		return
	var cam := game.camera
	var s := size
	var c := s * 0.5
	var r := minf(s.x, s.y) * 0.47
	_draw_route(cam, c, r)
	_draw_reticle(cam, c, r)
	if impact_mark != Vector3.INF and not cam.is_position_behind(impact_mark):
		var ip := cam.unproject_position(impact_mark)
		var dm := PackedVector2Array([ip + Vector2(0, -7), ip + Vector2(7, 0), ip + Vector2(0, 7), ip + Vector2(-7, 0), ip + Vector2(0, -7)])
		draw_polyline(dm, Color(1.0, 0.2, 0.15), 2.0, true)
	_draw_ruler(cam)
	_draw_data(s)
	_draw_ammo(s)

func _draw_route(cam: SniperCamera, c: Vector2, r: float) -> void:
	var prev := Vector2.INF
	if is_instance_valid(game.lobo) and not cam.is_position_behind(game.lobo.global_position):
		prev = cam.unproject_position(game.lobo.global_position + Vector3.UP * 0.2)
	var i := 1
	for p in game.brain.points:
		if cam.is_position_behind(p):
			continue
		var sp := cam.unproject_position(p as Vector3 + Vector3.UP * 0.1)
		if sp.distance_to(c) > r - 8.0:
			prev = Vector2.INF                         # fuera de la lente no se dibuja
			continue
		if prev != Vector2.INF and prev.distance_to(c) < r:
			draw_dashed_line(prev, sp, Color(GREEN, 0.8), 3.0, 12.0)
		draw_circle(sp, 13.0, Color(0, 0, 0, 0.6))
		draw_arc(sp, 13.0, 0, TAU, 24, GREEN, 3.0)
		draw_string(get_theme_default_font(), sp + Vector2(-5, 7), str(i), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, GREEN)
		prev = sp
		i += 1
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

## Retícula en milésimas (primer plano focal): cruz fina hasta 10 mil, postes gruesos hasta el borde, marcas cada 1 mil
## (cada 2 si el aumento es bajo), números de compensación abajo y a los costados, punto central iluminado.
func _draw_reticle(cam: SniperCamera, c: Vector2, r: float) -> void:
	var pm := cam.px_per_mil()
	var col := INK if _miss_t <= 0.0 else Color(0.9, 0.1, 0.1)
	var gap := maxf(pm * 0.4, 3.0)
	var inner := minf(pm * 10.0, r)
	for dv in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		draw_line(c + dv * gap, c + dv * inner, col, 1.6, true)
		if inner < r:
			draw_line(c + dv * inner, c + dv * r, col, 7.0)
	var step := 1 if pm >= 6.0 else 2
	var f := get_theme_default_font()
	for k in range(step, 10, step):
		var o := k * pm
		if o > inner:
			break
		var big := k % 2 == 0 or step == 2
		var L := maxf(pm * (0.45 if big else 0.28), 4.0)
		for dv in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
			var p: Vector2 = c + dv * o
			draw_line(p - dv.orthogonal() * L, p + dv.orthogonal() * L, col, 1.6, true)
		if big and pm >= 4.0:
			draw_string(f, c + Vector2(L + 3, o + 5), str(k), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(col, 0.85))
	# medias milésimas abajo (compensación fina de caída)
	if pm >= 14.0:
		for k in range(1, 10):
			var o := (k - 0.5) * pm
			if o > inner:
				break
			draw_line(c + Vector2(-pm * 0.15, o), c + Vector2(pm * 0.15, o), col, 1.2, true)
	draw_circle(c, maxf(pm * 0.1, 1.6), Color(1.0, 0.12, 0.08))

func _draw_ruler(cam: SniperCamera) -> void:
	var R := _ruler
	var x := R.position.x + 30.0
	_panel(Rect2(R.position - Vector2(6, 26), R.size + Vector2(12, 34)))
	_txt(R.position + Vector2(0, -8), "AUMENTO", 12, Color(GREEN, 0.9), R.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	draw_line(Vector2(x, _ruler_y(SniperCamera.MAG_MIN)), Vector2(x, _ruler_y(SniperCamera.MAG_MAX)), Color(1, 1, 1, 0.7), 2.0)
	for m in range(3, 21):
		var y := _ruler_y(float(m))
		var major := m in [3, 4, 6, 8, 10, 12, 16, 20]
		draw_line(Vector2(x - (12.0 if major else 6.0), y), Vector2(x, y), Color(1, 1, 1, 0.85 if major else 0.5), 2.0 if major else 1.0)
		if major:
			_txt(Vector2(x + 8, y + 5), str(m), 13, Color(1, 1, 1, 0.9))
	# cursor: flecha a la izquierda del riel y el aumento exacto
	var y := _ruler_y(cam.mag)
	draw_colored_polygon(PackedVector2Array([Vector2(x - 4, y), Vector2(x - 22, y - 9), Vector2(x - 22, y + 9)]), GREEN)
	draw_rect(Rect2(Vector2(x - 30, y - 1.5), Vector2(36, 3)), GREEN)
	_txt(Vector2(R.position.x - 8, y - 12), "×%.1f" % cam.mag, 14, GREEN, -1, HORIZONTAL_ALIGNMENT_RIGHT)

func _draw_data(s: Vector2) -> void:
	var sn := game.sniper
	var p := Vector2(s.x - 296, 70)
	var box := Rect2(p - Vector2(10, 22), Vector2(180, 150))
	_panel(box)
	_txt(p + Vector2(0, -6), "TELÉMETRO", 11, Color(GREEN, 0.8))
	_txt(p + Vector2(0, 22), "%d m" % roundi(range_m), 26, Color.WHITE)
	# viento: flecha según dirección y fuerza
	var w := sn.wind()
	var wy := p.y + 50.0
	_txt(Vector2(p.x, wy), "VIENTO", 11, Color(GREEN, 0.8))
	var ax := p.x + 62.0
	var dirx := signf(w) if absf(w) > 0.05 else 1.0
	var L := clampf(absf(w) * 9.0, 8.0, 46.0)
	draw_line(Vector2(ax, wy - 4), Vector2(ax + dirx * L, wy - 4), AMBER, 3.0)
	draw_colored_polygon(PackedVector2Array([Vector2(ax + dirx * (L + 9), wy - 4), Vector2(ax + dirx * L, wy - 10), Vector2(ax + dirx * L, wy + 2)]), AMBER)
	_txt(Vector2(p.x + 116, wy), "%.1f m/s" % absf(w), 13, Color.WHITE)
	# torreta y corrección que falta
	_txt(Vector2(p.x, wy + 26), "ELEVACIÓN  %.1f mil" % sn.elevation_mil, 14, AMBER)
	var hv := "↑ %.1f" % hold_mil.y if hold_mil.y >= 0.05 else ("↓ %.1f" % -hold_mil.y if hold_mil.y <= -0.05 else "· 0,0")
	var hh := "→ %.1f" % hold_mil.x if hold_mil.x >= 0.05 else ("← %.1f" % -hold_mil.x if hold_mil.x <= -0.05 else "· 0,0")
	_txt(Vector2(p.x, wy + 48), "CORREGIR  %s  %s" % [hv, hh], 13, Color.WHITE)
	_txt(Vector2(p.x, wy + 68), "mil (marcas de la retícula)", 10, Color(1, 1, 1, 0.6))

func _draw_ammo(s: Vector2) -> void:
	var sn := game.sniper
	var base := Vector2(s.x - 290, 246)
	for i in sn.mag_cap:
		var x := base.x + i * 18.0
		var full := i < sn.mag
		var col := Color(0.95, 0.75, 0.35) if full else Color(1, 1, 1, 0.18)
		draw_rect(Rect2(Vector2(x, base.y - 22), Vector2(10, 22)), col, full)
		draw_colored_polygon(PackedVector2Array([Vector2(x, base.y - 22), Vector2(x + 5, base.y - 34), Vector2(x + 10, base.y - 22)]),
			Color(0.8, 0.5, 0.3) if full else Color(1, 1, 1, 0.18))
	_txt(Vector2(base.x + sn.mag_cap * 18.0 + 4, base.y - 4), "+%d" % sn.reserve, 16, Color.WHITE)
	if sn.cycle_left() > 0.0:
		_txt(Vector2(base.x, base.y + 16), "CERROJO…" if sn.mag > 0 else "RECARGA", 12, AMBER)

func show_end(res: Dictionary) -> void:
	_cine = true                         # el resumen queda sobre la toma final (franjas de cine, sin mira ni botones)
	letterbox = true
	_mask.visible = false
	for b in _btn.values():
		(b as Control).visible = false
	for k in ["hint", "objective", "skip"]:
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
