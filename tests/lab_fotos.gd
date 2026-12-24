extends Node
## Fotos de LAB-02 para el menú (el mapa ya horneado visto por una cámara suelta, sin personajes ni interfaz):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 tests/lab_fotos.tscn -- <carpeta>
const T := [["nucleo", Vector3(24.8, 2.2, 13.0), Vector3(37, 0.9, 16.0), 72.0], ["analisis", Vector3(10.8, 2.5, 18.8), Vector3(20, 0.4, 27), 75.0],
	["servidores", Vector3(0.8, 2.3, 9.2), Vector3(7, 0.8, 1.5), 75.0], ["puente", Vector3(24.6, 6.6, 7.5), Vector3(44, 5.2, 5.0), 72.0],
	["tunel", Vector3(25.0, -2.7, 26.8), Vector3(44, -3.7, 24.4), 74.0], ["maquinas", Vector3(10, -2.2, 9.2), Vector3(20, -4.0, 3), 76.0],
	["esclusa", Vector3(16.8, 2.4, 1.0), Vector3(21, 0.6, 16), 76.0], ["genetica", Vector3(10.8, 7.1, 29.2), Vector3(21, 5.0, 20), 76.0],
	["nucleo2", Vector3(31.8, 2.4, 9.3), Vector3(41, 0.7, 20.5), 78.0], ["control", Vector3(9.3, 6.9, 0.8), Vector3(2, 5.2, 9), 76.0]]
func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var g = load("res://systems/core/c90_game.gd").new()
	g.map_script = load("res://systems/map/laboratorio_map.gd")
	g.map_estilo = "laboratorio"
	add_child(g)
	g.hud_layer.visible = false
	var cam := Camera3D.new()
	cam.near = 0.05
	add_child(cam)
	for i in 30: await get_tree().process_frame
	for a in get_tree().get_nodes_in_group("actors"):
		a.process_mode = Node.PROCESS_MODE_DISABLED
		a.visible = false
	g.camera.set_process(false)
	g.camera.set_physics_process(false)
	cam.make_current()
	for t in T:
		cam.fov = t[3]
		cam.keep_aspect = Camera3D.KEEP_WIDTH
		g.map.set_focus(Vector3(t[1].x, t[1].y - 1.5, t[1].z))
		cam.look_at_from_position(t[1], t[2])
		for i in 25:
			cam.make_current()
			await get_tree().process_frame
		for a in get_tree().get_nodes_in_group("actors"): a.visible = false
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_webp(out + "/foto_laboratorio_%s.webp" % t[0], true, 0.92)
		print("FOTO ", t[0])
	get_tree().quit()
