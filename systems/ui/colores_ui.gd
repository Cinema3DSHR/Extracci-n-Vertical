extends VBoxContainer
## LOS COLORES DE UNA PRENDA, debajo de la prenda (dueño 28/12/2026: «elijo el casco, el chaleco, y ahí mismo se despliegan las otras texturas… que pueda llevar un casco blanco y un chaleco
## gris, que sea individual»). Lo mismo en la extracción y en las partidas rápidas. Tocar una tela tuya la pone; una que no es tuya se ve puesta y aparece COMPRAR (con la tarjeta de siempre).
##   que = lugar del cuerpo («helmet», «vest»…) o «traje» · pieza = la que lleva ahí ({id, dur, col}) · probar(tela) muestra al operador con ésa ("" = como estaba) · listo() = cambió
## Sin class_name (paquete de código).

const K := preload("res://systems/ui/kit_ui.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
const COMPRAR := preload("res://systems/ui/comprar_ui.gd")
const NOMBRE := {"vest": "DEL CHALECO", "belt": "DEL CINTURÓN", "helmet": "DE LA CABEZA", "bolsa": "DE LA BOLSA", "ingle": "DEL CUBRE INGLE", "cuello": "DEL CUELLO", "cara": "DE LA CARA", "pack": "DE LA MOCHILA", "traje": "DEL TRAJE"}
const COLS := 4
const CORTO := 8                       ## cuántas se ven antes de MÁS COLORES

static var _todas := false

static func tiene(que: String) -> bool:
	return que == "traje" or EQUIPO.COLOR_DE.has(que)

static func actual(que: String, pieza) -> String:
	if que == "traje":
		return EQUIPO.traje()
	var c := str(pieza.get("col", "")) if pieza is Dictionary else ""
	return c if c != "" else EQUIPO.tela()

static func nuevo(que: String, pieza, probar: Callable, listo: Callable) -> Control:
	var v: VBoxContainer = load("res://systems/ui/colores_ui.gd").new()
	v.name = "Colores"
	v.add_theme_constant_override("separation", 5)
	v.add_child(K.texto("COLOR " + str(NOMBRE.get(que, "")), 14, K.FUERTE, 700))
	var g := GridContainer.new()
	g.columns = COLS
	g.add_theme_constant_override("h_separation", 5)
	g.add_theme_constant_override("v_separation", 5)
	v.add_child(g)
	var act := actual(que, pieza)
	var orden: Array = EQUIPO.telas().orden.duplicate()
	var pos := {}                                          # las tuyas primero, sin desordenar lo demás
	for i in orden.size():
		pos[orden[i]] = i + (0 if EQUIPO.tiene_tela(orden[i]) else 100)
	if pos.has(act):
		pos[act] = -1                                      # la puesta, adelante
	orden.sort_custom(func(a, b): return pos[a] < pos[b])
	var sobran := maxi(orden.size() - CORTO, 0)
	if que != "traje" and not _todas:
		orden = orden.slice(0, CORTO)
	for t in ([""] if que == "traje" else []) + orden:
		var m := Muestra.new()
		m.tela = str(t)
		m.name = "tela_" + (str(t) if str(t) != "" else "original")
		m.act = str(t) == act
		m.mia = str(t) == "" or EQUIPO.tiene_tela(str(t))
		m.custom_minimum_size = Vector2(0, 50)
		m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		m.pressed.connect(func(): _toca(v, que, pieza, str(t), probar, listo))
		g.add_child(m)
	if act == "" and (que == "traje" or sobran < 1):
		return v
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 5)
	v.add_child(h)
	if que != "traje" and sobran > 0:
		var mas := K.boton("MENOS" if _todas else "MÁS COLORES (%d)" % sobran, "", Vector2(0, 40), "", 15)
		mas.name = "Mas"
		mas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mas.pressed.connect(func():
			_todas = not _todas
			listo.call())
		h.add_child(mas)
	if act != "":
		var b := K.boton("ESTE COLOR EN TODO", "", Vector2(0, 40), "", 15)
		b.name = "EnTodo"
		b.pressed.connect(func():
			EQUIPO.pintar_todo(act)
			listo.call())
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)
	return v

static func _toca(v: Control, que: String, pieza, t: String, probar: Callable, listo: Callable) -> void:
	if t == "" or EQUIPO.tiene_tela(t):
		EQUIPO.pintar(que, pieza, t)
		if probar.is_valid():
			probar.call("")
		listo.call()
		return
	if probar.is_valid():                                  # se la prueba puesta; el botón que aparece abre la tarjeta
		probar.call(t)
	var f: Dictionary = EQUIPO.telas().telas[t]
	for m in v.get_child(1).get_children():
		m.prueba = m.tela == t
		m.queue_redraw()
	var b: Button = v.get_node_or_null("Comprar")
	if b:
		v.remove_child(b)
		b.queue_free()
	b = K.boton("COMPRAR %s · %s CR" % [f.nombre, Armory._fmt(int(f.precio))], "tienda", Vector2(0, 46), "fuerte", 16)
	b.name = "Comprar"
	b.pressed.connect(func():
		COMPRAR.abrir(v, {"nom": "Tela " + str(f.nombre).capitalize(), "txt": "Se paga una vez y sirve para el traje y para cualquier prenda, en la extracción y en las partidas rápidas.",
			"tela": t, "precio": int(f.precio), "hace": func(_n: int) -> bool:
				if not EQUIPO.comprar_tela(t):
					return false
				if probar.is_valid():
					probar.call("")
				EQUIPO.pintar(que, pieza, t)
				listo.call()
				return true}))
	v.add_child(b)
	v.move_child(b, 2)                                     # debajo de las muestras

class Muestra extends BaseButton:
	var tela := ""
	var act := false
	var mia := true
	var prueba := false
	var _t: Texture2D
	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_filter = Control.MOUSE_FILTER_PASS
		pressed.connect(func(): Sfx.play_ui("ui_click", -13.0))
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if tela != "":
			_t = load("res://assets/equipo/camo_%s.webp" % tela)
			draw_texture_rect_region(_t, r, Rect2(0, 0, 330, 330.0 * size.y / size.x), Color.WHITE if mia or prueba else Color(0.5, 0.5, 0.5))
		else:
			K.bloque(self, r, Color(0.10, 0.12, 0.15))
		K.bloque(self, Rect2(0, size.y - 18, size.x, 18), Color(0, 0, 0, 0.66))
		var n := "ORIGINAL" if tela == "" else str(EQUIPO.telas().telas[tela].nombre)
		var f := K.letra(600)
		while n.length() > 3 and f.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x > size.x - 8:
			n = n.left(-1)
		K.pinta(self, n, Vector2(4, size.y - 5), 12, K.TEXTO, 0, 600, false)
		if not mia:
			K.pinta_icono(self, "candado", Vector2(11, 14), 14, K.FUERTE)
			K.pinta(self, Armory._fmt(int(EQUIPO.telas().telas[tela].precio)), Vector2(size.x - 5, 19), 14, K.FUERTE, 2, 700)
		K.marco(self, r, K.VERDE if prueba else (K.FUERTE if act else Color(K.LINEA, 0.25)), 3.0 if act or prueba else 1.0)
