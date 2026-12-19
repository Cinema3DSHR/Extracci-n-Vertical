extends Node
## LAB-02 jugado de verdad (1.ª y 3.ª persona): fotos y conteo de zonas cargadas en cada toma, para revisar la carga por cercanía y campo visual.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 tests/lab_juego.tscn -- <carpeta>
const GameS := preload("res://systems/core/c90_game.gd")
const LabMap := preload("res://systems/map/laboratorio_map.gd")
const Opt := preload("res://systems/map/c90_options.gd")
func _shot(out: String, name: String, g) -> void:
	for k in 45:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("%s: zonas=%d actual=%s y=%.2f" % [name, g.map.cargadas, g.map.zona_actual, g.player.global_position.y])
func _poner(g, p: Vector3, yaw_deg: float) -> void:
	g.player.global_position = p
	var y := deg_to_rad(yaw_deg)
	g.player.aim_dir = Vector2(sin(y), cos(y))
func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	Opt.load_opts()
	var g = GameS.new()
	g.map_script = LabMap
	g.map_estilo = "laboratorio"
	add_child(g)
	await get_tree().create_timer(1.0).timeout
	g.controller.set_physics_process(false)
	if OS.get_cmdline_user_args().size() > 1 and OS.get_cmdline_user_args()[1] == "arma":
		await _fotos_arma(out, g)
		get_tree().quit()
		return
	for v in [1, 2]:
		g._aplicar_vista(v)
		var n := "tp" if v == 1 else "pp"
		_poner(g, Vector3(37, 0, 15), 270)      # galería mirando al oeste (−x)
		await _shot(out, n + "_galeria_oeste", g)
		_poner(g, Vector3(37, 0, 15), 90)
		await _shot(out, n + "_galeria_este", g)
		_poner(g, Vector3(37, 4.6, 5.5), 270)   # puente
		await _shot(out, n + "_puente", g)
		_poner(g, Vector3(37, -4.6, 24.7), 270) # túnel
		await _shot(out, n + "_tunel", g)
	for v in [1, 2]:
		g._aplicar_vista(v)
		for pdeg in [35.0, -30.0]:
			_poner(g, Vector3(37, 0, 15), 270)
			g.player.pitch = deg_to_rad(pdeg)
			await _shot(out, "%s_pitch_%d" % ["tp" if v == 1 else "pp", int(pdeg)], g)
		g.player.pitch = 0.0
	# puertas que tapaban la pizarra y los trajes amarillos (P1), subsuelo y escalera de abajo, inclinarse con la cámara
	g._aplicar_vista(2)
	_poner(g, Vector3(20, 4.6, 14.5), 0)
	await _shot(out, "pp_puerta_genetica", g)
	_poner(g, Vector3(3, 4.6, 15.0), 0)
	await _shot(out, "pp_puerta_escalera", g)
	_poner(g, Vector3(10, -4.6, 18), 90)
	await _shot(out, "pp_subsuelo", g)
	_poner(g, Vector3(1.3, -4.6, 17.5), 180)
	await _shot(out, "pp_escalera_abajo", g)
	for v in [2, 1]:
		g._aplicar_vista(v)
		_poner(g, Vector3(37, 0, 15), 270)
		g._inclinar(-1)
		g.player.lean_in = -1.0
		await _shot(out, "%s_inclinado_izq" % ("pp" if v == 2 else "tp"), g)
		g._inclinar(0)
		g.player.lean_in = 0.0
	g._aplicar_vista(1)
	_poner(g, Vector3(1.3, -4.6, 15.6), 0)
	g.player.inp.move = Vector2(0, 1)
	for k in 100:
		await get_tree().physics_frame
	g.player.inp.move = Vector2(0, 1)
	await _shot(out, "escalera_subiendo", g)
	g._toggle_panel()
	await _shot(out, "panel_opciones", g)
	g._toggle_panel()
	Opt.vista = 0                      # no dejar la vista guardada en 1.ª persona (afectaría a las otras pruebas)
	Opt.save()
	get_tree().quit()

## Sólo el arma (textura propia del M4): 1.ª persona, 3.ª persona con el fusil y 3.ª con la pistola (el fusil va a la espalda).
func _fotos_arma(out: String, g) -> void:
	g._aplicar_vista(2)
	_poner(g, Vector3(37, 0, 15), 270)
	await _shot(out, "arma_pp", g)
	g.player.pitch = deg_to_rad(-20)
	await _shot(out, "arma_pp_abajo", g)
	g.player.pitch = 0.0
	g._aplicar_vista(1)
	await _shot(out, "arma_tp", g)
	_poner(g, Vector3(37, 0, 15), 0)
	await _shot(out, "arma_tp_costado", g)
	g.player.equip_now("secondary")
	await _shot(out, "arma_tp_pistola", g)
	_poner(g, Vector3(37, 0, 15), 270)
	await _shot(out, "arma_tp_pistola_atras", g)
	g.player.equip_now("primary")
	Opt.vista = 0
	Opt.save()
