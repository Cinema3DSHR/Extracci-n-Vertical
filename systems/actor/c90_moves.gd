extends RefCounted
## MOVIMIENTOS PROCEDURALES DEL OPERADOR (sin clip de Mixamo: no existen en el respaldo o no sirven para un táctico).
## Cada función recibe el actor, el arma y el avance k (0..1) y devuelve una POSE: dónde va el arma (mundo) y dónde van las manos.
## c90_actor la aplica al IK en modo títere (c90_arm_ik.puppet). Todo se arma con marcos del CUERPO (hombros, pecho, cadera de este cuadro):
## así funciona igual de pie, agachado o caminando, y para cualquier arma (los marcadores grip/support/butt/muzzle de cada modelo).
## Referencias de técnica: docs/CQB_REGLAS.md (recarga de emergencia y táctica, transición de hombro, porte de arma, arrastre de heridos).
## Sin class_name (paquete de código).

const EQUIPO := preload("res://systems/actor/equipo.gd")
const AOP := preload("res://systems/actor/agarre_op.gd")
const P := "mixamorig_"

## Pose devuelta: {"xf": Transform3D arma (mundo), "r": marco mano derecha ({} = en la empuñadura), "rw": peso, "l": marco mano izquierda
## ({} = en el guardamanos), "lw": peso, "prop": "" | "mag" | "mag_p" | "shell" (lo que lleva la mano izquierda), "prop_xf": Transform3D}

# ------------------------------------------------------------------------------------------------ marcos del cuerpo

static func body(a) -> Dictionary:
	var sk: Skeleton3D = a.skel
	var gt := sk.global_transform
	var sr: Vector3 = gt * sk.get_bone_global_pose(sk.find_bone(P + "RightArm")).origin
	var sl: Vector3 = gt * sk.get_bone_global_pose(sk.find_bone(P + "LeftArm")).origin
	var chest: Vector3 = gt * sk.get_bone_global_pose(sk.find_bone(P + "Spine2")).origin
	var hips: Vector3 = gt * sk.get_bone_global_pose(sk.find_bone(P + "Hips")).origin
	var w: Firearm = a.weapon()
	if w != null and w.is_pistol and a.xik != null and (a.xik.hombros as Array).size() == 2:      # con pistola el pecho está girado de frente por el IK: los hombros de verdad
		sr = gt * (a.xik.hombros[0] as Vector3)
		sl = gt * (a.xik.hombros[1] as Vector3)
	var f: Vector3 = a.aim_world()
	var r := f.cross(Vector3.UP).normalized()
	return {"sr": sr, "sl": sl, "chest": chest, "hips": hips, "f": f, "r": r, "u": Vector3.UP}

## Como body(), pero con f/r/u del PECHO (huesos) en vez de la dirección de apuntado: para mover el arma hacia la espalda cuando el clip
## gira o inclina el torso (si se usara la mira, el camino quedaría metido en el cuerpo).
static func chest_body(a) -> Dictionary:
	var B := body(a)
	var sk: Skeleton3D = a.skel
	var gx := sk.global_transform
	var cu := (gx * sk.get_bone_global_pose(sk.find_bone(P + "Neck")).origin - gx * sk.get_bone_global_pose(sk.find_bone(P + "Spine")).origin).normalized()
	var cr := (B.sr as Vector3) - (B.sl as Vector3)
	cr = (cr - cu * cr.dot(cu)).normalized()
	B.u = cu
	B.r = cr
	B.f = cu.cross(cr).normalized()
	return B

static func smooth(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

## Envolvente: 0 → 1 entre [a0, a1], 1 → 0 entre [b0, b1].
static func env(k: float, a0: float, a1: float, b0: float, b1: float) -> float:
	return smooth((k - a0) / maxf(a1 - a0, 0.001)) * (1.0 - smooth((k - b0) / maxf(b1 - b0, 0.001)))

static func lerp_xf(x0: Transform3D, x1: Transform3D, t: float) -> Transform3D:
	return x0.interpolate_with(x1, clampf(t, 0.0, 1.0))

## Interpola el arma GIRANDO ALREDEDOR DE pivot (punto del arma, p. ej. la empuñadura que sostiene la mano): así la mano sigue un camino
## recto y el resto del arma rota alrededor de ella. Con lerp_xf el giro es alrededor del origen del modelo y la culata barre el pecho.
static func lerp_about(x0: Transform3D, x1: Transform3D, t: float, pivot: Vector3) -> Transform3D:
	t = clampf(t, 0.0, 1.0)
	var b := Basis(x0.basis.get_rotation_quaternion().slerp(x1.basis.get_rotation_quaternion(), t))
	var p := (x0 * pivot).lerp(x1 * pivot, t)
	return Transform3D(b, p - b * pivot)

## Arma apuntando (igual que la calcula ArmIK: culata en el frente del hombro derecho).
static func aim_xf(a, w: Firearm, B: Dictionary) -> Transform3D:
	var d: Vector3 = a.fire_dir()
	var bb := Basis.looking_at(d, Vector3.UP)
	var sr: Vector3 = B.sr
	var sl: Vector3 = B.sl
	if w.is_pistol:
		return pistola_xf(sr, sl, d, w.grip, 0.0)
	if w.extended:
		var c2 := sr.lerp(sl, -0.2) + Vector3(0, -0.13, 0)
		return Transform3D(bb, c2 + d * 0.46 - bb * w.grip)
	var pocket := sr + d * (0.17 if w.length < 0.72 else 0.13) + Vector3(0, -0.02, 0)
	return Transform3D(bb, pocket - bb * w.butt)

## Pistola a dos manos: al centro del pecho, a la altura de los hombros, brazos casi estirados. La usan el IK al apuntar y el principio y el final de la recarga.
static func pistola_xf(sr: Vector3, sl: Vector3, d: Vector3, grip: Vector3, retro: float) -> Transform3D:
	var bb := Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.97 else Vector3(1, 0, 0))
	return Transform3D(bb, sr.lerp(sl, 0.42) + Vector3(0, -0.02, 0) + d * (0.52 - retro) - bb * grip)

## Marco de mano libre: palma en p, dedos hacia fdir, palma mirando hacia pdir.
static func hand(p: Vector3, fdir: Vector3, pdir: Vector3) -> Dictionary:
	return WeaponGrip.free_frame(p, fdir, pdir)

## Interpola una lista de [k, marco] (marcos ya en el mundo) con transiciones suaves.
static func keys(list: Array, k: float) -> Dictionary:
	if k <= float(list[0][0]):
		return list[0][1]
	for i in range(1, list.size()):
		if k <= float(list[i][0]):
			var k0 := float(list[i - 1][0])
			var t := smooth((k - k0) / maxf(float(list[i][0]) - k0, 0.001))
			var a: Dictionary = list[i - 1][1]
			var b: Dictionary = list[i][1]
			return {"wrist": (a.wrist as Vector3).lerp(b.wrist, t), "finger": (a.finger as Vector3).slerp((b.finger as Vector3).normalized(), t),
				"palm": (a.palm as Vector3).slerp((b.palm as Vector3).normalized(), t)}
	return list[-1][1]

# ------------------------------------------------------------------------------------------------ puntos del arma (espacio del arma)

static func magwell(w: Firearm) -> Vector3:
	var g0: Vector3 = w.get_meta("grip0", w.grip)          # marcador original (el brocal se estimaba con ése)
	if w.is_pistol:
		return g0 + Vector3(0, -0.055, 0.012)
	if w.has_meta("mag_box"):                                # caja del cargador medida en la malla (tools/agarre): el borde de arriba
		var b: Dictionary = w.get_meta("mag_box")
		return Vector3(0.0, float(b.get("top", b.c[1])), float(b.c[2]))
	return g0.lerp(w.support, 0.28)

## Largo del cargador (m): de la caja medida o, si no hay, el típico.
static func largo_cargador(w: Firearm) -> float:
	if w.has_meta("mag_box") and not w.is_pistol:
		var b: Dictionary = w.get_meta("mag_box")
		return clampf(float(b.h[1]) * 2.0, 0.06, 0.3)
	return 0.11 if w.is_pistol else 0.17

static func port(w: Firearm) -> Vector3:
	return (w.get_meta("grip0", w.grip) as Vector3).lerp(w.support, 0.22) + Vector3(0, -0.035, 0)

static func wclass(w: Firearm) -> String:
	return str(w.stats.get("class", "pistol" if w.is_pistol else "rifle"))

## TIRADOR ZURDO: la misma pose vista en el espejo del cuerpo (plano vertical que pasa por el operador y su línea de tiro). La izquierda hace lo que hacía la
## derecha y al revés; el arma NO se espeja (se refleja su lugar y su canteo).
static func zurda(a, w: Firearm, p: Dictionary) -> Dictionary:
	var n: Vector3 = (a.aim_world() as Vector3).cross(Vector3.UP).normalized()
	var o: Vector3 = a.model.global_position
	var x0: Transform3D = p.xf
	var res := p.duplicate()
	res.xf = Transform3D(Basis(-_refl(x0.basis.x, n), _refl(x0.basis.y, n), _refl(x0.basis.z, n)), o + _refl(x0.origin - o, n))
	var rf: Dictionary = p.get("r", {})
	var lf: Dictionary = p.get("l", {})
	if rf.is_empty():
		rf = WeaponGrip.hand_frame(x0, w.grip, true, false)
	if lf.is_empty():
		lf = WeaponGrip.hand_frame(x0, w.support, false, false, w.support_kind)
	res.l = _mano_refl(rf, o, n)
	res.r = _mano_refl(lf, o, n)
	res.lw = p.get("rw", 1.0)
	res.rw = p.get("lw", 1.0)
	res.zurdo = true
	return res

static func _refl(v: Vector3, n: Vector3) -> Vector3:
	return v - n * (2.0 * v.dot(n))

static func _mano_refl(f: Dictionary, o: Vector3, n: Vector3) -> Dictionary:
	return {"wrist": o + _refl((f.wrist as Vector3) - o, n), "finger": _refl(f.finger, n), "palm": _refl(f.palm, n)}

# ------------------------------------------------------------------------------------------------ RECARGA

## Posición de trabajo de la recarga: el arma se trae cerca del cuerpo, cañón un poco abajo, canteada para que el brocal mire a la mano izquierda.
static func reload_work_xf(a, w: Firearm, B: Dictionary) -> Transform3D:
	# 1.ª persona: el «espacio de trabajo» es delante de la cámara, un poco abajo y girado (el brocal hacia la mano de apoyo): se ve el
	# cambio de cargador entero sin que el arma tape la vista ni se meta en la cara.
	if a.get("_vm_on") and a.get("_vm_cam") != null:
		var g0: Vector3 = w.get_meta("grip0", w.grip)
		var vb := Basis.from_euler(Vector3(deg_to_rad(10.0), deg_to_rad(14.0), deg_to_rad(-32.0)))
		var at := Vector3(0.10, -0.25, -0.36) if not w.is_pistol else Vector3(0.06, -0.20, -0.34)
		return (a._vm_cam as Camera3D).global_transform * Transform3D(vb, at - vb * g0)
	var f: Vector3 = B.f
	var u: Vector3 = B.u
	var r: Vector3 = B.r
	var cls := wclass(w)
	if w.is_pistol or w.extended:
		var d := (f * cos(deg_to_rad(30.0)) + u * sin(deg_to_rad(30.0))).rotated(Vector3.UP, deg_to_rad(6.0))
		var bb := Basis.looking_at(d, Vector3.UP) * Basis(Vector3(0, 0, 1), deg_to_rad(-15.0))
		# la pistola, delante de la cara y no en la panza: se ve el cargador sin dejar de mirar al frente
		var gp: Vector3 = (B.sr as Vector3).lerp(B.sl, 0.35) + (f * 0.34 - u * 0.09 if w.is_pistol else f * 0.30 - u * 0.22)
		return Transform3D(bb, gp - bb * w.grip)
	# fusil/subfusil: al «espacio de trabajo» (delante del pecho, boca un poco abajo, brocal girado hacia la mano de apoyo).
	# Escopeta: la ventana de carga hacia arriba-izquierda. Cerrojo/DMR: la culata sigue en el hombro y el ojo cerca de la mira.
	var down := 22.0
	var roll := -28.0
	if cls == "shotgun":
		down = 15.0
		roll = -70.0
	elif cls == "sniper" or cls == "dmr":
		down = 8.0
		roll = -18.0
	var d2 := (f * cos(deg_to_rad(down)) - u * sin(deg_to_rad(down))).rotated(Vector3.UP, deg_to_rad(12.0))
	var bb2 := Basis.looking_at(d2, Vector3.UP) * Basis(Vector3(0, 0, 1), deg_to_rad(roll))
	var pocket: Vector3 = B.sr + d2 * 0.06 - u * 0.09 - r * 0.05
	return Transform3D(bb2, pocket - bb2 * w.butt)

## Pose de recarga en el avance k. tactical = quedaban balas (se guarda el cargador en vez de tirarlo). shells = cartuchos a meter (escopeta).
## empty = estaba vacía (retén del cerrojo / corredera / bombeo al final).
static func reload_pose(a, w: Firearm, k: float, tactical: bool, empty: bool, shells: int) -> Dictionary:
	var B := body(a)
	var f: Vector3 = B.f
	var u: Vector3 = B.u
	var r: Vector3 = B.r
	var ax := aim_xf(a, w, B)
	var wx := reload_work_xf(a, w, B)
	var e := env(k, 0.0, 0.12, 0.86, 1.0)
	var xf := lerp_about(ax, wx, e, w.grip)
	var wb := xf.basis.orthonormalized()
	var wup := wb.y
	var wfw := -wb.z
	var sup := AOP.marco(xf, w, false)
	var cls := wclass(w)
	var res := {"xf": xf, "r": {}, "rw": 1.0, "l": {}, "lw": 1.0, "prop": "", "drop": -1.0, "mag_out": false}
	if cls == "shotgun":
		var src: Vector3 = (B.hips as Vector3) - r * 0.15 + f * 0.10 + u * 0.02          # porta-cartuchos del cinturón, lado izquierdo
		var pt := xf * port(w)
		var at_src := hand(src, f, -u)
		var at_port := hand(pt - wup * 0.03, wfw, wup)
		var n := maxi(shells, 1)
		var list := [[0.0, sup], [0.1, at_src]]
		for i in n:
			var k0 := 0.1 + 0.7 * float(i) / n
			var k1 := 0.1 + 0.7 * float(i + 1) / n
			list.append([lerpf(k0, k1, 0.5), at_port])
			list.append([k1, at_src if i < n - 1 else at_port])
		list.append([0.86, sup])
		if empty:                                                                   # bombeo
			var back := sup.duplicate()
			back.wrist = (sup.wrist as Vector3) - wfw * 0.09
			list.append([0.92, back])
			list.append([0.97, sup])
		res.l = keys(list, k)
		var cyc := fposmod((k - 0.1) / 0.7 * n, 1.0)
		if k > 0.1 and k < 0.8 and cyc < 0.5:
			res.prop = "shell"
		return res
	var mw := xf * magwell(w)
	var pouch: Vector3
	var mag_len := largo_cargador(w)
	if w.is_pistol:
		pouch = (B.hips as Vector3) - r * 0.13 + f * 0.12 + u * 0.10          # portacargador del cinturón (izquierda adelante)
	else:
		pouch = (B.chest as Vector3) + f * 0.20 - r * 0.07 - u * 0.12         # portacargador del chaleco
	var dump: Vector3 = (B.hips as Vector3) - r * 0.20 + f * 0.04 + u * 0.02     # bolsillo de descarte (cadera izquierda)
	var at_pouch := hand(pouch, -u, f)
	var eje := (wup + wfw * 0.27).normalized() if w.is_pistol else wup           # el de la pistola entra por la empuñadura, que está inclinada
	var under := hand(mw - eje * (mag_len + 0.02), wfw, eje)
	var seated := hand(mw - eje * (mag_len - 0.03), wfw, eje)
	var list2: Array
	if tactical:
		list2 = [[0.0, sup], [0.14, at_pouch], [0.32, under], [0.40, seated], [0.48, under], [0.60, hand(dump, -u, f)], [0.74, sup]]
		if k > 0.14 and k < 0.38:
			res.prop = "mag_p" if w.is_pistol else "mag"
		elif k >= 0.40 and k < 0.6:
			res.prop = "mag_p" if w.is_pistol else "mag"
		res.mag_out = k >= 0.33 and k < 0.40             # cambio táctico: saca el viejo y mete el nuevo en el mismo movimiento
	else:
		list2 = [[0.0, sup], [0.22, at_pouch], [0.44, under], [0.54, seated]]
		if k > 0.22 and k < 0.52:
			res.prop = "mag_p" if w.is_pistol else "mag"
		res.drop = 0.06
		res.mag_out = k >= 0.06 and k < 0.52             # de emergencia: el vacío cae y el arma queda sin cargador hasta meter el nuevo
		if empty:
			if w.is_pistol:
				var rear := xf * (w.grip + Vector3(0, 0.09, 0.03))                  # corredera: la izquierda la toma por arriba y tira
				list2.append([0.64, hand(rear + wup * 0.03, r, -wup)])
				list2.append([0.72, hand(rear + wup * 0.03 + wfw * -0.06, r, -wup)])
			else:
				var catch_p := xf * (w.grip.lerp(w.support, 0.12) + Vector3(-0.035, 0.035, 0))   # retén del cerrojo (lado izquierdo)
				list2.append([0.64, hand(catch_p - wb.x * 0.04, wfw, wb.x)])
				list2.append([0.68, hand(catch_p - wb.x * 0.02, wfw, wb.x)])
		list2.append([0.82, sup])
	res.l = keys(list2, k)
	# tirador de cerrojo: la derecha hace el ciclo al final
	if cls == "sniper" and empty:
		res.r = bolt_frame(w, xf, smooth((k - 0.82) / 0.13))
		res.rw = 1.0
	return res

## Ciclo de cerrojo (mano derecha): arriba, atrás, adelante, abajo. c = 0..1.
static func bolt_frame(w: Firearm, xf: Transform3D, c: float) -> Dictionary:
	var g := WeaponGrip.hand_frame(xf, w.grip, true, false)
	if c <= 0.0 or c >= 1.0:
		return g
	var wb := xf.basis.orthonormalized()
	var handle := xf * (w.grip + Vector3(0.05, 0.05, -0.05))
	var path := [[0.0, g], [0.2, hand(handle, -wb.x * 0.3 - wb.z, -wb.x)], [0.4, hand(handle + wb.y * 0.03, -wb.x * 0.3 - wb.z, -wb.x)],
		[0.6, hand(handle + wb.y * 0.03 + wb.z * 0.08, -wb.x * 0.3 - wb.z, -wb.x)], [0.8, hand(handle, -wb.x * 0.3 - wb.z, -wb.x)], [1.0, g]]
	return keys(path, c)

## Bombeo de escopeta (mano izquierda) en el avance c 0..1.
static func pump_frame(w: Firearm, xf: Transform3D, c: float) -> Dictionary:
	var sup := WeaponGrip.hand_frame(xf, w.support, false, false, w.support_kind)
	var back := sup.duplicate()
	back.wrist = (sup.wrist as Vector3) + xf.basis.orthonormalized().z * 0.09
	return keys([[0.0, sup], [0.45, back], [1.0, sup]], c)

# ------------------------------------------------------------------------------------------------ SACAR / GUARDAR

const FUNDA := Vector3(0.140, 0.066, 0.006)    ## pistola guardada, desde la cadera derecha (m): hacia afuera, la empuñadura hacia abajo y el cañón hacia adelante (adentro de assets/equipo/funda_1)
## Dónde queda el arma guardada: fusil cruzado en la espalda (boca arriba, de plano), pistola en la funda del muslo derecho.
static func stowed_xf(a, w: Firearm, B: Dictionary) -> Transform3D:
	var r: Vector3 = B.r
	var fwd := Vector3.UP.cross(r).normalized()
	if w.is_pistol:
		# por los huesos de la cadera y el muslo (no por la mira): con el cuerpo de costado la pistola quedaba colgada delante de la pierna
		var sq: Skeleton3D = a.skel
		var gq := sq.global_transform
		var md: Vector3 = gq * sq.get_bone_global_pose(sq.find_bone(P + "RightUpLeg")).origin
		var mi: Vector3 = gq * sq.get_bone_global_pose(sq.find_bone(P + "LeftUpLeg")).origin
		var ro: Vector3 = gq * sq.get_bone_global_pose(sq.find_bone(P + "RightLeg")).origin
		var ab := (ro - md).normalized()
		var fu := (md - mi) - ab * (md - mi).dot(ab)
		fu = fu.normalized()
		var ad := fu.cross(ab).normalized() * (1.0 if fu.cross(ab).dot(Vector3.UP.cross(md - mi)) >= 0.0 else -1.0)
		var bp := Basis.looking_at(ab, ad)
		var gr: Vector3 = bp * w.grip
		return Transform3D(bp, md + fu * (FUNDA.x * float(a.get_meta("funda", 1.0)) - gr.dot(fu)) + ab * (FUNDA.y - gr.dot(ab)) + ad * (FUNDA.z - (bp * w.muzzle).dot(ad)))
	# en el marco del PECHO (no del mundo): agachado o inclinado, el fusil sigue la espalda y no se clava en la cintura
	var sk: Skeleton3D = a.skel
	var gx := sk.global_transform
	var sp: Vector3 = gx * sk.get_bone_global_pose(sk.find_bone(P + "Spine2")).origin
	var cu := (gx * sk.get_bone_global_pose(sk.find_bone(P + "Neck")).origin - gx * sk.get_bone_global_pose(sk.find_bone(P + "Spine")).origin).normalized()
	var cr := (B.sr as Vector3) - (B.sl as Vector3)
	cr = (cr - cu * cr.dot(cu)).normalized()
	var cf := cu.cross(cr).normalized()
	var mid := (w.muzzle + w.butt) * 0.5
	var lado := -1.0 if a.weapons.get("back") == w else 1.0      # la segunda arma larga va del otro lado
	if a.has_meta("mochila_w") and a.skel.has_node("Equipo_pack"):
		return EQUIPO.al_costado(a, w, lado)
	var dir := (cu * 0.93 + cr * 0.34 * lado).normalized()   # más vertical (~20°): la culata ya no asoma junto al brazo izquierdo con la pistola en la mano
	var b := Basis.looking_at(dir, cf.cross(dir).normalized())
	var center := sp - cf * 0.19 - cu * 0.06   # el fusil va pegado a la espalda (sin mochila puesta)
	return Transform3D(b, center - b * mid)

## Fusil colgado de la correa sobre el pecho (cañón abajo, cruzado): manos libres para otra tarea.
static func slung_xf(a, w: Firearm, B: Dictionary) -> Transform3D:
	var f: Vector3 = B.f
	var r: Vector3 = B.r
	var u: Vector3 = B.u
	if w.is_pistol:
		return stowed_xf(a, w, B)
	var d := (-r * 0.5 - u * 0.86).normalized()
	var b := Basis.looking_at(d, f)
	var gp: Vector3 = (B.chest as Vector3) + f * 0.24 + r * 0.10 - u * 0.12
	return Transform3D(b, gp - b * w.grip)

## Guardar (k 0 → 1) o sacar (pasar k de 1 → 0): fusil = apuntando → vertical frente al hombro → por encima del hombro → espalda.
## pistola = apuntando → abajo frente a la cadera → funda. rw = peso de la mano derecha (suelta el arma al final).
static func stow_pose(a, w: Firearm, k: float) -> Dictionary:
	var ax := aim_xf(a, w, body(a))
	var B := chest_body(a)                     # el camino hacia la espalda sigue al PECHO (el clip puede girar o inclinar el torso)
	var f: Vector3 = B.f
	var r: Vector3 = B.r
	var u: Vector3 = B.u
	var sx := stowed_xf(a, w, B)
	var res := {"r": {}, "rw": 1.0, "l": {}, "lw": 0.0}
	if w.is_pistol:
		var bl := Basis.looking_at((f * 0.5 - u * 0.86).normalized(), f.cross(r).normalized() * -1.0)
		var lowx := Transform3D(bl, (B.hips as Vector3) + r * 0.2 + f * 0.18 + u * 0.12 - bl * w.grip)
		if k < 0.5:
			res.xf = lerp_about(ax, lowx, smooth(k / 0.5), w.grip)
		else:
			res.xf = lerp_about(lowx, sx, smooth((k - 0.5) / 0.5), w.grip)
		res.lw = 1.0 - smooth(k / 0.3)
		res.rw = 1.0 - smooth((k - 0.85) / 0.15)
		return res
	if f.dot(Vector3.DOWN) > 0.55:
		# TENDIDO (el pecho mira al piso): no hay «arriba del hombro» libre. El fusil avanza hacia la cabeza hasta que la culata deja el
		# hombro, se levanta por encima de la espalda (lejos del piso) y baja a su lugar en la espalda
		var off_p := Transform3D(ax.basis, ax.origin + u * 0.22 - f * 0.04)
		var bl := Basis.looking_at(u, -f)
		var lift := Transform3D(bl, (B.sr as Vector3) + u * 0.12 - f * 0.24 + r * 0.02 - bl * w.grip)
		if k < 0.25:
			res.xf = lerp_xf(ax, off_p, smooth(k / 0.25))
		elif k < 0.6:
			res.xf = lerp_about(off_p, lift, smooth((k - 0.25) / 0.35), w.grip)
		else:
			res.xf = lerp_about(lift, sx, smooth((k - 0.6) / 0.4), w.grip)
		res.lw = 1.0 - smooth(k / 0.3)
		res.rw = 1.0 - smooth((k - 0.8) / 0.2)
		return res
	# camino (auditado con tests/anim_audit.gd): la boca nunca se inclina hacia la cabeza y la empuñadura pasa POR FUERA del hombro derecho
	var bp := Basis.looking_at((u * 0.95 + f * 0.18 + r * 0.12).normalized(), f)                   # frente al hombro, boca arriba
	var port := Transform3D(bp, (B.sr as Vector3) + f * 0.30 + r * 0.06 - u * 0.22 - bp * w.grip)
	var bh := Basis.looking_at((u * 0.9 - f * 0.1 + r * 0.3).normalized(), f)                      # vertical, al costado del hombro
	var high := Transform3D(bh, (B.sr as Vector3) + f * 0.12 + r * 0.18 - u * 0.05 - bh * w.grip)
	var bo := Basis.looking_at((u * 0.75 - f * 0.45 + r * 0.2).normalized(), -f)                   # por encima del hombro, hacia atrás
	var over := Transform3D(bo, (B.sr as Vector3) + u * 0.05 - f * 0.05 + r * 0.16 - bo * w.grip)
	var g := w.grip
	# primero la culata SALE del hombro hacia adelante (si girara pegada al hombro se metería en el pecho), después sube a vertical
	var off := Transform3D(ax.basis, ax.origin + f * 0.16 - u * 0.04)
	if k < 0.12:
		res.xf = lerp_xf(ax, off, smooth(k / 0.12))
	elif k < 0.35:
		res.xf = lerp_about(off, port, smooth((k - 0.12) / 0.23), g)
	elif k < 0.55:
		res.xf = lerp_about(port, high, smooth((k - 0.35) / 0.2), g)
	elif k < 0.75:
		res.xf = lerp_about(high, over, smooth((k - 0.55) / 0.2), g)
	else:
		res.xf = lerp_about(over, sx, smooth((k - 0.75) / 0.25), g)
	res.lw = 1.0 - smooth(k / 0.35)
	res.rw = 1.0 - smooth((k - 0.78) / 0.22)
	return res

# ------------------------------------------------------------------------------------------------ GOLPES CON EL ARMA

## Culatazo horizontal (fusil) o golpe con la pistola, procedural (el cuerpo lo pone el clip; las manos no sueltan el arma).
## Fusil: la culata sale del hombro, la mano izquierda queda adelante como pivote y la culata barre POR DELANTE del hombro derecho hasta la
## altura de la cabeza del rival (k ≈ 0,45); el cañón termina atrás a la izquierda. Nunca cruza el pecho. Vuelve a apuntar al final.
## Pistola: sube junto a la oreja derecha (boca atrás) y baja golpeando hacia adelante con la base de la empuñadura.
static func weapon_strike_pose(a, w: Firearm, k: float) -> Dictionary:
	var B := body(a)
	var f: Vector3 = B.f
	var r: Vector3 = B.r
	var u: Vector3 = B.u
	var ax := aim_xf(a, w, B)
	if w.is_pistol:
		var bu := Basis.looking_at((-f * 0.3 + u * 0.95).normalized(), -f)          # en alto, boca hacia arriba y atrás
		var up_x := Transform3D(bu, (B.sr as Vector3) + u * 0.12 + f * 0.05 + r * 0.06 - bu * w.grip)
		var bs := Basis.looking_at((f * 0.55 - u * 0.8).normalized(), f)            # golpe: boca abajo, empuñadura adelante
		var hit_x := Transform3D(bs, (B.chest as Vector3) + f * 0.5 + u * 0.22 - bs * w.grip)
		var xp: Transform3D
		if k < 0.3:
			xp = lerp_about(ax, up_x, smooth(k / 0.3), w.grip)
		elif k < 0.45:
			xp = lerp_about(up_x, hit_x, smooth((k - 0.3) / 0.15), w.grip)
		elif k < 0.6:
			xp = hit_x
		else:
			xp = lerp_about(hit_x, ax, smooth((k - 0.6) / 0.4), w.grip)
		return {"xf": xp, "r": {}, "rw": 1.0, "l": {}, "lw": 1.0 - env(k, 0.0, 0.15, 0.75, 0.95)}
	var off := Transform3D(ax.basis, ax.origin + f * 0.14 - u * 0.03)
	# golpe: la mano derecha (empuñadura) empuja la culata hacia adelante, delante del hombro derecho; la izquierda TIRA del cañón hacia
	# atrás, frente al pecho izquierdo. Las dos manos quedan a ≤ 0,5 m del hombro (alcanzables): el arma no se separa del cuerpo
	var d_s := (-f * 0.6 - r * 0.8).normalized()                                       # cañón hacia atrás a la izquierda, horizontal
	var b_s := Basis.looking_at(d_s, u)
	var grip_s: Vector3 = (B.sr as Vector3) + f * 0.5 - r * 0.1 + u * 0.04          # la izquierda queda ~0,3 m delante del hombro izq.
	var strike := Transform3D(b_s, grip_s - b_s * w.grip)
	var xf: Transform3D
	if k < 0.15:
		xf = lerp_xf(ax, off, smooth(k / 0.15))
	elif k < 0.45:
		xf = lerp_about(off, strike, smooth((k - 0.15) / 0.3), w.grip)
	elif k < 0.58:
		xf = strike
	else:
		xf = lerp_about(strike, ax, smooth((k - 0.58) / 0.42), w.grip)
	return {"xf": xf, "r": {}, "rw": 1.0, "l": {}, "lw": 1.0}

# ------------------------------------------------------------------------------------------------ PUERTAS

## Abrir con la mano: la izquierda deja el guardamanos, toma el picaporte (handle, mundo) y empuja; la derecha sostiene el fusil apuntando.
static func door_hand_pose(a, w: Firearm, k: float, handle: Vector3, push_dir: Vector3) -> Dictionary:
	var B := body(a)
	var xf := aim_xf(a, w, B)
	if not w.is_pistol:
		xf = Transform3D(xf.basis, xf.origin - (B.u as Vector3) * 0.03 * env(k, 0.0, 0.2, 0.8, 1.0))
	var sup := AOP.marco(xf, w, false)
	var grab := hand(handle, push_dir, -(B.r as Vector3))
	var pushed := hand(handle + push_dir * 0.35, push_dir, -(B.r as Vector3))
	return {"xf": xf, "r": {}, "rw": 1.0, "l": keys([[0.0, sup], [0.3, grab], [0.6, pushed], [1.0, sup]], k), "lw": 1.0}

# ------------------------------------------------------------------------------------------------ MOCHILA

## Mochila (procedural): rodilla a tierra, fusil al pecho; k 0..0.25 se la saca por el hombro derecho y la apoya adelante; 0.25..0.75
## revisa (manos adentro); 0.75..1 se la vuelve a colgar. Devuelve también dónde está la mochila (pack_xf, mundo).
static func backpack_pose(a, w: Firearm, k: float) -> Dictionary:
	var B := body(a)
	var f: Vector3 = B.f
	var r: Vector3 = B.r
	var u: Vector3 = B.u
	var sk: Skeleton3D = a.skel
	var sp := sk.global_transform * sk.get_bone_global_pose(sk.find_bone(P + "Spine2"))
	var on_back := Transform3D(Basis.looking_at(-f, u), sp.origin - f * 0.24 + Vector3.DOWN * 0.1)
	var side := Transform3D(Basis.looking_at(r, u), (B.sr as Vector3) + r * 0.25 - u * 0.25)
	var ground := Transform3D(Basis.looking_at(-f, u), Vector3((B.hips as Vector3).x, 0.0, (B.hips as Vector3).z) + f * 0.4 + u * 0.23)
	var px: Transform3D
	if k < 0.12:
		px = lerp_xf(on_back, side, smooth(k / 0.12))
	elif k < 0.25:
		px = lerp_xf(side, ground, smooth((k - 0.12) / 0.13))
	elif k < 0.75:
		px = ground
	elif k < 0.88:
		px = lerp_xf(ground, side, smooth((k - 0.75) / 0.13))
	else:
		px = lerp_xf(side, on_back, smooth((k - 0.88) / 0.12))
	var top := px.origin + u * 0.22
	var strap_r := hand(px.origin + px.basis.y * 0.2 + px.basis.x * 0.12, u, -r)
	var strap_l := hand(px.origin + px.basis.y * 0.2 - px.basis.x * 0.12, u, r)
	# con la mochila puesta las manos no van atrás (no llegan): toman las hombreras por DELANTE del hombro (pulgar bajo la correa) y
	# la sacan / la vuelven a poner por el hombro derecho.
	var on_w := 0.0
	if k < 0.12:
		on_w = 1.0 - smooth(k / 0.12)
	elif k > 0.88:
		on_w = smooth((k - 0.88) / 0.12)
	if on_w > 0.0:
		strap_r = keys([[0.0, strap_r], [1.0, hand((B.sr as Vector3) + f * 0.17 - u * 0.08 + r * 0.06, u, -f)]], on_w)
		strap_l = keys([[0.0, strap_l], [1.0, hand((B.sl as Vector3) + f * 0.17 - u * 0.08 - r * 0.06, u, -f)]], on_w)
	var dig := sin(k * 40.0) * 0.04
	var inside_r := hand(top - u * 0.08 + r * 0.06 + f * dig, -u, f)
	var inside_l := hand(top - u * 0.06 - r * 0.07 - f * dig, -u, f)
	var holding := k < 0.25 or k > 0.75
	var res := {"pack_xf": px, "xf": slung_xf(a, w, B) if w else Transform3D(), "r": strap_r if holding else inside_r,
		"l": strap_l if holding else inside_l, "rw": 1.0, "lw": 1.0, "bend": -0.4 * env(k, 0.15, 0.28, 0.72, 0.85)}
	var fade := env(k, 0.0, 0.06, 0.94, 1.0)
	res.rw = fade
	# la izquierda sólo ayuda con la mochila adelante, en el piso: mientras pasa por el costado DERECHO cruzaría el pecho (auditado)
	res.lw = env(k, 0.18, 0.26, 0.74, 0.82)
	return res
