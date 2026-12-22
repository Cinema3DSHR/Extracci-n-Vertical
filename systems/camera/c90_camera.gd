extends SideCamera
## CÁMARA TÁCTICA EN TERCERA PERSONA (única vista del juego desde el 22/12/2026; la cenital y la 1.ª persona se borraron).
## Sobre el hombro del operador, como en los shooters tácticos:
##  * HOMBRO: la cámara va del lado del hombro donde está el fusil y se pasa al otro cuando el operador cambia de hombro (botón HOMBRO o al
##    inclinarse), así siempre se ve por el lado por el que se tira.
##  * APUNTAR (botón APUNTAR o botón derecho del mouse): la cámara se acerca al hombro y cierra el campo visual (más con mira telescópica).
##  * INCLINARSE: la cámara se asoma con la cabeza y rota un poco. PASO LATERAL despacio: la vista se corre hacia ese lado para ver más allá
##    del marco o de la esquina (el láser sigue marcando dónde pega).
##  * Nunca atraviesa paredes: se acerca enseguida si hay algo detrás y se aleja despacio.
## Todo sale de la posición INTERPOLADA del operador (la que se dibuja) y se suaviza en tiempo real.
## Sin class_name (se carga con preload): viaja en el paquete de código.

const Opt := preload("res://systems/map/c90_options.gd")
const vista := 1                          ## (compatibilidad: c90_mirar y c90_camrot preguntan la vista; siempre 3.ª persona)
const LEAN_CAM := 0.38                    ## m que se corre la cámara al inclinarse del todo (la cabeza sale de la cobertura)
const LEAN_ROLL := 7.0                    ## grados que rota la vista al inclinarse del todo
const COSTADO := 0.42                     ## m que se corre la vista con el paso lateral táctico
const AIM_DIST := 1.05                    ## m detrás del operador al apuntar
const AIM_LADO := 0.72                    ## m hacia el hombro al apuntar
const AIM_T := 0.18                       ## s que tarda en entrar a apuntar
var apuntar := false                      ## lo pone c90_game (botón APUNTAR / botón derecho)
var aim_k := 0.0                          ## 0 = normal … 1 = apuntando (suavizado)
var _yaw := 0.0                           ## rumbo actual (0 = mira al norte, −z); f = (sin, 0, −cos)
var _lado := 1.0                          ## +1 hombro derecho … −1 izquierdo (suavizado)
var _costado := 0.0                       ## paso lateral: −1 izquierda … +1 derecha, suavizado
var _eye := 1.62                          ## altura de los ojos suavizada (de pie / agachado / tendido)
var _pitch := 0.0                         ## apuntado vertical suavizado (rad)
var _tp_d := 2.4                          ## distancia actual (se acorta si hay una pared detrás)
var _ready_done := false

func _ready() -> void:
	super._ready()
	Opt.load_opts()
	fov = Opt.fov_3p
	near = 0.25
	far = 95.0                             # el laboratorio mide 74 m
	_ready_done = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF     # se mueve en _process: sin interpolación propia (si no, tiembla)

func _fwd() -> Vector3:
	return Vector3(sin(_yaw), 0.0, -cos(_yaw))

func yaw_actual() -> float:
	return _yaw

func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target) or not _ready_done:
		return
	var rd := minf(delta / maxf(Engine.time_scale, 0.05), 0.05)           # tiempo real
	var base: Vector3 = target.get_global_transform_interpolated().origin
	var a: Vector3 = target.aim_world() if target.has_method("aim_world") else Vector3.FORWARD
	if a.length() > 0.1:
		_yaw = lerp_angle(_yaw, atan2(a.x, -a.z), clampf(rd * 12.0, 0.0, 1.0))
	var post := str(target.get("posture"))
	var eye_want := 0.42 if post == "prone" else (1.12 if post == "crouch" else 1.62)
	_eye = lerpf(_eye, eye_want, clampf(rd * 6.0, 0.0, 1.0))
	var f := _fwd()
	var r := f.cross(Vector3.UP).normalized()
	var pt := float(target.get("pitch")) if target.get("pitch") != null else 0.0
	_pitch = lerpf(_pitch, pt, clampf(rd * 18.0, 0.0, 1.0))
	var dv := f * cos(_pitch) + Vector3.UP * sin(_pitch)          # mirada con el apuntado vertical
	# apuntar: entra rápido y sale un poco más lento
	var vivo: bool = target.get("state") != Actor.State.DEAD
	aim_k = move_toward(aim_k, 1.0 if (apuntar and vivo) else 0.0, rd / (AIM_T if apuntar else AIM_T * 1.4))
	var k := aim_k * aim_k * (3.0 - 2.0 * aim_k)
	# hombro: del lado del fusil (c90_actor._sh: 0 = derecho … 1 = izquierdo, ya animado)
	var sh := float(target.get("_sh")) if target.get("_sh") != null else 0.0
	_lado = lerpf(_lado, lerpf(1.0, -1.0, sh), clampf(rd * 8.0, 0.0, 1.0))
	var ln := float(target.get("_lean")) if target.get("_lean") != null else 0.0      # inclinación (−1 izq … +1 der)
	var hombro := lerpf(Opt.lado_3p, AIM_LADO, k) * _lado
	var lado := r * (ln * LEAN_CAM + _paso_lateral(r, rd, hombro, base) * COSTADO)
	var pivot := base + Vector3.UP * (_eye * 0.95) + r * hombro + lado
	var dist := lerpf(Opt.dist_3p, AIM_DIST, k)
	var want_pos := pivot - dv * dist + Vector3.UP * lerpf(0.35, 0.12, k)     # orbita detrás: baja al mirar arriba, sube al mirar abajo
	var d := dist + 0.05
	var q := PhysicsRayQueryParameters3D.create(pivot, want_pos, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		d = maxf((hit.position as Vector3).distance_to(pivot) - 0.25, 0.35)
	_tp_d = minf(d, lerpf(_tp_d, d, clampf(rd * 3.0, 0.0, 1.0)))       # se acerca enseguida (pared), se aleja despacio
	var pos := pivot + (want_pos - pivot).normalized() * _tp_d
	var look := pivot + dv * 9.0 + Vector3.DOWN * lerpf(0.9, 0.3, k)
	var off := Vector3.ZERO
	if _shake > 0.001:
		_shake_t += rd * 40.0
		off = (r * sin(_shake_t * 1.3) + Vector3.UP * sin(_shake_t * 1.7 + 1.0)) * _shake * 0.03
		_shake = move_toward(_shake, 0.0, rd * 1.6)
	fov = lerpf(fov, lerpf(Opt.fov_3p, _fov_apuntar(), k), clampf(rd * 10.0, 0.0, 1.0))
	var bas := Basis.looking_at((look - pos).normalized(), Vector3.UP)
	if absf(ln) > 0.001:
		bas = bas.rotated((look - pos).normalized(), -ln * deg_to_rad(LEAN_ROLL))       # la cabeza rota un poco hacia el lado
	global_transform = Transform3D(bas, pos + off)

## Cuánto se corre la vista por el paso lateral (−1 … +1): velocidad de costado respecto de la vista, sólo yendo despacio (no corriendo ni
## en el aire) y sin inclinarse (la inclinación ya asoma la cabeza). No se corre a través de una pared.
func _paso_lateral(r: Vector3, rd: float, hombro: float, base: Vector3) -> float:
	var want := 0.0
	var v = target.get("velocity")
	var g := str(target.get("gait"))
	var ln := float(target.get("_lean")) if target.get("_lean") != null else 0.0
	if v is Vector3 and g in ["sneak", "walk"] and absf(ln) < 0.2 and absf((v as Vector3).y) < 0.5:
		var vl := (v as Vector3).dot(r)
		if absf(vl) > 0.35:
			want = clampf(vl / 1.6, -1.0, 1.0)
	if absf(want) > 0.01:
		var b := base + Vector3.UP * (_eye * 0.95)
		var t := hombro + COSTADO * want                  # corrimiento total del pivote
		var qc := PhysicsRayQueryParameters3D.create(b, b + r * (t + signf(t) * 0.3), 1)
		qc.exclude = [(target as CollisionObject3D).get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(qc)
		if not hit.is_empty():
			var libre := maxf((hit.position as Vector3).distance_to(b) - 0.3, 0.0)
			if absf(t) > libre:
				want = clampf((signf(t) * libre - hombro) / COSTADO, minf(want, 0.0), maxf(want, 0.0))
	# entra en ~0,6 s y vuelve un poco más rápido al soltar
	_costado = lerpf(_costado, want, clampf(rd * (2.2 if absf(want) > absf(_costado) else 3.5), 0.0, 1.0))
	return _costado

## Campo visual al apuntar según el arma: fusiles ×1,4; pistola ×1,2; francotirador / tirador designado ×2,6 (mira telescópica).
func _fov_apuntar() -> float:
	var w = target.call("weapon") if target.has_method("weapon") else null
	var cls := str(w.stats.get("class", "")) if w else ""
	var mult := 1.4
	if cls in ["sniper", "dmr"]:
		mult = 2.6
	elif w and w.is_pistol:
		mult = 1.2
	return rad_to_deg(atan(tan(deg_to_rad(Opt.fov_3p) * 0.5) / mult) * 2.0)
