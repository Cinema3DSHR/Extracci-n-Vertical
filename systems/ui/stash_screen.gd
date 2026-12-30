class_name StashScreen
extends Control
## PREPARAR EQUIPO, la misma para los dos modos (dueño 30/12/2026: «que sean iguales, pero uno me manda a extracción y el otro a partida rápida»). `rapida` = para una partida rápida: el botón es
## JUGAR, no se pierde nada, y en vez de la mochila están las jeringas y granadas de esas partidas (systems/ui/bolsa_ui.gd). En la extracción, LISTO revisa el equipo y avisa lo que falte: avisos_salida.gd.
## Sin solapas (dueño 28/12/2026: «que no tenga que adivinar de abajo y de arriba»): se toca lo que uno quiere cambiar y ahí está todo lo de eso.
##   tocar EL ARMA                 su hoja: munición, cargadores y piezas (systems/ui/banco_armas.gd)
##   tocar CABEZA, CHALECO, TRAJE… lo que tenés, lo que se compra y los colores de esa prenda (_ver_lista, systems/ui/colores_ui.gd)
##   el alijo en rejilla y los contenedores (cinturón, chaleco, mochila y caja de seguridad): un toque elige y al lado de la mochila aparece qué se puede hacer; otro toque en una casilla libre lo lleva ahí;
##   dos toques hacen lo lógico y manteniendo apretado se arrastra. Lo que está en los contenedores sale con el operador; si te bajan, el cinturón y la caja se salvan.
## Todo lo que gasta o cobra pasa por la tarjeta de compra (systems/ui/comprar_ui.gd).

signal closed
signal listo                          ## a la partida
signal tienda
signal armeria                        ## COMPRAR OTRA (arma)

const K := preload("res://systems/ui/kit_ui.gd")
const REJ := preload("res://systems/inventory/rejilla.gd")
const RUI := preload("res://systems/ui/rejilla_ui.gd")
const TIENDA := preload("res://systems/inventory/tienda.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const FICHA := preload("res://systems/ui/ficha_objeto.gd")
const BANCO := preload("res://systems/ui/banco_armas.gd")
const CARG := preload("res://systems/inventory/cargadores.gd")
const MC := preload("res://systems/inventory/mis_cargadores.gd")
const FRENA := preload("res://systems/ui/frena_ui.gd")
const COMPRAR := preload("res://systems/ui/comprar_ui.gd")
const COLORES := preload("res://systems/ui/colores_ui.gd")
const AVISOS := preload("res://systems/ui/avisos_salida.gd")
const PREP := preload("res://systems/ui/preparar_incursion.gd")
const RAP := preload("res://systems/ui/bolsa_ui.gd")
const DOT := preload("res://systems/modes/dotacion.gd")
const CEL := 42                       ## lado de las casillas de lo que lleva encima
const LUGAR := {"helmet": "CABEZA", "cara": "CARA", "ojos": "LENTES", "oidos": "OÍDOS", "noche": "NOCHE", "guilli": "GUILLI", "vest": "CHALECO", "cuello": "CUELLO", "ingle": "INGLE", "belt": "CINTURÓN", "bolsa": "BOLSA", "pack": "MOCHILA",
	"primary": "PRINCIPAL", "secondary": "SECUNDARIA", "traje": "TRAJE"}

var rapida := false
var destino := {}                     ## (rápidas) {t: «CONTENEDORES · DUELO», boton, icono}
var contrato := {}                    ## la partida que se prepara (cfg de scenes/main.gd)
static var hoja := "equipo"           ## con la que se abre: vuelve a donde estabas después de la tienda
var _avisos
var _b_reponer: Button
var _pie: Control
var _modo := ""
var _filtro := ""
var _sel := {}
var _stage: OperatorStage
var _cuerpo: Control
var _hoja_eq: Control
var _banco
var _alijo
var _cont := {}
var _gastos := []
var _rot := {}
var _puestos := {}
var _ficha: VBoxContainer
var _tapa: Control                   ## arriba: qué frena lo que llevás puesto
var _info: Label
var _credits: Label
var _chips := {}
var _b_ampliar: Button
var _b_valor: Button
var _dirty := false
var _probando := []                  ## [lugar, tela] que se ve puesta mientras se decide
static var abre_con := ""             ## lugar del cuerpo que se tocó en la pantalla del contrato
var _para := ""                      ## lugar del que se está eligiendo («helmet»…): la lista tapa el alijo
var _lista: Control
static var _solo := ""               ## el arma de la hoja abierta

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
		if lugar == "traje":
			var t := str(e.get("id", ""))
			if t != "":
				draw_texture_rect_region(EQUIPO.dibujo(t), r, Rect2(0, 0, 330, 330.0 * size.y / size.x), Color(0.8, 0.8, 0.8))
			else:
				draw_rect(r, Color(0.10, 0.12, 0.15))
			draw_rect(Rect2(0, size.y - 21, size.x, 21), Color(0, 0, 0, 0.62))
			RUI.K.pinta(self, "ORIGINAL" if t == "" else str(EQUIPO.telas().telas[t].nombre).left(14), Vector2(6, size.y - 6), 13, RUI.K.TEXTO, 0, 600, false)
		elif e.is_empty():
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
		if e.is_empty() or lugar == "traje":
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

## Jeringas y granadas de las rápidas: cuántas quedan. Se toca y sale la compra.
class Gasto extends BaseButton:
	var id := ""
	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		pressed.connect(func(): Sfx.play_ui("ui_click", -13.0))
	func _draw() -> void:
		var n: int = DOT.hay(id)
		RUI.pinta_objeto(self, Rect2(0, 0, size.x, size.y - 22), {"t": "supply", "id": id, "n": 1}, false, false, n == 0)
		draw_rect(Rect2(0, size.y - 22, size.x, 22), Color(0.03, 0.04, 0.055, 0.95))
		RUI.K.pinta(self, str(n), Vector2(size.x * 0.5, size.y - 5), 17, RUI.K.ROJO if n == 0 else RUI.K.TEXTO, 1, 800, false)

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
	var top := K.cabeza("PREPARAR EQUIPO", func():
		if _modo == "armas":
			_ir("equipo")
		else:
			closed.emit())
	root.add_child(top)
	if rapida:
		var s := K.texto("PARTIDA RÁPIDA · el equipo no se pierde", 17, K.AZUL, 600)
		s.name = "Que"
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.get_child(1).size_flags_horizontal = Control.SIZE_FILL
		top.add_child(s)
		top.move_child(s, 2)
	_credits = top.get_node("Creditos")
	_tapa = _armar_tapa()
	top.add_child(_tapa)
	top.move_child(_tapa, _credits.get_index())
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
	if abre_con in ["primary", "secondary"]:
		_solo = str(Profile.equipped.get(abre_con, ""))
		hoja = "armas" if _solo != "" else "equipo"
	elif abre_con != "":
		_para = abre_con
		hoja = "equipo"
	abre_con = ""
	_ir(hoja)
	_devolucion()

func _panel(margen := 10) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.88), 2, K.LINEA, 1, margen, 8))
	return p

## Lo que llevás puesto contra un fusil común: arriba, en el renglón del título. Abajo tapaba NOCHE, GUILLI, INGLE y MOCHILA y no se podían tocar (dueño 28/12/2026).
func _armar_tapa() -> Control:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 10)
	var t := K.texto("LO QUE LLEVÁS PUESTO,\nCONTRA UN FUSIL COMÚN", 13, K.SUAVE, 600)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	t.add_theme_constant_override("line_spacing", -2)
	h.add_child(t)
	var c := FRENA.nuevo([])
	c.name = "frena"
	c.custom_minimum_size.x = 480.0
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(c)
	var aire := Control.new()
	aire.custom_minimum_size.x = 14.0
	h.add_child(aire)
	return h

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
	_b_ampliar.pressed.connect(func():
		COMPRAR.abrir(self, {"nom": "Alijo más grande", "txt": "%d casillas más para guardar cosas." % REJ.AMPLIAR_N, "icono": "caja", "precio": REJ.precio_ampliar(), "verbo": "AGRANDAR", "hace": func(_n: int) -> bool: return REJ.ampliar()}))
	pie.add_child(_b_ampliar)
	_b_valor = K.boton("", "", Vector2(0, 42), "", 15)
	_b_valor.pressed.connect(func():
		COMPRAR.abrir(self, {"nom": "Vender lo valioso", "txt": "Todo lo que sólo sirve para vender. Lo que pide tu refugio se aparta.", "icono": "moneda", "precio": TIENDA.total_valioso(), "gana": true, "verbo": "VENDER", "ico": "moneda", "hace": func(_n: int) -> bool:
			_sel = {}
			return TIENDA.vender_valioso() > 0}))
	pie.add_child(_b_valor)
	# --- el operador con sus puestos
	var m := Control.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(m)
	m.item_rect_changed.connect(func():                       # el operador, parado en el medio de sus puestos y no de la pantalla
		_stage.offset_left = m.position.x + m.size.x * 0.5 - _cuerpo.size.x * 0.5
		_stage.offset_right = _stage.offset_left)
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
		p2.size_flags_stretch_ratio = 1.5 if k == "primary" else 1.0
		ab.add_child(p2)
	ab.add_child(_puesto("traje", Vector2(104, 96)))
	# --- lo que lleva encima
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	h.add_child(rv)
	var rp := _panel()
	rp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(rp)
	var f1 := HBoxContainer.new()
	f1.add_theme_constant_override("separation", 14)
	rp.add_child(f1)
	var iz := VBoxContainer.new()
	iz.custom_minimum_size.x = 6 * CEL
	iz.add_theme_constant_override("separation", 4)
	f1.add_child(iz)
	var de := VBoxContainer.new()
	de.add_theme_constant_override("separation", 4)
	f1.add_child(de)
	for q in [["belt", iz], ["vest", iz], ["pack", iz]] + ([] if rapida else [["bolsa", de], ["caja", de]]):
		var t := K.texto("", 14, K.SUAVE, 600)
		_rot[q[0]] = t
		q[1].add_child(t)
		var g = RUI.new(q[0], 6, 0, float(CEL))
		g.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_conectar(g)
		_cont[q[0]] = g
		q[1].add_child(g)
	if rapida:                                                  # lo de curarse y las granadas de las rápidas van aparte
		de.add_child(K.texto("CURACIÓN Y GRANADAS DE RÁPIDAS", 14, K.SUAVE, 600))
		var gr := GridContainer.new()
		gr.columns = 5
		gr.add_theme_constant_override("h_separation", 4)
		de.add_child(gr)
		for g in RAP.GASTA:
			var c := Gasto.new()
			c.id = g[0]
			c.name = "Gasto_" + g[0]
			c.custom_minimum_size = Vector2(56, 74)
			c.pressed.connect(func():
				_para = c.id
				_probando = []
				_marcar())
			gr.add_child(c)
			_gastos.append(c)
	# --- qué es lo que tocaste y qué se puede hacer: al lado de la mochila, donde no hay nada que tocar. Nunca encima de los puestos del operador.
	var raya := ColorRect.new()
	raya.color = K.LINEA
	raya.custom_minimum_size.y = 1.0
	de.add_child(raya)
	_ficha = FICHA.new(6.0 * CEL)
	_ficha.rollo = true
	_ficha.cuerpo = false
	_ficha.nada = "Tocá algo para ver qué es. Dos toques: lo llevás o lo guardás. Manteniendo apretado, lo arrastrás.\nPara sacarte algo, tocalo en tu operador."
	_ficha.size_flags_vertical = Control.SIZE_EXPAND_FILL
	de.add_child(_ficha)
	_cuerpo.resized.connect(func(): _ficha.custom_minimum_size.x = clampf(6.0 * CEL + (_cuerpo.size.x - 1240.0) * 0.14, 6.0 * CEL, 300.0))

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
		if rapida:
			K.pinta(t, str(destino.get("t", "PARTIDA RÁPIDA")), Vector2(0, 22), 20, K.FUERTE, 0, 800, false)
			var ap: String = DOT.arma("primary")
			var nm: int = DOT.a_mano(ap).size()
			K.pinta(t, "%s · %d %s en cada vida" % [str(Firearm.all_stats()[ap].name) + (" (prestado)" if DOT.prestada("primary") else ""), nm, "cargadores" if MC.fisica(ap) else "cartucheras"], Vector2(0, 45), 16, K.VERDE, 0, 600, false)
			return
		var a := "MERIDIANO" if contrato.is_empty() else str(contrato.nombre)
		var w := K.pinta(t, a, Vector2(0, 22), 21, K.FUERTE, 0, 800, false)
		if not contrato.is_empty():
			K.pinta(t, "%d rivales" % int(contrato.n), Vector2(w + 12, 22), 17, K.TEXTO, 0, 600, false)
		var c := CARG.cuenta(Profile.contents, str(Profile.equipped.get("primary", "")))
		var x := K.pinta(t, "%d cargador%s a mano" % [c.mano, "" if c.mano == 1 else "es"], Vector2(0, 45), 16, K.ROJO if c.mano == 0 else K.VERDE, 0, 600, false)
		if c.lejos > 0:
			x += K.pinta(t, " · %d en la mochila" % c.lejos, Vector2(x, 45), 16, K.FUERTE, 0, 600, false)
		K.pinta(t, "  ·  arriesgás %s" % PREP.miles(PREP.en_riesgo()), Vector2(x, 45), 16, K.SUAVE, 0, 500, false))
	h.add_child(t)
	var ti := K.boton("TIENDA", "tienda", Vector2(120, 52), "", 17)
	ti.pressed.connect(func(): tienda.emit())
	h.add_child(ti)
	_b_reponer = K.boton(" ", "moneda", Vector2(0, 52), "", 17)
	_b_reponer.pressed.connect(func():
		COMPRAR.abrir(self, {"nom": "Lo que falta para salir", "txt": PREP.que_falta(), "icono": "mochila", "precio": PREP.reponer(false), "hace": func(_n: int) -> bool:
			_decir("Compraste lo que faltaba por %s CR." % Armory._fmt(PREP.reponer(true)))
			return true}))
	h.add_child(_b_reponer)
	var llenar := K.boton("CARGAR SOLO", "rayo", Vector2(170, 52), "", 17)
	llenar.name = "cargar_solo"
	llenar.pressed.connect(func():
		REJ.llenar()
		Sfx.play_ui("nf_mochila", -6.0)
		_decir("Listo: cargadores a mano, curación y granadas."))
	h.add_child(llenar)
	llenar.visible = not rapida
	var l := K.boton(str(destino.get("boton", "JUGAR")) if rapida else "LISTO", str(destino.get("icono", "jugar")) if rapida else "listo", Vector2(210, 52), "fuerte", 26)
	l.name = "listo"
	l.pressed.connect(_listo)
	h.add_child(l)
	return p

## LISTO: si hay algo flojo, avisa; si no, adentro.
func _listo() -> void:
	REJ.al_dia()
	Profile.save()
	if rapida or AVISOS.lista().is_empty():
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
				_ir(q)
			else:
				_al_banco(q.get_slice(":", 1) if ":" in q else _en_mano()))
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

## «equipo» (el operador y el alijo) o «armas» (la hoja del arma _solo).
func _ir(m: String) -> void:
	if m == "armas" and _solo == "":
		_solo = _en_mano()
	if m == "armas" and _solo == "" and Profile.owned.is_empty():
		m = "equipo"
	_modo = m
	hoja = m
	_hoja_eq.visible = m == "equipo"
	_tapa.visible = m == "equipo"
	if m == "armas" and _banco == null:
		_banco = BANCO.new()
		_banco.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_banco.arma = _solo
		_banco.rapida = rapida
		_banco.cerrar.connect(func(): _ir("equipo"))
		_banco.otra.connect(func(): armeria.emit())
		_cuerpo.add_child(_banco)
	if _banco:
		_banco.visible = m == "armas"
	if m != "equipo" and _lista:
		_lista.queue_free()
		_lista = null
	_stage.visible = m == "equipo"
	_stage.offset_left = 460.0
	_stage.offset_right = -420.0
	_stage.offset_bottom = -170.0
	_stage.focus(0.90, 4.5)
	_marcar()

static func _en_mano() -> String:
	var w := str(Profile.equipped.get("primary", ""))
	return w if w != "" else str(Profile.equipped.get("secondary", ""))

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
	var id := str(e.id)
	if a == "alijo":
		return de != "alijo" or not _bajo(e, i).is_empty()
	if a.begins_with("slot:"):
		var k := a.substr(5)
		if k in ["primary", "secondary"] and str(e.t) in ["carg", "slot"] and CARG.fisico(id):      # un cargador, al arma
			var w := str(Profile.equipped.get(k, ""))
			return CARG.va_con(id, w) and CARG.letra(id) in CARG.tamanos(w)
		if k in ["primary", "secondary"] and id.begins_with("ammo:"):                                # balas sueltas, al que tiene puesto
			var w := str(Profile.equipped.get(k, ""))
			return w != "" and id.begins_with("ammo:" + Ammo.caliber_key(w) + "_") and not MC.puesto(w).is_empty() and (int(MC.puesto(w).n) < MC.cabe(["arma", w]) or CARG.bala(str(MC.puesto(w).id)) != id)
		match str(e.t):
			"weapon": return Profile.slot_for(id) == k
			"gear": return str(Gear.def(id).kind) == k
		return k in ["primary", "secondary"] and id.begins_with("pz_") and str(Profile.equipped.get(k, "")) != "" and PZ.le_va(str(Profile.equipped[k]), id.substr(3))
	if not str(e.t) in ["supply", "slot", "carg"] or not REJ.va_en(a, id):
		return false
	var arr: Array = Profile.contents[a]
	var an := REJ.ancho(a)
	var sin: int = int(e.i) if de == a else -1
	if i < 0 or i >= arr.size():
		return false
	var s: int = REJ.tapadas(arr, an, sin)[i]
	if s >= 0:
		return CARG.recibe(arr[s], id) if CARG.fisico(str(arr[s].id)) else str(arr[s].id) == id and int(arr[s].n) < REJ.apila(id)
	return REJ._entra(arr, an, i, REJ.tam(id), 0, sin) or REJ._entra(arr, an, i, REJ.tam(id), 1, sin)

## En el alijo: el cargador que está en esa casilla, si le entran esas balas.
func _bajo(e: Dictionary, i: int) -> Dictionary:
	if not str(e.id).begins_with("ammo:") and not CARG.fisico(str(e.id)):
		return {}
	for q in _alijo.cosas:
		if str(q.e.t) == "carg" and int(q.y) * REJ.ALIJO_AN + int(q.x) == i and RUI.clave(q.e) != RUI.clave(e) and CARG.recibe(q.e, str(e.id)):
			return q.e
	return {}

func _llevar(e: Dictionary, a: String, i: int) -> void:
	if not _puede(e, a, i):
		return
	var ok := false
	var id := str(e.id)
	var c := CARG.fisico(id)
	var l: Array = [] if not c else (["alijo", int(e.idx)] if str(e.t) == "carg" else [str(e.kind), int(e.i)])
	var bajo := _bajo(e, i) if a == "alijo" else {}
	if not bajo.is_empty():                                     # balas adentro de uno del alijo
		ok = _balas_en(e, l, MC.lista()[int(bajo.idx)])
	elif c and a.begins_with("slot:"):
		ok = MC.llevar(l, "arma", str(Profile.equipped[a.substr(5)]))
	elif c and a == "alijo":
		ok = MC.llevar(l, "alijo")
		if not ok:
			_decir("El alijo está lleno.")
	elif c and str(e.t) == "carg":
		var s: int = REJ.tapadas(Profile.contents[a], REJ.ancho(a))[i]
		ok = _balas_en(e, l, Profile.contents[a][s]) if s >= 0 else MC.llevar(l, a, "", i)
	elif id.begins_with("ammo:") and a.begins_with("slot:"):
		var w := str(Profile.equipped[a.substr(5)])
		if str(e.t) == "slot":                                  # de la mochila: primero al alijo
			REJ.sacar(str(e.kind), int(e.i))
		ok = MC.meter(["arma", w], id.get_slice("_", id.get_slice_count("_") - 1)) > 0
	elif a == "alijo":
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
	if ok and (c or a.begins_with("slot:") or not bajo.is_empty()):
		MC.listo()
	if ok:
		Sfx.play_ui("nf_pieza" if c or id.begins_with("pz_") and a.begins_with("slot:") else "nf_mochila", -9.0)
		_sel = {}
		_marcar()

## Pasa balas a ese cargador: las sueltas del alijo (o de la mochila), o las de otro cargador igual, que queda vacío.
func _balas_en(e: Dictionary, l: Array, d: Dictionary) -> bool:
	if not l.is_empty():
		var de := MC.en(l)
		var n := CARG.llenar(d, str(de.id), int(de.n))
		de.n = int(de.n) - n
		return n > 0
	var p := CARG.llenar(d, str(e.id), int(e.n))
	if str(e.t) == "slot":
		var s = Profile.contents[str(e.kind)][int(e.i)]
		s.n = int(s.n) - p
		if int(s.n) <= 0:
			Profile.contents[str(e.kind)][int(e.i)] = null
	else:
		Profile._stash_take(str(e.id), p)
	return p > 0

## Un cargador más con esas balas: termina uno empezado, llena un vacío de los que llevás o trae uno del alijo. Devuelve lo que hay que avisar ("" = listo).
func _cargar_uno(c: String) -> String:
	var w := _arma_de(c)
	var t := CARG.tipo(c)
	if not MC.fisica(w):
		return "" if REJ._pasar(Profile.contents, c, CARG.CARTUCHERA, ["vest", "belt", "bolsa", "pack"]) > 0 else "No queda lugar para otra cartuchera."
	for l in MC.todos(w, ["vest", "belt", "bolsa", "pack"]):
		if (int(MC.en(l).n) == 0 or CARG.tipo(str(MC.en(l).id)) == t) and MC.meter(l, t) > 0:
			return ""
	var v := MC.todos(w, ["alijo"]).filter(func(l): return int(MC.en(l).n) == 0)
	if v.is_empty():
		return "No te quedan cargadores vacíos: vaciá uno o comprá otro."
	v.sort_custom(func(x, y): return CARG.cabe(str(MC.en(x).id)) > CARG.cabe(str(MC.en(y).id)))
	MC.meter(v[0], t)
	return "" if MC.llevar(v[0], "mano") or MC.llevar(v[0], "lejos") else "No queda lugar para otro cargador: quedó cargado en el alijo."

func _doble(e: Dictionary) -> void:
	if e.is_empty():
		return
	match str(e.t):
		"supply":
			var id := str(e.id)
			var c := CARG.del_perfil(id) if id.begins_with("ammo:") else ""
			if c != "":                                            # balas de tus armas: van en un cargador
				var no := _cargar_uno(c)
				MC.listo()
				if no == "":
					Sfx.play_ui("nf_pieza", -7.0)
				else:
					_decir(no)
			elif REJ.guardar(id, int(e.n)) > 0:
				Sfx.play_ui("nf_mochila", -9.0)
				_sel = {}
			else:
				_decir("No entra: no quedan casillas libres juntas donde pueda ir.")
		"carg":                                                      # al chaleco; si no entra, a la mochila
			var l := ["alijo", int(e.idx)]
			if MC.llevar(l, "mano") or MC.llevar(l, "lejos"):
				Sfx.play_ui("nf_mochila", -9.0)
				_sel = {}
				MC.listo()
			else:
				_decir("No queda lugar en el chaleco, el cinturón ni la mochila.")
		"slot", "worn": _llevar(e, "alijo", -1)
		"weapon": _llevar(e, "slot:" + Profile.slot_for(str(e.id)), 0)
		"gear": _llevar(e, "slot:" + str(Gear.def(str(e.id)).kind), 0)
		"wslot": _al_banco(str(e.id))
	_marcar()

func _tocar(e: Dictionary, lug: String, i: int) -> void:
	if lug.begins_with("slot:") and not (not _sel.is_empty() and str(_sel.t) in ["supply", "gear", "weapon", "carg"] and _puede(_sel, lug, i)):
		var k := lug.substr(5)
		if str(e.get("t", "")) == "wslot":                        # el arma: todo lo de ella
			Sfx.play_ui("ui_click", -16.0)
			_al_banco(str(e.id))
			return
		if not k in ["primary", "secondary"]:                     # el cuerpo: lo que hay para ese lugar y sus colores
			_para = k
			_probando = []
	if e.is_empty():
		if not _sel.is_empty() and i >= 0 and _puede(_sel, lug, i):
			_llevar(_sel, lug, i)
			return
		_sel = {}
		if lug.begins_with("slot:"):                              # arma vacía: las del alijo
			if lug.substr(5) in ["primary", "secondary"]:
				_filtro = "arma"
			Sfx.play_ui("ui_click", -16.0)
	elif str(e.t) == "traje":
		_sel = {}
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
		_banco.lugar = "balas"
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
	if Profile.selected.has("cargs_aviso"):
		Profile.selected.erase("cargs_aviso")
		Profile.save()
		_cartel("Cada cargador ahora es una pieza tuya: están en el alijo, en MUNICIÓN, y tocando el arma." + (" Se te devolvieron %s CR." % Armory._fmt(cr) if cr > 0 else ""), 7.0)
	elif cr > 0:
		_cartel("Equipo nuevo: lo que ya no existe se te devolvió en créditos (+%s CR)" % Armory._fmt(cr), 7.0)

# ------------------------------------------------------------------------------------------------ dibujo (se rehace cuando algo cambia)

func _rehacer() -> void:
	_dirty = false
	if not is_inside_tree():
		return
	_credits.text = "%s CR" % Armory._fmt(Profile.credits)
	_pie.find_child("resumen", true, false).queue_redraw()
	var rc := PREP.reponer(false)
	_b_reponer.visible = rc > 0 and not rapida
	_b_reponer.text = "  COMPRAR LO QUE FALTA · %s" % Armory._fmt(rc)
	match _modo:
		"equipo": _ver_equipo()
		"armas": _banco.refrescar()
	if _modo != "armas":
		_vestir()

func _vestir() -> void:
	var w := str(Profile.equipped.get("primary", ""))
	if w == "":
		w = str(Profile.equipped.get("secondary", ""))
	var pz: Dictionary = TIENDA.piezas(w) if w != "" else {}
	var sin := w != "" and MC.fisica(w) and MC.puesto(w).is_empty()
	if _stage.op and _stage.get_meta("en_mano", "?") != w + str(pz) + str(sin):
		_stage.set_meta("en_mano", w + str(pz) + str(sin))
		_stage.hold(w, pz, sin)
	if _stage.op:
		var q := DOT.vestido() if rapida else EQUIPO.de_perfil()
		if not _probando.is_empty():                             # se la prueba antes de comprarla
			if _probando[0] == "traje":
				q.traje = _probando[1]
			elif q.piezas.get(_probando[0]) is Dictionary:
				q.piezas[_probando[0]] = (q.piezas[_probando[0]] as Dictionary).merged({"col": _probando[1]}, true)
		EQUIPO.vestir(_stage.op, q)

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
	if rapida:
		_rot.belt.text = "CINTURÓN"
		_rot.vest.text = "CHALECO · los vacíos entran llenos"
		_rot.pack.text = "MOCHILA · balas de repuesto" if REJ.casillas("pack") > 0 else ""
		for g in _gastos:
			g.queue_redraw()
	else:
		_rot.bolsa.text = "BOLSA"
		_rot.pack.text = "MOCHILA · %d libres" % REJ.libres(Profile.contents.pack, REJ.ancho("pack"))
		_rot.caja.text = "CAJA · se salva"
	for k in _puestos:
		var p: Puesto = _puestos[k]
		p.e = {}
		p.visible = not (rapida and k == "noche")
		if k in ["primary", "secondary"]:
			var w := str(Profile.equipped.get(k, ""))
			if w != "":
				p.e = {"t": "wslot", "slot": k, "id": w, "n": 1}
		elif k == "traje":
			p.e = {"t": "traje", "id": EQUIPO.traje()}
		elif Profile.worn.get(k) is Dictionary:
			p.e = {"t": "worn", "slot": k, "id": str(Profile.worn[k].id), "dur": float(Profile.worn[k].dur), "col": str(Profile.worn[k].get("col", "")), "n": 1}
		if not p.e.is_empty() and k != "traje":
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
		_puestos[k].elegido = k == _para or k != "traje" and ck != "" and not _puestos[k].e.is_empty() and RUI.clave(_puestos[k].e) == ck
		_puestos[k].queue_redraw()
	_stage.girar(196.0 if str(_sel.get("slot", "")) == "pack" or _para == "pack" else 18.0)
	_ficha.mostrar(_sel, _acciones())
	var fr = _tapa.get_node("frena")
	fr._q = FRENA.cuerpo(Profile.worn)
	fr.queue_redraw()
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
	var t := K.texto(RAP.de(_para)[1] if not RAP.de(_para).is_empty() else LUGAR[_para], 24, K.FUERTE, 800)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_child(t)
	var x := K.boton("ALIJO", "cerrar", Vector2(112, 40), "", 16)
	x.pressed.connect(func():
		_para = ""
		_probando = []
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
		return ["Aguanta %d" % m if m > 0 else RAP.kg(id), RAP.frena(id) if RAP.frena(id) != "" else ("%d casillas" % int(Gear.def(id).get("slots", 0)) if int(Gear.def(id).get("slots", 0)) > 0 else "")]
	var k := _para
	if not RAP.de(k).is_empty():
		RAP.filas(self, l, k, fila)
		return
	var ya = Profile.worn.get(k)
	var colores := func():
		l.add_child(COLORES.nuevo(k, ya, func(t: String):
			_probando = [k, t] if t != "" else []
			_vestir(), _marcar))
	if k == "traje":
		l.add_child(K.texto("El uniforme. Las prendas se tocan una por una y cada una tiene su color.", 15, K.SUAVE, 500))
		(l.get_child(0) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		colores.call()
		return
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
		if COLORES.tiene(k):
			colores.call()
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
			"boton": "NIVEL %d" % niv if cerrado else "COMPRAR", "boton2": "" if cerrado else "%s CR" % Armory._fmt(pr), "puede": not cerrado and no == ""}, func(): _comprar_puesto(id))
	(func():
		if is_instance_valid(sc):
			sc.scroll_vertical = baja).call_deferred()

func _comprar_puesto(id: String) -> void:
	if not TIENDA.entra("eq_" + id):
		_decir("El alijo está lleno: vendé algo o agrandalo.")
	else:
		COMPRAR.de_tienda(self, "eq_" + id, func(_n):
			_llevar({"t": "gear", "id": id, "idx": Profile.gear.size() - 1}, "slot:" + str(Gear.def(id).kind), 0)
			_decir("%s: puesto." % str(Gear.def(id).name)), "", "Queda puesto. Lo que llevabas vuelve al alijo.")

## Lo que se puede hacer con un cargador esté donde esté: ponerlo en el arma, llenarlo con la bala elegida y vaciarlo (las balas vuelven al alijo, el cargador se queda).
func _de_cargador(l: Array) -> Array:
	var a := []
	var c := MC.en(l)
	var id := str(c.id)
	for k in ["primary", "secondary"]:
		var w := str(Profile.equipped.get(k, ""))
		if CARG.va_con(id, w) and CARG.letra(id) in CARG.tamanos(w):
			a.append(["PONER EN %s" % str(Firearm.all_stats()[w].name).to_upper().trim_prefix("FUSIL ").trim_prefix("PISTOLA ").left(12), "fusil", func():
				if MC.llevar(l, "arma", w):
					Sfx.play_ui("nf_pieza", -7.0)
					MC.listo(), false, true])
	var due := ""                                               # la bala elegida es la del arma que lo usa: la que llevás o la primera tuya
	for w in [str(Profile.equipped.get("primary", "")), str(Profile.equipped.get("secondary", ""))] + Profile.owned:
		if due == "" and Firearm.all_stats().has(str(w)) and CARG.va_con(id, str(w)):
			due = str(w)
	if due != "" and int(c.n) < CARG.cabe(id):
		var t := CARG.tipo(id) if int(c.n) > 0 else Profile.ammo_type(due)
		a.append(["LLENAR", "recargar", func():
			if MC.meter(l, t) > 0:
				Sfx.play_ui("nf_pieza", -7.0)
				MC.listo()
			else:
				_decir("No te quedan %s sueltas." % PZ.nombre_bala(due, t).to_lower()), false, true])
	if int(c.n) > 0:
		a.append(["VACIAR", "municion", func():
			if MC.vaciar(l) > 0:
				Sfx.play_ui("nf_pieza", -9.0)
				MC.listo(), false, true])
	return a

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
			a.append(["MUNICIÓN Y PIEZAS", "ajustes", func(): _al_banco(id), false, true])
		"wslot":
			a.append(["MUNICIÓN Y PIEZAS", "ajustes", func(): _al_banco(id), true, true])
			a.append(["GUARDAR", "caja", func(): _llevar(e, "alijo", 0), false, true])
		"gear":
			a.append(["PONERSE", "escudo", func(): _doble(e), true, true])
		"worn":
			if not EQUIPO.es_fija(id):
				a.append(["SACARSE", "caja", func(): _llevar(e, "alijo", 0), false, true])
		"supply":
			if id.begins_with("pz_"):
				for k in ["primary", "secondary"]:
					var w := str(Profile.equipped.get(k, ""))
					if w != "" and PZ.le_va(w, id.substr(3)):
						a.append(["PONER EN %s" % str(Firearm.all_stats()[w].name).to_upper().left(12), "ajustes", func(): _llevar(e, "slot:" + k, 0), true, true])
			elif id.begins_with("ammo:") and CARG.del_perfil(id) != "":
				a.append(["CARGAR UN CARGADOR", "recargar", func(): _doble(e), true, true])
			elif REJ.clase(e) != "valor":
				a.append(["LLEVAR", "mochila", func(): _doble(e), true, true])
		"carg":
			a.append(["LLEVAR", "recargar", func(): _doble(e), true, true])
			a.append_array(_de_cargador(["alijo", int(e.idx)]))
		"slot":
			if CARG.fisico(id):
				a.append_array(_de_cargador([str(e.kind), int(e.i)]))
			if CARG.es(id):
				var mano: bool = str(e.kind) in CARG.A_MANO
				a.append(["A LA MOCHILA" if mano else "AL CHALECO", "mochila" if mano else "recargar", func():
					if REJ.a_la_mochila(Profile.contents, str(e.kind), int(e.i)) if mano else REJ.a_mano(Profile.contents, str(e.kind), int(e.i)):
						Profile.save()
						Profile.changed.emit()
					else:
						_decir("No queda lugar."), not mano, true])
			a.append(["AL ALIJO", "caja", func(): _doble(e), false, true])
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
				COMPRAR.de_reparar(self, p, func(): Sfx.play_ui("nf_placa_pone", -6.0)), false, true])
	if str(e.t) in ["weapon", "gear", "supply", "carg"]:
		a.append(["VENDER · %s" % Armory._fmt(TIENDA.vale(e)), "moneda", func():
			COMPRAR.de_venta(self, e, func(v: int):
				_sel = {}
				_decir("Vendido por %s CR." % Armory._fmt(v) if v >= 0 else "Eso no se puede vender.")), false, true])
	return a
