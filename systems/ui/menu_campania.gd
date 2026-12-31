extends RefCounted
## LA CAMPAÑA EN EL MENÚ: los capítulos con su foto, de qué va el elegido, sus pasos con foto (se puede volver a entrar por cualquiera al que ya llegaste) y la mejor vez.
## Un capítulo nuevo es una línea en CAPS. La usa menu_principal.gd. Sin class_name (paquete de código).

const K := preload("res://systems/ui/kit_ui.gd")
const CAPS := [
	{"n": 1, "t": "LA ESTACIÓN", "foto": ["mer_estacion", "portada"], "cap": "c1", "tx": "Alguien va a vender una lista: testigos protegidos y los nombres de los nuestros. Sos Oliver. Entrás con Alex por la estación mientras Bruno y Dante caen sobre la azotea. Él cubre su lado y vos el tuyo. Si hacés ruido, vienen todos.",
		"pasos": [["La estación", "mer_estacion", "2"], ["Las cocheras", "mer_cocheras", "portada"], ["Cortar la luz", "mer_tecnica", "portada"], ["La armería", "lug", "datos"], ["La tarjeta", "mer_armeria", "portada"], ["La salida", "mer_muelles", "portada"]]},
	{"n": 2, "t": "EL BANCO", "foto": ["mer_banco", "portada"], "tx": "La caja cuarenta y siete. Falta la clave, y arriba ya saben que alguien entró."},
	{"n": 3, "t": "POR ARRIBA", "foto": ["nightfall", "alta"], "tx": "La misma noche, desde la azotea: Bruno y Dante bajan hasta presidencia."},
	{"n": 4, "t": "LA LISTA", "foto": ["lug", "presidencia"], "tx": "Dos llaves, dos personas, al mismo tiempo."}]

## Un cuadro con foto que se toca: capítulo o paso.
class Cuadro extends Button:
	var tex: Texture2D
	var t := ""
	var s := ""
	var ic := ""
	var on := false
	var no := false
	var fila := false
	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		for q in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(q, StyleBoxEmpty.new())
		button_down.connect(queue_redraw)
		button_up.connect(queue_redraw)
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var luz := 0.42 if no else (1.0 if on or button_pressed else 0.78)
		if fila:
			var f := Rect2(0, 0, size.y * 1.7, size.y)
			draw_rect(r, Color(K.PIZARRA, 0.95 if on else 0.6))
			K.pinta_foto(self, tex, f, K.NOCHE, 0.0, 0.25, luz)
			K.pinta(self, t, Vector2(f.end.x + 14, size.y * 0.5 + (0.0 if s != "" else 7.0)), 19, K.TEXTO if not no else K.SUAVE, 0, 700)
			if s != "":
				K.pinta(self, s, Vector2(f.end.x + 14, size.y * 0.5 + 19), 15, K.FUERTE if on else K.SUAVE, 0, 500)
			K.pinta_icono(self, ic, Vector2(size.x - 24, size.y * 0.5), 22, K.FUERTE if ic != "candado" else Color(K.SUAVE, 0.6))
		else:
			K.pinta_foto(self, tex, r, K.NOCHE, 0.0, 0.0, luz)
			draw_polygon(PackedVector2Array([Vector2(0, size.y * 0.4), Vector2(size.x, size.y * 0.4), size, Vector2(0, size.y)]), PackedColorArray([Color(K.NOCHE, 0), Color(K.NOCHE, 0), Color(K.NOCHE, 0.92), Color(K.NOCHE, 0.92)]))
			K.pinta(self, s, Vector2(14, size.y - 38), 15, K.FUERTE if not no else K.SUAVE, 0, 700)
			K.pinta(self, t, Vector2(14, size.y - 14), 23, K.TEXTO if not no else K.SUAVE, 0, 800)
			if no:
				K.pinta_icono(self, "candado", Vector2(size.x - 24, 24), 22, K.SUAVE)
		if on:
			K.marco(self, r, K.FUERTE, 2.0)

static func armar(menu, p: Control, sel := 0) -> void:
	var mis = load("res://systems/campania/mision.gd")
	var g: Dictionary = mis.leer()
	var c: Dictionary = CAPS[sel]
	var paso := int(g.get("paso", 0)) if sel == 0 else 0
	var hasta := maxi(int(g.get("max", 0)), paso)
	var hecho: bool = (g.get("hechos", []) as Array).any(func(x): return int(x) == int(c.n))
	# ---- los capítulos, abajo
	var f := HBoxContainer.new()
	f.add_theme_constant_override("separation", 14)
	f.anchor_top = 1.0
	f.anchor_bottom = 1.0
	f.offset_left = 48
	f.offset_top = -176
	f.offset_bottom = -32
	p.add_child(f)
	for i in CAPS.size():
		var x: Dictionary = CAPS[i]
		var b := Cuadro.new()
		b.custom_minimum_size = Vector2(208, 144)
		b.tex = menu.foto(x.foto[0], x.foto[1])
		b.t = x.t
		b.no = not x.has("cap")
		b.on = i == sel
		b.s = "CAPÍTULO %d%s" % [x.n, " · PRONTO" if b.no else (" · HECHO" if hecho and i == 0 else "")]
		b.pressed.connect(func(): menu.campania(i))
		f.add_child(b)
	# ---- de qué va
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.anchor_top = 1.0
	v.anchor_bottom = 1.0
	v.offset_left = 48
	v.offset_right = 48 + 640
	v.offset_bottom = -200
	v.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.add_child(v)
	v.add_child(K.texto("CAPÍTULO %d" % c.n, 20, K.FUERTE, 700))
	v.add_child(K.texto(c.t, 54, K.TEXTO, 800))
	var t := K.texto(c.tx, 18, K.TEXTO, 500)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = 620
	v.add_child(t)
	if not c.has("cap"):
		v.add_child(K.texto("Todavía no se puede jugar.", 18, K.SUAVE, 600))
		return
	var cfg := {"mapa": "nightfall", "modo": "campania", "n": 0, "tam": "", "variante": "", "mundo": true, "nombre": c.t, "modo_n": "CAMPAÑA · CAPÍTULO %d" % c.n, "capitulo": c.cap, "fotos": ["estacion"]}
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	var j = menu.BotonMapa.new()
	j.paquetes = menu.paquetes
	j.id = "nightfall"
	j.custom_minimum_size.x = 380
	j.texto = "EMPEZAR" if paso == 0 else "SEGUIR: %s" % str(c.pasos[paso][0]).to_upper()
	j.icono = "jugar"
	j.listo.connect(func(): menu.jugar.emit(cfg))
	h.add_child(j)
	# ---- los pasos, a la derecha
	var q := PanelContainer.new()
	q.anchor_left = 1.0
	q.anchor_right = 1.0
	q.offset_left = -48 - 400
	q.offset_right = -48
	q.offset_top = 24
	q.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.82), 2, K.LINEA, 1, 14, 12))
	p.add_child(q)
	var l := VBoxContainer.new()
	l.add_theme_constant_override("separation", 6)
	q.add_child(l)
	l.add_child(K.texto("DESDE DÓNDE", 18, K.SUAVE, 700))
	for i in c.pasos.size():
		var b := Cuadro.new()
		b.fila = true
		b.custom_minimum_size = Vector2(372, 74)
		b.tex = menu.foto(c.pasos[i][1], c.pasos[i][2])
		b.t = "%d. %s" % [i + 1, c.pasos[i][0]]
		b.no = i > hasta and not hecho
		b.on = i == paso
		b.ic = "candado" if b.no else ("jugar" if b.on else ("listo" if i < hasta or hecho else ""))
		b.s = "" if b.no else ("estás acá" if b.on and (paso > 0 or not hecho) else "volver a jugar")
		b.disabled = b.no
		b.pressed.connect(func():
			mis.anotar_en(mis.leer().merged({"paso": i}, true))
			menu.campania(sel))
		l.add_child(b)
	var m: Dictionary = g.get("mejor", {})
	if not m.is_empty():
		var a := int(m.get("alarmas", 0))
		l.add_child(K.texto("Tu mejor vez: %d:%02d · %s · %d bajas" % [int(m.seg) / 60, int(m.seg) % 60, "sin alarmas" if a == 0 else ("1 alarma" if a == 1 else "%d alarmas" % a), int(m.bajas)], 16, K.FUERTE, 600))
