class_name Hud
extends Control
## Interfaz de juego (0.94): joystick de movimiento a la izquierda, mirar libre a la derecha (c90_mirar) y botones CHICOS con dibujo y leyenda corta.
## Cada botón dice qué hace con su icono; los que no sirven en ese momento no aparecen (USAR, CURAR, MINA, VOLAR, ARRASTRAR, REANIMAR) y los que quedan
## puestos (agachado, tendido, mira, inclinado, hombro izquierdo) se pintan de ámbar. Todos pasan por el mismo multitáctil: se puede correr, mirar,
## apuntar y tirar a la vez. Abajo al centro: vida y munición. Lo dibujado son líneas y textos (nada transparente a pantalla completa).

signal pause_pressed
signal boton(n: String)                    ## botones que resuelve la partida (c90_game): mira, inclinarse, tenderse, hombro, mochila, contexto

const K := preload("res://systems/ui/kit_ui.gd")
const Opt := preload("res://systems/map/c90_options.gd")
const CARG := preload("res://systems/inventory/cargadores.gd")
const PZ := preload("res://systems/actor/piezas.gd")

## id → [icono, radio, leyenda, nombre largo (editor de controles), posición de fábrica en fracciones de pantalla]
const BOTONES := {
	"fire": ["disparo", 44.0, "", "Disparar", Vector2(0.15, 0.50)],
	"fire2": ["disparo", 42.0, "", "Segundo botón de disparo", Vector2(0.80, 0.52)],
	"laser": ["laser", 24.0, "LÁSER", "Prender / apagar el láser", Vector2(0.873, 0.36)],
	"linterna": ["linterna", 24.0, "LINTERNA", "Prender / apagar la linterna", Vector2(0.873, 0.22)],
	"visor": ["vista", 24.0, "VISOR", "Bajar / subir la visión nocturna", Vector2(0.873, 0.08)],
	"lean_l": ["inclinar_i", 27.0, "INCLINAR", "Inclinarse a la izquierda", Vector2(0.056, 0.44)],
	"lean_r": ["inclinar_d", 27.0, "INCLINAR", "Inclinarse a la derecha", Vector2(0.244, 0.44)],
	"ads": ["apuntar", 34.0, "MIRA", "Apuntar con la mira", Vector2(0.945, 0.46)],
	"jump": ["saltar", 27.0, "TREPAR", "Saltar / trepar", Vector2(0.955, 0.62)],
	"crouch": ["agachar", 27.0, "AGACHAR", "Agacharse", Vector2(0.955, 0.765)],
	"prone": ["tender", 27.0, "TENDER", "Cuerpo a tierra", Vector2(0.955, 0.91)],
	"shoulder": ["hombro", 24.0, "HOMBRO", "Cambiar de hombro", Vector2(0.873, 0.50)],
	"grenade": ["granada", 26.0, "GRANADA", "Granada (mantener y soltar)", Vector2(0.885, 0.66)],
	"grenade2": ["cambiar", 21.0, "CAMBIAR", "Cambiar de granada", Vector2(0.822, 0.685)],
	"melee": ["golpe", 26.0, "GOLPE", "Golpe / cuchillo", Vector2(0.885, 0.80)],
	"reload": ["recargar", 27.0, "RECARGAR", "Recargar", Vector2(0.815, 0.91)],
	"swap": ["cambiar", 25.0, "ARMA", "Cambiar de arma", Vector2(0.745, 0.91)],
	"spec": ["radar", 25.0, "RADAR", "Especialidad", Vector2(0.245, 0.91)],
	"heal": ["curar", 25.0, "CURAR", "Curarse", Vector2(0.309, 0.91)],
	"mine": ["mina", 25.0, "MINA", "Plantar una mina", Vector2(0.309, 0.76)],
	"use": ["usar", 32.0, "USAR", "Usar", Vector2(0.665, 0.60)],
	"ctx": ["volar", 30.0, "VOLAR", "Volar puerta / arrastrar", Vector2(0.735, 0.60)],
	"ctx2": ["reanimar", 30.0, "REANIMAR", "Reanimar a un compañero", Vector2(0.735, 0.44)],
	"vista": ["vista", 23.0, "VISTA", "Cambiar entre 1.ª y 3.ª persona", Vector2(0.152, 0.075)],
	"pack": ["mochila", 23.0, "MOCHILA", "Mochila", Vector2(0.092, 0.075)],
	"pause": ["pausa", 23.0, "", "Pausa y opciones", Vector2(0.032, 0.075)]}
const ESP := preload("res://systems/actor/especialidades.gd")
const GRANADA := {"frag": ["granada", "GRANADA"], "smoke": ["nube", "HUMO"], "stun": ["chispa", "ATURDE"], "incendiary": ["llama", "FUEGO"]}
const STICKS := {"stick_l": Vector2(0.15, 0.76), "stick_r": Vector2(0.87, 0.74)}

var game: Node
var player: Actor
var camera: SideCamera
var touch_mode := false
var left_stick: TouchStick
var right_stick: TouchStick
var buttons := {}                  ## nombre → TouchButton
var _touch_owner := {}             ## índice de toque → control que lo tomó
var _lbl := {}
var _ley: Leyendas
var _toasts: Array = []
var _flash := 0.0
var _firma := []                         ## lo último que se dibujó: si no cambió, no se redibuja
var _vivo: Control                       ## lo que se mueve con la cámara (marca, arco de la granada, destello)
var _vivo_antes := false
var _fps_t := 0.0
var _elev_panel: PanelContainer
var hold := {"fire": false, "grenade": false, "jump": false, "use": false}
var edge := {"jump": false, "melee": false, "use": false, "reload": false, "swap": false, "crouch": false, "heal": false}
var crouch_toggle := false
var con_mochila := false           ## botón MOCHILA (sólo en el recorrido libre)
var oculto := false                ## esconde los botones (final de partida, panel de pausa)
var inventory_open := false
var tapa: Control = null           ## panel abierto (botín, mochila, pisos): los toques que caen encima son suyos
var tarea := "FORZANDO"            ## qué dice el cartel mientras dura una acción
var _baja_t := 0.0                 ## destello de la barra de vida al recibir
var _carg := -1                          ## cargadores a mano (extracción); −1 = no se cuentan
var _cargs := []
var _vida_ant := 100.0

func _ready() -> void:
	add_to_group("hud")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Opt.load_opts()
	if Opt.hud_v < 2:                                         # disposición nueva: la guardada de los botones viejos ya no sirve
		Opt.hud_v = 2
		Settings.ctl_pos = {}
		Settings.ctl_scale = {}
		Settings.save_settings()
		Opt.save()
	if Opt.fire2_antes != Vector2.ZERO and not Settings.ctl_pos.has("fire2"):      # el lugar que tenía con los + y − de los ajustes
		Settings.ctl_pos["fire2"] = Opt.fire2_antes
		Settings.save_settings()
		Opt.fire2_antes = Vector2.ZERO
		Opt.save()
	touch_mode = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available() or OS.has_feature("web_android")
	left_stick = TouchStick.new()
	left_stick.key = "stick_l"
	add_child(left_stick)
	right_stick = TouchStick.new()
	right_stick.key = "stick_r"
	right_stick.persist = true
	add_child(right_stick)
	for n in BOTONES:
		var d: Array = BOTONES[n]
		var b := TouchButton.new()
		b.icono = d[0]
		b.radius = d[1]
		b.leyenda = d[2]
		b.tint = K.ROJO if n in ["fire", "fire2"] else K.TEXTO
		b.name = "Btn_" + str(n)
		add_child(b)
		buttons[n] = b
	_vivo = Control.new()
	_vivo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vivo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vivo.draw.connect(_dibuja_vivo)
	add_child(_vivo)
	move_child(_vivo, 0)
	_ley = Leyendas.new()                                  # los textos de todos los botones, juntos y después: la placa los hace de una
	_ley.h = self
	_ley.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ley.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_ley)
	for n in buttons:
		buttons[n].ley = _ley
	for k in ["prompt", "toast", "fps"]:
		var l := K.texto("", 18)
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
		l.add_theme_constant_override("shadow_offset_x", 1)
		l.add_theme_constant_override("shadow_offset_y", 1)
		add_child(l)
		_lbl[k] = l
	_lbl.prompt.add_theme_color_override("font_color", K.FUERTE)
	_lbl.fps.add_theme_font_size_override("font_size", 21)
	_lbl.fps.add_theme_color_override("font_color", K.VERDE)
	(_lbl.fps as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for k in ["prompt", "toast"]:
		(_lbl[k] as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		(_lbl[k] as Label).size = Vector2(700, 30)
	_layout()
	get_viewport().size_changed.connect(_layout)

static func pos_fabrica(n: String) -> Vector2:
	return STICKS[n] if STICKS.has(n) else BOTONES[n][4]

func ctl_pos(n: String) -> Vector2:
	var p: Vector2 = Settings.ctl_pos.get(n, pos_fabrica(n))
	return Vector2(1.0 - p.x, p.y) if Settings.ctl_mirror else p

func _layout() -> void:
	var s := get_viewport_rect().size
	# zonas donde se apoya el dedo para sacar el joystick (los botones tienen prioridad)
	var zl := Rect2(0, s.y * 0.30, s.x * 0.46, s.y * 0.70)
	var zr := Rect2(s.x * 0.50, s.y * 0.20, s.x * 0.50, s.y * 0.80)
	if Settings.ctl_mirror:
		zl.position.x = s.x - zl.end.x
		zr.position.x = s.x - zr.end.x
	left_stick.position = zl.position
	left_stick.size = zl.size
	right_stick.position = zr.position
	right_stick.size = zr.size
	left_stick.set_rest_frac(((ctl_pos("stick_l") * s) - zl.position) / zl.size)
	right_stick.set_rest_frac(((ctl_pos("stick_r") * s) - zr.position) / zr.size)
	for q in [left_stick, right_stick]:
		q.modulate.a = Settings.ctl_opacity
		q.visible = touch_mode and not oculto
	for n in buttons:
		var b: TouchButton = buttons[n]
		b.scale_k = Settings.joystick_size * float(Settings.ctl_scale.get(n, 1.0))
		b.modulate.a = Settings.ctl_opacity
		var e := b.radius * 2.6 * b.scale_k
		b.size = Vector2(e, e)
		b.position = ctl_pos(n) * s - b.size * 0.5
		b.queue_redraw()
	_ley.modulate.a = Settings.ctl_opacity
	_ley.queue_redraw()
	_lbl.prompt.position = Vector2(s.x * 0.5 - 350, s.y * 0.64)
	_lbl.toast.position = Vector2(s.x * 0.5 - 350, s.y * 0.795)
	_lbl.fps.size = Vector2(230, 28)                          # dónde, lo elige en AJUSTES › IMAGEN: arriba (al lado del reloj), izquierda (bajo la pausa), derecha (bajo el mapa chico) o abajo
	_lbl.fps.position = [Vector2(s.x * 0.5 - 454, 10), Vector2(24, 106), Vector2(s.x - 24 - 230, 150), Vector2(s.x * 0.5 + 178, s.y - 36)][Opt.fps_lugar]
	(_lbl.fps as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if Opt.fps_lugar in [0, 2] else HORIZONTAL_ALIGNMENT_LEFT
	_ver_botones()

## Qué botones se ven ahora.
func _ver_botones() -> void:
	var on := touch_mode and not oculto
	var it = player.interact_target if player and is_instance_valid(player) else null
	for n in buttons:
		var v := on
		match n:
			"pause": v = not oculto
			"fire2": v = on and Opt.fire2
			"use": v = on and (it != null or (game != null and bool(game.get("pide_uso"))))
			"heal": v = on and player != null and (player._pick_medical() != "" or (not player.HERIDAS.real and player.inventory.count("inj_life") > 0))
			"mine": v = on and player != null and player.mines > 0
			"pack": v = on and con_mochila
			"grenade": v = on and player != null and int(player.grenades.get(player.grenade_kind, 0)) > 0
			"grenade2": v = on and player != null and _granadas().size() > (1 if buttons.grenade.visible else 0)
			"ctx", "ctx2", "linterna", "visor", "laser": v = on and bool((buttons[n] as TouchButton).get_meta("sirve", false))
		var b: TouchButton = buttons[n]
		if b.visible != v:
			b.visible = v
			_ley.queue_redraw()
			if not v and b.pressed:
				_button(n, false)

## Botón de contexto (c90_game): qué ofrece ahora, o "" para esconderlo.
func contexto(n: String, icono := "", leyenda := "") -> void:
	var b: TouchButton = buttons[n]
	b.set_meta("sirve", icono != "")
	if icono != "":
		b.poner(icono, leyenda)

func marcar(n: String, on: bool) -> void:
	var b: TouchButton = buttons[n]
	if b.activo != on:
		b.activo = on
		b.queue_redraw()

# ---------------------------------------------------------------- toques (multitáctil)

func _input(event: InputEvent) -> void:
	if not visible or oculto or get_tree().get_node_count_in_group("editing_controls") > 0:
		return
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if _elev_panel and is_instance_valid(_elev_panel):
			return
		if e.pressed:
			if not touch_mode:
				touch_mode = true
				_layout()
			if tapa != null and is_instance_valid(tapa) and tapa.is_visible_in_tree() and tapa.get_global_rect().has_point(e.position):
				return
			var n := boton_en(e.position)
			if n != "":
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

## El botón más cercano al dedo (con margen: son chicos). "" = ninguno.
func boton_en(p: Vector2) -> String:
	var mejor := ""
	var md := INF
	for n in buttons:
		var b: TouchButton = buttons[n]
		if b.visible and b.hit(p):
			var d := b.centro().distance_to(p) / b.radius
			if d < md:
				md = d
				mejor = n
	return mejor

func _button(n: String, down: bool) -> void:
	var b: TouchButton = buttons[n]
	b.pressed = down
	b.queue_redraw()
	if n == "fire" or n == "fire2":                    # cualquiera de los dos tira; se corta al soltar el último
		hold.fire = buttons.fire.pressed or buttons.fire2.pressed
	elif hold.has(n):
		hold[n] = down
	if not down:
		return
	if edge.has(n):
		edge[n] = true
	if Settings.haptics and not n.begins_with("fire"):
		Input.vibrate_handheld(12)
	match n:
		"pause": pause_pressed.emit()
		"spec": if player: toast(player.use_specialty())
		"grenade2":
			var gr := _granadas()
			if not gr.is_empty() and not player._grenade_hold and not player.busy():
				player.grenade_kind = gr[(gr.find(player.grenade_kind) + 1) % gr.size()]
		"mine": if player: toast(player.plant_mine())
		"crouch":
			if player and player.get("prone_in") == true:
				crouch_toggle = true
				boton.emit("prone")
			else:
				crouch_toggle = not crouch_toggle
		"lean_l", "lean_r", "ads", "prone", "shoulder", "pack", "vista", "laser", "linterna", "visor", "ctx", "ctx2": boton.emit(n)

## Las granadas que llevás encima, por tipo.
func _granadas() -> Array:
	return GRANADA.keys().filter(func(k): return int(player.grenades.get(k, 0)) > 0)

func take_edge(n: String) -> bool:
	var v: bool = edge.get(n, false)
	edge[n] = false
	return v

# ---------------------------------------------------------------- llamados desde el juego (grupo «hud»)

## Con medallas en pantalla (partidas rápidas) los carteles suben para no pisarlas: `k` del alto.
func alto_carteles(k: float) -> void:
	_lbl.toast.position.y = get_viewport_rect().size.y * k

func toast(msg: String) -> void:
	if msg == "":
		return
	_toasts.append([msg, 2.6])
	if _toasts.size() > 2:
		_toasts.pop_front()

func flashbang(k: float) -> void:
	_flash = maxf(_flash, clampf(k, 0.3, 1.0))

func set_cinematic(_on: bool) -> void:            # (lo llama la cámara lenta vieja, que ya no se usa)
	pass

func show_injuries(_victim: Actor, _lines: Array) -> void:
	pass

func show_elevator_menu(e: Node) -> void:
	if _elev_panel:
		_elev_panel.queue_free()
	_elev_panel = PanelContainer.new()
	_elev_panel.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.92), 3, K.LINEA, 1, 18, 14))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_elev_panel.add_child(box)
	box.add_child(K.texto("ASCENSOR", 24, K.TEXTO, 700))
	for i in e.stops.size() + 1:
		var fin: bool = i == e.stops.size()
		var b := K.boton("CERRAR" if fin else "%s%s" % [e.stop_names[i], "   ·   ACÁ" if i == e.current else ""], "cerrar" if fin else "adelante", Vector2(270, 52))
		b.disabled = not fin and i == e.current
		b.pressed.connect(func():
			if not fin:
				e.go_to(i)
			_elev_panel.queue_free()
			_elev_panel = null)
		box.add_child(b)
	add_child(_elev_panel)
	_elev_panel.position = Vector2(get_viewport_rect().size.x * 0.5 - 150, 90)

# ---------------------------------------------------------------- dibujo

func _process(delta: float) -> void:
	var rd := minf(delta / maxf(Engine.time_scale, 0.05), 0.1)
	if player == null or not is_instance_valid(player):
		return
	_ver_botones()
	if player.health < _vida_ant - 0.5:
		_baja_t = 0.35
	_vida_ant = player.health
	_baja_t = maxf(_baja_t - rd, 0.0)
	marcar("crouch", crouch_toggle or player.posture == "crouch")
	var g: TouchButton = buttons.grenade
	var gr := _granadas()                                # si se acabó la que tenías elegida, pasa sola a otra que lleves
	if not gr.is_empty() and not player.grenade_kind in gr and not player._grenade_hold and not player.busy():
		player.grenade_kind = gr[0]
	g.poner(GRANADA[player.grenade_kind][0], GRANADA[player.grenade_kind][1])
	g.cuenta(str(int(player.grenades.get(player.grenade_kind, 0))))
	(buttons.mine as TouchButton).cuenta(str(player.mines))
	var sp: TouchButton = buttons.spec
	var de: Dictionary = ESP.DEFS.get(player.mej.esp, ESP.DEFS.radar)
	var va: bool = player.mej.prendida()                 # prendida: ámbar, con lo que le queda; después, apagado, con lo que falta
	sp.poner(de.ic, de.ley)
	marcar("spec", va)
	sp.cuenta(str(int(ceil(player.mej.activa))) if va else (str(int(ceil(player.spec_cd))) if player.spec_cd > 0.0 else ""))
	sp.apagar(player.spec_cd > 0.0 and not va)
	var w := player.weapon()
	(buttons.reload as TouchButton).urgente(w != null and not w.reloading and w.mag <= w.mag_cap() / 4 and w.reserve > 0)
	_cargs = CARG.a_mano(player, w) if w != null and player.has_meta("cargadores") else []
	_carg = _cargs.size() if w != null and player.has_meta("cargadores") else -1
	(buttons.reload as TouchButton).cuenta(str(_carg) if _carg >= 0 else "")
	(buttons.reload as TouchButton).apagar(_carg == 0)
	(buttons.heal as TouchButton).urgente(player.heal_suggested())
	if player.HERIDAS.real and buttons.heal.visible:
		var cm: String = player._pick_medical()
		(buttons.heal as TouchButton).poner("curar", str(player.CURA.NOMBRE.get(cm, "CURAR")))
		(buttons.heal as TouchButton).cuenta(str(player.inventory.count(cm)))
		(buttons.heal as TouchButton).apagar(false)
	elif buttons.heal.visible:
		(buttons.heal as TouchButton).poner("jeringa", "JERINGA")
		(buttons.heal as TouchButton).cuenta(str(player.inventory.count("inj_life")))
		(buttons.heal as TouchButton).apagar(player.health >= player.max_health - 4.0)
	var it := player.interact_target
	var tx := (it as Interactable).prompt_for(player) if it else ""
	if player.action_progress >= 0.0:
		tx = tarea
	elif player.apunta_mira > 0.5:                    # mirando por la mira no se tapa con carteles
		tx = ""
	_lbl.prompt.text = tx
	var lines := PackedStringArray()
	for t in _toasts:
		t[1] -= rd
		lines.append(t[0])
	_toasts = _toasts.filter(func(x): return x[1] > 0.0)
	_lbl.toast.text = "\n".join(lines)
	_fps_t -= rd
	if _fps_t <= 0.0:
		_fps_t = 0.5
		_lbl.fps.text = "%d FPS · %d dibujos" % [Engine.get_frames_per_second(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)] if Settings.show_fps else ""
	_flash = move_toward(_flash, 0.0, rd * 0.5)
	var f := [size, oculto, int(ceil(player.health)), _baja_t if _baja_t > 0.0 else 0.0, int(player.noise_level * 2.4), _carg, _cargs, player.action_progress, player.current]
	if player.aire < 0.99 or player.estamina_t > 0.0:
		f.append_array([player.aire, player.estamina_t, player._sin_aire])
	if w != null:
		f.append_array([w.id, w.mag, w.mag_cap(), w.reserve, w.ammo_type, w.reload_t if w.reloading else -1.0])
	if f != _firma:                                    # vida, balas y carteles: sólo cuando cambia algo
		_firma = f
		queue_redraw()
	var vivo: bool = not oculto and (Opt.marca < 3 or hold.grenade or Input.is_action_pressed("grenade") or _flash > 0.01)
	if vivo or _vivo_antes:                            # la marca y el arco de la granada siguen a la cámara
		_vivo.queue_redraw()
	_vivo_antes = vivo

## Chica, clara y con borde oscuro: se ve igual sobre una pared blanca que a oscuras.
func _marca(c: Vector2) -> void:
	var osc := Color(0, 0, 0, 0.55)
	var cla := Color(1, 1, 1, 0.95)
	match Opt.marca:
		0:
			_vivo.draw_circle(c, 4.0, osc)
			_vivo.draw_circle(c, 2.5, cla)
		1:
			_vivo.draw_arc(c, 11.0, 0.0, TAU, 28, osc, 4.0)
			_vivo.draw_arc(c, 11.0, 0.0, TAU, 28, cla, 1.8)
			_vivo.draw_circle(c, 2.6, osc)
			_vivo.draw_circle(c, 1.5, cla)
		2:
			for v in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
				_vivo.draw_line(c + v * 5.0, c + v * 14.0, osc, 4.0)
				_vivo.draw_line(c + v * 6.0, c + v * 13.0, cla, 1.8)

func _draw() -> void:
	var s := size
	if player == null or not is_instance_valid(player) or oculto:
		return
	var cx := s.x * 0.5
	var y := s.y - 26.0
	# ---- vida
	var v := clampf(player.health / player.max_health, 0.0, 1.0)
	var cv: Color = K.TEXTO if v > 0.5 else (K.FUERTE if v > 0.25 else K.ROJO)
	if _baja_t > 0.0:
		cv = cv.lerp(K.ROJO, _baja_t / 0.35)
	# (primero las formas, que salen de la lámina en un solo dibujo; los textos, todos al final)
	K.pinta_icono(self, "curar", Vector2(cx - 92, y - 11), 20, Color(cv, 0.9))
	K.bloque(self, Rect2(cx - 164, y + 8, 140, 4), Color(0, 0, 0, 0.55))
	K.bloque(self, Rect2(cx - 164 + 140 * (1.0 - v), y + 8, 140 * v, 4), cv)
	if player.has_meta("cargadores") and (player.aire < 0.99 or player.estamina_t > 0.0):      # el aire: una línea fina debajo de la vida, sólo cuando corriste
		var ai: float = player.aire if player.estamina_t <= 0.0 else player.estamina_t / 90.0
		K.bloque(self, Rect2(cx - 164, y + 15, 140, 3), Color(0, 0, 0, 0.5))
		K.bloque(self, Rect2(cx - 164 + 140 * (1.0 - ai), y + 15, 140 * ai, 3), K.AZUL if player.estamina_t > 0.0 else (K.ROJO if player._sin_aire else K.SUAVE))
	# ruido que hacés: rayitas (los rivales lo oyen)
	var nl := int(clampf(player.noise_level / 2.5, 0.0, 6.0))
	for i in nl:
		K.bloque(self, Rect2(cx - 163 + i * 7, y - 7 - i * 2.5, 2.5, 5.0 + i * 2.5), Color(K.SUAVE, 0.95))
	# ---- munición
	var w := player.weapon()
	var bajo: bool = w != null and w.mag <= w.mag_cap() / 4
	if w:
		K.bloque(self, Rect2(cx + 24, y + 8, 140, 4), Color(0, 0, 0, 0.55))
		if w.reloading:
			var k := 1.0 - clampf(w.reload_t / maxf(float(w.stats.reload), 0.1), 0.0, 1.0)
			K.bloque(self, Rect2(cx + 24, y + 8, 140 * k, 4), K.FUERTE)
		else:
			K.bloque(self, Rect2(cx + 24, y + 8, 140.0 * w.mag / maxf(w.mag_cap(), 1.0), 4), K.FUERTE if bajo else K.TEXTO)
		for i in mini(_carg, 12):                          # extracción: un cargador, una rayita con lo que le queda
			var parte := clampf(float(_cargs[i]) / maxf(CARG.cabe(CARG.familia(w.id)), 1.0), 0.12, 1.0) if i < _cargs.size() else 0.0
			var r := Rect2(cx + 172 + i * 9, y - 5, 6, 17)
			K.bloque(self, r.grow(1.0), Color(0, 0, 0, 0.45))
			K.bloque(self, Rect2(r.position.x, r.end.y - 17 * parte, 6, 17 * parte), Color(K.TEXTO, 0.92))
	if player.action_progress >= 0.0:                      # acción en curso (forzar un cajón)
		K.bloque(self, Rect2(cx - 110, s.y * 0.64 + 30, 220, 5), Color(0, 0, 0, 0.6))
		K.bloque(self, Rect2(cx - 110, s.y * 0.64 + 30, 220 * player.action_progress, 5), K.FUERTE)
	K.pinta(self, str(int(ceil(maxf(player.health, 0.0)))), Vector2(cx - 24, y), 32, cv, 2, 700)
	if w:
		var x := K.pinta(self, str(w.mag), Vector2(cx + 24, y), 32, K.ROJO if w.mag == 0 else (K.FUERTE if bajo else K.TEXTO), 0, 700)
		K.pinta(self, "/ %d" % w.reserve, Vector2(cx + 32 + x, y), 19, K.SUAVE, 0, 500)
		K.pinta(self, (str(w.stats.get("name", "")) + ("" if w.ammo_type == "std" else " · " + PZ.nombre_bala(w.id, w.ammo_type))).to_upper(), Vector2(cx + 24, y - 28), 14, K.SUAVE, 0, 500)
	else:
		K.pinta(self, "CUCHILLO" if player.current == "knife" else "PUÑOS", Vector2(cx + 24, y), 24, K.TEXTO, 0, 600)

## Lo que se mueve con la cámara: va en su propia capa (_vivo).
func _dibuja_vivo() -> void:
	if player == null or not is_instance_valid(player) or oculto:
		return
	# ---- sin láser en el arma: la marca de adónde va el tiro (AJUSTES › CÁMARA: punto, círculo, cruz o nada)
	if Opt.marca < 3 and not hold.grenade:
		var pt: Vector3 = player.punto_tiro()
		if pt != Vector3.INF and not camera.is_position_behind(pt):
			_marca(camera.unproject_position(pt))
	# ---- arco de la granada
	if hold.grenade or Input.is_action_pressed("grenade"):
		var pts := Grenade.arc_points(player.grenade_origin(), player.grenade_velocity())
		var prev := Vector2.INF
		for i in pts.size():
			if camera.is_position_behind(pts[i]):
				prev = Vector2.INF
				continue
			var q := camera.unproject_position(pts[i])
			if prev != Vector2.INF and i % 2 == 0:
				_vivo.draw_line(prev, q, Color(K.FUERTE, maxf(0.9 - i * 0.02, 0.15)), 3.0)
			prev = q
	# (sin mira blanca: se apunta con el láser que sale de la boca del cañón)
	if _flash > 0.01:
		_vivo.draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, _flash))

## Leyenda y número de cada botón. Se redibuja sólo cuando alguno cambia.
class Leyendas extends Control:
	const KU := preload("res://systems/ui/kit_ui.gd")
	const OP := preload("res://systems/map/c90_options.gd")
	var h
	func _draw() -> void:
		for n in h.buttons:
			var b: TouchButton = h.buttons[n]
			if b.visible and b._n != "":
				KU.disco(self, b.position + b.size * 0.5 + Vector2(1, -1) * b.radius * b.scale_k * 0.72, 9.5, Color(KU.NOCHE, 0.95))
		for n in h.buttons:
			var b: TouchButton = h.buttons[n]
			if b.visible and b._n != "":
				KU.pinta(self, b._n, b.position + b.size * 0.5 + Vector2(1, -1) * b.radius * b.scale_k * 0.72 + Vector2(0, 5), 14, KU.FUERTE, 1, 700, false)
		if OP.leyendas:
			for n in h.buttons:
				var b: TouchButton = h.buttons[n]
				if b.visible and b.leyenda != "":
					KU.pinta(self, b.leyenda, b.position + b.size * 0.5 + Vector2(0, b.radius * b.scale_k + 12.0), 11, Color(KU.TEXTO, 0.85), 1, 600)

## Botón redondo chico con dibujo (lo maneja el HUD para que funcione el multitáctil junto con los joysticks).
class TouchButton extends Control:
	const KU := preload("res://systems/ui/kit_ui.gd")
	const OP := preload("res://systems/map/c90_options.gd")
	var ley: Control = null                ## quién escribe la leyenda y el número (null = el botón mismo: editor de controles)
	var icono := ""
	var leyenda := ""
	var radius := 27.0
	var tint := Color.WHITE
	var pressed := false
	var activo := false                    ## queda puesto (agachado, mira…): ámbar
	var scale_k := 1.0
	var _n := ""                           ## número en la esquina
	var _off := false                      ## apagado (se está cargando)
	var _urge := false                     ## llama la atención (recargar con poco, curarse grave)
	var _t := 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(false)
	func centro() -> Vector2:
		return global_position + size * 0.5
	func hit(p: Vector2) -> bool:
		return (p - centro()).length() <= maxf(radius * scale_k * 1.3, 30.0)
	func poner(i: String, l: String) -> void:
		if i != icono or l != leyenda:
			icono = i
			leyenda = l
			queue_redraw()
			if ley:
				ley.queue_redraw()
	func cuenta(n: String) -> void:
		if n != _n:
			_n = n
			queue_redraw()
			if ley:
				ley.queue_redraw()
	func apagar(on: bool) -> void:
		if on != _off:
			_off = on
			queue_redraw()
	func urgente(on: bool) -> void:
		if on != _urge:
			_urge = on
			set_process(on)
			queue_redraw()
	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()
	func _draw() -> void:
		var c := size * 0.5
		var r := radius * scale_k
		var col: Color = KU.FUERTE if activo else tint
		if _urge:
			col = KU.FUERTE.lerp(KU.ROJO, 0.5 + 0.5 * sin(_t * 7.0))
		var lleno := pressed or activo
		KU.disco(self, c, r, Color(col, 0.92) if pressed else (Color(KU.FUERTE, 0.30) if activo else Color(KU.NOCHE, 0.50)))
		KU.aro(self, c, r, Color(col, 0.35 if _off else (1.0 if lleno or _urge else 0.75)), 0.45)
		KU.pinta_icono(self, icono, c, r * 1.22, Color(KU.NOCHE if pressed else col, 0.4 if _off else 1.0))
		if ley:
			return
		if _n != "":
			var q := c + Vector2(r, -r) * 0.72
			KU.disco(self, q, 9.5, Color(KU.NOCHE, 0.95))
			KU.pinta(self, _n, q + Vector2(0, 5), 14, KU.FUERTE, 1, 700, false)
		if OP.leyendas and leyenda != "":
			KU.pinta(self, leyenda, c + Vector2(0, r + 12.0), 11, Color(KU.TEXTO, 0.85), 1, 600)
