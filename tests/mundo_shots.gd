extends Node
## Fotos de MERIDIANO dentro del juego, por sector: la cámara a la altura de los ojos en los puntos de foto de cada módulo (los mismos que usa el horneado), con los sectores
## vecinos puestos, sin HUD.   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 960x540 tests/mundo_shots.tscn -- <carpeta> <sector[,sector…]|sector@x:y:z:mirax:miray:miraz (dentro del sector)|lugar:x:y:z:mirax:miray:miraz>
const GameS := preload("res://systems/core/c90_game.gd")
var g
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(a[0])
	seed(5)
	g = GameS.new()
	g.map_script = load("res://systems/torre/mundo_map.gd")
	g.map_estilo = "mapa"
	g.map_id = "nightfall"
	g.map_variante = "29:5"
	g.modo = "incursion"
	g.modo_n = 0
	add_child(g)
	g.partida.sin_premio = true
	g.controller.set_physics_process(false)
	g.partida.set_process(false)
	for n in g.npcs:
		n.visible = false
	var cam := Camera3D.new()
	cam.fov = 78
	cam.near = 0.05
	add_child(cam)
	var l := []                                              # [nombre, ojo, mira]
	for id in a[1].split(","):
		if id.contains("@"):                                    # sector@x:y:z:mirax:miray:miraz, medido dentro del sector
			var q := id.get_slice("@", 1).split(":")
			var xf: Transform3D = g.map._por[id.get_slice("@", 0)].xf
			l.append([id.get_slice("@", 0) + "_en_%d" % l.size(), xf * Vector3(float(q[0]), float(q[1]), float(q[2])), xf * Vector3(float(q[3]), float(q[4]), float(q[5]))])
			continue
		if id.contains(":"):
			var q := id.split(":")
			l.append([q[0], Vector3(float(q[1]), float(q[2]), float(q[3])), Vector3(float(q[4]), float(q[5]), float(q[6]))])
			continue
		var s = g.map._por.get(id)
		if s == null:
			print("no está ", id)
			continue
		for f in JSON.parse_string(FileAccess.get_file_as_string("res://assets/mapas/nf_%s/mapa.json" % s.mod.id)).get("fotos", []):
			var o: Array = f.cam
			var m: Array = f.mira
			l.append([id + "_" + str(f.n), s.xf * Vector3(o[0], o[1], o[2]), s.xf * Vector3(m[0], m[1], m[2])])
	for q in l:
		var pie: Vector3 = g.map.nav.punto(g.map.nav.cerca(q[1] - Vector3(0, 1.6, 0)))
		g.player.global_position = pie + Vector3.UP * 0.05
		g.player.velocity = Vector3.ZERO
		g.map.set_focus(pie)
		g.map.enfocar(g.map.piso_de(pie.y), true)
		g.player.visible = false
		if g.brazos is Node3D:
			g.brazos.visible = false
		for b in g.partida.gente:
			b.a.visible = false
		if OS.get_environment("LUZ") != "":                    # todo prendido (fotos del menú)
			for e in g.map.insts:
				for i in e.on.size():
					e.on[i] = 1
					e.luz[i] = Vector4(1, 1, 1, 1)
				g.map._repintar(e)
		g.hud_layer.visible = false
		cam.global_position = q[1]
		cam.look_at(q[2])
		for _i in 10:
			for w in g.player.weapons.values():
				w.visible = false
			g.camera.current = false
			cam.make_current()
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.save_jpg("%s/%s.jpg" % [a[0], q[0]], 0.9)
		if OS.get_environment("QUE") != "":                    # qué se dibuja: dibujos y triángulos por rama (lo que está en cuadro)
			var c := {}
			for mi in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
				if not mi.is_visible_in_tree() or not _en_cuadro(cam, mi):
					continue
				var k := str(get_path_to(mi)).get_slice("/", 1) + "/" + str(get_path_to(mi)).get_slice("/", 2) + "/" + str(get_path_to(mi)).get_slice("/", 3)
				var ms: Mesh = mi.mesh if mi is MeshInstance3D else (mi.multimesh.mesh if mi is MultiMeshInstance3D and mi.multimesh else null)
				var v: Array = c.get_or_add(k, [0, 0])
				v[0] += 1
				for z in (ms.get_surface_count() if ms else 0):
					var a_: Array = ms.surface_get_arrays(z)
					v[1] += (a_[Mesh.ARRAY_INDEX].size() if a_[Mesh.ARRAY_INDEX] != null else a_[0].size()) / 3 * (mi.multimesh.instance_count if mi is MultiMeshInstance3D else 1)
			for k in c:
				if not k.begins_with("FxPool"):
					print("   ", k, " ", c[k])
		print(q[0], " dibujos ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tri ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " · armados ", g.map._montados.size(), " · ", snappedf(g.map.mb, 0.1), " MB")
	get_tree().quit()

func _en_cuadro(cam: Camera3D, mi: GeometryInstance3D) -> bool:
	var b := mi.global_transform * mi.get_aabb()
	for p in cam.get_frustum():
		if range(8).all(func(i): return p.is_point_over(b.get_endpoint(i))):
			return false
	return true
