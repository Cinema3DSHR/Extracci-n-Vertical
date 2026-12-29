extends VBoxContainer
## LOS CARGADORES DE UN ARMA, en la hoja del arma (PREPARAR EQUIPO › tocar el arma). Dueño 28 y 29/12/2026: «compro munición y los cargo; uno va en el fusil, el resto en el chaleco…» ·
## «al vaciarlo desaparece… es una pieza más; puedo llevar uno de 60 con 40; quiero descargar y quitar el del fusil también; descargarlos o cargarlos y así pongo las municiones que más quiero».
## Cuatro lugares: EN EL ARMA · CHALECO (los que usa RECARGAR) · MOCHILA · ALIJO. Se toca un cargador y abajo está todo lo que se puede hacer con él: a dónde va y cuántas balas lleva. La
## bala es la elegida a la derecha (systems/ui/banco_armas.gd). Las reglas viven en systems/inventory/{mis_cargadores,cargadores,rejilla}.gd. En la escopeta y el revólver no hay cargador:
## son cartucheras. Sin class_name (paquete de código).

const K := preload("res://systems/ui/kit_ui.gd")
const REJ := preload("res://systems/inventory/rejilla.gd")
const RUI := preload("res://systems/ui/rejilla_ui.gd")
const CARG := preload("res://systems/inventory/cargadores.gd")
const MC := preload("res://systems/inventory/mis_cargadores.gd")
const CDIB := preload("res://systems/ui/cargador_dib.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const COMPRAR := preload("res://systems/ui/comprar_ui.gd")
const LUGARES := {"mano": ["vest", "belt"], "lejos": ["bolsa", "pack", "caja"], "alijo": ["alijo"]}

signal dice(t: String)
signal comprar                        ## el «+» del alijo: ver los cargadores que hay para esta arma

var arma := ""
var _sel := []                       ## el que se tocó: ["arma", arma] · ["alijo", índice] · [contenedor, casilla]

func _init() -> void:
	add_theme_constant_override("separation", 6)

func _lleva() -> bool:
	return arma in [str(Profile.equipped.get("primary", "")), str(Profile.equipped.get("secondary", ""))]
static func donde(l: Array) -> String:
	if l.is_empty():
		return ""
	if str(l[0]) in ["arma", "alijo"]:
		return str(l[0])
	return "mano" if str(l[0]) in CARG.A_MANO else "lejos"

func refrescar() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	if arma == "":
		return
	if not _sel.is_empty():
		var e := MC.en(_sel)
		if e.is_empty() and donde(_sel) != "arma" or donde(_sel) == "arma" and _sel[1] != arma or not e.is_empty() and not CARG.va_con(str(e.id), arma):
			_sel = []
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	add_child(h)
	var p := Puesto.new()
	p.arma = arma
	p.sel = donde(_sel) == "arma"
	p.name = "Puesto"
	p.custom_minimum_size = Vector2(142, 158)
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.tocado.connect(func(): tocar(["arma", arma]))
	h.add_child(p)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	h.add_child(v)
	if _lleva():
		v.add_child(_tira("mano"))
	else:
		v.add_child(K.texto("Tocá LLEVAR ÉSTA para pasar %s al chaleco." % ("cargadores" if MC.fisica(arma) else "cartuchos"), 16, K.SUAVE, 600))
	var h2 := HBoxContainer.new()
	h2.add_theme_constant_override("separation", 14)
	v.add_child(h2)
	for d in (["lejos"] if _lleva() else []) + (["alijo"] if MC.fisica(arma) else []):
		var t := _tira(d)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h2.add_child(t)
	_botones()

func tocar(l: Array) -> void:
	_sel = [] if _sel == l else l
	Sfx.play_ui("ui_click", -13.0)
	refrescar()

# ------------------------------------------------------------------------------------------------ qué se puede hacer con el elegido

func _botones() -> void:
	var e := MC.en(_sel)
	var fis: bool = MC.fisica(arma)
	var bala := Profile.ammo_type(arma)
	var nb := PZ.nombre_bala(arma, bala)
	var hay := REJ.en_alijo(CARG.id_de(arma, bala))
	var f1 := _fila()
	var f2 := _fila()
	if _sel.is_empty():
		var b := _b(f1, "Llenar", "LLENAR TODO", "recargar", llenar, true, faltan() > 0)
		b.size_flags_stretch_ratio = 0.8
		var t := "%s: %d sueltas en el alijo. " % [nb, hay]
		if hay <= 0:
			t = "No te quedan %s sueltas: compralas a la derecha. " % nb.to_lower()
		_txt(f1, t + ("Tocá un cargador para llenarlo, vaciarlo o cambiarlo de lugar." if fis else "Tocá los de adentro o una cartuchera para llenarla o vaciarla."), K.ROJO if hay <= 0 and faltan() > 0 else K.TEXTO)
		f2.queue_free()
		return
	var d := donde(_sel)
	if e.is_empty():                                          # el arma sin cargador
		_txt(f1, "El arma no tiene cargador puesto. Tocá uno de los tuyos y apretá PONER EN EL ARMA.", K.FUERTE)
		f2.queue_free()
		return
	if fis:
		if d == "arma":
			_b(f1, "Sacar", "SACARLO", "caja", func(): _a("alijo"))
		else:
			_b(f1, "Poner", "PONER EN EL ARMA", "fusil", func(): _a("arma"), true)
	if _lleva() and d != "arma":
		if d != "mano":
			_b(f1, "AlChaleco", "AL CHALECO", "recargar", func(): _a("mano"), not fis)
		if d != "lejos":
			_b(f1, "ALaMochila", "A LA MOCHILA", "mochila", func(): _a("lejos"))
	if d in ["mano", "lejos"]:
		_b(f1, "AlAlijo", "AL ALIJO", "caja", func(): _a("alijo"))
	var n := int(e.n)
	var cab: int = MC.cabe(_sel)
	var paso := 1 if cab <= 12 else 5
	var otra: bool = n > 0 and CARG.tipo(str(e.id)) != bala
	_b(f2, "Menos", "−%d" % paso, "", func(): _sacar(paso), false, n > 0)
	_txt(f2, "%d de %d\n%s" % [n, cab, PZ.nombre_bala(arma, CARG.tipo(str(e.id))) if n > 0 else "vacío"], K.TEXTO, true)
	_b(f2, "Mas", "+%d" % paso, "", func(): _meter(paso), false, otra or n < cab)
	var ll := _b(f2, "LlenarUno", ("CAMBIAR A %s" if otra else "LLENAR · %s") % nb.to_upper(), "recargar", func(): _meter(-1), n <= 0 or otra, otra or n < cab)
	ll.size_flags_stretch_ratio = 2.6
	_b(f2, "Vaciar", "VACIAR", "caja", func(): _sacar(-1), false, n > 0).size_flags_stretch_ratio = 1.5

func _fila() -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.custom_minimum_size.y = 44
	add_child(h)
	return h
func _b(h: HBoxContainer, nom: String, t: String, ico: String, f: Callable, fuerte := false, puede := true) -> Button:
	var b := K.boton(t, ico, Vector2(0, 44), "fuerte" if fuerte and puede else "", 16)
	b.name = nom
	b.clip_text = true
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = not puede
	b.pressed.connect(f)
	h.add_child(b)
	return b
func _txt(h: HBoxContainer, t: String, c: Color, medio := false) -> void:
	var l := K.texto(t, 15, c, 700 if medio else 500)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_stretch_ratio = 1.0 if medio else 2.0
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_constant_override("line_spacing", -3)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if medio else HORIZONTAL_ALIGNMENT_LEFT
	l.custom_minimum_size = Vector2(110, 44)
	h.add_child(l)

func _hecho(sfx := "nf_pieza") -> void:
	Sfx.play_ui(sfx, -8.0)
	MC.listo()
	refrescar()

## Lo lleva a otro lugar. Lo elegido sigue elegido, donde haya ido a parar.
func _a(a: String) -> void:
	var l := _sel
	var id := str(MC.en(l).id)
	var ok := false
	if CARG.fisico(id):
		ok = MC.llevar(l, a, arma)
	elif a == "alijo":
		REJ.al_alijo(id, int(MC.en(l).n))
		Profile.contents[l[0]][l[1]] = null
		ok = true
	elif a == "mano":
		ok = REJ.a_mano(Profile.contents, l[0], l[1])
	else:
		ok = REJ.a_la_mochila(Profile.contents, l[0], l[1])
	if not ok:
		Sfx.play_ui("ui_click", -10.0, 0.7)
		dice.emit({"alijo": "El alijo está lleno.", "mano": "No queda lugar en el chaleco ni en el cinturón.", "lejos": "No queda lugar en la mochila."}.get(a, "Ese cargador no entra en esta arma."))
		return
	_sel = ["arma", arma] if a == "arma" else []
	_hecho()

func _sacar(n: int) -> void:
	if MC.vaciar(_sel, n) > 0:
		_hecho()

func _meter(n: int) -> void:
	var t := Profile.ammo_type(arma)
	if REJ.en_alijo(CARG.id_de(arma, t)) <= 0:
		_comprar(t)
		return
	if MC.meter(_sel, t, n) > 0:
		_hecho()

## Todos los que hay en el arma y a mano, llenos: los empezados con su bala, los vacíos con la elegida.
func faltan() -> int:
	var n := 0
	for l in MC.todos(arma, ["arma", "vest", "belt"] if _lleva() else ["arma"]):
		n += 1 if int(MC.en(l).n) < MC.cabe(l) else 0
	return n
func llenar() -> void:
	var t := Profile.ammo_type(arma)
	var hechas := 0
	for l in MC.todos(arma, ["arma", "vest", "belt"] if _lleva() else ["arma"]):
		var e := MC.en(l)
		hechas += MC.meter(l, CARG.tipo(str(e.id)) if int(e.n) > 0 else t)
	if hechas > 0:
		_hecho()
	elif REJ.en_alijo(CARG.id_de(arma, t)) <= 0:
		_comprar(t)

func _comprar(t: String) -> void:
	var id := "ammo:" + Ammo.item_id(arma, t)
	var niv: int = COMPRAR.TIENDA.nivel_pide(id)
	if Progression.level() < niv:
		dice.emit("Esas balas se venden desde el nivel %d: elegí otras." % niv)
		return
	COMPRAR.de_tienda(self, id, Callable(), PZ.nombre_bala(arma, t), "No te quedan de éstas. Van sueltas a tu alijo y con ellas llenás los cargadores.")

# ------------------------------------------------------------------------------------------------ los lugares

func _tira(d: String) -> Control:
	var c := Tira.new()
	c.name = "Tira_" + d
	c.arma = arma
	c.donde = d
	c.fis = MC.fisica(arma)
	c.lista = lista(arma, d)
	c.mas = _mas(d)
	c.sel = _sel
	c.custom_minimum_size = Vector2(0, 76)
	c.tocado.connect(tocar)
	c.suma.connect(func(): sumar(d))
	return c

## Los cargadores de esa arma que hay ahí: [[lugar, id, balas]].
static func lista(w: String, d: String) -> Array:
	return MC.todos(w, LUGARES[d]).map(func(l): return [l, str(MC.en(l).id), int(MC.en(l).n)])

func _hay_lugar(d: String) -> bool:
	return LUGARES[d].any(func(k): return REJ.libres(Profile.contents.get(k, []), REJ.ancho(k)) > 0)
## El «+» de cada lugar: en el alijo, comprar; en el resto, traer uno del alijo (si hay lugar).
func _mas(d: String) -> String:
	if d == "alijo":
		return "COMPRAR"
	return "TRAER" if _hay_lugar(d) and (not MC.fisica(arma) or not MC.todos(arma, ["alijo"]).is_empty()) else ""

## Trae el mejor que haya en el alijo y lo llena; en la escopeta y el revólver, una cartuchera con la bala elegida.
func sumar(d: String) -> void:
	if d == "alijo":
		comprar.emit()
		return
	var t := Profile.ammo_type(arma)
	var id: String = CARG.id_de(arma, t)
	if not MC.fisica(arma):
		if REJ.en_alijo(id) <= 0:
			_comprar(t)
		elif REJ._pasar(Profile.contents, id, CARG.cabe(id), LUGARES[d]) > 0:
			_hecho()
		return
	var l := MC.todos(arma, ["alijo"])
	l.sort_custom(func(x, y): return [int(MC.en(x).n), CARG.cabe(str(MC.en(x).id))] > [int(MC.en(y).n), CARG.cabe(str(MC.en(y).id))])
	if l.is_empty():
		return
	if int(MC.en(l[0]).n) == 0:
		MC.meter(l[0], t)
	if LUGARES[d].any(func(k): return MC.llevar(l[0], k)):
		_hecho()
	else:
		dice.emit("No queda lugar.")

## Los tamaños que existen para esa arma, para elegir o comprar: [{tam, id, nom, txt, tengo, puesto, precio, nivel}].
static func tipos(w: String) -> Array:
	var o := []
	var p := MC.puesto(w)
	for l in CARG.tamanos(w):
		var id: String = CARG.id_de(w, "std", l)
		o.append({"tam": l, "id": id, "nom": CARG.nombre(id), "txt": "Entran %d. %s" % [CARG.cabe(id), {"": "El que trae de fábrica.", "r": "Con aro para tirar: se cambia más rápido.", "a": "Más largo: tarda apenas más en cambiarse.",
			"t": "A cuerda. El que más lleva, pero pesa y se cambia lento."}[l]], "tengo": MC.tengo(w, l), "puesto": not p.is_empty() and CARG.letra(str(p.id)) == l,
			"precio": COMPRAR.TIENDA.precio(id), "nivel": COMPRAR.TIENDA.nivel_pide(id)})
	return o
## Le pone al arma uno de ese tamaño, de los que tenés (el más lleno; si está vacío, lo llena con la bala elegida).
static func poner_tipo(w: String, tam: String) -> bool:
	var c: Array = MC.todos(w, ["alijo", "bolsa", "pack", "vest", "belt", "caja"]).filter(func(l): return CARG.letra(str(MC.en(l).id)) == tam)
	if c.is_empty():
		return false
	c.sort_custom(func(x, y): return int(MC.en(x).n) > int(MC.en(y).n))
	if not MC.llevar(c[0], "arma", w):
		return false
	if int(MC.puesto(w).n) == 0:
		MC.meter(["arma", w], Profile.ammo_type(w))
	MC.listo()
	return true
## La tarjeta de compra de un cargador: van vacíos al alijo.
static func comprar_tipo(desde: Node, id: String, listo := Callable()) -> void:
	COMPRAR.de_tienda(desde, id, listo, CARG.nombre(id), "Van vacíos a tu alijo: los llenás con las balas que quieras.")

# ------------------------------------------------------------------------------------------------ dibujos

## El que va puesto en el arma.
class Puesto extends Control:
	var arma := ""
	var sel := false
	signal tocado
	var _p := Vector2.ZERO
	func _draw() -> void:
		K.placa(self, Rect2(Vector2.ZERO, size), Color(K.FUERTE, 0.16) if sel else Color(K.NOCHE, 0.9), K.FUERTE)
		if sel:
			draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), K.FUERTE, false, 2.0)
		K.pinta(self, "EN EL ARMA", Vector2(size.x * 0.5, 21), 16, K.FUERTE, 1, 800, false)
		var e := MC.puesto(arma)
		if e.is_empty():
			CDIB.pinta(self, Rect2(24, 30, size.x - 48, size.y - 82), CARG.id_de(arma, "std"), 0, 0.25)
			K.pinta(self, "SIN CARGADOR", Vector2(size.x * 0.5, size.y - 28), 17, K.ROJO, 1, 800, false)
			K.pinta(self, "poné uno de los tuyos", Vector2(size.x * 0.5, size.y - 10), 13, K.SUAVE, 1, 500, false)
			return
		var n := int(e.n)
		var c: int = MC.cabe(["arma", arma])
		CDIB.pinta(self, Rect2(22, 28, size.x - 44, size.y - 76), str(e.id), ceili(float(n) / maxi(c, 1) * CARG.cabe(str(e.id))))
		K.pinta(self, "%d de %d" % [n, c], Vector2(size.x * 0.5, size.y - 27), 19, K.TEXTO if n >= c else (K.FUERTE if n > 0 else K.ROJO), 1, 800, false)
		K.pinta(self, PZ.nombre_bala(arma, CARG.tipo(str(e.id))) if n > 0 else "vacío", Vector2(size.x * 0.5, size.y - 9), 14, K.SUAVE, 1, 500, false)
	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_p = ev.position
			elif ev.position.distance_to(_p) < 14.0:
				tocado.emit()

## Los de un lugar, en fila, y al final el «+».
class Tira extends Control:
	var arma := ""
	var donde := ""
	var fis := true
	var lista := []
	var mas := ""
	var sel := []
	signal tocado(l: Array)
	signal suma
	var _p := Vector2.ZERO
	const AN := 52.0
	func _paso() -> float:
		return minf(AN + 4.0, (size.x - AN) / maxf(lista.size() - (0 if mas != "" else 1), 1))
	func casilla(i: int) -> Rect2:
		return Rect2(i * _paso(), 19, AN, size.y - 19)
	func _draw() -> void:
		var mano := donde == "mano"
		var balas := 0
		var llenos := 0
		for q in lista:
			balas += int(q[2])
			llenos += 1 if int(q[2]) > 0 else 0
		var col := K.VERDE if mano else K.SUAVE
		K.pinta_icono(self, {"mano": "recargar", "lejos": "mochila"}.get(donde, "caja"), Vector2(9, 8), 16, col)
		var x := 24.0 + K.pinta(self, {"mano": "CHALECO", "lejos": "MOCHILA"}.get(donde, "ALIJO"), Vector2(24, 14), 15, col, 0, 700, false)
		var s := "cargador" if fis else "cartuchera"
		var pl := "cargadores" if fis else "cartucheras"
		var tx := "%d %s · %d balas" % [lista.size(), s if lista.size() == 1 else pl, balas] if not lista.is_empty() else "ninguno"
		if llenos < lista.size():
			tx += " · %d vacío%s" % [lista.size() - llenos, "s" if lista.size() - llenos > 1 else ""]
		x += 12.0 + K.pinta(self, tx, Vector2(x + 12, 14), 14, K.ROJO if mano and llenos == 0 else K.TEXTO, 0, 700, false)
		if size.x - x > 170.0 and mano:
			K.pinta(self, "los que usa RECARGAR", Vector2(size.x, 14), 13, K.SUAVE, 2, 500, false)
		for i in lista.size():
			var r := casilla(i)
			var on: bool = sel == lista[i][0]
			var id := str(lista[i][1])
			var n := int(lista[i][2])
			draw_rect(r, Color(0.07, 0.09, 0.115, 1.0).lerp(K.FUERTE, 0.2 if on else 0.0))
			draw_rect(r.grow(-0.5), K.FUERTE if on else Color(RUI.COL[RUI.nivel(id)].lightened(0.2) if n > 0 else K.LINEA, 0.8), false, 2.0 if on else 1.0)
			CDIB.pinta(self, Rect2(r.position + Vector2(2, 2), r.size - Vector2(4, 15)), id, n)
			K.pinta(self, CARG.dice(id, n), Vector2(r.get_center().x, r.end.y - 3), 13, K.TEXTO if n >= CARG.cabe(id) else (K.FUERTE if n > 0 else K.SUAVE), 1, 700)
		if mas != "":
			var r2 := casilla(lista.size())
			draw_rect(r2, Color(0.05, 0.065, 0.085, 0.95))
			draw_rect(r2.grow(-0.5), Color(K.FUERTE, 0.45), false, 1.0)
			K.pinta(self, "+", Vector2(r2.get_center().x, r2.get_center().y + 6), 28, K.FUERTE, 1, 700)
			K.pinta(self, mas, Vector2(r2.get_center().x, r2.end.y - 3), 10, K.SUAVE, 1, 600)
	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_p = ev.position
			elif ev.position.distance_to(_p) < 14.0:
				for i in range(lista.size() - (0 if mas != "" else 1), -1, -1):
					if casilla(i).has_point(ev.position):
						if i < lista.size():
							tocado.emit(lista[i][0])
						else:
							suma.emit()
						return
