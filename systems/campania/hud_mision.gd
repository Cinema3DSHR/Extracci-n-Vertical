extends "res://systems/ui/hud_incursion.gd"
## PANTALLA de la campaña: lo que hay que hacer y a cuántos metros, lo que se dice (abajo, en letra), quién está sospechando, cómo está Alex, y el cartel para volver a
## intentar desde el punto de control. Sin reloj ni plata. Sin class_name (paquete de código).

const COL := {"oliver": Color(0.86, 0.90, 0.95), "alex": Color(0.55, 0.80, 1.0), "bruno": Color(0.70, 0.88, 0.62), "dante": Color(0.93, 0.76, 0.50)}
const COL_MERC := Color(0.95, 0.52, 0.45)
const VOZ := preload("res://systems/campania/voces.gd")

var _sub := []                           ## [quién, col, renglones, s]
var _dest := ""
var _arranco := false
var _espera := 0.35
var _telon: ColorRect
var _dist := 0
var _cartel: Control

func _ready() -> void:
	super._ready()
	_avisos = []
	_consigna = ["", 0.0]
	p.voces.subtitulo.connect(func(q: String, t: String, s: float):
		_sub = [VOZ.NOMBRE[q], COL.get(q, COL_MERC), _cortar(t), s + 0.5])
	p.cambio_paso.connect(func(i: int): _dest = str(p.pasos[i].tx))
	p.cayo_oliver.connect(_volver_a)
	_telon = ColorRect.new()
	_telon.color = Color.BLACK
	_telon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_telon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_telon.modulate.a = 0.0
	_telon.visible = false
	juego.hud_layer.add_child(_telon)

func _cortar(t: String) -> Array:
	var l := []
	var r := ""
	for w in t.split(" "):
		if r.length() + w.length() > 62:
			l.append(r)
			r = ""
		r += ("" if r == "" else " ") + w
	l.append(r)
	return l

func _process(dt: float) -> void:
	super._process(dt)
	if not _arranco:
		_espera -= dt
		if _espera <= 0.0:
			_arranco = true
			p.empezar()
			_avisos = [["%s" % ("CAPÍTULO 1 · LA ESTACIÓN" if p.paso == 0 else "PUNTO DE CONTROL"), K.FUERTE, 4.5]]
	if not _sub.is_empty():
		_sub[3] -= dt
		if _sub[3] <= 0.0:
			_sub = []
	if p.paso >= 0 and p.yo.a != null and is_instance_valid(p.yo.a):
		var q: Vector3 = p.pasos[p.paso].p
		var d := int(p.yo.pos().distance_to(q))
		if d != _dist:
			_dist = d
			_fijo.queue_redraw()

func _encargo(_cam: Camera3D) -> void:
	pass

func _dibuja_fijo() -> void:
	if _final or p.paso < 0 or _dest == "":
		return
	var cx := size.x * 0.5
	var w: float = K.letra(700).get_string_size(_dest, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	K.bloque(_fijo, Rect2(cx - w * 0.5 - 18, 8, w + 36, 48), Color(K.NOCHE, 0.62))
	K.bloque(_fijo, Rect2(cx - w * 0.5 - 18, 56, w + 36, 1), K.LINEA)
	K.pinta(_fijo, _dest, Vector2(cx, 30), 20, K.TEXTO, 1, 700)
	K.pinta(_fijo, "%s   ·   %d m" % [_amb, _dist], Vector2(cx, 49), 15, K.SUAVE, 1, 500)

func _draw() -> void:
	super._draw()
	if _final or p.yo.a == null or not is_instance_valid(p.yo.a) or p.paso < 0:
		return
	var s := size
	var cx := s.x * 0.5
	var cam: Camera3D = juego.camera
	if _panel == null:
		if p.usables.is_empty():
			_marca(cam, p.pasos[p.paso].p + Vector3(0, 1.4, 0), "", K.FUERTE, {}, "bandera")
		for x in p.usables:
			if _panel == null:
				_marca(cam, x.p + Vector3(0, 1.3, 0), "", K.VERDE, {}, "rayo")
	# ---- Alex: dónde está; en rojo si cayó
	var al = p.alex
	var qa: Vector3 = al.pos() + Vector3(0, 1.0 if al.caido else 2.05, 0)
	if al.caido:
		_marca(cam, qa, "", K.ROJO, {}, "reanimar")
	elif not cam.is_position_behind(qa) and al.pos().distance_to(p.yo.pos()) > 1.2 and p.yo.a.apunta_mira < 0.5:
		K.pinta(self, "ALEX", cam.unproject_position(qa), 14, Color(COL.alex, 0.75), 1, 600)
	# ---- quién sospecha: un arco que se llena sobre su cabeza (sólo si se lo ve)
	for b in p._mercs:
		if b.afuera or not b.vivo or not b.a.visible or (b.sos < 0.08 and b.est == "calma"):
			continue
		var h: Vector3 = b.ojo() + Vector3(0, 0.45, 0)
		if cam.is_position_behind(h) or b.pos().distance_to(p.yo.pos()) > 40.0 or not p.torre.linea(p.yo.ojo(), b.ojo()):
			continue
		var o := cam.unproject_position(h)
		var c: Color = K.ROJO if b.est == "alarma" else K.FUERTE
		draw_arc(o, 10.0, -PI * 0.5, PI * 1.5, 24, Color(0, 0, 0, 0.55), 5.0, true)
		draw_arc(o, 10.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(b.sos, 0.0, 1.0), 24, c, 3.0, true)
		K.pinta(self, "!" if b.est == "alarma" else "?", o + Vector2(0, 5), 14, c, 1, 800)
	if p.en_alarma():
		K.pinta(self, "TE BUSCAN", Vector2(cx, 80), 18, K.ROJO, 1, 700)
	if p.estado_oliver == "caido":
		K.pinta(self, "HERIDO  ·  ALEX VA POR VOS", Vector2(cx, s.y * 0.40), 28, K.ROJO, 1, 700)
		K.bloque(self, Rect2(cx - 120, s.y * 0.42, 240, 6), Color(0, 0, 0, 0.6))
		K.bloque(self, Rect2(cx - 120, s.y * 0.42, 240 * clampf(p._levanta / 4.0, 0.0, 1.0), 6), K.VERDE)
	# ---- lo que se dice
	if not _sub.is_empty() and _panel == null:
		var y: float = s.y * 0.765 - (_sub[2].size() - 1) * 23.0
		K.pinta(self, _sub[0], Vector2(cx, y - 22), 14, _sub[1], 1, 700)
		for l in _sub[2]:
			K.pinta(self, l, Vector2(cx, y), 20, K.TEXTO, 1, 600)
			y += 23.0

func _reloj() -> String:
	return ""

func volvio() -> void:
	super.volvio()
	_cartel = null

## Se terminó el intento: se va a negro y se elige.
func _volver_a() -> void:
	if _cartel != null:
		return
	cerrar_panel()
	_caido = {}
	_cartel = Control.new()
	_cartel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cartel.mouse_filter = Control.MOUSE_FILTER_STOP
	juego.hud_layer.add_child(_cartel)
	juego.hud.visible = false
	var f := ColorRect.new()
	f.color = Color(0.01, 0.015, 0.02)
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cartel.add_child(f)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.grow_vertical = Control.GROW_DIRECTION_BOTH
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	_cartel.add_child(v)
	var t := K.texto("OLIVER NO CONTESTA", 52, K.ROJO, 800)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var u := K.texto(str(p.pasos[p.paso].tx), 21, K.SUAVE, 500)
	u.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(u)
	var b := K.boton("REINTENTAR", "cambiar", Vector2(420, 70), "fuerte", 26)
	b.name = "Reintentar"
	b.pressed.connect(func():
		_cartel.queue_free()
		_cartel = null
		juego.hud.visible = true
		p.reintentar())
	v.add_child(b)
	var b2 := K.boton("SALIR AL MENÚ", "salir", Vector2(420, 58), "", 22)
	b2.pressed.connect(func(): juego.match_over.emit({"result": "menu"}))
	v.add_child(b2)

func _termino(r: Dictionary) -> void:
	_caido = {}
	cerrar_panel()
	_plano.visible = false
	Sfx.play_ui("cine_win", -6.0)
	_final = Control.new()
	_final.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_final.mouse_filter = Control.MOUSE_FILTER_STOP
	juego.hud_layer.add_child(_final)
	juego.hud.visible = false
	K.fondo(_final, "nightfall_portada", 0.34)
	var v := VBoxContainer.new()
	v.position = Vector2(72, 90)
	v.add_theme_constant_override("separation", 8)
	_final.add_child(v)
	v.add_child(K.texto("CAPÍTULO 1", 26, K.SUAVE, 700))
	v.add_child(K.texto("ADENTRO DEL BANCO", 64, K.FUERTE, 800))
	for q in [["Tiempo", "%d:%02d" % [r.segundos / 60, r.segundos % 60]], ["Bajas tuyas", str(r.bajas)], ["Bajas de Alex", str(r.alex)],
			["Alarmas", "Ninguna" if r.alarmas == 0 else str(r.alarmas)], ["Intentos", str(r.intentos + 1)]]:
		var f := HBoxContainer.new()
		var a := K.texto(q[0], 23, K.SUAVE, 500)
		a.custom_minimum_size.x = 220
		f.add_child(a)
		f.add_child(K.texto(q[1], 23, K.VERDE if q[1] == "Ninguna" else K.TEXTO, 700))
		v.add_child(f)
	var c := K.texto("CONTINUARÁ  ·  CAPÍTULO 2, LAS OFICINAS DEL BANCO", 20, K.TEXTO, 600)
	v.add_child(c)
	var b := K.boton("SALIR AL MENÚ", "salir", Vector2(360, 62), "fuerte", 22)
	b.pressed.connect(func(): juego.match_over.emit({"result": "menu"}))
	v.add_child(b)
