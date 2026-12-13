extends SideCamera
## Cámara CENITAL 90° del mapa C90: mira recto hacia abajo (arriba de la pantalla = norte = −z), sigue al operador y se adelanta un poco hacia donde apunta.
## La altura, el campo visual y el adelanto se eligen en el panel de C90 (C90Options). Cámara de MUERTE: al abatir a alguien el operador la baja a unos
## metros sobre la víctima y la inclina para ver el cuerpo y las heridas, mientras corre la cámara lenta; después vuelve a la altura de juego.
## Sin class_name (se carga con preload): viaja en el paquete de código.

const Opt := preload("res://systems/map/c90_options.gd")
var area := Rect2(-4, -3, 28, 20)         ## el centro de la cámara no sale de este rectángulo (menos un margen)
var kill_on := false
var kill_pos := Vector3.ZERO
var kill_look := Vector3.ZERO
var _q := Quaternion.IDENTITY
var _p := Vector3.ZERO
var _ready_done := false
const DOWN_UP := Vector3(0, 0, -1)

func _ready() -> void:
	super._ready()
	Opt.load_opts()
	base_fov = Opt.fov
	fov = Opt.fov
	far = 120.0
	_p = _want()
	global_position = _p
	_q = Basis.looking_at(Vector3.DOWN, DOWN_UP).get_rotation_quaternion()
	global_transform = Transform3D(Basis(_q), _p)
	_ready_done = true

func _want() -> Vector3:
	var tp := target.global_position if target else Vector3.ZERO
	var half := Opt.altura * tan(deg_to_rad(Opt.fov) * 0.5)               # semialto visible a nivel del piso
	var lead := Vector3.ZERO
	if target and target.has_method("aim_world"):
		lead = target.aim_world() * Opt.lead * half
	var x := clampf(tp.x + lead.x, area.position.x + 3.0, area.end.x - 3.0)
	var z := clampf(tp.z + lead.z, area.position.y + 2.0, area.end.y - 2.0)
	return Vector3(x, Opt.altura, z)

func start_kill(victim: Vector3) -> void:
	kill_on = true
	kill_look = victim + Vector3(0, 1.0, 0)
	kill_pos = victim + Vector3(0.0, 4.2, 2.8)

func end_kill() -> void:
	kill_on = false

func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target) or not _ready_done:
		return
	var rd := minf(delta / maxf(Engine.time_scale, 0.05), 0.05)           # tiempo real: la cámara es fluida en cámara lenta
	var want := kill_pos if kill_on else _want()
	var k := clampf(rd * (3.5 if kill_on else maxf(Settings.cam_follow, 3.0)), 0.0, 1.0)
	_p = _p.lerp(want, k)
	var tq: Quaternion
	if kill_on:
		tq = Basis.looking_at((kill_look - _p).normalized(), Vector3.UP).get_rotation_quaternion()
	else:
		tq = Basis.looking_at(Vector3.DOWN, DOWN_UP).get_rotation_quaternion()
	_q = _q.slerp(tq, clampf(rd * (4.0 if kill_on else 6.0), 0.0, 1.0))
	var want_fov := (Opt.fov * 0.8) if kill_on else Opt.fov
	fov = lerpf(fov, want_fov, clampf(rd * 4.0, 0.0, 1.0))
	var off := Vector3.ZERO
	if _shake > 0.001:
		_shake_t += rd * 40.0
		off = Vector3(sin(_shake_t * 1.3), 0, sin(_shake_t * 1.7 + 1.0)) * _shake * 0.12
		_shake = move_toward(_shake, 0.0, rd * 1.6)
	global_transform = Transform3D(Basis(_q), _p + off)
