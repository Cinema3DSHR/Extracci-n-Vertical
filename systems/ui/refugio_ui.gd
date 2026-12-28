extends Control
## TU REFUGIO: tres cuartos, uno al lado del otro. Cada uno muestra su foto, qué te da hoy, qué sigue, qué objetos pide (los que tenés, en verde) y el botón para mejorarlo.
## Sin class_name (paquete de código).

signal cerrar

const K := preload("res://systems/ui/kit_ui.gd")
const R := preload("res://systems/modes/refugio.gd")
const RUI := preload("res://systems/ui/rejilla_ui.gd")
const ROM := ["", "I", "II", "III"]
var _f: HBoxContainer
var _cr: Label
var _av: Label
var _brilla := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.make()
	K.fondo(self, "mer_cocheras_portada", 0.2)
	var h := K.cabeza("TU REFUGIO", func(): cerrar.emit())
	h.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	h.offset_left = 48
	h.offset_right = -48
	h.offset_top = 20
	h.offset_bottom = 70
	add_child(h)
	_cr = h.get_node("Creditos")
	_av = K.texto("Lo que traés de MERIDIANO no es sólo para vender: con eso se arma tu lugar.", 18, K.SUAVE, 500)
	_av.position = Vector2(118, 68)
	add_child(_av)
	_f = HBoxContainer.new()
	_f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_f.offset_left = 48
	_f.offset_right = -48
	_f.offset_top = 104
	_f.offset_bottom = -26
	_f.add_theme_constant_override("separation", 16)
	add_child(_f)
	_armar()

func _notification(q: int) -> void:
	if q == NOTIFICATION_WM_GO_BACK_REQUEST and is_visible_in_tree() and not load("res://systems/ui/comprar_ui.gd").abierta():
		cerrar.emit()

func _armar() -> void:
	_cr.text = "%s CR" % preload("res://systems/ui/menu_principal.gd")._miles(Profile.credits)
	for n in _f.get_children():
		n.queue_free()
	for c in R.datos():
		_f.add_child(_cuarto(c))

func _cuarto(c: Dictionary) -> Control:
	var id := str(c.id)
	var n := R.nivel(id)
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.clip_contents = true
	p.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.9), 2, K.FUERTE if _brilla == id else K.LINEA, 1, 0, 0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	p.add_child(v)
	var t := Tapa.new()
	t.c = c
	t.n = n
	t.custom_minimum_size = Vector2(0, 150)
	v.add_child(t)
	var mg := MarginContainer.new()
	for q in ["left", "right", "top", "bottom"]:
		mg.add_theme_constant_override("margin_" + q, 16 if q in ["left", "right"] else 12)
	mg.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(mg)
	var w := VBoxContainer.new()
	w.add_theme_constant_override("separation", 6)
	mg.add_child(w)
	w.add_child(K.texto("HOY", 14, K.SUAVE, 700))
	w.add_child(_parrafo(str(c.niveles[n - 1].da) if n > 0 else "Vacío. Todavía no te da nada.", 18, K.VERDE if n > 0 else K.SUAVE))
	if id == "enfermeria" and R.hay_diario():
		var b := K.boton("RETIRAR LO DE HOY", "bajar", Vector2(0, 44), "", 18)
		b.name = "Retirar"
		b.pressed.connect(func():
			var q := R.retirar()
			_decir("Al alijo: " + ", ".join(q.keys().map(func(i): return "%s ×%d" % [RUI.nombre(i), int(q[i])])))
			_armar())
		w.add_child(b)
	var m := R.sigue(id)
	var ab := Control.new()
	ab.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if m.is_empty():
		w.add_child(ab)
		w.add_child(K.texto("COMPLETO", 26, K.VERDE, 800))
		return p
	var li := ColorRect.new()
	li.color = K.LINEA
	li.custom_minimum_size.y = 1
	w.add_child(li)
	w.add_child(K.texto("SIGUE  %s · %s" % [ROM[n + 1], m.n], 19, K.FUERTE, 700))
	w.add_child(_parrafo(str(m.da), 17, K.TEXTO))
	w.add_child(ab)
	var g := HBoxContainer.new()
	g.add_theme_constant_override("separation", 8)
	w.add_child(g)
	for i in m.pide:
		var q := Cosa.new()
		q.id = i
		q.n = int(m.pide[i])
		q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		q.custom_minimum_size = Vector2(0, 104)
		g.add_child(q)
	var no := R.falta(id)
	var b2 := K.boton("MEJORAR · %s CR" % preload("res://systems/ui/menu_principal.gd")._miles(int(m.cr)) if no == "" else "%s · %s CR" % [no.to_upper(), preload("res://systems/ui/menu_principal.gd")._miles(int(m.cr))],
		"listo" if no == "" else "candado", Vector2(0, 54), "fuerte" if no == "" else "", 19)
	b2.name = "Mejorar"
	b2.disabled = no != ""
	b2.pressed.connect(func():
		load("res://systems/ui/comprar_ui.gd").abrir(self, {"nom": "%s · %s" % [c.n, m.n], "txt": "%s Se usan también las cosas que pide." % str(m.da), "icono": "cuartel", "precio": int(m.cr), "verbo": "MEJORAR", "ico": "listo", "hace": func(_n: int) -> bool:
			if not R.mejorar(id):
				return false
			_brilla = id
			_decir("%s · %s: listo." % [c.n, m.n])
			_armar()
			return true}))
	w.add_child(b2)
	return p

func _decir(t: String) -> void:
	_av.text = t
	_av.add_theme_color_override("font_color", K.VERDE)

func _parrafo(t: String, n: int, c: Color) -> Label:
	var l := K.texto(t, n, c, 500)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_constant_override("line_spacing", -2)
	return l

class Tapa extends Control:
	var c := {}
	var n := 0
	var _t: Texture2D                      ## guardada: si no, se libera antes de dibujarse y queda en blanco
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		K.placa(self, r, K.PIZARRA)
		var f := "res://systems/ui/fotos/%s.webp" % c.foto
		if ResourceLoader.exists(f):                       # recortada a lo ancho; apagada mientras no haya nada
			_t = load(f)
			var t := _t
			var al := t.get_width() * size.y / maxf(size.x, 1.0)
			K.recorte(self, t, K.contorno(r), r, Rect2(0, (t.get_height() - al) * 0.5, t.get_width(), al), Color(1, 1, 1) if n > 0 else Color(0.32, 0.34, 0.38))
		draw_colored_polygon(K.contorno(Rect2(0, size.y - 62, size.x, 62), K.CORTE, false, true), Color(K.NOCHE, 0.78))
		K.pinta_icono(self, c.ico, Vector2(32, size.y - 31), 32, K.FUERTE if n > 0 else K.SUAVE)
		K.pinta(self, c.n, Vector2(60, size.y - 27), 28, K.TEXTO, 0, 800, false)
		K.pinta(self, c.lema, Vector2(60, size.y - 9), 14, K.SUAVE, 0, 500, false)
		for i in 3:
			var q := Rect2(size.x - 100 + i * 28, size.y - 40, 22, 10)
			draw_rect(q, K.FUERTE if i < n else Color(1, 1, 1, 0.16))

class Cosa extends Control:
	var id := ""
	var n := 1
	func _draw() -> void:
		var hay := Profile._stash_have(id)
		var ok := hay >= n
		K.placa(self, Rect2(Vector2.ZERO, size), Color(K.PIZARRA, 0.95), Color(K.VERDE if ok else K.LINEA, 0.6 if ok else 0.25))
		var t := RUI.icono(id)
		if t != null:
			var e := minf((size.x - 16.0) / t.get_width(), 44.0 / t.get_height())
			draw_texture_rect(t, Rect2(Vector2(size.x * 0.5, 30) - t.get_size() * e * 0.5, t.get_size() * e), false, Color.WHITE if ok else Color(1, 1, 1, 0.55))
		K.pinta(self, "%d / %d" % [mini(hay, n), n], Vector2(size.x * 0.5, 71), 18, K.VERDE if ok else K.TEXTO, 1, 700, false)
		var s := RUI.nombre(id)
		var k := 14
		while K.letra(500).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, k).x > size.x - 8.0 and k > 10:
			k -= 1
		if K.letra(500).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, k).x > size.x - 8.0:
			s = s.get_slice(" ", 0) + " " + s.get_slice(" ", 1) if s.get_slice_count(" ") > 2 else s.get_slice(" ", 0)
		K.pinta(self, s, Vector2(size.x * 0.5, 92), k, K.SUAVE, 1, 500, false)
