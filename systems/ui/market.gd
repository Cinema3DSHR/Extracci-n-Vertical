class_name Market
extends Control
## TIENDA. A la izquierda los rubros, al medio lo que hay y a la derecha lo elegido con su botón. Todo con créditos (CR) ganados jugando:
##   OFERTAS (tres descuentos del día y paquetes) · BALAS por nivel · PIEZAS de armas · PROTECCIÓN (y reparar lo gastado) · MOCHILAS, cinturones y lugar ·
##   CURACIÓN · GRANADAS · TRUEQUE (lo que trajiste a cambio de equipo) · VENDER · PREMIUM (sólo aspecto y campaña: preparado, sin cobro).
## Lo comprado va al alijo. Los precios y las cuentas están en systems/inventory/tienda.gd.

signal closed

const K := preload("res://systems/ui/kit_ui.gd")
const REJ := preload("res://systems/inventory/rejilla.gd")
const RUI := preload("res://systems/ui/rejilla_ui.gd")
const TIENDA := preload("res://systems/inventory/tienda.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const FICHA := preload("res://systems/ui/ficha_objeto.gd")
const RUBROS := [["ofertas", "OFERTAS", "chispa"], ["balas", "BALAS", "municion"], ["piezas", "PIEZAS", "mira"], ["proteccion", "PROTECCIÓN", "escudo"], ["bolsos", "MOCHILAS", "mochila"],
	["curacion", "CURACIÓN", "curar"], ["granadas", "GRANADAS", "granada"], ["trueque", "TRUEQUE", "cambiar"], ["vender", "VENDER", "moneda"], ["premium", "PREMIUM", "corona"]]
const ORO := Color(1.0, 0.72, 0.28)

static var last_tab := "ofertas"
var _tab := ""
var _lugar := ""                        ## filtro de piezas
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
	func _ready() -> void:
		WeaponIcons.comun().ready_icon.connect(func(_i): queue_redraw())
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var no: bool = q.get("cerrado", false)
		RUI.pinta_objeto(self, Rect2(0, 0, size.x, size.y - 48), q.e, false, act, no)
		draw_rect(Rect2(0, size.y - 48, size.x, 48), Color(0.05, 0.065, 0.084, 0.96))
		var t := str(q.nom)
		var f := K.letra(600)
		while t.length() > 4 and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x > size.x - 14:
			t = t.substr(0, t.length() - 2).strip_edges() + "…"
		K.pinta(self, t, Vector2(7, size.y - 29), 15, K.SUAVE if no else K.TEXTO, 0, 600, false)
		if no:
			K.pinta_icono(self, "candado", Vector2(15, size.y - 14), 15, K.SUAVE)
			K.pinta(self, "NIVEL %d" % int(q.nivel), Vector2(27, size.y - 9), 15, K.SUAVE, 0, 600, false)
		else:
			K.pinta(self, str(q.precio), Vector2(7, size.y - 9), 17, q.get("col", K.FUERTE), 0, 700, false)
		if int(q.get("hay", 0)) > 0:
			K.pinta(self, "×%d" % int(q.hay), Vector2(size.x - 7, size.y - 9), 15, K.SUAVE, 2, 600, false)
		if str(q.get("marca", "")) != "":
			var w: float = K.letra(700).get_string_size(str(q.marca), HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 12
			draw_rect(Rect2(size.x - w, 0, w, 21), q.get("marca_col", K.ROJO))
			K.pinta(self, str(q.marca), Vector2(size.x - 6, 15), 14, K.NOCHE, 2, 700, false)
		draw_rect(r.grow(-1.0) if act else r.grow(-0.5), K.FUERTE if act else Color(K.LINEA, 0.2), false, 2.0 if act else 1.0)
	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_p = ev.global_position
			elif ev.global_position.distance_to(_p) < 14.0:
				Sfx.play_ui("ui_click", -14.0)
				tocada.emit()

# ------------------------------------------------------------------------------------------------ armado

func _ready() -> void:
	REJ.al_dia()
	theme = UiTheme.make()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	K.fondo(self, "contenedores_adentro", 0.26)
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
	var h := HBoxContainer.new()
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.add_theme_constant_override("separation", 12)
	root.add_child(h)
	var l := VBoxContainer.new()
	l.add_theme_constant_override("separation", 5)
	h.add_child(l)
	for q in RUBROS:
		var b := K.boton(q[1], q[2], Vector2(176, 50), "", 18)
		b.pressed.connect(func(): _show(q[0]))
		l.add_child(b)
		_tabs[q[0]] = b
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
	WeaponIcons.comun().ready_icon.connect(func(_i): _foto.queue_redraw())
	Profile.changed.connect(func(): _dirty = true)
	resized.connect(func(): _dirty = true)
	_show(last_tab if _tabs.has(last_tab) else "ofertas")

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
	last_tab = tab
	for id in _tabs:
		var b: Button = _tabs[id]
		b.add_theme_stylebox_override("normal", K.caja(K.FUERTE if id == tab else Color(K.PIZARRA, 0.92), 2, K.LINEA, 0 if id == tab else 1))
		for c in ["font_color", "icon_normal_color", "font_hover_color", "icon_hover_color"]:
			b.add_theme_color_override(c, K.NOCHE if id == tab else (ORO if id == "premium" else K.TEXTO))
	for c in _grid.get_children() + _filtro.get_children():
		c.queue_free()
	var ancho := size.x - 40.0 - 176.0 - 336.0 - 24.0
	_grid.columns = clampi(int(ancho / 166.0), 2, 7)
	_level.text = "ofertas nuevas en %s   ·   NIVEL %d   " % [Progression.time_left_text(), Progression.level()]
	_credits.text = "%s CR" % Armory._fmt(Profile.credits)
	_filtro.visible = tab == "piezas"
	if tab == "piezas":
		for q in [["", "TODAS"]] + PZ.LUGARES.map(func(l): return [l, {"abajo": "AGARRE", "lado": "RIEL"}.get(l, PZ.nombre_lugar(l))]):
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
		var c := Casilla.new(q)
		c.act = q.k == _sel
		c.tocada.connect(func():
			_sel = q.k
			for x in _grid.get_children():
				x.act = x.q.k == _sel
				x.queue_redraw()
			_detalle())
		_grid.add_child(c)
	if _items.is_empty():
		var l := K.texto("No hay nada para vender: lo que llevás puesto se saca antes en ALIJO Y EQUIPO.", 18, K.SUAVE, 500)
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
	var q := {"k": id, "que": "compra", "id": id, "e": {"t": "supply", "id": id, "n": TIENDA.caja_de(id)}, "nom": RUI.nombre(id), "precio": Armory._fmt(pr), "hay": _tengo(id),
		"nivel": TIENDA.nivel_pide(id), "cr": pr}
	q["cerrado"] = Progression.level() < int(q.nivel)
	q["col"] = K.FUERTE if Profile.credits >= pr else K.ROJO
	if off > 0:
		q["marca"] = "−%d %%" % off
	return q
static func _tengo(id: String) -> int:
	if id.begins_with("eq_"):
		return Profile.gear.filter(func(g): return "eq_" + str(g.id) == id).size()
	return Profile._stash_have(id)

func _lista(tab: String) -> Array:
	var o := []
	match tab:
		"ofertas":
			for d in Progression.deals():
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
			var l := PZ.ids().filter(func(i): return _lugar == "" or str(PZ.ficha(i).s) == _lugar)
			l.sort_custom(func(x, y): return [PZ.LUGARES.find(str(PZ.ficha(x).s)), int(PZ.ficha(x).precio)] < [PZ.LUGARES.find(str(PZ.ficha(y).s)), int(PZ.ficha(y).precio)])
			for i in l:
				o.append(_compra("pz_" + i))
		"proteccion", "bolsos":
			if tab == "proteccion":
				for q in TIENDA.gastados():
					o.append({"k": "rep:%s:%s" % [q.donde, q.p.id], "que": "reparar", "p": q.p, "e": {"t": "gear", "id": str(q.p.id), "dur": float(q.p.dur), "n": 1}, "nom": str(Gear.def(str(q.p.id)).name), "cr": q.cr,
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
			for kind in (["helmet", "vest", "lateral", "ingle", "cuello", "hombros"] if tab == "proteccion" else ["pack", "belt"]):
				for id in Gear.data():
					if not str(id).begins_with("_") and str(Gear.def(str(id)).kind) == kind:
						o.append(_compra("eq_" + str(id)))
		"curacion":
			for id in ["bandage", "torniquete", "medkit", "analgesico", "inj_life", "inj_adrenaline", "surgical_kit", "placa_rep"]:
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
				o.append({"k": "tr:%d" % i, "que": "trueque", "tr": t, "e": {"t": "supply", "id": "caja_seg" if d == "caja" else d, "n": 1 if d == "caja" else int(t.n)}, "nom": "Caja de seguridad más grande" if d == "caja" else RUI.nombre(d),
					"precio": "LISTO" if si else "FALTAN COSAS", "col": K.VERDE if si else K.SUAVE, "si": si})
			o.sort_custom(func(x, y): return int(x.si) > int(y.si))
		"vender":
			for e in REJ.del_alijo():
				var v: int = TIENDA.vale(e)
				if v > 0:
					o.append({"k": "v:" + RUI.clave(e) + ":%d" % o.size(), "que": "vender", "e": e, "nom": FICHA.datos(e)[0], "precio": "+" + Armory._fmt(v), "col": K.VERDE, "cr": v})
		"premium":
			for p in Progression.premium_items():
				o.append({"k": "pr:" + str(p.id), "que": "premium", "p": p, "e": {"t": "supply", "id": "eq_helmet_4" if str(p.kind) == "cosmetic" else "hard_drive", "n": 1}, "nom": str(p.name),
					"precio": "ES TUYO" if Progression.owns_premium(str(p.id)) else str(p.price), "col": ORO})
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
			a.append([tx, "tienda" if si else "candado", func(): _hacer(TIENDA.comprar(id), "Comprado: %s." % q.nom), si, si])
			if id.begins_with("pz_") and si:
				for s in ["primary", "secondary"]:
					var w := str(Profile.equipped.get(s, ""))
					if w != "" and PZ.admite(w, id.substr(3)):
						a.append(["COMPRAR Y PONER EN %s" % str(Firearm.all_stats()[w].name).to_upper(), "ajustes", func(): _hacer(TIENDA.comprar(id) and TIENDA.montar(w, id.substr(3)), "Puesta en tu %s." % str(Firearm.all_stats()[w].name)), false, true])
			if id.begins_with("ammo:"):
				var l := Profile.owned.filter(func(w): return Ammo.item_id(str(w), "std").trim_suffix("_std") == id.substr(5, id.length() - 5 - id.get_slice("_", id.get_slice_count("_") - 1).length() - 1))
				_pide.add_child(_nota("Para tu " + ", ".join(l.map(func(w): return str(Firearm.all_stats()[w].name)).slice(0, 3))))
			elif id.begins_with("pz_"):
				var l2 := Profile.owned.filter(func(w): return PZ.admite(str(w), id.substr(3)))
				_pide.add_child(_nota("Va en tu " + ", ".join(l2.map(func(w): return str(Firearm.all_stats()[w].name)).slice(0, 4)) if not l2.is_empty() else "Ninguna de tus armas la admite."))
		"paquete":
			var sum := 0
			for id in q.b.items:
				sum += TIENDA.precio(str(id)) * int(q.b.items[id])
				_pide.add_child(_renglon(str(id), "×%d" % int(q.b.items[id]), K.TEXTO))
			e["txt"] = ["Paquete %s" % str(q.b.name), "suelto cuesta %s CR" % Armory._fmt(sum), str(q.b.desc)]
			a.append(["COMPRAR · %s CR" % Armory._fmt(q.cr) if plata else falta, "tienda", func(): _hacer(TIENDA.comprar_paquete(q.b), "Paquete en el alijo."), true, plata])
		"reparar":
			e["txt"] = ["Reparar " + str(q.nom), "aguanta %d de %d%s" % [int(q.p.dur), int(Gear.def(str(q.p.id)).dur), " · LO TENÉS PUESTO" if q.puesto else ""], "Gastado frena menos; roto no frena nada. Queda como nuevo."]
			a.append(["REPARAR · %s CR" % Armory._fmt(q.cr) if plata else falta, "ajustes", func(): _hacer(TIENDA.reparar(q.p), "Como nuevo."), true, plata])
		"alijo":
			e["txt"] = ["Alijo más grande", "hoy %d casillas · %d libres" % [Profile.stash_cap, REJ.alijo_libre()], "Más lugar para armas, equipo y lo que traigas de la torre."]
			a.append(["AL MÁXIMO" if q.lleno else ("AMPLIAR · %s CR" % Armory._fmt(q.cr) if plata else falta), "caja", func(): _hacer(REJ.ampliar(), "Alijo más grande."), true, plata and not q.lleno])
		"caja":
			e["txt"] = [str(q.nom), "", "Lo que va adentro no se pierde aunque te bajen. También se consigue por trueque."]
			a.append(["COMPRAR · %s CR" % Armory._fmt(q.cr) if plata else falta, "caja", func(): _hacer(TIENDA.agrandar_caja(), "Caja de seguridad más grande."), true, plata])
		"trueque":
			for id in q.tr.pide:
				var hay := Profile._stash_have(str(id))
				_pide.add_child(_renglon(str(id), "%d / %d" % [hay, int(q.tr.pide[id])], K.VERDE if hay >= int(q.tr.pide[id]) else K.ROJO))
			if str(q.tr.da) == "caja":
				e["txt"] = [str(q.nom), "", "Lo que va adentro no se pierde aunque te bajen."]
			a.append(["CAMBIAR" if q.si else "TE FALTAN COSAS", "cambiar", func(): _hacer(TIENDA.trocar(q.tr), "Hecho el cambio: %s." % q.nom), true, q.si])
		"vender":
			a.append(["VENDER · +%s CR" % Armory._fmt(q.cr), "moneda", func(): _hacer(TIENDA.vender(q.e) >= 0, "Vendido por %s CR." % Armory._fmt(q.cr)), true, true])
			var tot: int = TIENDA.total_valioso()
			if tot > 0:
				a.append(["VENDER TODO LO DE VALOR · +%s" % Armory._fmt(tot), "it_joyas", func(): _hacer(TIENDA.vender_valioso() > 0, "Vendido por %s CR." % Armory._fmt(tot)), false, true])
				_pide.add_child(_nota("Antes de vender lo de valor mirá TRUEQUE: con eso se consiguen cosas que valen más."))
		"premium":
			e["txt"] = [str(q.nom), "SÓLO ASPECTO" if str(q.p.kind) == "cosmetic" else "HISTORIA", str(q.p.desc)]
			a.append(["PRÓXIMAMENTE", "corona", func(): pass, false, false])
			_pide.add_child(_nota("Lo que sirve para pelear nunca se vende por dinero real."))
	_ficha.mostrar(e, a)

func _hacer(bien: bool, t: String) -> void:
	Sfx.play_ui("ui_confirm" if bien else "ui_click", -6.0)
	if bien:
		_ficha.aviso(t)
	_dirty = true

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
