extends Camera3D
## CÁMARA DEL JUGADOR, con dos vistas (Opt.vista, botón VISTA): 1.ª persona (desde los ojos; los brazos y el arma los dibuja brazos_1p.gd, ver
## _primera) y 3.ª persona táctica, sobre el hombro del operador:
##  * HOMBRO: la cámara va del lado del hombro donde está el fusil y se pasa al otro cuando el operador cambia de hombro (botón HOMBRO o al
##    inclinarse), así siempre se ve por el lado por el que se tira.
##  * APUNTAR (botón APUNTAR o botón derecho del mouse): la cámara se acerca al hombro y cierra el campo visual (más con mira telescópica).
##  * INCLINARSE: la cámara se asoma con la cabeza y rota un poco. PASO LATERAL despacio: la vista se corre hacia ese lado para ver más allá
##    del marco o de la esquina (el láser sigue marcando dónde pega).
##  * Baja, a la altura de la cabeza, con el operador a un costado de la pantalla (dueño 30/12/2026, con un video de referencia).
##  * NUNCA entra en una pared, un mueble, una puerta ni el techo: viaja como una bolita de 17 cm desde la cabeza (que siempre está en lugar libre) hasta el hombro
##    y de ahí para atrás, con la patada del arma y las sacudidas adentro de la cuenta. Se acerca enseguida y se aleja despacio. Prueba: tests/camara3p.
## Todo sale de la posición INTERPOLADA del operador (la que se dibuja) y se suaviza en tiempo real.
## Sin class_name (se carga con preload): viaja en el paquete de código.

const Opt := preload("res://systems/map/c90_options.gd")
var target: Actor
var _shake := 0.0                         ## sacudida que queda (explosiones: TimeFx.shake)
var _shake_t := 0.0
var interior := false                     ## edificio de ambientes chicos (torre): la cámara va más cerca
var mapa = null                           ## para saber la altura del techo (la torre no tiene choque de cielorraso)
var pivote := Vector3.ZERO                ## el hombro: de ahí sale la cámara para atrás
var pegada := false                       ## quedó tan cerca que el cuerpo taparía la vista: el juego lo esconde
const RADIO := 0.17                       ## la cámara choca como una bolita, no como un punto: no entra en las esquinas
const ADELANTO := 0.15                    ## s: mira a dónde va a estar y se empieza a acercar antes de que la pared la obligue
const INT_DIST := 1.80
const INT_CORRE := 1.95
const INT_LADO := 0.80
const TECHO := 0.45                       ## m libres hasta el cielorraso (las lámparas y los caños cuelgan)
const INT_APUNTA := 0.82
var primera := false                      ## 1.ª persona (lo pone c90_game según Opt.vista)
var en_ojos := false                      ## este cuadro se dibujó desde los ojos (vivo, en 1.ª persona)
var ojo := Vector3.ZERO                   ## los ojos, sin temblores: de ahí salen los tiros en 1.ª persona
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
var _hom_k := 1.0                         ## cuánto del corrimiento al hombro entra sin meterse en una pared
const SUBE := 0.22                        ## m que sube la vista cuando no entra el hombro: se mira por encima del casco
var _eye := 1.62                          ## altura de los ojos suavizada (de pie / agachado / tendido)
var _pitch := 0.0                         ## apuntado vertical suavizado (rad)
var _tp_d := 2.4                          ## distancia actual (se acorta si hay una pared detrás)
var _ready_done := false

func _ready() -> void:
	TimeFx.shake_requested.connect(func(a: float): _shake = minf(_shake + a, 1.2))
	Opt.load_opts()
	fov = Opt.fov_3p
	near = CERCA_LIBRE
	far = 95.0                             # el laboratorio mide 74 m
	_ready_done = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF     # se mueve en _process: sin interpolación propia (si no, tiembla)

func _fwd() -> Vector3:
	return Vector3(sin(_yaw), 0.0, -cos(_yaw))

## Patada del disparo propio y sacudón al recibir: la vista se mueve como si te pegaran en el hombro (resortes; el rumbo real no cambia).
var _pat := 0.0
var _pat_v := 0.0
var _gol := Vector2.ZERO                  ## x = de costado · y = para arriba (rad)
var _gol_v := Vector2.ZERO
var _cul := Vector3.ZERO                  ## culatazo en la vista: x = cabeceo (rad) · y = rolido (rad) · z = empujón (grados de campo visual)
var _cul_v := Vector3.ZERO
var _cul_l := 1.0
var _fov_b := 75.0                        ## campo visual sin el empujón del tiro
func patada(g: float) -> void:
	_pat_v += 0.75 + 0.20 * minf(g, 8.0)
	var k: float = 0.7 + 0.13 * minf(g, 7.0)
	_cul_l = -_cul_l if randf() < 0.7 else _cul_l
	_cul_v += Vector3(0.36, 0.30 * _cul_l, 62.0) * k * lerpf(1.0, 0.62, aim_k)
## La cabeza acompaña el golpe: salta y vuelve en una décima. No toca hacia dónde apunta el arma.
func _culatazo(rd: float) -> void:
	var n := ceili(rd / 0.008)
	for i in n:
		_cul_v += (-_cul * 620.0 - _cul_v * 27.0) * (rd / n)
		_cul += _cul_v * (rd / n)

func golpe(dir: Vector3, k: float) -> void:
	var f := _fwd()
	var r := f.cross(Vector3.UP).normalized()
	var u := Vector3(dir.x, 0.0, dir.z).normalized()
	_gol_v += Vector2(u.dot(r) * 0.9, 0.5 + 0.35 * -u.dot(f)) * k

func yaw_actual() -> float:
	return _yaw

func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target) or not _ready_done:
		return
	var rd := minf(delta / maxf(Engine.time_scale, 0.05), 0.05)           # tiempo real
	var base: Vector3 = target.get_global_transform_interpolated().origin
	if base.distance_squared_to(target.global_position) > 2.25:      # más de 1,5 m en un paso no es caminar: saltó de lugar (ascensor, reaparecer) y se va directo
		base = target.global_position
	var a: Vector3 = target.aim_world() if target.has_method("aim_world") else Vector3.FORWARD
	if a.length() > 0.1:
		_yaw = lerp_angle(_yaw, atan2(a.x, -a.z), clampf(rd * 12.0, 0.0, 1.0))
	en_ojos = primera and target.get("state") != Actor.State.DEAD
	if en_ojos:
		_primera(rd, base)
		return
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
	_medir_lejos(apuntar and vivo)
	aim_k = move_toward(aim_k, 1.0 if (apuntar and vivo) else 0.0, rd * _presteza() / (AIM_T if apuntar else AIM_T * 1.4))
	var k := aim_k * aim_k * (3.0 - 2.0 * aim_k)
	# hombro: del lado del fusil (c90_actor._sh: 0 = derecho … 1 = izquierdo, ya animado)
	var sh := float(target.get("_sh")) if target.get("_sh") != null else 0.0
	var cub = target.get("cub")
	var al: float = cub.lado if cub != null and cub.lado != 0.0 else lerpf(1.0, -1.0, sh)      # contra una pared, siempre del lado de afuera
	_lado = lerpf(_lado, al, clampf(rd * (5.0 if cub != null and cub.lado != 0.0 else 8.0), 0.0, 1.0))
	var ln := float(target.get("_lean")) if target.get("_lean") != null else 0.0      # inclinación (−1 izq … +1 der)
	var hombro := lerpf(INT_LADO if interior else Opt.lado_3p, AIM_LADO, k) * _lado
	var lado := r * (ln * LEAN_CAM + _paso_lateral(r, rd, hombro, base) * COSTADO)
	var centro := base + Vector3.UP * (_eye * 0.95)
	var techo := _techo(centro) - TECHO
	_mirar_cabeza(centro)
	var pivot := _pivote_libre(centro, r * hombro + lado, rd, techo)
	pivote = pivot
	var lejos: float = Opt.dist_3p
	if interior:
		var vq: Vector3 = target.velocity
		lejos = minf(lejos, lerpf(INT_DIST, INT_CORRE, clampf((Vector2(vq.x, vq.z).length() - 2.0) / 2.5, 0.0, 1.0)))
	var dist := lerpf(lejos, INT_APUNTA if interior else AIM_DIST, k)
	var want_pos := pivot - dv * dist + Vector3.UP * lerpf(0.10 if interior else 0.35, 0.12, k)     # orbita detrás: baja al mirar arriba, sube al mirar abajo
	var total := pivot.distance_to(want_pos)
	var d := _bolita(pivot, want_pos)
	if want_pos.y > pivot.y + 0.01:                                      # mirando para abajo la cámara sube: hasta el cielorraso
		techo = minf(techo, _techo(want_pos, centro.y) - TECHO)
		d = minf(d, total * clampf((techo - pivot.y) / (want_pos.y - pivot.y), 0.0, 1.0))
	if d >= total - 0.01:
		d = _sin_ventana(base, pivot, want_pos, total)
	var va: Vector3 = target.velocity * ADELANTO
	va.y = 0.0
	if va.length() > 0.12 and d > 0.6:                                   # lo que viene: se acerca de a poco, sin tirón
		var d2 := _bolita(pivot + va, want_pos + va)
		if d2 < _tp_d:
			d = minf(d, lerpf(_tp_d, maxf(d2, 0.35), clampf(rd * 9.0, 0.0, 1.0)))
	_tp_d = minf(d, lerpf(_tp_d, d, clampf(rd * 3.0, 0.0, 1.0)))       # se acerca enseguida (pared), se aleja despacio
	var pos := pivot + (want_pos - pivot).normalized() * _tp_d
	var look := pivot + dv * 9.0 + Vector3.DOWN * lerpf(0.7 if interior else 0.9, 0.3, k)
	var off := Vector3.ZERO
	if _shake > 0.001:
		_shake_t += rd * 40.0
		off = (r * sin(_shake_t * 1.3) + Vector3.UP * sin(_shake_t * 1.7 + 1.0)) * _shake * 0.03
		_shake = move_toward(_shake, 0.0, rd * 1.6)
	_pat_v += (-_pat * 300.0 - _pat_v * 24.0) * rd
	_pat = clampf(_pat + _pat_v * rd, -0.05, 0.16)
	_gol_v += (-_gol * 160.0 - _gol_v * 17.0) * rd
	_gol += _gol_v * rd
	pos -= dv * _pat * lerpf(1.0, 0.7, k)
	look += (r * _gol.x + Vector3.UP * _gol.y) * 9.0
	_culatazo(rd)
	_fov_b = lerpf(_fov_b, lerpf(Opt.fov_3p, _fov_apuntar(), k), clampf(rd * 10.0, 0.0, 1.0))
	fov = _fov_b * (1.0 + clampf(_cul.z, -2.0, 4.0) / 75.0)
	var bas := Basis.looking_at((look - pos).normalized(), Vector3.UP)
	if absf(_gol.x) + absf(_cul.y) > 0.0005:
		bas = bas.rotated((look - pos).normalized(), _gol.x * 0.7 + _cul.y)
	if absf(ln) > 0.001:
		bas = bas.rotated((look - pos).normalized(), ln * deg_to_rad(LEAN_ROLL))       # la cabeza rota un poco hacia el lado
	var fin := pos + off
	var paso := fin.distance_to(pivot)                                   # la patada y las sacudidas también se cortan contra lo que haya
	if paso > 0.001:
		fin = pivot + (fin - pivot) * (minf(_bolita(pivot, fin), paso) / paso)
	fin.y = minf(fin.y, maxf(techo, pivot.y))
	pegada = vivo and Vector2(fin.x - base.x, fin.z - base.z).length() < (0.60 if pegada else 0.50)      # con el hombro de por medio el cuerpo no tapa nada: se deja
	global_transform = Transform3D(bas, fin)
	_ajustar_cerca(fin, techo)

## La cabeza está adentro de una planta o una silla sin choque: por ese cuadro esas cosas no cuentan (si no, la cámara no tendría a dónde ir).
const CHICA := 0.05
var _metida := false
var _q_cab: PhysicsShapeQueryParameters3D
func _mirar_cabeza(p: Vector3) -> void:
	if _q_cab == null:
		_q_cab = PhysicsShapeQueryParameters3D.new()
		var e := SphereShape3D.new()
		e.radius = CHICA
		_q_cab.shape = e
		_q_cab.collision_mask = 128
	_q_cab.transform = Transform3D(Basis.IDENTITY, p)
	_metida = not get_world_3d().direct_space_state.intersect_shape(_q_cab, 1).is_empty()

## Hasta dónde llega una bolita del tamaño de la cámara yendo de `de` a `a` (m).
var _q_bola: PhysicsShapeQueryParameters3D
func _bolita(de: Vector3, a: Vector3) -> float:
	var esp := get_world_3d().direct_space_state
	var l := de.distance_to(a)
	if _q_bola == null:
		_q_bola = PhysicsShapeQueryParameters3D.new()
		var e := SphereShape3D.new()
		e.radius = RADIO
		_q_bola.shape = e
		_q_bola.collision_mask = 1 | 16 | 128
	_q_bola.collision_mask = 1 | 16 | (0 if _metida else 128)
	_q_bola.transform = Transform3D(Basis.IDENTITY, de)
	for z in [RADIO, RADIO * 0.45, CHICA]:                                        # pegada a algo, una bolita más chica todavía pasa sin meterse
		_q_bola.shape.radius = z
		_q_bola.motion = Vector3.ZERO
		if not esp.intersect_shape(_q_bola, 1).is_empty():                        # OJO: un barrido que arranca tocando contesta «libre»: hay que mirar antes
			continue
		_q_bola.motion = a - de
		var r := esp.cast_motion(_q_bola)
		return l * r[0] if r.size() == 2 else 0.0
	return 0.0

## Altura del cielorraso en ese lugar (sin techo: muy arriba).
func _techo(p: Vector3, y := NAN) -> float:
	if mapa == null or not mapa.has_method("ambiente"):
		return 1e6
	var a: Array = mapa.ambiente(Vector3(p.x, p.y if is_nan(y) else y, p.z))
	if a[0] == null or a[1] < 0:
		return 1e6
	var q: Array = a[0].mod.ambientes[a[1]]
	return 1e6 if q[7] else a[0].xf.origin.y + q[4] + q[5]

## 1.ª PERSONA. Los ojos van en el eje del cuerpo (la cápsula mide 0,32 m de radio: nunca quedan adentro de una pared) y la vista sigue al apuntado sin
## demora. Al inclinarse, la cabeza sale de costado sólo hasta donde haya lugar. El campo visual del mundo se cierra al apuntar; el del arma no cambia.
const OJO := {"stand": 1.62, "crouch": 1.10, "prone": 0.40}
var _asoma := 0.0
var _f1 := 0.0
func _primera(rd: float, base: Vector3) -> void:
	var ad: Vector2 = target.aim_dir
	_yaw = atan2(ad.x, ad.y)
	_pitch = float(target.pitch)
	var f := _fwd()
	var r := f.cross(Vector3.UP).normalized()
	_medir_lejos(apuntar)
	aim_k = move_toward(aim_k, 1.0 if (apuntar and _puede_apuntar()) else 0.0, rd * _presteza() / (0.20 if apuntar else 0.24))
	var k := aim_k * aim_k * (3.0 - 2.0 * aim_k)
	_eye = lerpf(_eye, float(OJO.get(str(target.posture), 1.62)), clampf(rd * 7.0, 0.0, 1.0))
	var ln := float(target._lean)
	var centro := base + Vector3.UP * _eye
	var q := ln * LEAN_CAM
	if absf(q) > 0.01:
		var rq := PhysicsRayQueryParameters3D.create(centro, centro + r * (q + signf(q) * 0.26), 1 | 16)
		var hit := get_world_3d().direct_space_state.intersect_ray(rq)
		if not hit.is_empty():
			q = signf(q) * minf(absf(q), maxf((hit.position as Vector3).distance_to(centro) - 0.26, 0.0))
	_asoma = lerpf(_asoma, q, clampf(rd * 16.0, 0.0, 1.0))
	ojo = centro + r * _asoma + Vector3.DOWN * absf(_asoma) * 0.14
	# el paso se siente apenas (la carrera, un poco más); apuntando, casi nada
	var v := Vector2(target.velocity.x, target.velocity.z).length()
	_f1 += rd * v / 1.45 * TAU
	var am := clampf(v / 3.6, 0.0, 1.0) * lerpf(1.0, 0.2, k)
	var pos := ojo + Vector3.UP * (-absf(cos(_f1)) * 0.020 + 0.010) * am + r * sin(_f1) * 0.010 * am
	if _shake > 0.001:
		_shake_t += rd * 40.0
		pos += (r * sin(_shake_t * 1.3) + Vector3.UP * sin(_shake_t * 1.7 + 1.0)) * _shake * 0.012
		_shake = move_toward(_shake, 0.0, rd * 1.6)
	_pat = move_toward(_pat, 0.0, rd)
	_pat_v = 0.0
	_gol_v += (-_gol * 160.0 - _gol_v * 17.0) * rd
	_gol += _gol_v * rd
	_culatazo(rd)
	var dv := f * cos(_pitch) + Vector3.UP * sin(_pitch)
	var bas := Basis.looking_at(dv, Vector3.UP)
	bas = Basis(dv, ln * deg_to_rad(LEAN_ROLL) + _gol.x * 0.7 + _cul.y + sin(_f1) * 0.0035 * am) * bas
	bas = bas * Basis.from_euler(Vector3(_gol.y * 0.6 + _cul.x, -_gol.x * 0.6, 0.0))
	_fov_b = lerpf(_fov_b, lerpf(Opt.fov_1p, _fov_1p(), k), clampf(rd * 18.0, 0.0, 1.0))
	fov = _fov_b * (1.0 + clampf(_cul.z, -2.0, 4.0) / 75.0)
	global_transform = Transform3D(bas, pos)
	_ajustar_cerca(pos)
	_tp_d = 0.4                                          # si vuelve a 3.ª persona, la cámara sale del cuerpo hacia atrás

func _puede_apuntar() -> bool:
	var w = target.weapon()
	return w != null and not w.reloading and target._proc.is_empty() and target._action_anim == "" and float(target._back) < 0.02 and target._drag == null

## Piezas del arma (systems/actor/piezas.gd): las livianas y la empuñadura angular apuntan más rápido; las miras largas, más lento. La variable elige su aumento
## por lo que hay en el centro de la vista en el momento de empezar a apuntar, y no lo cambia hasta soltar.
const PZ := preload("res://systems/actor/piezas.gd")
var _lejos := 99.0                        ## con cuál mira y a cuántos metros: ver PZ.elige (con dos miras, menos de 11 = la segunda; con signo menos, la principal)
var _apunto := false
var _dist := 99.0                         ## lo medido al empezar a apuntar
## Con dos miras puestas (dueño 29/12/2026): −1 = elige sola por distancia, 0 = la principal, 1 = la segunda (la de arriba o la de 45°).
var orden_mira := -1
## Botón 2.ª MIRA. Si la de 45° está del lado del otro hombro, primero hay que cambiarlo: devuelve true y lo hace la partida.
func otra_mira() -> bool:
	var w = target.weapon()
	if not primera or not PZ.tiene_dos(w):
		return false
	orden_mira = 0 if PZ.con_segunda(PZ.mira_de(w), _lejos) else 1
	var c := PZ.canto(w)
	return orden_mira == 1 and c != 0.0 and c != _hombro_de()
func _hombro_de() -> float:
	return -1.0 if target.get("_sh_left") == true else 1.0
func _presteza() -> float:
	return PZ.ef(target.weapon(), "pz_mira") * target.mej.mira if target.has_method("weapon") else 1.0
func _medir_lejos(on: bool) -> void:
	if on and not _apunto and target is CollisionObject3D:
		var q := PhysicsRayQueryParameters3D.create(global_position, global_position - global_basis.z * 90.0, 1 | 2 | 16)
		q.exclude = [(target as CollisionObject3D).get_rid()]
		var h := get_world_3d().direct_space_state.intersect_ray(q)
		_dist = 90.0 if h.is_empty() else global_position.distance_to(h.position)
		_lejos = _dist
	if on and target.has_method("weapon"):
		if not primera:                                              # dueño 29/12/2026: en 3.ª persona se apunta con el láser; la segunda no sirve y trababa el hombro al inclinarse
			orden_mira = -1
		_lejos = PZ.elige(target.weapon(), _dist, orden_mira if primera else 0, _hombro_de())
	elif _apunto and orden_mira >= 0 and PZ.mira_de(target.weapon() if target.has_method("weapon") else null).has("lente"):
		orden_mira = -1                                              # la próxima vez vuelve a elegir sola; con dos puntos rojos se queda en la que elegiste
	_apunto = on

func _fov_1p() -> float:
	var w = target.weapon()
	var au: float = PZ.aumento(w, true, _lejos)
	if PZ.en_la_lente(w, _lejos):                                     # el aumento está en la lente (lente.gd): alrededor se ve casi como siempre
		au = 1.2
	if au > 0.0:
		return rad_to_deg(atan(tan(deg_to_rad(Opt.fov_1p) * 0.5) / au) * 2.0)
	var cls := str(w.stats.get("class", "")) if w else ""
	var mult := 4.0 if cls in ["sniper", "dmr"] else (1.15 if cls == "pistol" else 1.3)
	return rad_to_deg(atan(tan(deg_to_rad(Opt.fov_1p) * 0.5) / mult) * 2.0)

## Plano cercano: 0,25 m rinde más precisión de profundidad (el Mali titila con valores chicos), pero con una pared a menos de medio metro la esquina de la
## imagen la atravesaba: sólo en ese caso baja a 0,12.
const CERCA_LIBRE := 0.25
const CERCA_PARED := 0.12
const CERCA_3P := 0.07                    ## con la bolita de 17 cm, ninguna esquina de la imagen llega a la pared
var _q_pared: PhysicsShapeQueryParameters3D
func _ajustar_cerca(p: Vector3, techo := 1e6) -> void:
	if _q_pared == null:
		_q_pared = PhysicsShapeQueryParameters3D.new()
		var e := SphereShape3D.new()
		e.radius = 0.5
		_q_pared.shape = e
		_q_pared.collision_mask = 1 | 2 | 8 | 16 | 128
		if target is CollisionObject3D:
			_q_pared.exclude = [(target as CollisionObject3D).get_rid()]
	_q_pared.transform = Transform3D(Basis.IDENTITY, p)
	near = (CERCA_LIBRE if en_ojos else CERCA_PARED) if p.y < techo - 0.3 and get_world_3d().direct_space_state.intersect_shape(_q_pared, 1).is_empty() else (CERCA_PARED if en_ojos else CERCA_3P)

## Hombro: si hay una pared pegada de ese lado, el pivote se arrima al cuerpo. Sin esto quedaba ADENTRO de la pared (el rayo de la cámara, que nace ahí,
## no la veía) y se miraba al otro lado del muro. Se acerca enseguida y se abre despacio.
func _pivote_libre(centro: Vector3, corr: Vector3, rd: float, techo: float) -> Vector3:
	var l := corr.length()
	var k := 1.0
	if l > 0.02:
		k = _bolita(centro, centro + corr) / l
	_hom_k = minf(k, lerpf(_hom_k, k, clampf(rd * 4.0, 0.0, 1.0)))
	var p := centro + corr * _hom_k
	var s := minf(SUBE * (1.0 - _hom_k), techo - p.y)
	return p + Vector3.UP * _bolita(p, p + Vector3.UP * s) if s > 0.01 else p

## La cámara no sale por una VENTANA a espaldas del operador (quedaba afuera, mirando por el marco). Ventana = el rayo del medio pasa, pero abajo hay
## antepecho y arriba dintel a la misma distancia. Una puerta (sin antepecho) o una cobertura baja (sin nada arriba) no la acercan.
func _sin_ventana(base: Vector3, pivot: Vector3, want_pos: Vector3, d: float) -> float:
	var h := want_pos - pivot
	h.y = 0.0
	if h.length() < 0.3:
		return d
	var esp := get_world_3d().direct_space_state
	var bajo := Vector3(pivot.x, base.y + 0.55, pivot.z)
	var alto := Vector3(pivot.x, base.y + 2.4, pivot.z)
	var hb := esp.intersect_ray(PhysicsRayQueryParameters3D.create(bajo, bajo + h, 1))
	if hb.is_empty():
		return d
	var ha := esp.intersect_ray(PhysicsRayQueryParameters3D.create(alto, alto + h, 1))
	if ha.is_empty():
		return d
	var db := (hb.position as Vector3).distance_to(bajo)
	if absf(db - (ha.position as Vector3).distance_to(alto)) > 0.35:
		return d
	return minf(d, maxf(db * (want_pos - pivot).length() / h.length() - 0.25, 0.35))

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
	var au: float = PZ.aumento(w, false, _lejos)
	if au > 0.0:
		return rad_to_deg(atan(tan(deg_to_rad(Opt.fov_3p) * 0.5) / au) * 2.0)
	var cls := str(w.stats.get("class", "")) if w else ""
	var mult := 1.4
	if cls in ["sniper", "dmr"]:
		mult = 2.6
	elif w and w.is_pistol:
		mult = 1.2
	return rad_to_deg(atan(tan(deg_to_rad(Opt.fov_3p) * 0.5) / mult) * 2.0)
