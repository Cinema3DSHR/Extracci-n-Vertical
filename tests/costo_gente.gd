extends Node
## CUÁNTO CUESTA CADA RIVAL A LA VISTA (dueño 27/12/2026: «con varios rivales baja hasta 22 fps»): ocho parados enfrente, vestidos y armados.
##   sin pantalla (tiempo de procesador por rival):  godot --headless --fixed-fps 60 --path . tests/costo_gente.tscn
##   con pantalla (dibujos, triángulos y puntos):    xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 tests/costo_gente.tscn
## Los ms son de esta computadora: sirven para comparar una versión con otra, no dicen cuánto tarda el teléfono.
const GameS := preload("res://systems/core/c90_game.gd")
const DOT := preload("res://systems/modes/dotacion.gd")
const N := 8
var g
func _mide(n: int) -> float:                       # ms por cuadro, la mediana
	var l := []
	for i in n:
		var t := Time.get_ticks_usec()
		await get_tree().process_frame
		l.append((Time.get_ticks_usec() - t) / 1000.0)
	l.sort()
	return l[n / 2]
func _puntos() -> int:
	var n := 0
	for a in g.npcs:
		var m: Mesh = a.skel.get_node("oliver_cuerpo").mesh
		n += m.surface_get_array_len(0)
	return n / N
func _ready() -> void:
	seed(4)
	Engine.max_fps = 0
	preload("res://systems/map/c90_options.gd").load_opts()
	g = GameS.new()
	g.map_script = preload("res://systems/map/laboratorio_map.gd")
	g.map_estilo = "laboratorio"
	add_child(g)
	await get_tree().create_timer(0.5).timeout
	g.controller.set_physics_process(false)
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	g.npcs.clear()
	var p = g.player
	p.global_position = Vector3(41, 0, 15)
	p.aim_dir = Vector2(-1, 0)
	await _mide(30)
	var cero := await _mide(90)
	for i in N:
		g._spawn_npc({"n": str(i), "c": [36.0, 11.5 + i], "yaw": 90.0})
	for a in g.npcs:
		DOT.proteger_otro(a)
	await get_tree().create_timer(1.0).timeout
	if DisplayServer.get_name() == "headless":
		for k in 4:                                             # lo que cuesta según la distancia (segun_distancia.gd)
			for a in g.npcs:
				a._segun.fuerza = k
			await _mide(20)
			print("versión %d: %.3f ms por rival" % [k, (await _mide(150) - cero) / N])
		for a in g.npcs:
			a._segun.fuerza = 0
		await _mide(20)
		var todo := await _mide(150)
		for a in g.npcs:
			a.set_process(false)
			a.set_physics_process(false)
		var sin_guion := await _mide(120)
		var antes := sin_guion
		for k in g.npcs[0].skel.find_children("*", "SkeletonModifier3D", true, false).size():
			var que := ""
			for a in g.npcs:
				var m = a.skel.find_children("*", "SkeletonModifier3D", true, false)[k]
				que = "%s%s" % [m.get_script().resource_path.get_file() if m.get_script() else m.get_class(), "" if m.active else " (apagado)"]
				m.active = false
			var ya := await _mide(90)
			print("   %-24s %.3f ms por rival" % [que, (antes - ya) / N])
			antes = ya
		var sin_brazos := await _mide(120)
		for a in g.npcs:
			a.process_mode = Node.PROCESS_MODE_DISABLED
		var quieto := await _mide(120)
		print("PROCESADOR sin gente %.2f ms · por rival: %.3f (guion %.3f · brazos y manos %.3f · animación %.3f · lo demás %.3f)" % [cero, (todo - cero) / N, (todo - sin_guion) / N, (sin_guion - sin_brazos) / N, (sin_brazos - quieto) / N, (quieto - cero) / N])
	else:
		var v := get_viewport()
		g.set_process(false)
		g.set_physics_process(false)
		g.camera.set_process(false)
		g.camera.set_physics_process(false)
		var cam := Camera3D.new()
		cam.fov = 70
		add_child(cam)
		for d in [3.0, 6.0, 12.0, 20.0, 32.0]:
			cam.global_position = Vector3(36.0 + d, 1.5, 15)
			for i in 50:
				cam.current = true
				await get_tree().process_frame
			var r := []
			for ver in [false, true]:
				for a in g.npcs:
					a.visible = ver
				cam.global_position = Vector3(36.0 + d, 1.5, 15)
				cam.look_at_from_position(cam.global_position, Vector3(36.0, 1.0, 15))
				for i in 6:
					cam.current = true
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				r.append([v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME), v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)])
			if d == 6.0 and OS.get_cmdline_user_args().size() > 0: v.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
			print("a %2.0f m · por rival: %.1f dibujos · %d triángulos · %d puntos con huesos" % [d, (r[1][0] - r[0][0]) / float(N), (r[1][1] - r[0][1]) / N, _puntos()])
		cam.global_position = Vector3(42, 1.5, 15)
		cam.look_at_from_position(cam.global_position, Vector3(36.0, 1.0, 15))
		var o: Node3D = g.npcs[0]
		for x in g.npcs: x.visible = x == o
		for m in o.find_children("*", "VisualInstance3D", true, false):
			if not m.is_visible_in_tree(): continue
			var r := []
			for l in [m.layers, 0]:
				m.layers = l
				for i in 3:
					cam.current = true
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				r.append([v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME), v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)])
			if r[0][0] != r[1][0]:
				print("   %-60s %d dibujos · %d triángulos" % [str(o.get_path_to(m)).right(60), r[0][0] - r[1][0], r[0][1] - r[1][1]])
	print("COSTO listo")
	get_tree().quit()
