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

## POSTURA DE COMBATE (dueño 24/12: «va muy de costado, debería ir casi de frente con el arma»). Los clips de fusil de Mixamo son de tirador
## antiguo: cadera y pecho a 40–70° de la mira y el pie de atrás a 100° (medido con tests/postura.gd). Un operador con chaleco va CUADRADO:
## cadera ~15°, pecho ~20°, pies casi al frente. Acá, antes de todo lo demás y sin tocar los clips:
##  1. se mide el giro medio de la cadera, el pecho y cada pie en la animación que esté sonando (filtro lento: el vaivén del paso queda);
##  2. la cadera se endereza hacia la mira; caminando los pies siguen pisando donde pisa el clip (IK de piernas: no patinan) y quieto giran con
##     el cuerpo; cada pie abre lo normal; la cabeza conserva su mirada;
##  3. al INCLINARSE el peso pasa a una pierna: la cadera se corre unos cm hacia ese lado y baja, con los dos pies apoyados (antes doblaba
##     sólo la cintura y parecía que se caía).
var retro := 0.0                       ## m: patada del arma (c90_actor)
var cuadra := 0.0                      ## 0 = la animación tal cual … 1 = cuadrado (lo anima c90_actor)
var andando := 0.0                     ## 0 quieto … 1 caminando
var peso := 0.0                        ## −1 izquierda … +1 derecha: hacia qué pierna va el peso
var dt_pose := 0.0                     ## s acumulados desde la última pose (los suma c90_actor)
const CADERA := 0.26                   ## rad: giro de la cadera respecto de la mira con el fusil en el hombro derecho (izquierdo: −)
const PECHO := 0.33                    ## rad: ídem el pecho (hombro de tiro apenas atrás)
const LADEO := 0.03                    ## rad: cuánto se ladea el tronco hacia el hombro de tiro estando recto
const PIE_AFUERA := [0.05, 0.50]       ## rad: cuánto puede abrir cada pie hacia su lado (mínimo, máximo) respecto de la mira
const PESO_X := 0.10                   ## m que se corre la cadera al inclinarse del todo
const PESO_Y := 0.035                  ## m que baja
const PIERNA := [["RightUpLeg", "RightLeg", "RightFoot", "RightToeBase"], ["LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase"]]
const TRONCO := ["RightArm", "LeftArm", "Spine2", "Hips", "Neck", "Spine"]
var tronco := {}                       ## dónde quedó el tronco ya acomodado (espacio del esqueleto): lo usa c90_moves para las recargas
var _med := {}                         ## giros medios medidos (rad; + = hacia la izquierda, antihorario visto de arriba)
var _hu := {}                          ## huesos de las piernas
var giro_pecho := 0.0                  ## giro que recibió el pecho en este cuadro (la cabeza lo descuenta)

static func _rumbo(v: Vector3, f: Vector3, u: Vector3) -> float:
	v -= u * v.dot(u)
	return atan2(f.cross(v).dot(u), f.dot(v))

func _cuadrar(sk: Skeleton3D) -> void:
	giro_pecho = 0.0
	var dt := minf(dt_pose, 0.1)
	dt_pose = 0.0
	if cuadra < 0.001 and absf(peso) < 0.001:
		_med = {}
		return
	if _hu.is_empty():
		for l in PIERNA:
			for n in l:
				_hu[n] = sk.find_bone("mixamorig_" + n)
	var inv := sk.global_transform.affine_inverse().basis
	var u := (inv * body_up).normalized()
	var f := inv * body_fwd
	f = (f - u * f.dot(u)).normalized()
	var r := f.cross(u)
	var hip := sk.get_bone_global_pose(_b.Hips)
	var cuello := sk.get_bone_global_pose(_b.Neck).origin
	# --- piernas y pies como los trae el clip
	var pose := []
	var ahora := {}
	for i in 2:
		var l: Array = PIERNA[i]
		var t: Array[Transform3D] = [sk.get_bone_global_pose(_hu[l[0]]), sk.get_bone_global_pose(_hu[l[1]]), sk.get_bone_global_pose(_hu[l[2]])]
		var toe := sk.get_bone_global_pose(_hu[l[3]]).origin - t[2].origin
		pose.append(t)
		var plano := toe - u * toe.dot(u)
		ahora["pie%d" % i] = [_rumbo(toe, f, u), clampf(plano.length() / maxf(toe.length(), 1e-4), 0.0, 1.0)]
	ahora["cad"] = [_rumbo((pose[1][0].origin - pose[0][0].origin).cross(u), f, u), 1.0]
	ahora["pec"] = [_rumbo((sk.get_bone_global_pose(_b.LeftArm).origin - sk.get_bone_global_pose(_b.RightArm).origin).cross(u), f, u), 1.0]
	for k in ahora:
		var a: Array = ahora[k]
		var dif := wrapf(float(a[0]) - float(_med.get(k, a[0])), -PI, PI)
		var ritmo := 3.5 + 12.0 * smoothstep(0.35, 0.8, absf(dif))              # un vaivén del paso no pasa de ~20°; más que eso es otra animación
		_med[k] = a[0] if not _med.has(k) else wrapf(float(_med[k]) + dif * clampf(dt * ritmo * float(a[1]), 0.0, 1.0), -PI, PI)
	var lado := lerpf(-1.0, 1.0, smoothstep(0.0, 1.0, shoulder_l))              # hombro de tiro derecho: el cuerpo mira apenas a la derecha (−)
	var d_cad := clampf(wrapf(CADERA * lado * (1.0 if lado < 0.0 else 0.5) - float(_med.cad), -PI, PI), -1.3, 1.3) * cuadra
	# --- cadera: gira en el lugar y, al inclinarse, lleva el peso a una pierna
	var c0 := hip.origin
	hip.basis = Basis(f, peso * 0.07) * Basis(u, d_cad) * hip.basis
	hip.origin = c0 + r * (peso * PESO_X) - u * (absf(peso) * PESO_Y)
	sk.set_bone_global_pose(_b.Hips, hip)
	# --- piernas: cada pie donde corresponde
	for i in 2:
		var l: Array = PIERNA[i]
		var t: Array[Transform3D] = pose[i]
		var afuera := -1.0 if i == 0 else 1.0                                   # derecho: abre hacia la derecha (−)
		var med := float(_med["pie%d" % i])
		var d_pie := wrapf(afuera * clampf(afuera * med, PIE_AFUERA[0], PIE_AFUERA[1]) - med, -PI, PI) * cuadra
		var girado := c0 + Basis(u, d_cad) * (t[2].origin - c0)
		var meta := girado.lerp(t[2].origin, andando)
		_pierna(sk, l, t, meta, (d_cad + d_pie) * 0.5, d_pie, u)
	# --- tronco: los clips vienen ladeados ~10° hacia el hombro de tiro; se endereza (queda LADEO) para que inclinarse a un lado y al otro sea parejo
	var tr := Basis(u, d_cad) * (cuello - c0)
	var rol := atan2(tr.dot(r), tr.dot(u))
	_med["rol"] = rol if not _med.has("rol") else lerpf(float(_med.rol), rol, clampf(dt * 3.5, 0.0, 1.0))
	var d_rol := clampf(-LADEO * lado - float(_med.rol), -0.4, 0.4) * cuadra
	spine_roll += d_rol
	head_roll -= d_rol * 0.6
	# --- pecho: lo que falte después de girar la cadera
	giro_pecho = clampf(wrapf(PECHO * lado - float(_med.pec) - d_cad, -PI, PI), -0.7, 0.7) * cuadra
	spine_yaw += giro_pecho
	head_yaw -= giro_pecho + d_cad

## La CABEZA mira por la mira: de frente a donde se apunta y apoyada en la culata (se ladea hacia el hombro de tiro, igual en los dos lados),
## sin importar cómo la traiga el clip. La mitad la gira el cuello y el resto la cabeza.
const MEJILLA := 0.15                  ## rad que se ladea hacia la culata
var _cab_f := Vector3.ZERO             ## adelante y arriba de la cabeza en su propio hueso (medidos en la pose de reposo)
var _cab_u := Vector3.ZERO
func _mirar(sk: Skeleton3D) -> void:
	var w := cuadra * weapon_target_w
	if w < 0.01 or puppet or weapon_aim_dir.length_squared() < 0.1:
		return
	if _cab_f == Vector3.ZERO:
		var up0 := (sk.get_bone_global_rest(_b.Head).origin - sk.get_bone_global_rest(_b.Hips).origin).normalized()
		var fr := (sk.get_bone_global_rest(_b.LeftArm).origin - sk.get_bone_global_rest(_b.RightArm).origin).cross(up0).normalized()
		var hb := sk.get_bone_global_rest(_b.Head).basis.orthonormalized().inverse()
		_cab_f = (hb * fr).normalized()
		_cab_u = (hb * up0).normalized()
	var inv := sk.global_transform.affine_inverse().basis
	var d := (inv * weapon_aim_dir).normalized()
	var u := (inv * body_up).normalized()
	u = (u - d * u.dot(d)).normalized()
	var ladeo := lerpf(1.0, -1.0, smoothstep(0.0, 1.0, shoulder_l)) * MEJILLA + peso * 0.12
	u = Basis(d, ladeo) * u
	var quiero := Basis(d.cross(u), u, -d)
	for paso in [["Neck", 0.5], ["Head", 1.0]]:
		var h := sk.get_bone_global_pose(_b.Head).basis.orthonormalized()
		var hf := h * _cab_f
		var hu := h * _cab_u
		var hay := Basis(hf.cross(hu), hu, -hf)
		var q := (quiero * hay.inverse()).orthonormalized().get_rotation_quaternion()
		q = Quaternion.IDENTITY.slerp(q, float(paso[1]) * w)
		var g := sk.get_bone_global_pose(_b[paso[0]])
		g.basis = Basis(q) * g.basis
		sk.set_bone_global_pose(_b[paso[0]], g)

## Pierna de dos huesos: el pie va a `meta`, la rodilla gira `g_rod` (rad) respecto de como la trae el clip y el pie `g_pie`.
func _pierna(sk: Skeleton3D, l: Array, t: Array[Transform3D], meta: Vector3, g_rod: float, g_pie: float, u: Vector3) -> void:
	var a := sk.get_bone_global_pose(_hu[l[0]]).origin
	var q := Basis(u, g_rod)
	var b0 := a + q * (t[1].origin - t[0].origin)
	var c0 := b0 + q * (t[2].origin - t[1].origin)
	var l1 := a.distance_to(b0)
	var l2 := b0.distance_to(c0)
	var v := meta - a
	var d := clampf(v.length(), 0.05, (l1 + l2) * 0.998)
	var dir := v.normalized()
	var cs := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var pol := (b0 - a) - dir * (b0 - a).dot(dir)
	if pol.length_squared() < 1e-6:
		pol = (Basis(u, g_rod) * body_fwd)
		pol -= dir * pol.dot(dir)
	var rod := a + dir * (l1 * cs) + pol.normalized() * (l1 * sqrt(maxf(1.0 - cs * cs, 0.0)))
	var fin := a + dir * d
	var g := Transform3D(Basis(Quaternion((b0 - a).normalized(), (rod - a).normalized())) * q * t[0].basis, a)
	sk.set_bone_global_pose(_hu[l[0]], g)
	g = Transform3D(Basis(Quaternion((c0 - b0).normalized(), (fin - rod).normalized())) * q * t[1].basis, rod)
	sk.set_bone_global_pose(_hu[l[1]], g)
	g = Transform3D(Basis(u, g_pie) * t[2].basis, fin)
	sk.set_bone_global_pose(_hu[l[2]], g)

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or _b.is_empty():
		return
	var yaw0 := spine_yaw
	var cab0 := head_yaw
	var rol0 := spine_roll
	var cr0 := head_roll
	_cuadrar(sk)
	_brazos(sk)
	_mirar(sk)
	spine_yaw = yaw0
	head_yaw = cab0
	spine_roll = rol0
	head_roll = cr0

func _brazos(sk: Skeleton3D) -> void:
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
			# con la postura cuadrada el pecho ya viene girado hacia el hombro de tiro: el espejo sólo termina de acomodarlo
			twist_now = clampf(lerpf(-2.0 * th, 0.0, cuadra), -TWIST_MAX, TWIST_MAX) * k
			spine_yaw = _yaw_base + twist_now
			head_yaw = _head_base - twist_now
	if not perfil_r.is_empty() and use_attached_weapon and not grip_r.is_empty():
		grip_r = _perfil_tiro()
		grip_l = perfil_l if not perfil_l.is_empty() else GRIP_HANDGUARD_L
	super._process_modification()
	spine_yaw = _yaw_base
	head_yaw = _head_base
	spine_pitch = pitch_base

func _process_attached(sk: Skeleton3D, inv: Transform3D) -> void:
	if cuadra > 0.001:
		for n in TRONCO:
			tronco[n] = sk.get_bone_global_pose(_b[n]).origin
	else:
		tronco = {}
	if puppet:
		_process_puppet(sk, inv)
		return
	if not _rifle_switch():
		if weapon_is_pistol and not weapon_extended and cuadra > 0.01 and weapon_target_w > 0.001 and weapon_aim_dir.length_squared() > 0.1:
			_pistola_al_centro(sk, inv)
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

## Pistola con el cuerpo cuadrado: a dos manos, al CENTRO del pecho (isósceles). ArmIK la saca por fuera del hombro de tiro, pensado para el
## tirador de costado: de frente, el brazo de apoyo cruzaría el chaleco.
func _pistola_al_centro(sk: Skeleton3D, inv: Transform3D) -> void:
	var sr := sk.global_transform * sk.get_bone_global_pose(_b.RightArm).origin
	var sl := sk.global_transform * sk.get_bone_global_pose(_b.LeftArm).origin
	var d := weapon_aim_dir.normalized()
	var bb := Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.97 else Vector3(weapon_aim_facing, 0, 0))
	var centro := sr.lerp(sl, lerpf(-0.3, PISTOLA_X, cuadra)) + Vector3(0, lerpf(-0.15, 0.0, cuadra), 0)
	weapon_target = Transform3D(bb, centro + d * (lerpf(0.56, PISTOLA_Z, cuadra) - retro) - bb * weapon_grip_local)
	var ad := weapon_aim_dir
	weapon_aim_dir = Vector3.ZERO                      # con la mira en cero, ArmIK usa weapon_target tal cual
	super._process_attached(sk, inv)
	weapon_aim_dir = ad
const PISTOLA_X := 0.30                ## 0 = hombro de tiro … 1 = el otro
const PISTOLA_Z := 0.46                ## m delante de los hombros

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
