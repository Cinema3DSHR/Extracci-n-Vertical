extends Control
## LA TARJETA AL ENTRAR (dueño 30/12/2026: «justo yo entro en el juego, me sale tipo una pantallita que yo lo puedo cerrar… no un anuncio que me moleste»): qué equipo hay
## hoy y en qué parte del edificio (systems/modes/dia.gd › LUGARES), y lo que te hayan mandado. Sale UNA vez por día, sólo en la portada; se cierra con la X o tocando afuera
## y se vuelve a ver desde la campana. Nunca aparece mientras se prepara el equipo ni jugando. Sin class_name (paquete de código).
const K := preload("res://systems/ui/kit_ui.gd")
const RUI := preload("res://systems/ui/rejilla_ui.gd")
const DIA := preload("res://systems/modes/dia.gd")
const RUTA := "user://anuncio.cfg"
const FOTO := {"t04_e": "lug_casino", "t25_o": "lug_casino", "banco": "mer_banco_portada", "t15_e": "lug_financiera", "t25_e": "lug_penthouse", "t24_o": "lug_presidencia",
	"subte": "mer_estacion_portada", "electronica": "mer_electronica_portada", "laboratorio": "mer_laboratorio_portada", "cine": "mer_cine_portada", "super": "mer_super_portada",
	"galeria_o": "mer_galeria_portada", "t02_o": "lug_hotel", "t07_o": "lug_hotel", "t10_o": "lug_deptos", "t12_o": "lug_deposito", "t14_o": "lug_datos", "t17_o": "lug_restaurante",
	"t18_e": "lug_datos", "t21_e": "lug_clinica"}
const MUESTRA := {"negro": ["eq_helmet_8@0@negro", "eq_vest_6@0@negro"], "nivel4": ["eq_helmet_7", "eq_vest_4"], "armas": ["w_m4a1"], "piezas": ["pz_mira_term", "pz_silenciador_q"], "balas": ["ammo_556_ap", "ammo_762x39_ap"]}
const ANCHO := 560.0
static var regalos: Array = []                 ## lo que mandó el servidor y todavía no se vio
var menu

## Desde la portada: si hoy todavía no se vio o hay un regalo.
static func al_entrar(m) -> void:
	var visto := FileAccess.get_file_as_string(RUTA) if FileAccess.file_exists(RUTA) else ""
	if regalos.is_empty() and (visto == DIA.fecha() or DIA.hoy().get("lugar", {}).is_empty()):
		return
	mostrar(m)

static func mostrar(m) -> void:
	for x in m.get_children():
		if x.name == "Anuncio":
			x.free()
	var a: Control = load("res://systems/ui/anuncio.gd").new()
	a.name = "Anuncio"
	a.menu = m
	m.add_child(a)

func cerrar() -> void:
	regalos.clear()
	var f := FileAccess.open(RUTA, FileAccess.WRITE)
	if f:
		f.store_string(DIA.fecha())
	queue_free()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		cerrar()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var v := ColorRect.new()                                       # atrás, un poco más oscuro
	v.color = Color(0, 0, 0, 0.55)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	var c := PanelContainer.new()
	c.name = "Tarjeta"
	c.add_theme_stylebox_override("panel", K.caja_viva(K.NOCHE, K.FUERTE, 10, 0, 0))
	cc.add_child(c)
	var l := VBoxContainer.new()
	l.add_theme_constant_override("separation", 0)
	c.add_child(l)
	var hoy: Dictionary = DIA.hoy()
	if not hoy.get("lugar", {}).is_empty():
		var t := Lugar.new()
		t.d = hoy.lugar
		t.custom_minimum_size = Vector2(ANCHO, 236)
		l.add_child(t)
	var m := MarginContainer.new()
	for k in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + k, 18)
	l.add_child(m)
	var x := VBoxContainer.new()
	x.add_theme_constant_override("separation", 10)
	m.add_child(x)
	if not hoy.get("lugar", {}).is_empty():
		x.add_child(_renglon(str(hoy.lugar.t) + " No sos el único que lo sabe.", K.TEXTO))
		x.add_child(_renglon("%s. %s" % [str(hoy.n).capitalize(), hoy.t], K.SUAVE))
	for r in regalos:
		x.add_child(_renglon(str(r), K.VERDE))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	x.add_child(h)
	var b := K.boton("CERRAR", "", Vector2(150, 52), "", 20)
	b.name = "Cerrar"
	b.pressed.connect(cerrar)
	h.add_child(b)
	b = K.boton("IR A EXTRACCIÓN", "mochila", Vector2(0, 52), "fuerte", 20)
	b.name = "Ir"
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func():
		cerrar()
		menu.torre())
	h.add_child(b)
	var eq := Control.new()                                         # la X, arriba a la derecha de la tarjeta
	eq.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(eq)
	b = K.boton("", "cerrar", Vector2(56, 56))
	b.name = "X"
	b.anchor_left = 1.0
	b.anchor_right = 1.0
	b.offset_left = -64
	b.offset_right = -8
	b.offset_top = 8
	b.offset_bottom = 64
	b.pressed.connect(cerrar)
	eq.add_child(b)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.18)

func _renglon(t: String, col: Color) -> Label:
	var l := K.texto(t, 18, col, 500)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = ANCHO - 36.0
	return l

## La foto del lugar, qué hay y dónde.
class Lugar extends Control:
	var d := {}
	var f: Texture2D                                                    # guardada: lo dibujado a mano no retiene la textura
	var _ics := []
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var r := "res://systems/ui/fotos/%s.webp" % FOTO.get(str(d.en), "nightfall_entrada")
		if f == null and ResourceLoader.exists(r):
			f = load(r)
		if f != null:
			var s := f.get_size()
			var al := s.x * size.y / size.x
			draw_texture_rect_region(f, Rect2(Vector2.ZERO, size), Rect2(0, (s.y - al) * 0.5, s.x, al))
		var y := size.y * 0.35                                          # se oscurece hacia abajo, donde va lo escrito
		draw_polygon(PackedVector2Array([Vector2(0, y), Vector2(size.x, y), size, Vector2(0, size.y)]), PackedColorArray([Color(K.NOCHE, 0), Color(K.NOCHE, 0), K.NOCHE, K.NOCHE]))
		var x := size.x - 18.0
		for id in MUESTRA.get(str(d.id), []):
			var ic: Texture2D = RUI.icono(id)
			_ics.append(ic)
			if ic != null:
				var k := minf(170.0 / ic.get_width(), 92.0 / ic.get_height())
				var t := ic.get_size() * k
				x -= t.x
				draw_texture_rect(ic, Rect2(Vector2(x, size.y - 14.0 - t.y), t), false)
				x -= 12.0
		K.pinta(self, "HOY EN MERIDIANO", Vector2(18, 30), 16, K.TEXTO, 0, 700)
		K.pinta(self, str(d.n), Vector2(18, size.y - 44), 38, K.FUERTE, 0, 800)
		K.pinta(self, "%s · %s" % [d.donde, d.piso], Vector2(18, size.y - 14), 22, K.TEXTO, 0, 700)
