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
var vista := 0                            ## 0 = cenital · 1 = tercera persona · 2 = primera persona (Opt.vista)
const LEAN_CAM := 0.38                       ## m que se corre la cámara al inclinarse del todo (la cabeza sale de la cobertura)
const LEAN_ROLL := 9.0                       ## grados que rota la vista al inclinarse del todo
## PASO LATERAL TÁCTICO: al desplazarse de costado despacio (paso táctico o caminando, no corriendo) la vista se corre hacia ese lado para
## ver más allá de la esquina o del marco. El apuntado no cambia (el láser sigue marcando dónde pega); se suaviza para no marear.
const COSTADO_1P := 0.13                     ## m en 1.ª persona (queda dentro de la cápsula del operador: no atraviesa paredes)
const COSTADO_3P := 0.42                     ## m en 3.ª persona (con rayo contra paredes)
var _costado := 0.0                       ## −1 izquierda … +1 derecha, suavizado
var _eye := 1.62                          ## altura de los ojos suavizada (de pie / agachado / tendido): no sigue el vaivén de la animación
var _pitch := 0.0                         ## apuntado vertical suavizado (rad)
var _tp_d := 2.4                          ## distancia de la cámara de tercera persona (se acorta si hay una pared detrás)
var _ads_t := 0.0                         ## 0 = primera persona normal (el arma abajo a la derecha, se dispara igual) · 1 = mirando por la mira
var _ads_xf := Transform3D.IDENTITY       ## transformación suavizada de la cámara en la mira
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
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF     # la cámara se mueve en _process: sin interpolación propia (si no, tiembla)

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
	if vista != 0:
		_persona(rd)
		return
	if near < 0.9:
		near = 1.0
		far = 64.0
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

## PRIMERA y TERCERA PERSONA (prueba; referencia: cámaras de Black Veil). Todo se toma de la posición INTERPOLADA del operador
## (la que se dibuja) y se suaviza en tiempo real: ni la cámara ni el arma dan saltos aunque la física corra a 60 Hz.
## El rumbo sigue al apuntado (el stick derecho gira la vista, ver c90_actor._update_aim); la altura de los ojos depende de la postura.
func _persona(rd: float) -> void:
	var base: Vector3 = target.get_global_transform_interpolated().origin
	var a: Vector3 = target.aim_world() if target.has_method("aim_world") else Vector3.FORWARD
	if a.length() > 0.1:
		_yaw = lerp_angle(_yaw, atan2(a.x, -a.z), clampf(rd * (22.0 if vista == 2 else 12.0), 0.0, 1.0))
	var post := str(target.get("posture"))
	var eye_want := 0.42 if post == "prone" else (1.12 if post == "crouch" else 1.62)
	_eye = lerpf(_eye, eye_want, clampf(rd * 6.0, 0.0, 1.0))
	var f := _fwd()
	var r := f.cross(Vector3.UP).normalized()
	var pt := float(target.get("pitch")) if target.get("pitch") != null else 0.0
	_pitch = lerpf(_pitch, pt, clampf(rd * (30.0 if vista == 2 else 18.0), 0.0, 1.0))
	var dv := f * cos(_pitch) + Vector3.UP * sin(_pitch)          # mirada con el apuntado vertical
	var ln := float(target.get("_lean")) if target.get("_lean") != null else 0.0      # inclinación del operador (−1 izq … +1 der)
	var lado := r * (ln * LEAN_CAM)                                # la cámara se asoma con la cabeza: ve lo que el cuerpo deja ver
	lado += r * (_paso_lateral(r, rd) * (COSTADO_1P if vista == 2 else COSTADO_3P))
	var pos: Vector3
	var look: Vector3
	if vista == 2:
		near = 0.05
		far = 95.0                 # el laboratorio mide 74 m: a 40 m el fondo de la galería se cortaba en negro
		# normal: a la altura de los ojos, adentro del frente de la cabeza (las caras de adentro no se dibujan), mirando derecho:
		# el fusil, al hombro, queda abajo a la derecha y se dispara sin apuntar
		# el ojo gira con el apuntado vertical alrededor del hombro (como cabeza y fusil juntos): el arma queda en el mismo lugar de la pantalla
		var hombro := base + Vector3.UP * (_eye - 0.24)
		pos = hombro + (Vector3.UP * 0.27 + f * 0.1).rotated(r, _pitch) - r * 0.07 + lado - Vector3.UP * (absf(ln) * 0.06)
		look = pos + dv * 10.0                   # el eje de la vista es el del disparo: el arma (ubicada respecto de la cámara) apunta ahí
		# APUNTAR: la cámara NO se mueve; el operador sube el arma hasta el ojo (c90_actor: arma respecto de la cámara) y la mira queda en el
		# centro. El «enfoque» es el del ojo real: el campo visual se cierra un poco (alza y guion / punto rojo) o mucho (mira telescópica).
		var k := float(target.get("vm_ads")) if target.get("vm_ads") != null else 0.0
		_ads_t = k
		k = k * k * (3.0 - 2.0 * k)
		fov = lerpf(fov, lerpf(Opt.fov_1p, _fov_mira(), k), clampf(rd * 10.0, 0.0, 1.0))
		_p = pos
		var bas1 := Basis.looking_at((look - pos).normalized(), Vector3.UP)
		if absf(ln) > 0.001:
			bas1 = bas1.rotated((look - pos).normalized(), -ln * deg_to_rad(LEAN_ROLL))
		var off1 := Vector3.ZERO
		if _shake > 0.001:
			_shake_t += rd * 40.0
			off1 = (r * sin(_shake_t * 1.3) + Vector3.UP * sin(_shake_t * 1.7 + 1.0)) * _shake * 0.015
			_shake = move_toward(_shake, 0.0, rd * 1.6)
		global_transform = Transform3D(bas1, pos + off1)
		return
	else:
		near = 0.25
		far = 95.0                 # el laboratorio mide 74 m: a 40 m el fondo de la galería se cortaba en negro
		var pivot := base + Vector3.UP * (_eye * 0.95) + r * Opt.lado_3p + lado
		var want_pos := pivot - dv * Opt.dist_3p + Vector3.UP * 0.35          # la cámara orbita detrás: baja al mirar arriba, sube al mirar abajo
		var d := Opt.dist_3p + 0.05
		var q := PhysicsRayQueryParameters3D.create(pivot, want_pos, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			d = maxf((hit.position as Vector3).distance_to(pivot) - 0.25, 0.35)
		_tp_d = minf(d, lerpf(_tp_d, d, clampf(rd * 3.0, 0.0, 1.0)))       # se acerca enseguida (pared), se aleja despacio
		pos = pivot + (want_pos - pivot).normalized() * _tp_d
		look = pivot + dv * 9.0 + Vector3.DOWN * 0.9
	var off := Vector3.ZERO
	if _shake > 0.001:
		_shake_t += rd * 40.0
		off = (r * sin(_shake_t * 1.3) + Vector3.UP * sin(_shake_t * 1.7 + 1.0)) * _shake * 0.03
		_shake = move_toward(_shake, 0.0, rd * 1.6)
	fov = lerpf(fov, Opt.fov_1p if vista == 2 else Opt.fov_3p, clampf(rd * 4.0, 0.0, 1.0))
	if vista != 2:
		_ads_t = 0.0
	_p = pos
	var bas := Basis.looking_at((look - pos).normalized(), Vector3.UP)
	if absf(ln) > 0.001:
		bas = bas.rotated((look - pos).normalized(), -ln * deg_to_rad(LEAN_ROLL))       # la cabeza rota un poco hacia el lado
	global_transform = Transform3D(bas, pos + off)

## Cuánto se corre la vista por el paso lateral (−1 … +1): velocidad de costado respecto de la vista, sólo yendo despacio (no corriendo ni
## en el aire) y sin inclinarse (la inclinación ya asoma la cabeza). En 3.ª persona no se corre a través de una pared.
func _paso_lateral(r: Vector3, rd: float) -> float:
	var want := 0.0
	var v = target.get("velocity")
	var g := str(target.get("gait"))
	var ln := float(target.get("_lean")) if target.get("_lean") != null else 0.0
	if v is Vector3 and g in ["sneak", "walk"] and absf(ln) < 0.2 and absf((v as Vector3).y) < 0.5:
		var vl := (v as Vector3).dot(r)
		if absf(vl) > 0.35:
			want = clampf(vl / 1.6, -1.0, 1.0)
	if vista != 2 and absf(want) > 0.01:
		var base: Vector3 = target.get_global_transform_interpolated().origin + Vector3.UP * (_eye * 0.95)
		var t := Opt.lado_3p + COSTADO_3P * want                  # corrimiento total del pivote de la cámara
		var qc := PhysicsRayQueryParameters3D.create(base, base + r * (t + signf(t) * 0.3), 1)
		qc.exclude = [(target as CollisionObject3D).get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(qc)
		if not hit.is_empty():
			var libre := maxf((hit.position as Vector3).distance_to(base) - 0.3, 0.0)
			if absf(t) > libre:
				want = clampf((signf(t) * libre - Opt.lado_3p) / COSTADO_3P, minf(want, 0.0), maxf(want, 0.0))
	# entra en ~0,6 s y vuelve un poco más rápido al soltar
	_costado = lerpf(_costado, want, clampf(rd * (2.2 if absf(want) > absf(_costado) else 3.5), 0.0, 1.0))
	return _costado

## Cámara en los APARATOS DE PUNTERÍA del arma en mano: el ojo 9 cm (pistola 12 cm) detrás del marcador «Sight» del modelo (alza / mira óptica, en
## assets/weapons/models.json), mirando por el eje del cañón (−Z del arma). Como sale de la posición real del arma (la que sostienen
## las manos), alza, guion y punto rojo quedan alineados en el centro de la pantalla. IDENTITY = no hay arma o no tiene marcador.
func _mira() -> Transform3D:
	var w = target.call("weapon") if target.has_method("weapon") else null
	if w == null or w.model == null or not is_instance_valid(w.model):
		return Transform3D.IDENTITY
	var mk: Dictionary = Firearm.models().get(str(w.stats.model), {}).get("markers", {})
	if not mk.has("Sight"):
		return Transform3D.IDENTITY
	var s: Array = mk.Sight
	var m: Transform3D = w.model.get_global_transform_interpolated() if w.model.is_inside_tree() else w.model.global_transform
	var b := m.basis.orthonormalized()
	var atras := 0.12 if str(w.stats.get("class", "")) == "pistol" else 0.09      # pistola: un poco más atrás (más lejos, la cámara queda dentro de los brazos)
	var eye: Vector3 = m * Vector3(float(s[0]), float(s[1]) - 0.008, float(s[2]) + atras)
	return Transform3D(Basis.looking_at(-b.z, b.y), eye)

## Campo visual al apuntar (relativo al de 1.ª persona elegido): alza y guion / punto rojo ≈ 1,25 aumentos (el ojo enfoca la mira y el
## blanco, como en la realidad); pistola casi sin cambio; mira telescópica de precisión ≈ 4 aumentos.
func _fov_mira() -> float:
	var w = target.call("weapon") if target.has_method("weapon") else null
	var cls := str(w.stats.get("class", "")) if w else ""
	var mult := 1.25
	if cls in ["sniper", "dmr"]:
		mult = 4.0
	elif w and w.is_pistol:
		mult = 1.12
	var t := tan(deg_to_rad(Opt.fov_1p) * 0.5) / mult
	return rad_to_deg(atan(t) * 2.0)
