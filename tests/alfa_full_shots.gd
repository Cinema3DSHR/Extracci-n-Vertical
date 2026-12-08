extends Node
## Fotos del mapa Alfa Full (o de la Torre Alfa para comparar). Uso:
##   xvfb-run -a -s "-screen 0 1600x720x24" godot --path . --rendering-driver opengl3 tests/alfa_full_shots.tscn -- <carpeta> [alfa_full|torre] [piso:x ...]
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	var g := Game.new()
	g.map_id = a[1] if a.size() > 1 else "alfa_full"
	add_child(g)
	await _w(30)
	g.controller.set_physics_process(false)
	for e in g.tower.enemies:
		for c in e.get_children():
			if c is BotBrain:
				c.set_physics_process(false)
	var spots: Array = a.slice(2) if a.size() > 2 else ["0:5", "0:26", "1:16", "1:44", "2:8", "2:42", "3:22", "4:36", "5:48"]
	for sp in spots:
		var f := int(str(sp).get_slice(":", 0))
		var x := float(str(sp).get_slice(":", 1))
		g.player.global_position = Vector3(x, f * 4.5 + 0.1, 0)
		g.player.velocity = Vector3.ZERO
		g.reveal_all_near(g.player.global_position)
		await _w(45)
		get_viewport().get_texture().get_image().save_png(out.path_join("%s_f%d_%d.png" % [g.map_id, f, int(x)]))
	print("ALFA OK enemigos=", g.tower.enemies.size(), " props=", g.tower.stats.props, " tris=", g.tower.stats.tris_static,
		" dibujos=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	get_tree().quit()
func _w(n: int) -> void:
	for i in n:
		await get_tree().process_frame
