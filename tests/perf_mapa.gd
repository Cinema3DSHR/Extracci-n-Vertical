extends Node
## Mide (en el contenedor, llvmpipe: sólo sirve para COMPARAR mapas, no es el teléfono) milisegundos por cuadro y recursos de dibujo.
## xvfb-run -a -s "-screen 0 1600x720x24" godot --path . --rendering-driver opengl3 --resolution 1600x720 tests/perf_mapa.tscn -- <map_id> [x]
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var g := Game.new()
	g.map_id = a[0]
	add_child(g)
	for i in 40:
		await get_tree().process_frame
	g.controller.set_physics_process(false)
	for e in g.tower.enemies:
		for c in e.get_children():
			if c is BotBrain:
				c.set_physics_process(false)
	var x := float(a[1]) if a.size() > 1 else 16.0
	var mode := a[2] if a.size() > 2 else ""
	if mode == "sin_mosaicos" and g.tower.get("bake_view") != null:
		g.tower.bake_view.visible = false
	g.player.global_position = Vector3(x, 4.5 + 0.1, 0)
	g.reveal_all_near(g.player.global_position)
	for i in 60:
		await get_tree().process_frame
	var t0 := Time.get_ticks_usec()
	var n := 120
	for i in n:
		await get_tree().process_frame
	var ms := float(Time.get_ticks_usec() - t0) / 1000.0 / n
	var R := RenderingServer
	print("PERF %s %s · %.1f ms/cuadro · dibujos=%d objetos=%d primitivas=%d vram=%.0f MB · nodos=%d" % [a[0], mode, ms,
		R.get_rendering_info(R.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), R.get_rendering_info(R.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		R.get_rendering_info(R.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), R.get_rendering_info(R.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0,
		get_tree().get_node_count()])
	get_tree().quit()
