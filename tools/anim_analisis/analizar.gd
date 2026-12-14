extends SceneTree
## Analiza clips de Mixamo SOBRE EL ESQUELETO (pies, cadera, torso, manos) y escribe métricas objetivas en JSON.
## Uso (lo llama analizar.sh): godot --headless --path <proyecto> -s analizar.gd -- <lista.txt> <salida.json>
## Convenciones de salida (marco de la cadera, mirando al frente de la cadera):
##   dir_cadera / dir_pecho: hacia dónde avanza el cuerpo, en grados: 0 = adelante, 90 = a SU derecha, 180 = atrás, -90 = a su izquierda.
##   vel: velocidad de avance en m/s aprox. (cadera en reposo ≈ 1 m); cad: pasos por segundo (suma de los dos pies);
##   paso: largo de paso aprox. en m = vel/cad; ambos_apoyados: fracción del tiempo con los dos pies en el piso (pausas entre pasos);
##   cruza: los pies se cruzan lateralmente (cruce) / no (paso-y-junta); alt_cadera: altura media de la cadera / altura de reposo (1 = de pie, <0,7 agachado);
##   incl_*: inclinación del torso respecto de la vertical (adelante / a su derecha); giro_torso: yaw del pecho respecto de la cadera;
##   manos_*: posición media de las manos en el marco de la cadera (adelante, altura) ⇒ fusil alzado o bajo.
##   Para caídas/muertes: fin_* describe la pose final (alt_cadera, tronco vertical/horizontal, boca arriba/abajo, cabeza), caida_dir = hacia dónde cae.

const B := {"hips": "Hips", "lfoot": "LeftFoot", "rfoot": "RightFoot", "ltoe": "LeftToeBase", "rtoe": "RightToeBase", "spine2": "Spine2", "head": "Head",
	"lhand": "LeftHand", "rhand": "RightHand", "lknee": "LeftLeg", "rknee": "RightLeg", "chest": "Spine1"}

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var files := FileAccess.get_file_as_string(args[0]).strip_edges().split("\n")
	var out: Array = []
	for f in files:
		if f == "":
			continue
		var r: Dictionary = await _analyze(f)
		if not r.is_empty():
			out.append(r)
	var fa := FileAccess.open(args[1], FileAccess.WRITE)
	fa.store_string(JSON.stringify(out))
	fa.close()
	print("analizados ", out.size())
	quit()

func _bone(sk: Skeleton3D, key: String) -> int:
	for pre in ["mixamorig_", "mixamorig:", "mixamorig"]:
		var i := sk.find_bone(pre + B[key])
		if i >= 0:
			return i
	return -1

func _yaw_basis(b: Basis) -> float:
	var f := b.z
	return atan2(f.x, f.z)

func _analyze(path: String) -> Dictionary:
	var res = load(path)
	if res == null:
		return {}
	var root: Node = res.instantiate()
	root.name = "R"
	get_root().add_child(root)
	var sk: Skeleton3D = root.find_child("Skeleton3D", true, false)
	var ap: AnimationPlayer = root.find_child("AnimationPlayer", true, false)
	if ap != null:
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if sk == null or ap == null:
		root.queue_free()
		return {}
	var names := ap.get_animation_list()
	var an := "mixamo_com" if "mixamo_com" in names else (names[0] if names.size() > 0 else "")
	if an == "":
		root.queue_free()
		return {}
	var anim := ap.get_animation(an)
	var len := anim.length
	var id := {}
	for k in B:
		id[k] = _bone(sk, k)
	if id.hips < 0 or id.lfoot < 0 or id.rfoot < 0 or id.head < 0:
		root.queue_free()
		return {}
	# escala: altura de la cadera en reposo (T-pose) = 1 m
	var rest_h: float = sk.get_bone_global_rest(id.hips).origin.y
	if rest_h < 0.001:
		rest_h = 1.0
	var dt := 1.0 / 30.0
	var n := mini(maxi(int(len / dt), 2), 300)
	var step := len / float(n)
	var rest_b := {}
	for k in id:
		if id[k] >= 0:
			rest_b[k] = sk.get_bone_global_rest(id[k]).basis.orthonormalized()
	# 1) muestras crudas en el espacio del esqueleto
	var S: Array = []
	for i in range(n + 1):
		var t := minf(i * step, len)
		ap.assigned_animation = an
		ap.seek(t, true)
		ap.advance(0.0)
		await process_frame
		var s := {"t": t}
		for k in id:
			if id[k] < 0:
				continue
			var gp := sk.get_bone_global_pose(id[k])
			s[k + "_p"] = gp.origin / rest_h
			s[k + "_d"] = gp.basis.orthonormalized() * (rest_b[k] as Basis).inverse()   # rotación respecto de la T-pose
		S.append(s)
	# 2) marco fijo = rumbo medio del pecho (Spine2) en todo el clip
	var cx := 0.0
	var cz := 0.0
	var hx := 0.0
	var hz := 0.0
	for s in S:
		var f: Vector3 = (s.spine2_d as Basis) * Vector3(0, 0, 1)
		cx += f.x
		cz += f.z
		var g: Vector3 = (s.hips_d as Basis) * Vector3(0, 0, 1)
		hx += g.x
		hz += g.z
	var yaw0 := atan2(cx, cz)
	var inv := Basis(Vector3.UP, -yaw0)
	var r := {"ruta": path.get_file(), "dur": snappedf(len, 0.01), "n": S.size()}
	r["giro_cadera_vs_pecho"] = snappedf(rad_to_deg(wrapf(atan2(hx, hz) - yaw0, -PI, PI)), 1.0)
	var H: Array = []
	for s in S:
		var o := {"t": s.t, "hy": (s.hips_p as Vector3).y}
		var hp: Vector3 = s.hips_p
		for k in ["lfoot", "rfoot", "ltoe", "rtoe", "head", "lhand", "rhand", "lknee", "rknee", "spine2"]:
			if s.has(k + "_p"):
				o[k] = inv * ((s[k + "_p"] as Vector3) - hp)
				o[k + "_y"] = (s[k + "_p"] as Vector3).y
		o["up"] = inv * ((s.spine2_d as Basis) * Vector3.UP)
		o["fwd"] = inv * ((s.spine2_d as Basis) * Vector3(0, 0, 1))
		o["hup"] = inv * ((s.hips_d as Basis) * Vector3.UP)
		o["hfwd"] = inv * ((s.hips_d as Basis) * Vector3(0, 0, 1))
		o["hips_o"] = inv * hp
		H.append(o)
	var hs := 0.0
	var hmin := 9.0
	for o in H:
		hs += o.hy
		hmin = minf(hmin, o.hy)
	r["alt_cadera"] = snappedf(hs / H.size(), 0.01)
	r["alt_cadera_min"] = snappedf(hmin, 0.01)
	# 3) pies: apoyo con histéresis
	var fy_min := 9.0
	var fy_max := -9.0
	for o in H:
		for k in ["lfoot", "rfoot"]:
			fy_min = minf(fy_min, o[k + "_y"])
			fy_max = maxf(fy_max, o[k + "_y"])
	var rng := maxf(fy_max - fy_min, 0.001)
	var lo := fy_min + maxf(rng * 0.22, 0.02)
	var hi := fy_min + maxf(rng * 0.40, 0.04)
	var down := {"lfoot": true, "rfoot": true}
	var stance: Array = []
	var lifts := 0
	var both := 0
	var air2 := 0
	for o in H:
		for k in ["lfoot", "rfoot"]:
			var y: float = o[k + "_y"]
			if down[k] and y > hi:
				down[k] = false
				lifts += 1
			elif (not down[k]) and y < lo:
				down[k] = true
		stance.append({"lfoot": down.lfoot, "rfoot": down.rfoot})
		if down.lfoot and down.rfoot:
			both += 1
		if (not down.lfoot) and (not down.rfoot):
			air2 += 1
	var tr := Vector3.ZERO
	var tcnt := 0
	for i in range(H.size() - 1):
		for k in ["lfoot", "rfoot"]:
			if stance[i][k] and stance[i + 1][k]:
				tr += (H[i + 1][k] as Vector3) - (H[i][k] as Vector3)
				tcnt += 1
	# eje de marcha = eje principal (PCA) del movimiento horizontal de los pies respecto de la cadera; el sentido sale del pie apoyado (va hacia atrás del avance)
	var sxx := 0.0
	var szz := 0.0
	var sxz := 0.0
	var mx := 0.0
	var mz := 0.0
	var cntp := 0
	for o in H:
		for k in ["lfoot", "rfoot"]:
			mx += (o[k] as Vector3).x
			mz += (o[k] as Vector3).z
			cntp += 1
	mx /= cntp
	mz /= cntp
	for o in H:
		for k in ["lfoot", "rfoot"]:
			var dx: float = (o[k] as Vector3).x - mx
			var dz: float = (o[k] as Vector3).z - mz
			sxx += dx * dx
			szz += dz * dz
			sxz += dx * dz
	var th := 0.5 * atan2(2.0 * sxz, sxx - szz)   # ángulo del eje principal medido desde +X hacia +Z
	var ax := Vector3(cos(th), 0, sin(th))
	var along := 0.0
	if tcnt > 0:
		along = (tr / float(tcnt) / step).dot(ax)   # >0: los pies apoyados van hacia +eje ⇒ el cuerpo avanza hacia −eje
	var tdir := -ax if along > 0.0 else ax
	var spd := absf(along)
	var fwd := tdir.z
	var right := -tdir.x
	r["vel"] = snappedf(spd, 0.01)
	r["dir"] = snappedf(rad_to_deg(atan2(right, fwd)), 1.0) if spd > 0.1 else 0.0
	var ratio := sqrt(maxf(sxx + szz, 0.0001))
	r["excursion_pies"] = snappedf(ratio / sqrt(cntp), 0.01)
	var cad := lifts / maxf(len, 0.01)
	r["cad"] = snappedf(cad, 0.1)
	r["paso"] = snappedf(spd / cad, 0.01) if cad > 0.2 else 0.0
	r["ambos_apoyados"] = snappedf(float(both) / H.size(), 0.01)
	r["ambos_aire"] = snappedf(float(air2) / H.size(), 0.01)
	# separación lateral de pies (pie izq. − pie der.; + = normal, − = cruzados) y adelantamiento de pies
	var latmin := 9.0
	var latmax := -9.0
	var fmin := 9.0
	var fmax := -9.0
	var cross := 0
	for o in H:
		var lat: float = o.lfoot.x - o.rfoot.x
		latmin = minf(latmin, lat)
		latmax = maxf(latmax, lat)
		if lat < 0.03:
			cross += 1
		var fr: float = o.lfoot.z - o.rfoot.z
		fmin = minf(fmin, fr)
		fmax = maxf(fmax, fr)
	r["cruza"] = snappedf(float(cross) / H.size(), 0.01)
	r["sep_lateral"] = [snappedf(latmin, 0.01), snappedf(latmax, 0.01)]
	r["sep_adelante"] = [snappedf(fmin, 0.01), snappedf(fmax, 0.01)]
	# 4) torso y manos en el marco del pecho
	var inf := 0.0
	var inl := 0.0
	var hf := 0.0
	var hh := 0.0
	var hr := 0.0
	var hipinf := 0.0
	for o in H:
		inf += rad_to_deg(atan2((o.up as Vector3).z, (o.up as Vector3).y))
		inl += rad_to_deg(atan2(-(o.up as Vector3).x, (o.up as Vector3).y))
		hipinf += rad_to_deg(atan2((o.hup as Vector3).z, (o.hup as Vector3).y))
		var lh: Vector3 = o.lhand
		var rh: Vector3 = o.rhand
		hf += (lh.z + rh.z) * 0.5
		hh += (lh.y + rh.y) * 0.5
		hr += (-lh.x - rh.x) * 0.5
	var m := float(H.size())
	r["incl_torso_adelante"] = snappedf(inf / m, 1.0)
	r["incl_torso_derecha"] = snappedf(inl / m, 1.0)
	r["incl_cadera_adelante"] = snappedf(hipinf / m, 1.0)
	r["manos_adelante"] = snappedf(hf / m, 0.01)
	r["manos_alt_vs_cadera"] = snappedf(hh / m, 0.01)
	r["manos_derecha"] = snappedf(hr / m, 0.01)
	var hd := 0.0
	for o in H:
		hd += o.head_y
	r["cabeza_alt"] = snappedf(hd / m, 0.01)
	# 5) pose final y caída
	var e: Dictionary = H[H.size() - 1]
	r["fin_alt_cadera"] = snappedf(e.hy, 0.01)
	r["fin_tronco_vertical"] = snappedf((e.up as Vector3).y, 0.01)
	r["fin_pecho_mira_arriba"] = snappedf((e.fwd as Vector3).y, 0.01)
	r["fin_cabeza_alt"] = snappedf(e.head_y, 0.01)
	var hv: Vector3 = e.head
	r["fin_cabeza_rel_cadera"] = [snappedf(-hv.x, 0.01), snappedf(hv.z, 0.01)]   # [derecha, adelante] respecto del rumbo medio
	r["caida_dir"] = snappedf(rad_to_deg(atan2(-hv.x, hv.z)), 1.0)
	var pm := -1.0
	for o in H:
		if o.hy < 0.3:
			pm = o.t
			break
	r["t_suelo"] = snappedf(pm, 0.01)
	var hd0: Vector3 = (H[H.size() - 1].hips_o as Vector3) - (H[0].hips_o as Vector3)
	var dl := Vector2(hd0.z, -hd0.x)
	r["dir_raiz"] = snappedf(rad_to_deg(atan2(dl.y, dl.x)), 1.0) if dl.length() > 0.15 else 0.0
	r["vel_raiz"] = snappedf(dl.length() / maxf(len, 0.01), 0.01)
	r["desp_cadera"] = [snappedf(-hd0.x, 0.01), snappedf(hd0.z, 0.01)]   # [derecha, adelante]; sólo útil si el clip NO es inplace
	root.queue_free()
	return r
