extends Node
## MIRAR LIBRE (táctil): se quita el joystick derecho. Con el dedo apoyado en CUALQUIER parte libre de la mitad derecha de la pantalla
## la vista gira (a los costados y arriba / abajo: el arma apunta adonde mirás). El disparo es un BOTÓN y hay un segundo opcional (Opt.fire2); los dos se
## mueven con el editor de controles. Quien aprieta un botón de disparo (o MIRA) y arrastra el mismo dedo dispara Y gira la vista a la vez.
## Con mouse y teclado (sin pantalla táctil) no se usa. Sin class_name (paquete de código); no toca PlayerController.

const Opt := preload("res://systems/map/c90_options.gd")
const GRADOS_PX := 0.22                       ## grados de giro por píxel arrastrado (× sensibilidad horizontal de los ajustes)
const GIRAN := ["fire", "fire2", "ads"]       ## botones que, arrastrando el dedo que los aprieta, también giran la vista

var hud
var camera
var player
var _look := {}                               ## índice de dedo → true (arrastra la vista)
var _on := false

func setup(h, cam, pl) -> void:
	hud = h
	camera = cam
	player = pl
	process_physics_priority = -20

func activo() -> bool:
	return camera != null and hud.touch_mode

func _process(_dt: float) -> void:
	if hud == null:
		return
	var on := activo()
	if on != _on:
		_on = on
		_look.clear()
		hud._layout()
	if on:
		hud.right_stick.size = Vector2.ZERO          # sin zona de apoyo: el Hud ya no le da dedos
		hud.right_stick.visible = false

const PITCH_MIN := -60.0                      ## grados: mirar abajo
const PITCH_MAX := 70.0                       ## grados: mirar arriba

## Gira la vista: a los costados (rumbo) y arriba / abajo (apuntado vertical), como mirar libre de cualquier shooter.
func _giro(rel: Vector2, k := 1.0) -> void:
	if player == null or not is_instance_valid(player) or player.is_dead():
		return
	k *= deg_to_rad(GRADOS_PX) * _aumento()
	player.aim_dir = Vector2.from_angle(player.aim_dir.angle() - rel.x * k * Settings.aim_sens_h)
	player.pitch = clampf(player.pitch - rel.y * k * Settings.aim_sens_v * (-1.0 if Opt.invertir_y else 1.0), deg_to_rad(PITCH_MIN), deg_to_rad(PITCH_MAX))

## Con la mira puesta el mundo se ve más grande: el mismo arrastre tiene que mover lo mismo en la pantalla, no lo mismo en grados. Con el aumento adentro de la lente se busca
## el medio entre lo que se ve por la lente (rapidísimo) y lo que se ve alrededor (lento).
func _aumento() -> float:
	var base: float = Opt.fov_1p if camera.en_ojos else Opt.fov_3p
	var z := clampf(tan(deg_to_rad(camera.fov) * 0.5) / tan(deg_to_rad(base) * 0.5), 0.1, 1.0)
	if camera.en_ojos and player.brazos != null and player.brazos.con_lente():
		z *= lerpf(1.0, pow(1.2 / maxf(player.brazos.aumento_lente(), 1.2), 0.65), camera.aim_k)
	return z * lerpf(1.0, Opt.sens_mira, camera.aim_k)

func _input(event: InputEvent) -> void:
	if not _on or hud.oculto:
		return
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if e.pressed:
			if get_viewport().is_input_handled() or hud.boton_en(e.position) != "":
				return                                   # lo tomó un botón del Hud
			var s: Vector2 = hud.get_viewport_rect().size
			var izq: bool = e.position.x > s.x * 0.46 if Settings.ctl_mirror else e.position.x < s.x * 0.46
			if not izq:
				_look[e.index] = true
				get_viewport().set_input_as_handled()
		else:
			_look.erase(e.index)
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if _look.has(d.index):
			_giro(d.relative)
		else:
			var dueno = hud._touch_owner.get(d.index)
			if dueno is String and dueno in GIRAN:
				_giro(d.relative, Opt.sens_tiro if hud.hold.fire else 1.0)
