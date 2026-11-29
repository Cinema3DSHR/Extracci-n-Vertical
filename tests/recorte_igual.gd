extends Node
## Comprueba que el recorte ajustado de la anatomía (tight_cull) se ve IGUAL que el amplio: mismo disparo, dos capturas, y cuántos
## píxeles cambian. Uso: xvfb-run -a godot --path . --rendering-driver opengl3 tests/recorte_igual.tscn -- <carpeta> <1|2|3>
func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	var ver := int(a[1])
	DirAccess.make_dir_recursive_absolute(out)
	AnatomyBody.use_version(ver)
	Settings.bullet_time = 0
	Settings.xray = 2
	seed(3)
	var g := PracticeGame.new()
	add_child(g)
	await _wait(40)
	g.controller.set_physics_process(false)
	var p := g.player
	var e := Actor.new()
	e.character_id = "vigia"
	e.team = 1
	e.max_health = 1000000.0
	g.add_child(e)
	e.global_position = Vector3(p.global_position.x + 12.0, p.global_position.y, 0.0)
	e.facing = -1.0
	e.aim_dir = Vector2(-1, 0)
	await _wait(200)
	var anat := AnatomyBody.for_actor(e)
	for spec in [["craneo", "cráneo", "head", "Head"], ["pecho", "costillas izq", "torso", "Spine2"], ["muslo", "fémur izq", "leg", "LeftUpLeg"]]:
		anat.hide_all()
		anat.wounds.clear()
		anat.broken.clear()
		anat.break_hits.clear()
		await _wait(120)                              # el cuerpo se aquieta
		var n := anat.find_group(str(spec[1]))
		var tgt := anat.bind_to_world(n, anat.groups[n].center)
		e.take_damage({"type": "bullet", "zone": spec[2], "bone": "mixamorig_" + str(spec[3]), "point": Vector3(tgt.x - 0.25, tgt.y, 0.0), "dir": Vector3.RIGHT,
			"damage": 40.0, "penetration": 8.0, "shooter": p, "distance": 10.0, "ammo_fx": {}})
		var main := str((e.last_hit_info as Dictionary).get("anatomy_main", n))
		anat.show_killcam(main if anat.wounds.has(main) else "", 0.0)
		await _wait(150)                              # los trozos de hueso y la sangre dejan de moverse
		var imgs := []
		var vis := []
		for tight in [false, true, false, true]:
			AnatomyBody.tight_cull = tight
			anat._refresh_visible()
			await _wait(3)
			imgs.append(get_viewport().get_texture().get_image())
			var c := 0
			for nn in anat.meshes:
				if (anat.meshes[nn] as MeshInstance3D).visible:
					c += 1
			vis.append(c)
		(imgs[0] as Image).save_png(out.path_join("recorte_v%d_%s_amplio.png" % [ver, spec[0]]))
		(imgs[1] as Image).save_png(out.path_join("recorte_v%d_%s_ajustado.png" % [ver, spec[0]]))
		print("RECORTE v%d %-7s grupos dibujados amplio %d -> ajustado %d · RUIDO (amplio vs amplio) %.3f %% · amplio vs ajustado %.3f %% (ajustado vs ajustado %.3f %%)" % [
			ver, spec[0], vis[0], vis[1], _diff(imgs[0], imgs[2]), _diff(imgs[0], imgs[1]), _diff(imgs[1], imgs[3])])
	AnatomyBody.tight_cull = true
	get_tree().quit()

func _diff(ia: Image, ib: Image) -> float:
	var changed := 0
	var tot := 0
	for y in range(0, ia.get_height(), 2):
		for x in range(0, ia.get_width(), 2):
			tot += 1
			var ca := ia.get_pixel(x, y)
			var cb := ib.get_pixel(x, y)
			if absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b) > 0.06:
				changed += 1
	return 100.0 * changed / tot
