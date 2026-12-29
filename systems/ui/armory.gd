class_name Armory
extends Control
## ARMERÍA: catálogo de armas. En el medio, el arma sola (systems/ui/visor_arma.gd): se la da vuelta, se la acerca y cada lugar dice qué pieza lleva; POR LA MIRA muestra
## cómo se ve al apuntar, sin ir a jugar (por_la_mira.gd).
## Tocar una parte del arma muestra abajo todo lo que va ahí (dueño 27/12/2026): la de fábrica, las que ya tenés y las que hay para comprar. Tocar una la prueba puesta, con sus cifras a la
## derecha. Un arma nueva se compra DE FÁBRICA o CON MEJORAS; a una tuya se le compran las mejoras elegidas. Sin tocar nada, abajo están las seis balas que usa.

signal closed

const CLASSES := [["pistol", "PISTOLAS"], ["smg", "SUBFUSILES"], ["rifle", "FUSILES"], ["shotgun", "ESCOPETAS"], ["dmr", "TIRADOR"], ["sniper", "PRECISIÓN"]]
const K := preload("res://systems/ui/kit_ui.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const COMPRAR := preload("res://systems/ui/comprar_ui.gd")
const TIENDA := preload("res://systems/inventory/tienda.gd")
const INK := Color(0.93, 0.95, 0.97)          ## texto y líneas (sobre fondo noche)
const PAPER := Color(0.055, 0.07, 0.09)
const MUTED := Color(0.62, 0.68, 0.75)

var cls := "pistol"
var rapida := false                    ## abierta desde MI EQUIPO de las partidas rápidas: EQUIPAR la pone ahí y no toca lo que llevás a la extracción
var ambas := false                     ## abierta desde la portada: EQUIPAR la pone en los dos lados
const DOT := preload("res://systems/modes/dotacion.gd")
const VISOR := preload("res://systems/ui/visor_arma.gd")
const MIRA := preload("res://systems/ui/por_la_mira.gd")
const RIU := preload("res://systems/ui/rieles_ui.gd")
const RIE := preload("res://systems/actor/rieles.gd")
const RUI := preload("res://systems/ui/rejilla_ui.gd")
const CUI := preload("res://systems/ui/cargadores_ui.gd")
const MC := preload("res://systems/inventory/mis_cargadores.gd")
var sel := ""
var _list: VBoxContainer
var _tabs := {}
var _card: VBoxContainer
var _title: Label
var _sub: Label
var _credits: Label
var _bars: VBoxContainer
var _btn_buy: Button
var _btn_equip: Button
var _btn_armada: Button
var _btn_piezas: Button
var _nota: Label
var _carro := {}                       ## el conjunto entero que se está probando ({lugar: pieza} y dónde va cada una) cuando algo todavía no se pagó
var _lugar := ""                       ## riel o parte del arma que se tocó ("" = las balas)
var _lugares: HBoxContainer
var _balas: Control
var _tira: SafeScroll
var _piezas: HBoxContainer
var _correr: VBoxContainer
var _corre_t: Label
var _corre_d: Label
var _dice := ""                                     ## lo último que contestaron las reglas de los rieles
var _ammo_cols := {}
var _visor

func _ready() -> void:
	add_to_group("pantalla")
	theme = UiTheme.make()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	var first := _weapons_of(cls)
	_select(first[0] if first.size() > 0 else "m1911")
	Profile.changed.connect(_refresh)

# ------------------------------------------------------------------------------------------------ datos

func _weapons_of(c: String) -> Array:
	var out := []
	for k in Firearm.all_stats():
		if str(Firearm.all_stats()[k].get("class", "")) == c:
			out.append(k)
	out.sort_custom(func(a, b): return int(Firearm.all_stats()[a].price) < int(Firearm.all_stats()[b].price))
	return out

func _puesta(id: String) -> bool:
	var l := Profile.slot_for(id)
	if rapida or (ambas and DOT.arma(l) != id):
		return DOT.arma(l) == id
	return Profile.equipped.get(l) == id
func _poner() -> void:
	if not rapida:
		Profile.equip(sel)
	if rapida or ambas:
		DOT.elegir_arma(sel)

## El arma como se la está viendo: con lo que ya lleva o, si se está probando algo, con el conjunto entero que se está armando.
func _ver() -> Dictionary:
	if not _carro.is_empty():
		return MC.con_puesto(sel, _carro) if Profile.has_weapon(sel) else _carro.duplicate()
	return TIENDA.piezas(sel).duplicate() if Profile.has_weapon(sel) else {}

## Lo que falta para que esas mejoras sean tuyas: [cuánto cuestan, nivel que falta (0 = ninguno)].
func _mejoras() -> Array:
	var v := 0
	var niv := 0
	for i in PZ.puestas(_carro):
		v += TIENDA.cuesta(sel, str(i))
		if not TIENDA.se_puede(sel, str(i)):
			niv = maxi(niv, TIENDA.nivel_pide("pz_" + str(i)))
	return [v, niv]

## Tocar una pieza: la pone en el riel (o la parte) que se está mirando; si ya estaba ahí, la saca. Las que ya son de esta arma se ponen y se sacan ahí mismo, que es gratis;
## las demás se prueban puestas hasta que se compran. "" = dejar ese lugar como vino.
func elegir_pieza(i: String) -> void:
	var ver := _ver()
	if i == "":
		for q in RIU.hay(sel, ver, _lugar):
			_cambiar(func(pz: Dictionary) -> Dictionary: return RIU.sacar(sel, pz, str(PZ.ficha(str(q)).s)), true)
		return
	var s := str(PZ.ficha(i).s)
	if i in RIU.hay(sel, ver, _lugar):
		var era: Dictionary = TIENDA.piezas(sel) if Profile.has_weapon(sel) else {}
		if era.has(s) and str(era[s]) != i:                       # se estaba probando: vuelve la que tenía
			_cambiar(func(pz: Dictionary) -> Dictionary: return RIU.poner(sel, pz, str(era[s]), RIU.a_lugar(sel, era, s)), true)
		else:
			_cambiar(func(pz: Dictionary) -> Dictionary: return RIU.sacar(sel, pz, s), true)
		return
	_cambiar(func(pz: Dictionary) -> Dictionary: return RIU.poner(sel, pz, i, _lugar), i in TIENDA.propias(sel))
## Hace un cambio en lo que se ve. Si no cuesta nada, también en el arma de verdad.
func _cambiar(f: Callable, gratis: bool) -> void:
	var r: Dictionary = f.call(_ver())
	_dice = str(r.no) if str(r.no) != "" else str(r.get("aviso", ""))
	if str(r.no) != "":
		Sfx.play_ui("ui_click", -10.0, 0.7)
		_refresh()
		return
	if Profile.has_weapon(sel):
		if gratis:
			var r2: Dictionary = f.call(TIENDA.piezas(sel))
			if str(r2.no) == "" and TIENDA.dejar(sel, r2.pz):
				Sfx.play_ui("nf_pieza", -5.0)
		var mias: Array = TIENDA.propias(sel)
		_carro = {} if PZ.puestas(TIENDA.sin_carg(r.pz)).all(func(i): return i in mias) else TIENDA.sin_carg(r.pz)
	else:
		_carro = r.pz
	_enfocar()
	_refresh()
## ADELANTE (−1) y ATRÁS (+1): lo que está en el riel se corre un centímetro. Se puede tocar también la regla del dibujo.
func correr(dir: int) -> void:
	var s := RIU.se_corre(sel, _ver(), _lugar)
	if s != "":
		_cambiar(func(pz: Dictionary) -> Dictionary: return RIE.mover(sel, pz, s, dir), true)
func _correr_a(k: int) -> void:
	var s := RIU.se_corre(sel, _ver(), _lugar)
	if s != "":
		_cambiar(func(pz: Dictionary) -> Dictionary: return RIE.ir(sel, pz, s, k), true)

func ver_lugar(q: String) -> void:
	_lugar = RIU.a_lugar(sel, _ver(), q)
	_dice = ""
	_tira.scroll_horizontal = 0
	_enfocar()
	_refresh()
func _enfocar() -> void:
	if _lugar == "":
		_visor.entera()
	else:
		_visor.enfocar(_lugar, 1.25 if _lugar == "carg" else 2.4 if not RIU.es_riel(_lugar) else 2.0)

func _comprar(asi: bool) -> void:
	var pz: Dictionary = _carro.duplicate() if asi else {}
	COMPRAR.abrir(self, {"nom": str(Firearm.all_stats()[sel].name), "txt": "Con %d %s." % [PZ.puestas(pz).size(), "pieza puesta" if PZ.puestas(pz).size() == 1 else "piezas puestas"] if not pz.is_empty() else "Sola, sin piezas.", "e": {"t": "weapon", "id": sel, "n": 1},
		"precio": TIENDA.precio_asi(sel, pz) if asi else Profile.weapon_price(sel), "hace": func(_n: int) -> bool:
			_ya_comprar(asi)
			return Profile.owned.has(sel)})
func _ya_comprar(asi: bool) -> void:
	if TIENDA.comprar_asi(sel, _carro.duplicate() if asi else {}):
		_carro = {}
		Sfx.play_ui("ui_confirm", -6.0)
		_poner()
		_visor.entera()
		_refresh()

## Las mejoras elegidas para un arma que ya es tuya.
func _comprar_mejoras() -> void:
	var m := _mejoras()
	if int(m[1]) > 0 or Profile.credits < int(m[0]):
		return
	if int(m[0]) <= 0:                                         # todas eran tuyas: ponerlas no cuesta
		_ya_mejorar()
		return
	var faltan := PZ.puestas(_carro).filter(func(i): return TIENDA.cuesta(sel, str(i)) > 0)
	COMPRAR.abrir(self, {"nom": "Piezas para tu " + str(Firearm.all_stats()[sel].name), "txt": " · ".join(faltan.map(func(i): return PZ.nombre(str(i)))), "e": {"t": "supply", "id": "pz_" + str(faltan[0]), "n": 1}, "precio": int(m[0]), "hace": func(_n: int) -> bool:
		_ya_mejorar()
		return true})
func _ya_mejorar() -> void:
	if TIENDA.comprar_piezas(sel, _carro):
		_carro = {}
		_dice = ""
	Sfx.play_ui("nf_pieza", -5.0)
	_visor.entera()
	_refresh()

static func _maxes() -> Dictionary:
	var m := {"dmg": 1.0, "rpm": 1.0, "dps": 1.0, "range": 1.0, "mag": 1.0, "reload": 1.0, "recoil": 1.0, "spread": 1.0}
	for k in Firearm.all_stats():
		var s: Dictionary = Firearm.all_stats()[k]
		m.dmg = maxf(m.dmg, float(s.damage) * (float(s.pellets) if int(s.pellets) > 1 else 1.0))
		m.rpm = maxf(m.rpm, float(s.rpm))
		m.dps = maxf(m.dps, float(s.damage) * float(s.pellets) * float(s.rpm) / 60.0)
		m.range = maxf(m.range, float(s.range))
		m.mag = maxf(m.mag, float(s.mag))
		m.reload = maxf(m.reload, float(s.reload))
		m.recoil = maxf(m.recoil, float(s.recoil))
		m.spread = maxf(m.spread, float(s.spread))
	return m

# ------------------------------------------------------------------------------------------------ interfaz

func _build_ui() -> void:
	K.fondo(self, "mer_armeria_portada", 0.34)
	_visor = VISOR.new()
	_visor.carteles = true
	_visor.corre.connect(_correr_a)
	_visor.set_anchors_preset(Control.PRESET_FULL_RECT)
	_visor.offset_left = 388
	_visor.offset_right = -376
	_visor.offset_top = 80
	_visor.offset_bottom = -270
	_visor.toco.connect(ver_lugar)
	add_child(_visor)
	var h := HBoxContainer.new()
	h.position = Vector2(392, 24)
	h.add_theme_constant_override("separation", 8)
	add_child(h)
	var b0 := K.boton("POR LA MIRA", "mira", Vector2(200, 50), "", 20)
	b0.name = "PorLaMira"
	b0.visible = MIRA.se_puede()
	b0.pressed.connect(func(): MIRA.abrir(get_tree(), sel, _ver()))
	h.add_child(b0)
	b0 = K.boton("ENTERA", "", Vector2(110, 50), "", 18)
	b0.pressed.connect(func(): ver_lugar(""))
	h.add_child(b0)
	var ay := K.texto("Tocá una parte para ver sus mejoras. Girala con un dedo, acercala con dos.", 17, K.SUAVE, 500)
	h.add_child(ay)
	# columna izquierda: título, créditos, clases y lista
	var left := PanelContainer.new()
	left.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	left.offset_left = 24
	left.offset_right = 376
	left.offset_top = 24
	left.offset_bottom = -24
	left.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.84), 2, K.LINEA, 1, 14, 12))
	add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 10)
	left.add_child(lv)
	var cab := K.cabeza("ARMERÍA", func(): closed.emit())
	_credits = cab.get_node("Creditos")
	_credits.add_theme_font_size_override("font_size", 24)
	lv.add_child(cab)
	var tabs := GridContainer.new()
	tabs.columns = 3
	tabs.add_theme_constant_override("h_separation", 6)
	tabs.add_theme_constant_override("v_separation", 6)
	lv.add_child(tabs)
	for c in CLASSES + [["mias", "MIS ARMAS"]]:
		var b := Button.new()
		b.text = c[1]
		b.toggle_mode = true
		b.clip_text = true
		b.custom_minimum_size = Vector2(104, 42)
		b.add_theme_font_size_override("font_size", 16)
		b.pressed.connect(func(): _set_class(str(c[0])))
		if c[0] == "mias":
			lv.add_child(b)
		else:
			tabs.add_child(b)
		_tight(b)
		_tabs[c[0]] = b
	var sc := SafeScroll.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lv.add_child(sc)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	sc.add_child(_list)
	# columna derecha: cartel con los datos
	var right := PanelContainer.new()
	right.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	right.offset_top = 24
	right.offset_bottom = -270
	right.offset_left = -364
	right.offset_right = -24
	right.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.84), 2, K.LINEA, 1, 16, 9))
	add_child(right)
	_card = VBoxContainer.new()
	_card.add_theme_constant_override("separation", 4)
	right.add_child(_card)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 32)
	_title.add_theme_font_override("font", K.letra(800))
	_title.add_theme_constant_override("line_spacing", -8)
	_title.add_theme_color_override("font_color", INK)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card.add_child(_title)
	_sub = Label.new()
	_sub.add_theme_font_size_override("font_size", 17)
	_sub.add_theme_color_override("font_color", K.FUERTE)
	_card.add_child(_sub)
	_bars = VBoxContainer.new()
	_bars.add_theme_constant_override("separation", 1)
	_card.add_child(_bars)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_card.add_child(sp)
	_nota = K.texto("", 15, K.SUAVE, 500)
	_nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card.add_child(_nota)
	_btn_buy = K.boton("COMPRAR", "moneda", Vector2(0, 43), "", 17)
	_btn_buy.name = "DeFabrica"
	_btn_buy.pressed.connect(func(): _comprar(false))
	_card.add_child(_btn_buy)
	_btn_armada = K.boton("COMPRAR", "moneda", Vector2(0, 43), "fuerte", 17)
	_btn_armada.name = "ConMejoras"
	_btn_armada.pressed.connect(func(): _comprar(true))
	_card.add_child(_btn_armada)
	_btn_piezas = K.boton("COMPRAR", "moneda", Vector2(0, 43), "fuerte", 17)
	_btn_piezas.name = "Mejoras"
	_btn_piezas.pressed.connect(_comprar_mejoras)
	_card.add_child(_btn_piezas)
	_btn_equip = K.boton("EQUIPAR", "listo", Vector2(0, 43), "", 18)
	_btn_equip.pressed.connect(_poner)
	_card.add_child(_btn_equip)
	# abajo: las partes del arma (o BALAS) y lo que hay para esa parte
	var bottom := PanelContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_left = 392
	bottom.offset_right = -24
	bottom.offset_top = -262
	bottom.offset_bottom = -24
	bottom.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.84), 2, K.LINEA, 1, 14, 8))
	add_child(bottom)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 2)
	bottom.add_child(bv)
	bv.add_theme_constant_override("separation", 7)
	_lugares = HBoxContainer.new()
	_lugares.add_theme_constant_override("separation", 5)
	bv.add_child(_lugares)
	_tira = SafeScroll.new()
	_tira.de_costado = true
	_tira.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tira.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ti := HBoxContainer.new()
	ti.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ti.add_theme_constant_override("separation", 8)
	bv.add_child(ti)
	ti.add_child(_tira)
	_correr = VBoxContainer.new()                                 # lo que está en el riel, más adelante o más atrás
	_correr.custom_minimum_size = Vector2(196, 0)
	_correr.add_theme_constant_override("separation", 5)
	ti.add_child(_correr)
	_corre_t = K.texto("", 15, K.TEXTO, 700)
	_correr.add_child(_corre_t)
	_corre_d = K.texto("", 14, K.SUAVE, 500)
	_correr.add_child(_corre_d)
	for q in [["Adelante", "ADELANTE", -1], ["Atras", "ATRÁS", 1]]:
		var bc := K.boton(q[1], "", Vector2(0, 54), "", 18)
		bc.name = q[0]
		bc.pressed.connect(func(): correr(q[2]))
		_correr.add_child(bc)
	_piezas = HBoxContainer.new()
	_piezas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_piezas.add_theme_constant_override("separation", 6)
	_tira.add_child(_piezas)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 6)
	bv.add_child(cols)
	_balas = cols
	for ty in Ammo.TYPE_ORDER:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 2)
		cols.add_child(col)
		var ft := Control.new()                                # la foto de la tienda, con el color de su rareza
		ft.custom_minimum_size = Vector2(0, 76)
		ft.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ft.draw.connect(func(): RUI.pinta_objeto(ft, Rect2(Vector2.ZERO, ft.size), {"t": "supply", "id": "ammo:" + Ammo.item_id(sel, str(ty)), "n": 1}))
		col.add_child(ft)
		var nm := Label.new()
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.add_theme_font_size_override("font_size", 17)
		nm.add_theme_color_override("font_color", INK)
		col.add_child(nm)
		var info := Label.new()
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		info.add_theme_font_size_override("font_size", 14)
		info.add_theme_color_override("font_color", MUTED)
		col.add_child(info)
		var use := Button.new()
		use.toggle_mode = false
		use.custom_minimum_size = Vector2(0, 34)
		use.add_theme_font_size_override("font_size", 15)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		col.add_child(row)
		row.add_child(use)
		use.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var buy := Button.new()
		buy.custom_minimum_size = Vector2(0, 34)
		buy.add_theme_font_size_override("font_size", 15)
		buy.clip_text = true
		use.clip_text = true
		buy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(buy)
		_tight(use)
		_tight(buy)
		_ammo_cols[ty] = {"foto": ft, "name": nm, "info": info, "use": use, "buy": buy}
		use.pressed.connect(func():
			if rapida:
				DOT.elegir_bala(sel, str(ty))
			else:
				Profile.select_ammo(sel, str(ty)))
		buy.pressed.connect(func():
			var pq: Array = DOT.paquete_bala(sel, str(ty)) if rapida else []
			var id := "ammo:" + Ammo.item_id(sel, str(ty))
			if not rapida:
				COMPRAR.de_tienda(self, id, Callable(), PZ.nombre_bala(sel, str(ty)))
				return
			COMPRAR.abrir(self, {"nom": PZ.nombre_bala(sel, str(ty)), "txt": "Para las partidas rápidas.", "e": {"t": "supply", "id": id, "n": 1}, "precio": int(pq[1]), "max": 99, "por": int(pq[0]), "unidad": "balas",
				"hace": func(c: int) -> bool: return DOT.comprar({DOT.id_bala(sel, str(ty)): int(pq[0]) * c}, int(pq[1]) * c)}))

# ------------------------------------------------------------------------------------------------ selección

func _set_class(c: String) -> void:
	cls = c
	var ws := _de_la_lista()
	if ws.size() > 0:
		_select(ws[0])

## Lo que muestra la lista: las de esa clase, o las tuyas (primero las puestas).
func _de_la_lista() -> Array:
	if cls != "mias":
		return _weapons_of(cls)
	var l: Array = Profile.owned.filter(func(i): return Firearm.all_stats().has(str(i)))
	l.sort_custom(func(a, b): return [0 if _puesta(a) else 1, int(Firearm.all_stats()[a].price)] < [0 if _puesta(b) else 1, int(Firearm.all_stats()[b].price)])
	return l

## Las cifras del arma con esas piezas.
func _cifras(pz: Dictionary) -> Dictionary:
	return PZ.cifras(sel, pz) if not pz.is_empty() else Firearm.all_stats()[sel]

func _select(id: String) -> void:
	if id != sel:
		_carro = {}
		_lugar = ""
		_dice = ""
	sel = id
	if cls != "mias" or not Profile.owned.has(id):
		cls = str(Firearm.all_stats()[id].get("class", cls))
	_refresh()

func _refresh() -> void:
	if _list == null:
		return
	_credits.text = "%s CR" % _fmt(Profile.credits)
	for c in _tabs:
		(_tabs[c] as Button).button_pressed = c == cls
	for ch in _list.get_children():
		ch.queue_free()
	for id in _de_la_lista():
		_list.add_child(_fila(str(id)))
	var ver := _ver()
	var s2: Dictionary = _cifras(ver)
	_title.text = str(s2.name)
	_sub.text = "%s · %s · nivel %d" % [str(s2.get("caliber", "")), _cls_name(str(s2.get("class", ""))), int(s2.tier)]
	for ch in _bars.get_children():
		ch.queue_free()
	var m := _maxes()
	var pel := int(s2.pellets)
	var dmg := float(s2.damage) * (float(pel) if pel > 1 else 1.0)
	var dps := float(s2.damage) * float(pel) * float(s2.rpm) / 60.0
	var rows := [
		["Daño", ("%d×%d" % [int(s2.damage), pel]) if pel > 1 else str(int(s2.damage)), dmg / float(m.dmg)],
		["Cadencia", "%d %s" % [int(s2.rpm), "auto" if bool(s2.auto) else "semi"], float(s2.rpm) / float(m.rpm)],
		["Poder (DPS)", str(int(dps)), dps / float(m.dps)],
		["Alcance", "%d m" % int(s2.range), float(s2.range) / float(m.range)],
		["Cargador", str(int(s2.mag)), float(s2.mag) / float(m.mag)],
		["Recarga", "%.1f s" % float(s2.reload), 1.0 - float(s2.reload) / float(m.reload) * 0.8],
		["Control", "%.1f°" % float(s2.recoil), 1.0 - float(s2.recoil) / float(m.recoil) * 0.9],
		["Precisión", "%.1f°" % float(s2.spread), 1.0 - float(s2.spread) / float(m.spread) * 0.9],
	]
	var lleva := DOT.arma(Profile.slot_for(sel)) if rapida else str(Profile.equipped.get(Profile.slot_for(sel), ""))
	var e2: Dictionary = Firearm.all_stats().get(lleva, {})
	if not _carro.is_empty():                         # probando mejoras: contra ella misma como está ahora
		e2 = _cifras(TIENDA.piezas(sel) if Profile.has_weapon(sel) else {})
	var ref := []                                     # las mismas barras del arma que llevás puesta en ese lugar
	if not e2.is_empty() and (lleva != sel or not _carro.is_empty()):
		var pe := maxf(float(e2.pellets), 1.0)
		ref = [float(e2.damage) * pe / float(m.dmg), float(e2.rpm) / float(m.rpm), float(e2.damage) * pe * float(e2.rpm) / 60.0 / float(m.dps),
			float(e2.range) / float(m.range), float(e2.mag) / float(m.mag), 1.0 - float(e2.reload) / float(m.reload) * 0.8,
			1.0 - float(e2.recoil) / float(m.recoil) * 0.9, 1.0 - float(e2.spread) / float(m.spread) * 0.9]
	for k in rows.size():
		_bars.add_child(_bar_row(str(rows[k][0]), str(rows[k][1]), clampf(float(rows[k][2]), 0.02, 1.0), clampf(float(ref[k]), 0.02, 1.0) if not ref.is_empty() else -1.0))
	var owned := Profile.has_weapon(sel)
	var mj := _mejoras()
	var sola := int(Profile.weapon_price(sel))
	var asi := sola + int(mj[0])
	var lleno := not owned and Profile.stash_free() < 1
	_btn_buy.visible = not owned
	_btn_buy.text = "  DE FÁBRICA · %s CR" % _fmt(sola)
	_btn_buy.disabled = not Profile.can_buy_weapon(sel)
	_btn_armada.visible = not owned
	_btn_armada.text = "  CON MEJORAS · %s CR" % _fmt(asi) if not _carro.is_empty() else "  CON MEJORAS"
	_btn_armada.disabled = _carro.is_empty() or lleno or int(mj[1]) > 0 or Profile.credits < asi
	_btn_piezas.visible = owned and not _carro.is_empty()
	_btn_piezas.text = "  COMPRAR MEJORAS · %s CR" % _fmt(int(mj[0])) if int(mj[0]) > 0 else "  PONER · QUEDA EN ESTA ARMA"
	_btn_piezas.disabled = int(mj[1]) > 0 or Profile.credits < int(mj[0])
	_btn_equip.visible = owned
	var falta: int = (int(mj[0]) if owned else (sola if _carro.is_empty() else asi)) - Profile.credits
	_nota.text = "El alijo está lleno: vendé algo antes." if lleno else ("Una de las mejoras se vende desde el nivel %d." % int(mj[1]) if int(mj[1]) > 0 else ("Te faltan %s CR." % _fmt(falta) if falta > 0
		else ("" if owned or not _carro.is_empty() else "Tocá una parte del arma para sumarle mejoras.")))
	_nota.add_theme_color_override("font_color", K.ROJO if lleno or falta > 0 or int(mj[1]) > 0 else K.SUAVE)
	if _dice != "":                                   # lo que se tuvo que correr, o por qué no se puede
		_nota.text = _dice
		_nota.add_theme_color_override("font_color", K.FUERTE)
	_nota.visible = _nota.text != ""
	var eq: bool = _puesta(sel)
	_btn_equip.text = "  EQUIPADA" if eq else "  EQUIPAR"
	_btn_equip.disabled = eq
	if _lugar != "" and not _lugar in RIU.lugares(sel, ver):
		_lugar = RIU.a_lugar(sel, ver, "mira") if RIU.es_riel(_lugar) else ""
	var antes: String = _visor._hecho
	_visor.lugar = _lugar
	_visor.mostrar(sel, ver)
	if antes != _visor._hecho:                        # cambió la forma: se rehizo y volvió a verse entera
		_enfocar()
	_refresh_lugares(ver)
	_balas.visible = _lugar == ""
	_tira.get_parent().visible = _lugar != ""
	_refresh_correr(ver)
	if _lugar == "":
		_refresh_ammo()
	else:
		_refresh_piezas(ver)

## BALAS y cada parte del arma: la prendida es la que se está mirando; un punto en las que tienen algo puesto.
func _refresh_lugares(ver: Dictionary) -> void:
	for c in _lugares.get_children():
		c.queue_free()
	var l: Array = [""] + RIU.lugares(sel, ver)
	var tenia: Dictionary = TIENDA.piezas(sel) if Profile.has_weapon(sel) else {}
	for q in l:
		var on: bool = q == _lugar
		var va: Array = RIU.hay(sel, ver, str(q)) if q != "" else []
		var b := K.boton("BALAS" if q == "" else VISOR.corto(str(q)), "", Vector2(0, 38), "", 15 if l.size() < 10 else 13)
		b.name = "Lugar_" + (str(q) if q != "" else "balas")
		b.clip_text = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for st in ["normal", "hover"]:
			b.add_theme_stylebox_override(st, K.caja(Color(K.FUERTE, 0.20) if on else Color(K.PIZARRA, 0.9), 7, K.FUERTE if on else (Color(K.AZUL, 0.75) if va != RIU.hay(sel, tenia, str(q)) else K.LINEA), 1, 3, 4))
		b.add_theme_color_override("font_color", K.FUERTE if on else (K.TEXTO if q == "" or not va.is_empty() else K.SUAVE))
		b.pressed.connect(func(): ver_lugar(str(q)))
		if q != "" and not RIU.es_riel(str(q)) and RIU.es_riel(str(l[l.find(q) - 1])):      # los rieles por un lado, las partes por el otro
			var sp := Control.new()
			sp.custom_minimum_size = Vector2(8, 0)
			_lugares.add_child(sp)
		_lugares.add_child(b)

func _refresh_correr(ver: Dictionary) -> void:
	var s := RIU.se_corre(sel, ver, _lugar)
	_correr.visible = s != ""
	if s == "":
		return
	_corre_t.text = "MOVER " + {"mira": "LA MIRA", "mira2": "LA 2.ª MIRA", "laser": "EL LÁSER", "lado": "LA LINTERNA"}[s]
	_corre_d.text = RIU.esta(ver, s)
	for q in [["Adelante", -1], ["Atras", 1]]:
		(_correr.get_node(q[0]) as Button).modulate.a = 1.0 if str(RIE.mover(sel, ver, s, q[1]).no) == "" else 0.45      # en el tope se puede tocar igual: dice por qué

func _refresh_piezas(ver: Dictionary) -> void:
	for c in _piezas.get_children():
		_piezas.remove_child(c)
		c.queue_free()
	var mia := Profile.has_weapon(sel)
	if _lugar == "carg" and mia:                               # los cargadores no son piezas del arma: cada uno es un objeto, con su tamaño (cargadores_ui.gd)
		for q in CUI.tipos(sel):
			var falta: bool = Progression.level() < int(q.nivel)
			var tiene: bool = int(q.tengo) > 0
			_tarjeta("Carg_" + (str(q.tam) if q.tam != "" else "comun"), str(q.id), str(q.nom), str(q.txt), "PUESTO · TENÉS %d" % int(q.tengo) if q.puesto else ("PONER · TENÉS %d" % int(q.tengo) if tiene else ("NIVEL %d" % int(q.nivel) if falta else "%s CR" % _fmt(int(q.precio)))),
				K.VERDE if tiene else (K.ROJO if falta else K.FUERTE), q.puesto, falta and not tiene, func():
				if q.puesto or not tiene:                       # el puesto ya está: tocarlo es comprar otro igual
					if not falta:
						CUI.comprar_tipo(self, str(q.id), func(_n): _refresh())
				elif CUI.poner_tipo(sel, str(q.tam)):
					Sfx.play_ui("nf_pieza", -5.0)
					_refresh())
		return
	var suyas: Array = TIENDA.propias(sel)
	var riel: bool = RIU.es_riel(_lugar)
	var va: Array = RIU.hay(sel, ver, _lugar)
	var en_arma: Array = RIU.hay(sel, TIENDA.piezas(sel), _lugar) if mia else []
	_tarjeta("Fabrica", "", "Riel libre" if riel and _lugar != "arr" else "De fábrica", str(RIE.DICE[_lugar]) if riel else ("Como viene, sin nada agregado." if not _lugar in ["laser", "lado", "abajo", "mira2", "kit", "edicion"] else "Sin nada puesto."),
		("LIBRE" if riel and _lugar != "arr" else "PUESTA") if va.is_empty() else "SACAR TODO" if va.size() > 1 else "GRATIS", K.VERDE, va.is_empty(), false, func(): elegir_pieza(""))
	var l: Array = RIU.para(sel, _lugar)
	var orden := {"mira": 0, "mira2": 1, "abajo": 0, "laser": 1, "lado": 2}
	l.sort_custom(func(a, b): return [0 if a in va else 1, orden.get(str(PZ.ficha(a).s), 0) if riel else 0, 0 if a in suyas else (1 if Profile._stash_have("pz_" + a) > 0 else 2), int(PZ.ficha(a).precio)] < [0 if b in va else 1, orden.get(str(PZ.ficha(b).s), 0) if riel else 0, 0 if b in suyas else (1 if Profile._stash_have("pz_" + b) > 0 else 2), int(PZ.ficha(b).precio)])
	for i in l:
		var f := PZ.ficha(str(i))
		var puesta: bool = i in va
		var no := "" if puesta else str(RIU.poner(sel, ver, str(i), _lugar).no)
		var otro := RIU.en_otro(sel, ver, str(i), _lugar)
		var hay := Profile._stash_have("pz_" + str(i))
		var pide: bool = not TIENDA.se_puede(sel, str(i))
		var t := "%s CR" % _fmt(TIENDA.precio("pz_" + str(i)))
		var c := K.FUERTE
		if str(i) in suyas:
			t = "PUESTA · SACAR" if puesta and i in en_arma else "TUYA"
			c = K.VERDE
		elif hay > 0:
			t = "TENÉS %d SUELTA%s" % [hay, "S" if hay > 1 else ""]
			c = K.VERDE
		elif pide:
			t = "NIVEL %d · %s" % [TIENDA.nivel_pide("pz_" + str(i)), t]
			c = K.ROJO
		if puesta and not i in en_arma:
			t = "ELEGIDA · " + t
		if otro != "" and no == "":
			t = "PASARLA ACÁ"
			c = K.AZUL
		_tarjeta(str(i), "pz_" + str(i), str(f.n), no if no != "" else ("Ahora está %s. Moverla es gratis." % str(RIE.EN[otro]) if otro != "" else str(f.d)), t if no == "" else "ACÁ NO", c if no == "" else K.SUAVE, puesta, no != "", func(): elegir_pieza(str(i)))
	if mia and ver.has("laser") and str(ver.laser) in va:
		var verde := PZ.rayo_verde(sel, str(PZ.ficha(str(ver.laser)).get("rayo", "")) == "verde")
		for c in ["rojo", "verde"]:
			_tarjeta("rayo_" + c, "", "Rayo " + c, "De qué color tira el láser en esta arma.", "EN USO" if (c == "verde") == verde else "GRATIS", Color(0.95, 0.22, 0.16) if c == "rojo" else Color(0.25, 0.9, 0.35), (c == "verde") == verde, false, func():
				Profile.selected["rayo:" + sel] = c
				Profile.save()
				_refresh())

## Una pieza: foto con su rareza, nombre, qué hace y si es tuya o cuánto cuesta.
func _tarjeta(nom: String, ic: String, tit: String, txt: String, pie: String, col: Color, on: bool, no: bool, toca: Callable) -> void:
	var b := BaseButton.new()
	b.name = "Pieza_" + nom
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(186, 168)
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.disabled = no
	b.draw.connect(func():
		var r := Rect2(Vector2.ZERO, b.size)
		K.placa(b, r, Color(K.FUERTE, 0.12) if on else Color(K.PIZARRA, 0.92), K.FUERTE if on else K.LINEA, 2.0 if on else 1.0)
		var f := Rect2(9, 9, r.size.x - 18, 62)
		if ic != "":
			RUI.pinta_objeto(b, f, RUI.muestra(ic), false, false, no)
		elif nom.begins_with("rayo_"):
			K.bloque(b, f, Color(0.05, 0.06, 0.08))
			K.bloque(b, Rect2(f.position.x + 14, f.get_center().y - 1.5, f.size.x - 28, 3), col)
		else:
			var t := K.arma(sel)
			K.bloque(b, f, Color(0.05, 0.06, 0.08))
			if t:
				var k := minf(f.size.x / t.get_width(), f.size.y / t.get_height()) * 0.92
				b.draw_texture_rect(t, Rect2(f.get_center() - t.get_size() * k * 0.5, t.get_size() * k), false)
		K.pinta(b, tit, Vector2(10, 91), 17 if K.letra(700).get_string_size(tit, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x < r.size.x - 18 else 14, K.TEXTO if not no else K.SUAVE, 0, 700, false)
		b.draw_multiline_string(K.letra(500), Vector2(10, 108), txt, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 18, 13, 3, K.SUAVE)
		K.pinta(b, pie, Vector2(10, r.size.y - 9), 16, col, 0, 700, false))
	b.pressed.connect(func():
		Sfx.play_ui("ui_click", -14.0)
		toca.call())
	_piezas.add_child(b)

## Una fila de la lista: foto de costado, nombre, calibre y precio (o si ya es tuya).
func _fila(id: String) -> Button:
	var s: Dictionary = Firearm.all_stats()[id]
	var puesta := _puesta(id)
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 78)
	b.clip_contents = true
	b.add_theme_stylebox_override("normal", K.caja(Color(K.FUERTE, 0.16) if id == sel else Color(K.PIZARRA, 0.85), 2, K.FUERTE if id == sel else K.LINEA, 1))
	b.pressed.connect(func():
		Sfx.play_ui("ui_click", -14.0)
		_select(id))
	var t := TextureRect.new()
	t.texture = K.arma(id)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.anchor_left = 1.0
	t.anchor_right = 1.0
	t.anchor_bottom = 1.0
	t.offset_left = -150
	t.offset_right = -8
	t.offset_top = 6
	t.offset_bottom = -20
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(t)
	var n := K.texto(str(s.name), 18, K.TEXTO, 700)
	n.position = Vector2(12, 7)
	n.size = Vector2(164, 44)
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	n.add_theme_constant_override("line_spacing", -5)
	b.add_child(n)
	var c := K.texto(str(s.get("caliber", "")), 14, K.SUAVE, 500)
	c.position = Vector2(12, 54)
	b.add_child(c)
	var p := K.texto("PUESTA" if puesta else ("TUYA" if Profile.has_weapon(id) else "%s CR" % _fmt(int(s.price))), 16, K.VERDE if Profile.has_weapon(id) else K.FUERTE, 700)
	p.anchor_left = 1.0
	p.anchor_right = 1.0
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.offset_right = -12
	p.offset_top = 53
	b.add_child(p)
	return b

func _bar_row(label: String, value: String, k: float, otra := -1.0) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var l := K.texto(label, 16, MUTED, 500)
	l.custom_minimum_size = Vector2(86, 0)
	h.add_child(l)
	var b := Barra.new()
	b.k = k
	b.otra = otra
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(b)
	var val := K.texto(value, 16, INK, 700)
	val.custom_minimum_size = Vector2(74, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(val)
	return h

## Barra fina del dato; la rayita vertical es el arma que llevás puesta, y lo que se gana o se pierde va en verde o rojo.
class Barra extends Control:
	var k := 0.5
	var otra := -1.0
	func _draw() -> void:
		var y := size.y * 0.5 - 2.0
		draw_rect(Rect2(0, y, size.x, 4), Color(1, 1, 1, 0.13))
		if otra < 0.0:
			draw_rect(Rect2(0, y, size.x * k, 4), INK)
			return
		draw_rect(Rect2(0, y, size.x * minf(k, otra), 4), INK)
		draw_rect(Rect2(size.x * minf(k, otra), y, size.x * absf(k - otra), 4), K.VERDE if k > otra else K.ROJO)
		draw_rect(Rect2(size.x * otra - 1.0, y - 4, 2, 12), Color(1, 1, 1, 0.75))

func _tight(b: Button) -> void:
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := b.get_theme_stylebox(st).duplicate() as StyleBoxFlat
		if sb:
			sb.content_margin_left = 3
			sb.content_margin_right = 3
			b.add_theme_stylebox_override(st, sb)

static func _cls_name(c: String) -> String:
	for x in CLASSES:
		if x[0] == c:
			return str(x[1]).capitalize()
	return c

static func _fmt(n: int) -> String:
	var s := str(n)
	var out := ""
	for i in s.length():
		out += s[i]
		if (s.length() - i - 1) % 3 == 0 and i < s.length() - 1:
			out += "."
	return out

# ------------------------------------------------------------------------------------------------ munición

func _refresh_ammo() -> void:
	var owned := Profile.has_weapon(sel)
	for t in Ammo.TYPE_ORDER:
		var c: Dictionary = _ammo_cols[t]
		var it := Ammo.item(sel, t)
		var m := Ammo.mods(sel, t)
		(c.name as Label).text = str(m.name)
		(c.foto as Control).queue_redraw()
		(c.info as Label).text = "%s CR · %d balas · tenés %d" % [_fmt(int(it.price)), int(it.box), Profile.rounds(sel, t)]
		var buy := c.buy as Button
		buy.text = "COMPRAR"
		buy.disabled = not Profile.can_buy_ammo(sel, t)
		if rapida:                                    # la bolsa de las partidas rápidas es otra cuenta
			var pq: Array = DOT.paquete_bala(sel, t)
			buy.visible = t != "std"
			buy.disabled = not owned or Profile.credits < int(pq[1])
			(c.info as Label).text = "no se acaba" if t == "std" else "%s CR · %d balas · tenés %d" % [_fmt(int(pq[1])), int(pq[0]), DOT.hay(DOT.id_bala(sel, t))]
		buy.tooltip_text = str(m.text)
		var use := c.use as Button
		var chosen: bool = (DOT.bala(sel, false) if rapida else Profile.ammo_type(sel)) == t
		use.text = "EN USO" if chosen else "USAR"
		use.disabled = chosen or not owned or (rapida and t != "std" and DOT.hay(DOT.id_bala(sel, t)) < 1)
		(c.name as Label).tooltip_text = str(m.text)
