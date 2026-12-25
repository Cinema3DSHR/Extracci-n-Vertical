class_name StashScreen
extends Control
## DEPÓSITO Y EQUIPO (estilo extracción): a la izquierda el depósito —celdas limitadas con todo lo que tenés—, en el centro el
## operador parado con sus puestos (casco, chaleco, cinturón, mochila, arma principal y secundaria) y a la derecha el detalle
## de lo que toques: protección y vida útil del casco y el chaleco, o los espacios de carga donde se guardan los objetos.
## Se arrastra del depósito a un puesto (o a un espacio de un contenedor) y viceversa; con doble toque se equipa o se guarda solo.
## Al empezar la partida lo que está en chaleco, cinturón y mochila sale con el operador (Profile.deploy).

signal closed

const EQUIPO := preload("res://systems/actor/equipo.gd")
const INK := Color(0.93, 0.95, 0.97)
const MUTED := Color(0.62, 0.68, 0.75)
const CELL := Color(0.055, 0.07, 0.09)
const LEVEL_COL := [Color(0.55, 0.57, 0.6), Color(0.35, 0.62, 0.4), Color(0.3, 0.5, 0.78), Color(0.85, 0.6, 0.2)]
const SLOT_LABEL := {"helmet": "CASCO", "vest": "CHALECO", "belt": "CINTURÓN", "pack": "MOCHILA", "primary": "PRINCIPAL", "secondary": "SECUNDARIA"}
const DESC := {
	"inj_life": "Inyección de vida: cura 50 en 1 s.", "inj_adrenaline": "Adrenalina: más velocidad al correr durante 15 s.",
	"bandage": "Venda: hasta 3 heridas leves (1,5 puntos); entablilla.", "medkit": "Botiquín: hasta 4 heridas (3,5 puntos); no órganos.",
	"surgical_kit": "Kit quirúrgico: hasta 2 órganos (3 puntos).", "g_frag": "Granada de fragmentación.", "g_smoke": "Granada de humo.",
	"g_stun": "Granada aturdidora.", "g_incendiary": "Granada incendiaria."}

var sel := "pack"
var _stage: OperatorStage
var _icons: WeaponIcons
var _left: VBoxContainer
var _grid: HFlowContainer
var _right: VBoxContainer
var _slotbox := {}
var _top_info: Label
var _credits: Label
var _inspect := ""
var _dirty := false

# ------------------------------------------------------------------ pieza básica: celda con arrastre

class Cell extends Control:
	var payload := {}                ## lo que se arrastra desde acá ({} = no se arrastra)
	var icon: Texture2D
	var count := 0
	var frac := -1.0                 ## vida útil 0..1 (−1 = sin barra)
	var level := 0                   ## 1–4: franja de color
	var caption := ""
	var selected := false
	var empty_hint := ""
	var accept: Callable = Callable()
	var drop: Callable = Callable()
	var tap: Callable = Callable()
	var dbl: Callable = Callable()
	var _press := Vector2.ZERO
	var _last_tap := 0.0

	func _init(sz := Vector2(64, 64)) -> void:
		custom_minimum_size = sz
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, StashScreen.CELL)
		var bc := UiTheme.ACCENT if selected else Color(0.24, 0.29, 0.35)
		draw_rect(r, bc, false, 2.0 if selected else 1.0)
		for c in [Vector2(0, 0), Vector2(size.x, 0), Vector2(0, size.y), Vector2(size.x, size.y)]:         # esquinas marcadas
			var dx := 6.0 if c.x == 0 else -6.0
			var dy := 6.0 if c.y == 0 else -6.0
			draw_line(c, c + Vector2(dx, 0), StashScreen.INK, 1.5)
			draw_line(c, c + Vector2(0, dy), StashScreen.INK, 1.5)
		if icon:
			var m := size * 0.1
			var box := Rect2(m + Vector2(0, 0), size - m * 2.0 - Vector2(0, 6 if frac >= 0.0 else 0))
			var ts := icon.get_size()
			var k := minf(box.size.x / ts.x, box.size.y / ts.y)
			var dst := ts * k
			draw_texture_rect(icon, Rect2(box.position + (box.size - dst) * 0.5, dst), false)
		elif empty_hint != "":
			var f := get_theme_default_font()
			var ts2 := f.get_string_size(empty_hint, HORIZONTAL_ALIGNMENT_CENTER, -1, 11)
			draw_string(f, Vector2((size.x - ts2.x) * 0.5, size.y * 0.5 + 4), empty_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.6, 0.62, 0.66))
		if level > 0:
			draw_rect(Rect2(0, size.y - 3, size.x * level / 4.0, 3), StashScreen.LEVEL_COL[clampi(level - 1, 0, 3)])
		if frac >= 0.0:
			draw_rect(Rect2(4, size.y - 10, size.x - 8, 4), Color(0, 0, 0, 0.18))
			draw_rect(Rect2(4, size.y - 10, (size.x - 8) * clampf(frac, 0, 1), 4), UiTheme.OK.lerp(UiTheme.BAD, 1.0 - clampf(frac * 1.6, 0, 1)))
		if count > 1:
			var f2 := get_theme_default_font()
			draw_string_outline(f2, Vector2(size.x - 26, size.y - 8), "×%d" % count, HORIZONTAL_ALIGNMENT_LEFT, 24, 13, 4, Color(0.03, 0.04, 0.055, 0.95))
			draw_string(f2, Vector2(size.x - 26, size.y - 8), "×%d" % count, HORIZONTAL_ALIGNMENT_LEFT, 24, 13, StashScreen.INK)
		if caption != "":
			var f3 := get_theme_default_font()
			draw_string(f3, Vector2(5, 13), caption, HORIZONTAL_ALIGNMENT_LEFT, size.x - 6, 11, StashScreen.MUTED)

	func _get_drag_data(_at: Vector2) -> Variant:
		if payload.is_empty():
			return null
		var tr := TextureRect.new()
		tr.texture = icon
		tr.custom_minimum_size = Vector2(72, 72)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.modulate = Color(1, 1, 1, 0.9)
		set_drag_preview(tr)
		return payload

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return accept.is_valid() and data is Dictionary and bool(accept.call(data))

	func _drop_data(_at: Vector2, data: Variant) -> void:
		if drop.is_valid():
			drop.call(data)

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var mb := ev as InputEventMouseButton
			if mb.pressed:
				_press = mb.position
			elif mb.position.distance_to(_press) < 10.0:
				var now := Time.get_ticks_msec() / 1000.0
				if now - _last_tap < 0.35 and dbl.is_valid():
					dbl.call()
				elif tap.is_valid():
					tap.call()
				_last_tap = now

# ------------------------------------------------------------------ armado

func _ready() -> void:
	theme = UiTheme.make()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	const K := preload("res://systems/ui/kit_ui.gd")
	K.fondo(self, "laboratorio_esclusa", 0.32)
	_icons = WeaponIcons.new()
	add_child(_icons)
	_icons.ready_icon.connect(func(_i): _mark_dirty())
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 24)
	root.add_theme_constant_override("separation", 8)
	add_child(root)
	# barra superior
	var top := K.cabeza("DEPÓSITO Y EQUIPO", func(): closed.emit())
	root.add_child(top)
	_credits = top.get_node("Creditos")
	var auto := K.boton("EQUIPAR AUTOMÁTICO", "rayo", Vector2(250, 48), "fuerte", 19)
	auto.pressed.connect(func(): Profile.auto_fill())
	top.add_child(auto)
	# cuerpo
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	root.add_child(body)
	# --- depósito
	var lp := PanelContainer.new()
	lp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lp.size_flags_stretch_ratio = 3.0
	lp.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.PANEL, 3, UiTheme.LINE, 1))
	body.add_child(lp)
	var lv := VBoxContainer.new()
	lp.add_child(lv)
	_top_info = Label.new()
	_top_info.add_theme_font_size_override("font_size", 16)
	lv.add_child(_top_info)
	var sc := SafeScroll.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lv.add_child(sc)
	_grid = HFlowContainer.new()                    # las celdas se acomodan según el ancho (en 1280 o en 1600 píxeles)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 5)
	_grid.add_theme_constant_override("v_separation", 5)
	sc.add_child(_grid)
	_left = lv
	var sell := Cell.new(Vector2(0, 40))
	sell.empty_hint = "VENDER · arrastrá aquí lo que no quieras (armas y equipo 40 %, resto 50 %)"
	sell.accept = func(d: Dictionary) -> bool: return str(d.get("t", "")) in ["weapon", "gear", "supply"]
	sell.drop = func(d: Dictionary):
		var v := Profile.sell(d)
		_inspect = "Vendido por %d CR" % v if v >= 0 else "No se puede vender eso"
		_fill_right()
	lv.add_child(sell)
	# el panel del depósito recibe lo que se arrastra desde el equipo
	lp.set_drag_forwarding(Callable(), _stash_can_drop, _stash_drop)
	# --- centro: slots + operador
	var cp := HBoxContainer.new()
	cp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cp.size_flags_stretch_ratio = 4.0
	cp.add_theme_constant_override("separation", 6)
	body.add_child(cp)
	var lc := VBoxContainer.new()
	lc.add_theme_constant_override("separation", 8)
	cp.add_child(lc)
	_stage = OperatorStage.new()
	_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cp.add_child(_stage)
	var rc := VBoxContainer.new()
	rc.add_theme_constant_override("separation", 8)
	cp.add_child(rc)
	for k in ["helmet", "vest", "belt"]:
		var c := _slot_cell(k)
		lc.add_child(c)
		_slotbox[k] = c
	for k in ["primary", "secondary", "pack"]:
		var c2 := _slot_cell(k)
		rc.add_child(c2)
		_slotbox[k] = c2
	# --- detalle
	var rp := PanelContainer.new()
	rp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rp.size_flags_stretch_ratio = 3.0
	rp.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.PANEL, 3, UiTheme.LINE, 1))
	body.add_child(rp)
	_right = VBoxContainer.new()
	_right.add_theme_constant_override("separation", 6)
	rp.add_child(_right)
	Profile.changed.connect(_mark_dirty)
	_rebuild()

func _slot_cell(kind: String) -> Cell:
	var c := Cell.new(Vector2(112, 108))
	c.tap = func():
		sel = kind
		_mark_dirty()
	c.accept = func(d: Dictionary) -> bool: return _slot_accepts(kind, d)
	c.drop = func(d: Dictionary): _slot_drop(kind, d)
	return c

func _mark_dirty() -> void:
	if not _dirty:
		_dirty = true
		_rebuild.call_deferred()

# ------------------------------------------------------------------ reglas de arrastre

func _slot_accepts(kind: String, d: Dictionary) -> bool:
	match str(d.t):
		"weapon":
			return kind in ["primary", "secondary"] and Profile.slot_for(str(d.id)) == kind
		"gear":
			return str(Gear.def(str(d.id)).kind) == kind
	return false

func _slot_drop(kind: String, d: Dictionary) -> void:
	if str(d.t) == "weapon":
		Profile.equip(str(d.id))
	elif str(d.t) == "gear":
		if not Profile.wear(int(d.idx)):
			_inspect = "No entra: el depósito está lleno o lo que guarda ese equipo no cabe."
	sel = kind

func _stash_can_drop(_at: Vector2, d: Variant) -> bool:
	return d is Dictionary and str(d.get("t", "")) in ["worn", "wslot", "slot"]

func _stash_drop(_at: Vector2, d: Variant) -> void:
	match str(d.t):
		"worn":
			if not Profile.unwear(str(d.kind)):
				_inspect = "No hay lugar en el depósito."
		"wslot":
			if not Profile.unequip(str(d.slot)):
				_inspect = "No hay lugar en el depósito."
		"slot":
			if not Profile.take(str(d.kind), int(d.i)):
				_inspect = "No se pudo sacar."

func _pouch_accepts(d: Dictionary) -> bool:
	return str(d.t) in ["supply", "slot"]

func _pouch_drop(kind: String, i: int, d: Dictionary) -> void:
	if str(d.t) == "supply":
		Profile.put(kind, i, str(d.id), int(d.n))
	elif str(d.t) == "slot":
		Profile.move_slot(str(d.kind), int(d.i), kind, i)

# ------------------------------------------------------------------ dibujo (se rehace cuando algo cambia)

func _rebuild() -> void:
	_dirty = false
	_credits.text = "%s CR" % Armory._fmt(Profile.credits)
	var used := Profile.stash_used()
	_top_info.text = "DEPÓSITO · %d de %d celdas%s" % [used, Profile.stash_cap, "  ·  LLENO" if used >= Profile.stash_cap else ""]
	_top_info.add_theme_color_override("font_color", UiTheme.BAD if used >= Profile.stash_cap else INK)
	for c in _grid.get_children():
		c.queue_free()
	var entries := _entries()
	var total := maxi(Profile.stash_cap, entries.size())
	for i in total:
		var c := Cell.new(Vector2(66, 66))
		if i < entries.size():
			_fill_stash_cell(c, entries[i])
		_grid.add_child(c)
	_fill_slots()
	_fill_right()

func _entries() -> Array:
	var out: Array = []
	for id in Profile.owned:
		if str(Profile.equipped.get("primary", "")) != id and str(Profile.equipped.get("secondary", "")) != id:
			out.append({"t": "weapon", "id": id, "n": 1})
	for i in Profile.gear.size():
		out.append({"t": "gear", "idx": i, "id": str(Profile.gear[i].id), "dur": float(Profile.gear[i].dur), "n": 1})
	var add := func(id: String, total: int):
		var left := total
		var lim := Profile.stack_limit(id)
		while left > 0:
			out.append({"t": "supply", "id": id, "n": mini(left, lim)})
			left -= lim
	for id in Profile.supplies:
		add.call(str(id), int(Profile.supplies[id]))
	for k in Profile.ammo:
		add.call("ammo:" + str(k), int(Profile.ammo[k]))
	return out

func _icon_of(e: Dictionary) -> Texture2D:
	if str(e.t) == "weapon":
		return _icons.get_icon(str(e.id))
	return _item_icon(str(e.id))

## Ícono de un objeto: la munición usa sus modelos propios (cartuchos con punta hueca, trazante, etc.).
func _item_icon(id: String) -> Texture2D:
	if id.begins_with("ammo:"):
		var path := "res://assets/icons/ammo/%s.png" % id.substr(5)          # ícono de nuestro cartucho (tools: WeaponIcons.get_ammo_icon)
		return load(path) if ResourceLoader.exists(path) else _icons.get_ammo_icon(id.substr(5))
	return EQUIPO.icono(id)

func _fill_stash_cell(c: Cell, e: Dictionary) -> void:
	c.payload = e
	c.icon = _icon_of(e)
	c.count = int(e.n) if str(e.t) == "supply" else 0
	if str(e.t) == "gear":
		var d := Gear.def(str(e.id))
		c.level = int(d.lvl)
		c.frac = float(e.dur) / maxf(float(d.dur), 1.0) if float(d.dur) > 0.0 else -1.0
	elif str(e.t) == "weapon":
		c.caption = str(Firearm.all_stats()[str(e.id)].get("class", "")).to_upper().left(4)
	c.tap = func():
		_inspect = _describe(e)
		_fill_right()
	c.dbl = func(): _auto_action(e)

func _describe(e: Dictionary) -> String:
	var id := str(e.id)
	match str(e.t):
		"weapon":
			var s: Dictionary = Firearm.all_stats()[id]
			return "%s · %s · cargador %d" % [str(s.name), str(s.get("caliber", "")), int(s.mag)]
		"gear":
			var d := Gear.def(id)
			var parts: Array[String] = ["%s (nivel %d)" % [str(d.name), int(d.lvl)]]
			if float(d.prot) > 0.0:
				parts.append("frena %d %% · vida útil %d de %d" % [int(float(d.prot) * 100.0), int(e.dur), int(d.dur)])
			if int(d.slots) > 0:
				parts.append("%d espacios" % int(d.slots))
			return " · ".join(parts)
		_:
			if id.begins_with("ammo:"):
				return "Munición %s · %d cartuchos (100 por espacio)" % [id.substr(5), int(e.n)]
			return "%s · %d  —  %s" % [str(Inventory.def(id).get("name", id)), int(e.n), str(DESC.get(id, ""))]

## Doble toque en el depósito: se viste / se empuña / se guarda en el primer espacio libre.
func _auto_action(e: Dictionary) -> void:
	match str(e.t):
		"weapon":
			Profile.equip(str(e.id))
		"gear":
			if not Profile.wear(int(e.idx)):
				_inspect = "No entra: el depósito está lleno o lo que guarda ese equipo no cabe."
		"supply":
			var placed := Profile.put_auto(str(e.id), int(e.n), ["belt", "vest", "pack"] if not str(e.id).begins_with("ammo:") else ["vest", "pack", "belt"])
			if placed <= 0:
				_inspect = "No hay espacios libres en tus contenedores."

func _fill_slots() -> void:
	for k in _slotbox:
		var c: Cell = _slotbox[k]
		c.selected = k == sel
		c.caption = SLOT_LABEL[k]
		c.icon = null
		c.count = 0
		c.level = 0
		c.frac = -1.0
		c.payload = {}
		c.empty_hint = "vacío"
		if k in ["primary", "secondary"]:
			var wid := str(Profile.equipped.get(k, ""))
			if wid != "":
				c.icon = _icons.get_icon(wid)
				c.payload = {"t": "wslot", "slot": k}
				c.level = 0
		else:
			var p = Profile.worn.get(k)
			if p is Dictionary:
				var d := Gear.def(str(p.id))
				c.icon = EQUIPO.icono(str(p.id))
				c.level = int(d.lvl)
				c.frac = float(p.dur) / float(d.dur) if float(d.dur) > 0.0 else -1.0
				c.payload = {"t": "worn", "kind": k}
		c.queue_redraw()
	# el operador empuña el arma principal (o la secundaria); sin arma, con los brazos al costado
	var w := str(Profile.equipped.get("primary", ""))
	if w == "":
		w = str(Profile.equipped.get("secondary", ""))
	if _stage and _stage.op and (_stage.op.weapons.is_empty() or (_stage.op.weapons.values()[0] as Firearm).id != w):
		_stage.hold(w)
	if _stage and _stage.op:
		EQUIPO.vestir(_stage.op, EQUIPO.de_perfil())
		_stage.girar(196.0 if sel == "pack" else 18.0)          # al tocar la mochila se lo ve de espaldas

func _bar(label: String, frac: float, text: String, col: Color) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	var l := Label.new()
	l.text = "%s  %s" % [label, text]
	l.add_theme_font_size_override("font_size", 14)
	v.add_child(l)
	var b := Control.new()
	b.custom_minimum_size = Vector2(0, 10)
	b.draw.connect(func():
		b.draw_rect(Rect2(Vector2.ZERO, b.size), Color(0.2, 0.23, 0.28))
		b.draw_rect(Rect2(Vector2.ZERO, Vector2(b.size.x * clampf(frac, 0, 1), b.size.y)), col)
		b.draw_rect(Rect2(Vector2.ZERO, b.size), INK, false, 1.0))
	v.add_child(b)
	return v

func _fill_right() -> void:
	for c in _right.get_children():
		c.queue_free()
	var title := Label.new()
	title.add_theme_font_size_override("font_size", 22)
	_right.add_child(title)
	if sel in ["primary", "secondary"]:
		var wid := str(Profile.equipped.get(sel, ""))
		title.text = SLOT_LABEL[sel]
		if wid == "":
			_right.add_child(_hint("Sin arma. Arrastrá una desde el depósito o tocá dos veces.\nLas armas que encuentres en la partida se cuelgan en la espalda."))
		else:
			var s: Dictionary = Firearm.all_stats()[wid]
			var tr := TextureRect.new()
			tr.texture = _icons.get_icon(wid)
			tr.custom_minimum_size = Vector2(0, 90)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_right.add_child(tr)
			var nm := Label.new()
			nm.text = str(s.name)
			nm.add_theme_font_size_override("font_size", 20)
			_right.add_child(nm)
			var lv := Profile.mag_level(wid)
			var base := int(s.mag)
			_right.add_child(_bar("Cargador", float(lv) / 3.0, "%d cartuchos · nivel %d de 3" % [int(round(base * (1.0 + 0.2 * lv))), lv], Color(0.3, 0.5, 0.78)))
			var b := Button.new()
			if lv >= 3:
				b.text = "CARGADOR AL MÁXIMO"
				b.disabled = true
			else:
				b.text = "MEJORAR CARGADOR · %d CR → %d" % [int(Profile.MAG_PRICE[lv + 1]), int(round(base * (1.0 + 0.2 * (lv + 1))))]
				b.disabled = Profile.credits < int(Profile.MAG_PRICE[lv + 1])
				b.pressed.connect(func(): Profile.buy_mag(wid))
			_right.add_child(b)
	else:
		var p = Profile.worn.get(sel)
		title.text = SLOT_LABEL[sel]
		if not (p is Dictionary):
			_right.add_child(_hint("Nada puesto. Arrastrá una pieza desde el depósito."))
		else:
			var d := Gear.def(str(p.id))
			var tr2 := TextureRect.new()
			tr2.texture = EQUIPO.icono(str(p.id))
			tr2.custom_minimum_size = Vector2(0, 100)
			tr2.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr2.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_right.add_child(tr2)
			var nm2 := Label.new()
			nm2.text = "%s · nivel %d" % [str(d.name), int(d.lvl)]
			nm2.add_theme_font_size_override("font_size", 20)
			_right.add_child(nm2)
			if sel in ["pack", "helmet"]:
				_right.add_child(_telas())
			if float(d.prot) > 0.0:
				_right.add_child(_bar("Protección", float(d.prot), "%d %%" % int(float(d.prot) * 100.0), Color(0.3, 0.5, 0.78)))
				var fr := float(p.dur) / float(d.dur)
				_right.add_child(_bar("Vida útil", fr, "%d de %d" % [int(p.dur), int(d.dur)], UiTheme.OK.lerp(UiTheme.BAD, 1.0 - clampf(fr * 1.6, 0, 1))))
			if sel != "helmet":
				var n := Profile.slots_of(sel)
				var filled := 0
				for e in Profile.contents.get(sel, []):
					if e is Dictionary:
						filled += 1
				_right.add_child(_bar("Espacios", float(filled) / maxf(n, 1), "%d de %d ocupados" % [filled, n], Color(0.55, 0.57, 0.6)))
				var g := GridContainer.new()
				g.columns = 4
				g.add_theme_constant_override("h_separation", 5)
				g.add_theme_constant_override("v_separation", 5)
				_right.add_child(g)
				var arr: Array = Profile.contents.get(sel, [])
				for i in n:
					var c := Cell.new(Vector2(62, 62))
					var e = arr[i] if i < arr.size() else null
					if e is Dictionary:
						c.icon = _item_icon(str(e.id))
						c.count = int(e.n)
						c.payload = {"t": "slot", "kind": sel, "i": i, "id": str(e.id)}
						c.dbl = func(): Profile.take(sel, i)
						c.tap = func():
							_inspect = "%s ×%d" % [str(Inventory.def(str(e.id)).get("name", str(e.id))) if not str(e.id).begins_with("ammo:") else "Munición " + str(e.id).substr(5), int(e.n)]
							_fill_right()
					c.accept = _pouch_accepts
					var kk := sel
					c.drop = func(d2: Dictionary): _pouch_drop(kk, i, d2)
					g.add_child(c)
	if _inspect != "":
		var sep := HSeparator.new()
		_right.add_child(sep)
		var il := Label.new()
		il.text = _inspect
		il.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		il.add_theme_font_size_override("font_size", 14)
		il.add_theme_color_override("font_color", MUTED)
		_right.add_child(il)

## Tela del casco y la mochila: las libres y las que se compran (quedan tuyas).
func _telas() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 14)
	var act: String = EQUIPO.tela()
	l.text = "Tela  %s" % str(EQUIPO.telas().telas[act].nombre)
	v.add_child(l)
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 5)
	f.add_theme_constant_override("v_separation", 5)
	v.add_child(f)
	for t in EQUIPO.telas().orden:
		var id := str(t)
		var mia: bool = EQUIPO.tiene_tela(id)
		var c := Cell.new(Vector2(56, 44))
		c.selected = id == act
		var at := AtlasTexture.new()
		at.atlas = load("res://assets/equipo/camo_%s.webp" % id)
		at.region = Rect2(0, 0, 330, 250)
		var tr := TextureRect.new()
		tr.texture = at
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.modulate = Color.WHITE if mia else Color(0.45, 0.45, 0.45)
		tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
		c.add_child(tr)
		if not mia:
			var pr := Label.new()
			pr.text = "%d" % int(EQUIPO.telas().telas[id].precio)
			pr.add_theme_font_size_override("font_size", 14)
			pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			pr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			pr.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			c.add_child(pr)
		c.tap = func():
			var n := str(EQUIPO.telas().telas[id].nombre)
			if EQUIPO.tiene_tela(id):
				EQUIPO.elegir_tela(id)
				_inspect = ""
			elif _comprar == id:                                  # segundo toque: se compra
				_comprar = ""
				_inspect = "Compraste la tela %s." % n if EQUIPO.elegir_tela(id) else "No te alcanzan los créditos para %s." % n
			else:
				_comprar = id
				_inspect = "%s: %d CR. Tocala otra vez para comprarla." % [n, int(EQUIPO.telas().telas[id].precio)]
			_mark_dirty()
		f.add_child(c)
	return v

var _comprar := ""

func _hint(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", MUTED)
	return l
