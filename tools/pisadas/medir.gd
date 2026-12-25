extends Node
## Mide en qué momento de cada clip de caminar o correr apoya cada pie → data/pisadas.json {clip: [fase, fase…]} (fase = 0 … 1 del clip). El sonido del paso sale ahí
## (c90_actor._pasos), así cae justo con la pisada que se ve.   xvfb no hace falta:  godot --headless --path . tools/pisadas/medir.tscn
const ACT := preload("res://systems/actor/c90_actor.gd")
const SET := preload("res://systems/actor/c90_anim_set.gd")
func _ready() -> void:
	var a = ACT.new()
	add_child(a)
	for i in 5: await get_tree().process_frame
	var ap: AnimationPlayer = a.ap
	var sk: Skeleton3D = a.model.find_children("*", "Skeleton3D", true, false)[0]
	a.set_physics_process(false)
	a.set_process(false)
	var pies := []
	for n in ["Left", "Right"]:
		var l := []
		for k in sk.get_bone_count():
			if sk.get_bone_name(k).ends_with(n + "Foot") or sk.get_bone_name(k).ends_with(n + "ToeBase"): l.append(k)
		pies.append(l)
	var clips := ["sneak_f", "stairs_up", "stairs_run_up", "stairs_down", "injured_walk_f", "injured_walk_b", "pistol_walk_f", "pistol_walk_b", "pistol_run_f", "pistol_run_b"]
	for s in ["f", "fr", "r", "br", "b", "bl", "l", "fl"]:
		clips.append_array(["walk_" + s, "run_" + s, "cwalk_" + s])
	for r in ["tactico_lento_adelante", "tactico_lento_derecha", "tactico_lento_izquierda", "tactico_lento_atras"]:
		clips.append(str(SET.ROLES[r].clip))
	var sal := {}
	for c in clips:
		var an := ap.get_animation(c)
		if an == null:
			print("no está ", c)
			continue
		ap.play(c, 0.0)
		ap.speed_scale = 0.0
		var n := int(an.length * 60.0)
		var h := [[], []]                                                  # posición de cada pie (el tobillo) y altura de lo más bajo que tiene
		for i in n:
			ap.seek(float(i) / 60.0, true)
			sk.force_update_all_bone_transforms()
			for q in 2:
				var m := 1e9
				for b in pies[q]: m = minf(m, sk.get_bone_global_pose(b).origin.y)
				h[q].append([sk.get_bone_global_pose(pies[q][0]).origin, m])
		# mientras apoya, el pie va hacia atrás respecto del cuerpo: ésa es la dirección contraria a la marcha
		var va := Vector3.ZERO
		for q in 2:
			var mn := 1e9
			for v in h[q]: mn = minf(mn, v[1])
			for i in n:
				if h[q][i][1] < mn + 0.02 and h[q][(i + 1) % n][1] < mn + 0.02:
					va -= (h[q][(i + 1) % n][0] - h[q][i][0]) * Vector3(1, 0, 1)
		va = va.normalized()
		var fs := []
		for q in 2:                                                         # apoya cuando deja de adelantarse y empieza a quedarse atrás
			var mn := 1e9
			var mx := -1e9
			for v in h[q]:
				mn = minf(mn, va.dot(v[0]))
				mx = maxf(mx, va.dot(v[0]))
			var adelante := false
			for i in n * 2:
				var v: float = va.dot(h[q][i % n][0])
				if v > mx - (mx - mn) * (0.3 if c == "injured_walk_f" else 0.05): adelante = true      # rengueando, los dos pasos del ciclo son de distinto largo
				elif adelante:
					adelante = false
					if i >= n: fs.append(snappedf(float(i % n) / n, 0.001))
		fs.sort()
		for i in range(fs.size() - 1, 0, -1):                              # dos bajadas pegadas son el mismo apoyo
			if fs[i] - fs[i - 1] < 0.15: fs.remove_at(i)
		if fs.size() < 2 or fs.size() == 3:
			fs = [fs[0] if not fs.is_empty() else 0.0, snappedf(fposmod(float(fs[0] if not fs.is_empty() else 0.0) + 0.5, 1.0), 0.001)]
			fs.sort()
		sal[c] = fs
		print("%-22s %.2f s  pisadas %s" % [c, an.length, fs])
	var f := FileAccess.open("res://data/pisadas.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(sal))
	f.close()
	get_tree().quit()
