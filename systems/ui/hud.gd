class_name Hud
extends Control
## Interfaz de juego: joysticks (izquierdo = movimiento progresivo, derecho = apuntado persistente), botones contextuales
## (disparar, salto/parkour, golpe/cuchillo, granada con arco, USAR que aparece sólo cuando hay algo para usar,
## recargar, cambiar arma, agacharse, pausa, inventario), vida, munición, piso, objetivo, minimapa esquemático, ruido,
## avisos, lesiones (rayos X), barra de acción (forzar caja), selector de destino del ascensor y cuenta de extracción.
## Pocos botones a la vista: USAR sólo aparece cuando sirve, granada y recarga son chicos.

signal pause_pressed
signal inventory_pressed

var game: Node
var player: Actor
var tower: TowerBuilder
var camera: SideCamera
var touch_mode := false
var left_stick: TouchStick
var right_stick: TouchStick
var buttons := {}                  ## nombre → TouchButton
var _touch_owner := {}             ## índice de toque → control que lo tomó
var _lbl := {}
var _toasts: Array = []
var _injuries: Array = []
var _injury_t := 0.0
var _flash := 0.0
var _cinematic := 0.0
var _cinematic_on := false
var _elev_panel: PanelContainer
var _fps_t := 0.0
var font_big := 34
var hold := {"fire": false, "grenade": false, "jump": false, "use": false}
var edge := {"jump": false, "melee": false, "use": false, "reload": false, "swap": false, "crouch": false, "heal": false}
var crouch_toggle := false

func _ready() -> void:
	add_to_group("hud")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch_mode = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available() or OS.has_feature("web_android")
	_build()

func _build() -> void:
	left_stick = TouchStick.new()
	left_stick.key = "stick_l"
	left_stick.persist = false
	left_stick.tint = Color(0.45, 0.8, 1.0)
	add_child(left_stick)
	right_stick = TouchStick.new()
	right_stick.key = "stick_r"
	right_stick.persist = true
	right_stick.tint = Color(1.0, 0.75, 0.3)
	add_child(right_stick)
	for d in [["fire", "◎", 64.0, Color(1.0, 0.35, 0.25)], ["jump", "⤒", 46.0, Color(0.5, 0.85, 1.0)],
			["melee", "✊", 42.0, Color(0.95, 0.95, 0.95)], ["grenade", "●", 34.0, Color(0.7, 0.9, 0.4)],
			["use", "USAR", 44.0, Color(1.0, 0.85, 0.3)], ["reload", "R", 28.0, Color(0.9, 0.9, 0.9)],
			["swap", "⇄", 30.0, Color(0.9, 0.9, 0.9)], ["ammo", "MUN", 30.0, Color(1.0, 0.8, 0.4)], ["crouch", "▼", 30.0, Color(0.8, 0.8, 0.8)], ["spec", "ESP", 34.0, Color(0.55, 0.8, 1.0)], ["mine", "MINA", 28.0, Color(1.0, 0.5, 0.4)],
			["pause", "II", 26.0, Color(0.9, 0.9, 0.9)], ["heal", "✚", 32.0, Color(0.4, 1.0, 0.5)], ["inventory", "▤", 26.0, Color(0.9, 0.9, 0.9)]]:
		var b := TouchButton.new()
		b.label = d[1]
		b.radius = d[2]
		b.tint = d[3]
		b.name = "Btn_" + str(d[0])
		add_child(b)
		buttons[d[0]] = b
	for k in ["health", "ammo", "floor", "objective", "prompt", "toast", "injury", "fps", "noise", "extract", "weapon", "loot", "status"]:
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 20)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		l.add_theme_constant_override("outline_size", 6)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)
		_lbl[k] = l
	_lbl.ammo.add_theme_font_size_override("font_size", 38)
	_lbl.floor.add_theme_font_size_override("font_size", 24)
	_lbl.prompt.add_theme_font_size_override("font_size", 22)
	_lbl.prompt.add_theme_color_override("font_color", Color(1.0, 0.88, 0.4))
	_lbl.injury.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
	_lbl.extract.add_theme_font_size_override("font_size", 30)
	_lbl.extract.add_theme_color_override("font_color", Color(0.4, 1.0, 0.55))
	_lbl.objective.text = "◆ OBJETIVO: %s" % (str(tower.data.get("objective", "saqueá y extraé con vida (P0 o helicóptero en la azotea)")) if tower else "saqueá y extraé con vida")
	_layout()
	get_viewport().size_changed.connect(_layout)

## Disposición de fábrica (fracciones de pantalla). El joystick de apuntar queda bien a la derecha; los botones de acción
## van entre los dos joysticks, al alcance de los pulgares sin tapar el apuntado.
const DEFAULT_POS := {
	"stick_l": Vector2(0.15, 0.76), "stick_r": Vector2(0.87, 0.74),
	"fire": Vector2(0.73, 0.86), "jump": Vector2(0.65, 0.90), "melee": Vector2(0.65, 0.73), "grenade": Vector2(0.73, 0.62),
	"crouch": Vector2(0.57, 0.84), "use": Vector2(0.62, 0.47), "reload": Vector2(0.73, 0.11), "swap": Vector2(0.79, 0.11), "ammo": Vector2(0.85, 0.11),
	"spec": Vector2(0.36, 0.76), "mine": Vector2(0.50, 0.77), "pause": Vector2(0.03, 0.07), "inventory": Vector2(0.09, 0.07), "heal": Vector2(0.27, 0.92)}

func ctl_pos(n: String) -> Vector2:
	var p: Vector2 = Settings.ctl_pos.get(n, DEFAULT_POS[n])
	return Vector2(1.0 - p.x, p.y) if Settings.ctl_mirror else p

func _layout() -> void:
	var s := get_viewport_rect().size
	var k := Settings.joystick_size
	var mir := Settings.ctl_mirror
	# zonas donde se apoya el dedo para sacar el joystick (los botones tienen prioridad)
	var zl := Rect2(0, s.y * 0.30, s.x * 0.46, s.y * 0.70)
	var zr := Rect2(s.x * 0.50, s.y * 0.20, s.x * 0.50, s.y * 0.80)
	if mir:
		var t := zl
		zl = Rect2(s.x - zl.end.x, zl.position.y, zl.size.x, zl.size.y)
		zr = Rect2(s.x - zr.end.x, zr.position.y, zr.size.x, zr.size.y)
		t = zl
	left_stick.position = zl.position
	left_stick.size = zl.size
	right_stick.position = zr.position
	right_stick.size = zr.size
	left_stick.set_rest_frac(((ctl_pos("stick_l") * s) - zl.position) / zl.size)
	right_stick.set_rest_frac(((ctl_pos("stick_r") * s) - zr.position) / zr.size)
	left_stick.scale = Vector2.ONE
	for n in buttons:
		_place(n, ctl_pos(n) * s)
	left_stick.modulate.a = Settings.ctl_opacity
	right_stick.modulate.a = Settings.ctl_opacity
	_lbl.health.position = Vector2(20, s.y - 52)
	_lbl.ammo.position = Vector2(s.x - 216, 8)
	_lbl.weapon.position = Vector2(s.x - 216, 58)
	_lbl.floor.position = Vector2(s.x - 216, 262)
	_lbl.weapon.position = Vector2(s.x - 216, 290)
	_lbl.objective.position = Vector2(160, 24)
	_lbl.objective.add_theme_font_size_override("font_size", 17)
	_lbl.prompt.position = Vector2(s.x * 0.5 - 150, s.y * 0.30)
	_lbl.toast.position = Vector2(s.x * 0.5 - 200, 70)
	_lbl.injury.position = Vector2(20, 90)
	_lbl.fps.position = Vector2(20, s.y - 90)
	_lbl.noise.position = Vector2(20, s.y - 120)
	_lbl.extract.position = Vector2(s.x * 0.5 - 180, s.y * 0.18)
	_lbl.loot.position = Vector2(170, s.y - 52)
	_lbl.status.position = Vector2(20, s.y - 150)
	_lbl.status.add_theme_color_override("font_color", Color(1.0, 0.4, 0.35))
	for n in buttons:
		(buttons[n] as TouchButton).scale_k = k * float(Settings.ctl_scale.get(n, 1.0))
		(buttons[n] as TouchButton).modulate.a = Settings.ctl_opacity
	_place_all(s)
	for n in ["fire", "jump", "melee", "grenade", "use", "reload", "swap", "ammo", "crouch", "inventory", "heal", "spec", "mine"]:
		(buttons[n] as Control).visible = touch_mode
	left_stick.visible = touch_mode
	right_stick.visible = touch_mode

func _place_all(s: Vector2) -> void:
	for n in buttons:
		_place(n, ctl_pos(n) * s)

func _place(n: String, p: Vector2) -> void:
	var b: TouchButton = buttons[n]
	var e := b.radius * 2.2 * float(Settings.ctl_scale.get(n, 1.0)) * Settings.joystick_size
	b.size = Vector2(e, e)
	b.position = p - b.size * 0.5

# ---------------------------------------------------------------- toques (multitáctil)

func _input(event: InputEvent) -> void:
	if not visible or inventory_open or get_tree().get_node_count_in_group("editing_controls") > 0:
		return
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if _cinematic_on and e.pressed:
			get_tree().call_group("bullet_time", "skip")
		if _elev_panel and _elev_panel.visible:
			return
		if e.pressed and (_qb_touch(e.position) or _mm_touch(e.position)):
			get_viewport().set_input_as_handled()
			return
		if e.pressed:
			touch_mode = true
			if not left_stick.visible:
				_layout()
			for n in buttons:
				var b: TouchButton = buttons[n]
				if b.visible and b.hit(e.position):
					_touch_owner[e.index] = n
					_button(n, true)
					get_viewport().set_input_as_handled()
					return
			if left_stick.touch_event(e.index, e.position, true, false):
				_touch_owner[e.index] = left_stick
			elif right_stick.touch_event(e.index, e.position, true, false):
				_touch_owner[e.index] = right_stick
		else:
			var o = _touch_owner.get(e.index)
			if o is String:
				_button(o, false)
			elif o is TouchStick:
				(o as TouchStick).touch_event(e.index, e.position, false, false)
			_touch_owner.erase(e.index)
	elif event is InputEventScreenDrag:
		var e := event as InputEventScreenDrag
		var o = _touch_owner.get(e.index)
		if o is TouchStick:
			(o as TouchStick).touch_event(e.index, e.position, true, true)

func _button(n: String, down: bool) -> void:
	var b: TouchButton = buttons[n]
	b.pressed = down
	b.queue_redraw()
	if hold.has(n):
		hold[n] = down
	if down and edge.has(n):
		edge[n] = true
	if down and n == "pause":
		pause_pressed.emit()
	if down and n == "inventory":
		inventory_pressed.emit()
	if down and n == "ammo" and player:
		toast(player.cycle_ammo())
	if down and n == "spec" and player:
		toast(player.use_specialty())
	if down and n == "mine" and player:
		toast(player.plant_mine())
	if down and n == "crouch":
		crouch_toggle = not crouch_toggle

func take_edge(n: String) -> bool:
	var v: bool = edge.get(n, false)
	edge[n] = false
	return v

# ---------------------------------------------------------------- llamados desde el juego (grupo «hud»)

func toast(msg: String) -> void:
	_toasts.append([msg, 3.0])
	if _toasts.size() > 4:
		_toasts.pop_front()

func flashbang(k: float) -> void:
	_flash = maxf(_flash, clampf(k, 0.3, 1.0))

func set_cinematic(on: bool) -> void:
	_cinematic_on = on

func show_injuries(victim: Actor, lines: Array) -> void:
	var who := "VOS" if victim == player else "ENEMIGO"
	_injuries = []                       # sin textos de daños en pantalla
	_injury_t = 0.0

func show_elevator_menu(e: Elevator) -> void:
	if _elev_panel:
		_elev_panel.queue_free()
	_elev_panel = PanelContainer.new()
	var box := VBoxContainer.new()
	_elev_panel.add_child(box)
	var t := Label.new()
	t.text = "ASCENSOR · elegí el piso"
	box.add_child(t)
	for i in e.stops.size():
		var b := Button.new()
		b.text = "%s%s" % [e.stop_names[i], "  (acá)" if i == e.current else ""]
		b.disabled = i == e.current
		b.custom_minimum_size = Vector2(260, 54)
		b.add_theme_font_size_override("font_size", 24)
		b.pressed.connect(func():
			e.go_to(i)
			_elev_panel.queue_free()
			_elev_panel = null)
		box.add_child(b)
	var c := Button.new()
	c.text = "Cancelar"
	c.custom_minimum_size = Vector2(260, 46)
	c.pressed.connect(func():
		_elev_panel.queue_free()
		_elev_panel = null)
	box.add_child(c)
	add_child(_elev_panel)
	_elev_panel.position = Vector2(get_viewport_rect().size.x * 0.5 - 140, 90)

# ---------------------------------------------------------------- dibujo

func _process(delta: float) -> void:
	var rd := delta / maxf(Engine.time_scale, 0.05)
	rd = minf(rd, 0.1)
	if player == null or not is_instance_valid(player):
		return
	_lbl.health.text = "♥ %d" % int(maxf(player.health, 0.0))
	_lbl.status.text = ""               # sin textos de lesiones en pantalla
	var can_heal := (player.injuries.any() or player.health < player.max_health * 0.5) and player._pick_medical() != ""
	(buttons.heal as Control).visible = touch_mode and can_heal and not inventory_open
	# curación rápida: late en rojo cuando hay algo grave (sugerencia); si no, verde
	var hb: TouchButton = buttons.heal
	var sug := player.heal_suggested()
	hb.tint = Color(1.0, 0.25 + 0.3 * absf(sin(Time.get_ticks_msec() / 220.0)), 0.2) if sug else Color(0.4, 1.0, 0.5)
	hb.label = "✚" if not sug else "✚!"
	hb.queue_redraw()
	var w := player.weapon()
	if w:
		_lbl.ammo.text = ("RECARGANDO" if w.reloading else "%d | %d" % [w.mag, w.reserve])
		_lbl.weapon.text = ""
	else:
		_lbl.ammo.text = "—"
		_lbl.weapon.text = ""
	_lbl.weapon.text += "\n● %d × %s" % [int(player.grenades.get(player.grenade_kind, 0)), str(Explosion.defs().get(player.grenade_kind, {}).get("name", "")).replace("Granada de ", "").replace("Granada ", "")]
	if game is Game and (game as Game).mode == "rapida":
		var q := Progression.cfg("quick")
		_lbl.loot.text = "Premio: %d CR" % (int(q.cr_play) + int(q.cr_kill) * (game as Game)._kills)      # en la partida rápida el botín no se cobra
	else:
		_lbl.loot.text = "Botín: $%d" % player.inventory.total_value()
	if tower:
		var fi := tower.floor_at(player.global_position.y)
		_lbl.floor.text = ("PISO %s" % str((tower.data.floors[fi] as Dictionary).get("tag", fi)).trim_prefix("B")) if fi < tower.data.floors.size() else ("SUPERFICIE" if tower.data.get("name", "") == "Abismo Vertical" else "AZOTEA")
	var it := player.interact_target
	_lbl.prompt.text = ("[E] " if not touch_mode else "") + (it as Interactable).prompt_for(player) if it else ""
	(buttons.use as Control).visible = touch_mode and it != null
	if player.action_progress >= 0.0:
		_lbl.prompt.text = "Forzando… %d%%" % int(player.action_progress * 100.0)
	var nl := int(clampf(player.noise_level / 2.5, 0.0, 6.0))
	_lbl.noise.text = ("Ruido " + "▮".repeat(nl)) if nl > 0 else ""
	# avisos
	var lines := []
	for tst in _toasts:
		tst[1] -= rd
		lines.append(tst[0])
	_toasts = _toasts.filter(func(x): return x[1] > 0.0)
	_lbl.toast.text = "\n".join(lines)
	_injury_t -= rd
	_lbl.injury.text = "\n".join(_injuries) if _injury_t > 0.0 else ""
	# extracción
	var ext := ""
	for z in get_tree().get_nodes_in_group("extraction"):
		if z.inside == player:
			ext = "EXTRAYENDO… %d%%" % int(z.progress() * 100.0)
	_lbl.extract.text = ext
	_fps_t -= rd
	if _fps_t <= 0.0:
		_fps_t = 0.5
		_lbl.fps.text = "%d FPS · %d dibujos" % [Engine.get_frames_per_second(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)] if Settings.show_fps else ""
	_flash = move_toward(_flash, 0.0, rd * 0.5)
	_cinematic = move_toward(_cinematic, 1.0 if _cinematic_on else 0.0, rd * 4.0)
	for n in ["fire", "jump", "melee", "grenade", "reload", "swap", "ammo", "crouch"]:
		(buttons[n] as Control).modulate.a = 1.0 - _cinematic
	(buttons.melee as TouchButton).label = "🔪" if player.current == "knife" else "✊"
	for n in _lbl:
		if n in ["ammo", "weapon", "floor", "objective", "prompt", "loot"]:
			(_lbl[n] as Label).visible = not _cinematic_on and not inventory_open
		elif inventory_open:
			(_lbl[n] as Label).visible = false          # con el inventario abierto el operador se ve limpio: sin textos del HUD
	(buttons.crouch as TouchButton).pressed = crouch_toggle
	var sp: Dictionary = Specialty.DEFS.get(player.specialty, Specialty.DEFS.radar)
	(buttons.spec as TouchButton).label = str(sp.label) if player.spec_cd <= 0.0 else str(int(ceil(player.spec_cd)))
	(buttons.mine as TouchButton).label = "MINA %d" % player.mines
	queue_redraw()

func _draw() -> void:
	var s := get_viewport_rect().size
	if player == null or inventory_open:
		return
	# barra de vida
	draw_rect(Rect2(20, s.y - 22, 260, 10), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(20, s.y - 22, 260 * clampf(player.health / player.max_health, 0, 1), 10), Color(0.35, 0.9, 0.45))
	# barra de acción (forzar contenedor)
	if player.action_progress >= 0.0:
		draw_rect(Rect2(s.x * 0.5 - 150, s.y * 0.30 + 36, 300, 10), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(s.x * 0.5 - 150, s.y * 0.30 + 36, 300 * player.action_progress, 10), Color(1.0, 0.8, 0.3))
	# arco de la granada
	if hold.grenade or Input.is_action_pressed("grenade"):
		var pts := Grenade.arc_points(player.grenade_origin(), player.grenade_velocity())
		var prev := Vector2.INF
		for i in pts.size():
			if camera.is_position_behind(pts[i]):
				continue
			var sp := camera.unproject_position(pts[i])
			if prev != Vector2.INF and i % 2 == 0:
				draw_line(prev, sp, Color(0.8, 1.0, 0.5, 0.8 - i * 0.02), 3.0)
			prev = sp
	# (sin mira blanca: se apunta con el láser que sale de la boca del cañón)
	_draw_minimap(s)
	if _cinematic > 0.01:
		var h := 60.0 * _cinematic
		draw_rect(Rect2(0, 0, s.x, h), Color(0, 0, 0, 0.9))
		draw_rect(Rect2(0, s.y - h, s.x, h), Color(0, 0, 0, 0.9))
	if _flash > 0.01:
		draw_rect(Rect2(Vector2.ZERO, s), Color(1, 1, 1, _flash))

## Barra de uso rápido (abajo, al centro): los espacios del chaleco y del cinturón con sus consumibles y granadas.
## Tocar un objeto lo usa (inyecciones, vendas, botiquines) o lo deja elegido (granadas).
var _qb: Control
var inventory_open := false:         ## con el inventario abierto se esconden los controles táctiles, el minimapa y la barra rápida
	set(v):
		inventory_open = v
		if _qb:
			_qb.visible = not v
		if _mm:
			_mm.visible = not v
		if v:
			for n in buttons:
				(buttons[n] as Control).visible = false
			left_stick.visible = false
			right_stick.visible = false
		elif is_inside_tree():
			_layout()
const QB_SLOT := 54.0

func _qb_slots() -> int:
	return Profile.slots_of("vest") + Profile.slots_of("belt")

func _qb_rect(s: Vector2) -> Rect2:
	var n := _qb_slots()
	var w := n * (QB_SLOT + 4.0) + 4.0
	return Rect2(Vector2(s.x * 0.5 - w * 0.5 - s.x * 0.04, s.y - QB_SLOT - 14.0), Vector2(w, QB_SLOT + 8.0))

func _qb_touch(pos: Vector2) -> bool:
	if _cinematic_on or player == null or not _qb_rect(get_viewport_rect().size).has_point(pos):
		return false
	var r := _qb_rect(get_viewport_rect().size)
	var i := int((pos.x - r.position.x - 4.0) / (QB_SLOT + 4.0))
	Carry.sync_layout(player)
	var items := Carry.quick_slots(player)
	if i >= 0 and i < items.size() and items[i] is Dictionary:
		var id := str(items[i].id)
		if id.begins_with("g_"):
			player.grenade_kind = id.substr(2)
			toast("Granada: %s" % str(Inventory.def(id).name).replace("Granada de ", "").replace("Granada ", ""))
		elif str(Inventory.def(id).get("type", "")) == "medico":
			if not player.use_medical(id):
				toast("No hace falta ahora" if id == "inj_life" else "Ahora no se puede usar")
	return true

class QuickBar extends Control:
	var hud: Control
	func _draw() -> void:
		hud._qb_paint(self)

func _qb_paint(c: Control) -> void:
	var n := _qb_slots()
	Carry.sync_layout(player)
	var items := Carry.quick_slots(player)
	var font := c.get_theme_default_font()
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(0.04, 0.06, 0.09, 0.55))
	for i in n:
		var r := Rect2(Vector2(4.0 + i * (QB_SLOT + 4.0), 4.0), Vector2(QB_SLOT, QB_SLOT))
		c.draw_rect(r, Color(0.0, 0.0, 0.0, 0.35))
		c.draw_rect(r, Color(0.45, 0.72, 1.0, 0.55), false, 1.0)
		if i < items.size() and items[i] is Dictionary:
			var id := str(items[i].id)
			var tex := _icon(id)
			if tex:
				c.draw_texture_rect(tex, r.grow(-3.0), false)
			c.draw_string(font, r.position + Vector2(QB_SLOT - 16.0, QB_SLOT - 5.0), "×%d" % int(items[i].n), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
			if id.begins_with("g_") and id.substr(2) == player.grenade_kind:
				c.draw_rect(r, Color(1.0, 0.85, 0.3, 0.95), false, 2.0)

var _icons := {}
func _icon(id: String) -> Texture2D:
	if not _icons.has(id):
		var ic := str(Inventory.def(id).get("icon", id))
		if id.begins_with("ammo:"):
			ic = "ammo/" + id.substr(5)
		var path := "res://assets/icons/%s.png" % ic
		_icons[id] = load(path) if ResourceLoader.exists(path) else null
	return _icons[id]

## Minimapa de corte del edificio: sigue al jugador, marca su piso, los sectores descubiertos, escaleras, escalas, ascensor y
## salidas. Tres niveles de zoom (botones + y −, o tocar el mapa para ver el edificio entero).
var _mm: Control
var _mm_zoom := 0                      ## 0 cerca · 1 medio · 2 edificio completo
const MM_SPAN := [26.0, 46.0]          ## metros visibles de ancho en el zoom 0 y 1
const MM_SIZE := Vector2(210.0, 150.0)

func _mm_rect(s: Vector2) -> Rect2:
	return Rect2(Vector2(s.x - MM_SIZE.x - 16.0, 104.0), MM_SIZE)

func _mm_button(i: int) -> Rect2:                     # 0 = «+», 1 = «−» (esquina inferior derecha del mapa)
	var r := _mm_rect(get_viewport_rect().size)
	return Rect2(r.end - Vector2(28.0 * (2 - i) + 2.0, 28.0), Vector2(26.0, 26.0))

func _mm_touch(pos: Vector2) -> bool:
	if _cinematic_on or tower == null or not _mm_rect(get_viewport_rect().size).has_point(pos):
		return false
	if _mm_button(0).has_point(pos):
		_mm_zoom = maxi(_mm_zoom - 1, 0)
	elif _mm_button(1).has_point(pos):
		_mm_zoom = mini(_mm_zoom + 1, 2)
	else:
		_mm_zoom = 2 if _mm_zoom < 2 else 0
	return true

func _draw_minimap(s: Vector2) -> void:
	if tower == null:
		return
	if _mm == null:
		_mm = MiniMap.new()
		_mm.hud = self
		_mm.clip_contents = true
		_mm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_mm)
	var r := _mm_rect(s)
	_mm.position = r.position
	_mm.size = r.size
	_mm.visible = not _cinematic_on and not inventory_open
	_mm.queue_redraw()
	if _qb == null:
		_qb = QuickBar.new()
		_qb.hud = self
		_qb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_qb)
	var qr := _qb_rect(s)
	_qb.position = qr.position
	_qb.size = qr.size
	_qb.visible = not _cinematic_on and not inventory_open
	_qb.queue_redraw()

class MiniMap extends Control:
	var hud: Control
	func _draw() -> void:
		hud._mm_paint(self)

func _mm_paint(c: Control) -> void:
	var w := c.size.x
	var h := c.size.y
	var d: Dictionary = tower.data
	var fh := float(d.floor_h)
	var W := float(d.width)
	var nf: int = d.floors.size()
	var H := fh * (nf + 1)
	var ppm: float
	var cx := player.global_position.x
	var cy := player.global_position.y + 1.0
	if _mm_zoom >= 2:
		ppm = minf(w / W, h / H)
		cx = W * 0.5
		cy = H * 0.5
	else:
		ppm = w / float(MM_SPAN[_mm_zoom])
	var tm := func(x: float, y: float) -> Vector2:
		return Vector2(w * 0.5 + (x - cx) * ppm, h * 0.5 - (y - cy) * ppm)
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(0.04, 0.06, 0.09, 0.82))
	var cur := clampi(int(floor((player.global_position.y + 0.5) / fh)), 0, nf)
	var font := c.get_theme_default_font()
	# franja del piso actual
	var b0: Vector2 = tm.call(0.0, float(cur) * fh)
	var b1: Vector2 = tm.call(W, float(cur + 1) * fh)
	c.draw_rect(Rect2(Vector2(b0.x, b1.y), Vector2(b1.x - b0.x, b0.y - b1.y)), Color(0.35, 0.55, 0.85, 0.20))
	# sectores: descubiertos rellenos, el resto sólo contorno tenue (así se ve la forma del edificio)
	for rm in tower.graph.rooms:
		var p0: Vector2 = tm.call(float(rm.x0), float(rm.y))
		var p1: Vector2 = tm.call(float(rm.x1), float(rm.y) + fh * 0.92)
		var rect := Rect2(Vector2(p0.x, p1.y), Vector2(p1.x - p0.x, p0.y - p1.y))
		var seen: bool = tower.revealed.has(rm.id)
		var here: bool = int(rm.get("floor", 0)) == cur
		if seen:
			c.draw_rect(rect, Color(0.36, 0.58, 0.82, 0.55 if here else 0.30))
		c.draw_rect(rect, Color(0.55, 0.72, 0.95, 0.85 if here else 0.30), false, 1.0)
	# losas
	for i in nf + 2:
		var l0: Vector2 = tm.call(0.0, float(i) * fh)
		var l1: Vector2 = tm.call(W, float(i) * fh)
		c.draw_line(l0, l1, Color(0.8, 0.88, 1.0, 0.55), 1.5)
	# escaleras en diagonal, escalas y ascensor
	for st in d.stairs:
		var y0 := float(st[2]) * fh
		c.draw_line(tm.call(float(st[0]), y0 + 0.9), tm.call(float(st[1]), y0 + fh), Color(1.0, 0.75, 0.2, 0.95), 2.0)
	for l in d.ladders:
		c.draw_line(tm.call(float(l[0]), float(l[1])), tm.call(float(l[0]), float(l[2])), Color(0.3, 0.85, 1.0, 0.9), 2.0)
	var ex := float(d.elevator.x)
	c.draw_line(tm.call(ex, 0.0), tm.call(ex, fh * float((d.elevator.stops as Array).size() - 1)), Color(1.0, 0.8, 0.2, 0.9), 4.0)
	for z in get_tree().get_nodes_in_group("extraction"):
		c.draw_circle(tm.call(z.global_position.x, z.global_position.y + 0.5), 4.5, Color(0.3, 1.0, 0.4))
	# etiquetas de piso al borde izquierdo
	for fi in nf:
		var lp: Vector2 = tm.call(0.0, float(fi) * fh + fh * 0.5)
		var tg := str((d.floors[fi] as Dictionary).get("tag", fi))
		c.draw_string(font, Vector2(3.0, clampf(lp.y + 4.0, 12.0, h - 4.0)), tg, HORIZONTAL_ALIGNMENT_LEFT, -1, 11,
			Color(1, 1, 1, 0.95 if fi == cur else 0.5))
	# jugador con su dirección
	var pp: Vector2 = tm.call(player.global_position.x, player.global_position.y + 0.9)
	var dir := 1.0 if player.aim_dir.x >= 0.0 else -1.0
	c.draw_colored_polygon(PackedVector2Array([pp + Vector2(dir * 8.0, 0), pp + Vector2(-dir * 4.0, -5.0), pp + Vector2(-dir * 4.0, 5.0)]), Color(1, 1, 1))
	c.draw_circle(pp, 2.5, Color(0.2, 0.8, 1.0))
	# marco y botones de zoom
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(0.45, 0.72, 1.0, 0.7), false, 2.0)
	for i in 2:
		var br := _mm_button(i)
		br.position -= _mm_rect(get_viewport_rect().size).position
		c.draw_rect(br, Color(0.0, 0.0, 0.0, 0.55))
		c.draw_rect(br, Color(0.45, 0.72, 1.0, 0.9), false, 1.0)
		c.draw_string(font, br.position + Vector2(8.0, 18.0), "+" if i == 0 else "−", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)


## Botón redondo táctil (lo maneja el HUD para que funcione el multitáctil junto con los joysticks).
class TouchButton extends Control:
	var label := ""
	var radius := 40.0
	var tint := Color.WHITE
	var pressed := false
	var scale_k := 1.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func hit(p: Vector2) -> bool:
		return (p - (global_position + size * 0.5)).length() <= radius * scale_k * 1.1
	func _draw() -> void:
		var c := size * 0.5
		var r := radius * scale_k
		# fondo oscuro + doble aro (negro por fuera, color por dentro) + letra con borde: se lee sobre fondo blanco o negro
		draw_circle(c, r, Color(0.05, 0.05, 0.07, 0.62 if pressed else 0.42))
		draw_circle(c, r, Color(tint.r, tint.g, tint.b, 0.38 if pressed else 0.14))
		draw_arc(c, r + 1.5, 0, TAU, 40, Color(0, 0, 0, 0.9), 4.0, true)
		draw_arc(c, r, 0, TAU, 40, Color(tint.r, tint.g, tint.b, 1.0), 2.6, true)
		var f := get_theme_default_font()
		var fs := int(r * (0.55 if label.length() <= 2 else 0.38))
		var ts := f.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
		var tp := c - Vector2(ts.x * 0.5, -fs * 0.35)
		draw_string_outline(f, tp, label, HORIZONTAL_ALIGNMENT_CENTER, -1, fs, 6, Color(0, 0, 0, 0.95))
		draw_string(f, tp, label, HORIZONTAL_ALIGNMENT_CENTER, -1, fs, Color(1, 1, 1, 1))
