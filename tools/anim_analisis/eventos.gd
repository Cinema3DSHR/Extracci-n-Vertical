extends SceneTree
## Serie temporal de un clip sobre el esqueleto (cada 0,1 s): cadera (x, y, z en m, marco del mundo del clip), pies y manos relativos a la cadera.
## Sirve para fijar EVENTOS con datos (cuándo pega la patada, cuándo apoya las manos, cuándo termina de acercarse) en vez de adivinarlos.
## Uso (eventos.sh): godot --headless --path <proy> -s eventos.gd -- <lista.txt> <salida.json>

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := {}
	for f in FileAccess.get_file_as_string(args[0]).strip_edges().split("\n"):
		if f == "":
			continue
		var root: Node = (load(f) as PackedScene).instantiate()
		get_root().add_child(root)
		var sk: Skeleton3D = root.find_child("Skeleton3D", true, false)
		var ap: AnimationPlayer = root.find_child("AnimationPlayer", true, false)
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		var names := ap.get_animation_list()
		var an: String = "mixamo_com" if "mixamo_com" in names else names[0]
		var a := ap.get_animation(an)
		ap.assigned_animation = an
		var bi := {}
		for n in ["Hips", "LeftFoot", "RightFoot", "LeftHand", "RightHand", "Head"]:
			for pre in ["mixamorig_", "mixamorig:", "mixamorig"]:
				if sk.find_bone(pre + n) >= 0:
					bi[n] = sk.find_bone(pre + n)
					break
		var sc := 1.0 / maxf(sk.get_bone_global_rest(bi.Hips).origin.y, 0.01)
		var rows := []
		var t := 0.0
		while t <= a.length + 0.001:
			ap.seek(t, true)
			ap.advance(0)
			await process_frame
			var g := {}
			for n in bi:
				g[n] = sk.get_bone_global_pose(bi[n]).origin * sc
			var h: Vector3 = g.Hips
			rows.append({"t": snappedf(t, 0.01), "cad": [snappedf(h.x, 0.01), snappedf(h.y, 0.01), snappedf(h.z, 0.01)],
				"pie_i": _r(g.LeftFoot - h), "pie_d": _r(g.RightFoot - h), "mano_i": _r(g.LeftHand - h), "mano_d": _r(g.RightHand - h)})
			t += 0.1
		out[f.get_file()] = rows
		root.queue_free()
	var fa := FileAccess.open(args[1], FileAccess.WRITE)
	fa.store_string(JSON.stringify(out))
	fa.close()
	print("eventos ", out.size())
	quit()

func _r(v: Vector3) -> Array:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]
