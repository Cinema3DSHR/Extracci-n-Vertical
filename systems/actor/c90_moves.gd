extends RefCounted
## MOVIMIENTOS PROCEDURALES DEL OPERADOR (sin clip de Mixamo: no existen en el respaldo o no sirven para un táctico).
## Cada función recibe el actor, el arma y el avance k (0..1) y devuelve una POSE: dónde va el arma (mundo) y dónde van las manos.
## c90_actor la aplica al IK en modo títere (c90_arm_ik.puppet). Todo se arma con marcos del CUERPO (hombros, pecho, cadera de este cuadro):
## así funciona igual de pie, agachado o caminando, y para cualquier arma (los marcadores grip/support/butt/muzzle de cada modelo).
## Referencias de técnica: docs/CQB_REGLAS.md (recarga de emergencia y táctica, transición de hombro, porte de arma, arrastre de heridos).
## Sin class_name (paquete de código).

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
	var f: Vector3 = a.aim_world()
	var r := f.cross(Vector3.UP).normalized()
	return {"sr": sr, "sl": sl, "chest": chest, "hips": hips, "f": f, "r": r, "u": Vector3.UP}

static func smooth(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

## Envolvente: 0 → 1 entre [a0, a1], 1 → 0 entre [b0, b1].
static func env(k: float, a0: float, a1: float, b0: float, b1: float) -> float:
	return smooth((k - a0) / maxf(a1 - a0, 0.001)) * (1.0 - smooth((k - b0) / maxf(b1 - b0, 0.001)))

static func lerp_xf(x0: Transform3D, x1: Transform3D, t: float) -> Transform3D:
	return x0.interpolate_with(x1, clampf(t, 0.0, 1.0))

## Arma apuntando (igual que la calcula ArmIK: culata en el frente del hombro derecho).
static func aim_xf(a, w: Firearm, B: Dictionary) -> Transform3D:
	var d: Vector3 = a.fire_dir()
	var bb := Basis.looking_at(d, Vector3.UP)
	var sr: Vector3 = B.sr
	var sl: Vector3 = B.sl
	if w.is_pistol:
		var c := sr.lerp(sl, -0.3) + Vector3(0, -0.15, 0)
		return Transform3D(bb, c + d * 0.56 - bb * w.grip)
	if w.extended:
		var c2 := sr.lerp(sl, -0.2) + Vector3(0, -0.13, 0)
		return Transform3D(bb, c2 + d * 0.46 - bb * w.grip)
	var pocket := sr + d * (0.17 if w.length < 0.72 else 0.13) + Vector3(0, -0.02, 0)
	return Transform3D(bb, pocket - bb * w.butt)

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
	if w.is_pistol:
		return w.grip + Vector3(0, -0.055, 0.012)
	return w.grip.lerp(w.support, 0.28)

static func port(w: Firearm) -> Vector3:
	return w.grip.lerp(w.support, 0.22) + Vector3(0, -0.035, 0)

static func wclass(w: Firearm) -> String:
	return str(w.stats.get("class", "pistol" if w.is_pistol else "rifle"))

# ------------------------------------------------------------------------------------------------ RECARGA

## Posición de trabajo de la recarga: el arma se trae cerca del cuerpo, cañón un poco abajo, canteada para que el brocal mire a la mano izquierda.
static func reload_work_xf(a, w: Firearm, B: Dictionary) -> Transform3D:
	var f: Vector3 = B.f
	var u: Vector3 = B.u
	var r: Vector3 = B.r
	var cls := wclass(w)
	if w.is_pistol or w.extended:
		var d := (f * cos(deg_to_rad(30.0)) + u * sin(deg_to_rad(30.0))).rotated(Vector3.UP, deg_to_rad(6.0))
		var bb := Basis.looking_at(d, Vector3.UP) * Basis(Vector3(0, 0, 1), deg_to_rad(-15.0))
		var gp: Vector3 = (B.sr as Vector3).lerp(B.sl, 0.35) + f * 0.30 - u * 0.22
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
	var xf := lerp_xf(ax, wx, e)
	var wb := xf.basis.orthonormalized()
	var wup := wb.y
	var wfw := -wb.z
	var sup := WeaponGrip.hand_frame(xf, w.support, false, w.is_pistol, w.support_kind)
	var cls := wclass(w)
	var res := {"xf": xf, "r": {}, "rw": 1.0, "l": {}, "lw": 1.0, "prop": "", "drop": -1.0}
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
	var mag_len := 0.11 if w.is_pistol else 0.17
	if w.is_pistol:
		pouch = (B.hips as Vector3) - r * 0.13 + f * 0.12 + u * 0.10          # portacargador del cinturón (izquierda adelante)
	else:
		pouch = (B.chest as Vector3) + f * 0.20 - r * 0.07 - u * 0.12         # portacargador del chaleco
	var dump: Vector3 = (B.hips as Vector3) - r * 0.20 + f * 0.04 + u * 0.02     # bolsillo de descarte (cadera izquierda)
	var at_pouch := hand(pouch, -u, f)
	var under := hand(mw - wup * (mag_len + 0.02), wfw, wup)
	var seated := hand(mw - wup * (mag_len - 0.03), wfw, wup)
	var list2: Array
	if tactical:
		list2 = [[0.0, sup], [0.14, at_pouch], [0.32, under], [0.40, seated], [0.48, under], [0.60, hand(dump, -u, f)], [0.74, sup]]
		if k > 0.14 and k < 0.38:
			res.prop = "mag_p" if w.is_pistol else "mag"
		elif k >= 0.40 and k < 0.6:
			res.prop = "mag_p" if w.is_pistol else "mag"
	else:
		list2 = [[0.0, sup], [0.22, at_pouch], [0.44, under], [0.54, seated]]
		if k > 0.22 and k < 0.52:
			res.prop = "mag_p" if w.is_pistol else "mag"
		res.drop = 0.06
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

## Dónde queda el arma guardada: fusil cruzado en la espalda (boca arriba, de plano), pistola en la funda del muslo derecho.
static func stowed_xf(a, w: Firearm, B: Dictionary) -> Transform3D:
	var r: Vector3 = B.r
	var fwd := Vector3.UP.cross(r).normalized()
	if w.is_pistol:
		var at: Vector3 = (B.hips as Vector3) + r * 0.17 - fwd * 0.02 + Vector3.DOWN * 0.08
		var bp := Basis.looking_at(Vector3.DOWN, fwd)
		return Transform3D(bp, at - bp * w.grip)
	var sk: Skeleton3D = a.skel
	var sp := sk.global_transform * sk.get_bone_global_pose(sk.find_bone(P + "Spine2"))
	var dir := (sp.basis.y.normalized() * 0.85 + r * 0.5).normalized()
	var b := Basis.looking_at(dir, fwd.cross(dir).normalized())
	var mid := (w.muzzle + w.butt) * 0.5
	var center := sp.origin - fwd * 0.17 + Vector3.DOWN * 0.05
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
	var B := body(a)
	var f: Vector3 = B.f
	var r: Vector3 = B.r
	var u: Vector3 = B.u
	var ax := aim_xf(a, w, B)
	var sx := stowed_xf(a, w, B)
	var res := {"r": {}, "rw": 1.0, "l": {}, "lw": 0.0}
	if w.is_pistol:
		var bl := Basis.looking_at((f * 0.5 - u * 0.86).normalized(), f.cross(r).normalized() * -1.0)
		var lowx := Transform3D(bl, (B.hips as Vector3) + r * 0.2 + f * 0.18 + u * 0.12 - bl * w.grip)
		if k < 0.5:
			res.xf = lerp_xf(ax, lowx, smooth(k / 0.5))
		else:
			res.xf = lerp_xf(lowx, sx, smooth((k - 0.5) / 0.5))
		res.lw = 1.0 - smooth(k / 0.3)
		res.rw = 1.0 - smooth((k - 0.85) / 0.15)
		return res
	var bp := Basis.looking_at((u * 0.92 + f * 0.2 - r * 0.15).normalized(), f)                  # frente al hombro, boca arriba
	var port := Transform3D(bp, (B.sr as Vector3) + f * 0.30 - u * 0.22 - bp * w.grip)
	var bo := Basis.looking_at((u * 0.75 - f * 0.45 + r * 0.2).normalized(), -f)                   # por encima del hombro, hacia atrás
	var over := Transform3D(bo, (B.sr as Vector3) + u * 0.06 - f * 0.08 + r * 0.04 - bo * w.grip)
	if k < 0.4:
		res.xf = lerp_xf(ax, port, smooth(k / 0.4))
	elif k < 0.75:
		res.xf = lerp_xf(port, over, smooth((k - 0.4) / 0.35))
	else:
		res.xf = lerp_xf(over, sx, smooth((k - 0.75) / 0.25))
	res.lw = 1.0 - smooth(k / 0.35)
	res.rw = 1.0 - smooth((k - 0.78) / 0.22)
	return res

# ------------------------------------------------------------------------------------------------ PUERTAS

## Abrir con la mano: la izquierda deja el guardamanos, toma el picaporte (handle, mundo) y empuja; la derecha sostiene el fusil apuntando.
static func door_hand_pose(a, w: Firearm, k: float, handle: Vector3, push_dir: Vector3) -> Dictionary:
	var B := body(a)
	var xf := aim_xf(a, w, B)
	if not w.is_pistol:
		xf = Transform3D(xf.basis, xf.origin - (B.u as Vector3) * 0.03 * env(k, 0.0, 0.2, 0.8, 1.0))
	var sup := WeaponGrip.hand_frame(xf, w.support, false, w.is_pistol, w.support_kind)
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
		strap_r = keys([[0.0, strap_r], [1.0, hand((B.sr as Vector3) + f * 0.1 - u * 0.1 + r * 0.02, u, -f)]], on_w)
		strap_l = keys([[0.0, strap_l], [1.0, hand((B.sl as Vector3) + f * 0.1 - u * 0.1 - r * 0.02, u, -f)]], on_w)
	var dig := sin(k * 40.0) * 0.04
	var inside_r := hand(top - u * 0.08 + r * 0.06 + f * dig, -u, f)
	var inside_l := hand(top - u * 0.06 - r * 0.07 - f * dig, -u, f)
	var holding := k < 0.25 or k > 0.75
	var res := {"pack_xf": px, "xf": slung_xf(a, w, B) if w else Transform3D(), "r": strap_r if holding else inside_r,
		"l": strap_l if holding else inside_l, "rw": 1.0, "lw": 1.0, "bend": -0.4 * env(k, 0.15, 0.28, 0.72, 0.85)}
	var fade := env(k, 0.0, 0.06, 0.94, 1.0)
	res.rw = fade
	res.lw = fade * (1.0 if k > 0.04 else 0.0)
	return res
