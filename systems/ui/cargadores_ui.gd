extends VBoxContainer
## HOJA «CARGADORES» de PREPARAR EQUIPO (extracción; dueño 25/12/2026: «que yo cargue los cargadores y lleve 5, 6, 7 cargaditos»). Un renglón por arma:
##   la foto con lo que entra en su cargador · qué bala cargar (con las que hay en el alijo y COMPRAR) · A MANO (chaleco y cinturón) · EN LA MOCHILA.
##   «+» carga uno con la bala elegida, «−» lo vacía en el alijo; tocar un cargador lo pasa de un lado al otro.
## Las reglas viven en systems/inventory/cargadores.gd y rejilla.gd; acá sólo se muestran. Sin class_name (paquete de código).

const K := preload("res://systems/ui/kit_ui.gd")
const REJ := preload("res://systems/inventory/rejilla.gd")
const RUI := preload("res://systems/ui/rejilla_ui.gd")
const CARG := preload("res://systems/inventory/cargadores.gd")
const CDIB := preload("res://systems/ui/cargador_dib.gd")
const TIENDA := preload("res://systems/inventory/tienda.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const LUGARES := {"mano": ["vest", "belt"], "lejos": ["pack", "caja"]}

signal dice(t: String)

func _init() -> void:
	add_theme_constant_override("separation", 8)

func refrescar() -> void:
	for c in get_children():
		c.queue_free()
	for s in ["primary", "secondary"]:
		var w := str(Profile.equipped.get(s, ""))
		if w != "":
			add_child(_arma(w, s))
	var n := K.texto("RECARGAR usa los cargadores que están A MANO, en el chaleco o en el cinturón. Los de la mochila hay que pasarlos antes. Cada cargador sirve para su calibre y su clase de arma.", 16, K.SUAVE, 500)
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(n)

func _arma(w: String, lugar: String) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.88), 2, K.LINEA, 1, 12, 8))
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	p.add_child(h)
	var fo := Foto.new()
	fo.arma = w
	fo.lugar = lugar
	fo.custom_minimum_size = Vector2(270, 0)
	h.add_child(fo)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var elegida := Profile.ammo_type(w)
	var f := HBoxContainer.new()
	f.add_theme_constant_override("separation", 6)
	v.add_child(f)
	for t in Ammo.TYPE_ORDER:
		if Ammo.item(w, t).is_empty():
			continue
		var b := Bala.new()
		b.arma = w
		b.tipo = t
		b.on = t == elegida
		b.custom_minimum_size = Vector2(104, 50)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func(): Profile.select_ammo(w, t))
		f.add_child(b)
	f.add_child(_comprar(w, elegida))
	v.add_child(_tira(w, elegida, "mano"))
	v.add_child(_tira(w, elegida, "lejos"))
	return p

func _comprar(w: String, t: String) -> Button:
	var id := "ammo:" + Ammo.item_id(w, t)
	var niv: int = TIENDA.nivel_pide(id)
	var no: bool = Progression.level() < niv
	var b := K.boton("DESDE EL NIVEL %d" % niv if no else "COMPRAR %d · %s CR" % [TIENDA.caja_de(id), Armory._fmt(TIENDA.precio(id))], "candado" if no else "moneda", Vector2(212, 50), "", 16)
	b.name = "comprar"
	b.disabled = no or Profile.credits < TIENDA.precio(id)
	b.pressed.connect(func():
		if TIENDA.comprar(id):
			Sfx.play_ui("nf_mochila", -8.0)
		else:
			dice.emit("El alijo está lleno."))
	return b

func _tira(w: String, t: String, donde: String) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var c := Tira.new()
	c.arma = w
	c.donde = donde
	c.lista = lista(w, donde)
	c.libres = 0
	for k in LUGARES[donde]:
		c.libres += REJ.libres(Profile.contents.get(k, []), REJ.ancho(k))
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.tocado.connect(func(k: String, i: int): _pasar(k, i, donde))
	h.add_child(c)
	var hay: int = REJ.en_alijo(CARG.id_de(w, t))
	for q in ["menos", "mas"]:
		var b := K.boton("−" if q == "menos" else "+", "", Vector2(54, 54), "fuerte" if q == "mas" and donde == "mano" else "", 28)
		b.name = q + "_" + donde
		b.size_flags_vertical = Control.SIZE_SHRINK_END
		b.disabled = c.lista.is_empty() if q == "menos" else (hay <= 0 or c.libres <= 0)
		b.pressed.connect(func():
			if q == "mas":
				cargar(w, donde)
			else:
				var u: Array = lista(w, donde).back()
				REJ.sacar(str(u[0]), int(u[1]))
				Sfx.play_ui("nf_pieza", -10.0))
		h.add_child(b)
	return h

## Los cargadores de esa arma que hay a mano o en la mochila: [[contenedor, casilla, id, balas]].
static func lista(w: String, donde: String) -> Array:
	var o := []
	for k in LUGARES[donde]:
		var arr: Array = Profile.contents.get(k, [])
		for i in arr.size():
			if arr[i] is Dictionary and CARG.va_con(str(arr[i].id), w):
				o.append([k, i, str(arr[i].id), int(arr[i].n)])
	return o

func cargar(w: String, donde: String) -> bool:
	if REJ.cargar_uno(w, Profile.ammo_type(w), LUGARES[donde]) <= 0:
		dice.emit("No hay lugar o no quedan balas de ésas.")
		return false
	Sfx.play_ui("nf_pieza", -7.0)
	Profile.save()
	Profile.changed.emit()
	return true

func _pasar(k: String, i: int, donde: String) -> void:
	if REJ.a_la_mochila(Profile.contents, k, i) if donde == "mano" else REJ.a_mano(Profile.contents, k, i):
		Sfx.play_ui("nf_mochila", -10.0)
		Profile.save()
		Profile.changed.emit()
	else:
		dice.emit("No queda lugar en la mochila." if donde == "mano" else "No queda lugar en el chaleco ni en el cinturón.")

# ------------------------------------------------------------------------------------------------ dibujos

## El arma, su cargador y lo que entra.
class Foto extends Control:
	var arma := ""
	var lugar := ""
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var d: Dictionary = Firearm.all_stats()[arma]
		var alto := size.y - 62.0
		RUI.pinta_objeto(self, Rect2(0, 0, size.x, alto), {"t": "weapon", "id": arma, "n": 1})
		K.pinta(self, "PRINCIPAL" if lugar == "primary" else "SECUNDARIA", Vector2(8, 18), 13, Color(K.TEXTO, 0.7), 0, 600)
		K.pinta(self, str(d.get("name", arma)), Vector2(2, alto + 25), 22, K.TEXTO, 0, 700, false)
		var f := CARG.familia(arma)
		var n := CARG.cabe(f)
		K.pinta(self, ("Se carga de a uno · cartuchera de %d" if f.ends_with(":e") else "Cargador de %d · ") % n + ("" if f.ends_with(":e") else CARG.nombre("carg:%s:std" % f).trim_prefix("Cargador ")), Vector2(2, alto + 50), 17, K.FUERTE, 0, 600, false)

## Un tipo de bala, con cuántas quedan en el alijo.
class Bala extends BaseButton:
	var arma := ""
	var tipo := ""
	var on := false
	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		pressed.connect(func(): Sfx.play_ui("ui_click", -12.0))
	func _draw() -> void:
		var id := "ammo:" + Ammo.item_id(arma, tipo)
		var hay: int = Profile._stash_have(id)
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(K.FUERTE, 0.17) if on else Color(K.PIZARRA, 0.9))
		draw_rect(r.grow(-0.5), K.FUERTE if on else Color(K.LINEA, 0.25), false, 2.0 if on else 1.0)
		draw_rect(Rect2(0, 0, 4, size.y), RUI.COL[RUI.nivel(id)].lightened(0.25))
		K.pinta(self, PZ.nombre_bala(arma, tipo), Vector2(11, 20), 15, K.FUERTE if on else K.TEXTO, 0, 700, false)
		K.pinta(self, "%d en el alijo" % hay if hay > 0 else "no tenés", Vector2(11, 40), 14, K.SUAVE if hay > 0 else Color(K.ROJO, 0.9), 0, 500, false)

## Los cargadores en fila, con los lugares que quedan.
class Tira extends Control:
	var arma := ""
	var donde := ""
	var lista := []
	var libres := 0
	signal tocado(k: String, i: int)
	var _p := Vector2.ZERO
	const AN := 48.0
	func _paso() -> float:
		return minf(AN + 4.0, (size.x - AN) / maxf(lista.size() - 1, 1)) if lista.size() > 1 else AN + 4.0
	func _casilla(i: int) -> Rect2:
		return Rect2(i * _paso(), 22, AN, size.y - 22)
	func _draw() -> void:
		var mano := donde == "mano"
		var balas := 0
		for q in lista:
			balas += int(q[3])
		var x := 0.0
		K.pinta_icono(self, "recargar" if mano else "mochila", Vector2(9, 9), 17, K.VERDE if mano else K.SUAVE)
		x = 24.0 + K.pinta(self, "A MANO · chaleco y cinturón" if mano else "EN LA MOCHILA · el botón de recargar no los usa", Vector2(24, 15), 15, K.VERDE if mano else K.SUAVE, 0, 600, false)
		var f := CARG.familia(arma)
		var t := "%d %s · %d balas" % [lista.size(), ("cartuchera" if f.ends_with(":e") else "cargador") + ("" if lista.size() == 1 else ("s" if f.ends_with(":e") else "es")), balas]
		K.pinta(self, t, Vector2(x + 14, 15), 15, (K.ROJO if mano else K.SUAVE) if lista.is_empty() else (K.TEXTO if mano else K.FUERTE), 0, 700, false)
		for i in lista.size():
			var r := _casilla(i)
			draw_rect(r, Color(0.07, 0.09, 0.115, 0.95))
			draw_rect(r.grow(-0.5), Color(RUI.COL[RUI.nivel(str(lista[i][2]))].lightened(0.2), 0.8), false, 1.0)
			CDIB.pinta(self, Rect2(r.position + Vector2(2, 2), r.size - Vector2(4, 16)), str(lista[i][2]), int(lista[i][3]))
			K.pinta(self, str(lista[i][3]), Vector2(r.get_center().x, r.end.y - 3), 14, K.TEXTO if int(lista[i][3]) >= CARG.cabe(CARG.fam(str(lista[i][2]))) else K.FUERTE, 1, 700)
		for i in range(lista.size(), lista.size() + libres):
			var r2 := _casilla(i)
			if r2.end.x > size.x:
				break
			draw_rect(r2.grow(-0.5), Color(K.LINEA, 0.16), false, 1.0)
	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_p = ev.position
			elif ev.position.distance_to(_p) < 14.0:
				for i in range(lista.size() - 1, -1, -1):
					if _casilla(i).has_point(ev.position):
						tocado.emit(str(lista[i][0]), int(lista[i][1]))
						return
