extends Node
## Capturas de las cámaras de primera y tercera persona en la Hacienda + comprobación de suavidad: compara el movimiento cuadro a cuadro de
## la cámara y del arma con el del operador caminando (sin saltos: ningún cuadro se mueve mucho más que el promedio).
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 tests/vista_shots.tscn -- <carpeta>
const GameS := preload("res://systems/core/c90_game.gd")
const HMap := preload("res://systems/map/hacienda_map.gd")
const Opt := preload("res://systems/map/c90_options.gd")
func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	Opt.load_opts()
	var g = GameS.new()
	g.map_script = HMap
	g.map_estilo = "nocturno"
	add_child(g)
	await get_tree().create_timer(1.0).timeout
	g.player.global_position = Vector3(31.0, 0.0, 46.0)
	g.player.aim_dir = Vector2(0, 1)
	for v in [1, 2]:
		g._aplicar_vista(v)
		for k in 200:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/vista_%d_quieto.png" % [out, v])
		# caminar hacia adelante y medir los pasos de cámara y arma por cuadro (tiempo real del motor, sin render en software lento: physics a 60)
		var cam_d := []
		var w_d := []
		var pc: Vector3 = g.camera.global_position
		var pw: Vector3 = g.player.weapon().model.global_position if g.player.weapon() else Vector3.ZERO
		Input.action_press("move_up", 0.7)
		for k in 90:
			await get_tree().process_frame
			var c: Vector3 = g.camera.global_position
			cam_d.append(c.distance_to(pc))
			pc = c
			if g.player.weapon():
				var wp: Vector3 = g.player.weapon().model.global_position
				w_d.append(wp.distance_to(pw))
				pw = wp
		Input.action_release("move_up")
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/vista_%d_caminando.png" % [out, v])
		print("VISTA ", v, " camara paso medio=", snappedf(_media(cam_d), 0.0001), " max=", snappedf(cam_d.max(), 0.0001), " · arma medio=", snappedf(_media(w_d), 0.0001), " max=", snappedf(w_d.max(), 0.0001))
	g._aplicar_vista(0)
	get_tree().quit()
func _media(a: Array) -> float:
	var s := 0.0
	for x in a:
		s += float(x)
	return s / maxf(a.size(), 1)
