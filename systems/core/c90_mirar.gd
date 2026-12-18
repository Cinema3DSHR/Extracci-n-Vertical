extends Node
## MIRAR LIBRE (1.ª y 3.ª persona, táctil): se quita el joystick derecho. Con el dedo apoyado en CUALQUIER parte libre de la mitad derecha de la pantalla
## la vista gira (a los costados y arriba / abajo: el arma apunta adonde mirás). El disparo es un BOTÓN: el de fábrica va a la izquierda, arriba del joystick de movimiento, y hay un segundo
## botón de disparo opcional (Opt.fire2) en la posición que se elija. Quien aprieta un botón de disparo y arrastra el mismo dedo dispara Y gira la vista a la vez.
## Se apaga solo en la vista cenital (vuelve el joystick derecho de siempre). Sin class_name (paquete de código); no toca Hud ni PlayerController.

const Opt := preload("res://systems/map/c90_options.gd")
const GRADOS_PX := 0.22                       ## grados de giro por píxel arrastrado (× sensibilidad horizontal de los ajustes)

var hud
var camera
var player
var fire2: Control                            ## segundo botón de disparo (Hud.TouchButton)
var _look := {}                               ## índice de dedo → true (arrastra la vista)
var _f2_idx := -1
var _on := false
var _fire_pos_puesta := false

func setup(h, cam, pl) -> void:
	hud = h
	camera = cam
	player = pl
	process_physics_priority = -20
	fire2 = Hud.TouchButton.new()
	fire2.label = "◎"
	fire2.radius = 46.0
	fire2.tint = Color(1.0, 0.45, 0.3)
	fire2.name = "Btn_fire2"
	fire2.visible = false
	hud.add_child(fire2)

func activo() -> bool:
	return camera != null and camera.vista != 0 and hud.touch_mode

func _process(_dt: float) -> void:
	if hud == null:
		return
	var on := activo()
	if on != _on:
		_on = on
		_cambio(on)
	if camera != null and camera.vista == 0 and player and is_instance_valid(player):
		player.pitch = 0.0                             # cenital: sin apuntado vertical
	if on:
		hud.right_stick.size = Vector2.ZERO          # sin zona de apoyo: el Hud ya no le da dedos
		hud.right_stick.visible = false
	fire2.visible = on and Opt.fire2
	if fire2.visible:
		var s: Vector2 = hud.get_viewport_rect().size
		var e: float = fire2.radius * 2.2 * Settings.joystick_size
		fire2.size = Vector2(e, e)
		fire2.position = Vector2(Opt.fire2_x, Opt.fire2_y) * s - fire2.size * 0.5
		fire2.modulate.a = Settings.ctl_opacity
		fire2.pressed = _f2_idx >= 0

func _cambio(on: bool) -> void:
	if on:
		if not Settings.ctl_pos.has("fire"):
			Settings.ctl_pos["fire"] = Vector2(0.15, 0.50)      # a la izquierda, arriba del joystick de movimiento (se puede mover en el editor de controles)
			_fire_pos_puesta = true
	else:
		if _fire_pos_puesta:
			Settings.ctl_pos.erase("fire")
			_fire_pos_puesta = false
		_look.clear()
		_f2_idx = -1
	hud._layout()

func _physics_process(_dt: float) -> void:
	if _on and _f2_idx >= 0:
		hud.hold.fire = true                           # el 2.º botón de disparo cuenta como el primero (el Hud lo apaga al soltar el 1.º)

const PITCH_MIN := -60.0                      ## grados: mirar abajo
const PITCH_MAX := 70.0                       ## grados: mirar arriba

## Gira la vista: a los costados (rumbo) y arriba / abajo (apuntado vertical), como mirar libre de cualquier shooter.
func _giro(rel: Vector2) -> void:
	if player == null or not is_instance_valid(player) or player.is_dead():
		return
	var k := deg_to_rad(GRADOS_PX)
	player.aim_dir = Vector2.from_angle(player.aim_dir.angle() - rel.x * k * Settings.aim_sens_h)
	player.pitch = clampf(player.pitch - rel.y * k * Settings.aim_sens_v * (-1.0 if Opt.invertir_y else 1.0), deg_to_rad(PITCH_MIN), deg_to_rad(PITCH_MAX))

func _input(event: InputEvent) -> void:
	if not _on or hud.inventory_open:
		return
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if e.pressed:
			if get_viewport().is_input_handled():
				return                                   # lo tomó un botón del Hud (o los controles rápidos)
			for n in hud.buttons:
				var b = hud.buttons[n]
				if b.visible and b.hit(e.position):
					return                               # un botón del Hud: lo toma él
			if fire2.visible and fire2.hit(e.position):
				_f2_idx = e.index
				hud.hold.fire = true
				get_viewport().set_input_as_handled()
				return
			var s: Vector2 = hud.get_viewport_rect().size
			var izq: bool = e.position.x < s.x * (0.54 if Settings.ctl_mirror else 0.46)
			if Settings.ctl_mirror:
				izq = e.position.x > s.x * 0.46
			if not izq:
				_look[e.index] = true
				get_viewport().set_input_as_handled()
		else:
			if e.index == _f2_idx:
				_f2_idx = -1
				hud.hold.fire = false
			_look.erase(e.index)
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		var dueno = hud._touch_owner.get(d.index)
		if _look.has(d.index) or d.index == _f2_idx or (dueno is String and dueno == "fire"):
			_giro(d.relative)
