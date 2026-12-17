extends SideCamera
## Cámara CENITAL 90° del mapa C90: mira recto hacia abajo (arriba de la pantalla = norte = −z), sigue al operador y se adelanta un poco hacia donde apunta.
## La altura, el campo visual y el adelanto se eligen en el panel de C90 (C90Options). Cámara de MUERTE: al abatir a alguien la cámara BAJA (zoom) sobre la víctima, siempre mirando recto hacia abajo
## (nunca cambia de ángulo), mientras corre la cámara lenta; después vuelve a la altura de juego.
## Sin class_name (se carga con preload): viaja en el paquete de código.

const Opt := preload("res://systems/map/c90_options.gd")
var area := Rect2(-4, -3, 28, 20)         ## el centro de la cámara no sale de este rectángulo (menos un margen)
var tilt_enabled := false                 ## true con el mapa horneado: la cámara puede inclinarse (Opt.tilt); si no, recta hacia abajo
var rotar := false                        ## true = la cámara gira (suave) para que lo que apunta el operador quede siempre hacia ARRIBA de la pantalla (prueba; Opt.camrot)
var _yaw := 0.0                           ## rumbo actual de la cámara (0 = mira al norte, −z); f = (sin, 0, −cos)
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
	near = 1.0                     # profundidad más precisa (antes 0,1 → 120): sin titileo entre caras casi coplanares en el Mali
	far = 64.0
	_p = _want()
	global_position = _p
	_q = Basis.looking_at(Vector3.DOWN, DOWN_UP).get_rotation_quaternion()
	global_transform = Transform3D(Basis(_q), _p)
	_ready_done = true

var _tl := -1.0
## Cámara de muerte con mapa horneado: BAJA y se inclina (≈55°) para ver caer el cuerpo, la sangre y los huesos de costado; sin horneado sigue recta.
func _tilt() -> float:
	if not tilt_enabled:
		return PI * 0.5
	var want := deg_to_rad(clampf(Opt.tilt, 55.0, 90.0))
	if kill_on:
		want = minf(want, deg_to_rad(55.0))
	if _tl < 0.0:
		_tl = want
	return _tl

func _ease_tilt(rd: float) -> void:
	if not tilt_enabled:
		return
	var want := deg_to_rad(clampf(Opt.tilt, 55.0, 90.0))
	if kill_on:
		want = minf(want, deg_to_rad(55.0))
	_tl = lerpf(_tl if _tl > 0.0 else want, want, clampf(rd * 4.0, 0.0, 1.0))

## desplazamiento hacia el sur (+z) para que la cámara inclinada mire al punto del piso
func _back(h: float) -> float:
	return h / tan(_tilt()) if _tilt() < PI * 0.499 else 0.0

func _want() -> Vector3:
	var tp := target.global_position if target else Vector3.ZERO
	var half := Opt.altura * tan(deg_to_rad(Opt.fov) * 0.5)               # semialto visible a nivel del piso
	var lead := Vector3.ZERO
	if target and target.has_method("aim_world"):
		lead = target.aim_world() * Opt.lead * half
	var x := clampf(tp.x + lead.x, area.position.x + 3.0, area.end.x - 3.0)
	var z := clampf(tp.z + lead.z, area.position.y + 2.0, area.end.y - 2.0)
	return Vector3(x, Opt.altura, z) - _fwd() * _back(Opt.altura)

func _fwd() -> Vector3:
	return Vector3(sin(_yaw), 0.0, -cos(_yaw))

func yaw_actual() -> float:
	return _yaw

func _seguir_apuntado(rd: float) -> void:
	var want := 0.0
	if rotar and target and target.has_method("aim_world"):
		var a: Vector3 = target.aim_world()
		if a.length() > 0.1:
			want = atan2(a.x, -a.z)
		else:
			want = _yaw
	_yaw = lerp_angle(_yaw, want, clampf(rd * (2.4 if rotar else 6.0), 0.0, 1.0))        # al apagar la opción vuelve al norte suave

func start_kill(victim: Vector3) -> void:
	kill_on = true
	kill_look = victim
	var kh := clampf(Opt.altura * 0.42, 4.5, 8.0) if not tilt_enabled else 5.4
	kill_pos = Vector3(victim.x, kh, victim.z) - _fwd() * (kh / tan(deg_to_rad(55.0)) if tilt_enabled else _back(kh))

func end_kill() -> void:
	kill_on = false

func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target) or not _ready_done:
		return
	var rd := minf(delta / maxf(Engine.time_scale, 0.05), 0.05)           # tiempo real: la cámara es fluida en cámara lenta
	_seguir_apuntado(rd)
	var want := kill_pos if kill_on else _want()
	var k := clampf(rd * (3.5 if kill_on else maxf(Settings.cam_follow, 3.0)), 0.0, 1.0)
	_p = _p.lerp(want, k)
	_ease_tilt(rd)
	var tl := _tilt()
	if tl >= PI * 0.499:
		_q = Basis.looking_at(Vector3.DOWN, _fwd()).get_rotation_quaternion()
	else:
		var gp := _p + _fwd() * (_p.y / tan(tl))
		gp.y = 0.0
		_q = Basis.looking_at((gp - _p).normalized(), Vector3.UP).get_rotation_quaternion()
	fov = lerpf(fov, Opt.fov, clampf(rd * 4.0, 0.0, 1.0))
	var off := Vector3.ZERO
	if _shake > 0.001:
		_shake_t += rd * 40.0
		off = Vector3(sin(_shake_t * 1.3), 0, sin(_shake_t * 1.7 + 1.0)) * _shake * 0.12
		_shake = move_toward(_shake, 0.0, rd * 1.6)
	global_transform = Transform3D(Basis(_q), _p + off)
