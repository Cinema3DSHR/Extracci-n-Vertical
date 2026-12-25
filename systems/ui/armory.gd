class_name Armory
extends Control
## ARMERÍA: catálogo de armas con el operador sosteniéndolas (cámara libre: girar, acercar, alejar), cartel con los datos del arma
## y, abajo, la munición que usa parada en 3D (estándar, trazante, punta hueca, perforante, incendiaria y punta de flor) con su precio
## y el botón de comprar. La munición sólo se puede comprar si ya se tiene el arma. Las barras se comparan con el arma que llevás puesta.

signal closed

const CLASSES := [["pistol", "PISTOLAS"], ["smg", "SUBFUSILES"], ["rifle", "FUSILES"], ["shotgun", "ESCOPETAS"], ["dmr", "TIRADOR"], ["sniper", "PRECISIÓN"]]
const K := preload("res://systems/ui/kit_ui.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const TIENDA := preload("res://systems/inventory/tienda.gd")
const INK := Color(0.93, 0.95, 0.97)          ## texto y líneas (sobre fondo noche)
const PAPER := Color(0.055, 0.07, 0.09)
const MUTED := Color(0.62, 0.68, 0.75)

var cls := "pistol"
var rapida := false                    ## abierta desde MI EQUIPO de las partidas rápidas: EQUIPAR la pone ahí y no toca lo que llevás a la extracción
var ambas := false                     ## abierta desde la portada: EQUIPAR la pone en los dos lados
const DOT := preload("res://systems/modes/dotacion.gd")
const BANCO := preload("res://systems/ui/banco_armas.gd")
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
var _svc: SubViewportContainer
var _hoja: Control                     ## el banco de piezas, encima
var _ammo_cols := {}
var _ammo_note: Label
# escenario 3D del operador
var _stage: SubViewport
var _cam: Camera3D
var _op: Actor
var _yaw := 14.0
var _pitch := 6.0
var _dist := 3.5
var _target := Vector3(0, 1.0, 0)
var _drag := false
var _touches := {}
var _pinch0 := 0.0
# vitrina de munición
var _avp: SubViewport
var _acam: Camera3D
var _aroot: Node3D
var _ammo_view: SubViewportContainer
var _tags: Node3D
var _tag_nodes := []        ## [{anchor, pos, caption, value, line}]

func _ready() -> void:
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

## El banco, encima: con un arma tuya cambia piezas; con una que no compraste, se la arma y se compra ahí mismo (y queda puesta).
func _abrir_banco() -> void:
	if _hoja:
		return
	_hoja = BANCO.hoja(self, sel, rapida, 0)
	var ba: Control = _hoja.get_node("Banco")
	ba.offset_top = 82
	ba.comprada.connect(func(id: String):
		sel = id
		_poner())
	var top := K.cabeza("PIEZAS" if Profile.has_weapon(sel) else "ARMAR Y COMPRAR", _cerrar_banco)
	top.anchor_right = 1.0
	top.offset_left = 30
	top.offset_right = -30
	top.offset_top = 16
	_hoja.add_child(top)
	_svc.visible = false                          # tapados no se dibujan
	_ammo_view.visible = false
	_refresh()
func _cerrar_banco() -> void:
	var id: String = _hoja.get_node("Banco").arma
	_hoja.queue_free()
	_hoja = null
	_svc.visible = true
	_ammo_view.visible = true
	_select(id if id != "" else sel)              # el operador la muestra como quedó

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
	K.fondo(self, "contenedores_adentro", 0.34)
	# escenario del operador (centro)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.anchor_left = 0.0
	svc.offset_left = 376
	svc.offset_right = -340
	svc.offset_top = 14
	svc.offset_bottom = -244
	svc.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(svc)
	_svc = svc
	_stage = SubViewport.new()
	_stage.own_world_3d = true
	_stage.transparent_bg = true
	_stage.msaa_3d = Viewport.MSAA_2X
	svc.add_child(_stage)
	_build_stage()
	var cam_btns := HBoxContainer.new()
	cam_btns.position = Vector2(392, 24)
	cam_btns.add_theme_constant_override("separation", 6)
	add_child(cam_btns)
	for d in [["", "mira", _focus_weapon], ["", "persona", _focus_body], ["−", "", func(): _zoom(0.25)], ["+", "", func(): _zoom(-0.25)]]:
		var b := K.boton(d[0], d[1], Vector2(54, 48), "", 24)
		b.pressed.connect(d[2])
		cam_btns.add_child(b)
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
	for c in CLASSES:
		var b := Button.new()
		b.text = c[1]
		b.toggle_mode = true
		b.clip_text = true
		b.custom_minimum_size = Vector2(104, 42)
		b.add_theme_font_size_override("font_size", 16)
		b.pressed.connect(func(): _set_class(str(c[0])))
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
	right.offset_bottom = -252
	right.offset_left = -364
	right.offset_right = -24
	right.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.84), 2, K.LINEA, 1, 16, 14))
	add_child(right)
	_card = VBoxContainer.new()
	_card.add_theme_constant_override("separation", 6)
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
	_btn_armada = K.boton("  ARMAR Y COMPRAR", "ajustes", Vector2(0, 50), "fuerte", 19)
	_btn_armada.pressed.connect(_abrir_banco)
	_card.add_child(_btn_armada)
	_btn_buy = K.boton("COMPRAR", "moneda", Vector2(0, 48), "", 18)
	_btn_buy.pressed.connect(func():
		if TIENDA.comprar_asi(sel, {}):
			Sfx.play_ui("ui_confirm", -6.0)
			_poner()
			_abrir_banco())                         # recién comprada: sus piezas ahí mismo
	_card.add_child(_btn_buy)
	_btn_piezas = K.boton("  CAMBIAR PIEZAS", "ajustes", Vector2(0, 48), "", 19)
	_btn_piezas.pressed.connect(_abrir_banco)
	_card.add_child(_btn_piezas)
	_btn_equip = K.boton("EQUIPAR", "listo", Vector2(0, 48), "fuerte", 19)
	_btn_equip.pressed.connect(_poner)
	_card.add_child(_btn_equip)
	# fondo: munición
	var bottom := PanelContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_left = 392
	bottom.offset_right = -24
	bottom.offset_top = -244
	bottom.offset_bottom = -24
	bottom.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.84), 2, K.LINEA, 1, 14, 8))
	add_child(bottom)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 2)
	bottom.add_child(bv)
	_ammo_note = Label.new()
	_ammo_note.add_theme_font_size_override("font_size", 15)
	_ammo_note.add_theme_color_override("font_color", MUTED)
	bv.add_child(_ammo_note)
	_ammo_view = SubViewportContainer.new()
	_ammo_view.stretch = true
	_ammo_view.custom_minimum_size = Vector2(0, 70)
	bv.add_child(_ammo_view)
	_avp = SubViewport.new()
	_avp.own_world_3d = true
	_avp.transparent_bg = true
	_avp.msaa_3d = Viewport.MSAA_2X
	_ammo_view.add_child(_avp)
	_aroot = Node3D.new()
	_avp.add_child(_aroot)
	_acam = Camera3D.new()
	_acam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_acam.size = 1.5
	_avp.add_child(_acam)
	_acam.global_position = Vector3(0, 0.5, 3)
	var env := WorldEnvironment.new()
	env.set_meta("no_tech", true)
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	env.environment = e
	_avp.add_child(env)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 6)
	bv.add_child(cols)
	for ty in Ammo.TYPE_ORDER:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 2)
		cols.add_child(col)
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
		_ammo_cols[ty] = {"name": nm, "info": info, "use": use, "buy": buy}
		use.pressed.connect(func():
			if rapida:
				DOT.elegir_bala(sel, str(ty))
			else:
				Profile.select_ammo(sel, str(ty)))
		buy.pressed.connect(func():
			var pq: Array = DOT.paquete_bala(sel, str(ty)) if rapida else []
			if DOT.comprar({DOT.id_bala(sel, str(ty)): int(pq[0])}, int(pq[1])) if rapida else Profile.buy_ammo(sel, str(ty)):
				Sfx.play_ui("ui_confirm", -8.0))
	_ammo_view.resized.connect(_layout_ammo)

# ------------------------------------------------------------------------------------------------ escenario 3D

func _build_stage() -> void:
	var env := WorldEnvironment.new()
	env.set_meta("no_tech", true)
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	env.environment = e
	_stage.add_child(env)
	var floor_ := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(8, 0.4, 8)
	cs.shape = bx
	cs.position.y = -0.2
	floor_.add_child(cs)
	_stage.add_child(floor_)
	# plataforma blanca con su sombra (en el menú se permiten sombras: una mancha suave bajo el operador)
	var pod := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.05
	cm.bottom_radius = 1.1
	cm.height = 0.12
	cm.radial_segments = 40
	pod.mesh = cm
	pod.position.y = -0.06
	_stage.add_child(pod)
	var shadow := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.9, 1.9)
	shadow.mesh = qm
	shadow.rotation_degrees.x = -90
	shadow.position.y = 0.01
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	gr.colors = PackedColorArray([Color(0, 0, 0, 0.32), Color(0, 0, 0, 0.0)])
	gt.gradient = gr
	sm.albedo_texture = gt
	shadow.material_override = sm
	shadow.set_meta("no_tech", true)
	_stage.add_child(shadow)
	_cam = Camera3D.new()
	_cam.fov = 38.0
	_cam.near = 0.05
	_stage.add_child(_cam)
	_op = Actor.new()
	_op.name = "Operador"
	_op.character_id = Settings.character_id
	_op.team = 0
	_op.laser_enabled = false
	_stage.add_child(_op)
	_op.global_position = Vector3(0, 0.05, 0)
	_op.facing = 1.0
	_op.aim_dir = Vector2(1, 0)
	_build_tags()
	LinedBake.style_tree(_stage)             # plataforma en línea (el operador y las etiquetas no se tocan)
	_update_cam()

func _update_cam() -> void:
	if _cam == null:
		return
	var y := deg_to_rad(_yaw)
	var p := deg_to_rad(_pitch)
	var off := Vector3(sin(y) * cos(p), sin(p), cos(y) * cos(p)) * _dist
	_cam.global_position = _target + off
	_cam.look_at(_target, Vector3.UP)
	if _tags:
		# los datos flotan del lado del arma que mira a +Z: al dar la vuelta quedan del otro lado y desaparecen
		_tags.visible = off.normalized().z > 0.12

func _zoom(d: float) -> void:
	_dist = clampf(_dist + d, 0.7, 6.0)
	_update_cam()

func _focus_weapon() -> void:
	var w := _op.weapon() if _op else null
	_target = w.global_position if w else Vector3(0.4, 1.3, 0)
	_dist = 1.6
	_update_cam()

func _focus_body() -> void:
	_target = Vector3(0, 1.0, 0)
	_dist = 3.5
	_yaw = 14.0
	_pitch = 6.0
	_update_cam()

func _gui_input(ev: InputEvent) -> void:
	var local := get_local_mouse_position()
	var in_stage := Rect2(Vector2(376, 14), size - Vector2(740, 258)).has_point(local)
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_drag = mb.pressed and in_stage
		elif in_stage and mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom(-0.2)
		elif in_stage and mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom(0.2)
	elif ev is InputEventMouseMotion and _drag:
		var mm := ev as InputEventMouseMotion
		_yaw -= mm.relative.x * 0.4
		_pitch = clampf(_pitch + mm.relative.y * 0.25, -20.0, 60.0)
		_update_cam()
	elif ev is InputEventScreenTouch:
		var st := ev as InputEventScreenTouch
		if st.pressed:
			_touches[st.index] = st.position
		else:
			_touches.erase(st.index)
		_pinch0 = 0.0
	elif ev is InputEventScreenDrag:
		var sd := ev as InputEventScreenDrag
		if not in_stage:
			return
		_touches[sd.index] = sd.position
		if _touches.size() >= 2:
			var pts: Array = _touches.values()
			var d: float = (pts[0] as Vector2).distance_to(pts[1])
			if _pinch0 > 0.0:
				_zoom((_pinch0 - d) * 0.01)
			_pinch0 = d
		else:
			_yaw -= sd.relative.x * 0.4
			_pitch = clampf(_pitch + sd.relative.y * 0.25, -20.0, 60.0)
			_update_cam()

# ------------------------------------------------------------------------------------------------ selección

func _set_class(c: String) -> void:
	cls = c
	var ws := _weapons_of(c)
	if ws.size() > 0:
		_select(ws[0])

## Las cifras del arma elegida, con las piezas que le pusiste.
func _cifras() -> Dictionary:
	var pz: Dictionary = TIENDA.piezas(sel)
	return PZ.cifras(sel, pz) if not pz.is_empty() else Firearm.all_stats()[sel]

func _select(id: String) -> void:
	sel = id
	cls = str(Firearm.all_stats()[id].get("class", cls))
	# el operador sostiene el arma elegida
	if _op:
		for k in _op.weapons.keys():
			(_op.weapons[k] as Node).queue_free()
		_op.weapons.clear()
		var slot := Profile.slot_for(id)
		_op.give_weapon(slot, id)
		PZ.poner(_op.weapons.get(slot), TIENDA.piezas(id))      # se la ve con las piezas que le pusiste
		_op.equip(slot)
		_op.inp.aim_snap = true
		_op.inp.aim = Vector2(1, 0.0)
	_refresh()

func _refresh() -> void:
	if _list == null:
		return
	_credits.text = "%s CR" % _fmt(Profile.credits)
	for c in _tabs:
		(_tabs[c] as Button).button_pressed = c == cls
	for ch in _list.get_children():
		ch.queue_free()
	for id in _weapons_of(cls):
		_list.add_child(_fila(str(id)))
	var s2: Dictionary = _cifras()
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
	var ref := []                                     # las mismas barras del arma que llevás puesta en ese lugar
	if not e2.is_empty() and lleva != sel:
		var pe := maxf(float(e2.pellets), 1.0)
		ref = [float(e2.damage) * pe / float(m.dmg), float(e2.rpm) / float(m.rpm), float(e2.damage) * pe * float(e2.rpm) / 60.0 / float(m.dps),
			float(e2.range) / float(m.range), float(e2.mag) / float(m.mag), 1.0 - float(e2.reload) / float(m.reload) * 0.8,
			1.0 - float(e2.recoil) / float(m.recoil) * 0.9, 1.0 - float(e2.spread) / float(m.spread) * 0.9]
	for k in rows.size():
		_bars.add_child(_bar_row(str(rows[k][0]), str(rows[k][1]), clampf(float(rows[k][2]), 0.02, 1.0), clampf(float(ref[k]), 0.02, 1.0) if not ref.is_empty() else -1.0))
	var owned := Profile.has_weapon(sel)
	_btn_buy.visible = not owned
	_btn_buy.text = ("  COMPRAR SOLA · %s CR" if Profile.credits >= int(s2.price) else "  SOLA CUESTA %s CR") % _fmt(int(s2.price))
	_btn_buy.disabled = not Profile.can_buy_weapon(sel)
	_btn_armada.visible = not owned
	if not owned and Profile.stash_free() < 1:
		_btn_buy.text = "  EL ALIJO ESTÁ LLENO"
	_btn_piezas.visible = owned
	_btn_equip.visible = owned
	var eq: bool = _puesta(sel)
	if _hoja:
		_hoja.get_node("Banco").refrescar()
		(_hoja.find_child("Creditos", true, false) as Label).text = _credits.text
	_btn_equip.text = "  EQUIPADA" if eq else "  EQUIPAR"
	_btn_equip.disabled = eq
	_fill_tags(s2)
	_refresh_ammo()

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
	var cal := Ammo.caliber_key(sel)
	_ammo_note.text = ("MUNICIÓN PARA %s · %s" % ["PARTIDAS RÁPIDAS" if rapida else "LA EXTRACCIÓN", str(Ammo.data().calibers[cal].name)]) + ("" if owned else "   —   Comprá el arma para poder comprar su munición")
	for t in Ammo.TYPE_ORDER:
		var c: Dictionary = _ammo_cols[t]
		var it := Ammo.item(sel, t)
		var m := Ammo.mods(sel, t)
		(c.name as Label).text = str(m.name)
		(c.info as Label).text = "%s CR · caja de %d\ntenés %d" % [_fmt(int(it.price)), int(it.box), Profile.rounds(sel, t)]
		var buy := c.buy as Button
		buy.text = "COMPRAR"
		buy.disabled = not Profile.can_buy_ammo(sel, t)
		if rapida:                                    # la bolsa de las partidas rápidas es otra cuenta
			var pq: Array = DOT.paquete_bala(sel, t)
			buy.visible = t != "std"
			buy.disabled = not owned or Profile.credits < int(pq[1])
			(c.info as Label).text = "de siempre\nno se acaba" if t == "std" else "%s CR · %d balas\ntenés %d" % [_fmt(int(pq[1])), int(pq[0]), DOT.hay(DOT.id_bala(sel, t))]
		buy.tooltip_text = str(m.text)
		var use := c.use as Button
		var chosen: bool = (DOT.bala(sel, false) if rapida else Profile.ammo_type(sel)) == t
		use.text = "EN USO" if chosen else "USAR"
		use.disabled = chosen or not owned or (rapida and t != "std" and DOT.hay(DOT.id_bala(sel, t)) < 1)
		(c.name as Label).tooltip_text = str(m.text)
	_load_cartridges(cal)

func _load_cartridges(cal: String) -> void:
	for ch in _aroot.get_children():
		_aroot.remove_child(ch)
		ch.queue_free()
	var c: Dictionary = Ammo.data().calibers[cal]
	var k := 1.0 / (float(c.oal) * 0.001)           # todos los cartuchos se ven a la misma altura
	for ty in Ammo.TYPE_ORDER:
		var path := "res://assets/ammo/cartridges/%s_%s.glb" % [cal, ty]
		if not ResourceLoader.exists(path):
			continue
		# dos por tipo: uno parado (la vaina) y uno tumbado con la punta de frente, para distinguir hueca / flor / perforante / trazante
		for lying in [false, true]:
			var n := (load(path) as PackedScene).instantiate() as Node3D
			n.scale = Vector3.ONE * k
			n.name = "%s_%s" % ["l" if lying else "c", str(ty)]
			_aroot.add_child(n)
			_ink(n)
			if lying:
				n.rotation_degrees = Vector3(0, 38, 90)
	_layout_ammo()

func _layout_ammo() -> void:
	if _acam == null or _ammo_view == null:
		return
	var n := Ammo.TYPE_ORDER.size()
	var sz := _ammo_view.size
	if sz.x < 10 or sz.y < 10:
		return
	_acam.size = 1.3
	var step := _acam.size * sz.x / sz.y / float(n)
	for ch in _aroot.get_children():
		var ty := str(ch.name).substr(2)
		var idx := Ammo.TYPE_ORDER.find(ty)
		var cx := (float(idx) - float(n - 1) * 0.5) * step
		if str(ch.name).begins_with("l_"):
			ch.position = Vector3(cx + step * 0.38, 0.2, 0.3)      # tumbado: el pie queda a la derecha, la punta mira a la cámara
		else:
			ch.position = Vector3(cx - step * 0.22, 0.0, 0.0)
	_acam.global_position = Vector3(0.0, 0.5, 3.0)

# ------------------------------------------------------------------------------------------------ datos flotantes

func _build_tags() -> void:
	_tags = Node3D.new()
	_tags.set_meta("no_tech", true)
	_stage.add_child(_tags)
	# [clave, posición del cartel relativa al arma, ancla en el arma (relativa), tamaño]
	var defs := [["dmg", Vector3(0.62, 0.62, 0.0), Vector3(0.3, 0.03, 0), 1.35], ["range", Vector3(0.95, 0.12, 0.0), Vector3(0.35, 0.0, 0), 1.0],
		["dps", Vector3(-0.35, 0.78, 0.0), Vector3(-0.05, 0.04, 0), 1.2], ["rpm", Vector3(0.62, -0.5, 0.0), Vector3(0.1, -0.03, 0), 1.0],
		["mag", Vector3(-0.1, -0.62, 0.0), Vector3(0.0, -0.12, 0), 1.0], ["reload", Vector3(-0.7, -0.3, 0.0), Vector3(-0.1, -0.08, 0), 1.0]]
	for d in defs:
		var cap := Label3D.new()
		cap.pixel_size = 0.0013 * float(d[3])
		cap.font_size = 40
		cap.font = K.letra(600)
		cap.modulate = MUTED
		cap.double_sided = false
		cap.outline_size = 6
		cap.outline_modulate = Color(0.03, 0.04, 0.055, 0.95)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		cap.set_meta("no_tech", true)
		_tags.add_child(cap)
		var val := Label3D.new()
		val.pixel_size = 0.0021 * float(d[3])
		val.font_size = 72
		val.font = K.letra(700)
		val.modulate = INK
		val.double_sided = false
		val.outline_size = 8
		val.outline_modulate = Color(0.03, 0.04, 0.055, 0.95)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_tags.add_child(val)
		var line := MeshInstance3D.new()
		line.mesh = ImmediateMesh.new()
		var lm := StandardMaterial3D.new()
		lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lm.albedo_color = INK
		line.material_override = lm
		line.set_meta("no_tech", true)
		_tags.add_child(line)
		_tag_nodes.append({"key": d[0], "pos": d[1], "anchor": d[2], "cap": cap, "val": val, "line": line})

func _fill_tags(s: Dictionary) -> void:
	var pel := int(s.pellets)
	var dps := float(s.damage) * float(pel) * float(s.rpm) / 60.0
	var txt := {
		"dmg": ["DAÑO", ("%d×%d" % [int(s.damage), pel]) if pel > 1 else str(int(s.damage))],
		"range": ["ALCANCE", "%d m" % int(s.range)],
		"dps": ["PODER DE FUEGO", "%d" % int(dps)],
		"rpm": ["CADENCIA", "%d/min" % int(s.rpm)],
		"mag": ["CARGADOR", str(int(s.mag))],
		"reload": ["RECARGA", "%.1f s" % float(s.reload)]}
	for t in _tag_nodes:
		(t.cap as Label3D).text = txt[t.key][0]
		(t.val as Label3D).text = txt[t.key][1]

func _process(_delta: float) -> void:
	if _tags == null or _op == null:
		return
	var w := _op.weapon()
	if w == null:
		return
	var c := w.global_position
	for t in _tag_nodes:
		var p: Vector3 = c + (t.pos as Vector3) * 0.8
		(t.cap as Label3D).global_position = p + Vector3(0, 0.118, 0.05)
		(t.val as Label3D).global_position = p + Vector3(0, 0.0, 0.05)
		(t.cap as Label3D).offset = Vector2(0, 0)
		var im := (t.line as MeshInstance3D).mesh as ImmediateMesh
		im.clear_surfaces()
		im.surface_begin(Mesh.PRIMITIVE_LINES)
		var a: Vector3 = c + (t.anchor as Vector3)
		var mid := Vector3(p.x, p.y - 0.062, 0.05)
		im.surface_add_vertex(a)
		im.surface_add_vertex(mid)
		im.surface_add_vertex(mid)
		im.surface_add_vertex(mid + Vector3(0.3 if (t.pos as Vector3).x > -0.2 else -0.0, 0, 0))
		im.surface_end()

## Los cartuchos van en línea: tono plano por pieza (latón claro, cobre medio, punta oscura) y contorno de tinta.
func _ink(n: Node3D) -> void:
	n.set_meta("no_tech", true)
	var sh := load("res://systems/ui/ink_line.gdshader") as Shader
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i) as BaseMaterial3D
			var lum := 0.85
			if src:
				var c := src.albedo_color
				lum = clampf(c.r * 0.3 + c.g * 0.59 + c.b * 0.11, 0.0, 1.0)
				lum = 0.45 + lum * 0.5
			var sm := ShaderMaterial.new()
			sm.shader = sh
			sm.set_shader_parameter("tone", lum)
			# color sólido de la pieza: latón dorado, cobre rojizo o punta gris azulada, según su color original
			var tint := Color(0.86, 0.72, 0.38)
			if src:
				var oc := src.albedo_color
				var mx := maxf(oc.r, maxf(oc.g, oc.b))
				var mn := minf(oc.r, minf(oc.g, oc.b))
				if mx - mn < 0.12:
					tint = Color(0.62, 0.66, 0.74) if mx > 0.35 else Color(0.40, 0.42, 0.50)       # punta de plomo / acero
				elif oc.r > oc.g * 1.5:
					tint = Color(0.88, 0.45, 0.26)                                                      # cobre
			sm.set_shader_parameter("tint", tint)
			sm.set_shader_parameter("tone", clampf(lum * 1.15, 0.0, 1.0))
			mi.set_surface_override_material(i, sm)
