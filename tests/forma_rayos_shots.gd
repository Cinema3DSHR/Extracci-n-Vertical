extends Node
## Compara las 3 formas de la ventana de rayos X con el MISMO disparo (al ojo y al pecho).
## Uso: xvfb-run -a godot --path . --rendering-driver opengl3 tests/forma_rayos_shots.tscn -- <carpeta> [v1|v2|v3]

var g: Game
var e: Actor

func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[0] if a.size() > 0 else "user://forma"
	var ver := a[1] if a.size() > 1 else "v1"
	DirAccess.make_dir_recursive_absolute(out)
	AnatomyBody.use_version(int(ver.substr(1)))
	Settings.bullet_time = 0
	Settings.xray = 2
	g = Game.new()
	add_child(g)
	await _wait(30)
	g.player.max_health = 100000.0
	g.player.health = 100000.0
	g.controller.set_physics_process(false)
	for en in g.tower.enemies:
		if is_instance_valid(en):
			for c in en.get_children():
				if c is BotBrain:
					c.set_physics_process(false)
			en.inp = ActorInput.new()
	e = g.tower.enemies[0]
	g.player.global_position = Vector3(40.0, 0.05, 0)
	e.global_position = Vector3(50.0, 0.05, 0)
	e.velocity = Vector3.ZERO
	e.facing = 1
	e.aim_dir = Vector2(1, 0)
	await _wait(40)
	var anat := AnatomyBody.for_actor(e)
	var bone := func(n: String) -> Vector3: return e.skel.global_transform * e.skel.get_bone_global_pose(e.skel.find_bone("mixamorig_" + n)).origin
	var ojo := anat.find_group("ojo izq")
	for t in [["ojo", "head", "Head"], ["pecho", "torso", "Spine2"]]:
		if t[0] == "pecho":           # el primer enemigo murió con el tiro al ojo: el pecho se prueba en otro vivo
			var otro: Actor = null
			for en in g.tower.enemies:
				if is_instance_valid(en) and en != e and not en.is_dead():
					otro = en
					break
			e = otro
			e.global_position = Vector3(50.0, 0.05, 0)
			e.velocity = Vector3.ZERO
			e.facing = 1
			e.aim_dir = Vector2(1, 0)
			e.max_health = 100000.0
			e.health = 100000.0
			anat = AnatomyBody.for_actor(e)
			await _wait(40)
		var tgt: Vector3 = bone.call("Spine2")
		if t[0] == "ojo":
			tgt = anat.bind_to_world(ojo, anat.groups[ojo].center) if ojo != "" else bone.call("Head") + Vector3(0, 0.1, 0)
		anat.path_segs.clear()
		for intento in 12:
			if t[0] == "pecho":
				tgt = bone.call("Spine2")
			e.take_damage({"type": "bullet", "zone": t[1], "bone": "mixamorig_" + str(t[2]), "point": Vector3(tgt.x - 0.25, tgt.y, 0.0), "dir": Vector3.RIGHT,
				"damage": 30.0, "penetration": 4.0, "shooter": g.player, "distance": 10.0})
			e.health = 100000.0
			print("  intento ", intento, " camino: ", (e.last_hit_info.get("bullet_path", []) as Array).size(), " muerto: ", e.is_dead(), " pos ", e.global_position)
			if not anat.path_segs.is_empty():
				break
			await _wait(3)
		e.health = 100000.0
		print("tiro ", t[0], " tramos de banda: ", anat.path_segs.size(), " heridas: ", anat.wounds.keys().size())
		await _wait(5)
		for forma in 3:
			Settings.xray_shape = forma
			anat.hide_all()
			anat.show_killcam(str(e.last_hit_info.get("anatomy_main", "")), 0.3)
			var look: Vector3 = tgt
			for fr in 40:
				var c: Vector3 = bone.call("Head") if t[0] == "ojo" else bone.call("Spine2")
				var dz := 1.0 if t[0] == "ojo" else 1.8
				g.camera.override_target(c + Vector3(0, 0.1, dz), c, 36.0)
				g.camera.global_position = c + Vector3(0, 0.1, dz)
				g.camera.look_at(c)
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out.path_join("%s_%s_forma%d.png" % [ver, t[0], forma]))
			print("captura ", t[0], " forma ", forma, " grupos visibles: ", anat.meshes.values().filter(func(m): return m.visible).size())
	get_tree().quit()
