extends Node
## Rivales tapados a medias: busca en el mapa sitios donde el rayo al pecho (como era antes) los borraba y saca la foto de lo que se ve ahora.
##   xvfb-run -a -s "-screen 0 960x540x24" godot --path . --fixed-fps 60 --rendering-driver opengl3 --resolution 960x540 tests/asoma_fotos.tscn -- <carpeta> <mapa|laboratorio> <1|3> [semilla]
const GameS := preload("res://systems/core/c90_game.gd")
const Opt := preload("res://systems/map/c90_options.gd")
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(a[0])
	Opt.load_opts()
	var g = GameS.new()
	if a[1] == "laboratorio":
		g.map_script = load("res://systems/map/laboratorio_map.gd")
		g.map_estilo = "laboratorio"
	else:
		g.map_script = load("res://systems/map/mapa_horneado.gd")
		g.map_id = a[1]
		g.map_estilo = "mapa"
	add_child(g)
	Opt.vista = int(a[2])
	await get_tree().create_timer(0.8).timeout
	g.controller.set_physics_process(false)
	g.hud.oculto = true
	g.hud._layout()
	seed(int(a[3]) if a.size() > 3 else 1)
	var sitios: Array = g.map.npcs if not g.map.npcs.is_empty() else g.map.d.reaparecer.map(func(q): return {"n": "x", "c": [q[0], q[1]], "y": q[2]})
	if g.npcs.is_empty():
		g._spawn_npc(sitios[0])
		await get_tree().create_timer(0.5).timeout
	for n in g.npcs.slice(1):
		n.remove_from_group("enemies")
		n.visible = false
		n.process_mode = Node.PROCESS_MODE_DISABLED
	var npc = g.npcs[0]
	var sp: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	var libre := func(p: Vector3) -> bool:
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = CapsuleShape3D.new()
		q.shape.radius = 0.3
		q.shape.height = 1.6
		q.transform.origin = p + Vector3.UP * 0.95
		q.collision_mask = 1 | 2
		q.exclude = [npc.get_rid(), g.player.get_rid()]
		return sp.intersect_shape(q, 1).is_empty()
	var hechas := 0
	var antes_no := 0
	for it in 4000:
		var s: Dictionary = sitios[randi() % sitios.size()]
		var y := float(s.get("y", 0.0))
		var pj := Vector3(float(s.c[0]) + randf_range(-3, 3), y, float(s.c[1]) + randf_range(-3, 3))
		var an := randf() * TAU
		var pe := pj + Vector3(cos(an), 0, sin(an)) * randf_range(7.5, 11.0)
		if not libre.call(pj) or not libre.call(pe):
			continue
		var ojo := pj + Vector3.UP * 1.6
		if not sp.intersect_ray(PhysicsRayQueryParameters3D.create(ojo + Vector3.DOWN * 0.15, pe + Vector3.UP * 1.2, 1 | 16)).is_empty():
			var lado := (pe - ojo).cross(Vector3.UP).normalized() * 0.24
			var ve := 0
			for q in [pe + Vector3.UP * 1.65, pe + lado + Vector3.UP * 1.3, pe - lado + Vector3.UP * 1.3]:
				ve += int(sp.intersect_ray(PhysicsRayQueryParameters3D.create(ojo, q, 1 | 16)).is_empty())
			if ve == 0:
				continue
			g.player.global_position = pj
			npc.global_position = pe
			var d := pe - pj
			npc.aim_dir = -Vector2(d.x, -d.z).normalized()
			g.player.aim_dir = Vector2(d.x, -d.z).normalized().rotated(-0.3)      # el rival, a la izquierda del arma
			g.player.pitch = 0.0
			npc.velocity = Vector3.ZERO
			for i in 50:
				npc.global_position = pe
				g.player.global_position = pj
				await get_tree().physics_frame
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			im.save_png("%s/%d.png" % [a[0], hechas])
			var c2 := Vector2i(get_viewport().get_camera_3d().unproject_position(pe + Vector3.UP * 1.1)) - Vector2i(110, 110)
			var rec := im.get_region(Rect2i(c2, Vector2i(220, 220)).intersection(Rect2i(Vector2i.ZERO, im.get_size())))
			rec.save_png("%s/r%d.png" % [a[0], hechas])
			print("foto %d: a %.1f m, visible %s, asoma %s" % [hechas, d.length(), npc.visible, npc.get_meta("asoma", false)])
			hechas += 1
			if hechas >= 5:
				break
	get_tree().quit()
