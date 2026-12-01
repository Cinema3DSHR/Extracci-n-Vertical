class_name Loadout
extends Control
## EQUIPO: lo que se lleva a la partida. Arriba, el arma principal y la secundaria (con la mejora de cargador) y los tres
## contenedores —mochila, chaleco y cinturón— con sus espacios y lo que va en cada uno. Abajo, el depósito: con − y + se elige
## cuántos consumibles y granadas se llevan. Cada espacio guarda un apilado de un solo tipo (la munición, 100 cartuchos por espacio).
## Los consumibles y las granadas ocupan primero el cinturón y el chaleco (uso rápido), el resto va a la mochila.

signal closed

const PAPER := Color(0.97, 0.97, 0.96)
const INK := Color(0.07, 0.07, 0.09)
var _body: VBoxContainer
var _view: SubViewportContainer

func _ready() -> void:
	theme = UiTheme.make()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UiTheme.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var sc := ScrollContainer.new()
	sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
	add_child(sc)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 10)
	sc.add_child(_body)
	Profile.changed.connect(_build)
	_build()

# ------------------------------------------------------------------ datos

static func icon(id: String) -> Texture2D:
	var ic := str(Inventory.def(id).get("icon", id))
	if id.begins_with("ammo:"):
		ic = id.get_slice(":", 1)
	var path := "res://assets/icons/%s.png" % ic
	return load(path) if ResourceLoader.exists(path) else null

static func ammo_icon(weapon_id: String) -> String:
	var k := Ammo.caliber_key(weapon_id)
	if Ammo.is_shotgun(weapon_id):
		return "ammo_shotgun_buckshot"
	if k.begins_with("127") or k.begins_with("338") or k.begins_with("762"):
		return "ammo_127_ap"
	if k.begins_with("9") or k.begins_with("45") or k.begins_with("38") or k.begins_with("357") or k.begins_with("22"):
		return "ammo_9mm_common"
	return "ammo_556_common"

## Apilados del equipo que sale a la partida: {shown: [{id, n, icon}] (uno por espacio, en orden de acomodo), total: espacios que
## pide todo}. Si no entra todo, se recortan primero los consumibles del depósito (la munición del arma y el equipo base tienen prioridad).
static func stacks() -> Dictionary:
	var quick: Array = []
	var base: Array = []
	var add := func(dst: Array, id: String, n: int, st: int, ic: String):
		var left := n
		while left > 0:
			var k := mini(left, st)
			dst.append({"id": id, "n": k, "icon": ic})
			left -= k
	for g in Profile.START_GRENADES:
		add.call(quick, "g_" + g, int(Profile.START_GRENADES[g]), 2, "g_" + g)
	var sup: Array = []
	for e in Profile.SHOP:
		var id := str(e[0])
		add.call(sup, id, Profile.planned(id), Carry.stack_of(id), id)
	add.call(base, "mine", 2, 2, "mine")
	for slot in ["primary", "secondary"]:
		var wid := str(Profile.equipped.get(slot, ""))
		if wid == "":
			continue
		var per := int(round(float(Firearm.all_stats()[wid].mag) * (1.0 + 0.2 * Profile.mag_level(wid)))) * (8 if Ammo.is_shotgun(wid) else 5)
		for t in Ammo.TYPE_ORDER:
			add.call(base, "ammo:" + ammo_icon(wid), mini(Profile.rounds(wid, t), per), Carry.AMMO_STACK, "ammo:" + ammo_icon(wid))
	var total := quick.size() + sup.size() + base.size()
	var room := maxi(Profile.slots_total() - quick.size() - base.size(), 0)
	return {"shown": sup.slice(0, room) + quick + base, "total": total}

# ------------------------------------------------------------------ interfaz

func _label(text: String, size := 18, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func _card() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiTheme.box(Color.WHITE, 10, INK, 1))
	return p

func _build() -> void:
	for c in _body.get_children():
		c.queue_free()
	var head := HBoxContainer.new()
	_body.add_child(head)
	var t := _label("EQUIPO", 38)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	head.add_child(_label("%d CR" % Profile.credits, 26))
	# armas
	var wrow := HBoxContainer.new()
	wrow.add_theme_constant_override("separation", 10)
	_body.add_child(wrow)
	for slot in ["primary", "secondary"]:
		wrow.add_child(_weapon_card(slot))
	# contenedores
	var st_all := stacks()
	var all: Array = st_all.shown
	var cap := Profile.slots_total()
	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 10)
	_body.add_child(crow)
	var idx := 0
	for c in [["belt", "CINTURÓN", int(Profile.BELT_SLOTS[Profile.belt_lvl]), Profile.belt_lvl],
			["vest", "CHALECO", int(Profile.VEST_SLOTS[Profile.vest_lvl]), Profile.vest_lvl],
			["pack", "MOCHILA", int(Profile.PACK_SLOTS[Profile.pack_lvl]), Profile.pack_lvl]]:
		var mine := all.slice(idx, idx + int(c[2]))
		idx += int(c[2])
		crow.add_child(_container_card(str(c[0]), str(c[1]), int(c[2]), int(c[3]), mine))
	var over: int = int(st_all.total) - cap
	var st := _label("Espacios: %d de %d usados%s" % [mini(all.size(), cap), cap, ("  ·  no entran %d apilados: se quedan en el depósito" % over) if over > 0 else ""], 20,
		Color(0.75, 0.15, 0.1) if over > 0 else UiTheme.MUTED)
	_body.add_child(st)
	# depósito
	_body.add_child(_label("DEPÓSITO · elegí cuánto llevar", 22, UiTheme.MUTED))
	var any := false
	for e in Profile.SHOP:
		var id := str(e[0])
		var have := int(Profile.supplies.get(id, 0))
		if have > 0:
			any = true
			_body.add_child(_supply_row(id, have, over))
	if not any:
		_body.add_child(_label("No tenés consumibles ni granadas guardados. Se compran en el MERCADO.", 16, UiTheme.MUTED))
	var back := Button.new()
	back.text = "VOLVER"
	back.custom_minimum_size = Vector2(0, 46)
	back.pressed.connect(func(): closed.emit())
	_body.add_child(back)

func _weapon_card(slot: String) -> Control:
	var wid := str(Profile.equipped.get(slot, ""))
	var p := _card()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	p.add_child(v)
	v.add_child(_label("PRINCIPAL" if slot == "primary" else "SECUNDARIA", 14, UiTheme.MUTED))
	var h := HBoxContainer.new()
	v.add_child(h)
	var prev := Button.new()
	prev.text = "◀"
	prev.pressed.connect(func(): _cycle(slot, -1))
	h.add_child(prev)
	var nm := _label(str(Firearm.all_stats()[wid].name) if wid != "" else "—", 22)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(nm)
	var nxt := Button.new()
	nxt.text = "▶"
	nxt.pressed.connect(func(): _cycle(slot, 1))
	h.add_child(nxt)
	if wid != "":
		var lv := Profile.mag_level(wid)
		var base := int(Firearm.all_stats()[wid].mag)
		v.add_child(_label("Cargador: %d cartuchos  (nivel %d de 3)" % [int(round(base * (1.0 + 0.2 * lv))), lv], 16))
		var b := Button.new()
		if lv >= 3:
			b.text = "CARGADOR AL MÁXIMO"
			b.disabled = true
		else:
			b.text = "MEJORAR CARGADOR · %d CR → %d" % [int(Profile.MAG_PRICE[lv + 1]), int(round(base * (1.0 + 0.2 * (lv + 1))))]
			b.disabled = Profile.credits < int(Profile.MAG_PRICE[lv + 1])
			b.pressed.connect(func(): Profile.buy_mag(wid))
		v.add_child(b)
	return p

func _cycle(slot: String, dir: int) -> void:
	var cands: Array = []
	for id in Profile.owned:
		if Profile.slot_for(str(id)) == slot:
			cands.append(id)
	if cands.is_empty():
		return
	var i := cands.find(Profile.equipped.get(slot, ""))
	Profile.equip(str(cands[(i + dir + cands.size()) % cands.size()]))

func _container_card(kind: String, title: String, slots: int, lvl: int, mine: Array) -> Control:
	var p := _card()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	p.add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	var tr := TextureRect.new()
	tr.texture = icon("%s_%d" % [kind, lvl])
	tr.custom_minimum_size = Vector2(86, 86)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(tr)
	var tv := VBoxContainer.new()
	h.add_child(tv)
	tv.add_child(_label(title, 20))
	tv.add_child(_label("Nivel %d · %d espacios" % [lvl, slots], 15, UiTheme.MUTED))
	var g := GridContainer.new()
	g.columns = 6
	g.add_theme_constant_override("h_separation", 4)
	g.add_theme_constant_override("v_separation", 4)
	v.add_child(g)
	for i in slots:
		var cell := PanelContainer.new()
		cell.custom_minimum_size = Vector2(44, 44)
		cell.add_theme_stylebox_override("panel", UiTheme.box(Color(0.93, 0.94, 0.96), 6, Color(0.7, 0.72, 0.78), 1))
		if i < mine.size():
			var s: Dictionary = mine[i]
			var ic := TextureRect.new()
			ic.custom_minimum_size = Vector2(36, 36)
			ic.texture = icon(str(s.icon))
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			cell.add_child(ic)
			var n := _label("%d" % int(s.n), 12)
			n.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			cell.add_child(n)
		g.add_child(cell)
	return p

func _supply_row(id: String, have: int, over: int) -> Control:
	var d := Inventory.def(id)
	var p := _card()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	var tr := TextureRect.new()
	tr.texture = icon(id)
	tr.custom_minimum_size = Vector2(48, 48)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(tr)
	var nm := _label(str(d.get("name", id)), 20)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(nm)
	var cur := Profile.planned(id)
	var minus := Button.new()
	minus.text = "−"
	minus.custom_minimum_size = Vector2(48, 42)
	minus.disabled = cur <= 0
	minus.pressed.connect(func():
		Profile.plan[id] = cur - 1
		Profile.save()
		Profile.changed.emit())
	h.add_child(minus)
	h.add_child(_label("%d / %d" % [cur, have], 22))
	var plus := Button.new()
	plus.text = "+"
	plus.custom_minimum_size = Vector2(48, 42)
	var st := Carry.stack_of(id)
	var needs_slot := cur % st == 0                  # el siguiente cae en un espacio nuevo
	plus.disabled = cur >= have or (needs_slot and int(stacks().total) >= Profile.slots_total())
	plus.pressed.connect(func():
		Profile.plan[id] = cur + 1
		Profile.save()
		Profile.changed.emit())
	h.add_child(plus)
	return p
