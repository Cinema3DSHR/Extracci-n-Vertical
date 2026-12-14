extends Node
## C90 horneado: capturas con distintas inclinaciones de cámara.   xvfb-run -a -s "-screen 0 1600x720x24" godot --path . --rendering-driver opengl3 tests/c90_inclinada.tscn -- <carpeta>
func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var g = load("res://systems/core/c90_game.gd").new()
	add_child(g)
	await _w(60)
	print("horneado=", g.map.baked, " regiones=", g.map.loaded_count())
	g.controller.set_physics_process(false)
	g.player.global_position = Vector3(10.0, 0, 11.0)
	g.player.aim_dir = Vector2(0, 1)
	for t in [90.0, 75.0, 65.0]:
		var Opt = load("res://systems/map/c90_options.gd")
		Opt.tilt = t
		await _w(90)
		get_viewport().get_texture().get_image().save_png(out.path_join("tilt_%d.png" % int(t)))
		print("tilt ", t, " regiones=", g.map.loaded_count(), " dibujos=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	get_tree().quit()
func _w(n: int) -> void:
	for i in n:
		await get_tree().process_frame
