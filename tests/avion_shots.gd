extends Node
## El avión jugado de verdad: TOMA atacando y defendiendo (con la pantalla del modo), el mar de nubes que corre hacia la cola, las balizas y los sonidos.
##   xvfb-run -a -s "-screen 0 1600x720x24" godot --path . --rendering-driver opengl3 --resolution 1600x720 tests/avion_shots.tscn -- <carpeta>
const GameS := preload("res://systems/core/c90_game.gd")
var out := ""
var g

func _w(n: int) -> void:
	for k in n:
		await get_tree().process_frame

func _foto(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [out, n], 0.92)

func _armar(bando: String) -> void:
	if g != null:
		g.queue_free()
		await _w(3)
	g = GameS.new()
	g.map_script = preload("res://systems/map/cual.gd").de("avion")
	g.map_estilo = "mapa"
	g.map_id = "avion"
	g.modo = "toma"
	g.modo_n = 5
	g.reglas = {"bando": bando}
	add_child(g)
	if not g.armada:
		await g.lista
	g.partida.sin_premio = true
	await _w(20)

func _mirar(p: Vector3, rumbo: float) -> void:
	g.player.global_position = p
	g.player.aim_dir = Vector2(sin(deg_to_rad(rumbo)), cos(deg_to_rad(rumbo)))
	await _w(12)

func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	await _armar("ataque")
	await _foto("1_ataque_salida")
	var vu = g.map.get_node_or_null("Vuelo")
	print("VUELO ", vu != null, " · hijos ", vu.get_children().map(func(h): return [h.name, h.playing if h is AudioStreamPlayer3D else "-"]) if vu else [])
	await _w(150)
	await _foto("2_ataque_avance")
	g.partida.set_process(false)
	g.partida.set_physics_process(false)
	g.controller.set_physics_process(false)
	await _mirar(Vector3(-29.5, g.player.global_position.y, 0), 270.0)
	await _foto("3_nubes_a")
	await get_tree().create_timer(1.0).timeout
	await _foto("3_nubes_b")
	await _mirar(Vector3(-6.0, 0.0, 0.0), 90.0)
	await _foto("4_baliza_a")
	await get_tree().create_timer(0.9).timeout
	await _foto("4_baliza_b")
	print("DIBUJOS ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " · triángulos ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	await _armar("defensa")
	await _foto("5_defensa_salida")
	print("FIN AVION")
	get_tree().quit()
