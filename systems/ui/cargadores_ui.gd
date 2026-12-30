extends VBoxContainer
## LOS CARGADORES DE UN ARMA, en la hoja del arma (tocar el arma). La misma para la extracción y para las partidas rápidas. Dueño 30/12/2026: «toco en el arma, empiezo a comprar cargadores;
## compro 3 o 4, listo. Después los lleno con las municiones que quiero, o si toco un cargador me aparece para comprar munición para ese cargador».
##   ABAJO DEL ARMA  una sola fila: el que tiene puesto, los que llevás y AGREGAR. Se toca uno y se trabaja sobre ése; sin tocar ninguno, sobre todos.
##   A LA DERECHA    `panel()`: con qué bala llenarlos (si no alcanzan, el mismo botón las compra y los llena) o, con AGREGAR, los tamaños: ponerse uno guardado o comprar.
## En las rápidas la bala común es gratis (un cargador vacío entra lleno) y las otras se gastan: para que duren se llevan sueltas en la mochila, con el botón REPUESTO (systems/modes/dotacion.gd). En la extracción se compra todo.
## Las reglas viven en systems/inventory/{mis_cargadores,cargadores,rejilla}.gd. En la escopeta y el revólver no hay cargador: son cartucheras. Sin class_name (paquete de código).

const K := preload("res://systems/ui/kit_ui.gd")
const REJ := preload("res://systems/inventory/rejilla.gd")
const RUI := preload("res://systems/ui/rejilla_ui.gd")
const CARG := preload("res://systems/inventory/cargadores.gd")
const MC := preload("res://systems/inventory/mis_cargadores.gd")
const CDIB := preload("res://systems/ui/cargador_dib.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const COMPRAR := preload("res://systems/ui/comprar_ui.gd")
const DOT := preload("res://systems/modes/dotacion.gd")
const LEJOS := ["bolsa", "pack", "caja"]
const TIPOS := ["std", "tr", "hp", "fl", "in", "ap"]
const DICE_TAM := {"": "El que trae de fábrica.", "r": "Con aro para tirar: se cambia más rápido.", "a": "Más largo: tarda apenas más en cambiarse.", "t": "A cuerda. El que más lleva, pero pesa y se cambia lento."}

signal dice(t: String)
signal cambio                         ## hay que rehacer la hoja (otro elegido, otro panel)

var arma := ""
var rapida := false
var agregando := false                ## a la derecha: los cargadores que se pueden agregar, en vez de las balas
var _sel := []                        ## el que se tocó: ["arma", arma] · [contenedor, casilla]; vacío = todos

func _init() -> void:
	add_theme_constant_override("separation", 8)

func _lleva() -> bool:
	return arma in [str(Profile.equipped.get("primary", "")), str(Profile.equipped.get("secondary", ""))]
func _u(n: int) -> String:
	return ("cargador" if MC.fisica(arma) else "cartuchera") + ("" if n == 1 else ("es" if MC.fisica(arma) else "s"))
## Los que se ven: el puesto, los de a mano y (en la extracción) los de la mochila.
func _mios() -> Array:
	return MC.todos(arma, ["arma"] + ((CARG.A_MANO + ([] if rapida else LEJOS)) if _lleva() else []))
## Sobre cuáles se trabaja: el que se tocó o todos.
func _cuales() -> Array:
	return _mios() if _sel.is_empty() else [_sel]
## Como se ve: en las rápidas, los de bala común entran llenos.
func _ve(l: Array) -> Dictionary:
	if str(l[0]) == "arma" and rapida:
		return DOT.en_el_arma(arma)
	return DOT.entra(MC.en(l)) if rapida else MC.en(l)

func refrescar() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	if arma == "":
		return
	if not _sel.is_empty() and not _sel in _mios():
		_sel = []
	if not _lleva():
		agregando = false
	var t := Tira.new()
	t.name = "Tira"
	t.fis = MC.fisica(arma)
	t.sel = _sel
	t.todos = _sel.is_empty() and not agregando
	t.agrega = agregando
	t.con_mas = _lleva()
	t.lista = _mios().map(func(l): return [l, str(_ve(l).id), int(_ve(l).n), "arma" if str(l[0]) == "arma" else ("mano" if str(l[0]) in CARG.A_MANO else "lejos")])
	if MC.puesto(arma).is_empty() and not rapida:
		t.lista.push_front([[], CARG.id_de(arma, "std"), -1, "arma"])
	if rapida and _lleva():
		t.lista += DOT.a_mano(arma).slice(MC.todos(arma, CARG.A_MANO).size()).map(func(e): return [[], str(e.id), int(e.n), "presta"])
	t.titulo = _titulo(t.lista)
	t.custom_minimum_size = Vector2(0, 116)
	t.tocado.connect(tocar)
	t.suma.connect(agregar)
	add_child(t)
	_botones()

func _titulo(l: Array) -> Array:
	if not _lleva():
		return ["Tocá LLEVAR ÉSTA para armarle %s." % _u(2), K.SUAVE]
	var mano := l.filter(func(q): return q[3] in ["mano", "presta"])
	var balas := 0
	for q in l:
		if q[3] in ["arma", "mano", "presta"]:
			balas += maxi(int(q[2]), 0)
	var vacios := mano.filter(func(q): return int(q[2]) <= 0).size()
	if mano.is_empty():
		return ["NO LLEVÁS NINGUNO DE REPUESTO", K.ROJO]
	if mano.all(func(q): return q[3] == "presta") and MC.fisica(arma):
		return ["NO LLEVÁS %s: TE PRESTAMOS %d EN CADA VIDA" % [_u(2).to_upper(), mano.size()], K.FUERTE]
	return ["LLEVÁS %d %s · %d BALAS CON EL DEL ARMA" % [mano.size(), _u(mano.size()).to_upper(), balas] + (" · %d VACÍO%s" % [vacios, "" if vacios == 1 else "S"] if vacios > 0 else ""), K.ROJO if vacios > 0 else K.VERDE]

func tocar(l: Array) -> void:
	if l.is_empty():
		return
	_sel = [] if _sel == l else l
	agregando = false
	Sfx.play_ui("ui_click", -13.0)
	cambio.emit()
func agregar() -> void:
	agregando = not agregando
	_sel = []
	Sfx.play_ui("ui_click", -13.0)
	cambio.emit()

# ------------------------------------------------------------------------------------------------ abajo: qué se puede hacer con el elegido

func _botones() -> void:
	var h := HBoxContainer.new()
	h.name = "Botones"
	h.add_theme_constant_override("separation", 6)
	h.custom_minimum_size.y = 46
	add_child(h)
	if _sel.is_empty():
		var t := "A la derecha elegís con qué bala llenarlos. Para cambiar uno solo, tocalo."
		if agregando:
			t = "A la derecha elegís cuál sumar."
		elif not _lleva():
			t = "A la derecha elegís la bala del que tiene puesto."
		var l := K.texto(t, 16, K.SUAVE, 500)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(l)
		return
	var en := str(_sel[0])
	var n := int(MC.en(_sel).n)
	var paso := 1 if MC.cabe(_sel) <= 12 else 5
	if en != "arma" and MC.fisica(arma):
		_b(h, "Poner", "PONER EN EL ARMA", "fusil", func(): _a("arma"), true)
	if not rapida and _lleva() and en != "arma":
		if en in CARG.A_MANO:
			_b(h, "ALaMochila", "A LA MOCHILA", "mochila", func(): _a("lejos"))
		else:
			_b(h, "AlChaleco", "AL CHALECO", "recargar", func(): _a("mano"), true)
	if en != "arma" or not rapida and MC.fisica(arma):
		_b(h, "AlAlijo", "GUARDAR" if en != "arma" else "SACARLO", "caja", func(): _a("alijo"))
	if not rapida and n > 0:
		_b(h, "Menos", "SACAR %d" % paso, "", func(): _sacar(paso))
		_b(h, "Vaciar", "VACIAR", "", func(): _sacar(-1))
	_b(h, "Todos", "TODOS", "", func(): tocar(_sel))

func _b(h: HBoxContainer, nom: String, t: String, ico: String, f: Callable, fuerte := false) -> void:
	var b := K.boton(t, ico, Vector2(0, 46), "fuerte" if fuerte else "", 16)
	b.name = nom
	b.clip_text = true
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_stretch_ratio = 1.7 if t.length() > 14 else (1.3 if ico != "" else 0.9)
	b.pressed.connect(f)
	h.add_child(b)

func _hecho() -> void:
	Sfx.play_ui("nf_pieza", -8.0)
	MC.listo()
	cambio.emit()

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
	_sel = []
	_hecho()
func _sacar(n: int) -> void:
	if MC.vaciar(_sel, n) > 0:
		_hecho()

# ------------------------------------------------------------------------------------------------ a la derecha

## `fila` es la de la hoja del arma: (dibujo, nombre, texto, marca, botón, encendida, se puede, fuerte, al tocarla, el botón) → Control.
func panel(op: VBoxContainer, fila: Callable) -> void:
	if agregando:
		_panel_agregar(op, fila)
	else:
		_panel_balas(op, fila)

func _cabeza(op: VBoxContainer, t: String, s: String) -> void:
	op.add_child(K.texto(t, 22, K.FUERTE, 700))
	var n := K.texto(s, 15, K.VERDE, 500)
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	op.add_child(n)

func _panel_balas(op: VBoxContainer, fila: Callable) -> void:
	var ls := _cuales()
	var t := "BALA DEL ARMA" if ls.size() < 2 and _sel.is_empty() else ("LLENAR LOS %d CON…" % ls.size() if _sel.is_empty() else ("LLENAR EL DEL ARMA CON…" if str(_sel[0]) == "arma" else "LLENAR %s CON…" % ("ESTE CARGADOR" if MC.fisica(arma) else "ESTA CARTUCHERA")))
	_cabeza(op, t, "La estándar es gratis. Las otras se gastan al tirarlas; cuando se terminan, seguís con la estándar." if rapida else "Si no te alcanzan, el botón las compra y los llena.")
	for q in TIPOS:
		if Ammo.data().items.has(Ammo.item_id(arma, q)):
			op.add_child(_fila_bala(q, ls, fila))

func _fila_bala(t: String, ls: Array, fila: Callable) -> Control:
	var d: Dictionary = (Ammo.data().shotgun_types if Ammo.is_shotgun(arma) else Ammo.data().types)[t]
	var gratis := rapida and t == "std"
	var c: Dictionary = MC.cuenta(arma, ls, t)
	var esta: bool = not ls.is_empty() and ls.all(func(l): return CARG.tipo(str(_ve(l).id)) == t and int(_ve(l).n) > 0)
	var bt := ""
	var puede := true
	var fuerte := false
	var hace := func(): _llenar(ls, t)
	if ls.is_empty():
		bt = "SIN CARGADOR"
		puede = false
	elif gratis:
		bt = "GRATIS · PUESTA" if esta else "PONER · GRATIS"
		puede = not esta
		fuerte = not esta
		hace = func(): _comun(ls)
	elif int(c.faltan) <= 0:
		bt = "LLENO" if ls.size() == 1 else "TODOS LLENOS"
		puede = false
	elif int(c.hay) >= int(c.faltan):
		bt = "LLENAR · %d de las tuyas" % int(c.faltan)
		fuerte = true
	elif bool(c.cerrado) or Profile.credits < int(c.precio):
		bt = "LLENAR CON LAS %d QUE TENÉS" % int(c.hay) if int(c.hay) > 0 else ("SE VENDE DESDE EL NIVEL %d" % int(c.nivel) if c.cerrado else "%s CR · NO TE ALCANZA" % Armory._fmt(int(c.precio)))
		puede = int(c.hay) > 0
	else:
		bt = "COMPRAR Y LLENAR · %s CR" % Armory._fmt(int(c.precio))
		fuerte = esta
		hace = func(): _comprar_y_llenar(ls, t, c)
	var f: Control = fila.call("ammo:" + Ammo.item_id(arma, t), PZ.nombre_bala(arma, t), "%s. %s" % [PZ.bala_dice(arma, t), str(d.text)], "GRATIS" if gratis else ("TENÉS %d" % int(c.hay) if int(c.hay) > 0 else ""), bt, esta, puede, fuerte, Callable(), hace)
	f.name = "Bala_" + t
	if rapida and t != "std" and _lleva():
		var id := str(c.id)
		var lleva: int = DOT.repuesto(id)
		var sin: bool = REJ.casillas("pack") <= 0
		var b := K.boton("REPUESTO: PONETE UNA MOCHILA" if sin else ("+ REPUESTO A LA MOCHILA" + (" · LLEVÁS %d" % lleva if lleva > 0 else "")), "", Vector2(0, 38), "", 15)
		b.name = "Repuesto"
		b.disabled = sin or REJ.libres(Profile.contents.pack, REJ.ancho("pack")) < 1 or (int(c.hay) <= 0 and (bool(c.cerrado) or Profile.credits < COMPRAR.TIENDA.precio(id)))
		b.pressed.connect(func(): _repuesto(t, c))
		f.get_child(0).get_child(1).add_child(b)
	return f

## Balas sueltas a la mochila: primero las que ya tenés en el alijo; si no hay, se compran las cajas que quieras.
func _repuesto(t: String, c: Dictionary) -> void:
	var id := str(c.id)
	if int(c.hay) > 0:
		if REJ._pasar(Profile.contents, id, int(c.hay), ["pack"]) > 0:
			_hecho()
		return
	var entran: int = REJ.libres(Profile.contents.pack, REJ.ancho("pack")) * REJ.apila(id) / int(c.caja)
	COMPRAR.abrir(self, {"nom": "%s de repuesto" % PZ.nombre_bala(arma, t), "e": RUI.muestra(id), "txt": "Van a tu mochila. En la partida los cargadores se llenan solos de ahí hasta que se terminen.",
		"precio": COMPRAR.TIENDA.precio(id), "max": clampi(entran, 1, 99), "por": int(c.caja), "unidad": "balas", "hace": func(n: int) -> bool:
			if not MC.comprar_balas(id, n):
				return false
			REJ._pasar(Profile.contents, id, n * int(c.caja), ["pack"])
			_hecho()
			return true})

func _llenar(ls: Array, t: String) -> void:
	var n := 0
	for l in ls:
		n += MC.meter(l, t)
	Profile.select_ammo(arma, t)
	if n > 0:
		_hecho()
## Rápidas: vuelve a la común. Las que tenía adentro van a tu alijo.
func _comun(ls: Array) -> void:
	for i in range(ls.size() - 1, -1, -1):
		var l: Array = ls[i]
		if CARG.tipo(str(MC.en(l).id)) != "std":
			MC.vaciar(l)
			var e := MC.en(l)
			if not e.is_empty():
				MC._dejar(l, {"id": CARG.con_tipo(str(e.id), "std"), "n": 0})
	Profile.select_ammo(arma, "std")
	_hecho()
func _comprar_y_llenar(ls: Array, t: String, c: Dictionary) -> void:
	var nom := PZ.nombre_bala(arma, t)
	var sobra: int = int(c.hay) + int(c.cajas) * int(c.caja) - int(c.faltan)
	COMPRAR.abrir(self, {"nom": "%s para %s" % [nom, "tu arma" if ls.size() == 1 and str(ls[0][0]) == "arma" else (("este " if MC.fisica(arma) else "esta ") + _u(1) if ls.size() == 1 else "los %d" % ls.size())], "e": RUI.muestra("ammo:" + Ammo.item_id(arma, t)),
		"txt": "%d balas (%d caja%s de %d). Quedan llenos%s." % [int(c.cajas) * int(c.caja), int(c.cajas), "" if int(c.cajas) == 1 else "s", int(c.caja), " y te sobran %d en el alijo" % sobra if sobra > 0 else ""],
		"precio": int(c.precio), "hace": func(_n: int) -> bool:
			if not MC.comprar_y_llenar(arma, ls, t):
				return false
			Profile.select_ammo(arma, t)
			_hecho()
			return true})

func _panel_agregar(op: VBoxContainer, fila: Callable) -> void:
	var v := K.boton("VOLVER A LAS BALAS", "atras", Vector2(0, 44), "", 16)
	v.name = "VolverBalas"
	v.pressed.connect(agregar)
	op.add_child(v)
	var lugar := _hay_lugar()
	if not MC.fisica(arma):
		_cabeza(op, "AGREGAR CARTUCHERA", "Cada una lleva %d cartuchos." % CARG.CARTUCHERA + (" Las comunes van gratis: sólo sumá de las otras." if rapida else ""))
		for t in TIPOS:
			if Ammo.data().items.has(Ammo.item_id(arma, t)) and not (rapida and t == "std"):
				op.add_child(_fila_cartuchera(t, lugar, fila))
		return
	_cabeza(op, "AGREGAR CARGADOR", "En la partida entran llenos de estándar, gratis." if rapida else "Vienen vacíos: después los llenás con la bala que quieras.")
	for q in tipos(arma):
		var g := MC.todos(arma, ["alijo"] + (["bolsa", "pack", "caja"] if rapida else [])).filter(func(l): return CARG.letra(str(MC.en(l).id)) == str(q.tam))
		var falta: bool = Progression.level() < int(q.nivel)
		var compra := func(): _comprar_cargador(str(q.id))
		var bc := "NIVEL %d" % int(q.nivel) if falta else "COMPRAR · %s CR" % Armory._fmt(int(q.precio))
		var pc: bool = not falta and Profile.credits >= int(q.precio) and lugar != ""
		var f: Control
		if g.is_empty():
			f = fila.call(str(q.id), str(q.nom), str(q.txt), "", bc if lugar != "" else "NO QUEDA LUGAR", false, pc, pc, Callable(), compra)
		else:
			f = fila.call(str(q.id), str(q.nom), str(q.txt), "GUARDADOS %d" % g.size(), {"mano": "PONER EN EL CHALECO", "lejos": "CHALECO LLENO · A LA MOCHILA", "": "NO QUEDA LUGAR"}[lugar], false, lugar != "", lugar != "", Callable(), func(): _traer(g))
			var b := K.boton(bc, "", Vector2(0, 38), "", 15)
			b.name = "Comprar"
			b.disabled = not pc
			b.pressed.connect(compra)
			f.get_child(0).get_child(1).add_child(b)
		f.name = "Tam_" + ("std" if str(q.tam) == "" else str(q.tam))
		op.add_child(f)

func _fila_cartuchera(t: String, lugar: String, fila: Callable) -> Control:
	var id := "ammo:" + Ammo.item_id(arma, t)
	var hay := Profile._stash_have(id)
	var niv: int = COMPRAR.TIENDA.nivel_pide(id)
	var pr: int = COMPRAR.TIENDA.precio(id)
	var caja: int = COMPRAR.TIENDA.caja_de(id)
	var cajas := ceili(maxf(CARG.CARTUCHERA - hay, 0) / caja)
	var pone := func() -> bool:
		var c: String = CARG.id_de(arma, t)
		var n: int = REJ._pasar(Profile.contents, c, CARG.CARTUCHERA, CARG.A_MANO + ([] if rapida else LEJOS))
		if n > 0:
			_hecho()
		return n > 0
	var falta: bool = cajas > 0 and Progression.level() < niv
	var bt := "NO QUEDA LUGAR" if lugar == "" else ("NIVEL %d" % niv if falta else ("AGREGAR %d" % CARG.CARTUCHERA if cajas == 0 else "COMPRAR Y AGREGAR · %s CR" % Armory._fmt(pr * cajas)))
	var hace := func():
		if cajas == 0:
			pone.call()
			return
		COMPRAR.abrir(self, {"nom": PZ.nombre_bala(arma, t), "txt": "%d caja de %d. Va a una cartuchera y lo que sobre, al alijo." % [cajas, caja], "e": RUI.muestra(id), "precio": pr * cajas, "hace": func(_n: int) -> bool:
			return MC.comprar_balas(id, cajas) and pone.call()})
	var f: Control = fila.call(id, PZ.nombre_bala(arma, t), PZ.bala_dice(arma, t), "TENÉS %d" % hay if hay > 0 else "", bt, false, lugar != "" and not falta and Profile.credits >= pr * cajas, cajas == 0, Callable(), hace)
	f.name = "Bala_" + t
	return f

## Dónde entra uno más: «mano», «lejos» (sólo en la extracción) o «» si no hay lugar.
func _hay_lugar() -> String:
	for q in [["mano", CARG.A_MANO]] + ([] if rapida else [["lejos", ["bolsa", "pack"]]]):
		if q[1].any(func(k): return REJ.libres(Profile.contents.get(k, []), REJ.ancho(k)) > 0):
			return q[0]
	return ""
## Se lleva uno de los guardados: el más lleno.
func _traer(g: Array) -> void:
	g.sort_custom(func(x, y): return int(MC.en(x).n) > int(MC.en(y).n))
	if MC.llevar(g[0], "mano") or not rapida and MC.llevar(g[0], "lejos"):
		_hecho()
	else:
		dice.emit("No queda lugar.")
## Compra los que quieras de una vez y van derecho al chaleco; los que no entren, a la mochila o al alijo.
func _comprar_cargador(id: String) -> void:
	var entran := 0
	for k in CARG.A_MANO + ([] if rapida else ["bolsa", "pack"]):
		entran += REJ.libres(Profile.contents.get(k, []), REJ.ancho(k))
	COMPRAR.abrir(self, {"nom": CARG.nombre(id), "txt": "Van a tu chaleco%s." % (" y en la partida entran llenos" if rapida else ", vacíos: después elegís la bala"), "e": RUI.muestra(id), "precio": COMPRAR.TIENDA.precio(id), "max": clampi(entran, 1, 10),
		"hace": func(n: int) -> bool:
			if not MC.comprar_y_llevar(id, n, not rapida):
				return false
			agregando = false
			_hecho()
			return true})

## Los tamaños que existen para esa arma: [{tam, id, nom, txt, precio, nivel}].
static func tipos(w: String) -> Array:
	var o := []
	for l in CARG.tamanos(w):
		var id: String = CARG.id_de(w, "std", l)
		o.append({"tam": l, "id": id, "nom": CARG.nombre(id), "txt": "Entran %d. %s" % [CARG.cabe(id), DICE_TAM[l]], "precio": COMPRAR.TIENDA.precio(id), "nivel": COMPRAR.TIENDA.nivel_pide(id),
			"tengo": MC.tengo(w, l), "puesto": not MC.puesto(w).is_empty() and CARG.letra(str(MC.puesto(w).id)) == l})
	return o
## (ARMERÍA) Le pone al arma uno de ese tamaño, de los que tenés: el más lleno; si está vacío, lo llena con la bala elegida.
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
static func comprar_tipo(desde: Node, id: String, listo := Callable()) -> void:
	COMPRAR.de_tienda(desde, id, listo, CARG.nombre(id), "Van vacíos a tu alijo: los llenás con las balas que quieras.")

# ------------------------------------------------------------------------------------------------ dibujo

## La fila: [lugar, id, balas (−1 = sin cargador), «arma» | «mano» | «lejos» | «presta»], y al final AGREGAR.
class Tira extends Control:
	var fis := true
	var lista := []
	var titulo := ["", Color.WHITE]
	var sel := []
	var todos := false
	var agrega := false
	var con_mas := true
	signal tocado(l: Array)
	signal suma
	var _p := Vector2.ZERO
	const ALTO_T := 24.0
	const AIRE := 16.0                    ## entre el arma, el chaleco y la mochila
	func _cuadros() -> Array:
		var n := lista.size() + (1 if con_mas else 0)
		var cortes := 1 if con_mas else 0
		for i in range(1, lista.size()):
			cortes += 1 if _grupo(i) != _grupo(i - 1) else 0
		var an := minf((size.x - cortes * AIRE + 6.0) / maxf(n, 1) - 6.0, 84.0)
		var o := []
		var x := 0.0
		for i in n:
			if i > 0 and (i == lista.size() or _grupo(i) != _grupo(i - 1)):
				x += AIRE
			o.append(Rect2(x, ALTO_T, an, size.y - ALTO_T))
			x += an + 6.0
		return o
	func _grupo(i: int) -> String:
		return "mano" if lista[i][3] == "presta" else str(lista[i][3])
	func _draw() -> void:
		K.pinta(self, str(titulo[0]), Vector2(0, 16), 16, titulo[1], 0, 700, false)
		var cs := _cuadros()
		for i in lista.size():
			var r: Rect2 = cs[i]
			var id := str(lista[i][1])
			var n := int(lista[i][2])
			var g := str(lista[i][3])
			var on: bool = todos and n >= 0 or not sel.is_empty() and sel == lista[i][0]
			var solo: bool = not sel.is_empty() and on
			draw_rect(r, Color(0.07, 0.09, 0.115, 0.94).lerp(K.FUERTE, 0.22 if solo else 0.0))
			draw_rect(r.grow(-0.5), K.FUERTE if on else Color(K.LINEA, 0.6), false, 2.0 if on else 1.0)
			var c: int = CARG.cabe(id) if g != "arma" or fis else maxi(n, 1)
			CDIB.pinta(self, Rect2(r.position + Vector2(4, 17), r.size - Vector2(8, 38)), id, maxi(n, 0), 0.25 if n < 0 else (0.55 if g == "presta" else 1.0))
			var rot: String = {"arma": "EN EL ARMA", "lejos": "MOCHILA", "presta": "PRESTADO" if fis else "GRATIS"}.get(g, "")
			if rot != "":
				K.pinta(self, rot, Vector2(r.get_center().x, r.position.y + 13), 12 if r.size.x > 66 else 9, K.FUERTE if g == "arma" else K.SUAVE, 1, 700, false)
			if n > 0:                                         # el color de la bala que lleva
				draw_rect(Rect2(r.position.x + 1, r.end.y - 3, r.size.x - 2, 3), RUI.COL[RUI.nivel(CARG.bala(id))].lightened(0.15))
			K.pinta(self, "NO TIENE" if n < 0 else ("VACÍO" if n == 0 else (str(n) if n >= c else "%d/%d" % [n, c])), Vector2(r.get_center().x, r.end.y - 7), 16 if n > 0 else 13, K.ROJO if n <= 0 else (K.TEXTO if n >= c else K.FUERTE), 1, 800, false)
		if con_mas:
			var r2: Rect2 = cs[-1]
			draw_rect(r2, Color(K.FUERTE, 0.28 if agrega else 0.10))
			draw_rect(r2.grow(-0.5), K.FUERTE, false, 2.0 if agrega else 1.0)
			K.pinta(self, "+", Vector2(r2.get_center().x, r2.get_center().y + 9), 38, K.FUERTE, 1, 700, false)
			K.pinta(self, "AGREGAR", Vector2(r2.get_center().x, r2.end.y - 7), 14 if r2.size.x > 66 else 10, K.FUERTE, 1, 700, false)
	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_p = ev.position
			elif ev.position.distance_to(_p) < 14.0:
				var cs := _cuadros()
				for i in cs.size():
					if (cs[i] as Rect2).grow(3).has_point(ev.position):
						if i < lista.size():
							tocado.emit(lista[i][0])
						else:
							suma.emit()
						return
