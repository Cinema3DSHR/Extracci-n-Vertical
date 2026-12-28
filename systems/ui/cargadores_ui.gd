extends VBoxContainer
## LOS CARGADORES DE UN ARMA, en la hoja del arma (PREPARAR EQUIPO › tocar el arma). Dueño 28/12/2026: «tengo cargadores, vacíos o llenos; compro munición y los cargo; uno va en el fusil, el
## resto en el chaleco y el que quiere lleva la mochila. Sencillo e intuitivo». La bala se elige y se compra al lado (systems/ui/banco_armas.gd); acá se ven los tres lugares:
##   EN EL ARMA (sale lleno) · EN EL CHALECO (los que usa RECARGAR) · EN LA MOCHILA. Tocar un vacío lo llena con la bala elegida; tocar uno lleno deja pasarlo de lado o vaciarlo.
## Las reglas viven en systems/inventory/cargadores.gd y rejilla.gd; acá sólo se muestran. Sin class_name (paquete de código).

const K := preload("res://systems/ui/kit_ui.gd")
const REJ := preload("res://systems/inventory/rejilla.gd")
const RUI := preload("res://systems/ui/rejilla_ui.gd")
const CARG := preload("res://systems/inventory/cargadores.gd")
const CDIB := preload("res://systems/ui/cargador_dib.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const COMPRAR := preload("res://systems/ui/comprar_ui.gd")
const LUGARES := {"mano": ["vest", "belt"], "lejos": ["pack", "caja"]}

signal dice(t: String)

var arma := ""
var _sel := []                       ## el lleno que se tocó: [contenedor, casilla, donde]

func _init() -> void:
	add_theme_constant_override("separation", 8)

func refrescar() -> void:
	for c in get_children():
		c.queue_free()
	if arma == "":
		return
	var lleva: bool = arma in [str(Profile.equipped.get("primary", "")), str(Profile.equipped.get("secondary", ""))]
	if not lleva:
		add_child(K.texto("Tocá LLEVAR ÉSTA y acá cargás sus cargadores.", 18, K.SUAVE, 600))
		return
	if not _sel.is_empty():
		var e = (Profile.contents.get(_sel[0], []) as Array)[_sel[1]] if _sel[1] < (Profile.contents.get(_sel[0], []) as Array).size() else null
		if not (e is Dictionary and CARG.va_con(str(e.id), arma)):
			_sel = []
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	add_child(h)
	var p := Puesto.new()
	p.arma = arma
	p.custom_minimum_size = Vector2(150, 176)
	h.add_child(p)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	h.add_child(v)
	v.add_child(_tira("mano"))
	v.add_child(_tira("lejos"))
	h = HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	add_child(h)
	var hay := REJ.en_alijo(CARG.id_de(arma, Profile.ammo_type(arma)))
	var b := K.boton("LLENAR LOS VACÍOS", "recargar", Vector2(0, 48), "fuerte" if _sel.is_empty() else "", 18)
	b.name = "Llenar"
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = vacios("mano") < 1
	b.pressed.connect(llenar)
	h.add_child(b)
	if not _sel.is_empty():
		var mano: bool = _sel[2] == "mano"
		b = K.boton("A LA MOCHILA" if mano else "AL CHALECO", "mochila" if mano else "recargar", Vector2(0, 48), "" if mano else "fuerte", 18)
		b.name = "Pasar"
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func(): _pasar(str(_sel[0]), int(_sel[1]), str(_sel[2])))
		h.add_child(b)
		b = K.boton("VACIARLO", "caja", Vector2(0, 48), "", 18)
		b.name = "Vaciar"
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			var q := _sel
			_sel = []
			REJ.sacar(str(q[0]), int(q[1]))
			Sfx.play_ui("nf_pieza", -10.0)
			refrescar())
		h.add_child(b)
	else:
		var de := PZ.nombre_bala(arma, Profile.ammo_type(arma)).to_lower()
		var tx := "%d balas sueltas de %s en el alijo" % [hay, de]
		if vacios("mano") < 1:
			tx = "El chaleco está completo. Tocá un cargador para pasarlo a la mochila o vaciarlo."
		elif hay <= 0:
			tx = "No tenés balas sueltas de %s: tocá un vacío y las comprás." % de
		var t := K.texto(tx, 16, K.ROJO if hay <= 0 and vacios("mano") > 0 else K.TEXTO, 600)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		t.custom_minimum_size = Vector2(120, 48)
		h.add_child(t)

func _lugar() -> String:
	return "primary" if str(Profile.equipped.get("primary", "")) == arma else "secondary"

## Cuántos vacíos se ofrecen: los que faltan para salir bien (o uno más), si hay lugar.
func vacios(donde: String) -> int:
	var libres := 0
	for k in LUGARES[donde]:
		libres += REJ.libres(Profile.contents.get(k, []), REJ.ancho(k))
	return mini(libres, maxi(int(REJ.LLEVA[_lugar()]) - lista(arma, donde).size(), 1) if donde == "mano" else 3)

func _tira(donde: String) -> Control:
	var c := Tira.new()
	c.name = "Tira_" + donde
	c.arma = arma
	c.donde = donde
	c.lista = lista(arma, donde)
	c.vacios = vacios(donde)
	c.sel = _sel
	c.custom_minimum_size = Vector2(0, 84)
	c.tocado.connect(func(k: String, i: int):
		_sel = [] if _sel == [k, i, donde] else [k, i, donde]
		Sfx.play_ui("ui_click", -13.0)
		refrescar())
	c.vacio.connect(func(): cargar(donde))
	return c

## Los cargadores de esa arma que hay a mano o en la mochila: [[contenedor, casilla, id, balas]].
static func lista(w: String, donde: String) -> Array:
	var o := []
	for k in LUGARES[donde]:
		var arr: Array = Profile.contents.get(k, [])
		for i in arr.size():
			if arr[i] is Dictionary and CARG.va_con(str(arr[i].id), w):
				o.append([k, i, str(arr[i].id), int(arr[i].n)])
	return o

## Llena uno con la bala elegida; si no quedan, ofrece comprarlas.
func cargar(donde: String) -> bool:
	var t := Profile.ammo_type(arma)
	if REJ.en_alijo(CARG.id_de(arma, t)) <= 0:
		_comprar(t)
		return false
	if REJ.cargar_uno(arma, t, LUGARES[donde]) <= 0:
		dice.emit("No queda lugar.")
		return false
	Sfx.play_ui("nf_pieza", -7.0)
	Profile.save()
	Profile.changed.emit()
	return true

func llenar() -> void:
	var t := Profile.ammo_type(arma)
	if REJ.en_alijo(CARG.id_de(arma, t)) <= 0:
		_comprar(t)
		return
	for _i in vacios("mano"):
		if REJ.cargar_uno(arma, t, LUGARES.mano) <= 0:
			break
	Sfx.play_ui("nf_pieza", -7.0)
	Profile.save()
	Profile.changed.emit()

func _comprar(t: String) -> void:
	var id := "ammo:" + Ammo.item_id(arma, t)
	var niv: int = COMPRAR.TIENDA.nivel_pide(id)
	if Progression.level() < niv:
		dice.emit("Esas balas se venden desde el nivel %d: elegí otras." % niv)
		return
	COMPRAR.de_tienda(self, id, Callable(), PZ.nombre_bala(arma, t), "No te quedan de éstas. Van sueltas a tu alijo y con ellas llenás los cargadores.")

func _pasar(k: String, i: int, donde: String) -> void:
	if REJ.a_la_mochila(Profile.contents, k, i) if donde == "mano" else REJ.a_mano(Profile.contents, k, i):
		_sel = []
		Sfx.play_ui("nf_mochila", -10.0)
		Profile.save()
		Profile.changed.emit()
	else:
		dice.emit("No queda lugar en la mochila." if donde == "mano" else "No queda lugar en el chaleco ni en el cinturón.")

## Con qué bala sale puesto (systems/torre/llevar.gd › desplegar): la elegida si llevás algún cargador de ésa; si no, la que lleves.
static func sale_con(w: String) -> String:
	var hay := {}
	for l in [lista(w, "mano"), lista(w, "lejos")]:
		if hay.is_empty():
			for q in l:
				hay[CARG.tipo(str(q[2]))] = true
	for t in [Profile.ammo_type(w), "std", "tr", "hp", "fl", "in", "ap"]:
		if hay.has(t):
			return t
	return "std"

# ------------------------------------------------------------------------------------------------ dibujos

## El que va puesto en el arma.
class Puesto extends Control:
	var arma := ""
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		K.placa(self, Rect2(Vector2.ZERO, size), Color(K.NOCHE, 0.9), K.FUERTE)
		K.pinta(self, "EN EL ARMA", Vector2(size.x * 0.5, 22), 16, K.FUERTE, 1, 800, false)
		var id := CARG.id_de(arma, load("res://systems/ui/cargadores_ui.gd").sale_con(arma))
		var n := CARG.cabe(CARG.fam(id))
		CDIB.pinta(self, Rect2(28, 30, size.x - 56, size.y - 82), id, n)
		K.pinta(self, "%d BALAS" % (n if not id.get_slice(":", 2) == "e" else int(Firearm.all_stats()[arma].mag)), Vector2(size.x * 0.5, size.y - 28), 19, K.TEXTO, 1, 800, false)
		K.pinta(self, "%s · sale lleno" % PZ.nombre_bala(arma, CARG.tipo(id)), Vector2(size.x * 0.5, size.y - 10), 14, K.SUAVE, 1, 500, false)

## Los de un lugar, en fila: los llenos y después los vacíos.
class Tira extends Control:
	var arma := ""
	var donde := ""
	var lista := []
	var vacios := 0
	var sel := []
	signal tocado(k: String, i: int)
	signal vacio
	var _p := Vector2.ZERO
	const AN := 56.0
	func _paso() -> float:
		var n := lista.size() + vacios
		return minf(AN + 5.0, (size.x - AN) / maxf(n - 1, 1))
	func casilla(i: int) -> Rect2:
		return Rect2(i * _paso(), 22, AN, size.y - 22)
	func _draw() -> void:
		var mano := donde == "mano"
		var balas := 0
		for q in lista:
			balas += int(q[3])
		K.pinta_icono(self, "recargar" if mano else "mochila", Vector2(9, 9), 17, K.VERDE if mano else K.SUAVE)
		var x := 24.0 + K.pinta(self, "EN EL CHALECO" if mano else "EN LA MOCHILA", Vector2(24, 15), 16, K.VERDE if mano else K.SUAVE, 0, 700, false)
		x += 12.0 + K.pinta(self, "%d %s · %d balas" % [lista.size(), "lleno" if lista.size() == 1 else "llenos", balas], Vector2(x + 12, 15), 15, K.ROJO if mano and lista.is_empty() else K.TEXTO, 0, 700, false)
		if size.x - x > 190.0:
			K.pinta(self, "los que usa RECARGAR" if mano else "de repuesto: RECARGAR no los usa", Vector2(size.x, 15), 14, K.SUAVE, 2, 500, false)
		if lista.is_empty() and vacios < 1:
			K.pinta(self, "Sin lugar", Vector2(4, 54), 16, K.SUAVE, 0, 500, false)
		for i in lista.size():
			var r := casilla(i)
			var on: bool = sel == [lista[i][0], lista[i][1], donde]
			draw_rect(r, Color(K.FUERTE, 0.2) if on else Color(0.07, 0.09, 0.115, 0.95))
			draw_rect(r.grow(-0.5), K.FUERTE if on else Color(RUI.COL[RUI.nivel(str(lista[i][2]))].lightened(0.2), 0.8), false, 2.0 if on else 1.0)
			CDIB.pinta(self, Rect2(r.position + Vector2(2, 2), r.size - Vector2(4, 16)), str(lista[i][2]), int(lista[i][3]))
			K.pinta(self, str(lista[i][3]), Vector2(r.get_center().x, r.end.y - 3), 14, K.TEXTO if int(lista[i][3]) >= CARG.cabe(CARG.fam(str(lista[i][2]))) else K.FUERTE, 1, 700)
		for i in range(lista.size(), lista.size() + vacios):
			var r2 := casilla(i)
			draw_rect(r2, Color(0.05, 0.065, 0.085, 0.9))
			draw_rect(r2.grow(-0.5), Color(K.LINEA, 0.4), false, 1.0)
			CDIB.pinta(self, Rect2(r2.position + Vector2(2, 2), r2.size - Vector2(4, 16)), CARG.id_de(arma, "std"), 0, 0.35)
			K.pinta(self, "+", Vector2(r2.get_center().x, r2.get_center().y + 5), 30, K.FUERTE, 1, 700)
			K.pinta(self, "VACÍO", Vector2(r2.get_center().x, r2.end.y - 3), 12, K.SUAVE, 1, 600)
	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_p = ev.position
			elif ev.position.distance_to(_p) < 14.0:
				for i in range(lista.size() + vacios - 1, -1, -1):
					if casilla(i).has_point(ev.position):
						if i < lista.size():
							tocado.emit(str(lista[i][0]), int(lista[i][1]))
						else:
							vacio.emit()
						return
