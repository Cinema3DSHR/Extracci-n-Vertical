extends Node
## CLIPS DE MUERTE medidos sobre el esqueleto (sin física): cuánto duran, cuándo baja la cadera, hacia dónde y boca arriba o abajo cae, y cuánto se
## cruzan brazos y piernas. Con carpeta, además una tira de fotos por clip.
##   godot --headless --fixed-fps 60 --path . tests/muerte_clips.tscn -- - [clip,clip…] [i/n]
const GameS := preload("res://systems/core/c90_game.gd")
const SET := preload("res://systems/actor/c90_anim_set.gd")
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var fotos: String = "" if a[0] == "-" else a[0]
	var g = GameS.new()
	add_child(g)
	for i in 40: await get_tree().physics_frame
	g.controller.set_physics_process(false)
	var n = null
	for q in g.npcs:
		if is_instance_valid(q):
			n = q
			break
	n.set_process(false)
	n.set_physics_process(false)
	n.global_position = Vector3(37, 0, 15)
	n.visible = true
	var sk: Skeleton3D = n.skel
	for c in sk.get_children():
		if c is SkeletonModifier3D: c.active = false
	if n.weapon(): n.weapon().visible = false
	n.model.basis = Basis()
	var lista: Array = Array(n.ap.get_animation_list()).filter(func(c): return c.begins_with("lab_d_") or c.begins_with("death_") or c.contains("gut") or c.contains("dying"))
	if a.size() > 1 and a[1] != "todos": lista = Array(a[1].split(","))
	if a.size() > 2:
		var p := a[2].split("/")
		var l2 := []
		for i in lista.size():
			if i % int(p[1]) == int(p[0]): l2.append(lista[i])
		lista = l2
	var pos := func(h: String) -> Vector3: return sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_" + h)).origin - n.global_position
	var cam := Camera3D.new()
	add_child(cam)
	if fotos != "": DirAccess.make_dir_recursive_absolute(fotos)
	for c in lista:
		var an: Animation = n.ap.get_animation(c)
		n.ap.play(c, 0.0)
		n.ap.pause()
		var t65 := -1.0
		var t30 := -1.0
		var h0 := Vector3.ZERO
		var vient := 0.0
		var pasos := int(an.length * 30.0)
		for i in pasos + 1:
			n.ap.seek(minf(i / 30.0, an.length), true)
			sk.force_update_all_bone_transforms()
			var hp: Vector3 = pos.call("Hips")
			if i == 0: h0 = hp
			if t65 < 0.0 and hp.y < 0.65: t65 = i / 30.0
			if t30 < 0.0 and hp.y < 0.3: t30 = i / 30.0
			var est: Vector3 = (hp + pos.call("Spine2")) * 0.5
			if t65 < 0.0 and (minf(est.distance_to(pos.call("LeftHand")), est.distance_to(pos.call("RightHand"))) < 0.27): vient += 1.0 / 30.0
		var hf: Vector3 = pos.call("Hips")
		var ca: Vector3 = pos.call("Head") - hf
		var f: Vector3 = n.model.global_basis.z
		var d: Vector3 = -n.model.global_basis.x                          # derecha del cuerpo
		var pecho: Vector3 = (pos.call("RightArm") - pos.call("LeftArm")).cross(pos.call("Spine2") - pos.call("Hips")).normalized()
		var x := []
		for h in ["Hips", "Spine2", "Neck", "Head", "LeftArm", "LeftForeArm", "LeftHand", "RightArm", "RightForeArm", "RightHand", "LeftUpLeg", "LeftLeg", "LeftFoot", "RightUpLeg", "RightLeg", "RightFoot"]: x.append(pos.call(h))
		var cz := 0
		for p in preload("res://tests/muertes.gd").PARES:
			var pp := Geometry3D.get_closest_points_between_segments(x[p[0]], x[p[1]], x[p[2]], x[p[3]])
			if pp[0].distance_to(pp[1]) < (0.085 if p[2] != 0 else 0.13): cz += 1
		var arranca := -1.0
		var y0 := []
		for i in pasos:
			n.ap.seek(i / 30.0, true)
			sk.force_update_all_bone_transforms()
			var y := []
			for h in ["Hips", "Head", "LeftHand", "RightHand", "LeftFoot", "RightFoot"]: y.append(pos.call(h))
			if i == 0: y0 = y
			if arranca < 0.0:
				for k in y.size():
					if (y[k] as Vector3).distance_to(y0[k]) > 0.10: arranca = i / 30.0
		var asienta := 0.0                              # desde cuándo ya no se mueve nada
		var ant := []
		for i in pasos:
			n.ap.seek(i / 30.0, true)
			sk.force_update_all_bone_transforms()
			var y := []
			for h in ["Hips", "Head", "LeftHand", "RightHand", "LeftLeg", "RightLeg", "LeftFoot", "RightFoot"]: y.append(pos.call(h))
			for k in ant.size():
				if (y[k] as Vector3).distance_to(ant[k]) * 30.0 > 0.35: asienta = i / 30.0
			ant = y
		print("D,%s,%.2f,%d,%.2f" % [c, arranca, cz, asienta])
		print("C,%s,%.2f,%.2f,%.2f,%.0f,%.2f,%.2f,%.2f,%.2f,%s" % [c, an.length, t65, t30, rad_to_deg(atan2(ca.dot(d), ca.dot(f))), (hf - h0).dot(f), (hf - h0).dot(d), hf.y, vient,
			"arriba" if -pecho.y > 0.4 else ("abajo" if -pecho.y < -0.4 else "costado")])
		if fotos != "":
			for i in 6:
				n.ap.seek(an.length * i / 5.0, true)
				var c0: Vector3 = n.global_position + Vector3((pos.call("Hips") as Vector3).x * 0.6, 0.75, (pos.call("Hips") as Vector3).z * 0.6)
				cam.global_position = c0 + Vector3(2.2, 0.9, 2.2)
				cam.look_at(c0 + Vector3.DOWN * 0.15)
				cam.make_current()
				await get_tree().process_frame
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/%s_%d.png" % [fotos, c, i])
	get_tree().quit()
