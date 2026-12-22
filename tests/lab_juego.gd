extends Node
## LAB-02 jugado de verdad (cámara táctica en 3.ª persona): fotos y conteo de zonas cargadas en cada toma, para revisar la carga por cercanía y campo visual.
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
	_poner(g, Vector3(37, 0, 15), 270)      # galería mirando al oeste (−x)
	await _shot(out, "tp_galeria_oeste", g)
	_poner(g, Vector3(37, 0, 15), 90)
	await _shot(out, "tp_galeria_este", g)
	_poner(g, Vector3(37, 4.6, 5.5), 270)   # puente
	await _shot(out, "tp_puente", g)
	_poner(g, Vector3(37, -4.6, 24.7), 270) # túnel
	await _shot(out, "tp_tunel", g)
	for pdeg in [35.0, -30.0]:
		_poner(g, Vector3(37, 0, 15), 270)
		g.player.pitch = deg_to_rad(pdeg)
		await _shot(out, "tp_pitch_%d" % int(pdeg), g)
	g.player.pitch = 0.0
	# cámara táctica: apuntar, hombro izquierdo, inclinarse
	_poner(g, Vector3(37, 0, 15), 270)
	g._btn_ads.button_pressed = true
	await _shot(out, "tp_apuntando", g)
	g._toggle_shoulder()
	await _shot(out, "tp_apuntando_hombro_izq", g)
	g._btn_ads.button_pressed = false
	await _shot(out, "tp_hombro_izq", g)
	g._toggle_shoulder()
	g._inclinar(-1)
	g.player.lean_in = -1.0
	await _shot(out, "tp_inclinado_izq", g)
	g._inclinar(0)
	g.player.lean_in = 0.0
	_poner(g, Vector3(1.3, -4.6, 15.6), 0)
	g.player.inp.move = Vector2(0, 1)
	for k in 100:
		await get_tree().physics_frame
	g.player.inp.move = Vector2(0, 1)
	await _shot(out, "escalera_subiendo", g)
	g._toggle_panel()
	await _shot(out, "panel_opciones", g)
	g._toggle_panel()
	get_tree().quit()

## Sólo el arma (textura propia del M4): con el fusil y con la pistola (el fusil va a la espalda).
func _fotos_arma(out: String, g) -> void:
	_poner(g, Vector3(37, 0, 15), 270)
	await _shot(out, "arma_tp", g)
	_poner(g, Vector3(37, 0, 15), 0)
	await _shot(out, "arma_tp_costado", g)
	g.player.equip_now("secondary")
	await _shot(out, "arma_tp_pistola", g)
	_poner(g, Vector3(37, 0, 15), 270)
	await _shot(out, "arma_tp_pistola_atras", g)
	g.player.equip_now("primary")
