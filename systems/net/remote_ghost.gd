class_name RemoteGhost
extends Node3D
## Otro jugador, visto desde acá: un muñeco liviano (cápsula plana con su nombre) que se mueve entre las posiciones recibidas y, SEGÚN SU
## POSICIÓN, hace sonar sus pasos y avisa su ruido a la IA como cualquier otro actor. Los pasos no viajan por la red: se calculan acá.

var peer_id := ""
var display_name := ""
var target := Vector3.ZERO
var vel_x := 0.0
var flags := 0
var facing := 1.0
var last_update := 0.0
var _step_t := 0.4
var _prev := Vector3.ZERO
var _speed := 0.0
var body: MeshInstance3D
var _label: Label3D

func _ready() -> void:
	set_meta("no_tech", true)
	body = MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.27
	cm.height = 1.7
	body.mesh = cm
	body.position.y = 0.85
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.85, 0.35, 0.25)
	body.material_override = m
	add_child(body)
	var lb := Label3D.new()
	_label = lb
	lb.text = display_name
	lb.font_size = 40
	lb.pixel_size = 0.004
	lb.position.y = 2.1
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.no_depth_test = true
	add_child(lb)
	global_position = target
	_prev = target

func set_display_name(n: String) -> void:
	display_name = n
	if _label:
		_label.text = n

## Llega una posición nueva (de un latido o de un mensaje rápido).
func update_from(pos: Vector3, vx: float, fl: int, face: float) -> void:
	target = pos
	vel_x = vx
	flags = fl
	facing = face
	last_update = Time.get_ticks_msec() / 1000.0

func _process(delta: float) -> void:
	# suaviza hacia la posición recibida, adelantándose con la velocidad (hasta 0,4 s) para que no se vea a saltos
	var age := clampf(Time.get_ticks_msec() / 1000.0 - last_update, 0.0, 0.4)
	var want := target + Vector3(vel_x * age, 0, 0)
	var before := global_position
	global_position = global_position.lerp(want, clampf(delta * 8.0, 0.0, 1.0))
	if delta > 0.0:
		_speed = lerpf(_speed, absf(global_position.x - before.x) / delta, 0.3)
	scale.y = 0.75 if (flags & 1) != 0 else 1.0                  # agachado
	body.scale.x = facing if facing != 0.0 else 1.0
	_footsteps(delta)

func _footsteps(delta: float) -> void:
	if (flags & 2) != 0 or (flags & 4) != 0 or _speed < 0.35:         # en el aire o en una escalera no hay pasos de piso
		return
	_step_t -= delta * _speed
	if _step_t > 0.0:
		return
	_step_t = 0.75
	var crouch := (flags & 1) != 0
	var noise := lerpf(0.8, 16.0, clampf((_speed - 0.5) / 4.7, 0.0, 1.0)) * (0.5 if crouch else 1.0)
	var vol := lerpf(-22.0, -4.0, clampf(_speed / 5.0, 0.0, 1.0))
	Sfx.play("fs_sneak" if crouch else ("fs_tile" if int(global_position.x / 6.0) % 3 == 0 else "fs_concrete"), global_position, vol, 1.0, noise, self)

## Sonido de un disparo / explosión lejano (evento de ruido recibido).
static func play_remote_noise(pos: Vector3, radius: float) -> void:
	Sfx.play(InterestGrid.shot_sound(radius), pos, 0.0, 1.0, radius)
