extends Control
## ENCARGOS: a la izquierda, las personas (una placa con su oficio: todavía no tienen retrato; cuando haya, data/encargos.json › foto); a la derecha, lo que pide la elegida, cuánto
## llevás y qué te da. Sin class_name (paquete de código).

signal cerrar

const K := preload("res://systems/ui/kit_ui.gd")
const E := preload("res://systems/modes/encargos.gd")
static var quien := "contacto"
var _l: VBoxContainer
var _d: Control

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.make()
	K.fondo(self, "nightfall_entrada", 0.26)
	var h := K.cabeza("ENCARGOS", func(): cerrar.emit())
	h.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	h.offset_left = 48
	h.offset_right = -48
	h.offset_top = 20
	h.offset_bottom = 70
	add_child(h)
	h.get_node("Creditos").text = "%s CR" % preload("res://systems/ui/menu_principal.gd")._miles(Profile.credits)
	_l = VBoxContainer.new()
	_l.position = Vector2(48, 92)
	_l.add_theme_constant_override("separation", 10)
	add_child(_l)
	var s := E.seguido()
	if not s.is_empty():
		quien = s.q
	_d = Control.new()
	_d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_d)
	_armar()

func _notification(q: int) -> void:
	if q == NOTIFICATION_WM_GO_BACK_REQUEST and is_visible_in_tree() and not load("res://systems/ui/comprar_ui.gd").abierta():
		cerrar.emit()

func _armar() -> void:
	for n in _l.get_children() + _d.get_children():
		n.queue_free()
	for p in E.datos().gente:
		var b := Placa.new()
		b.p = p
		b.act = p.id == quien
		b.custom_minimum_size = Vector2(400, 108)
		b.pressed.connect(func():
			quien = p.id
			_armar())
		_l.add_child(b)
	var x := 480.0
	var an := size.x - x - 48.0
	if an < 200.0:
		an = 1072.0
	var pe := E.persona(quien)
	var col := E.color(pe)
	var c := Cartel.new()
	c.p = pe
	c.position = Vector2(x, 92)
	c.size = Vector2(250, 580)
	_d.add_child(c)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 9)
	v.custom_minimum_size.x = an - 316.0
	var m := PanelContainer.new()
	m.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.84), 2, K.LINEA, 1, 20, 16))
	m.position = Vector2(x + 262, 92)
	m.size = Vector2(an - 262, 580)
	m.add_child(v)
	_d.add_child(m)
	if not E.conocido(quien):
		v.add_child(K.texto("TODAVÍA NO TE CONOCE", 30, K.TEXTO, 800))
		v.add_child(_parrafo("El CONTACTO te lo presenta cuando cumplas %d de sus encargos. Vas %d." % [int(pe.abre), E.cumplidos("contacto")], 19, K.SUAVE))
		return
	var e := E.actual(quien)
	var todos := E.de(quien)
	if e.is_empty():
		v.add_child(K.texto("CUMPLISTE TODO", 34, K.VERDE, 800))
		v.add_child(_parrafo("No tengo nada más por ahora. Cuando necesite a alguien, sé a quién llamar.", 20, K.TEXTO))
	else:
		v.add_child(K.texto("ENCARGO %d DE %d" % [todos.find(e) + 1, todos.size()], 15, col, 700))
		v.add_child(K.texto(e.n, 38, K.TEXTO, 800))
		v.add_child(_parrafo("«%s»" % e.dice, 20, Color(K.TEXTO, 0.86)))
		v.add_child(_aire(4))
		var va := E.va(e)
		for j in e.pide.size():
			var r := Renglon.new()
			r.t = e.pide[j].t
			r.va = va[j]
			r.n = int(e.pide[j].n)
			r.col = col
			r.custom_minimum_size = Vector2(0, 46)
			v.add_child(r)
		v.add_child(_aire(4))
		v.add_child(K.texto("TE DA", 15, K.SUAVE, 700))
		v.add_child(_parrafo(E.premio(e), 21, K.FUERTE, 700))
		var sg: bool = E.seguido().get("id", "") == e.id
		var b := K.boton("LO VES EN LA PARTIDA" if sg else "SEGUIR ESTE EN LA PARTIDA", "listo" if sg else "vista", Vector2(330, 52), "" if sg else "fuerte", 20)
		b.name = "Seguir"
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.disabled = sg
		b.pressed.connect(func():
			E.seguir(e.id)
			_armar())
		v.add_child(b)
	var ab := Control.new()
	ab.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(ab)
	v.add_child(_parrafo("Todos los encargos cuentan a la vez, sigas el que sigas. Lo que juntás entre partidas queda aunque te bajen; traer algo o salir de cierta manera sólo cuenta si salís.", 15, K.SUAVE))

func _aire(n: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = n
	return c
func _parrafo(t: String, n: int, c: Color, peso := 500) -> Label:
	var l := K.texto(t, n, c, peso)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_constant_override("line_spacing", -1)
	return l

## Una persona en la lista.
class Placa extends BaseButton:
	var p := {}
	var act := false
	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		pressed.connect(func(): Sfx.play_ui("ui_click", -12.0))
	func _draw() -> void:
		var hay := E.conocido(p.id)
		var c := E.color(p) if hay else Color(K.SUAVE, 0.5)
		var r := Rect2(Vector2.ZERO, size)
		K.placa(self, r, Color(K.PIZARRA, 0.96) if act else Color(K.NOCHE, 0.8), c if act else Color(K.LINEA, 0.2))
		draw_rect(Rect2(0, 0, 6, size.y), c)
		K.pinta_icono(self, str(p.ico) if hay else "candado", Vector2(48, size.y * 0.5), 42, c)
		K.pinta(self, p.n, Vector2(90, 40), 27, K.TEXTO if hay else K.SUAVE, 0, 800, false)
		if not hay:
			K.pinta(self, "Te lo presenta el CONTACTO", Vector2(90, 66), 16, Color(K.SUAVE, 0.8), 0, 500, false)
			return
		var e := E.actual(p.id)
		K.pinta(self, e.n if not e.is_empty() else "Todo cumplido", Vector2(90, 64), 17, c if not e.is_empty() else K.VERDE, 0, 600, false)
		var n := E.de(p.id).size()
		var y := E.cumplidos(p.id)
		for i in n:
			draw_rect(Rect2(90 + i * 30, 80, 25, 6), c if i < y else Color(1, 1, 1, 0.14))
		if E.seguido().get("q", "") == p.id:
			K.pinta_icono(self, "vista", Vector2(size.x - 26, 26), 22, c)

## La placa grande: donde después va el retrato.
class Cartel extends Control:
	var p := {}
	var _t: Texture2D
	func _draw() -> void:
		var hay := E.conocido(p.id)
		var c := E.color(p) if hay else Color(K.SUAVE, 0.5)
		K.placa(self, Rect2(Vector2.ZERO, size), Color(K.PIZARRA, 0.95))
		var f := "res://systems/ui/fotos/%s.webp" % str(p.get("foto", ""))
		if p.has("foto") and ResourceLoader.exists(f):
			_t = load(f)
			draw_texture_rect(_t, Rect2(0, 0, size.x, size.y - 110), false)
		else:
			for i in 9:                                          # rayado fino, como la tapa de un legajo
				var y := 40.0 + i * 46.0
				draw_line(Vector2(0, y), Vector2(size.x, y - 60.0), Color(c, 0.07), 14.0)
			K.pinta_icono(self, str(p.ico) if hay else "candado", Vector2(size.x * 0.5, 220), 120, Color(c, 0.9))
		draw_rect(Rect2(0, size.y - 110, size.x, 110), Color(K.NOCHE, 0.95))
		draw_rect(Rect2(0, size.y - 110, size.x, 4), c)
		var t := str(p.n)
		var n := 38
		while K.letra(800).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x > size.x - 24.0:
			n -= 1
		K.pinta(self, t, Vector2(size.x * 0.5, size.y - 60), n, K.TEXTO if hay else K.SUAVE, 1, 800, false)
		K.pinta(self, str(p.de), Vector2(size.x * 0.5, size.y - 28), 15, K.SUAVE, 1, 500, false)
		K.placa(self, Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0), Color(c, 0.5), 1.0)

class Renglon extends Control:
	var t := ""
	var va := 0
	var n := 1
	var col := Color.WHITE
	func _draw() -> void:
		var ya := va >= n
		var c := K.VERDE if ya else col
		K.placa(self, Rect2(Vector2.ZERO, size), Color(K.PIZARRA, 0.9))
		draw_rect(Rect2(0, size.y - 4, size.x, 4), Color(1, 1, 1, 0.08))
		draw_rect(Rect2(0, size.y - 4, size.x * float(va) / maxf(n, 1.0), 4), c)
		K.pinta_icono(self, "listo" if ya else "adelante", Vector2(20, size.y * 0.5 - 2), 18, c)
		K.pinta(self, t, Vector2(40, size.y * 0.5 + 5), 19, K.SUAVE if ya else K.TEXTO, 0, 600, false)
		K.pinta(self, "%d / %d" % [va, n], Vector2(size.x - 14, size.y * 0.5 + 5), 19, c, 2, 700, false)
