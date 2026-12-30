class_name Market
extends Control
## TIENDA. Dos mostradores que no se mezclan (dueño 25/12/2026), cada uno con su color, y una pestaña de créditos en los dos:
##   EXTRACCIÓN (ámbar): va al alijo. OFERTAS · BALAS por nivel · PIEZAS · PROTECCIÓN (y reparar) · MOCHILAS, cinturones y lugar · CURACIÓN · GRANADAS · TRUEQUE · VENDER.
##   PARTIDAS RÁPIDAS (azul): va a la bolsa de las rápidas. DESTACADO (kits) · JERINGAS · GRANADAS · BALAS especiales de tus armas · PROTECCIÓN y PIEZAS (las mismas: sirven en los dos).
##   CRÉDITOS: con dinero real, PREPARADO y sin cobro; hoy se juntan jugando.
## A la izquierda los rubros, al medio lo que hay y a la derecha lo elegido con su botón. Los precios y las cuentas: systems/inventory/tienda.gd y systems/modes/dotacion.gd.

signal closed
signal armeria

const K := preload("res://systems/ui/kit_ui.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
const REJ := preload("res://systems/inventory/rejilla.gd")
const RUI := preload("res://systems/ui/rejilla_ui.gd")
const COMPRAR := preload("res://systems/ui/comprar_ui.gd")
const TIENDA := preload("res://systems/inventory/tienda.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const CARG := preload("res://systems/inventory/cargadores.gd")
const CDIB := preload("res://systems/ui/cargador_dib.gd")
const FICHA := preload("res://systems/ui/ficha_objeto.gd")
const DOT := preload("res://systems/modes/dotacion.gd")
const RAPIDAS := [["kits", "DESTACADO", "chispa"], ["jeringas", "JERINGAS", "jeringa"], ["r_granadas", "GRANADAS", "granada"], ["r_balas", "BALAS", "municion"],
	["proteccion", "PROTECCIÓN", "escudo"], ["piezas", "PIEZAS", "mira"], ["creditos", "CRÉDITOS", "moneda"]]
const RUBROS := [["ofertas", "OFERTAS", "chispa"], ["balas", "BALAS", "municion"], ["piezas", "PIEZAS", "mira"], ["proteccion", "PROTECCIÓN", "escudo"], ["bolsos", "MOCHILAS", "mochila"],
	["curacion", "CURACIÓN", "curar"], ["granadas", "GRANADAS", "granada"], ["trueque", "TRUEQUE", "cambiar"], ["vender", "VENDER", "bajar"], ["creditos", "CRÉDITOS", "moneda"]]
const ORO := Color(1.0, 0.72, 0.28)

static var last_tab := {"extraccion": "ofertas", "rapidas": "kits"}
static var ult_mundo := "rapidas"
var mundo := ""                         ## extraccion | rapidas
var _rubros: VBoxContainer
var _mundos := {}
var _tab := ""
var _lugar := ""
static var _parte := ""                    ## PROTECCIÓN y MOCHILAS: qué parte del cuerpo se mira                        ## filtro de piezas
var _sel := ""
var _credits: Label
var _level: Label
var _tabs := {}
var _scroll: SafeScroll
var _grid: GridContainer
var _filtro: HBoxContainer
var _foto: Control
var _pide: VBoxContainer
var _ficha
var _dirty := false
var _items := []

# ------------------------------------------------------------------------------------------------ un artículo

class Casilla extends Control:
	signal tocada
	var q := {}
	var act := false
	var _p := Vector2.ZERO
	func _init(d: Dictionary) -> void:
		q = d
		custom_minimum_size = Vector2(158, 140)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_PASS
	static var _halo: GradientTexture2D
	static func halo() -> GradientTexture2D:
		if _halo == null:
			var g := Gradient.new()
			g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
			g.colors = PackedColorArray([Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.26), Color(1, 1, 1, 0.0)])
			_halo = GradientTexture2D.new()
			_halo.gradient = g
			_halo.fill = GradientTexture2D.FILL_RADIAL
			_halo.fill_from = Vector2(0.5, 0.5)
			_halo.fill_to = Vector2(1.0, 0.5)
			_halo.width = 128
			_halo.height = 128
		return _halo
	func _fondo(r: Rect2, c: Color) -> void:
		draw_colored_polygon(K.contorno(r, K.CORTE, true, r.end.y > size.y - 2.0), Color(0.045, 0.058, 0.076))
		draw_texture_rect(halo(), Rect2(r.position.x, r.position.y + 2, r.size.x, r.size.y * 0.98), false, Color(c, 0.80 if act else 0.55))
	func _cosa(id: String, centro: Vector2, cabe: Vector2, a := 1.0, gira := 0.0) -> void:
		if CARG.es(id):
			CDIB.pinta(self, Rect2(centro - cabe * 0.5, cabe), id, CARG.cabe(id), a)
			return
		var t: Texture2D = RUI.icono(id)
		if t == null:
			return
		var k := minf(cabe.x / t.get_width(), cabe.y / t.get_height())
		draw_set_transform(centro, gira, Vector2(k, k))
		draw_texture(t, -t.get_size() * 0.5 + Vector2(3, 5) / k, Color(0, 0, 0, 0.35 * a))
		draw_texture(t, -t.get_size() * 0.5, Color(1, 1, 1, a))
		draw_set_transform(Vector2.ZERO)
	func _plata(p: Vector2, t: String, c: Color, tam := 18) -> void:
		var x := p.x
		if q.get("cr", null) != null and not t.begins_with("AL ") and t != "":
			K.pinta_icono(self, "moneda", Vector2(x + tam * 0.45, p.y - tam * 0.34), tam, c)
			x += tam + 4.0
		K.pinta(self, t, Vector2(x, p.y), tam, c, 0, 800, false)
	func _cinta() -> void:
		if str(q.get("marca", "")) != "":
			var w: float = K.letra(700).get_string_size(str(q.marca), HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 14
			var c: Color = q.get("marca_col", K.ROJO)
			draw_colored_polygon(PackedVector2Array([Vector2(size.x - w - 8, 0), Vector2(size.x, 0), Vector2(size.x, 22), Vector2(size.x - w, 22)]), c)
			K.pinta(self, str(q.marca), Vector2(size.x - 6, 16), 14, K.NOCHE, 2, 700, false)
	func _corta(t: String, tam: int, cabe: float, peso := 600) -> String:
		var f := K.letra(peso)
		while t.length() > 4 and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > cabe:
			t = t.substr(0, t.length() - 2).strip_edges() + "…"
		return t
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var no: bool = q.get("cerrado", false)
		var niv: Color = RUI.COL[RUI.nivel_e(q.e)]
		_fondo(Rect2(0, 0, size.x, size.y - 48), Color(niv, 1.0) if not no else Color(0.3, 0.33, 0.37))
		var v := RUI.vida(q.e)
		var es_carg: bool = CARG.es(str(q.e.id))
		if es_carg:                                              # los cargadores se dibujan, no tienen foto
			CDIB.pinta(self, Rect2(size.x * 0.5 - 40, 6, 80, size.y - 62), str(q.e.id), int(q.e.n), 0.72 if no else 1.0)
		var t: Texture2D = RUI.icono_e(q.e) if not es_carg else null
		if t:
			var cabe := Vector2(size.x - 26, size.y - 48 - 18)
			var k := minf(cabe.x / t.get_width(), cabe.y / t.get_height())
			var o := Rect2(Vector2(size.x * 0.5, (size.y - 48) * 0.5) - t.get_size() * k * 0.5, t.get_size() * k)
			draw_texture_rect(t, Rect2(o.position + Vector2(3, 5), o.size), false, Color(0, 0, 0, 0.35))
			draw_texture_rect(t, o, false, Color(1, 1, 1, 0.72 if no else 1.0))          # cerrado también se ve qué es: lo dice el candado
		if v >= 0.0 and v < 0.999:
			draw_rect(Rect2(8, size.y - 56, size.x - 16, 4), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(8, size.y - 56, (size.x - 16) * v, 4), K.VERDE.lerp(K.ROJO, 1.0 - clampf(v * 1.6, 0.0, 1.0)))
		draw_colored_polygon(K.contorno(Rect2(0, size.y - 48, size.x, 48), K.CORTE, false, true), Color(0.055, 0.07, 0.092))
		draw_rect(Rect2(0, size.y - 48, size.x, 2), Color(niv, 0.35 if no else 0.95))
		if int(q.e.get("n", 1)) > 1 or es_carg:
			K.pinta(self, ("×%d" % int(q.e.n)) if not es_carg else CARG.dice(str(q.e.id), int(q.e.n)), Vector2(size.x - 8, size.y - 58), 16, K.TEXTO, 2, 700)
		K.pinta(self, _corta(str(q.nom), 15, size.x - 14), Vector2(8, size.y - 29), 15, K.SUAVE if no else K.TEXTO, 0, 600, false)
		if no:
			K.pinta_icono(self, "candado", Vector2(16, size.y - 14), 15, K.SUAVE)
			K.pinta(self, "NIVEL %d" % int(q.nivel), Vector2(28, size.y - 9), 15, K.SUAVE, 0, 600, false)
		else:
			_plata(Vector2(8, size.y - 9), str(q.precio), q.get("col", K.FUERTE))
		if int(q.get("hay", 0)) > 0:
			K.pinta(self, "tenés %d" % int(q.hay), Vector2(size.x - 7, size.y - 9), 14, K.SUAVE, 2, 600, false)
		_cinta()
		K.placa(self, r, Color(0, 0, 0, 0), K.FUERTE if act else Color(K.LINEA, 0.2), 2.0 if act else 1.0)
	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_p = ev.global_position
			elif ev.global_position.distance_to(_p) < 14.0:
				Sfx.play_ui("ui_click", -14.0)
				tocada.emit()

## Un kit o un paquete de créditos: grande, con todo lo que trae a la vista.
class Vitrina extends Casilla:
	func _init(d: Dictionary) -> void:
		super(d)
		custom_minimum_size = Vector2(300, 214)
	func _draw() -> void:
		var c: Color = q.get("color", K.AZUL)
		_fondo(Rect2(0, 0, size.x, size.y - 78), c)
		K.barra(self, size.y, c, 5.0)
		var l: Array = q.arte
		var n := mini(l.size(), 4)
		for i in range(n - 1, -1, -1):                          # la primera, adelante y más grande
			var x: float = size.x * (0.5 + [0.0, -0.27, 0.27, 0.0][i]) if n > 1 else size.x * 0.5
			var y: float = (size.y - 78) * [0.54, 0.50, 0.50, 0.24][i]
			var g: float = (size.y - 78) * (0.86 if i == 0 else 0.62)
			_cosa(str(l[i]), Vector2(x, y), Vector2(g * 1.35, g), 1.0, [0.0, -0.16, 0.16, 0.0][i])
		draw_colored_polygon(K.contorno(Rect2(0, size.y - 78, size.x, 78), K.CORTE, false, true), Color(0.055, 0.07, 0.092))
		draw_rect(Rect2(5, size.y - 78, size.x - 5, 2), Color(c, 0.9))
		K.pinta(self, str(q.nom), Vector2(17, size.y - 54), 21, K.TEXTO, 0, 800, false)
		K.pinta(self, _corta(str(q.trae), 14, size.x - 30, 500), Vector2(17, size.y - 35), 14, K.SUAVE, 0, 500, false)
		_plata(Vector2(17, size.y - 11), str(q.precio), q.get("col", K.FUERTE), 21)
		if str(q.get("antes", "")) != "":
			var w := K.pinta(self, str(q.antes), Vector2(size.x - 14, size.y - 12), 16, K.SUAVE, 2, 600, false)
			draw_line(Vector2(size.x - 14 - w, size.y - 17), Vector2(size.x - 14, size.y - 17), K.ROJO, 1.5)
		_cinta()
		K.placa(self, Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0), K.FUERTE if act else Color(c, 0.35), 2.0 if act else 1.0)

# ------------------------------------------------------------------------------------------------ armado

func _ready() -> void:
	REJ.al_dia()
	theme = UiTheme.make()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	K.fondo(self, "mer_galeria_3", 0.26)
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 20)
	root.add_theme_constant_override("separation", 10)
	add_child(root)
	var top := K.cabeza("TIENDA", func(): closed.emit())
	root.add_child(top)
	_credits = top.get_node("Creditos")
	_level = K.texto("", 17, K.SUAVE, 600)
	top.add_child(_level)
	top.move_child(_level, 2)
	if mundo == "":
		mundo = ult_mundo
	top.get_child(1).size_flags_horizontal = Control.SIZE_FILL
	for q in [["extraccion", "EXTRACCIÓN", "volar", K.FUERTE], ["rapidas", "PARTIDAS RÁPIDAS", "duelo", K.AZUL]]:
		var b := K.boton(q[1], q[2], Vector2(0, 48), "", 19)
		b.pressed.connect(func(): _cambiar_mundo(q[0]))
		top.add_child(b)
		top.move_child(b, 2 + _mundos.size())
		_mundos[q[0]] = [b, q[3]]
	_level.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_level.clip_text = true
	var h := HBoxContainer.new()
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.add_theme_constant_override("separation", 12)
	root.add_child(h)
	var l := VBoxContainer.new()
	l.add_theme_constant_override("separation", 5)
	h.add_child(l)
	_rubros = l
	var m := VBoxContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override("separation", 8)
	h.add_child(m)
	_filtro = HBoxContainer.new()
	_filtro.add_theme_constant_override("separation", 4)
	m.add_child(_filtro)
	_scroll = SafeScroll.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	_scroll.add_child(_grid)
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(336, 0)
	p.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.88), 2, K.LINEA, 1, 14, 12))
	h.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	_foto = Control.new()
	_foto.custom_minimum_size = Vector2(300, 170)
	_foto.draw.connect(func():
		var q = _elegido()
		if q != null:
			RUI.pinta_objeto(_foto, Rect2(Vector2.ZERO, _foto.size), q.e, false, false))
	v.add_child(_foto)
	_pide = VBoxContainer.new()
	_pide.add_theme_constant_override("separation", 4)
	_ficha = FICHA.new(300.0)
	_ficha.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_ficha)
	v.add_child(_pide)
	v.move_child(_pide, 1)
	Profile.changed.connect(func(): _dirty = true)
	resized.connect(func(): _dirty = true)
	_cambiar_mundo(mundo)

## El mostrador: sus rubros, su color y a dónde va lo que comprás.
func _cambiar_mundo(q: String, tab := "") -> void:
	mundo = q
	ult_mundo = q
	for c in _rubros.get_children():
		c.queue_free()
	_tabs.clear()
	for t in _de_mundo():
		var b := K.boton(t[1], t[2], Vector2(176, 50), "", 18)
		b.pressed.connect(func(): _show(t[0]))
		_rubros.add_child(b)
		_tabs[t[0]] = b
	var arm := K.boton("ARMAS", "fusil", Vector2(176, 50), "", 18)          # las armas se ven en la Armería, en la mano del operador
	arm.pressed.connect(func(): armeria.emit())
	_rubros.add_child(arm)
	for m in _mundos:
		var on: bool = m == q
		var col: Color = _mundos[m][1]
		var b: Button = _mundos[m][0]
		for e in ["normal", "hover"]:
			b.add_theme_stylebox_override(e, K.caja(col if on else Color(K.PIZARRA, 0.92), 2, Color(col, 0.6), 0 if on else 1))
		for c in ["font_color", "icon_normal_color", "font_hover_color", "icon_hover_color"]:
			b.add_theme_color_override(c, K.NOCHE if on else col)
	if tab == "":
		tab = str(last_tab[q])
	_show(tab if _tabs.has(tab) else str(_de_mundo()[0][0]))
func _de_mundo() -> Array:
	return RAPIDAS if mundo == "rapidas" else RUBROS

func _process(_d: float) -> void:
	if _dirty:
		_dirty = false
		_show(_tab, true)

func _elegido() -> Variant:
	for q in _items:
		if q.k == _sel:
			return q
	return null

func _show(tab: String, sigue := false) -> void:
	var sc := _scroll.scroll_vertical if sigue else 0
	if tab != _tab:
		_sel = ""
	_tab = tab
	last_tab[mundo] = tab
	for id in _tabs:
		var b: Button = _tabs[id]
		var colm: Color = _mundos[mundo][1]
		b.add_theme_stylebox_override("normal", K.caja(colm if id == tab else Color(K.PIZARRA, 0.92), 2, K.LINEA, 0 if id == tab else 1))
		for c in ["font_color", "icon_normal_color", "font_hover_color", "icon_hover_color"]:
			b.add_theme_color_override(c, K.NOCHE if id == tab else (ORO if id == "creditos" else K.TEXTO))
	for c in _grid.get_children() + _filtro.get_children():
		c.queue_free()
	var ancho := size.x - 40.0 - 176.0 - 336.0 - 24.0
	var grandes := tab in ["kits", "creditos"]
	_grid.columns = clampi(int(ancho / (308.0 if grandes else 166.0)), 1 if grandes else 2, 7)
	_level.text = ("va a la bolsa de las rápidas" if tab in ["kits", "jeringas", "r_granadas", "r_balas"] else ("sirve en los dos modos" if tab in ["proteccion", "piezas"] else ("ofertas nuevas en %s" % Progression.time_left_text()
		if tab == "ofertas" else ("" if tab == "creditos" else "va al alijo")))) + "   ·   NIVEL %d   " % Progression.level()
	_credits.text = "%s CR" % Armory._fmt(Profile.credits)
	_filtro.visible = tab in ["piezas", "proteccion", "bolsos"]
	if tab in ["proteccion", "bolsos"]:
		var ops := [["", "TODO"], ["helmet", "CASCOS"], ["vest", "CHALECOS"], ["cuello", "CUELLO"], ["ingle", "CUBRE INGLE"], ["ojos", "LENTES"], ["oidos", "OÍDOS"], ["cara", "CARA"], ["noche", "NOCHE"], ["guilli", "GUILLI"]] if tab == "proteccion" else [["", "TODO"], ["pack", "MOCHILAS"], ["belt", "CINTURONES"], ["bolsa", "BOLSAS"]]
		if not ops.any(func(q): return q[0] == _parte):
			_parte = ""
		for q in ops:
			var b := K.boton(q[1], "", Vector2(0, 40), "fuerte" if q[0] == _parte else "", 15)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.pressed.connect(func():
				_parte = q[0]
				_show(tab))
			_filtro.add_child(b)
	if tab == "piezas":
		for q in [["", "TODAS"]] + PZ.LUGARES.filter(func(l): return l != "edicion").map(func(l): return [l, {"mira2": "2.ª MIRA", "abajo": "AGARRE", "lado": "LUZ", "carg": "CARGAD.", "kit": "CONVERS."}.get(l, PZ.nombre_lugar(l))]):
			var b := K.boton(q[1], "", Vector2(0, 40), "fuerte" if q[0] == _lugar else "", 15)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.pressed.connect(func():
				_lugar = q[0]
				_show("piezas"))
			_filtro.add_child(b)
	_items = _lista(tab)
	if _elegido() == null:
		_sel = str(_items[0].k) if not _items.is_empty() else ""
	for q in _items:
		var c = Vitrina.new(q) if q.has("arte") else Casilla.new(q)
		c.act = q.k == _sel
		c.tocada.connect(func():
			_sel = q.k
			for x in _grid.get_children():
				x.act = x.q.k == _sel
				x.queue_redraw()
			_detalle())
		_grid.add_child(c)
	if _items.is_empty():
		var l := K.texto("No hay nada para vender: lo que llevás puesto se saca antes en PREPARAR EQUIPO.", 18, K.SUAVE, 500)
		_grid.columns = 1
		_grid.add_child(l)
	_detalle()
	await get_tree().process_frame
	_scroll.scroll_vertical = sc

# ------------------------------------------------------------------------------------------------ qué hay en cada rubro
# {k: clave, e: entrada para dibujar, nom, precio (texto), col, hay, marca, cerrado, nivel, que: compra | paquete | reparar | trueque | vender | alijo | caja | premium, …}

func _compra(id: String) -> Dictionary:
	var pr := TIENDA.precio(id)
	var off := Progression.deal_off(id.trim_prefix("eq_"))
	var q := {"k": id, "que": "compra", "id": id, "e": RUI.muestra(id, TIENDA.caja_de(id)), "nom": RUI.nombre(id), "precio": Armory._fmt(pr), "hay": _tengo(id),
		"nivel": TIENDA.nivel_pide(id), "cr": pr}
	q["cerrado"] = Progression.level() < int(q.nivel)
	q["col"] = K.FUERTE if Profile.credits >= pr else K.ROJO
	if off > 0:
		q["marca"] = "−%d %%" % off
	return q
static func _tengo(id: String) -> int:
	if id.begins_with("eq_"):
		return Profile.gear.filter(func(g): return "eq_" + str(g.id) == id).size()
	if CARG.es(id):
		return TIENDA.MC.tengo_id(id)
	return Profile._stash_have(id)

func _lista(tab: String) -> Array:
	var o := []
	match tab:
		"ofertas":
			for d in Progression.deals():
				if str(d.t) == "gear" and int(Gear.def(str(d.id)).price) <= 0:
					continue                                      # lo de entrada no se vende
				o.append(_compra(("eq_" if str(d.t) == "gear" else "") + str(d.id)))
			for b in Progression.bundles():
				var pr := Progression.bundle_price(b)
				o.append({"k": "paq:" + str(b.id), "que": "paquete", "b": b, "e": {"t": "supply", "id": str(b.items.keys()[0]), "n": 1}, "nom": str(b.name), "precio": Armory._fmt(pr), "cr": pr,
					"col": K.FUERTE if Profile.credits >= pr else K.ROJO, "marca": "−%d %%" % int(b.off), "marca_col": K.VERDE})
		"balas":
			var cal := []
			for w in [Profile.equipped.get("primary", ""), Profile.equipped.get("secondary", "")] + Profile.owned:      # primero las de lo que llevás
				if Firearm.all_stats().has(str(w)):
					var c := Ammo.item_id(str(w), "std").trim_suffix("_std")
					if not c in cal:
						cal.append(c)
			for c in cal:
				for t in ["hp", "std", "fl", "tr", "in", "ap"]:
					if Ammo.data().items.has("%s_%s" % [c, t]):
						o.append(_compra("ammo:%s_%s" % [c, t]))
		"piezas":
			var l := PZ.ids().filter(func(i): return str(PZ.ficha(i).s) != "carg" and (_lugar == "" or str(PZ.ficha(i).s) == _lugar))
			l.sort_custom(func(x, y): return [PZ.LUGARES.find(str(PZ.ficha(x).s)), int(PZ.ficha(x).precio)] < [PZ.LUGARES.find(str(PZ.ficha(y).s)), int(PZ.ficha(y).precio)])
			for i in l:
				o.append(_compra("pz_" + i))
			if _lugar in ["", "carg"]:                            # los cargadores de tus armas, cada tamaño; lo que llevás, primero
				var ya := {}
				for w in [Profile.equipped.get("primary", ""), Profile.equipped.get("secondary", "")] + Profile.owned:
					if Firearm.all_stats().has(str(w)):
						for t in CARG.tamanos(str(w)):
							var cid: String = CARG.id_de(str(w), "std", t)
							if not ya.has(cid):
								ya[cid] = true
								o.append(_compra(cid))
		"proteccion", "bolsos":
			if _parte != "":
				pass
			elif tab == "proteccion":
				for q in TIENDA.gastados():
					o.append({"k": "rep:%s:%s" % [q.donde, q.p.id], "que": "reparar", "p": q.p, "e": {"t": "gear", "id": str(q.p.id), "dur": float(q.p.dur), "col": str(q.p.get("col", "")), "n": 1}, "nom": str(Gear.def(str(q.p.id)).name), "cr": q.cr,
						"precio": Armory._fmt(q.cr), "col": K.FUERTE if Profile.credits >= q.cr else K.ROJO, "marca": "REPARAR", "marca_col": K.ROJO, "puesto": q.donde == "puesto"})
				o.append(_compra("placa_rep"))
			else:
				var pa: int = REJ.precio_ampliar()
				var lleno: bool = Profile.stash_cap >= REJ.ALIJO_MAX
				o.append({"k": "alijo", "que": "alijo", "e": {"t": "gear", "id": "pack_4", "n": 1}, "nom": "Alijo +%d casillas" % REJ.AMPLIAR_N, "precio": "AL MÁXIMO" if lleno else Armory._fmt(pa), "cr": pa, "lleno": lleno,
					"col": K.FUERTE if Profile.credits >= pa else K.ROJO, "marca": "LUGAR", "marca_col": K.AZUL})
				var c := int(Profile.selected.get("caja", 0))
				if c < REJ.CAJA_PRECIO.size() - 1:
					var pc: int = REJ.CAJA_PRECIO[c + 1]
					o.append({"k": "caja", "que": "caja", "e": {"t": "supply", "id": "caja_seg", "n": 1}, "nom": "Caja de seguridad %s" % ["", "3×2", "3×3"][c + 1], "precio": Armory._fmt(pc), "cr": pc,
						"col": K.FUERTE if Profile.credits >= pc else K.ROJO, "marca": "NO SE PIERDE", "marca_col": K.VERDE})
			for kind in (["helmet", "vest", "cuello", "ingle", "oidos", "ojos", "noche", "cara", "guilli"] if tab == "proteccion" else ["pack", "belt", "bolsa"]):
				if _parte != "" and kind != _parte:
					continue
				for id in EQUIPO.en_venta(kind):
					o.append(_compra("eq_" + str(id)))
		"curacion":
			for id in ["bandage", "torniquete", "medkit", "analgesico", "inj_life", "inj_adrenaline", "inj_stamina", "surgical_kit", "placa_rep"] + TIENDA.nuevos():
				o.append(_compra(id))
		"granadas":
			for e in Profile.SHOP:
				if str(e[1]) == "Granadas":
					o.append(_compra(str(e[0])))
		"trueque":
			var l := TIENDA.trueques()
			for i in l.size():
				var t: Dictionary = l[i]
				var d := str(t.da)
				if d == "caja" and int(Profile.selected.get("caja", 0)) != int(t.n) - 1:
					continue
				var si: bool = TIENDA.puede_trueque(t)
				o.append({"k": "tr:%d" % i, "que": "trueque", "tr": t, "e": {"t": "supply", "id": "caja_seg" if d == "caja" else d, "n": 1 if d == "caja" else (CARG.cabe(d) if CARG.fisico(d) else int(t.n)), "cat": true}, "nom": "Caja de seguridad más grande" if d == "caja" else ("%d × " % int(t.n) if CARG.es(d) else "") + RUI.nombre(d),
					"precio": "LISTO" if si else "FALTAN COSAS", "col": K.VERDE if si else K.SUAVE, "si": si})
			o.sort_custom(func(x, y): return int(x.si) > int(y.si))
		"vender":
			for e in REJ.del_alijo():
				var v: int = TIENDA.vale(e)
				if v > 0:
					o.append({"k": "v:" + RUI.clave(e) + ":%d" % o.size(), "que": "vender", "e": e, "nom": FICHA.datos(e)[0], "precio": "+" + Armory._fmt(v), "col": K.VERDE, "cr": v})
		"kits":
			for k in DOT.reglas().kits:
				var kt := DOT.kit(k)
				var ids: Array = kt[0].keys()
				o.append({"k": "kit:" + str(k.id), "que": "bolsa", "cosas": kt[0], "cr": kt[1], "arte": ids, "e": {"t": "supply", "id": str(ids[0]), "n": 1}, "nom": str(k.name), "trae": _trae(kt[0]), "desc": str(k.desc),
					"precio": Armory._fmt(kt[1]), "antes": Armory._fmt(kt[2]), "col": K.FUERTE if Profile.credits >= int(kt[1]) else K.ROJO, "marca": "−%d %%" % int(k.off), "marca_col": K.VERDE,
					"color": {"cura": K.VERDE, "asalto": K.ROJO, "cerco": Color(0.75, 0.80, 0.86), "perfora": Color(0.62, 0.42, 0.95), "arsenal": ORO}.get(str(k.id), K.AZUL)})
		"jeringas", "r_granadas":
			for id in (["inj_life"] if tab == "jeringas" else ["g_frag", "g_smoke", "g_stun", "g_incendiary"]):
				var base: float = float(DOT.reglas().paquetes[id][0][1]) / float(DOT.reglas().paquetes[id][0][0])
				for p in DOT.reglas().paquetes[id]:
					var off := roundi(100.0 * (1.0 - float(p[1]) / (base * float(p[0]))))
					o.append({"k": "%s:%d" % [id, int(p[0])], "que": "bolsa", "cosas": {id: int(p[0])}, "cr": int(p[1]), "e": {"t": "supply", "id": id, "n": int(p[0])}, "nom": "%d %s" % [int(p[0]), RUI.nombre(id).to_lower()],
						"precio": Armory._fmt(int(p[1])), "hay": DOT.hay(id), "col": K.FUERTE if Profile.credits >= int(p[1]) else K.ROJO, "marca": "−%d %%" % off if off > 0 else "", "marca_col": K.VERDE})
		"r_balas":
			for w in [DOT.arma("primary"), DOT.arma("secondary")]:
				for t in ["hp", "fl", "tr", "in", "ap"]:
					if Ammo.data().items.has(Ammo.item_id(w, t)):
						var id2 := DOT.id_bala(w, t)
						var p2 := DOT.paquete_bala(w, t)
						o.append({"k": id2, "que": "bolsa", "cosas": {id2: int(p2[0])}, "cr": int(p2[1]), "arma": w, "e": {"t": "supply", "id": id2, "n": int(p2[0])}, "nom": "%s · %s" % [PZ.nombre_bala(w, t), str(Firearm.all_stats()[w].name)],
							"precio": Armory._fmt(int(p2[1])), "hay": DOT.hay(id2), "col": K.FUERTE if Profile.credits >= int(p2[1]) else K.ROJO})
		"creditos":
			var i := 0
			for p in Progression.cfg("creditos").packs:
				o.append({"k": str(p.id), "que": "creditos", "p": p, "arte": [["cash"], ["cash", "coins"], ["oro_monedas", "cash"], ["oro_monedas", "cash", "coins"], ["oro_lingote", "oro_monedas", "oro_monedas", "cash"]][i],
					"e": {"t": "supply", "id": "cash", "n": 1}, "nom": "%s CRÉDITOS" % Armory._fmt(int(p.cr)), "trae": "%d %% más por tu plata" % int(p.mas) if p.has("mas") else "Para empezar", "precio": str(p.price),
					"col": ORO, "color": ORO, "marca": str(p.get("marca", "")), "marca_col": ORO})
				i += 1
	return o

# ------------------------------------------------------------------------------------------------ lo elegido

func _detalle() -> void:
	_foto.queue_redraw()
	for c in _pide.get_children():
		c.queue_free()
	var q = _elegido()
	if q == null:
		_ficha.mostrar({}, [])
		return
	var e: Dictionary = q.e.duplicate()
	var a := []
	var plata: bool = Profile.credits >= int(q.get("cr", 0))
	var falta := "FALTAN %s CR" % Armory._fmt(int(q.get("cr", 0)) - Profile.credits)
	match str(q.que):
		"compra":
			var id := str(q.id)
			var tx := "COMPRAR · %s CR" % Armory._fmt(q.cr)
			if TIENDA.caja_de(id) > 1:
				tx = "COMPRAR %d · %s CR" % [TIENDA.caja_de(id), Armory._fmt(q.cr)]
			var lugar: bool = TIENDA.entra(id)
			if q.cerrado:
				tx = "SE VENDE DESDE EL NIVEL %d" % int(q.nivel)
			elif not plata:
				tx = falta
			elif not lugar:
				tx = "EL ALIJO ESTÁ LLENO"
			var si: bool = plata and lugar and not q.cerrado
			a.append([tx, "tienda" if si else "candado", func(): COMPRAR.de_tienda(self, id, func(n): _hacer(true, "Comprado: %s." % q.nom + (" · %d" % (n * TIENDA.caja_de(id)) if n * TIENDA.caja_de(id) > 1 else "")), str(q.nom)), si, si])
			if id.begins_with("pz_") and plata and not q.cerrado:              # cada pieza queda en el arma donde se pone
				for s in ["primary", "secondary"]:
					var w := str(Profile.equipped.get(s, ""))
					if w != "" and str(TIENDA.RI.natural(w, TIENDA.piezas(w), id.substr(3)).no) == "" and not id.substr(3) in TIENDA.propias(w):
						a.append(["COMPRAR Y PONER EN %s" % str(Firearm.all_stats()[w].name).to_upper(), "ajustes", func(): _carta(q, "Queda puesta en tu %s." % str(Firearm.all_stats()[w].name), func(_n): return TIENDA.comprar_para(w, id.substr(3)), "Puesta en tu %s." % str(Firearm.all_stats()[w].name)), false, true])
			if id.begins_with("ammo:"):
				var l := Profile.owned.filter(func(w): return Ammo.item_id(str(w), "std").trim_suffix("_std") == id.substr(5, id.length() - 5 - id.get_slice("_", id.get_slice_count("_") - 1).length() - 1))
				_pide.add_child(_nota("Para tu " + ", ".join(l.map(func(w): return str(Firearm.all_stats()[w].name)).slice(0, 3))))
			elif CARG.es(id):
				_pide.add_child(_nota("Va en tu %s. Viene vacío: lo llenás con las balas que quieras tocando el arma en PREPARAR EQUIPO." % ", ".join(Profile.owned.filter(func(w): return Firearm.all_stats().has(str(w)) and CARG.va_con(id, str(w))).map(func(w): return str(Firearm.all_stats()[w].name)).slice(0, 4))))
			elif id.begins_with("pz_"):
				var l2 := Profile.owned.filter(func(w): return PZ.le_va(str(w), id.substr(3)))
				_pide.add_child(_nota("Queda en el arma donde la pongas. Va en tu " + ", ".join(l2.map(func(w): return str(Firearm.all_stats()[w].name)).slice(0, 4)) if not l2.is_empty() else "Ninguna de tus armas la admite."))
		"paquete":
			var sum := 0
			for id in q.b.items:
				sum += TIENDA.precio(str(id)) * int(q.b.items[id])
				_pide.add_child(_renglon(str(id), "×%d" % int(q.b.items[id]), K.TEXTO))
			e["txt"] = ["Paquete %s" % str(q.b.name), "suelto cuesta %s CR" % Armory._fmt(sum), str(q.b.desc)]
			a.append(["COMPRAR · %s CR" % Armory._fmt(q.cr) if plata else falta, "tienda", func(): _carta(q, str(q.b.desc), func(c): return range(c).all(func(_i): return TIENDA.comprar_paquete(q.b)), "Paquete en el alijo.", "COMPRAR", 99), true, plata])
		"reparar":
			e["txt"] = ["Reparar " + str(q.nom), "aguanta %d de %d%s" % [int(q.p.dur), int(Gear.def(str(q.p.id)).dur), " · LO TENÉS PUESTO" if q.puesto else ""], "Gastado frena menos; roto no frena nada. Queda como nuevo."]
			a.append(["REPARAR · %s CR" % Armory._fmt(q.cr) if plata else falta, "ajustes", func(): COMPRAR.de_reparar(self, q.p, func(): _hacer(true, "Como nuevo.")), true, plata])
		"alijo":
			e["txt"] = ["Alijo más grande", "hoy %d casillas · %d libres" % [Profile.stash_cap, REJ.alijo_libre()], "Más lugar para armas, equipo y lo que traigas de la torre."]
			a.append(["AL MÁXIMO" if q.lleno else ("AMPLIAR · %s CR" % Armory._fmt(q.cr) if plata else falta), "caja", func(): _carta(q, "Más lugar para armas, equipo y lo que traigas de la torre.", func(_n): return REJ.ampliar(), "Alijo más grande.", "AMPLIAR"), true, plata and not q.lleno])
		"caja":
			e["txt"] = [str(q.nom), "", "Lo que va adentro no se pierde aunque te bajen. También se consigue por trueque."]
			a.append(["COMPRAR · %s CR" % Armory._fmt(q.cr) if plata else falta, "caja", func(): _carta(q, "Lo que va adentro no se pierde aunque te bajen.", func(_n): return TIENDA.agrandar_caja(), "Caja de seguridad más grande."), true, plata])
		"trueque":
			for id in q.tr.pide:
				var hay := Profile._stash_have(str(id))
				_pide.add_child(_renglon(str(id), "%d / %d" % [hay, int(q.tr.pide[id])], K.VERDE if hay >= int(q.tr.pide[id]) else K.ROJO))
			if str(q.tr.da) == "caja":
				e["txt"] = [str(q.nom), "", "Lo que va adentro no se pierde aunque te bajen."]
			a.append(["CAMBIAR" if q.si else "TE FALTAN COSAS", "cambiar", func(): _hacer(TIENDA.trocar(q.tr), "Hecho el cambio: %s." % q.nom), true, q.si])
		"vender":
			a.append(["VENDER · +%s CR" % Armory._fmt(q.cr), "moneda", func(): COMPRAR.de_venta(self, q.e, func(v): _hacer(v >= 0, "Vendido por %s CR." % Armory._fmt(q.cr))), true, true])
			var tot: int = TIENDA.total_valioso()
			if tot > 0:
				a.append(["VENDER TODO LO DE VALOR · +%s" % Armory._fmt(tot), "it_joyas", func(): COMPRAR.abrir(self, {"nom": "Vender todo lo de valor", "txt": "Lo que pide tu refugio se aparta.", "icono": "it_joyas", "precio": tot, "gana": true, "verbo": "VENDER", "ico": "moneda", "hace": func(_n: int) -> bool:
					_hacer(TIENDA.vender_valioso() > 0, "Vendido por %s CR." % Armory._fmt(tot))
					return true}), false, true])
				_pide.add_child(_nota("Antes de vender lo de valor mirá TRUEQUE: con eso se consiguen cosas que valen más."))
		"bolsa":
			var una: bool = q.cosas.size() == 1
			for id in q.cosas:
				if not una:
					_pide.add_child(_renglon(str(id), "×%d" % int(q.cosas[id]), K.TEXTO))
			if una:
				_pide.add_child(_nota("En tu bolsa de las partidas rápidas: %d." % DOT.hay(str(q.cosas.keys()[0]))))
			e["txt"] = [str(q.nom), "PARTIDAS RÁPIDAS" + (" · suelto cuesta %s CR" % str(q.antes) if q.has("antes") else ""), str(q.get("desc", _para_que(str(q.cosas.keys()[0]), str(q.get("arma", "")))))]
			a.append(["COMPRAR · %s CR" % Armory._fmt(q.cr) if plata else falta, "tienda", func(): _carta(q, "Va a tu bolsa de las partidas rápidas.", func(c): return DOT.comprar(_por(q.cosas, c), int(q.cr) * c), "Listo: está en tu bolsa.", "COMPRAR", 99, int(q.cosas.values()[0]) if una else 1), true, plata])
			if not plata:
				a.append(["VER CRÉDITOS", "moneda", func(): _show("creditos"), false, true])
		"creditos":
			e["txt"] = ["%s créditos" % Armory._fmt(int(q.p.cr)), str(q.p.price), "Con créditos se compra todo lo del juego, en los dos modos. Son los mismos que ganás jugando: cada partida rápida paga entre 180 y 500, más 35 por baja."]
			a.append(["PRÓXIMAMENTE", "candado", func(): pass, false, false])
			_pide.add_child(_nota("Todavía no se cobra: la compra con dinero real se habilita cuando el juego esté en la tienda de Android."))
	_ficha.mostrar(e, a)

## La tarjeta de compra con lo que está elegido en la tienda.
func _carta(q: Dictionary, txt: String, hace: Callable, dicho: String, verbo := "COMPRAR", maximo := 1, por := 1) -> void:
	COMPRAR.abrir(self, {"nom": str(q.nom), "txt": txt, "e": q.e, "precio": int(q.cr), "max": maximo, "por": por, "verbo": verbo, "hace": func(c: int) -> bool:
		var bien: bool = hace.call(c)
		_hacer(bien, dicho)
		return bien})
static func _por(c: Dictionary, n: int) -> Dictionary:
	var o := {}
	for id in c:
		o[id] = int(c[id]) * n
	return o

func _hacer(bien: bool, t: String) -> void:
	Sfx.play_ui("ui_confirm" if bien else "ui_click", -6.0)
	if bien:
		_ficha.aviso(t)
	_dirty = true

static func _trae(c: Dictionary) -> String:
	return preload("res://systems/ui/preparar_rapida.gd")._trae(c)
static func _para_que(id: String, w := "") -> String:
	if id.begins_with("ammo:"):
		var t := id.substr(5).get_slice("_", id.substr(5).get_slice_count("_") - 1)
		return "%s. %s Se descuenta sólo lo que tirás; cuando se acaba seguís con la común." % [PZ.bala_dice(w, t), str((Ammo.data().shotgun_types if Ammo.is_shotgun(w) else Ammo.data().types)[t].text)]
	for g in preload("res://systems/ui/preparar_rapida.gd").GASTA:
		if g[0] == id:
			return g[2]
	return ""

func _nota(t: String) -> Label:
	var l := K.texto(t, 15, K.SUAVE, 500)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _renglon(id: String, t: String, c: Color) -> Control:
	var r := Control.new()
	r.custom_minimum_size = Vector2(0, 38)
	r.draw.connect(func():
		r.draw_rect(Rect2(Vector2.ZERO, r.size), Color(0.05, 0.065, 0.084))
		RUI.pinta_objeto(r, Rect2(0, 0, 54, 38), {"t": "supply", "id": id, "n": 1})
		K.pinta(r, RUI.nombre(id), Vector2(64, 25), 16, K.TEXTO, 0, 600, false)
		K.pinta(r, t, Vector2(r.size.x - 8, 25), 17, c, 2, 700, false))
	return r
