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
var escala_cabeza := 1.0             ## primera persona: la cabeza propia se achica (0,001) para que no tape la cámara ni la mira
var last_fix := {"r": 0.0, "l": 0.0}   ## cuánto se corrigió en el último cuadro (m): para el auditor y las pruebas
var _id := {}

func _bi(sk: Skeleton3D, n: String) -> int:
	if not _id.has(n):
		_id[n] = sk.find_bone(P + n)
	return _id[n]

func _pos(sk: Skeleton3D, n: String) -> Vector3:
	return sk.get_bone_global_pose(_bi(sk, n)).origin

## [profundidad (m, 0 = afuera), normal hacia afuera] del punto p (espacio del esqueleto) en el torso.
func _depth(sk: Skeleton3D, p: Vector3) -> Array:
	var r_axis := _pos(sk, "RightArm") - _pos(sk, "LeftArm")
	var best := 0.0
	var nrm := Vector3.ZERO
	for i in 4:
		var a := _pos(sk, CHAIN[i])
		var b := _pos(sk, CHAIN[i + 1])
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
		if (t <= 0.0 and i > 0) or (t >= 1.0 and i < 3):
			continue
		var up := ab.normalized()
		var rr := r_axis if i >= 2 else (_pos(sk, "RightUpLeg") - _pos(sk, "LeftUpLeg"))
		rr = (rr - up * rr.dot(up)).normalized()
		var fw := up.cross(rr).normalized()
		var d := p - (a + ab * t)
		var x := d.dot(rr)
		var z := d.dot(fw)
		if i == 0 and d.dot(up) < -0.02:
			continue
		var ax: Array = TORSO[CHAIN[i]]
		var aw: float = ax[0]
		var az: float = ax[1] if z > 0.0 else ax[2]
		var rn := sqrt(pow(x / aw, 2) + pow(z / az, 2))
		if rn < 1.0:
			var dd := (1.0 - rn) * minf(aw, az) + MARGIN
			if dd > best:
				best = dd
				nrm = rr * (x / (aw * aw)) + fw * (z / (az * az))
				if nrm.length_squared() < 1e-6:
					nrm = rr
				nrm = nrm.normalized()
	return [best, nrm]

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
		var r := _depth(sk, p)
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
	var hcab := _bi(sk, "Head")
	if hcab >= 0:
		sk.set_bone_pose_scale(hcab, Vector3.ONE * escala_cabeza)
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
