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
var puppet_zurdo := false              ## la pose es de tirador zurdo: la izquierda cierra como mano de tiro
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
## MANOS EN LA PISTOLA, RESUELTAS CON COLISIÓN (agarre_op.gd): transform de cada mano en el espacio del arma y giro de cada dedo. {} = marcos genéricos.
const AOP := preload("res://systems/actor/agarre_op.gd")
const MV := preload("res://systems/actor/c90_moves.gd")
var toma := {}
## EMPUÑADURA DELANTERA PUESTA (agarre_op.manopla): la mano de apoyo la cierra a ella y no al guardamanos. {xl, ld, xr, rd}; {} = no tiene.
var manopla := {}
var mira := Vector3.ZERO               ## hacia dónde se tira, también recargando (weapon_aim_dir queda en cero en las poses de títere)
var frente := 0.0                      ## 0 = el pecho como lo trae el clip … 1 = de frente, para tirar a dos manos con la pistola (lo anima c90_actor)
var hombros := []                      ## [derecho, izquierdo] de este cuadro ya con el pecho girado (espacio del esqueleto): los usa c90_moves
var _dq := [[], []]                    ## huesos de los dedos: derecha, izquierda (Thumb1…3, Index1…3, Middle, Ring, Pinky)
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
	return (shoulder_l > 0.001 or absf(canteo) > 0.001) and enabled_arms and use_attached_weapon and not weapon_is_pistol and not weapon_extended and weapon_target_w > 0.001

## POSTURA EN ESPEJO (dueño 24/12: «si me inclino o me desplazo a la izquierda, que el pie que estaba adelante lo cambie por el que estaba atrás, como que lo
## espeja, y ahí se puede inclinar bien»). Los clips son de tirador diestro: pie izquierdo adelante y pecho girado a la derecha. Para la izquierda, el cuerpo
## ENTERO del mismo clip se refleja en el plano del medio: la caminata, la cadera, el tronco y la cabeza son los de siempre, vistos en un espejo (la inclinación
## a la izquierda queda idéntica a la derecha). El cambio son dos pasos: primero un pie y después el otro, cada uno por el aire; caminando, sin levantar de más.
## Los brazos y el arma los ubica después el IK de siempre.
var canteo := 0.0                      ## −1 … 1: el fusil inclinado para mirar por la mira de 45° (1 = la derecha, se inclina a la izquierda)
var retro := 0.0                       ## m: patada del arma (c90_actor)
var espejo := 0.0                      ## 0 = tirador diestro (el clip tal cual) … 1 = en espejo (lo anima c90_actor)
var quieto := 1.0                      ## 1 = parado (los pasos del cambio se levantan) … 0 = caminando
const MEDIO := ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head"]
const PARES := ["Shoulder", "Arm", "ForeArm", "Hand", "UpLeg", "Leg", "Foot", "ToeBase"]
const PIERNA := [["RightUpLeg", "RightLeg", "RightFoot"], ["LeftUpLeg", "LeftLeg", "LeftFoot"]]
const ALTO_PASO := 0.055               ## m que se levanta cada pie en el cambio
var _hu := {}                          ## huesos de las piernas
var _esp: Array = []                   ## [hueso, su par, el padre, pierna (0 der, 1 izq, −1 no)] de padres a hijos
var _resto := {}                       ## giro de descanso de cada hueso (esqueleto)

func _armar_espejo(sk: Skeleton3D) -> void:
	for l in PIERNA:
		for n in l:
			_hu[n] = sk.find_bone("mixamorig_" + n)
	var par := {}
	for n in MEDIO:
		var h := sk.find_bone("mixamorig_" + str(n))
		if h >= 0:
			par[h] = [h, -1]
	for n in PARES:
		var r := sk.find_bone("mixamorig_Right" + str(n))
		var l := sk.find_bone("mixamorig_Left" + str(n))
		if r >= 0 and l >= 0:
			var p: bool = str(n) in ["UpLeg", "Leg", "Foot", "ToeBase"]
			par[r] = [l, 0 if p else -1]
			par[l] = [r, 1 if p else -1]
	for h in sk.get_bone_count():                       # (los padres siempre tienen un número menor)
		if par.has(h):
			_esp.append([h, par[h][0], sk.get_bone_parent(h), par[h][1]])
			_resto[h] = sk.get_bone_global_rest(h).basis.orthonormalized()

func _espejar(sk: Skeleton3D) -> void:
	if espejo < 0.001:
		return
	if _esp.is_empty():
		_armar_espejo(sk)
	var inv := sk.global_transform.affine_inverse().basis
	var n := (inv * body_right).normalized()
	var u := (inv * body_up).normalized()
	var ref := Basis(Vector3(1.0 - 2.0 * n.x * n.x, -2.0 * n.x * n.y, -2.0 * n.x * n.z), Vector3(-2.0 * n.x * n.y, 1.0 - 2.0 * n.y * n.y, -2.0 * n.y * n.z),
		Vector3(-2.0 * n.x * n.z, -2.0 * n.y * n.z, 1.0 - 2.0 * n.z * n.z))
	var k := smoothstep(0.0, 1.0, espejo)
	# cada pierna en su tiempo: la derecha (que en el clip está atrás) pasa adelante primero al ir a la izquierda; al volver, al revés
	var kp := [lerpf(k, smoothstep(0.0, 0.62, espejo), quieto), lerpf(k, smoothstep(0.38, 1.0, espejo), quieto)]
	var pies: Array[Transform3D] = [sk.get_bone_global_pose(_hu.RightFoot), sk.get_bone_global_pose(_hu.LeftFoot)]
	var giro := {}                                                     # giro global de cada hueso en el clip
	for e in _esp:
		giro[e[0]] = sk.get_bone_global_pose(e[0]).basis.orthonormalized()
	var otro := {}                                                     # el mismo, reflejado: el de su par, visto en el espejo
	for e in _esp:
		otro[e[0]] = ref * (giro[e[1]] * (_resto[e[1]] as Basis).inverse()) * ref * (_resto[e[0]] as Basis)
	var cad: int = _b.Hips
	var p0 := sk.get_bone_pose_position(cad)
	for e in _esp:
		var h: int = e[0]
		var loc: Basis
		if e[2] >= 0 and otro.has(e[2]):
			loc = (otro[e[2]] as Basis).inverse() * (otro[h] as Basis)
		elif e[2] >= 0:
			loc = sk.get_bone_global_pose(e[2]).basis.orthonormalized().inverse() * (otro[h] as Basis)
		else:
			loc = otro[h]
		var f: float = k if e[3] < 0 else float(kp[e[3]])
		sk.set_bone_pose_rotation(h, sk.get_bone_pose_rotation(h).slerp(loc.orthonormalized().get_rotation_quaternion(), f))
	sk.set_bone_pose_position(cad, p0.lerp(ref * p0 if sk.get_bone_parent(cad) < 0 else p0, k))
	# los pies pisan donde pisaría el espejo del otro (y en el camino van por el aire)
	for i in 2:
		var l: Array = PIERNA[i]
		var t: Array[Transform3D] = [sk.get_bone_global_pose(_hu[l[0]]), sk.get_bone_global_pose(_hu[l[1]]), sk.get_bone_global_pose(_hu[l[2]])]
		var fk := float(kp[i])
		t[2].origin = pies[i].origin.lerp(ref * pies[1 - i].origin, fk) + u * (sin(PI * fk) * ALTO_PASO * quieto)
		_pierna(sk, l, t)

## Pierna de dos huesos: el pie va a t[2] (con su giro) y la rodilla dobla hacia donde ya doblaba.
func _pierna(sk: Skeleton3D, l: Array, t: Array[Transform3D]) -> void:
	var a := t[0].origin
	var b0 := t[1].origin
	var c0 := sk.get_bone_global_pose(_hu[l[2]]).origin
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
	sk.set_bone_global_pose(_hu[l[0]], Transform3D(Basis(Quaternion((b0 - a).normalized(), (rod - a).normalized())) * t[0].basis, a))
	sk.set_bone_global_pose(_hu[l[1]], Transform3D(Basis(Quaternion((c0 - b0).normalized(), (fin - rod).normalized())) * t[1].basis, rod))
	sk.set_bone_global_pose(_hu[l[2]], Transform3D(t[2].basis, fin))

## Cuánto está girado el pecho respecto de la mira (rad); 9 = no se puede medir.
func _giro_pecho(sk: Skeleton3D) -> float:
	var inv := sk.global_transform.affine_inverse()
	var up := (inv.basis * body_up).normalized()
	var d := inv.basis * (mira if weapon_is_pistol and mira.length_squared() > 0.1 else weapon_aim_dir)
	d = (d - up * d.dot(up)).normalized()
	var v := sk.get_bone_global_pose(_b.LeftArm).origin - sk.get_bone_global_pose(_b.RightArm).origin
	v = v - up * v.dot(up)
	if v.length() <= 0.05 or d.length() <= 0.5:
		return 9.0
	var f := v.normalized().cross(up)
	return atan2(d.cross(f).dot(up), d.dot(f))

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or _b.is_empty():
		return
	var cruza := not puppet and _rifle_switch() and weapon_aim_dir.length_squared() > 0.1
	var corta := use_attached_weapon and weapon_is_pistol and frente > 0.001 and mira.length_squared() > 0.1
	var pecho := _giro_pecho(sk) if cruza or corta else 9.0   # como lo trae el clip, antes del espejo
	_espejar(sk)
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
	if cruza and pecho < 8.0:
		# torso en espejo: el pecho termina girado para el otro lado lo mismo que en el clip. Con la postura en espejo ya está; acá va sólo lo que falte
		var th := _giro_pecho(sk)
		if th < 8.0:
			twist_now = clampf(wrapf(pecho * (1.0 - 2.0 * smoothstep(0.0, 1.0, shoulder_l)) - th, -PI, PI), -TWIST_MAX, TWIST_MAX)
			spine_yaw = _yaw_base + twist_now
			head_yaw = _head_base - twist_now
	elif corta and pecho < 8.0:
		# pistola a dos manos: el pecho va casi de frente. De costado (como lo trae el clip) el brazo izquierdo cruzaba el pecho y el hombro se hundía en el chaleco
		var th := _giro_pecho(sk)
		if th < 8.0:
			twist_now = clampf(wrapf(pecho * 0.22 * (1.0 - 2.0 * espejo) - th, -PI, PI), -TWIST_MAX, TWIST_MAX) * smoothstep(0.0, 1.0, frente)
			spine_yaw = _yaw_base + twist_now
			head_yaw = _head_base - twist_now
	if not perfil_r.is_empty() and use_attached_weapon and not grip_r.is_empty():
		grip_r = _perfil_tiro()
		grip_l = perfil_l if not perfil_l.is_empty() else GRIP_HANDGUARD_L
		if puppet and puppet_zurdo:
			grip_l = grip_r
			grip_r = GRIP_HANDGUARD_L
	super._process_modification()
	spine_yaw = _yaw_base
	head_yaw = _head_base
	spine_pitch = pitch_base

## Los dedos, como ArmIK pero con los giros ya hechos: la cuenta (treinta giros) se rehace sólo cuando cambia el agarre. Y al que está lejos no se le ven: ni se tocan.
var sin_dedos := false                       ## (segun_distancia.gd)
var _dd := []                                ## con qué agarre se hicieron
var _db := PackedInt32Array()
var _dg: Array[Quaternion] = []
func _apply_curl(sk: Skeleton3D) -> void:
	if sin_dedos:
		return
	var con := [grip_r, grip_l, curl_r, curl_l, item_r, item_l, trigger_curl]
	if con != _dd:
		_dd = con
		_db.clear()
		_dg.clear()
		for f in _fingers:
			var prof: Dictionary = GRIP_FIST if (item_r if f.right else item_l) else (grip_r if f.right else grip_l)
			var c: float = curl_r if f.right else curl_l
			if prof.is_empty() and c < 0.0:
				continue
			var ang := c
			if prof.is_empty():
				if f.right and f.index:
					ang *= trigger_curl
				if f.thumb:
					ang *= 0.7 if f.k == 1 else 0.6
				elif f.k == 1:
					ang *= 0.85
			else:
				ang = deg_to_rad(float(prof[f.f][f.k - 1]))
			_db.append(f.bone)
			_dg.append(f.rest * Quaternion(f.axis, ang))
	for i in _db.size():
		sk.set_bone_pose_rotation(_db[i], _dg[i])

## Pone (o saca) el agarre resuelto de la pistola que tiene en la mano y deja en el arma los marcos de las dos manos, para las poses de c90_moves.
func tomar(w: Firearm, t: Dictionary) -> void:
	toma = t
	if t.is_empty():
		return
	_huesos_dedos()
	w.set_meta(&"toma_r", {"wrist": t.xr.origin, "finger": t.xr.basis * finger_local_r, "palm": t.xr.basis * palm_local_r})
	w.set_meta(&"toma_l", {"wrist": t.xl.origin, "finger": t.xl.basis * finger_local_l, "palm": t.xl.basis * palm_local_l})

## Pone (o saca, con {}) la empuñadura delantera del fusil que tiene en la mano. Se llama cada vez que cambian el arma o esa pieza.
func apoyar(w: Firearm, t: Dictionary) -> void:
	manopla = t
	if w.is_pistol:
		return
	if t.is_empty():
		w.remove_meta(&"toma_l")
		return
	_huesos_dedos()
	w.set_meta(&"toma_l", {"wrist": t.xl.origin, "finger": t.xl.basis * finger_local_l, "palm": t.xl.basis * palm_local_l})

## Marco (mundo) de la mano de apoyo en la empuñadura delantera; `der` = la derecha, con el arma en el otro hombro.
func _en_manopla(wx: Transform3D, der: bool) -> Dictionary:
	var x: Transform3D = manopla.xr if der else manopla.xl
	var b := wx.basis.orthonormalized() * x.basis
	return {"wrist": wx * x.origin, "finger": b * (finger_local_r if der else finger_local_l), "palm": b * (palm_local_r if der else palm_local_l)}

func _huesos_dedos() -> void:
	var sk := get_skeleton()
	if (_dq[0] as Array).is_empty():
		for l in 2:
			for f in ["Thumb", "Index", "Middle", "Ring", "Pinky"]:
				for k in 3:
					(_dq[l] as Array).append(sk.find_bone("mixamorig_%sHand%s%d" % ["Right" if l == 0 else "Left", f, k + 1]))

func _mano_a(sk: Skeleton3D, inv: Transform3D, der: bool, f: Dictionary, w: float) -> void:
	var b := WeaponGrip.frame_basis(finger_local_r, palm_local_r, inv.basis * f.finger, inv.basis * f.palm) if der else WeaponGrip.frame_basis(finger_local_l, palm_local_l, inv.basis * f.finger, inv.basis * f.palm)
	_solve_pole(sk, der, Transform3D(b, inv * f.wrist), w)

## Dedos resueltos: enteros con la mano en su lugar sobre el arma, y se van soltando a medida que se aleja (recarga, corredera).
func _dedos_a(sk: Skeleton3D, der: bool, lejos: float, w: float) -> void:
	var k := (1.0 - smoothstep(0.015, 0.09, lejos)) * w
	if k < 0.01 or sin_dedos:
		return
	var h: Array = _dq[0 if der else 1]
	var t := toma if not toma.is_empty() else manopla
	var q: Array = t.rd if der else t.ld
	for i in 15:
		var g: Quaternion = q[i]
		if der and i >= 3 and i < 6 and gatillo > 0.001 and t.has("rg"):
			g = g.slerp(toma.rg[i - 3], gatillo)
		sk.set_bone_pose_rotation(h[i], g if k > 0.99 else sk.get_bone_pose_rotation(h[i]).slerp(g, k))

## PISTOLA A DOS MANOS: al centro, a la altura de los hombros y con los brazos casi estirados (ArmIK la ponía por fuera del hombro derecho). El arma va en la mano
## derecha tal como la resolvió la colisión, en cualquier animación; la izquierda la envuelve. Al tirar patea en las manos.
func _pistola(sk: Skeleton3D, inv: Transform3D) -> void:
	if shoulder_open > 0.001 and weapon_target_w > 0.001:
		_open_shoulders(sk, inv)
	var xr: Transform3D = toma.xr
	var a_mano := xr.affine_inverse()
	last_weapon_skel = sk.get_bone_global_pose(_b.RightHand) * a_mano
	if weapon_target_w > 0.001:
		if weapon_aim_dir.length_squared() > 0.1:
			weapon_target = MV.pistola_xf(sk.global_transform * (hombros[0] as Vector3), sk.global_transform * (hombros[1] as Vector3), weapon_aim_dir.normalized(), weapon_grip_local, retro)
		last_weapon_skel = last_weapon_skel.interpolate_with(inv * weapon_target, weapon_target_w)
		_solve_pole(sk, true, last_weapon_skel * xr, weapon_target_w)
		last_weapon_skel.origin = (sk.get_bone_global_pose(_b.RightHand) * a_mano).origin.lerp(last_weapon_skel.origin, 1.0 - weapon_target_w)      # si el brazo no llega, el arma se queda en la mano
	if weapon_node:
		weapon_node.transform = last_weapon_skel
	_dedos_a(sk, true, 0.0, 1.0)
	if left_grip_weight > 0.001:
		_solve_pole(sk, false, last_weapon_skel * (toma.xl as Transform3D), left_grip_weight)
		_dedos_a(sk, false, 0.0, left_grip_weight)

## Si la empuñadura queda más lejos que el brazo, el hombro se adelanta lo que falta (la clavícula gira hasta ESTIRA): como quien se estira para agarrarla.
const ESTIRA := 0.50
func _estirar(sk: Skeleton3D, der: bool, meta: Vector3, w: float) -> void:
	var c := sk.find_bone("mixamorig_%sShoulder" % ("Right" if der else "Left"))
	var hp := sk.get_bone_global_pose(_b.RightArm if der else _b.LeftArm).origin
	var co := sk.get_bone_global_pose(_b.RightForeArm if der else _b.LeftForeArm).origin
	var largo := (hp.distance_to(co) + co.distance_to(sk.get_bone_global_pose(_b.RightHand if der else _b.LeftHand).origin)) * 0.985
	if c < 0 or hp.distance_to(meta) <= largo:
		return
	var cg := sk.get_bone_global_pose(c)
	var brazo := hp - cg.origin
	var eje := brazo.cross(meta - hp)
	if eje.length() < 0.0001:
		return
	eje = eje.normalized()
	var ang := 0.0
	while ang < ESTIRA and (cg.origin + brazo.rotated(eje, ang)).distance_to(meta) > largo:
		ang += 0.04
	var b := Basis(eje, minf(ang, ESTIRA) * w) * cg.basis.orthonormalized()
	sk.set_bone_pose_rotation(c, (sk.get_bone_global_pose(sk.get_bone_parent(c)).basis.orthonormalized().inverse() * b).get_rotation_quaternion())

## Fusil con empuñadura delantera: el arma y la mano que dispara, como siempre; la de apoyo cierra la empuñadura (y se suelta para recargar o abrir una puerta).
func _con_manopla(sk: Skeleton3D, inv: Transform3D) -> void:
	var w := left_grip_weight
	var ov := left_override_weight if left_override_active else 0.0
	var activa := left_override_active
	left_grip_weight = 0.0
	left_override_active = false
	super._process_attached(sk, inv)
	left_grip_weight = w
	left_override_active = activa
	var wx := sk.global_transform * last_weapon_skel
	var f := _en_manopla(wx, false)
	var g := f
	if support_slide > 0.001:                                    # tirado, el brazo no llega adelante: vuelve a tomar el arma cerca del cargador
		g = _blend_frames(f, WeaponGrip.hand_frame(wx, weapon_support.lerp(weapon_grip_local, clampf(support_slide, 0.0, 0.8)), false, false, weapon_support_kind), smoothstep(0.0, 0.25, support_slide))
	if ov > 0.001:
		g = _blend_frames(g, left_override_frame, ov)
		w = maxf(w, ov)
	if w > 0.001:
		_estirar(sk, false, inv * (g.wrist as Vector3), w)
		_mano_a(sk, inv, false, g, w)
		_dedos_a(sk, false, (g.wrist as Vector3).distance_to(f.wrist), w)

func _process_attached(sk: Skeleton3D, inv: Transform3D) -> void:
	hombros = [sk.get_bone_global_pose(_b.RightArm).origin, sk.get_bone_global_pose(_b.LeftArm).origin]
	if puppet:
		_process_puppet(sk, inv)
		return
	if not _rifle_switch():
		if weapon_is_pistol and not weapon_extended and not toma.is_empty() and not right_override_active and not left_override_active:
			_pistola(sk, inv)
		elif not manopla.is_empty():
			_con_manopla(sk, inv)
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
	bb = bb * Basis(Vector3(0, 0, 1), PI * 0.25 * smoothstep(0.0, 1.0, absf(canteo)) * signf(canteo))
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
	var con_m := not manopla.is_empty()
	var r1 := _en_manopla(wx, true) if con_m else frame_of(wx, weapon_support, RIGHT_ON_HANDGUARD)
	var rf := _blend_frames(r0, r1, swap)
	rf.wrist = (rf.wrist as Vector3) + wup * 0.09 * cross
	var l0 := _en_manopla(wx, false) if con_m else WeaponGrip.hand_frame(wx, weapon_support, false, false, weapon_support_kind)
	var l1 := frame_of(wx, weapon_grip_local, LEFT_ON_GRIP)
	var lf := _blend_frames(l0, l1, swap)
	lf.wrist = (lf.wrist as Vector3) - wup * 0.07 * cross
	if right_override_active and right_override_weight > 0.001:
		rf = _blend_frames(rf, right_override_frame, right_override_weight)
	if left_override_active and left_override_weight > 0.001:
		lf = _blend_frames(lf, left_override_frame, left_override_weight)
	var w := weapon_target_w
	if con_m:
		_estirar(sk, swap > 0.5, inv * ((rf if swap > 0.5 else lf).wrist as Vector3), w * absf(swap * 2.0 - 1.0))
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
	if con_m:
		if swap > 0.5:
			_dedos_a(sk, true, (rf.wrist as Vector3).distance_to(r1.wrist), w)
		else:
			_dedos_a(sk, false, (lf.wrist as Vector3).distance_to(l0.wrist), w)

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
	var res := weapon_is_pistol and not toma.is_empty()
	var r0 := _en_arma(true) if res or puppet_r.is_empty() else {}
	var l0 := _en_arma(false) if res or puppet_l.is_empty() else {}
	var rf := puppet_r if not puppet_r.is_empty() else r0
	var lf := puppet_l if not puppet_l.is_empty() else l0
	if puppet_rw > 0.001:
		_mano_a(sk, inv, true, rf, puppet_rw)
		if res:
			_dedos_a(sk, true, (rf.wrist as Vector3).distance_to(r0.wrist), puppet_rw)
		elif not manopla.is_empty() and puppet_zurdo:
			_dedos_a(sk, true, (rf.wrist as Vector3).distance_to(_en_manopla(puppet_xf, true).wrist), puppet_rw)
	if puppet_lw > 0.001:
		_mano_a(sk, inv, false, lf, puppet_lw)
		if res:
			_dedos_a(sk, false, (lf.wrist as Vector3).distance_to(l0.wrist), puppet_lw)
		elif not manopla.is_empty() and not puppet_zurdo:
			_dedos_a(sk, false, (lf.wrist as Vector3).distance_to(_en_manopla(puppet_xf, false).wrist), puppet_lw)

## Marco de la mano agarrando el arma del títere.
func _en_arma(der: bool) -> Dictionary:
	if weapon_is_pistol and not toma.is_empty():
		var x: Transform3D = puppet_xf * (toma.xr if der else toma.xl)
		return {"wrist": x.origin, "finger": x.basis * (finger_local_r if der else finger_local_l), "palm": x.basis * (palm_local_r if der else palm_local_l)}
	if not der and not manopla.is_empty():
		return _en_manopla(puppet_xf, false)
	return WeaponGrip.hand_frame(puppet_xf, weapon_grip_local if der else weapon_support, der, weapon_is_pistol, weapon_support_kind)
