extends ArmIK
## IK de brazos del operador C90 (hereda TODO de ArmIK, que queda congelado en la APK) con lo que le falta a un operador táctico:
##  * CAMBIO DE HOMBRO (transición de hombro): shoulder_l = 0 culata en el hombro derecho, 1 en el izquierdo. Al pasar, el fusil se recoge contra
##    el pecho (sin barrer a nadie con el cañón), las manos se cruzan por encima y por debajo del arma y la culata se apoya en el otro hombro:
##    la mano izquierda toma la empuñadura y la derecha el guardamanos. El torso se gira en espejo (el hombro de tiro queda atrás) y la cabeza
##    compensa para seguir mirando por la mira. Se usa al asomarse a la izquierda de una esquina o puerta: se expone menos el cuerpo.
##  * La cabeza se apoya del lado del hombro de tiro (cara contra la culata).
## Sin class_name (paquete de código): lo crea c90_actor._build_body en lugar del ArmIK de siempre.

## Marcos de mano espejados (mismo formato que WeaponGrip: dedos, palma, retroceso de la muñeca, separación de la palma; espacio del arma).
const RIGHT_ON_HANDGUARD := [Vector3(-0.6, 0.15, -0.78), Vector3(-0.55, 0.85, 0.0), 0.07, 0.035]   ## espejo de RIFLE_LEFT
const LEFT_ON_GRIP := [Vector3(0.3, -0.55, -0.78), Vector3(0.85, -0.35, 0.1), 0.075, 0.035]          ## espejo de RIFLE_RIGHT
const TWIST_MAX := 1.4                 ## radianes: giro máximo del torso para el espejo (≈ 80°)

var shoulder_l := 0.0                  ## 0 = hombro derecho … 1 = hombro izquierdo (lo anima c90_actor)
## MODO TÍTERE (recargas, sacar/guardar, puertas, mochila, bombeo): el código (c90_moves) dice dónde va el arma en el mundo y dónde van las
## manos. Mano vacía ({}) = la mano agarra el arma (derecha: empuñadura · izquierda: guardamanos). Peso 0 = la mano queda como la animación.
var puppet := false
var puppet_xf := Transform3D()
var puppet_r := {}
var puppet_rw := 1.0
var puppet_l := {}
var puppet_lw := 1.0
## 0 = la mano de apoyo en el marcador Support del arma; >0 la corre hacia la empuñadura (tendido: el brazo izquierdo apoyado en el codo
## no llega al guardamanos largo; el tirador toma el arma más atrás, cerca del brocal del cargador).
var support_slide := 0.0
## DEDOS POR ARMA (data/agarres.json, tools/agarre/ajustar_agarre.gd): cada dedo cerrado hasta tocar la malla real de ESA arma. perfil_r = mano
## de tiro con el índice estirado sobre el cajón; perfil_gatillo = el índice en el gatillo; gatillo 0..1 lo lleva de uno a otro (lo anima
## c90_actor: al apuntar o disparar). perfil_l = mano de apoyo ({} = el perfil fijo de ArmIK). Vacíos = los perfiles genéricos de siempre.
var perfil_r := {}
var perfil_l := {}
var perfil_gatillo := []
var gatillo := 0.0
## TRONCO ERGUIDO AL APUNTAR: algunos clips (agachado caminando, herido) encorvan el tronco 45–60° hacia adelante; con el arma al hombro
## por IK la cabeza termina por delante de la culata (pose rara). Si upright = true y se apunta, el exceso sobre LEAN_MAX se endereza.
var upright := true
const LEAN_MAX := 0.2                    ## rad (~11°): inclinación hacia adelante permitida apuntando (auditado: más, el chaleco toca el arma)
var lean_now := 0.0                     ## inclinación medida del tronco hacia adelante (rad; −9 = no se midió): para el auditor
var lean_fix := 0.0                    ## diagnóstico: corrección aplicada (rad)
var twist_now := 0.0                   ## diagnóstico: giro de torso aplicado en este cuadro (rad)
var _yaw_base := 0.0
var _head_base := 0.0

## CODO HACIA AFUERA EN EL MARCO DEL PECHO. ArmIK (congelado) fija el polo del codo en el espacio del esqueleto como (±1,5, −1, 0,25), que supone
## el esqueleto Mixamo con X = costado. El de los operadores (malla Tripo con huesos mixamorig) tiene el COSTADO EN Z (medido: eje derecho del
## pecho en reposo = (−0,04, −0,02, 1,0)), así que con ese polo un codo apuntaba hacia atrás y el otro hacia adelante, y al girar el torso
## (clips de apuntar, cambio de hombro, agachado) el brazo se metía en el pecho. Acá el polo sale de los hombros y la columna DE ESTE CUADRO:
## afuera (1,5) + abajo (1, mitad hacia los pies y mitad hacia el piso real: tendido el codo va al piso) + un poco adelante (0,25).
func _solve_pole(sk: Skeleton3D, right: bool, target: Transform3D, w: float) -> void:
	var up: int = _b.RightArm if right else _b.LeftArm
	var lo: int = _b.RightForeArm if right else _b.LeftForeArm
	var ha: int = _b.RightHand if right else _b.LeftHand
	_solve(sk, up, lo, ha, target, chest_pole(sk, right), w)

func chest_pole(sk: Skeleton3D, right: bool) -> Vector3:
	var R := sk.get_bone_global_pose(_b.RightArm).origin - sk.get_bone_global_pose(_b.LeftArm).origin
	var U := (sk.get_bone_global_pose(_b.Neck).origin - sk.get_bone_global_pose(_b.Spine1).origin).normalized()
	R = (R - U * R.dot(U)).normalized()
	var F := U.cross(R).normalized()
	var wd := (sk.global_transform.basis.inverse() * Vector3.DOWN).normalized()
	# erguido: el codo va hacia la cadera y el piso a la vez. Tendido (columna casi horizontal) va al PISO y hacia afuera, nunca hacia los pies
	# (si no, quedaba debajo del pecho).
	var horiz := clampf(1.0 - absf(U.dot(-wd)) / 0.7, 0.0, 1.0)
	var down := (-U * (1.0 - horiz) + wd).normalized()
	return ((R if right else -R) * (1.5 + horiz * 0.5) + down * 1.0 + F * 0.25 + U * 0.3 * horiz).normalized()

static func frame_of(weapon_xf: Transform3D, marker: Vector3, d: Array) -> Dictionary:
	var b := weapon_xf.basis.orthonormalized()
	var fdir: Vector3 = (b * (d[0] as Vector3)).normalized()
	var pdir: Vector3 = (b * (d[1] as Vector3)).normalized()
	var p: Vector3 = weapon_xf * marker
	return {"wrist": p - fdir * float(d[2]) - pdir * float(d[3]), "finger": fdir, "palm": pdir}

func _rifle_switch() -> bool:
	return shoulder_l > 0.001 and enabled_arms and use_attached_weapon and not weapon_is_pistol and not weapon_extended and weapon_target_w > 0.001

## INCLINARSE A LA IZQUIERDA (dueño 24/12: «sólo arregla la cadera un poco»). El fusil pasa al hombro izquierdo y el pecho gira hacia ese lado, pero
## los clips son de tirador derecho y dejan la cadera girada ~55° para el otro: la cintura quedaba retorcida 80° y parecía que se caía. Acá la
## cadera acompaña al pecho una parte (GIRO) y compensa el peso (PESO_X); las piernas la siguen por IK con los PIES donde los pone el clip.
## Fuera de esa inclinación no toca nada: caminar, correr y agacharse son los clips tal cual.
var retro := 0.0                       ## m: patada del arma (c90_actor)
var peso := 0.0                        ## 0 … 1: inclinado a la izquierda
const GIRO := 0.7                      ## rad que gira la cadera hacia la izquierda, como mucho (nunca pasa del frente)
const PESO_X := -0.05                    ## m que se corre la cadera hacia la izquierda (negativo: a la derecha, compensa el torso)
const PESO_Y := 0.02                   ## m que baja
const PIERNA := [["RightUpLeg", "RightLeg", "RightFoot"], ["LeftUpLeg", "LeftLeg", "LeftFoot"]]
var _hu := {}                          ## huesos de las piernas

func _cadera(sk: Skeleton3D) -> void:
	if peso < 0.001:
		return
	if _hu.is_empty():
		for l in PIERNA:
			for n in l:
				_hu[n] = sk.find_bone("mixamorig_" + n)
	var inv := sk.global_transform.affine_inverse().basis
	var u := (inv * body_up).normalized()
	var f := inv * body_fwd
	f = (f - u * f.dot(u)).normalized()
	var pose := []
	for l in PIERNA:
		var t: Array[Transform3D] = [sk.get_bone_global_pose(_hu[l[0]]), sk.get_bone_global_pose(_hu[l[1]]), sk.get_bone_global_pose(_hu[l[2]])]
		pose.append(t)
	var hip := sk.get_bone_global_pose(_b.Hips)
	var cr: Vector3 = (pose[1][0].origin - pose[0][0].origin).cross(u)               # adelante de la cadera
	var ang := atan2(-f.cross(cr).dot(u), f.dot(cr))                                  # + = girada a la derecha
	var g := Basis(u, clampf(ang, 0.0, GIRO) * peso)
	hip.basis = g * hip.basis
	hip.origin -= f.cross(u) * (peso * PESO_X) + u * (peso * PESO_Y)
	sk.set_bone_global_pose(_b.Hips, hip)
	for i in 2:
		_pierna(sk, PIERNA[i], pose[i], g)

## Pierna de dos huesos: el pie se queda donde estaba, con su giro, y la rodilla dobla como en el clip.
func _pierna(sk: Skeleton3D, l: Array, t: Array[Transform3D], g: Basis) -> void:
	var a := sk.get_bone_global_pose(_hu[l[0]]).origin
	var q := Basis(Quaternion.IDENTITY.slerp(g.get_rotation_quaternion(), 0.5))       # la rodilla acompaña la mitad del giro
	var b0 := a + q * (t[1].origin - t[0].origin)
	var c0 := b0 + q * (t[2].origin - t[1].origin)
	var l1 := a.distance_to(b0)
	var l2 := b0.distance_to(c0)
	var v := t[2].origin - a
	var d := clampf(v.length(), 0.05, (l1 + l2) * 0.998)
	var dir := v.normalized()
	var cs := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var pol := (b0 - a) - dir * (b0 - a).dot(dir)
	if pol.length_squared() < 1e-6:
		pol = body_fwd - dir * body_fwd.dot(dir)
	var rod := a + dir * (l1 * cs) + pol.normalized() * (l1 * sqrt(maxf(1.0 - cs * cs, 0.0)))
	var fin := a + dir * d
	sk.set_bone_global_pose(_hu[l[0]], Transform3D(Basis(Quaternion((b0 - a).normalized(), (rod - a).normalized())) * q * t[0].basis, a))
	sk.set_bone_global_pose(_hu[l[1]], Transform3D(Basis(Quaternion((c0 - b0).normalized(), (fin - rod).normalized())) * q * t[1].basis, rod))
	sk.set_bone_global_pose(_hu[l[2]], Transform3D(t[2].basis, fin))

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or _b.is_empty():
		return
	_cadera(sk)
	_yaw_base = spine_yaw
	_head_base = head_yaw
	twist_now = 0.0
	var pitch_base := spine_pitch
	lean_fix = 0.0
	lean_now = -9.0
	if upright and not puppet and weapon_target_w > 0.001 and use_attached_weapon:
		var inv0 := sk.global_transform.affine_inverse()
		var up0 := (inv0.basis * body_up).normalized()
		var fw0 := (inv0.basis * body_fwd).normalized()
		var tv := sk.get_bone_global_pose(_b.Neck).origin - sk.get_bone_global_pose(_b.Hips).origin
		var lean := atan2(tv.dot(fw0), tv.dot(up0))
		lean_now = lean
		if lean > LEAN_MAX and lean < 1.3:
			lean_fix = (lean - LEAN_MAX) * weapon_target_w
			spine_pitch = pitch_base + lean_fix      # pitch + = hacia atrás (body_right = −x del modelo)
	if not puppet and _rifle_switch() and weapon_aim_dir.length_squared() > 0.1:
		# torso en espejo: se mide cuánto gira el pecho respecto de la mira EN ESTA animación (cada clip trae su giro) y se lo da vuelta
		var inv := sk.global_transform.affine_inverse()
		var up := (inv.basis * body_up).normalized()
		var d := inv.basis * weapon_aim_dir
		d = (d - up * d.dot(up)).normalized()
		var v := sk.get_bone_global_pose(_b.LeftArm).origin - sk.get_bone_global_pose(_b.RightArm).origin
		v = v - up * v.dot(up)
		if v.length() > 0.05 and d.length() > 0.5:
			var f := v.normalized().cross(up)
			var th := atan2(d.cross(f).dot(up), d.dot(f))
			var k := smoothstep(0.0, 1.0, shoulder_l)
			twist_now = clampf(-2.0 * th, -TWIST_MAX, TWIST_MAX) * k
			spine_yaw = _yaw_base + twist_now
			head_yaw = _head_base - twist_now
	if not perfil_r.is_empty() and use_attached_weapon and not grip_r.is_empty():
		grip_r = _perfil_tiro()
		grip_l = perfil_l if not perfil_l.is_empty() else GRIP_HANDGUARD_L
	super._process_modification()
	spine_yaw = _yaw_base
	head_yaw = _head_base
	spine_pitch = pitch_base

## La pistola patea en las manos (ArmIK sólo mueve la culata, y la pistola no tiene): el mismo lugar de siempre, corrido hacia atrás.
func _patea_pistola(sk: Skeleton3D, inv: Transform3D) -> void:
	var sr := sk.global_transform * sk.get_bone_global_pose(_b.RightArm).origin
	var sl := sk.global_transform * sk.get_bone_global_pose(_b.LeftArm).origin
	var d := weapon_aim_dir.normalized()
	var bb := Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.97 else Vector3(weapon_aim_facing, 0, 0))
	weapon_target = Transform3D(bb, sr.lerp(sl, -0.3) + Vector3(0, -0.15, 0) + d * (0.56 - retro) - bb * weapon_grip_local)
	var ad := weapon_aim_dir
	weapon_aim_dir = Vector3.ZERO                      # con la mira en cero, ArmIK usa weapon_target tal cual
	super._process_attached(sk, inv)
	weapon_aim_dir = ad

func _process_attached(sk: Skeleton3D, inv: Transform3D) -> void:
	if puppet:
		_process_puppet(sk, inv)
		return
	if not _rifle_switch():
		if weapon_is_pistol and not weapon_extended and retro > 0.0005 and weapon_target_w > 0.001 and weapon_aim_dir.length_squared() > 0.1:
			_patea_pistola(sk, inv)
		elif support_slide > 0.001 and not weapon_is_pistol:
			var keep := weapon_support
			weapon_support = weapon_support.lerp(weapon_grip_local, clampf(support_slide, 0.0, 0.8))
			super._process_attached(sk, inv)
			weapon_support = keep
		else:
			super._process_attached(sk, inv)
		return
	if shoulder_open > 0.001:
		_open_shoulders(sk, inv)
	var s := clampf(shoulder_l, 0.0, 1.0)
	var mid := sin(PI * s)                       # 0 en los hombros, 1 en el medio del cambio
	var sr := sk.global_transform * sk.get_bone_global_pose(_b.RightArm).origin
	var sl := sk.global_transform * sk.get_bone_global_pose(_b.LeftArm).origin
	var d := weapon_aim_dir.normalized() if weapon_aim_dir.length_squared() > 0.1 else (weapon_target.basis * Vector3.FORWARD).normalized()
	var up := Vector3.UP if absf(d.y) < 0.97 else Vector3(weapon_aim_facing, 0, 0)
	var bb := Basis.looking_at(d, up)
	# en el medio del cambio el arma se cantea un poco (la boca no se mueve, se recoge contra el pecho)
	bb = bb * Basis(Vector3(0, 0, 1), deg_to_rad(18.0) * mid * (1.0 if s < 0.5 else -1.0))
	var fwd := 0.17 if weapon_length < 0.72 else 0.13
	var pocket := sr.lerp(sl, smoothstep(0.0, 1.0, s)) + d * (fwd - 0.12 * mid) + Vector3(0, -0.02 + 0.05 * mid, 0)
	var wt := Transform3D(bb, pocket - bb * weapon_butt)
	if weapon_aim_dir.length_squared() <= 0.1:
		wt = weapon_target
	else:
		weapon_target = wt
	last_weapon_skel = inv * wt
	if weapon_node:
		weapon_node.transform = last_weapon_skel
	var wx := sk.global_transform * last_weapon_skel
	var swap := smoothstep(0.3, 0.7, s)
	var cross := sin(PI * swap)                  # las manos se cruzan: la derecha por arriba del arma, la izquierda por abajo
	var wup := wx.basis.orthonormalized().y
	var r0 := WeaponGrip.hand_frame(wx, weapon_grip_local, true, false)
	var r1 := frame_of(wx, weapon_support, RIGHT_ON_HANDGUARD)
	var rf := _blend_frames(r0, r1, swap)
	rf.wrist = (rf.wrist as Vector3) + wup * 0.09 * cross
	var l0 := WeaponGrip.hand_frame(wx, weapon_support, false, false, weapon_support_kind)
	var l1 := frame_of(wx, weapon_grip_local, LEFT_ON_GRIP)
	var lf := _blend_frames(l0, l1, swap)
	lf.wrist = (lf.wrist as Vector3) - wup * 0.07 * cross
	if right_override_active and right_override_weight > 0.001:
		rf = _blend_frames(rf, right_override_frame, right_override_weight)
	if left_override_active and left_override_weight > 0.001:
		lf = _blend_frames(lf, left_override_frame, left_override_weight)
	var w := weapon_target_w
	var rt := Transform3D(WeaponGrip.frame_basis(finger_local_r, palm_local_r, inv.basis * rf.finger, inv.basis * rf.palm), inv * rf.wrist)
	_solve_pole(sk, true, rt, w)
	var lt := Transform3D(WeaponGrip.frame_basis(finger_local_l, palm_local_l, inv.basis * lf.finger, inv.basis * lf.palm), inv * lf.wrist)
	_solve_pole(sk, false, lt, maxf(w, left_grip_weight) if s > 0.5 else w * left_grip_weight)
	# dedos: la mano que tiene la empuñadura cierra como empuñadura; la del guardamanos, como guardamanos
	var tiro := _perfil_tiro() if not perfil_r.is_empty() else GRIP_RIFLE_R
	var apoyo := perfil_l if not perfil_l.is_empty() else GRIP_HANDGUARD_L
	if swap > 0.5:
		grip_r = GRIP_HANDGUARD_L      # (la derecha en el guardamanos: el perfil de apoyo es de la mano izquierda, se usa el genérico)
		grip_l = tiro
	else:
		grip_r = tiro
		grip_l = apoyo

## Perfil de la mano de tiro con el índice entre «estirado sobre el cajón» y «en el gatillo».
func _perfil_tiro() -> Dictionary:
	if perfil_gatillo.size() < 3 or gatillo <= 0.001:
		return perfil_r
	var out := perfil_r.duplicate()
	var a: Array = perfil_r.get("Index", [0, 0, 0])
	var k := clampf(gatillo, 0.0, 1.0)
	out["Index"] = [lerpf(float(a[0]), float(perfil_gatillo[0]), k), lerpf(float(a[1]), float(perfil_gatillo[1]), k), lerpf(float(a[2]), float(perfil_gatillo[2]), k)]
	return out

func _process_puppet(sk: Skeleton3D, inv: Transform3D) -> void:
	last_weapon_skel = inv * puppet_xf
	if weapon_node:
		weapon_node.transform = last_weapon_skel
	var rf := puppet_r if not puppet_r.is_empty() else WeaponGrip.hand_frame(puppet_xf, weapon_grip_local, true, weapon_is_pistol)
	var lf := puppet_l if not puppet_l.is_empty() else WeaponGrip.hand_frame(puppet_xf, weapon_support, false, weapon_is_pistol, weapon_support_kind)
	if puppet_rw > 0.001:
		_solve_pole(sk, true, Transform3D(WeaponGrip.frame_basis(finger_local_r, palm_local_r, inv.basis * rf.finger, inv.basis * rf.palm), inv * rf.wrist), puppet_rw)
	if puppet_lw > 0.001:
		_solve_pole(sk, false, Transform3D(WeaponGrip.frame_basis(finger_local_l, palm_local_l, inv.basis * lf.finger, inv.basis * lf.palm), inv * lf.wrist), puppet_lw)
