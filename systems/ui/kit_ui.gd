extends RefCounted
## Piezas comunes de la interfaz nueva: letras (Barlow Condensed, OFL), iconos (systems/ui/iconos, tools/ui/iconos.py), colores y cajas.
## Oscuro, líneas finas y un solo color fuerte. Desde la 0.99.16 todo lleva las esquinas cortadas (chaflán) y lo que importa, un resplandor del color de su borde: es el estilo de la imagen
## que mandó el dueño el 27/12/2026. Sale de acá (caja, placa, recorte) y de ui_theme.gd: ninguna pantalla lo hace por su cuenta. Sin class_name (paquete de código).

const NOCHE := Color(0.035, 0.047, 0.062)
const PIZARRA := Color(0.075, 0.095, 0.12)
const LINEA := Color(0.62, 0.72, 0.82, 0.28)
const TEXTO := Color(0.93, 0.95, 0.97)
const SUAVE := Color(0.62, 0.68, 0.75)
const FUERTE := Color(1.0, 0.66, 0.2)          ## ámbar
const AZUL := Color(0.36, 0.72, 1.0)
const ROJO := Color(1.0, 0.42, 0.32)
const VERDE := Color(0.45, 0.9, 0.55)

static var _f := {}
static var _i := {}

static func letra(peso := 600) -> Font:
	if not _f.has(peso):
		var r := "res://systems/ui/fuentes/barlow_%d.woff2" % peso
		_f[peso] = load(r) if ResourceLoader.exists(r) else ThemeDB.fallback_font
		if _f[peso] is FontFile and _f[peso] != ThemeDB.fallback_font:
			(_f[peso] as FontFile).fallbacks = [ThemeDB.fallback_font]
	return _f[peso]

static func icono(n: String) -> Texture2D:
	if not _i.has(n):
		var r := "res://systems/ui/iconos/%s.svg" % n
		_i[n] = load(r) if ResourceLoader.exists(r) else null
	return _i[n]

const CORTE := 8                                ## px que se le cortan a cada esquina
static func caja(c: Color, radio := 3, borde := Color(0, 0, 0, 0), bw := 0, mx := 14, my := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(CORTE if radio > 0 and radio <= 3 else radio)
	s.corner_detail = 1                               # esquina cortada, no redonda
	s.border_color = borde
	s.set_border_width_all(bw)
	s.content_margin_left = mx
	s.content_margin_right = mx
	s.content_margin_top = my
	s.content_margin_bottom = my
	return s

## La misma caja con el resplandor de su borde (tarjetas que importan).
static func caja_viva(c: Color, borde: Color, corte := 12, mx := 16, my := 12, fuerza := 0.30) -> StyleBoxFlat:
	var s := caja(c, corte, borde, 1, mx, my)
	s.shadow_color = Color(borde, fuerza)
	s.shadow_size = 7
	return s

## Placa dibujada a mano: relleno con las esquinas cortadas y su borde. Para los _draw() (las cajas se guardan: no se arma una por cuadro).
static var _p := {}
static func placa(ci: CanvasItem, r: Rect2, c: Color, borde := Color(0, 0, 0, 0), bw := 1.0, corte := CORTE, brillo := 0.0) -> void:
	var k := [c, borde, bw, corte, brillo]
	if not _p.has(k):
		if _p.size() > 200:
			_p.clear()
		var s := caja(c, corte, borde, int(ceilf(bw)) if borde.a > 0.0 else 0)
		s.shadow_color = Color(borde, brillo)
		s.shadow_size = 7 if brillo > 0.0 else 0
		_p[k] = s
	ci.draw_style_box(_p[k], r)

## Contorno con las esquinas cortadas (para recortar una foto o un degradado). Arriba y abajo por separado: una foto que ocupa media tarjeta sólo corta las de su lado.
static func contorno(r: Rect2, corte := float(CORTE), arriba := true, abajo := true) -> PackedVector2Array:
	var a := r.position
	var b := r.end
	var p := PackedVector2Array()
	p.append_array([Vector2(a.x, a.y + corte), Vector2(a.x + corte, a.y), Vector2(b.x - corte, a.y), Vector2(b.x, a.y + corte)] if arriba else [a, Vector2(b.x, a.y)])
	p.append_array([Vector2(b.x, b.y - corte), Vector2(b.x - corte, b.y), Vector2(a.x + corte, b.y), Vector2(a.x, b.y - corte)] if abajo else [b, Vector2(a.x, b.y)])
	return p

## La raya de color del costado izquierdo de una tarjeta, siguiendo el corte.
static func barra(ci: CanvasItem, alto: float, col: Color, ancho := 5.0, corte := float(CORTE)) -> void:
	ci.draw_colored_polygon(PackedVector2Array([Vector2(0, corte), Vector2(ancho, corte - ancho), Vector2(ancho, alto - corte + ancho), Vector2(0, alto - corte)]), col)

## Una foto recortada con esa forma. `de` es el pedazo de la foto (en px) que llena `r`.
static func recorte(ci: CanvasItem, t: Texture2D, puntos: PackedVector2Array, r: Rect2, de: Rect2, col := Color.WHITE) -> void:
	var ts := t.get_size()
	var uv := PackedVector2Array()
	for p in puntos:
		uv.append((de.position + (p - r.position) / r.size * de.size) / ts)
	ci.draw_colored_polygon(puntos, col, uv, t)

static func texto(t: String, tam := 20, c := TEXTO, peso := 600) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", letra(peso))
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", c)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## Texto con sombra, dibujado en un Control. ali: 0 izquierda · 1 centro · 2 derecha (x es ese punto).
static func pinta(c: CanvasItem, t: String, p: Vector2, tam := 18, col := TEXTO, ali := 0, peso := 600, sombra := true) -> float:
	var f := letra(peso)
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	var q := p - Vector2(w * 0.5 * ali, 0)
	if sombra:
		c.draw_string(f, q + Vector2(1, 1.5), t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(0, 0, 0, 0.75 * col.a))
	c.draw_string(f, q, t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, col)
	return w

## LÁMINA (tools/ui/lamina_hud.gd): iconos y formas en una sola imagen. Todo lo que se dibuja seguido desde la misma imagen sale en UN dibujo de la placa:
## en pantalla de juego no se usan draw_circle / draw_arc / draw_line / draw_rect sueltos (cada uno es un dibujo más) sino estas cuatro.
const LAM := preload("res://systems/ui/lamina.gd").R
static var _lam: Texture2D
static func figura(c: CanvasItem, n: String, r: Rect2, col := TEXTO) -> void:
	if _lam == null:
		_lam = load("res://systems/ui/lamina.webp")
	c.draw_texture_rect_region(_lam, r, LAM[n], col)
static func bloque(c: CanvasItem, r: Rect2, col: Color) -> void:
	figura(c, "_bloque", r, col)
static func marco(c: CanvasItem, r: Rect2, col: Color, w := 1.0) -> void:
	for q in [Rect2(r.position, Vector2(r.size.x, w)), Rect2(r.position.x, r.end.y - w, r.size.x, w), Rect2(r.position.x, r.position.y + w, w, r.size.y - w * 2.0), Rect2(r.end.x - w, r.position.y + w, w, r.size.y - w * 2.0)]:
		figura(c, "_bloque", q, col)
static func disco(c: CanvasItem, o: Vector2, r: float, col: Color) -> void:
	figura(c, "disco", Rect2(o - Vector2(r, r), Vector2(r, r) * 2.0), col)
## Aro de línea fina con su sombra (sombra = alfa del negro de atrás).
static func aro(c: CanvasItem, o: Vector2, r: float, col: Color, sombra := 0.0) -> void:
	var n := "aro_ch" if r < 36.0 else ("aro_md" if r < 66.0 else "aro_gr")
	if sombra > 0.0:
		var g := r + 1.0
		figura(c, n + "_s", Rect2(o - Vector2(g, g), Vector2(g, g) * 2.0), Color(0, 0, 0, sombra))
	figura(c, n, Rect2(o - Vector2(r, r), Vector2(r, r) * 2.0), col)

static func pinta_icono(c: CanvasItem, n: String, centro: Vector2, lado: float, col := TEXTO) -> void:
	if LAM.has(n):
		figura(c, n, Rect2(centro - Vector2(lado, lado) * 0.5, Vector2(lado, lado)), col)
		return
	var t := icono(n)
	if t:
		c.draw_texture_rect(t, Rect2(centro - Vector2(lado, lado) * 0.5, Vector2(lado, lado)), false, col)

## La foto llena `r` (recortada, sin estirar) y se funde en `c` hacia el lado del texto: `a` y `b` son cuánto tapa en el borde izquierdo y en el derecho.
static func pinta_foto(ci: CanvasItem, t: Texture2D, r: Rect2, c: Color, a: float, b: float, luz := 1.0) -> void:
	if t == null:
		return
	var ts := t.get_size()
	var e := maxf(r.size.x / ts.x, r.size.y / ts.y)
	var de := r.size / e
	ci.draw_texture_rect_region(t, r, Rect2((ts - de) * Vector2(0.5, 0.25), de), Color(luz, luz, luz))
	ci.draw_polygon(PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]), PackedColorArray([Color(c, a), Color(c, b), Color(c, b), Color(c, a)]))

## Botón de la interfaz: icono + texto. estilo: "" línea fina · "fuerte" ámbar lleno · "plano" sin borde.
static func boton(t: String, ic := "", tam := Vector2(240, 48), estilo := "", letra_t := 19) -> Button:
	var b := Button.new()
	b.text = t if ic == "" or t == "" else "  " + t
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT if ic != "" and t != "" else HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = tam
	b.add_theme_font_override("font", letra(700 if estilo == "fuerte" else 600))
	b.add_theme_font_size_override("font_size", letra_t)
	if ic != "":
		b.icon = icono(ic)
		b.add_theme_constant_override("icon_max_width", int(minf(tam.y * 0.5, 30.0)))
		if t == "":
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var f := estilo == "fuerte"
	var c := NOCHE if f else TEXTO
	for q in ["font_color", "font_hover_color", "font_focus_color", "icon_normal_color", "icon_hover_color", "icon_focus_color"]:
		b.add_theme_color_override(q, c)
	for q in ["font_pressed_color", "icon_pressed_color", "font_hover_pressed_color", "icon_hover_pressed_color"]:
		b.add_theme_color_override(q, NOCHE)
	b.add_theme_color_override("font_disabled_color", Color(SUAVE, 0.45))
	b.add_theme_color_override("icon_disabled_color", Color(SUAVE, 0.45))
	var bw := 0 if f or estilo == "plano" else 1
	b.add_theme_stylebox_override("normal", caja(FUERTE if f else Color(PIZARRA, 0.0 if estilo == "plano" else 0.92), 2, LINEA, bw))
	b.add_theme_stylebox_override("hover", caja(FUERTE.lightened(0.12) if f else Color(0.12, 0.15, 0.19, 0.95), 2, Color(FUERTE, 0.55), bw))
	b.add_theme_stylebox_override("pressed", caja(FUERTE if not f else FUERTE.darkened(0.15), 2, FUERTE, bw))
	b.add_theme_stylebox_override("disabled", caja(Color(PIZARRA, 0.45), 2, Color(LINEA, 0.12), bw))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(func(): Sfx.play_ui("ui_click", -12.0))
	return b

## Fondo de las pantallas del cuartel: una foto de un mapa, oscurecida (un solo rectángulo opaco: no cuesta más que un color liso).
static func fondo(padre: Control, foto := "mer_galeria_portada", luz := 0.3) -> void:
	var c := ColorRect.new()
	c.color = NOCHE
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	padre.add_child(c)
	var r := "res://systems/ui/fotos/%s.webp" % foto
	if not ResourceLoader.exists(r):
		return
	var t := TextureRect.new()
	t.texture = load(r)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t.modulate = Color(luz * 0.92, luz * 0.98, luz * 1.1)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padre.add_child(t)

## Foto de costado de un arma (tools/ui/iconos_armas.gd); null si no hay.
static func arma(id: String) -> Texture2D:
	var k := "arma:" + id                             # guardada: lo que se dibuja a mano (draw_texture_rect) no retiene la textura
	if not _i.has(k):
		var r := "res://systems/ui/armas/%s.webp" % id
		_i[k] = load(r) if ResourceLoader.exists(r) else null
	return _i[k]

## Encabezado común: volver · título · créditos y nivel a la derecha. Devuelve la fila (para agregarle cosas).
static func cabeza(titulo: String, volver: Callable, creditos := true) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	var b := boton("", "atras", Vector2(54, 48))
	b.pressed.connect(volver)
	h.add_child(b)
	var t := texto(titulo, 40, TEXTO, 800)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	if creditos:
		var l := texto("", 30, FUERTE, 700)
		l.name = "Creditos"
		h.add_child(l)
	return h
