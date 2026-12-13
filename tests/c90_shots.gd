extends Node
## Fotos y comprobaciones del mapa C90 (vista cenital). Uso:
##   xvfb-run -a -s "-screen 0 1600x720x24" godot --path . --rendering-driver opengl3 tests/c90_shots.tscn -- <carpeta>
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0] if a.size() > 0 else "/tmp/c90"
	DirAccess.make_dir_recursive_absolute(out)
	var g = load("res://systems/core/c90_game.gd").new()
	add_child(g)
	await _w(40)
	g.controller.set_physics_process(false)
	get_viewport().get_texture().get_image().save_png(out.path_join("c90_inicio.png"))
	# caminar al recibidor y apuntar al norte
	g.player.global_position = Vector3(10.0, 0, 11.0)
	g.camera._p = Vector3(10, 13, 11)
	g.player.aim_dir = Vector2(0, 1)
	await _w(40)
	get_viewport().get_texture().get_image().save_png(out.path_join("c90_recibidor.png"))
	# disparar a un NPC: colocarse frente al del recibidor? usar el del salón norte
	var npc = g.npcs[0]
	var np: Vector3 = npc.global_position
	g.player.global_position = np + Vector3(0, 0, 5.0)
	g.player.velocity = Vector3.ZERO
	g.player.aim_dir = Vector2(0, 1)
	g.camera._p = g.player.global_position + Vector3(0, 13, 0)
	await _w(30)
	g.player.inp.fire = true
	g.player.inp.aim = Vector2(0, 1)
	for i in 120:
		await get_tree().physics_frame
		g.player.inp.fire = true
		if npc.is_dead():
			break
	g.player.inp.fire = false
	print("C90 NPC muerto=", npc.is_dead(), " abatidos=", g.kills, " colisiones=", g.map.solids)
	await _w(25)
	print("C90 killcam=", g.camera.kill_on, " escala_tiempo=", Engine.time_scale, " cam=", g.camera.global_position)
	get_viewport().get_texture().get_image().save_png(out.path_join("c90_muerte.png"))
	await _w(90)
	get_viewport().get_texture().get_image().save_png(out.path_join("c90_post.png"))
	print("C90 OK dibujos=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	get_tree().quit()
func _w(n: int) -> void:
	for i in n:
		await get_tree().process_frame
