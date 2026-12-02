class_name RaidInventory
extends Control
## INVENTARIO sobre el mapa (el juego sigue corriendo): al abrirlo la cámara se acerca al operador y lo muestra de frente, parado con su
## fusil y su mochila. A la izquierda, sus LESIONES: cada una con su gravedad y un botón CURAR que la trata directamente (la curación dura
## según la herida y se va aplicando de lo más grave a lo más leve); tocar el nombre de una lesión acerca la cámara y abre los rayos X
## en esa zona, con el daño real de su anatomía. A la derecha, las armas (tocar para empuñar) y los espacios de cinturón, chaleco y
## mochila: se arrastra para reacomodar y a TIRAR para descartar. El operador no se mueve mientras está abierto.

signal closed

const INK := Color(0.07, 0.07, 0.09)
const MUTED := Color(0.42, 0.44, 0.48)
const PANEL := Color(1, 1, 1, 0.95)
const SEV_COL := {"MORTAL": Color(0.8, 0.1, 0.08), "GRAVE": Color(0.9, 0.4, 0.1), "MODERADA": Color(0.85, 0.65, 0.1), "LEVE": Color(0.4, 0.6, 0.4)}
const PART_GROUP := {"leg": "fémur", "arm": "húmero", "hand": "huesos de la mano", "head": "cráneo", "breath": "pulmón"}

var player: Actor
var camera: SideCamera
var _icons: WeaponIcons
var _left: VBoxContainer
var _right: VBoxContainer
var _hot_layer: Control
var _info: Label
var _sel := -999                         ## idx de la herida elegida (−999 = ninguna: vista del operador de frente)
var _xray_all := false
var _wounds: Array = []
var _hots := {}                          ## idx → Hot
var _t := 0.0
var _dirty := true
var _prev_weapon := ""

class Hot extends Control:
	var selected := false
	func _init() -> void:
		custom_minimum_size = Vector2(30, 30)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c := size * 0.5
		var t := float(Time.get_ticks_msec() % 1200) / 1200.0
		draw_circle(c, 9.0 + 8.0 * t, Color(0.9, 0.1, 0.08, 0.35 * (1.0 - t)))
		draw_circle(c, 9.0, Color(0.9, 0.12, 0.1, 0.9))
		draw_arc(c, 10.0, 0, TAU, 20, Color(1, 0.85, 0.2) if selected else Color.WHITE, 2.0)
	func _process(_d: float) -> void:
		queue_redraw()

func setup(p: Actor, cam: SideCamera) -> void:
	player = p
	camera = cam

func _ready() -> void:
	theme = UiTheme.make()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_icons = WeaponIcons.new()
	add_child(_icons)
	_icons.ready_icon.connect(func(_i): _dirty = true)
	_hot_layer = Control.new()
	_hot_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hot_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_hot_layer)
	_left = _panel(true)
	_right = _panel(false)
	_info = Label.new()
	_info.add_theme_font_size_override("font_size", 14)
	_info.add_theme_color_override("font_color", Color.WHITE)
	_info.add_theme_color_override("font_outline_color", Color.BLACK)
	_info.add_theme_constant_override("outline_size", 5)
	_info.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_info.position.y -= 70
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_info)
	var close := Button.new()
	close.text = "✕  CERRAR"
	close.custom_minimum_size = Vector2(130, 44)
	close.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	close.position.y += 8
	close.pressed.connect(func(): closed.emit())
	add_child(close)
	Carry.sync_layout(player)
	# el operador guarda el arma (cuelga de la mochila) para verse limpio, sin el fusil delante
	_prev_weapon = player.current
	if player.current in ["primary", "back", "secondary"]:
		player.equip("fists")
	_cam_front()
	_rebuild()

func _panel(left: bool) -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UiTheme.box(PANEL, 10, INK, 1))
	pc.anchor_top = 0.0
	pc.anchor_bottom = 1.0
	pc.anchor_left = 0.0 if left else 1.0
	pc.anchor_right = 0.0 if left else 1.0
	pc.offset_left = 10.0 if left else -350.0
	pc.offset_right = 350.0 if left else -10.0
	pc.offset_top = 10.0
	pc.offset_bottom = -10.0
	add_child(pc)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pc.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	sc.add_child(v)
	return v

func close() -> void:
	if _prev_weapon in ["primary", "back", "secondary"] and player.weapons.has(_prev_weapon) and player.current == "fists":
		player.equip(_prev_weapon)
	var sa := AnatomyBody.for_actor(player)
	if sa and sa.available:
		sa.hide_all()
	if camera and is_instance_valid(camera):
		camera.release_override()

func _process(d: float) -> void:
	_t += d
	if _t > 0.3 or _dirty:
		_t = 0.0
		_dirty = false
		_rebuild()
	for idx in _hots:
		var h: Hot = _hots[idx]
		var wp: Vector3 = h.get_meta("wp")
		h.position = camera.unproject_position(wp) - h.size * 0.5
		h.visible = not camera.is_position_behind(wp)

# ------------------------------------------------------------------ cámara y rayos X

func _cam_front() -> void:
	var p := player.global_position
	camera.override_target(p + Vector3(player.facing * 1.7, 1.25, 4.4), p + Vector3(0, 0.95, 0), 36.0)

func _group_of(w: Dictionary, sa: AnatomyBody) -> String:
	var node := sa.find_group(str(w.label).split(" / ")[0])
	if node == "" and PART_GROUP.has(str(w.kind)):
		node = sa.find_group(str(PART_GROUP[str(w.kind)]))
	return node

func _select(w) -> void:
	_sel = int(w.idx) if w is Dictionary else -999
	_xray_all = false
	var sa := AnatomyBody.for_actor(player)
	if not (w is Dictionary) or not sa.available:
		sa.hide_all()
		_cam_front()
		_clear_hots()
		return
	var node := _group_of(w, sa)
	if node == "" or not sa.groups.has(node):
		_info.text = "No se ve en los rayos X"
		return
	var pos: Vector3 = sa.wounds[node][-1].pos if sa.wounds.has(node) and not (sa.wounds[node] as Array).is_empty() else sa.groups[node].center
	var wp := sa.bind_to_world(node, pos)
	camera.override_target(wp + Vector3(player.facing * 0.3, 0.12, 1.5), wp, 26.0)
	sa.show_xray([{"node": node, "pos": pos}], 9999.0, false, 0.17)
	_clear_hots()
	var h := Hot.new()
	h.selected = true
	h.set_meta("wp", wp)
	_hot_layer.add_child(h)
	_hots[int(w.idx)] = h

func _show_all() -> void:
	_sel = -999
	var sa := AnatomyBody.for_actor(player)
	_clear_hots()
	if not sa.available:
		return
	var zl: Array = []
	for w in _wounds:
		var node := _group_of(w, sa)
		if node == "" or not sa.groups.has(node):
			continue
		var pos: Vector3 = sa.wounds[node][-1].pos if sa.wounds.has(node) and not (sa.wounds[node] as Array).is_empty() else sa.groups[node].center
		if zl.size() < 4 and not zl.any(func(q): return q.node == node):
			zl.append({"node": node, "pos": pos})
		if _hots.size() < 8:
			var h := Hot.new()
			h.set_meta("wp", sa.bind_to_world(node, pos))
			_hot_layer.add_child(h)
			_hots[int(w.idx)] = h
	sa.show_xray(zl, 9999.0, false, 0.3)
	var p := player.global_position
	camera.override_target(p + Vector3(player.facing * 0.9, 1.25, 2.1), p + Vector3(0, 1.1, 0), 30.0)
	_xray_all = true

func _clear_hots() -> void:
	for k in _hots:
		(_hots[k] as Control).queue_free()
	_hots.clear()

# ------------------------------------------------------------------ paneles

func _lbl(t: String, size := 15, col := INK) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _rebuild() -> void:
	if player == null or not is_instance_valid(player):
		return
	Carry.sync_layout(player)
	_wounds = player.injuries.wounds()
	_build_left()
	_build_right()

func _build_left() -> void:
	for c in _left.get_children():
		c.queue_free()
	_left.add_child(_lbl("LESIONES", 24))
	var k := clampf(player.health / maxf(player.max_health, 1.0), 0.0, 1.0)
	_left.add_child(_bar("SALUD  %d / %d" % [int(maxf(player.health, 0.0)), int(player.max_health)], k, Color(0.25, 0.7, 0.35).lerp(Color(0.85, 0.2, 0.15), 1.0 - clampf(k * 1.5, 0, 1))))
	if player.injuries.bleeding > 0.0:
		_left.add_child(_lbl("Sangrado %.1f por segundo" % player.injuries.bleeding, 14, SEV_COL["MORTAL"]))
	if player.action_progress >= 0.0:
		_left.add_child(_bar("CURANDO…", player.action_progress, Color(0.3, 0.5, 0.78)))
	if _wounds.is_empty():
		_left.add_child(_lbl("Sin lesiones. Estás bien.", 15, MUTED))
	var healing := player.state == Actor.State.ACTION
	for w in _wounds:
		_left.add_child(_wound_row(w, healing))
	var sep := HSeparator.new()
	_left.add_child(sep)
	var q := Button.new()
	q.text = "CURACIÓN RÁPIDA"
	q.disabled = player._pick_medical() == "" or healing
	q.pressed.connect(func():
		if not player.quick_heal():
			_info.text = "Nada para curar con lo que llevás"
		_dirty = true)
	_left.add_child(q)
	var v := Button.new()
	v.text = "VER LESIONES (RAYOS X)" if not _xray_all else "VER AL OPERADOR"
	v.disabled = _wounds.is_empty()
	v.pressed.connect(func():
		if _xray_all or _sel != -999:
			_select(null)
			_xray_all = false
		else:
			_show_all()
		_dirty = true)
	_left.add_child(v)
	if _sel != -999:
		var b := Button.new()
		b.text = "VER TODO EL CUERPO"
		b.pressed.connect(func():
			_show_all()
			_dirty = true)
		_left.add_child(b)

func _bar(text: String, frac: float, col: Color) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.add_child(_lbl(text, 14))
	var b := Control.new()
	b.custom_minimum_size = Vector2(0, 10)
	b.draw.connect(func():
		b.draw_rect(Rect2(Vector2.ZERO, b.size), Color(0.88, 0.89, 0.91))
		b.draw_rect(Rect2(Vector2.ZERO, Vector2(b.size.x * clampf(frac, 0, 1), b.size.y)), col)
		b.draw_rect(Rect2(Vector2.ZERO, b.size), INK, false, 1.0))
	v.add_child(b)
	return v

func _wound_row(w: Dictionary, healing: bool) -> Control:
	var box := VBoxContainer.new()
	var nm := Button.new()
	var sevn := Injuries.severity_name(float(w.sev))
	nm.text = "%s · %s" % [sevn, str(w.label).capitalize()]
	nm.alignment = HORIZONTAL_ALIGNMENT_LEFT
	nm.add_theme_font_size_override("font_size", 13)
	nm.add_theme_color_override("font_color", SEV_COL[sevn])
	nm.add_theme_color_override("font_hover_color", SEV_COL[sevn])
	nm.toggle_mode = true
	nm.button_pressed = int(w.idx) == _sel
	nm.pressed.connect(func():
		_select(w)
		_dirty = true)
	box.add_child(nm)
	var row := HBoxContainer.new()
	box.add_child(row)
	var mb := Control.new()
	mb.custom_minimum_size = Vector2(110, 8)
	mb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var frac := clampf(float(w.sev) / 6.0, 0.05, 1.0)
	mb.draw.connect(func():
		mb.draw_rect(Rect2(Vector2.ZERO, mb.size), Color(0.88, 0.89, 0.91))
		mb.draw_rect(Rect2(Vector2.ZERO, Vector2(mb.size.x * frac, mb.size.y)), SEV_COL[sevn]))
	row.add_child(mb)
	var why := player.why_not_heal(w)
	var cure := Button.new()
	cure.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cure.add_theme_font_size_override("font_size", 13)
	if why == "":
		var it := player._item_for_wound(w)
		cure.text = "CURAR · %s" % str(Inventory.def(it).get("name", it))
		cure.disabled = healing
		cure.pressed.connect(func():
			var msg := player.heal_wound(w)
			if msg != "":
				_info.text = msg
			_dirty = true)
	else:
		cure.text = why
		cure.disabled = true
	row.add_child(cure)
	return box

func _build_right() -> void:
	for c in _right.get_children():
		c.queue_free()
	_right.add_child(_lbl("EQUIPO", 24))
	var wr := HBoxContainer.new()
	wr.add_theme_constant_override("separation", 6)
	_right.add_child(wr)
	for slot in ["primary", "back", "secondary"]:
		var cell := StashScreen.Cell.new(Vector2(98, 62))
		var w = player.weapons.get(slot)
		cell.caption = {"primary": "PRINCIPAL", "back": "ESPALDA", "secondary": "PISTOLA"}[slot]
		cell.selected = _prev_weapon == slot
		if w is Firearm:
			cell.icon = _icons.get_icon(w.id)
			cell.payload = {"t": "wslot", "slot": slot}
			cell.tap = func():
				_prev_weapon = slot                  # al cerrar el inventario se empuña ésta
				_info.text = "Al cerrar empuñás: %s" % str(w.stats.name)
				_dirty = true
		wr.add_child(cell)
	var w2 = player.weapons.get(_prev_weapon)
	if w2 is Firearm:
		_right.add_child(_lbl("%s · %d | %d · %s" % [str(w2.stats.name), w2.mag, w2.reserve, Ammo.label(w2.id, w2.ammo_type)], 13, MUTED))
	for kind in ["belt", "vest", "pack"]:
		_right.add_child(_container(kind))
	var trash := StashScreen.Cell.new(Vector2(0, 40))
	trash.empty_hint = "SOLTÁ AQUÍ PARA TIRAR (objetos y armas)"
	trash.accept = func(d: Dictionary) -> bool: return str(d.get("t", "")) in ["slot", "wslot"]
	trash.drop = func(d: Dictionary):
		var msg := Carry.drop_weapon(player, str(d.slot)) if str(d.t) == "wslot" else Carry.discard(player, str(d.kind), int(d.i))
		if str(d.t) == "wslot" and _prev_weapon == str(d.slot):
			_prev_weapon = ""
		if msg != "":
			_info.text = msg
		_dirty = true
	_right.add_child(trash)
	_right.add_child(_lbl("Arrastrá para reacomodar · doble toque usa un consumible. Cinturón y chaleco = uso rápido.", 12, MUTED))

func _container(kind: String) -> Control:
	var v := VBoxContainer.new()
	var n := Profile.slots_of(kind)
	var arr: Array = player.layout.get(kind, [])
	var used := 0
	for e in arr:
		if e is Dictionary:
			used += 1
	v.add_child(_lbl("%s · %d de %d%s" % [Gear.KIND_NAME[kind], used, n, "  (rápido)" if kind != "pack" else ""], 13))
	var g := HFlowContainer.new()
	g.add_theme_constant_override("h_separation", 4)
	g.add_theme_constant_override("v_separation", 4)
	v.add_child(g)
	for i in n:
		var c := StashScreen.Cell.new(Vector2(54, 54))
		var e = arr[i] if i < arr.size() else null
		if e is Dictionary:
			var id := str(e.id)
			c.icon = _icon(id)
			c.count = int(e.n)
			c.payload = {"t": "slot", "kind": kind, "i": i, "id": id}
			var medical := str(Inventory.def(id).get("type", "")) == "medico"
			if medical and player.charge.has(id):
				c.caption = "%d%%" % int(round(player.charge_fraction(id) * 100.0))      # unidad empezada: lo que le queda
			c.tap = func(): _info.text = "%s ×%d" % [_name(id), int(e.n)]
			c.dbl = func():
				if medical:
					player.use_medical(id)
				elif id.begins_with("g_"):
					player.grenade_kind = id.substr(2)
					_info.text = "Granada elegida: %s" % _name(id)
				elif str(Inventory.def(id).get("type", "")) == "arma":
					_swap_in_weapon(id)
				_dirty = true
		c.accept = func(d: Dictionary) -> bool: return str(d.get("t", "")) == "slot"
		var kk := kind
		var ii := i
		c.drop = func(d: Dictionary):
			Carry.layout_move(player, str(d.kind), int(d.i), kk, ii)
			_dirty = true
		g.add_child(c)
	return v

## Una pistola guardada en la mochila pasa a su puesto (la que estaba ahí vuelve a la mochila). Las armas largas no van en la mochila.
func _swap_in_weapon(id: String) -> void:
	var wid := str(Inventory.def(id).get("weapon", ""))
	if wid == "" or not Firearm.all_stats().has(wid) or str(Firearm.all_stats()[wid].hold) != "pistol":
		return
	if not player.inventory.remove(id):
		return
	var old = player.weapons.get("secondary")
	if old is Firearm:
		player.inventory.add("w_" + (old as Firearm).id, 1)
	player.give_weapon("secondary", wid)
	player.equip("fists")
	_prev_weapon = "secondary"
	_info.text = "Cambiaste a %s (al cerrar la empuñás)" % str(Firearm.all_stats()[wid].name)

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
