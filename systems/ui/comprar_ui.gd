extends Control
## LA TARJETA DE COMPRA, una sola para todo el juego (dueño 28/12/2026: «hay cosas que compran de una… que me aparezca la cartita, seleccionar 1, 2, 3… la cantidad que quiero, y ahí que
## me salga el monto»). Ningún botón gasta créditos sin pasar por acá: qué es, cuántas, cuánto sale todo y cuánto te queda.
##   abrir(desde, {nom, txt, e (dibujo de rejilla_ui) | icono | tela, precio, max (1 = no pregunta cuántas), por + unidad («30», «balas»), hace(n) → bool, verbo, gana, puntos})
## Sin class_name (paquete de código).

const K := preload("res://systems/ui/kit_ui.gd")
const RUI := preload("res://systems/ui/rejilla_ui.gd")
const TIENDA := preload("res://systems/inventory/tienda.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
const AN := 640.0

static var _abierta: WeakRef
var d := {}
var n := 1
var _total: Control
var _si: Button
var _bot := []

static func abierta() -> bool:
	return _abierta != null and _abierta.get_ref() != null

static func abrir(desde: Node, que: Dictionary) -> Control:
	if abierta():
		_abierta.get_ref().get_parent().queue_free()
	var t: Control = load("res://systems/ui/comprar_ui.gd").new()
	t.d = que
	var cl := CanvasLayer.new()
	cl.layer = 80
	cl.add_child(t)
	desde.add_child(cl)                                    # se va con la pantalla que la abrió
	_abierta = weakref(t)
	return t

## Lo de la tienda de la extracción: munición por cajas, vendas, granadas, equipo…
static func de_tienda(desde: Node, id: String, listo := Callable(), nom := "", txt := "") -> void:
	var caja: int = TIENDA.caja_de(id)
	var tipo := "gear" if id.begins_with("eq_") else "supply"
	var e := {"t": tipo, "id": id.trim_prefix("eq_"), "n": 1} if tipo == "gear" else RUI.muestra(id)
	if tipo == "gear":
		e["dur"] = float(Gear.def(e.id).get("dur", 0))
	var entran: int = TIENDA.entran(id)
	abrir(desde, {"nom": nom if nom != "" else (str(Gear.def(e.id).name) if tipo == "gear" else RUI.nombre(id)), "txt": txt if txt != "" else "Va a tu alijo.", "e": e, "precio": TIENDA.precio(id),
		"max": 1 if tipo == "gear" else entran, "no": "EL ALIJO ESTÁ LLENO" if entran < 1 else "", "por": caja, "unidad": ("cartuchos" if id.begins_with("ammo:12ga") else "balas") if id.begins_with("ammo:") else "",
		"hace": func(c: int) -> bool:
			var bien: bool = TIENDA.comprar_n(id, c) > 0
			if bien and listo.is_valid():
				listo.call(c)
			return bien})

## Vender algo del alijo: qué es y cuánto te dan.
static func de_venta(desde: Node, e: Dictionary, listo: Callable) -> void:
	var id := str(e.id)
	var nom := str(Firearm.all_stats()[id].name) if e.t == "weapon" else (str(Gear.def(id).name) if e.t == "gear" else RUI.nombre(id))
	abrir(desde, {"nom": "Vender " + nom, "txt": "Con las piezas que lleva puestas." if e.t == "weapon" else ("Vacío." if e.t == "carg" and int(e.n) < 1 else ("Con las %d balas que tiene." % int(e.n) if e.t == "carg" else ("" if int(e.get("n", 1)) < 2 else "Las %d que tocaste." % int(e.n)))), "e": e, "precio": TIENDA.vale(e), "gana": true, "verbo": "VENDER", "ico": "moneda",
		"hace": func(_n: int) -> bool:
			var v: int = TIENDA.vender(e)
			listo.call(v)
			return v >= 0})
## Reparar una prenda.
static func de_reparar(desde: Node, p: Dictionary, listo := Callable()) -> void:
	abrir(desde, {"nom": str(Gear.def(str(p.id)).name), "txt": "Queda como nueva: aguanta %d." % int(Gear.def(str(p.id)).dur), "e": {"t": "gear", "id": str(p.id), "dur": float(p.dur), "col": str(p.get("col", "")), "n": 1}, "precio": TIENDA.costo_reparar(p), "verbo": "REPARAR", "ico": "ajustes",
		"hace": func(_n: int) -> bool:
			if not TIENDA.reparar(p):
				return false
			if listo.is_valid():
				listo.call()
			return true})

func _ready() -> void:
	name = "Tarjeta"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var f := ColorRect.new()
	f.color = Color(0, 0, 0, 0.66)
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(f)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.985), 3, K.FUERTE, 1, 24, 20))
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(p)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = AN
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	v.add_child(h)
	var fo := Control.new()
	fo.custom_minimum_size = Vector2(200 if str(d.get("e", {}).get("t", "")) == "weapon" else 124, 104)
	fo.draw.connect(func(): _foto(fo))
	h.add_child(fo)
	var w := VBoxContainer.new()
	w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	w.add_theme_constant_override("separation", 2)
	w.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(w)
	for q in [[str(d.nom), 28, K.TEXTO, 800], [str(d.get("txt", "")), 18, K.SUAVE, 500]]:
		if q[0] != "":
			var l := K.texto(q[0], q[1], q[2], q[3])
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = 100
			w.add_child(l)
	if _tope() > 1 or int(d.get("max", 1)) > 1:
		v.add_child(K.texto("¿%s?" % ("CUÁNT%s DE %d" % ["AS CAJAS" if str(d.get("unidad", "")) in ["balas", "cartuchos"] else "OS PAQUETES", int(d.por)] if int(d.get("por", 1)) > 1 else "CUÁNTAS"), 16, K.SUAVE, 700))
		var g := HBoxContainer.new()
		g.add_theme_constant_override("separation", 6)
		v.add_child(g)
		for i in 11:
			var c := i + 1
			var b := K.boton(str(c) if i < 10 else "+10", "", Vector2(0, 52), "", 21)
			b.name = "n%d" % c if i < 10 else "mas10"
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			for s in ["normal", "hover", "pressed", "disabled"]:
				var cj: StyleBoxFlat = b.get_theme_stylebox(s)
				cj.content_margin_left = 2
				cj.content_margin_right = 2
			b.pressed.connect(func():
				n = c if c <= 10 else mini(maxi(n, 0) + 10, _tope())
				_ver())
			g.add_child(b)
			_bot.append(b)
	_total = Control.new()
	_total.custom_minimum_size.y = 58
	_total.draw.connect(_pinta_total)
	v.add_child(_total)
	h = HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	var no := K.boton("NO", "cerrar", Vector2(170, 60), "", 22)
	no.name = "No"
	no.pressed.connect(cerrar)
	h.add_child(no)
	_si = K.boton(" ", str(d.get("ico", "tienda")), Vector2(0, 60), "fuerte", 24)
	_si.name = "Si"
	_si.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_si.pressed.connect(_dale)
	h.add_child(_si)
	_ver()

func cerrar() -> void:
	get_parent().queue_free()

func _notification(q: int) -> void:
	if q == NOTIFICATION_WM_GO_BACK_REQUEST:
		cerrar()

## Cuántas se pueden: las que entran y las que alcanzan.
func _tope() -> int:
	var m := int(d.get("max", 1))
	if int(d.get("precio", 0)) > 0 and not d.get("gana", false):
		m = mini(m, _plata() / int(d.precio))
	return clampi(m, 1, 99)

func _plata() -> int:
	return int(d.puntos) if d.has("puntos") else Profile.credits

func _puede() -> bool:
	return str(d.get("no", "")) == "" and (d.get("gana", false) or _plata() >= n * int(d.precio))

func _ver() -> void:
	n = clampi(n, 1, _tope())
	for i in _bot.size():
		var b: Button = _bot[i]
		var on := (n == i + 1) if i < 10 else n > 10
		b.disabled = (i + 1 > _tope()) if i < 10 else _tope() <= 10
		var cj: StyleBoxFlat = b.get_theme_stylebox("normal")
		cj.bg_color = K.FUERTE if on else Color(K.PIZARRA, 0.92)
		for c in ["font_color", "font_hover_color"]:
			b.add_theme_color_override(c, K.NOCHE if on else K.TEXTO)
		if i == 10:
			b.text = str(n) if n > 10 else "+10"
	_si.text = "  " + (str(d.no) if str(d.get("no", "")) != "" else str(d.get("verbo", "COMPRAR")) + (" %d" % n if n > 1 else ""))
	_si.disabled = not _puede()
	_total.queue_redraw()

func _pinta_total() -> void:
	var t := _total
	var pr := n * int(d.precio)
	var u := " PUNTOS" if d.has("puntos") else " CR"
	if d.has("puntos") and pr == 1:
		u = " PUNTO"
	t.draw_rect(Rect2(0, 0, t.size.x, 1), K.LINEA)
	var x := K.pinta(t, "COBRÁS" if d.get("gana", false) else "TOTAL", Vector2(0, 42), 20, K.SUAVE, 0, 700, false)
	K.pinta(t, Armory._fmt(pr) + u, Vector2(x + 14, 44), 36, K.VERDE if d.get("gana", false) else (K.FUERTE if _puede() or str(d.get("no", "")) != "" else K.ROJO), 0, 800, false)
	var por := int(d.get("por", 1))
	var falta := pr - _plata()
	var de := t.size.x
	if d.get("gana", false):
		pass
	elif falta > 0:
		K.pinta(t, "Te faltan %s" % Armory._fmt(falta), Vector2(de, 42), 20, K.ROJO, 2, 700, false)
	else:
		K.pinta(t, "Te quedan %s" % Armory._fmt(-falta), Vector2(de, 50 if por > 1 else 42), 17, K.SUAVE, 2, 600, false)
	if por > 1:
		K.pinta(t, "%d %s" % [por * n, str(d.get("unidad", ""))], Vector2(de, 26 if falta <= 0 else 20), 20, K.TEXTO, 2, 700, false)

func _foto(c: Control) -> void:
	var r := Rect2(Vector2.ZERO, c.size)
	if d.has("tela"):
		var tx: Texture2D = EQUIPO.dibujo(d.tela)
		c.draw_texture_rect_region(tx, r, Rect2(0, 0, 330, 330.0 * r.size.y / r.size.x))
	elif d.has("e"):
		RUI.pinta_objeto(c, r, d.e)
	else:
		K.bloque(c, r, Color(K.PIZARRA, 0.95))
		K.pinta_icono(c, str(d.get("icono", "tienda")), r.get_center(), 58, K.FUERTE)

func _dale() -> void:
	if not _puede():
		return
	_si.disabled = true
	var bien: bool = d.hace.call(n) != false
	Sfx.play_ui("ui_confirm" if bien else "ui_click", -6.0)
	cerrar()
