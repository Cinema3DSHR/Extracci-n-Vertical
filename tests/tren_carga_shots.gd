extends Node
## TREN DE CARGA en el juego: las tomas del mapa, una miniatura de cada tipo de vagón (systems/ui/fotos/tren_carga_v_*), el túnel en marcha y la partida.
##   xvfb-run -a -s "-screen 0 1600x720x24" godot --path . --rendering-driver opengl3 --resolution 1600x720 tests/tren_carga_shots.tscn -- <carpeta>
const GameS := preload("res://systems/core/c90_game.gd")
var out := ""
var g
var cam: Camera3D

func _w(n: int) -> void:
	for k in n:
		await get_tree().process_frame

func _foto(n: String) -> void:
	await _w(3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])

func _armar(modo: String, var_: String, n: int) -> void:
	if g != null:
		g.queue_free()
		await _w(3)
	g = GameS.new()
	g.map_script = preload("res://systems/map/cual.gd").de("tren_carga")
	g.map_estilo = "mapa"
	g.map_id = "tren_carga"
	g.map_variante = var_
	g.modo = modo
	g.modo_n = n
	add_child(g)
	if not g.armada:
		await g.lista
	g.partida.sin_premio = true
	await _w(20)

func _desde(a: Vector3, m: Vector3, fov: float) -> void:
	cam.global_position = a
	cam.look_at(m)
	cam.fov = fov
	cam.make_current()

func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	await _armar("toma", "_8a", 4)
	await _foto("juego_toma")
	print("DIBUJOS ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " · triángulos ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	await _w(90)
	await _foto("juego_toma_2")
	g.partida.set_process(false)
	g.partida.set_physics_process(false)
	g.controller.set_physics_process(false)
	g.set_process(false)
	g.camera.set_process(false)
	for c in g.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	for c in g.find_children("*", "Node3D", true, false):                # marcas de los objetivos y nombres
		if c is Sprite3D or c is Label3D:
			c.visible = false
	for b in g.partida.gente:
		b.a.visible = false
	g.player.global_position = Vector3(0, -60, 0)                 # los brazos propios, fuera de la foto
	await _w(10)
	cam = Camera3D.new()
	cam.near = 0.05
	add_child(cam)
	var d: Dictionary = g.map.d
	for f in d.fotos:
		_desde(Vector3(f.cam[0], f.cam[1], f.cam[2]), Vector3(f.mira[0], f.mira[1], f.mira[2]), rad_to_deg(2.0 * atan(18.0 * 9.0 / 16.0 / f.lente)))
		await _foto("mapa_" + f.n)
	for i in d.vagones.size():
		var x: float = float(d.x0) + float(d.paso) * i
		_desde(Vector3(x + 0.9, 4.6, 4.2), Vector3(x + 12.0, 0.6, -1.6), 62.0)
		await _foto("v_" + str(d.vagones[i]))
	for k in 3:                                                     # el túnel por una puerta lateral
		_desde(Vector3(-70.0, 1.7, 0.0), Vector3(-70.0, 1.7, 6.0), 70.0)
		await _foto("tunel_%d" % k)
	print("FIN TREN")
	get_tree().quit()
