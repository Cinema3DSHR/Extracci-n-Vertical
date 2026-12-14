extends SkeletonModifier3D
## Sonda del auditor de poses (tests/anim_audit.gd): va ÚLTIMA entre los modificadores del esqueleto, así lee la pose FINAL (animación + IK).
## Mide en cada cuadro:
##   * brazo dentro del torso: puntos del brazo (desde el 35 % del húmero, codo, antebrazo y mano) dentro del volumen del torso
##   * arma dentro del cuerpo: puntos del arma (de la culata a la boca) dentro del torso, la cabeza o los muslos
## El torso se modela como elipses apoyadas en la columna (ancho y profundidad medidos sobre la malla del operador: TORSO).

## semiejes [ancho, adelante, atrás] en metros por hueso de la columna: medidos sobre la malla del operador con chaleco (percentil 90 de los
## vértices de cada hueso: Spine1 ancho 0,20 · adelante 0,215 · atrás 0,145) MENOS el radio del brazo (~0,035 m): así «adentro» quiere decir
## que la malla del brazo ya cruza la del torso.
var TORSO := {"Hips": [0.135, 0.165, 0.11], "Spine": [0.11, 0.135, 0.11], "Spine1": [0.165, 0.18, 0.11], "Spine2": [0.16, 0.165, 0.12]}
const HEAD_R := 0.1
const THIGH_R := 0.075
var weapon: Node3D               ## el Firearm (para culata y boca)
var weapon_butt := Vector3.ZERO
var weapon_muzzle := Vector3.ZERO
var check_weapon := true
var trace := false              ## imprime cada cuadro en que el arma entra en el cuerpo (para depurar un caso)
var butt_free := 0.22            ## m desde la culata que apoyan en el hombro y el pecho (largo de la culata de un fusil)
var arm_max := {"r": 0.0, "l": 0.0}
var arm_where := {"r": "", "l": ""}
var weapon_max := 0.0
var weapon_where := ""
var frames := 0
var t_now := 0.0
var _b := {}

func reset() -> void:
	arm_max = {"r": 0.0, "l": 0.0}
	arm_where = {"r": "", "l": ""}
	weapon_max = 0.0
	weapon_where = ""
	frames = 0

func _bone(sk: Skeleton3D, n: String) -> Vector3:
	if not _b.has(n):
		_b[n] = sk.find_bone("mixamorig_" + n)
	return sk.get_bone_global_pose(_b[n]).origin

## profundidad (m) a la que el punto p (esqueleto) está dentro del torso; 0 = afuera
func torso_depth(sk: Skeleton3D, p: Vector3) -> float:
	var chain := ["Hips", "Spine", "Spine1", "Spine2", "Neck"]
	var r_axis := (_bone(sk, "RightArm") - _bone(sk, "LeftArm"))
	var best := 0.0
	for i in 4:
		var a := _bone(sk, chain[i])
		var b := _bone(sk, chain[i + 1])
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
		if (t <= 0.0 and i > 0) or (t >= 1.0 and i < 3):
			continue
		var c := a + ab * t
		var up := ab.normalized()
		var rr := r_axis if i >= 2 else (_bone(sk, "RightUpLeg") - _bone(sk, "LeftUpLeg"))
		rr = (rr - up * rr.dot(up)).normalized()
		var fw := up.cross(rr).normalized()
		var d := p - c
		var x := d.dot(rr)
		var z := d.dot(fw)
		var y := d.dot(up)
		if i == 0 and y < -0.02:
			continue
		var ax: Array = TORSO[chain[i]]
		var zz: float = ax[1] if z > 0.0 else ax[2]
		var rn := sqrt(pow(x / float(ax[0]), 2) + pow(z / zz, 2))
		if rn < 1.0:
			best = maxf(best, (1.0 - rn) * minf(float(ax[0]), zz))
	return best

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	frames += 1
	if t_now < 0.1:
		return                          # primer décimo: el laboratorio corta de golpe desde el clip anterior (en el juego hay mezcla)
	for side in ["r", "l"]:
		var S := "Right" if side == "r" else "Left"
		var sh := _bone(sk, S + "Arm")
		var el := _bone(sk, S + "ForeArm")
		var ha := _bone(sk, S + "Hand")
		var pts := []
		for f in [0.35, 0.55, 0.75, 1.0]:
			pts.append(["húmero", sh.lerp(el, f)])
		for f in [0.33, 0.66, 1.0]:
			pts.append(["antebrazo", el.lerp(ha, f)])
		for pt in pts:
			var dd := torso_depth(sk, pt[1])
			if dd > arm_max[side]:
				arm_max[side] = dd
				arm_where[side] = "%s t=%.2f" % [pt[0], t_now]
			if trace and dd > 0.03:
				var cl = sk.get_node_or_null("ArmClear")
				var ik = sk.get_node_or_null("ArmIK")
				print("TRACEARM t=%.2f %s %s d=%.3f fix=%s hold=%s lean_fix=%s pitch=%s up=%s" % [t_now, side, pt[0], dd, cl.last_fix if cl else "-", [cl.hold_r, cl.hold_l] if cl else "-", [ik.lean_fix, ik.lean_now, ik.use_attached_weapon, ik.weapon_target_w] if ik else "-", ik.spine_pitch if ik else "-", ik.upright if ik else "-"])
	if check_weapon and weapon and weapon.is_visible_in_tree():
		var inv := sk.global_transform.affine_inverse()
		var head := _bone(sk, "Head") + Vector3(0, 0.08, 0)
		var len := weapon_butt.distance_to(weapon_muzzle)
		for k in 13:
			var f := float(k) / 12.0
			if f * len < butt_free:
				continue
			var p: Vector3 = inv * (weapon.global_transform * weapon_butt.lerp(weapon_muzzle, f))
			if trace and k == 12:
				var ac = sk.get_parent()
				while ac and not ("_back" in ac):
					ac = ac.get_parent()
				print("MUZ t=%.2f p=%s back=%s" % [t_now, p, ac._back if ac else "-"])
			var d := torso_depth(sk, p)
			var what := "torso"
			var hd := HEAD_R - p.distance_to(head)
			if hd > d:
				d = hd
				what = "cabeza"
			for S in ["Right", "Left"]:
				var a := _bone(sk, S + "UpLeg")
				var b := _bone(sk, S + "Leg")
				var ab := b - a
				var tt := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
				var ld := THIGH_R - p.distance_to(a + ab * tt)
				if ld > d:
					d = ld
					what = "muslo " + S.to_lower()
			if trace and d > 0.02:
				print("TRACE t=%.2f %s %.0f%% d=%.3f p=%s" % [t_now, what, f * 100.0, d, p])
			if d > weapon_max:
				weapon_max = d
				weapon_where = "%s %.0f%% del arma t=%.2f" % [what, f * 100.0, t_now]
