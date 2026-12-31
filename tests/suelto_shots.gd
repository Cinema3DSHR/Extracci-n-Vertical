extends Node
## FOTOS Y COSTO DE UN MAPA SUELTO: gente a la vista a distancias fijas, y desde arriba. Con «portada», las fotos del menú (sin arma).
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 tests/suelto_shots.tscn -- <carpeta> <mapa>
const GameS := preload("res://systems/core/c90_game.gd")
var g
func _w(n: int) -> void:
	for i in n: await get_tree().process_frame
func _foto(r: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(r, 0.93)

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(a[0])
	seed(4)
	g = GameS.new()
	g.map_script = preload("res://systems/map/cual.gd").de(a[1])
	g.map_estilo = "mapa"
	g.map_id = a[1]
	g.modo = "duelo"
	g.modo_n = 5
	add_child(g)
	if not g.armada: await g.lista
	g.partida.sin_premio = true
	await _w(10)
	g.partida.set_process(false); g.partida.set_physics_process(false); g.controller.set_physics_process(false)
	g.hud_layer.visible = false
	var otros := []
	for x in g.partida.gente:
		if x != g.partida.yo:
			x.a.process_mode = Node.PROCESS_MODE_DISABLED
			x.a.visible = false
			x.a.global_position.y = -60.0
			otros.append(x.a)
	for v in [["base", Vector3(-15.6, 0, 3.4), 90.0], ["claro", Vector3(-3.6, 0, 0.6), 90.0], ["alto", Vector3(-9.0, 0, -8.8), 60.0], ["pila", Vector3(-10.4, 0, -5.4), 100.0]]:
		g.player.global_position = v[1]
		g.player.aim_dir = Vector2(sin(deg_to_rad(v[2])), -cos(deg_to_rad(v[2]))).normalized() * Vector2(1, -1)
		await _w(12)
		var f: Vector3 = -g.camera.global_basis.z
		f = Vector3(f.x, 0, f.z).normalized()
		for i in 4:
			otros[i].visible = true
			otros[i].global_position = v[1] + f * [4.0, 7.0, 11.0, 15.0][i] + f.cross(Vector3.UP) * [1.2, -1.6, 2.0, -0.6][i]
		await _w(6)
		await _foto("%s/%s.jpg" % [a[0], v[0]])
		var t0 := Time.get_ticks_usec()
		await _w(20)
		print("MIDE ", v[0], " · dibujos ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " · triángulos ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " · ms acá %.1f" % ((Time.get_ticks_usec() - t0) / 20000.0), " · tapados ", otros.slice(0, 4).map(func(o): return load("res://systems/map/pastizal.gd").tapa(g.camera.global_position, o)))
	if g.get("brazos"): g.brazos.visible = false
	g.player.visible = false
	var c := Camera3D.new()
	c.fov = 58.0
	add_child(c)
	c.make_current()
	otros[0].global_position = Vector3(-1.5, 0, 0.6); otros[1].global_position = Vector3(3.8, 0, -3.4); otros[2].global_position = Vector3(-6, 0, 3.0); otros[3].global_position = Vector3(6.4, 0, 1.0)
	for v in [["portada", Vector3(-12.5, 3.3, 6.5), Vector3(2, 0.4, -2)], ["arriba", Vector3(-21, 15, 0), Vector3(-1, 0, 0)], ["claro_m", Vector3(-6.8, 1.6, 1.2), Vector3(4, 1.0, -1.0)]]:
		c.global_position = v[1]
		c.look_at(v[2])
		await _w(8)
		await _foto("%s/%s.jpg" % [a[0], v[0]])
	get_tree().quit()
