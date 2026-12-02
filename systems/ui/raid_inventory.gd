class_name RaidInventory
extends Control
## INVENTARIO de la partida: el operador real a la izquierda con su salud y los RAYOS X en cada zona dañada (huesos y órganos rotos,
## copiados de su anatomía), y a la derecha los espacios de cinturón, chaleco y mochila con lo que lleva. Se toca una zona dañada
## (o se arrastra un consumible encima) para curarla; se arrastra entre espacios para reacomodar o a «TIRAR» para descartar.
## Lo que queda en cinturón y chaleco es lo de uso rápido de la barra de abajo.

signal closed
signal use_item(id: String)

const INK := Color(0.07, 0.07, 0.09)
const MUTED := Color(0.42, 0.44, 0.48)
const PART_GROUP := {"pierna": "fémur", "brazo": "húmero", "mano": "huesos de la mano", "cabeza": "cráneo"}

var player: Actor
var _stage: OperatorStage
var _hot: Control
var _grid_box: VBoxContainer
var _info: Label
var _health: Control
var _inj_box: VBoxContainer
var _zone_box: VBoxContainer
var _status := ""
var _dirty := false
var _zone_sel := -1
var _zones: Array = []              ## [{label, node, item, text}] zonas dañadas con su grupo de anatomía

class Hot extends Control:
	var cb: Callable
	var accept: Callable
	var drop: Callable
	var selected := false
	func _init() -> void:
		custom_minimum_size = Vector2(34, 34)
		mouse_filter = Control.MOUSE_FILTER_STOP
	func _draw() -> void:
		var c := size * 0.5
		var t := float(Time.get_ticks_msec() % 1200) / 1200.0
		draw_circle(c, 10.0 + 8.0 * t, Color(0.9, 0.1, 0.08, 0.35 * (1.0 - t)))
		draw_circle(c, 10.0, Color(0.9, 0.12, 0.1, 0.9))
		draw_arc(c, 11.0, 0, TAU, 20, Color.WHITE if not selected else Color(1, 0.85, 0.2), 2.0)
		draw_string(get_theme_default_font(), c + Vector2(-3.5, 5), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
	func _process(_d: float) -> void:
		queue_redraw()
	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and cb.is_valid():
			cb.call()
	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return accept.is_valid() and data is Dictionary and bool(accept.call(data))
	func _drop_data(_at: Vector2, data: Variant) -> void:
		if drop.is_valid():
			drop.call(data)

func setup(p: Actor) -> void:
	player = p

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UiTheme.make()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(UiTheme.BG.r, UiTheme.BG.g, UiTheme.BG.b, 0.98)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	root.add_theme_constant_override("separation", 8)
	add_child(root)
	var top := HBoxContainer.new()
	root.add_child(top)
	var t := Label.new()
	t.text = "INVENTARIO"
	t.add_theme_font_size_override("font_size", 30)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(t)
	var back := Button.new()
	back.text = "CONTINUAR"
	back.custom_minimum_size = Vector2(160, 0)
	back.pressed.connect(func(): closed.emit())
	top.add_child(back)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	root.add_child(body)
	# --- operador con rayos X
	var lp := PanelContainer.new()
	lp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lp.size_flags_stretch_ratio = 4.0
	lp.add_theme_stylebox_override("panel", UiTheme.box(Color(1, 1, 1, 0.96), 10, INK, 1))
	body.add_child(lp)
	var lv := VBoxContainer.new()
	lp.add_child(lv)
	_health = Control.new()
	_health.custom_minimum_size = Vector2(0, 44)
	_health.draw.connect(_draw_health)
	lv.add_child(_health)
	var sv := Control.new()
	sv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sv.clip_contents = true
	lv.add_child(sv)
	_stage = OperatorStage.new()
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sv.add_child(_stage)
	_hot = Control.new()
	_hot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sv.add_child(_hot)
	_inj_box = VBoxContainer.new()
	_inj_box.add_theme_constant_override("separation", 3)
	lv.add_child(_inj_box)
	# --- contenedores
	var rp := PanelContainer.new()
	rp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rp.size_flags_stretch_ratio = 5.0
	rp.add_theme_stylebox_override("panel", UiTheme.box(Color(1, 1, 1, 0.96), 10, INK, 1))
	body.add_child(rp)
	_grid_box = VBoxContainer.new()
	_grid_box.add_theme_constant_override("separation", 8)
	rp.add_child(_grid_box)
	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.add_theme_font_size_override("font_size", 14)
	_info.add_theme_color_override("font_color", MUTED)
	root.add_child(_info)
	await get_tree().process_frame
	_stage.hold("")
	_stage.focus(1.02, 3.3)
	_copy_anatomy()
	_rebuild()
	# la anatomía de la vista se abre un par de cuadros después, cuando el esqueleto ya está en su lugar
	await get_tree().create_timer(0.3).timeout
	_open_xray()

func _process(_d: float) -> void:
	if _health:
		_health.queue_redraw()

func _mark_dirty() -> void:
	if not _dirty:
		_dirty = true
		_rebuild.call_deferred()

# ------------------------------------------------------------------ salud y rayos X

func _draw_health() -> void:
	var f := get_theme_default_font()
	var k := clampf(player.health / maxf(player.max_health, 1.0), 0.0, 1.0)
	_health.draw_string(f, Vector2(4, 16), "SALUD  %d / %d" % [int(maxf(player.health, 0.0)), int(player.max_health)], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)
	if player.injuries.bleeding > 0.0:
		_health.draw_string(f, Vector2(_health.size.x - 150, 16), "SANGRADO %.1f/s" % player.injuries.bleeding, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.8, 0.1, 0.08))
	_health.draw_rect(Rect2(4, 24, _health.size.x - 8, 12), Color(0.88, 0.89, 0.91))
	_health.draw_rect(Rect2(4, 24, (_health.size.x - 8) * k, 12), Color(0.25, 0.7, 0.35).lerp(Color(0.85, 0.2, 0.15), 1.0 - clampf(k * 1.5, 0, 1)))
	_health.draw_rect(Rect2(4, 24, _health.size.x - 8, 12), INK, false, 1.0)

## Pasa a la anatomía del operador de la vista las heridas y huesos rotos del jugador (mismo personaje, mismo espacio de enlace).
func _copy_anatomy() -> void:
	var pa := AnatomyBody.for_actor(player)
	var sa := AnatomyBody.for_actor(_stage.op)
	if not pa.available or not sa.available:
		return
	sa.wounds = pa.wounds.duplicate(true)
	sa.broken = pa.broken.duplicate(true)
	sa.break_hits = pa.break_hits.duplicate(true)

func _group_for(z: Dictionary, sa: AnatomyBody) -> String:
	var label := str(z.text)
	var node := sa.find_group(label.split(" / ")[0])
	if node == "" and PART_GROUP.has(str(z.zone)):
		node = sa.find_group(str(PART_GROUP[str(z.zone)]))
	return node

func _open_xray() -> void:
	if not is_inside_tree():
		return
	var sa := AnatomyBody.for_actor(_stage.op)
	_zones.clear()
	for c in _hot.get_children():
		c.queue_free()
	if not sa.available:
		return
	var zl: Array = []
	var i := 0
	for z in player.injuries.zones():
		var node := _group_for(z, sa)
		if node == "" or not sa.groups.has(node):
			continue
		var pos: Vector3 = sa.wounds[node][-1].pos if sa.wounds.has(node) and not (sa.wounds[node] as Array).is_empty() else sa.groups[node].center
		var entry := {"label": str(z.text), "node": node, "item": str(z.item), "zone": str(z.zone), "pos": pos}
		_zones.append(entry)
		if zl.size() < 4 and not zl.any(func(q): return q.node == node):
			zl.append({"node": node, "pos": pos})
		var idx := i
		var h := Hot.new()
		h.cb = func(): _select_zone(idx)
		h.accept = func(d: Dictionary) -> bool: return str(d.get("t", "")) == "slot" and str(Inventory.def(str(d.get("id", ""))).get("type", "")) == "medico"
		h.drop = func(d: Dictionary): _apply(str(d.id))
		_hot.add_child(h)
		entry["hot"] = h
		i += 1
	if not zl.is_empty():
		sa.show_xray(zl, 9999.0, false, 0.3)
	_place_hotspots()
	_rebuild_injuries()

func _place_hotspots() -> void:
	var sa := AnatomyBody.for_actor(_stage.op)
	var placed: Array = []
	for e in _zones:
		var h: Hot = e.hot
		var wp := sa.bind_to_world(str(e.node), e.pos)
		var pt := _stage.project(wp)
		var tries := 0
		while tries < 8 and placed.any(func(q): return q.distance_to(pt) < 26.0):      # separa los puntos que caen juntos
			pt += Vector2(30.0 if tries % 2 == 0 else -30.0, -14.0 * (tries / 2 + 1))
			tries += 1
		placed.append(pt)
		h.position = pt - h.size * 0.5
		var zi := _zones.find(e)
		h.selected = zi == _zone_sel
		h.visible = (zi == _zone_sel) if _zone_sel >= 0 else zi < 8        # de cerca sólo la zona elegida; de lejos las primeras 8

func _select_zone(i: int) -> void:
	_zone_sel = i
	var e: Dictionary = _zones[i]
	var it := str(e.item)
	var have := player.inventory.count(it)
	var detail := ""
	for t in player.injuries.log:                          # lo que realmente pasó (de la anatomía del juego)
		if str(e.label).split(" ")[0] in str(t).to_lower():
			detail = str(t)
	_status = "%s%s\nSe trata con %s (%d)" % [str(e.label).capitalize(), (": " + detail) if detail != "" else "", str(Inventory.def(it).get("name", it)), have]
	_focus_zone(i)
	_rebuild_injuries()

## Acerca la cámara a la zona y abre los rayos X sólo ahí (con todo el daño real: heridas, huesos partidos, órganos).
func _focus_zone(i: int) -> void:
	var sa := AnatomyBody.for_actor(_stage.op)
	var e: Dictionary = _zones[i]
	var wp := sa.bind_to_world(str(e.node), e.pos)
	_stage.focus_world(wp, 1.5)
	var zl: Array = [{"node": str(e.node), "pos": e.pos}]
	for k in _zones.size():                                # otras heridas pegadas a esa zona entran en la misma ventana
		if k != i and zl.size() < 4:
			var o: Dictionary = _zones[k]
			if sa.bind_to_world(str(o.node), o.pos).distance_to(wp) < 0.22 and str(o.node) != str(e.node):
				zl.append({"node": str(o.node), "pos": o.pos})
	sa.show_xray(zl, 9999.0, false, 0.17)
	_place_hotspots_later()

func _focus_all() -> void:
	_zone_sel = -1
	_status = ""
	_stage.focus(1.02, 3.3)
	_open_xray()

func _place_hotspots_later() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_place_hotspots()

func _apply(id: String) -> void:
	use_item.emit(id)

func _rebuild_injuries() -> void:
	for c in _inj_box.get_children():
		c.queue_free()
	if _zone_box:
		for c in _zone_box.get_children():
			c.queue_free()
		var lt := Label.new()
		lt.text = "LESIONES (%d)" % _zones.size() if not _zones.is_empty() else "SIN LESIONES"
		lt.add_theme_font_size_override("font_size", 15)
		_zone_box.add_child(lt)
		for zi in _zones.size():
			var zz: Dictionary = _zones[zi]
			var zb := Button.new()
			var zit := str(zz.item)
			zb.text = "%s  →  %s" % [str(zz.label).capitalize(), str(Inventory.def(zit).get("name", zit))]
			zb.alignment = HORIZONTAL_ALIGNMENT_LEFT
			zb.add_theme_font_size_override("font_size", 13)
			zb.toggle_mode = true
			zb.button_pressed = zi == _zone_sel
			var zidx := zi
			zb.pressed.connect(func(): _select_zone(zidx))
			_zone_box.add_child(zb)
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 14)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.text = _status if _status != "" else ("Zonas dañadas: tocá el punto rojo del cuerpo." if not _zones.is_empty() else "Sin lesiones.")
	l.add_theme_color_override("font_color", MUTED if _zones.is_empty() or _status == "" else INK)
	_inj_box.add_child(l)
	if _zone_sel >= 0:
		var vb := Button.new()
		vb.text = "VER TODO EL CUERPO"
		vb.pressed.connect(_focus_all)
		_inj_box.add_child(vb)
	if _zone_sel >= 0 and _zone_sel < _zones.size():
		var it := str(_zones[_zone_sel].item)
		var b := Button.new()
		b.text = "APLICAR %s ×%d" % [str(Inventory.def(it).get("name", it)).to_upper(), player.inventory.count(it)]
		b.disabled = player.inventory.count(it) <= 0
		b.pressed.connect(func(): _apply(it))
		_inj_box.add_child(b)
	if player.health < player.max_health * 0.7 and player.inventory.count("inj_life") > 0:
		var b2 := Button.new()
		b2.text = "INYECCIÓN DE VIDA ×%d" % player.inventory.count("inj_life")
		b2.pressed.connect(func(): _apply("inj_life"))
		_inj_box.add_child(b2)

# ------------------------------------------------------------------ contenedores

func _rebuild() -> void:
	_dirty = false
	Carry.sync_layout(player)
	for c in _grid_box.get_children():
		c.queue_free()
	_grid_box.add_child(_weapons_row())
	for kind in ["belt", "vest", "pack"]:
		_grid_box.add_child(_container(kind))
	var tr := Cell_trash()
	_grid_box.add_child(tr)
	var zsc := ScrollContainer.new()
	zsc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	zsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_zone_box = VBoxContainer.new()
	_zone_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_zone_box.add_theme_constant_override("separation", 3)
	zsc.add_child(_zone_box)
	_grid_box.add_child(zsc)
	_rebuild_injuries()
	_info.text = "Arrastrá entre espacios para reacomodar · soltá en TIRAR para descartar · doble toque usa un consumible. Cinturón y chaleco = uso rápido."

func Cell_trash() -> Control:
	var c := StashScreen.Cell.new(Vector2(0, 44))
	c.empty_hint = "TIRAR AQUÍ"
	c.accept = func(d: Dictionary) -> bool: return str(d.get("t", "")) == "slot"
	c.drop = func(d: Dictionary):
		var msg := Carry.discard(player, str(d.kind), int(d.i))
		if msg != "":
			get_tree().call_group("hud", "toast", msg)
		_mark_dirty()
	return c

func _weapons_row() -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	for slot in ["primary", "secondary"]:
		var l := Label.new()
		var w = player.weapons.get(slot)
		l.text = "%s: %s" % ["PRINCIPAL" if slot == "primary" else "SECUNDARIA", ("%s  %d | %d  (%s)" % [str(w.stats.name), w.mag, w.reserve, Ammo.label(w.id, w.ammo_type)]) if w is Firearm else "—"]
		l.add_theme_font_size_override("font_size", 15)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
	return h

func _container(kind: String) -> Control:
	var v := VBoxContainer.new()
	var n := Profile.slots_of(kind)
	var arr: Array = player.layout.get(kind, [])
	var used := 0
	for e in arr:
		if e is Dictionary:
			used += 1
	var title := Label.new()
	title.text = "%s · %d de %d espacios%s" % [Gear.KIND_NAME[kind], used, n, "  (uso rápido)" if kind != "pack" else ""]
	title.add_theme_font_size_override("font_size", 15)
	v.add_child(title)
	var g := HFlowContainer.new()
	g.add_theme_constant_override("h_separation", 5)
	g.add_theme_constant_override("v_separation", 5)
	v.add_child(g)
	for i in n:
		var c := StashScreen.Cell.new(Vector2(58, 58))
		var e = arr[i] if i < arr.size() else null
		if e is Dictionary:
			var id := str(e.id)
			c.icon = _icon(id)
			c.count = int(e.n)
			c.payload = {"t": "slot", "kind": kind, "i": i, "id": id}
			var medical := str(Inventory.def(id).get("type", "")) == "medico"
			c.tap = func():
				_info.text = "%s ×%d" % [_name(id), int(e.n)]
			c.dbl = func():
				if medical:
					_apply(id)
				elif id.begins_with("g_"):
					player.grenade_kind = id.substr(2)
					_info.text = "Granada elegida: %s" % _name(id)
		c.accept = func(d: Dictionary) -> bool: return str(d.get("t", "")) == "slot"
		var kk := kind
		var ii := i
		c.drop = func(d: Dictionary):
			Carry.layout_move(player, str(d.kind), int(d.i), kk, ii)
			_mark_dirty()
		g.add_child(c)
	return v

func _name(id: String) -> String:
	if id.begins_with("ammo:"):
		return "Munición " + id.substr(5)
	return str(Inventory.def(id).get("name", id))

func _icon(id: String) -> Texture2D:
	var path := ""
	if id.begins_with("ammo:"):
		path = "res://assets/icons/ammo/%s.png" % id.substr(5)
	else:
		path = "res://assets/icons/%s.png" % str(Inventory.def(id).get("icon", id))
	return load(path) if ResourceLoader.exists(path) else null
