extends Control
## MI EQUIPO PARA LAS PARTIDAS RÁPIDAS (dueño 25/12/2026: «el menú para prepararme para ir a una partida normal, un menú distinto… sin alijo ni mochila»).
## A la izquierda lo que llevás, en el medio tu operador vestido así, a la derecha qué hay para eso que tocaste: lo tuyo primero, sus colores y, abajo, lo que se compra.
## Tocar un ARMA abre su hoja con todo lo de ella: munición y piezas (systems/ui/banco_armas.gd, la misma de la extracción). Todo lo que gasta pasa por la tarjeta de compra.
##   ARMAS Y PROTECCIÓN: las que tenés para la extracción. Acá no se pierden ni se gastan. El M4A1 y la M1911 están siempre.
##   LO QUE SE GASTA: jeringas, granadas y balas especiales, de una bolsa aparte (systems/modes/dotacion.gd).
## Emite jugar, volver, y abrir(«armeria» | «tienda»). Sin class_name (paquete de código).

signal jugar
signal volver
signal abrir(que: String)

const K := preload("res://systems/ui/kit_ui.gd")
const RUI := preload("res://systems/ui/rejilla_ui.gd")
const DOT := preload("res://systems/modes/dotacion.gd")
const TIENDA := preload("res://systems/inventory/tienda.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const BANCO := preload("res://systems/ui/banco_armas.gd")
const COMPRAR := preload("res://systems/ui/comprar_ui.gd")
const COLORES := preload("res://systems/ui/colores_ui.gd")
const CUERPO := [["helmet", "CABEZA"], ["vest", "CHALECO"], ["cuello", "CUELLO"], ["ingle", "INGLE"], ["belt", "CINTURÓN"], ["bolsa", "BOLSA"], ["ojos", "LENTES"], ["oidos", "OÍDOS"], ["cara", "CARA"], ["pack", "MOCHILA"], ["noche", "NOCHE"], ["guilli", "GUILLI"]]
const CLASE := {"rifle": "Fusil", "smg": "Subfusil", "dmr": "Fusil de precisión", "sniper": "Francotirador", "shotgun": "Escopeta", "pistol": "Pistola"}
const NADA := {"helmet": "SIN CASCO", "vest": "EL DE ENTRADA", "belt": "EL DE ENTRADA", "bolsa": "LA DE ENTRADA", "ingle": "SIN CUBRE INGLE", "cuello": "CUELLO DESCUBIERTO", "ojos": "SIN LENTES", "oidos": "SIN AURICULARES",
	"cara": "CARA DESCUBIERTA", "pack": "SIN MOCHILA", "noche": "SIN VISIÓN NOCTURNA", "guilli": "SIN GUILLI"}
const CABEZA := ["helmet", "ojos", "oidos", "cara", "noche"]
const GASTA := [["inj_life", "JERINGAS", "Repone 50 de vida en 1,2 segundos, caminando. Entran 3 por vida."],
	["g_frag", "FRAGMENTACIÓN", "Mata cerca y hiere hasta 5 metros. Entran 2 por vida."],
	["g_smoke", "HUMO", "Tapa la vista 14 segundos: ni vos ni ellos ven del otro lado. Entra 1 por vida."],
	["g_stun", "ATURDIDORA", "Deja ciego y quieto hasta 4 segundos al que la ve. Entra 1 por vida."],
	["g_incendiary", "INCENDIARIA", "Prende el piso 8 segundos y corta un paso. Entra 1 por vida."]]
const IZQ := 372.0
const DER := 392.0

static var _que := "vest"                    ## queda donde estaba al volver de la tienda o de la armería
var destino := {}                            ## {t: «CONTENEDORES · DUELO», boton, icono}
var _izq: Control
var _der: VBoxContainer
var _tit: Label
var _sub: Label
var _cr: Label
var _aviso: Label
var _aviso_t := 0.0
var _escena: OperatorStage
var _centro: Control
var _banco: Control
var _hoja: Control
var _sucio := false
static var _mano := "primary"                ## el arma que tiene en la mano: la última que se tocó
var _probando := []                          ## [lugar, tela] que se ve puesta mientras se decide
var _en_mano := "?"

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	DOT.bolsa()
	var velo := ColorRect.new()
	velo.color = Color(K.NOCHE, 0.62)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(velo)
	_centro = Control.new()
	_centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_centro.offset_left = 30 + IZQ
	_centro.offset_right = -30 - DER
	_centro.offset_top = 70
	_centro.offset_bottom = -16
	_centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_centro)
	_armar_operador()
	var top := K.cabeza("MI EQUIPO", func(): _atras())
	top.anchor_right = 1.0
	top.offset_left = 30
	top.offset_right = -30
	top.offset_top = 16
	add_child(top)
	_cr = top.get_node("Creditos")
	var s := K.texto("PARTIDAS RÁPIDAS · las armas y la protección no se pierden", 17, K.AZUL, 600)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.get_child(1).size_flags_horizontal = Control.SIZE_FILL
	top.add_child(s)
	top.move_child(s, 2)
	var t := K.boton("TIENDA", "tienda", Vector2(130, 48), "", 18)
	t.pressed.connect(func(): abrir.emit("tienda"))
	top.add_child(t)
	top.move_child(t, 3)
	_izq = Control.new()
	_izq.position = Vector2(30, 82)
	_izq.size = Vector2(IZQ, 620)
	_izq.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_izq)
	var p := PanelContainer.new()
	p.anchor_left = 1.0
	p.anchor_right = 1.0
	p.anchor_bottom = 1.0
	p.offset_left = -30 - DER
	p.offset_right = -30
	p.offset_top = 82
	p.offset_bottom = -104
	p.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.90), 2, K.LINEA, 1, 12, 10))
	add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	_tit = K.texto("", 24, K.TEXTO, 800)
	v.add_child(_tit)
	_sub = K.texto("", 15, K.SUAVE, 500)
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_sub)
	var sc := SafeScroll.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	_der = VBoxContainer.new()
	_der.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_der.add_theme_constant_override("separation", 6)
	sc.add_child(_der)
	var j := K.boton(str(destino.get("boton", "JUGAR")), str(destino.get("icono", "jugar")), Vector2(DER, 66), "fuerte", 30)
	j.anchor_left = 1.0
	j.anchor_right = 1.0
	j.anchor_top = 1.0
	j.anchor_bottom = 1.0
	j.offset_left = -30 - DER
	j.offset_right = -30
	j.offset_top = -94
	j.offset_bottom = -28
	j.pressed.connect(func(): jugar.emit())
	add_child(j)
	var d := K.texto(str(destino.get("t", "")), 14, K.SUAVE, 600)
	d.anchor_left = 1.0
	d.anchor_right = 1.0
	d.anchor_top = 1.0
	d.anchor_bottom = 1.0
	d.offset_left = -30 - DER
	d.offset_right = -30
	d.offset_top = -25
	d.offset_bottom = -7
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(d)
	_aviso = K.texto("", 19, K.VERDE, 700)
	_aviso.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_aviso.offset_top = -46
	_aviso.offset_bottom = -20
	_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_centro.add_child(_aviso)
	Profile.changed.connect(_cambio)
	refrescar()

func _cambio() -> void:
	_sucio = true

func _process(dt: float) -> void:
	if _sucio:
		_sucio = false
		refrescar()
	if _aviso_t > 0.0:
		_aviso_t -= dt
		_aviso.modulate.a = clampf(_aviso_t, 0.0, 1.0)

func _atras() -> void:
	if _banco:
		_cerrar_banco()
	else:
		volver.emit()

func decir(t: String, c := K.VERDE) -> void:
	_aviso.text = t
	_aviso.add_theme_color_override("font_color", c)
	_aviso_t = 3.0

func _armar_operador() -> void:
	if _escena:
		_escena.queue_free()
	_escena = OperatorStage.new()
	_escena.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_centro.add_child(_escena)
	_centro.move_child(_escena, 0)
	_escena.focus(0.90, 4.3)
	_en_mano = "?"

func elegir(q: String) -> void:
	_probando = []
	if q.trim_prefix("balas:") in ["primary", "secondary"]:
		_mano = q.trim_prefix("balas:")
		_vestir()
		_abrir_banco(DOT.arma(_mano))
		return
	_que = q
	refrescar()

func refrescar() -> void:
	_cr.text = "%s CR" % Armory._fmt(Profile.credits)
	_vestir()
	for c in _izq.get_children() + _der.get_children():
		c.queue_free()
	_izquierda()
	_derecha()
	if _banco:
		_banco.refrescar()

func _vestir() -> void:
	if _escena == null or _escena.op == null:
		return
	var w := DOT.arma(_mano)
	var pz := TIENDA.piezas(w)
	if _en_mano != w + str(pz):
		_en_mano = w + str(pz)
		_escena.hold(w, pz)
	var q := DOT.vestido()
	if not _probando.is_empty():                                  # la tela que se está mirando, antes de comprarla
		if _probando[0] == "traje":
			q.traje = _probando[1]
		elif q.piezas.get(_probando[0]) is Dictionary:
			q.piezas[_probando[0]] = (q.piezas[_probando[0]] as Dictionary).merged({"col": _probando[1]}, true)
	EQUIPO.vestir(_escena.op, q, EQUIPO.tela())
	_escena.girar(196.0 if _que == "pack" else 18.0)
	_escena.focus(1.42 if _que in CABEZA else 0.90, 2.2 if _que in CABEZA else 4.3)

# ------------------------------------------------------------------------------------------------ izquierda: lo que llevás

func _celda(r: Rect2, que: String, dibuja: Callable) -> void:
	var c := Celda.new()
	c.position = r.position
	c.size = r.size
	c.act = que == _que
	c.dibuja = dibuja
	c.pressed.connect(func(): elegir(que))
	_izq.add_child(c)

func _izquierda() -> void:
	var y := 0.0
	for l in ["primary", "secondary"]:
		var w := DOT.arma(l)
		var alto := 124.0 if l == "primary" else 92.0
		var t := DOT.bala(w, false)
		var hay := DOT.hay(DOT.id_bala(w, t)) if t != "std" else -1
		var np: int = TIENDA.piezas(w).size()
		_celda(Rect2(0, y, IZQ, alto), l, func(c: Control):         # un solo botón: adentro están las balas y las piezas
			RUI.pinta_objeto(c, Rect2(0, 0, IZQ, alto - 28), {"t": "weapon", "id": w, "n": 1})
			K.pinta(c, str(Firearm.all_stats()[w].name), Vector2(10, alto - 9), 18, K.TEXTO, 0, 700, false)
			if w == DOT.DE_FABRICA[l]:
				K.pinta(c, "SIEMPRE LA TENÉS", Vector2(10, 18), 12, K.AZUL, 0, 700)
			K.pinta(c, "%d PIEZAS" % np if np != 1 else "1 PIEZA", Vector2(IZQ - 10, 20), 14, K.TEXTO if np > 0 else K.SUAVE, 2, 700)
			var col: Color = K.ROJO if hay == 0 else RUI.COL[RUI.nivel("ammo:" + Ammo.item_id(w, t))].lightened(0.3)
			var an2 := K.pinta(c, PZ.nombre_bala(w, t).to_upper().left(16) + ("" if hay < 0 else " · %d" % hay), Vector2(IZQ - 10, alto - 9), 15, K.ROJO if hay == 0 else K.TEXTO, 2, 600, false)
			K.bloque(c, Rect2(IZQ - 24 - an2, alto - 21, 8, 13), col))
		y += alto + 7.0
	var x := 0.0
	var an := (IZQ - 30.0) / 6.0
	for i in CUERPO.size():
		var k: String = CUERPO[i][0]
		var q = DOT.pieza(k)
		var alto := 76.0
		_celda(Rect2((i % 6) * (an + 6.0), y + (i / 6) * (alto + 7.0), an, alto), k, func(c: Control):
			if q is Dictionary:
				RUI.pinta_objeto(c, Rect2(0, 0, an, alto), {"t": "worn", "kind": k, "id": str(q.id), "dur": float(q.dur), "col": str(q.get("col", "")), "n": 1})
				if float(Gear.def(str(q.id)).dur) > 0.0:
					K.pinta(c, "%d %%" % roundi(100.0 * float(q.dur) / float(Gear.def(str(q.id)).dur)), Vector2(an - 5, alto - 8), 13, K.TEXTO, 2, 700)
			else:
				K.bloque(c, Rect2(0, 0, an, alto), Color(K.NOCHE, 0.80))
				K.pinta(c, "NADA", Vector2(an * 0.5, alto * 0.5 + 9), 15, Color(K.SUAVE, 0.75), 1, 600, false)
			K.pinta(c, CUERPO[i][1], Vector2(4, 15), 12, Color(K.TEXTO, 0.85), 0, 600))
	y += 166.0
	an = (IZQ - 7.0) / 2.0
	var tr := EQUIPO.traje()
	_celda(Rect2(0, y, an, 54), "traje", func(c: Control):
		var tex: Texture2D = load("res://assets/equipo/camo_%s.webp" % tr) if tr != "" else null
		if tex:
			c.draw_texture_rect_region(tex, Rect2(0, 0, an, 54), Rect2(0, 0, 330, 98), Color(0.72, 0.72, 0.72))
		else:
			K.bloque(c, Rect2(0, 0, an, 54), Color(K.PIZARRA, 0.95))
		K.pinta(c, "TRAJE", Vector2(8, 17), 12, Color(K.TEXTO, 0.85), 0, 600)
		K.pinta(c, "ORIGINAL" if tr == "" else str(EQUIPO.telas().telas[tr].nombre), Vector2(8, 41), 18, K.TEXTO, 0, 700))
	var kg := EQUIPO.peso(DOT.vestido())                          # cuánto pesa lo puesto y qué le hace al paso
	var pa := roundi((EQUIPO.paso(kg) - 1.0) * 100.0)
	var pe := K.texto("%s KG" % str(snappedf(kg, 0.1)).replace(".", ","), 20, K.TEXTO, 700)
	pe.position = Vector2(an + 17.0, y + 3)
	_izq.add_child(pe)
	pe = K.texto("PASO NORMAL" if pa == 0 else ("%d %% MÁS %s" % [absi(pa), "LENTO" if pa < 0 else "RÁPIDO"]), 14, K.SUAVE if pa == 0 else (K.ROJO if pa < 0 else K.VERDE), 600)
	pe.position = Vector2(an + 17.0, y + 30)
	_izq.add_child(pe)
	y += 66.0
	var tx := K.texto("LO QUE SE GASTA", 13, K.SUAVE, 700)
	tx.position = Vector2(0, y - 3)
	_izq.add_child(tx)
	y += 17.0
	an = (IZQ - 4 * 6.0) / 5.0
	for i in GASTA.size():
		var id: String = GASTA[i][0]
		var n := DOT.hay(id)
		_celda(Rect2(i * (an + 6.0), y, an, 82), id, func(c: Control):
			RUI.pinta_objeto(c, Rect2(0, 0, an, 56), {"t": "supply", "id": id, "n": 1}, false, false, n == 0)
			K.bloque(c, Rect2(0, 56, an, 26), Color(K.NOCHE, 0.95))
			K.pinta(c, str(n), Vector2(an * 0.5, 76), 20, K.ROJO if n == 0 else K.TEXTO, 1, 800, false))

# ------------------------------------------------------------------------------------------------ derecha: qué hay para eso

func _derecha() -> void:
	if _que == "traje":
		_telas()
	elif NADA.has(_que):
		_proteccion(_que)
	else:
		_consumible(_que)

func _cabeza(t: String, s := "") -> void:
	_tit.text = t
	_sub.text = s
	_sub.visible = s != ""

func _fila(d: Dictionary, toca: Callable, hace := Callable()) -> void:
	var r := Renglon.new()
	r.d = d
	r.toca = toca
	r.hace = hace
	r.custom_minimum_size = Vector2(0, 78)
	_der.add_child(r)

func _rubro(t: String) -> void:
	_der.add_child(K.texto(t, 14, K.SUAVE, 700))

func _proteccion(k: String) -> void:
	_cabeza(CUERPO.filter(func(q): return q[0] == k)[0][1], DICE.get(k, "Entra con la vida que tiene y en cada reaparición vuelve a esa. Acá no se gasta más."))
	var act = DOT.pieza(k)
	_fila({"icono": "cerrar", "nom": NADA[k], "txt": "Frena pistola. Siempre lo tenés" if k == "vest" else ("Más de un tiro te va a doler" if k in ["helmet", "ingle"] else "Más liviano"), "on": act == null}, func(): DOT.elegir_pieza(k, null))
	if act == null and EQUIPO.FIJAS.has(k):
		_colores(k, DOT.fija(k))
	for q in DOT.piezas(k):
		if EQUIPO.es_fija(str(q.id)):
			continue
		var m := float(Gear.def(str(q.id)).dur)
		var f := float(q.dur) / maxf(m, 1.0)
		var cr := TIENDA.costo_reparar(q)
		var d := {"e": {"t": "gear", "id": str(q.id), "dur": float(q.dur), "col": str(q.get("col", "")), "n": 1}, "nom": str(Gear.def(str(q.id)).name), "txt": "Aguanta %d de %d" % [int(q.dur), int(m)] if m > 0.0 else _kg(str(q.id)),
			"txt2": _frena(str(q.id)), "on": act is Dictionary and is_same(act, q), "marca": "%d %%" % roundi(f * 100.0) if m > 0.0 else ""}
		if cr > 0 and f < 0.99:
			d["boton"] = "REPARAR"
			d["boton2"] = "%s CR" % Armory._fmt(cr)
		_fila(d, func(): DOT.elegir_pieza(k, q), func():
			var era: bool = act is Dictionary and is_same(act, q)
			COMPRAR.de_reparar(self, q, func():
				if era:
					DOT.elegir_pieza(k, q)
				decir("COMO NUEVO")))
		if act is Dictionary and is_same(act, q) and COLORES.tiene(k):
			_colores(k, q)
	_rubro("EN LA TIENDA")
	for g in EQUIPO.en_venta(k):
		var id := "eq_" + str(g)
		var pr: int = TIENDA.precio(id)
		var niv: int = TIENDA.nivel_pide(id)
		var no: bool = Progression.level() < niv
		_fila({"e": {"t": "gear", "id": str(g), "dur": float(Gear.def(str(g)).dur), "n": 1}, "nom": str(Gear.def(str(g)).name), "txt": "Aguanta %d" % int(Gear.def(str(g)).dur) if float(Gear.def(str(g)).dur) > 0.0 else _kg(str(g)), "txt2": _frena(str(g)), "tenue": no,
			"boton": "NIVEL %d" % niv if no else "COMPRAR", "boton2": "" if no else "%s CR" % Armory._fmt(pr), "puede": not no}, Callable(), func():
			if not TIENDA.entra(id):
				decir("El alijo está lleno: hacé lugar en EXTRACCIÓN", K.ROJO)
			else:
				COMPRAR.de_tienda(self, id, func(_n):
					DOT.elegir_pieza(k, Profile.gear.back())
					decir("%s: PUESTO" % str(Gear.def(str(g)).name).to_upper()), "", "Queda puesto acá, y también sirve para la extracción."))

## Qué hace, medido en el juego (tests/proteccion.gd y docs/NIGHTFALL.md), en una línea.
static func _frena(id: String) -> String:
	return {"helmet_1": "Frena pistola", "helmet_3": "Frena pistola y fusil lejos", "gorro_1": "No frena nada", "gorro_2": "No frena · quieto te ven menos", "gorro_3": "No frena · quieto te ven menos",
		"vest_1": "Frena pistola", "vest_2": "Pistola y algo de fusil", "vest_3": "Frena fusil", "vest_4": "Frena casi todo, y los costados", "ingle_1": "Pistola y algo de fusil",
		"ingle_2": "Pistola y algo de fusil", "ingle_3": "Frena pistola", "ingle_4": "Fusil lejos, y los muslos", "ojos_1": "Las aturdidoras duran menos", "oidos_1": "Oís los pasos más fuerte",
		"helmet_5": "Frena pistola, con riel", "helmet_6": "Frena fusil lejos y cubre la cara", "helmet_7": "Frena fusil lejos y aguanta mucho", "helmet_8": "NEGRO · frena fusil",
		"vest_6": "NEGRO · frena casi todo", "cuello_2": "Pistola y fusil lejos, en el cuello", "cuello_3": "NEGRO · el cuello, contra fusil",
		"ojos_2": "Se ve más en lo apagado", "ojos_3": "La gente se despega del fondo", "ojos_4": "La sangre del piso se enciende", "ojos_5": "Aturdidora y linterna molestan poco", "oidos_2": "Te marca de dónde viene el ruido",
		"guilli_1": "Esconde algo, en cualquier lado", "guilli_2": "Esconde entre cemento y chapa", "guilli_3": "Esconde en lo oscuro", "guilli_4": "Esconde en lo oscuro", "guilli_5": "Esconde con luz", "guilli_6": "Esconde con luz"}.get(id, "")
static func _kg(id: String) -> String:
	return "Pesa %s kg" % str(snappedf(float(Gear.def(id).get("kg", 0.0)), 0.1)).replace(".", ",")
const DICE := {"pack": "Se ve y pesa, pero en estas partidas no se guarda nada: es para la extracción.", "noche": "Se ve y pesa, pero en estas partidas no se prende: es para la extracción.",
	"ojos": "Van con cualquier casco o sombrero.", "oidos": "No entran con el casco reglamentario.", "cara": "No frena ni molesta: es para que no te conozcan.", "guilli": "Tiras de tela encima de todo. Quieto, tardan más en verte; corriendo no sirve, y pesa."}

func _consumible(id: String) -> void:
	var g: Array = GASTA.filter(func(q): return q[0] == id)[0]
	_cabeza("%s · TENÉS %d" % [g[1], DOT.hay(id)], g[2])
	for p in DOT.reglas().paquetes[id]:
		var pr := int(p[1])
		_fila({"e": {"t": "supply", "id": id, "n": 1}, "nom": "%d %s" % [int(p[0]), str(g[1]).to_lower()], "txt": "%s CR cada una" % str(snappedf(float(pr) / float(p[0]), 0.1)).replace(".0", "").replace(".", ","),
			"boton": "COMPRAR", "boton2": "%s CR" % Armory._fmt(pr)}, Callable(), func():
			COMPRAR.abrir(self, {"nom": str(g[1]).capitalize(), "txt": g[2], "e": {"t": "supply", "id": id, "n": 1}, "precio": pr, "max": 99, "por": int(p[0]), "unidad": "jeringas" if id == "inj_life" else "granadas", "hace": func(c: int) -> bool: return DOT.comprar({id: int(p[0]) * c}, pr * c)}))
	_rubro("KITS: VARIAS COSAS JUNTAS, MÁS BARATO")
	for k in DOT.reglas().kits:
		if not k.items.has(id):
			continue
		var q := DOT.kit(k)
		_fila({"e": {"t": "supply", "id": id, "n": 1}, "nom": str(k.name), "txt": _trae(q[0]), "marca": "−%d %%" % int(k.off),
			"boton": "COMPRAR", "boton2": "%s CR" % Armory._fmt(q[1])}, Callable(), func():
			COMPRAR.abrir(self, {"nom": str(k.name), "txt": _trae(q[0]), "e": {"t": "supply", "id": id, "n": 1}, "precio": int(q[1]), "max": 99, "hace": func(c: int) -> bool:
				var todo := {}
				for i in q[0]:
					todo[i] = int(q[0][i]) * c
				return DOT.comprar(todo, int(q[1]) * c)}))
	var n := K.texto("Lo de la extracción va aparte: lo que gastes acá no te deja sin curación allá.", 15, K.SUAVE, 500)
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_der.add_child(n)

static func _trae(c: Dictionary) -> String:
	var o := []
	for id in c:
		var n: String = {"inj_life": "jeringas", "g_frag": "frag.", "g_smoke": "humo", "g_stun": "aturd.", "g_incendiary": "incend."}.get(id, "balas")
		o.append("%d %s" % [int(c[id]), n])
	return " · ".join(o)

func _telas() -> void:
	_cabeza("TRAJE", "El uniforme. El casco, el chaleco y lo demás se tocan uno por uno: cada prenda tiene su color.")
	_colores("traje", null)

func _colores(k: String, p) -> void:
	_der.add_child(COLORES.nuevo(k, p, func(t: String):
		_probando = [k, t] if t != "" else []
		_vestir(), _cambio))

# ------------------------------------------------------------------------------------------------ piezas y balas del arma

func _abrir_banco(w: String) -> void:
	if _banco:
		return
	_hoja = BANCO.hoja(self, w, true, 76)
	_banco = _hoja.get_node("Banco")
	_banco.cerrar.connect(_cerrar_banco)
	_banco.otra.connect(func(): abrir.emit("armeria"))
	_centro.visible = false                      # tapado no se dibuja
func _cerrar_banco() -> void:
	if _banco == null:
		return
	_banco = null
	_hoja.queue_free()
	_centro.visible = true
	refrescar()

# ================================================================================================ dibujos

## Un cuadro que se toca. `dibuja` recibe el control.
class Celda extends BaseButton:
	var act := false
	var dibuja := Callable()
	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_filter = Control.MOUSE_FILTER_PASS
		pressed.connect(func(): Sfx.play_ui("ui_click", -13.0))
	func _draw() -> void:
		K.bloque(self, Rect2(Vector2.ZERO, size), Color(K.NOCHE, 0.92))
		dibuja.call(self)
		K.marco(self, Rect2(Vector2.ZERO, size), K.FUERTE if act else Color(K.LINEA, 0.22), 2.0 if act else 1.0)

## Una opción: foto, nombre, dos renglones y, a la derecha, el botón con el precio. Tocar el renglón la elige; el botón compra o repara.
class Renglon extends Control:
	var d := {}
	var toca := Callable()
	var hace := Callable()
	var _p := Vector2.INF
	const B := 104.0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
	func _boton() -> Rect2:
		return Rect2(size.x - B - 7, 13, B, size.y - 26) if d.has("boton") else Rect2()
	func _draw() -> void:
		var on: bool = d.get("on", false)
		var te: bool = d.get("tenue", false)
		K.bloque(self, Rect2(Vector2.ZERO, size), Color(K.FUERTE, 0.13) if on else Color(0.05, 0.065, 0.084))
		var an := float(d.get("ancho", 86))
		if d.has("e"):
			RUI.pinta_objeto(self, Rect2(1, 1, an, size.y - 2), d.e, false, on, te)
		else:
			K.bloque(self, Rect2(1, 1, an, size.y - 2), Color(K.PIZARRA, 0.9))
			K.pinta_icono(self, str(d.icono), Vector2(an * 0.5, size.y * 0.5), 32, K.FUERTE if on else K.SUAVE)
		var x := an + 11.0
		var hasta := size.x - 8.0 - (B + 8.0 if d.has("boton") else 0.0)
		var m := str(d.get("marca", ""))
		_t(str(d.nom), Vector2(x, 24), 18, K.SUAVE if te else K.TEXTO, 700, hasta - x)
		var y := 44.0
		if m != "" and d.has("boton"):
			_t(m, Vector2(x, y), 14, K.FUERTE, 700, hasta - x)
			y += 18.0
		elif m != "":
			K.pinta(self, m, Vector2(size.x - 9, size.y - 11), 14, K.FUERTE if on else K.SUAVE, 2, 700, false)
		if str(d.get("txt", "")) != "":
			_t(str(d.txt), Vector2(x, y), 14, K.SUAVE, 500, hasta - x)
			y += 18.0
		if str(d.get("txt2", "")) != "" and y < size.y - 4:
			_t(str(d.txt2), Vector2(x, y), 14, Color(K.SUAVE, 0.85), 500, hasta - x - (92.0 if m != "" and not d.has("boton") else 0.0))
		if d.has("boton"):
			var r := _boton()
			var si: bool = d.get("puede", true)
			K.bloque(self, r, K.FUERTE if si else Color(K.PIZARRA, 0.95))
			if not si:
				K.marco(self, r, K.LINEA)
			var c := K.NOCHE if si else (K.SUAVE if te else K.ROJO)
			var dos := str(d.get("boton2", "")) != ""
			K.pinta(self, str(d.boton), Vector2(r.get_center().x, r.get_center().y + (-3 if dos else 6)), 16, c if si else K.SUAVE, 1, 700, false)
			if dos:
				K.pinta(self, str(d.boton2), Vector2(r.get_center().x, r.get_center().y + 16), 16, c, 1, 700, false)
		K.marco(self, Rect2(Vector2.ZERO, size), K.FUERTE if on else Color(K.LINEA, 0.2), 2.0 if on else 1.0)
	func _t(t: String, p: Vector2, tam: int, c: Color, peso: int, cabe: float) -> void:
		var f := K.letra(peso)
		while t.length() > 4 and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > cabe:
			t = t.substr(0, t.length() - 2).strip_edges() + "…"
		K.pinta(self, t, p, tam, c, 0, peso, false)
	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_p = ev.global_position
			elif ev.global_position.distance_to(_p) < 14.0:
				if d.has("boton") and _boton().grow(8).has_point(ev.position):
					if d.get("puede", true) and hace.is_valid():
						hace.call()
					else:
						Sfx.play_ui("ui_click", -18.0)
				elif toca.is_valid():
					Sfx.play_ui("ui_click", -13.0)
					toca.call()
