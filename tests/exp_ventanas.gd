extends Node
## Experimento: cuánto cuesta mostrar los rayos X con ventana grande (muerte), chica, o sólo lo que atravesó la bala.
## Uso: xvfb-run -a godot --path . --rendering-driver opengl3 tests/exp_ventanas.tscn
func _ready() -> void:
	Settings.bullet_time = 0
	Settings.xray = 2
	var g := PracticeGame.new()
	add_child(g)
	for i in 40:
		await get_tree().process_frame
	g.controller.set_physics_process(false)
	var ap := AnatomyPerf.new()
	ap.host = g
	add_child(ap)
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for ver in [1, 2, 3]:
		var sp: Dictionary = await ap._spawn(ver)
		var anat: AnatomyBody = sp.anat
		await ap._frames(8)
		var base := ap._median(await ap._measure(10))
		for spec in [ap.SHOTS[0], ap.SHOTS[1]]:
			# esperar el precalentamiento
			var guard := 0
			while not ap._tm_ready(anat) and guard < 3000:
				await get_tree().process_frame
				guard += 1
			for modo in [["ventana de muerte 24 cm", 0.24, false], ["ventana de herida 15 cm", 0.15, false], ["ventana chica 9 cm", 0.09, false], ["sólo lo que atravesó la bala (9 cm)", 0.09, true]]:
				ap._clean(anat)
				await ap._frames(3)
				var n := anat.find_group(str(spec.label))
				var tgt := anat.bind_to_world(n, anat.groups[n].center)
				ap._dummy.take_damage({"type": "bullet", "zone": spec.zone, "bone": spec.bone, "point": Vector3(tgt.x - 0.25, tgt.y, 0.0), "dir": Vector3.RIGHT,
					"damage": 40.0, "penetration": 8.0, "shooter": g.player, "distance": 10.0, "ammo_fx": {}})
				var info: Dictionary = ap._dummy.last_hit_info
				var main := str(info.get("anatomy_main", ""))
				anat.show_killcam(main, float(modo[1]))
				if bool(modo[2]):
					var keep := {}
					for nn in info.get("anatomy_nodes", []):
						keep[str(nn)] = true
					for nn in anat.meshes:
						if not keep.has(nn):
							(anat.meshes[nn] as MeshInstance3D).visible = false
					for nn in anat.frags:
						for f in anat.frags[nn]:
							if anat.frag_meshes.has(f.node) and not keep.has(nn):
								(anat.frag_meshes[f.node] as MeshInstance3D).visible = false
				await ap._frames(3)
				var ms := ap._median(await ap._measure(12))
				var vis := ap._visible(anat)
				print("EXP v%d %-6s %-38s %4d grupos %7s tri · cuadro %5.0f ms (+%.0f sobre sin rayos X)" % [ver, spec.id, modo[0], int(vis.reg_g[0]) + int(vis.reg_g[1]) + int(vis.reg_g[2]) + int(vis.reg_g[3]), AnatomyPerf._k(int(vis.total)), ms, ms - base])
	get_tree().quit()
