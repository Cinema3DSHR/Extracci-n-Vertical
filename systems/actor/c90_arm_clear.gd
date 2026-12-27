extends SkeletonModifier3D
## Brazo fuera del torso (operador C90). Va DESPUÉS del IK de brazos (c90_arm_ik) entre los modificadores del esqueleto.
##
## Los clips de Mixamo están hechos para un muñeco delgado; el operador lleva chaleco y el torso es más ancho y más profundo. En algunos
## cuadros (trabajar de rodillas, estrangular, arrastrarse, algunas muertes) el húmero o el antebrazo quedan DENTRO del pecho. Este paso
## mide el brazo contra el torso (elipses sobre la columna, las mismas del auditor tests/anim_audit_probe.gd) y, si entra, GIRA EL HOMBRO
## hacia afuera lo justo para sacarlo (el codo sale por la normal de la superficie del torso). Si la mano sostiene el arma (hold_r / hold_l
## = peso del IK de esa mano), en vez de girar el hombro gira el CODO alrededor de la línea hombro–mano: la mano no se mueve del arma.

## semiejes [ancho, adelante, atrás] (m) por hueso de la columna, ya descontado el radio del brazo: medidos sobre la malla del operador
const TORSO := {"Hips": [0.135, 0.165, 0.11], "Spine": [0.11, 0.135, 0.11], "Spine1": [0.165, 0.18, 0.11], "Spine2": [0.16, 0.165, 0.12]}
const CHAIN := ["Hips", "Spine", "Spine1", "Spine2", "Neck"]
const MARGIN := 0.008
const P := "mixamorig_"

var hold_r := 0.0                    ## 0 = brazo libre (se corrige), 1 = la mano sostiene el arma (no se toca)
var hold_l := 0.0
var last_fix := {"r": 0.0, "l": 0.0}   ## cuánto se corrigió en el último cuadro (m): para el auditor y las pruebas
var _id := {}

func _bi(sk: Skeleton3D, n: String) -> int:
	if not _id.has(n):
		_id[n] = sk.find_bone(P + n)
	return _id[n]

func _pos(sk: Skeleton3D, n: String) -> Vector3:
	return sk.get_bone_global_pose(_bi(sk, n)).origin

## El torso de este cuadro: [origen, eje ÷ largo², largo², arriba, costado, frente, ancho, adelante, atrás] por tramo. Se mide UNA vez: girar un brazo no lo mueve, y
## antes se volvía a leer el esqueleto por cada punto (la mitad de lo que costaba la pose de un rival; dueño 27/12/2026, «baja hasta 22 fps»).
var _to := []
var _r2 := 0.0                       ## (radio desde el centro del torso)² desde el que un punto seguro que está afuera
var _ce := Vector3.ZERO
func _torso(sk: Skeleton3D) -> void:
	_to.clear()
	var p := []
	for n in CHAIN:
		p.append(_pos(sk, n))
	var ejes := [_pos(sk, "RightUpLeg") - _pos(sk, "LeftUpLeg"), _pos(sk, "RightArm") - _pos(sk, "LeftArm")]
	_ce = (p[0] + p[4]) * 0.5
	_r2 = 0.0
	for i in 4:
		var ab: Vector3 = p[i + 1] - p[i]
		var up := ab.normalized()
		var rr: Vector3 = ejes[1 if i >= 2 else 0]
		rr = (rr - up * rr.dot(up)).normalized()
		var ax: Array = TORSO[CHAIN[i]]
		_to.append([p[i], ab, maxf(ab.length_squared(), 1e-6), up, rr, up.cross(rr).normalized(), ax[0], ax[1], ax[2]])
		_r2 = maxf(_r2, maxf((p[i] - _ce).length_squared(), (p[i + 1] - _ce).length_squared()))
	_r2 = pow(sqrt(_r2) + 0.19, 2)

## [profundidad (m, 0 = afuera), normal hacia afuera] del punto p (espacio del esqueleto) en el torso.
func _depth(p: Vector3) -> Array:
	var best := 0.0
	var nrm := Vector3.ZERO
	if (p - _ce).length_squared() > _r2 and (p - _ce).dot(_to[3][3]) < 0.0:      # (por arriba del cuello el torso sigue: como siempre)
		return AFUERA
	for i in 4:
		var c: Array = _to[i]
		var pa: Vector3 = p - c[0]
		var t := clampf(pa.dot(c[1]) / c[2], 0.0, 1.0)
		if (t <= 0.0 and i > 0) or (t >= 1.0 and i < 3):
			continue
		var d: Vector3 = pa - c[1] * t
		var x := d.dot(c[4])
		var z := d.dot(c[5])
		if i == 0 and d.dot(c[3]) < -0.02:
			continue
		var aw: float = c[6]
		var az: float = c[7] if z > 0.0 else c[8]
		var rn := sqrt((x / aw) * (x / aw) + (z / az) * (z / az))
		if rn < 1.0:
			var dd := (1.0 - rn) * minf(aw, az) + MARGIN
			if dd > best:
				best = dd
				nrm = c[4] * (x / (aw * aw)) + c[5] * (z / (az * az))
				if nrm.length_squared() < 1e-6:
					nrm = c[4]
				nrm = nrm.normalized()
	return [best, nrm]
const AFUERA := [0.0, Vector3.ZERO]

## Punto más hundido del brazo: [profundidad, punto, normal]. Desde el 35 % del húmero (el hombro mismo está pegado al torso) hasta la mano.
func _worst(sk: Skeleton3D, S: String) -> Array:
	var sh := _pos(sk, S + "Arm")
	var el := _pos(sk, S + "ForeArm")
	var ha := _pos(sk, S + "Hand")
	var worst := 0.0
	var wp := Vector3.ZERO
	var wn := Vector3.ZERO
	for q in [[sh, el, 0.35], [sh, el, 0.55], [sh, el, 0.75], [sh, el, 1.0], [el, ha, 0.33], [el, ha, 0.66], [el, ha, 1.0]]:
		var p: Vector3 = (q[0] as Vector3).lerp(q[1], q[2])
		var r := _depth(p)
		if float(r[0]) > worst:
			worst = r[0]
			wp = p
			wn = r[1]
	return [worst, wp, wn]

## Gira el hueso b (global, espacio del esqueleto) con la rotación q, escribiendo su pose local.
func _rotate_global(sk: Skeleton3D, b: int, q: Basis) -> void:
	var gb := sk.get_bone_global_pose(b).basis
	var parent := sk.get_bone_parent(b)
	var pb := sk.get_bone_global_pose(parent).basis if parent >= 0 else Basis()
	sk.set_bone_pose_rotation(b, (pb.inverse() * (q * gb)).orthonormalized().get_rotation_quaternion())

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	_torso(sk)
	for side in ["r", "l"]:
		var hold := clampf(hold_r if side == "r" else hold_l, 0.0, 1.0)
		last_fix[side] = 0.0
		var S := "Right" if side == "r" else "Left"
		var arm := _bi(sk, S + "Arm")
		var hand := _bi(sk, S + "Hand")
		for iter in 3:
			var w := _worst(sk, S)
			var worst: float = w[0]
			if worst <= MARGIN:
				break
			var sh := _pos(sk, S + "Arm")
			var wp: Vector3 = w[1]
			var wn: Vector3 = w[2]
			var q_arm := sk.get_bone_pose_rotation(arm)
			var q_hand := sk.get_bone_pose_rotation(hand)
			if hold > 0.5:
				# MANO EN EL ARMA: el codo gira alrededor de la línea hombro–mano (la mano no se mueve) hacia afuera del torso
				var ha := _pos(sk, S + "Hand")
				var ax := (ha - sh)
				if ax.length() < 0.05:
					break
				ax = ax.normalized()
				var el := _pos(sk, S + "ForeArm")
				var e := (el - sh) - ax * (el - sh).dot(ax)
				if e.length() < 0.02:
					break
				var tang := ax.cross(e.normalized())
				var sgn := signf(tang.dot(wn))
				if sgn == 0.0:
					break
				var ang := clampf(worst / maxf(e.length() * 0.7, 0.04), 0.0, 0.6) * sgn
				var hb := sk.get_bone_global_pose(hand).basis
				_rotate_global(sk, arm, Basis(ax, ang))
				var fb := sk.get_bone_global_pose(sk.get_bone_parent(hand)).basis   # la mano conserva su orientación (agarre)
				sk.set_bone_pose_rotation(hand, (fb.inverse() * hb).orthonormalized().get_rotation_quaternion())
			else:
				# BRAZO LIBRE: gira el hombro hacia afuera por la normal del torso
				var lever := wp - sh
				var axis := lever.cross(wn)
				if axis.length_squared() < 1e-8 or lever.length() < 0.05:
					break
				_rotate_global(sk, arm, Basis(axis.normalized(), atan2(worst * (1.0 - hold), lever.length())))
			var after: float = _worst(sk, S)[0]
			if after >= worst - 0.002:
				sk.set_bone_pose_rotation(arm, q_arm)         # no mejoró (otra parte del brazo entraría): se deshace y se deja
				sk.set_bone_pose_rotation(hand, q_hand)
				break
			last_fix[side] += worst - after
