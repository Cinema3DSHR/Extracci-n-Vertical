class_name StashScreen
extends Control
## PREPARAR EQUIPO (extracción). Se abre desde el contrato: se arma el equipo y LISTO entra a la torre (dueño 25/12/2026: «elijo la extracción, preparo el equipo, le doy
## a OK, si tengo errores corrijo y me deja pasar»). LISTO revisa el equipo y avisa lo que falte: systems/ui/avisos_salida.gd. Cuatro hojas:
##   EQUIPO   el alijo en rejilla, el operador con todo lo que lleva puesto y sus contenedores (cinturón, chaleco, mochila y caja de seguridad)
##   CARGADORES  cuántos lleva cada arma, con qué bala, y si van a mano o en la mochila (systems/ui/cargadores_ui.gd)
##   ARMAS    el banco: cada arma con sus siete lugares de piezas y su munición por niveles (systems/ui/banco_armas.gd)
##   TELAS    camuflaje del traje y del equipo
## Un toque elige (abajo a la derecha aparece qué es y qué se puede hacer); otro toque en una casilla libre lo lleva ahí; dos toques hacen lo lógico y manteniendo
## apretado se arrastra. Lo que está en los contenedores sale con el operador; si te bajan, el cinturón y la caja se salvan.

signal closed
signal listo                          ## a la partida
signal tienda

const K := preload("res://systems/ui/kit_ui.gd")
const REJ := preload("res://systems/inventory/rejilla.gd")
const RUI := preload("res://systems/ui/rejilla_ui.gd")
const TIENDA := preload("res://systems/inventory/tienda.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const FICHA := preload("res://systems/ui/ficha_objeto.gd")
const BANCO := preload("res://systems/ui/banco_armas.gd")
const CARG := preload("res://systems/inventory/cargadores.gd")
const CUI := preload("res://systems/ui/cargadores_ui.gd")
const AVISOS := preload("res://systems/ui/avisos_salida.gd")
const PREP := preload("res://systems/ui/preparar_incursion.gd")
const RAP := preload("res://systems/ui/preparar_rapida.gd")
const CEL := 42                       ## lado de las casillas de lo que lleva encima
const LUGAR := {"helmet": "CABEZA", "cara": "CARA", "ojos": "LENTES", "oidos": "OÍDOS", "noche": "NOCHE", "guilli": "GUILLI", "vest": "CHALECO", "cuello": "CUELLO", "ingle": "INGLE", "belt": "CINTURÓN", "bolsa": "BOLSA", "pack": "MOCHILA",
	"primary": "PRINCIPAL", "secondary": "SECUNDARIA"}

var contrato := {}                    ## la partida que se prepara (cfg de scenes/main.gd)
static var hoja := "equipo"           ## con la que se abre: vuelve a donde estabas después de la tienda
var _hoja_carg
var _avisos
var _b_reponer: Button
var _pie: Control
var _modo := ""
var _filtro := ""
var _sel := {}
var _stage: OperatorStage
var _cuerpo: Control
var _hoja_eq: Control
var _hoja_tela: Control
var _banco
var _alijo
var _cont := {}
var _rot := {}
var _puestos := {}
var _ficha: VBoxContainer
var _info: Label
var _credits: Label
var _tabs := {}
var _chips := {}
var _b_ampliar: Button
var _b_valor: Button
var _dirty := false
var _que_tela := "traje"
var _comprar := ""
static var abre_con := ""             ## lugar del cuerpo que se tocó en la pantalla del contrato
var _para := ""                      ## lugar del que se está eligiendo («helmet»…): la lista tapa el alijo
var _lista: Control
var _solo := ""                      ## arma con la que se abre el banco

# ------------------------------------------------------------------------------------------------ un puesto del cuerpo

class Puesto extends Control:
	var lugar := ""
	var titulo := ""
	var e := {}
	var elegido := false
	var recibe := Callable()
	var suelta := Callable()
	signal tocado
	signal doble
	var _p := Vector2.ZERO
	var _ult := -1.0
	var _sobre := false
	func _init(l: String, t: String, s: Vector2) -> void:
		lugar = l
		titulo = t
		custom_minimum_size = s
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if e.is_empty():
			draw_rect(r, Color(0.045, 0.058, 0.075, 0.86))
			draw_rect(r.grow(-0.5), Color(0.30, 0.37, 0.44, 0.45), false, 1.0)
			RUI.K.pinta(self, "+", Vector2(size.x * 0.5, size.y * 0.5 + 16), 28, Color(RUI.K.FUERTE, 0.75), 1, 600, false)          # se toca y sale qué ponerse
		else:
			RUI.pinta_objeto(self, r, e, false, elegido)
		if elegido or _sobre:
			draw_rect(r.grow(-1.0), RUI.K.VERDE if _sobre else RUI.K.FUERTE, false, 2.0)
		RUI.K.pinta(self, titulo, Vector2(6, 15), 13, Color(RUI.K.TEXTO, 0.55 if e.is_empty() else 0.85), 0, 600)
	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_p = ev.position
			elif ev.position.distance_to(_p) < 14.0:
				var ya := Time.get_ticks_msec() / 1000.0
				if ya - _ult < 0.38 and not e.is_empty():
					doble.emit()
				else:
					tocado.emit()
				_ult = ya
	func _get_drag_data(_at: Vector2) -> Variant:
		if e.is_empty():
			return null
		var m := Control.new()
		var d := Control.new()
		m.add_child(d)
		d.size = size
		d.position = -size * 0.5
		var x := e
		d.draw.connect(func(): RUI.pinta_objeto(d, Rect2(Vector2.ZERO, d.size), x, false, true))
		set_drag_preview(m)
		var o := e.duplicate()
		o["_t"] = REJ.tam(("w_" if e.t == "wslot" else "eq_") + str(e.id))
		return o
	func _can_drop_data(_at: Vector2, d: Variant) -> bool:
		var si: bool = d is Dictionary and recibe.is_valid() and recibe.call(d, 0)
		if si != _sobre:
			_sobre = si
			queue_redraw()
		return si
	func _drop_data(_at: Vector2, d: Variant) -> void:
		_sobre = false
		suelta.call(d, 0)
	func _notification(q: int) -> void:
		if (q == NOTIFICATION_DRAG_END or q == NOTIFICATION_MOUSE_EXIT) and _sobre:
			_sobre = false
			queue_redraw()

# ------------------------------------------------------------------------------------------------ armado

func _ready() -> void:
	REJ.al_dia()
	theme = UiTheme.make()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	K.fondo(self, "mer_armeria_3", 0.26)
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 20)
	root.add_theme_constant_override("separation", 10)
	add_child(root)
	var top := K.cabeza("PREPARAR EQUIPO", func(): closed.emit())
	root.add_child(top)
	_credits = top.get_node("Creditos")
	for q in [["equipo", "EQUIPO", "mochila"], ["cargadores", "CARGADORES", "municion"], ["armas", "ARMAS", "fusil"], ["telas", "TELAS", "persona"]]:
		var b := K.boton(q[1], q[2], Vector2(182 if q[0] == "cargadores" else 132, 48), "", 19)
		b.pressed.connect(func(): _ir(q[0]))
		top.add_child(b)
		top.move_child(b, 2 + _tabs.size())
		_tabs[q[0]] = b
	_cuerpo = Control.new()
	_cuerpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_cuerpo)
	_pie = _armar_pie()
	root.add_child(_pie)
	_stage = OperatorStage.new()
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cuerpo.add_child(_stage)
	_armar_equipo()
	Profile.changed.connect(_marcar)
	if abre_con != "":
		_para = abre_con
		hoja = "equipo"
		abre_con = ""
	_ir("armas" if _solo != "" else hoja)
	_devolucion()

func _panel(margen := 10) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.88), 2, K.LINEA, 1, margen, 8))
	return p

func _armar_equipo() -> void:
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cuerpo.add_child(h)
	_hoja_eq = h
	# --- el alijo
	var lp := _panel()
	h.add_child(lp)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	lp.add_child(lv)
	var fc := HBoxContainer.new()
	fc.add_theme_constant_override("separation", 3)
	lv.add_child(fc)
	for f in REJ.FILTROS:
		var b := K.boton(f[0], "", Vector2(0, 36), "", 14)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for s in ["normal", "hover", "pressed"]:
			var cj: StyleBoxFlat = b.get_theme_stylebox(s).duplicate()
			cj.content_margin_left = 3
			cj.content_margin_right = 3
			b.add_theme_stylebox_override(s, cj)
		b.pressed.connect(func():
			_filtro = f[1]
			_marcar())
		fc.add_child(b)
		_chips[f[1]] = b
	var sc := SafeScroll.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.custom_minimum_size = Vector2(REJ.ALIJO_AN * 42 + 8, 0)
	lv.add_child(sc)
	_alijo = RUI.new("alijo", REJ.ALIJO_AN, 0)
	_conectar(_alijo)
	sc.add_child(_alijo)
	var pie := HBoxContainer.new()
	pie.add_theme_constant_override("separation", 6)
	lv.add_child(pie)
	_info = K.texto("", 15, K.SUAVE, 600)
	_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pie.add_child(_info)
	_b_ampliar = K.boton("", "", Vector2(0, 42), "", 15)
	_b_ampliar.pressed.connect(func(): _decir("Alijo más grande." if REJ.ampliar() else "No te alcanzan los créditos."))
	pie.add_child(_b_ampliar)
	_b_valor = K.boton("", "", Vector2(0, 42), "", 15)
	_b_valor.pressed.connect(func():
		var v: int = TIENDA.vender_valioso()
		_sel = {}
		_decir("Vendiste lo valioso por %s CR." % Armory._fmt(v)))
	pie.add_child(_b_valor)
	# --- el operador con sus puestos
	var m := Control.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(m)
	var arriba := HBoxContainer.new()
	arriba.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	arriba.offset_bottom = -104
	arriba.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(arriba)
	for col in [["helmet", "ojos", "oidos", "cara", "noche", "guilli"], ["vest", "cuello", "belt", "bolsa", "ingle", "pack"]]:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 8)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		arriba.add_child(v)
		for k in col:
			var p := _puesto(k, Vector2(88, 0))
			p.size_flags_vertical = Control.SIZE_EXPAND_FILL
			v.add_child(p)
		if arriba.get_child_count() == 1:
			var aire := Control.new()
			aire.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			aire.mouse_filter = Control.MOUSE_FILTER_IGNORE
			arriba.add_child(aire)
	var ab := HBoxContainer.new()
	ab.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	ab.offset_top = -96
	ab.add_theme_constant_override("separation", 8)
	m.add_child(ab)
	for k in ["primary", "secondary"]:
		var p2 := _puesto(k, Vector2(0, 96))
		p2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ab.add_child(p2)
	# --- lo que lleva encima
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	h.add_child(rv)
	var rp := _panel()
	rv.add_child(rp)
	var rr := VBoxContainer.new()
	rr.add_theme_constant_override("separation", 4)
	rp.add_child(rr)
	var f1 := HBoxContainer.new()
	f1.add_theme_constant_override("separation", 14)
	rr.add_child(f1)
	var iz := VBoxContainer.new()
	iz.custom_minimum_size.x = 6 * CEL
	iz.add_theme_constant_override("separation", 4)
	f1.add_child(iz)
	var de := VBoxContainer.new()
	de.add_theme_constant_override("separation", 4)
	f1.add_child(de)
	for q in [["belt", iz], ["vest", iz], ["bolsa", de], ["caja", de], ["pack", rr]]:
		var t := K.texto("", 14, K.SUAVE, 600)
		_rot[q[0]] = t
		q[1].add_child(t)
		var g = RUI.new(q[0], 6, 0, float(CEL))
		g.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_conectar(g)
		_cont[q[0]] = g
		q[1].add_child(g)
	# --- qué es lo que tocaste y qué se puede hacer: sobre los pies del operador, arriba de las armas; crece para arriba
	var fp := _panel(12)
	fp.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	fp.grow_vertical = Control.GROW_DIRECTION_BEGIN
	fp.offset_top = -104
	fp.offset_bottom = -104
	m.add_child(fp)
	m.resized.connect(func():                                 # en pantallas angostas ocupa todo el ancho
		fp.offset_left = 96.0 if m.size.x > 560.0 else 0.0
		fp.offset_right = -fp.offset_left)
	_ficha = FICHA.new(0.0)
	fp.add_child(_ficha)

## Abajo, siempre a la vista: a qué se entra, cargar solo, reponer y LISTO.
func _armar_pie() -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.92), 2, K.LINEA, 1, 14, 6))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	var t := Control.new()
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.custom_minimum_size = Vector2(300, 52)
	t.name = "resumen"
	t.draw.connect(func():
		var a := "MERIDIANO" if contrato.is_empty() else str(contrato.nombre)
		var w := K.pinta(t, a, Vector2(0, 22), 21, K.FUERTE, 0, 800, false)
		if not contrato.is_empty():
			K.pinta(t, "%d rivales" % int(contrato.n), Vector2(w + 12, 22), 17, K.TEXTO, 0, 600, false)
		var c := CARG.cuenta(Profile.contents, str(Profile.equipped.get("primary", "")))
		var x := K.pinta(t, "%d cargadores a mano" % c.mano, Vector2(0, 45), 16, K.ROJO if c.mano == 0 else K.VERDE, 0, 600, false)
		if c.lejos > 0:
			x += K.pinta(t, " · %d en la mochila" % c.lejos, Vector2(x, 45), 16, K.FUERTE, 0, 600, false)
		K.pinta(t, "  ·  arriesgás %s" % PREP.miles(PREP.en_riesgo()), Vector2(x, 45), 16, K.SUAVE, 0, 500, false))
	h.add_child(t)
	var ti := K.boton("TIENDA", "tienda", Vector2(120, 52), "", 17)
	ti.pressed.connect(func(): tienda.emit())
	h.add_child(ti)
	_b_reponer = K.boton(" ", "moneda", Vector2(0, 52), "", 17)
	_b_reponer.pressed.connect(func():
		var c := PREP.reponer(true)
		Sfx.play_ui("ui_confirm", -8.0)
		_decir("Compraste lo que faltaba por %s CR." % Armory._fmt(c)))
	h.add_child(_b_reponer)
	var llenar := K.boton("CARGAR SOLO", "rayo", Vector2(170, 52), "", 17)
	llenar.name = "cargar_solo"
	llenar.pressed.connect(func():
		REJ.llenar()
		Sfx.play_ui("nf_mochila", -6.0)
		_decir("Listo: cargadores a mano, curación y granadas."))
	h.add_child(llenar)
	var l := K.boton("LISTO", "listo", Vector2(210, 52), "fuerte", 26)
	l.name = "listo"
	l.pressed.connect(_listo)
	h.add_child(l)
	return p

## LISTO: si hay algo flojo, avisa; si no, adentro.
func _listo() -> void:
	REJ.al_dia()
	Profile.save()
	if AVISOS.lista().is_empty():
		Sfx.play_ui("ui_confirm", -6.0)
		listo.emit()
		return
	Sfx.play_ui("nf_mochila", -8.0)
	_cerrar_avisos()
	_avisos = AVISOS.new()
	_avisos.entrar.connect(func():
		Sfx.play_ui("ui_confirm", -6.0)
		listo.emit())
	_avisos.corregir.connect(_cerrar_avisos)
	_avisos.ir.connect(func(q: String):
		_cerrar_avisos()
		if q == "tienda":
			tienda.emit()
		else:
			if q == "equipo":
				_filtro = "arma"
			_ir(q))
	add_child(_avisos)
func _cerrar_avisos() -> void:
	if _avisos != null and is_instance_valid(_avisos):
		_avisos.queue_free()
	_avisos = null

func _conectar(g) -> void:
	g.tocado.connect(func(e: Dictionary, i: int): _tocar(e, g.lugar, i))
	g.doble.connect(_doble)
	g.recibe = func(e: Dictionary, i: int) -> bool: return _puede(e, g.lugar, i)
	g.suelta = func(e: Dictionary, i: int): _llevar(e, g.lugar, i)

func _puesto(k: String, s: Vector2) -> Puesto:
	var p := Puesto.new(k, LUGAR[k], s)
	p.tocado.connect(func(): _tocar(p.e, "slot:" + k, 0))
	p.doble.connect(func(): _doble(p.e))
	p.recibe = func(e: Dictionary, i: int) -> bool: return _puede(e, "slot:" + k, i)
	p.suelta = func(e: Dictionary, i: int): _llevar(e, "slot:" + k, i)
	_puestos[k] = p
	return p

func _ir(m: String) -> void:
	_modo = m
	for q in _tabs:
		var on: bool = q == m
		var b: Button = _tabs[q]
		b.add_theme_stylebox_override("normal", K.caja(K.FUERTE if on else Color(K.PIZARRA, 0.92), 2, K.LINEA, 0 if on else 1))
		for c in ["font_color", "icon_normal_color"]:
			b.add_theme_color_override(c, K.NOCHE if on else K.TEXTO)
	hoja = m
	_hoja_eq.visible = m == "equipo"
	if m == "cargadores" and _hoja_carg == null:
		_hoja_carg = CUI.new()
		_hoja_carg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_hoja_carg.dice.connect(_decir)
		_cuerpo.add_child(_hoja_carg)
	if _hoja_carg:
		_hoja_carg.visible = m == "cargadores"
	if m == "armas" and _banco == null:
		_banco = BANCO.new()
		_banco.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if _solo != "":
			_banco.arma = _solo
		_cuerpo.add_child(_banco)
	if _banco:
		_banco.visible = m == "armas"
	if _hoja_tela:
		_hoja_tela.queue_free()
		_hoja_tela = null
	_stage.visible = m in ["equipo", "telas"]
	_stage.offset_left = 460.0 if m == "equipo" else 620.0
	_stage.offset_right = -420.0 if m == "equipo" else 0.0
	_stage.offset_bottom = -170.0 if m == "equipo" else 0.0
	_stage.focus(0.90 if m == "equipo" else 0.94, 4.5 if m == "equipo" else 4.0)
	_marcar()

func _marcar() -> void:
	if not _dirty:
		_dirty = true
		_rehacer.call_deferred()

# ------------------------------------------------------------------------------------------------ mover cosas

func _lugar_de(e: Dictionary) -> String:
	match str(e.t):
		"slot": return str(e.kind)
		"worn", "wslot": return "slot:" + str(e.slot)
	return "alijo"

func _puede(e: Dictionary, a: String, i: int) -> bool:
	var de := _lugar_de(e)
	if a == "alijo":
		return de != "alijo"
	var id := str(e.id)
	if a.begins_with("slot:"):
		var k := a.substr(5)
		match str(e.t):
			"weapon": return Profile.slot_for(id) == k
			"gear": return str(Gear.def(id).kind) == k
		return k in ["primary", "secondary"] and id.begins_with("pz_") and str(Profile.equipped.get(k, "")) != "" and PZ.admite(str(Profile.equipped[k]), id.substr(3))
	if not str(e.t) in ["supply", "slot"] or not REJ.va_en(a, id):
		return false
	var arr: Array = Profile.contents[a]
	var an := REJ.ancho(a)
	var sin: int = int(e.i) if de == a else -1
	if i < 0 or i >= arr.size():
		return false
	var s: int = REJ.tapadas(arr, an, sin)[i]
	if s >= 0:
		return str(arr[s].id) == id and int(arr[s].n) < REJ.apila(id)
	return REJ._entra(arr, an, i, REJ.tam(id), 0, sin) or REJ._entra(arr, an, i, REJ.tam(id), 1, sin)

func _llevar(e: Dictionary, a: String, i: int) -> void:
	if not _puede(e, a, i):
		return
	var ok := false
	var id := str(e.id)
	if a == "alijo":
		match str(e.t):
			"slot": ok = REJ.sacar(str(e.kind), int(e.i))
			"worn":
				ok = REJ.desvestir(str(e.slot))
				if not ok:
					_decir("El equipo de entrada no se saca." if EQUIPO.es_fija(id) else "Primero cambiá la bolsa: ésta sólo cuelga de ese cinturón.")
			"wslot": ok = Profile.unequip(str(e.slot))
	elif a.begins_with("slot:"):
		match str(e.t):
			"weapon":
				Profile.equip(id)
				ok = true
			"gear":
				var no: String = REJ.por_que(int(e.idx))
				if no != "":
					_decir(no)
					return
				ok = REJ.vestir(int(e.idx))
			"supply": ok = TIENDA.montar(str(Profile.equipped[a.substr(5)]), id.substr(3))
	elif str(e.t) == "supply":
		ok = REJ.guardar(id, int(e.n), a, i) > 0
	else:
		ok = REJ.mover(Profile.contents, str(e.kind), int(e.i), a, i)
		if ok:
			Profile.save()
			Profile.changed.emit()
	if ok:
		Sfx.play_ui("nf_pieza" if id.begins_with("pz_") and a.begins_with("slot:") else "nf_mochila", -9.0)
		_sel = {}
		_marcar()

func _doble(e: Dictionary) -> void:
	if e.is_empty():
		return
	match str(e.t):
		"supply":
			var id := str(e.id)
			var c := CARG.del_perfil(id) if id.begins_with("ammo:") else ""
			if c != "":                                            # balas de tus armas: van en un cargador
				if REJ.cargar_uno(_arma_de(c), CARG.tipo(c), ["vest", "belt", "bolsa", "pack"]) > 0:
					Sfx.play_ui("nf_pieza", -7.0)
					Profile.save()
					Profile.changed.emit()
				else:
					_decir("No queda lugar para otro cargador.")
			elif REJ.guardar(id, int(e.n)) > 0:
				Sfx.play_ui("nf_mochila", -9.0)
				_sel = {}
			else:
				_decir("No entra: no quedan casillas libres juntas donde pueda ir.")
		"slot", "worn": _llevar(e, "alijo", 0)
		"weapon": _llevar(e, "slot:" + Profile.slot_for(str(e.id)), 0)
		"gear": _llevar(e, "slot:" + str(Gear.def(str(e.id)).kind), 0)
		"wslot": _al_banco(str(e.id))
	_marcar()

func _tocar(e: Dictionary, lug: String, i: int) -> void:
	if e.is_empty():
		if not _sel.is_empty() and i >= 0 and _puede(_sel, lug, i):
			_llevar(_sel, lug, i)
			return
		_sel = {}
		if lug.begins_with("slot:"):                              # puesto vacío: muestra qué hay en el alijo para ese lugar
			if lug.substr(5) in ["primary", "secondary"]:
				_filtro = "arma"
			else:                                                     # y si es del cuerpo, la lista de lo que podés ponerte: tuyo o de la tienda
				_para = lug.substr(5)
				Sfx.play_ui("ui_click", -16.0)
	else:
		_sel = e
		Sfx.play_ui("ui_click", -16.0)
	_marcar()

static func _arma_de(carg: String) -> String:
	for s in ["primary", "secondary"]:
		if CARG.va_con(carg, str(Profile.equipped.get(s, ""))):
			return str(Profile.equipped[s])
	return ""

func _al_banco(id: String) -> void:
	_solo = id
	if _banco:
		_banco.elegir(id)
	_ir("armas")

func _decir(t: String) -> void:
	_ficha.aviso(t)
	if _modo != "equipo":                                     # las otras hojas no tienen ficha: un cartelito arriba del pie
		_cartel(t, 1.7)

func _cartel(t: String, seg: float) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", K.caja(K.FUERTE, 2, K.FUERTE, 0, 16, 7))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(K.texto(t, 19, K.NOCHE, 700))
	add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	p.offset_top = -138
	p.offset_bottom = -98
	var tw := p.create_tween()
	tw.tween_interval(seg)
	tw.tween_property(p, "modulate:a", 0.0, 0.3)
	tw.tween_callback(p.queue_free)

## El equipo que ya no existe se pagó a su precio (rejilla.gd › _retiradas): se avisa una sola vez.
func _devolucion() -> void:
	var cr := int(Profile.selected.get("devuelto", 0))
	if cr > 0:
		Profile.selected.erase("devuelto")
		Profile.save()
		_cartel("Equipo nuevo: lo que ya no existe se te devolvió en créditos (+%s CR)" % Armory._fmt(cr), 7.0)

# ------------------------------------------------------------------------------------------------ dibujo (se rehace cuando algo cambia)

func _rehacer() -> void:
	_dirty = false
	if not is_inside_tree():
		return
	_credits.text = "%s CR" % Armory._fmt(Profile.credits)
	_pie.find_child("resumen", true, false).queue_redraw()
	var rc := PREP.reponer(false)
	_b_reponer.visible = rc > 0
	_b_reponer.text = "  COMPRAR LO QUE FALTA · %s" % Armory._fmt(rc)
	_b_reponer.disabled = Profile.credits < rc / 3
	match _modo:
		"equipo": _ver_equipo()
		"armas": _banco.refrescar()
		"cargadores": _hoja_carg.refrescar()
		"telas": _ver_telas()
	if _modo != "armas":
		_vestir()

func _vestir() -> void:
	var w := str(Profile.equipped.get("primary", ""))
	if w == "":
		w = str(Profile.equipped.get("secondary", ""))
	var pz: Dictionary = TIENDA.piezas(w) if w != "" else {}
	if _stage.op and _stage.get_meta("en_mano", "?") != w + str(pz):
		_stage.set_meta("en_mano", w + str(pz))
		_stage.hold(w, pz)
	if _stage.op:
		var q := EQUIPO.de_perfil()
		var t := ""
		if _modo == "telas" and _comprar != "":                 # se la prueba antes de comprarla
			if _que_tela == "traje":
				q.traje = _comprar
			elif q.piezas.get(_que_tela) is Dictionary:
				q.piezas[_que_tela] = (q.piezas[_que_tela] as Dictionary).merged({"col": _comprar}, true)
			else:
				t = _comprar
		EQUIPO.vestir(_stage.op, q, t)

func _ver_equipo() -> void:
	for f in _chips:
		var on: bool = f == _filtro
		(_chips[f] as Button).add_theme_color_override("font_color", K.FUERTE if on else K.SUAVE)
	var l := REJ.del_alijo(_filtro)
	var r := REJ.empacar(l, REJ.ALIJO_AN)
	var us := REJ.alijo_usado()
	var claves := {}
	for q in r[0]:
		claves[RUI.clave(q[0])] = q[0]
	var filas := maxi(ceili(float(Profile.stash_cap) / REJ.ALIJO_AN), int(r[1])) if _filtro == "" else maxi(int(r[1]), 12)
	_alijo.poner(REJ.ALIJO_AN, filas * REJ.ALIJO_AN, r[0].map(func(q): return {"e": q[0], "x": q[1], "y": q[2], "t": q[3]}))
	_info.text = "%d de %d" % [us, Profile.stash_cap]
	_info.add_theme_color_override("font_color", K.ROJO if us >= Profile.stash_cap else K.SUAVE)
	_b_ampliar.text = "+%d · %s CR" % [REJ.AMPLIAR_N, Armory._fmt(REJ.precio_ampliar())]
	_b_ampliar.visible = Profile.stash_cap < REJ.ALIJO_MAX
	_b_ampliar.disabled = Profile.credits < REJ.precio_ampliar()
	var tv := TIENDA.total_valioso()
	_b_valor.text = "VENDER VALIOSO · %s" % Armory._fmt(tv)
	_b_valor.visible = tv > 0
	for k in _cont:
		_cont[k].contenedor(Profile.contents, k)
		_cont[k].visible = REJ.casillas(k) > 0
		for q in _cont[k].cosas:
			claves[RUI.clave(q.e)] = q.e
	_rot.belt.text = "CINTURÓN · a mano · se salva"
	_rot.vest.text = "CHALECO · a mano"
	_rot.bolsa.text = "BOLSA"
	_rot.pack.text = "MOCHILA · %d libres" % REJ.libres(Profile.contents.pack, REJ.ancho("pack"))
	_rot.caja.text = "CAJA · se salva"
	for k in _puestos:
		var p: Puesto = _puestos[k]
		p.e = {}
		if k in ["primary", "secondary"]:
			var w := str(Profile.equipped.get(k, ""))
			if w != "":
				p.e = {"t": "wslot", "slot": k, "id": w, "n": 1}
		elif Profile.worn.get(k) is Dictionary:
			p.e = {"t": "worn", "slot": k, "id": str(Profile.worn[k].id), "dur": float(Profile.worn[k].dur), "col": str(Profile.worn[k].get("col", "")), "n": 1}
		if not p.e.is_empty():
			claves[RUI.clave(p.e)] = p.e
	var ck := RUI.clave(_sel) if not _sel.is_empty() else ""
	_sel = claves.get(ck, {})
	if _sel.is_empty():
		ck = ""
	_alijo.elegida = ck
	_alijo.queue_redraw()
	for k in _cont:
		_cont[k].elegida = ck
		_cont[k].queue_redraw()
	for k in _puestos:
		_puestos[k].elegido = ck != "" and not _puestos[k].e.is_empty() and RUI.clave(_puestos[k].e) == ck
		_puestos[k].queue_redraw()
	_stage.girar(196.0 if str(_sel.get("slot", "")) == "pack" else 18.0)
	_ficha.mostrar(_sel, _acciones())
	_ver_lista()

## QUÉ TE PODÉS PONER AHÍ (dueño 27/12/2026: «¿cómo equipo a mi operador con cascos, cubre ingle y demás?»): se toca CABEZA, CHALECO, INGLE… y a la izquierda, arriba del
## alijo, sale lo que tenés con PONERSE y lo de la tienda con COMPRAR: queda puesto en el momento.
func _ver_lista() -> void:
	var baja := 0
	if _lista:
		baja = (_lista.find_child("rollo", true, false) as ScrollContainer).scroll_vertical if str(_lista.get_meta("para")) == _para else 0
		_lista.queue_free()
		_lista = null
	if _para == "":
		return
	var p := _panel()
	p.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 1.0), 2, K.FUERTE, 1, 10, 8))
	p.set_meta("para", _para)
	_lista = p
	_cuerpo.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	p.offset_right = REJ.ALIJO_AN * 42 + 28
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var c := HBoxContainer.new()
	v.add_child(c)
	var t := K.texto(LUGAR[_para], 24, K.FUERTE, 800)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_child(t)
	var x := K.boton("ALIJO", "cerrar", Vector2(112, 40), "", 16)
	x.pressed.connect(func():
		_para = ""
		_marcar())
	c.add_child(x)
	var sc := SafeScroll.new()
	sc.name = "rollo"
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sc)
	var l := VBoxContainer.new()
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_constant_override("separation", 6)
	sc.add_child(l)
	var fila := func(d: Dictionary, hace: Callable) -> void:
		var r = RAP.Renglon.new()
		r.d = d
		r.toca = func():
			if d.get("puede", false):
				hace.call()
		r.hace = hace
		r.custom_minimum_size = Vector2(0, 78)
		l.add_child(r)
	var dice := func(id: String) -> Array:
		var m := int(Gear.def(id).get("dur", 0))
		return ["Aguanta %d" % m if m > 0 else RAP._kg(id), RAP._frena(id) if RAP._frena(id) != "" else ("%d casillas" % int(Gear.def(id).get("slots", 0)) if int(Gear.def(id).get("slots", 0)) > 0 else "")]
	var k := _para
	var ya = Profile.worn.get(k)
	if ya is Dictionary:
		var fija := EQUIPO.es_fija(str(ya.id))
		var q: Array = dice.call(str(ya.id))
		var d := {"e": {"t": "worn", "slot": k, "id": str(ya.id), "dur": float(ya.dur), "col": str(ya.get("col", "")), "n": 1}, "nom": str(Gear.def(str(ya.id)).name), "txt": q[0], "txt2": q[1], "on": true}
		if fija:
			d["marca"] = "PUESTO"
		else:
			d["boton"] = "SACARSE"
			d["puede"] = true
		fila.call(d, func(): _llevar({"t": "worn", "slot": k, "id": str(ya.id)}, "alijo", 0))
	var tuyas := range(Profile.gear.size()).filter(func(i): return str(Gear.def(str(Profile.gear[i].id)).kind) == k)
	if not tuyas.is_empty():
		l.add_child(K.texto("EN TU ALIJO", 14, K.SUAVE, 700))
	for i in tuyas:
		var g: Dictionary = Profile.gear[i]
		var no: String = REJ.por_que(i)
		var q: Array = dice.call(str(g.id))
		var m := int(Gear.def(str(g.id)).get("dur", 0))
		fila.call({"e": {"t": "gear", "id": str(g.id), "idx": i, "dur": float(g.dur), "col": str(g.get("col", "")), "n": 1}, "nom": str(Gear.def(str(g.id)).name), "txt": "Aguanta %d de %d" % [int(g.dur), m] if m > 0 else q[0],
			"txt2": q[1] if no == "" else no, "boton": "PONERSE", "puede": no == ""}, func(): _llevar({"t": "gear", "id": str(g.id), "idx": i}, "slot:" + k, 0))
	var venta := EQUIPO.en_venta(k)
	venta = venta.filter(func(i): return not (ya is Dictionary and str(ya.id) == i))
	var frena := func(i) -> int: return 0 if float(Gear.def(str(i)).dur) > 0.0 else 1          # primero lo que protege
	venta.sort_custom(func(a, b): return [mini(TIENDA.nivel_pide("eq_" + a), 2), frena.call(a), TIENDA.precio("eq_" + a)] < [mini(TIENDA.nivel_pide("eq_" + b), 2), frena.call(b), TIENDA.precio("eq_" + b)])
	if not venta.is_empty():
		l.add_child(K.texto("EN LA TIENDA", 14, K.SUAVE, 700))
	for id: String in venta:
		var pr: int = TIENDA.precio("eq_" + id)
		var niv: int = TIENDA.nivel_pide("eq_" + id)
		var cerrado: bool = Progression.level() < niv
		var no: String = EQUIPO.choca(k, id, Profile.worn)
		var q: Array = dice.call(id)
		fila.call({"e": {"t": "gear", "id": id, "dur": float(Gear.def(id).dur), "n": 1}, "nom": str(Gear.def(id).name), "txt": q[0], "txt2": q[1] if no == "" else no,
			"boton": "NIVEL %d" % niv if cerrado else "COMPRAR", "boton2": "" if cerrado else "%s CR" % Armory._fmt(pr), "puede": not cerrado and Profile.credits >= pr and no == ""}, func(): _comprar_puesto(id))
	(func():
		if is_instance_valid(sc):
			sc.scroll_vertical = baja).call_deferred()

func _comprar_puesto(id: String) -> void:
	if not TIENDA.entra("eq_" + id):
		_decir("El alijo está lleno: vendé algo o agrandalo.")
	elif TIENDA.comprar("eq_" + id):
		_llevar({"t": "gear", "id": id, "idx": Profile.gear.size() - 1}, "slot:" + str(Gear.def(id).kind), 0)
		_decir("%s: puesto." % str(Gear.def(id).name))

## Botones de lo elegido: [texto, icono, qué hace, fuerte, se puede].
func _acciones() -> Array:
	var a := []
	if _sel.is_empty():
		return a
	var e := _sel
	var id := str(e.id)
	match str(e.t):
		"weapon":
			a.append(["EQUIPAR", "fusil", func(): _doble(e), true, true])
			a.append(["PIEZAS", "ajustes", func(): _al_banco(id), false, true])
		"wslot":
			a.append(["PIEZAS", "ajustes", func(): _al_banco(id), true, true])
			a.append(["GUARDAR", "caja", func(): _llevar(e, "alijo", 0), false, true])
		"gear":
			a.append(["PONERSE", "escudo", func(): _doble(e), true, true])
		"worn":
			a.append(["CAMBIAR", "cambiar", func():
				_para = str(e.slot)
				_marcar(), true, true])
			if not EQUIPO.es_fija(id):
				a.append(["SACARSE", "caja", func(): _llevar(e, "alijo", 0), false, true])
			if EQUIPO.COLOR_DE.has(str(e.slot)):
				a.append(["CAMUFLAJE", "mochila", func():
					_que_tela = str(e.slot)
					_modo = "telas"
					_marcar(), false, true])
		"supply":
			if id.begins_with("pz_"):
				for k in ["primary", "secondary"]:
					var w := str(Profile.equipped.get(k, ""))
					if w != "" and PZ.admite(w, id.substr(3)):
						a.append(["PONER EN %s" % str(Firearm.all_stats()[w].name).to_upper().left(12), "ajustes", func(): _llevar(e, "slot:" + k, 0), true, true])
			elif id.begins_with("ammo:") and CARG.del_perfil(id) != "":
				a.append(["CARGAR UN CARGADOR", "recargar", func(): _doble(e), true, true])
			elif REJ.clase(e) != "valor":
				a.append(["LLEVAR", "mochila", func(): _doble(e), true, true])
		"slot":
			if CARG.es(id):
				var mano: bool = str(e.kind) in CARG.A_MANO
				a.append(["A LA MOCHILA" if mano else "AL CHALECO", "mochila" if mano else "recargar", func():
					if REJ.a_la_mochila(Profile.contents, str(e.kind), int(e.i)) if mano else REJ.a_mano(Profile.contents, str(e.kind), int(e.i)):
						Profile.save()
						Profile.changed.emit()
					else:
						_decir("No queda lugar."), not mano, true])
			a.append(["VACIAR" if CARG.es(id) else "AL ALIJO", "caja", func(): _doble(e), false, true])
			var t := REJ.tam(id)
			if t.x != t.y:
				a.append(["GIRAR", "vista", func():
					if REJ.girar(Profile.contents, str(e.kind), int(e.i)):
						Profile.save()
					else:
						_decir("Girado no entra ahí.")
					_marcar(), false, true])
	if str(e.t) in ["gear", "worn"]:
		var p = Profile.gear[int(e.idx)] if e.t == "gear" else Profile.worn[str(e.slot)]
		var c := TIENDA.costo_reparar(p)
		if c > 0:
			a.append(["REPARAR · %d" % c, "ajustes", func():
				if TIENDA.reparar(p):
					Sfx.play_ui("nf_placa_pone", -6.0)
				_marcar(), false, Profile.credits >= c])
	if str(e.t) in ["weapon", "gear", "supply"]:
		a.append(["VENDER · %s" % Armory._fmt(TIENDA.vale(e)), "moneda", func():
			var v: int = TIENDA.vender(e)
			_sel = {}
			_decir("Vendido por %s CR." % Armory._fmt(v) if v >= 0 else "Eso no se puede vender."), false, true])
	return a

# ------------------------------------------------------------------------------------------------ telas

func _ver_telas() -> void:
	if _hoja_tela:
		_hoja_tela.queue_free()
	var p := _panel(14)
	p.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	p.offset_right = 610
	_cuerpo.add_child(p)
	_hoja_tela = p
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var f := HBoxContainer.new()
	f.add_theme_constant_override("separation", 8)
	v.add_child(f)
	var ls := [["traje", "TRAJE"], ["tela", "TODO EL EQUIPO"]]
	if EQUIPO.COLOR_DE.has(_que_tela):
		ls.append([_que_tela, "SÓLO " + str(LUGAR[_que_tela])])
	for q in ls:
		var b := K.boton(q[1], "", Vector2(180, 46), "fuerte" if q[0] == _que_tela else "", 17)
		b.pressed.connect(func():
			_que_tela = q[0]
			_comprar = ""
			_marcar())
		f.add_child(b)
	var act: String = EQUIPO.color_de(_que_tela)
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	v.add_child(g)
	var l: Array = EQUIPO.telas().orden.duplicate()
	if _que_tela == "traje":
		l.push_front("")
	for t in l:
		g.add_child(_muestra(str(t), str(t) == act))
	var d: Dictionary = EQUIPO.telas().telas.get(_comprar if _comprar != "" else act, {})
	var t2 := "El uniforme original del operador."
	if not d.is_empty():
		t2 = "%s%s" % [str(d.nombre), " · en ese ambiente tardan %d %% más en verte" % int(float(d.get("ayuda", 0.0)) * 100.0) if float(d.get("ayuda", 0.0)) > 0.0 else ""]
		if _comprar != "":
			t2 += " · tocala otra vez para comprarla" if Profile.credits >= int(d.precio) else " · no te alcanzan los créditos"
	var n := K.texto(t2, 18, K.FUERTE if _comprar != "" else K.SUAVE, 500)
	v.add_child(n)

func _muestra(id: String, on: bool) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(110, 92)
	var mia: bool = id == "" or EQUIPO.tiene_tela(id)
	var tex: Texture2D = load("res://assets/equipo/camo_%s.webp" % id) if id != "" else null
	c.draw.connect(func():
		var r := Rect2(Vector2.ZERO, c.size)
		if tex:
			c.draw_texture_rect_region(tex, r, Rect2(0, 0, 330, 220), Color.WHITE if mia else Color(0.42, 0.42, 0.42))
		else:
			c.draw_rect(r, Color(0.10, 0.12, 0.15))
		c.draw_rect(Rect2(0, r.size.y - 24, r.size.x, 24), Color(0, 0, 0, 0.62))
		K.pinta(c, "ORIGINAL" if id == "" else str(EQUIPO.telas().telas[id].nombre), Vector2(7, r.size.y - 7), 14, K.TEXTO, 0, 600, false)
		if not mia:
			K.pinta(c, "%s CR" % Armory._fmt(int(EQUIPO.telas().telas[id].precio)), Vector2(r.size.x * 0.5, 42), 19, K.FUERTE if _comprar == id else K.TEXTO, 1, 700)
		c.draw_rect(r.grow(-1.0), K.FUERTE if on or _comprar == id else Color(K.LINEA, 0.3), false, 3.0 if on else 1.0))
	c.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed:
			Sfx.play_ui("ui_click", -12.0)
			if mia or _comprar == id:
				if EQUIPO.elegir_tela(id, _que_tela):
					_comprar = ""
			else:
				_comprar = id
			_marcar())
	return c
