extends Node
## Capturas de rayos X para comparar la anatomía actual (v1) con la liviana (v2) sobre el MISMO personaje y las mismas posiciones.
## Uso: xvfb-run -a godot --path . --rendering-driver opengl3 tests/anatomia_shots.tscn -- <carpeta> <v1|v2> [id de personaje]
## Abre una ventana de rayos X fija en el cráneo, la caja torácica, la pelvis, una mano y una rodilla (de costado, como en el juego).

var out := "user://anat"
var g: Game
var e: Actor

func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	var ver := a[1] if a.size() > 1 else "v1"
	DirAccess.make_dir_recursive_absolute(out)
	AnatomyBody.use_version(int(ver.substr(1)) if ver.begins_with("v") else 1)
	Settings.bullet_time = 0
	Settings.xray = 2
	Settings.xray_shape = int(OS.get_environment("XSHAPE")) if OS.get_environment("XSHAPE") != "" else 0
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
	if a.size() > 2:
		for en in g.tower.enemies:
			if is_instance_valid(en) and str(en.character_id) == a[2]:
				e = en
	g.player.global_position = Vector3(40.0, 0.05, 0)
	e.global_position = Vector3(50.0, 0.05, 0)
	e.velocity = Vector3.ZERO
	e.facing = 1
	e.aim_dir = Vector2(1, 0)
	await _wait(40)
	var anat := AnatomyBody.for_actor(e)
	print("anatomía ", ver, " disponible: ", anat.available, " grupos: ", anat.groups.size(), " personaje: ", e.character_id)
	var bone := func(n: String) -> Vector3:
		var i := e.skel.find_bone("mixamorig_" + n)
		return e.skel.global_transform * e.skel.get_bone_global_pose(i).origin
	var spots := [
		["craneo", bone.call("Head") + Vector3(0, 0.1, 0), "cráneo", 0.20, 0.9],
		["torax", bone.call("Spine2") + Vector3(0, 0.0, 0), "costillas", 0.24, 1.7],
		["pelvis", bone.call("Hips") + Vector3(0, 0.0, 0), "pelvis", 0.22, 1.4],
		["mano", bone.call("LeftHand"), "huesos de la mano", 0.14, 0.8],
		["rodilla", bone.call("LeftLeg"), "tibia", 0.18, 1.3],
		["cuerpo", bone.call("Spine1"), "costillas", 0.0, 4.5],
	]
	for s in spots:
		var node := anat.find_group(str(s[2]), s[1])
		if node == "":
			print("  sin grupo para ", s[2])
			continue
		anat.hide_all()
		if float(s[3]) > 0.0:
			anat.show_xray([{"node": node, "pos": anat.world_to_bind(node, s[1])}], 600.0, false, float(s[3]))
		var look: Vector3 = s[1]
		g.camera.override_target(look + Vector3(0, 0.03, float(s[4])), look, 36.0)
		await _wait(40)
		get_viewport().get_texture().get_image().save_png(out.path_join("%s_%s.png" % [ver, s[0]]))
		print("captura ", ver, "_", s[0])
	get_tree().quit()
