extends Node
## Orificios rojos sobre el cuerpo (sin rayos X): tiro al centro del pecho, entre las cejas y al brazo. Foto al instante y
## un segundo después (el cuerpo se mueve: el orificio tiene que seguirlo, en el mismo lugar).
## Uso: xvfb-run -a godot --path . --rendering-driver opengl3 tests/heridas_shots.tscn -- <carpeta> <1|2|3>

func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	var ver := int(a[1]) if a.size() > 1 else 1
	DirAccess.make_dir_recursive_absolute(out)
	AnatomyBody.use_version(ver)
	Settings.bullet_time = 0
	Settings.xray_hits = 0
	var g := Game.new()
	add_child(g)
	await _wait(30)
	var p := g.player
	p.max_health = 100000.0
	p.health = 100000.0
	g.controller.set_physics_process(false)
	p.global_position = Vector3(40, 0.05, 0)
	var e: Actor = g.tower.enemies[0]
	for en in g.tower.enemies:
		if en != e:
			en.global_position = Vector3(5, 0.05, 0)
		for c in en.get_children():
			if c is BotBrain:
				c.set_physics_process(false)
		en.inp = ActorInput.new()
	e.global_position = Vector3(50, 0.05, 0)
	e.facing = -1
	e.aim_dir = Vector2(-1, 0)
	e.max_health = 100000.0
	e.health = 100000.0
	await _wait(30)
	var bone := func(n: String) -> Vector3: return e.skel.global_transform * e.skel.get_bone_global_pose(e.skel.find_bone("mixamorig_" + n)).origin
	var anat := AnatomyBody.for_actor(e)
	var ojo := anat.find_group("ojo izq")
	var cejas: Vector3 = bone.call("Head") + Vector3(0, 0.1, 0)
	if ojo != "":
		cejas = anat.bind_to_world(ojo, anat.groups[ojo].center) + Vector3(0, 0.025, 0)
	var fotos := 0
	for t in [["brazo", "arm", "LeftArm"], ["pecho", "torso", "Spine2"], ["cejas", "head", "Head"]]:
		# el blanco se mide en cada tiro (el cuerpo reacciona al anterior y se mueve)
		var tgt: Vector3 = bone.call("Spine2")
		if t[0] == "cejas":
			tgt = anat.bind_to_world(ojo, anat.groups[ojo].center) + Vector3(0, 0.025, 0) if ojo != "" else bone.call("Head") + Vector3(0, 0.1, 0)
		elif t[0] == "brazo":
			tgt = (bone.call("LeftArm") + bone.call("LeftForeArm")) * 0.5
		e.take_damage({"type": "bullet", "zone": t[1], "bone": "mixamorig_" + str(t[2]), "point": Vector3(tgt.x - 0.25, tgt.y, 0.0), "dir": Vector3.RIGHT,
			"damage": 30.0, "penetration": 4.0, "shooter": p, "distance": 10.0})
		var li: Dictionary = e.last_hit_info
		var we := e.wound_points(li.get("bullet_path", []))
		print("  tiro %s: entrada %s · hueso %s · %s" % [t[0], we.entry, we.bone, li.get("injuries", []).slice(0, 2)])
		if not e.is_dead():
			e.health = 100000.0
		if t[0] == "brazo":
			continue
		# foto al instante y 1 s después; la cámara sigue el cuerpo (si muere, cae)
		for k in 2:
			for fr in (6 if k == 0 else 60):
				var c: Vector3 = bone.call("Spine2") if t[0] == "pecho" else bone.call("Head")
				g.camera.override_target(c + Vector3(0, 0.2, 1.7), c, 40.0)
				g.camera.global_position = c + Vector3(0, 0.2, 1.7)
				g.camera.look_at(c)
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out.path_join("heridas_v%d_%s_%d.png" % [ver, t[0], k]))
			fotos += 1
	for att in e.get_meta("wound_holes", []):
		if is_instance_valid(att):
			for ch in (att as Node3D).get_children():
				print("  orificio en hueso %s: %s (hueso en %s)" % [att.bone_name, (ch as Node3D).global_position, (att as Node3D).global_position])
	print("heridas listas v", ver)
	get_tree().quit()
