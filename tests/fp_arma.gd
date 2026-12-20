extends Node
## 1.ª persona con el arma: quieto, caminando, corriendo, apuntando por la mira, cambio de hombro, inclinarse y recarga (fotos para revisar
## que no se vea el interior del arma y que la mira quede alineada).
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 tests/fp_arma.tscn -- <carpeta> [arma ...]
const GameS := preload("res://systems/core/c90_game.gd")
const LabMap := preload("res://systems/map/laboratorio_map.gd")
const Opt := preload("res://systems/map/c90_options.gd")
var g
func _shot(out: String, name: String, frames := 20) -> void:
	for k in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	Opt.load_opts()
	g = GameS.new()
	g.map_script = LabMap
	g.map_estilo = "laboratorio"
	add_child(g)
	await get_tree().create_timer(1.0).timeout
	g.controller.set_physics_process(false)
	g._aplicar_vista(2)
	var p = g.player
	var armas: Array = args.slice(1) if args.size() > 1 else ["m4a1"]
	for id in armas:
		if p.weapon() == null or p.weapon().id != id:
			p.give_weapon("primary", id)
			p.equip_now("primary")
		p.global_position = Vector3(37, 0, 15)
		p.aim_dir = Vector2(-1, 0)
		p.pitch = 0.0
		p.inp.move = Vector2.ZERO
		g._btn_ads.button_pressed = false
		await _shot(out, "%s_quieto" % id, 40)
		await _lado(out, "%s_quieto_lado" % id, p)
		for i in 3:
			p.global_position = Vector3(37, 0, 15)
			p.inp.move = Vector2(-0.6, 0)
			await _shot(out, "%s_camina_%d" % [id, i], 9 + i * 7)
		for i in 3:
			p.global_position = Vector3(37, 0, 15)
			p.inp.move = Vector2(-1, 0)
			await _shot(out, "%s_corre_%d" % [id, i], 9 + i * 7)
		p.inp.move = Vector2.ZERO
		p.global_position = Vector3(37, 0, 15)
		g._btn_ads.button_pressed = true
		await _shot(out, "%s_mira" % id, 50)
		await _lado(out, "%s_mira_lado" % id, p)
		p.inp.move = Vector2(-0.6, 0)
		await _shot(out, "%s_mira_camina" % id, 12)
		p.inp.move = Vector2.ZERO
		g._btn_ads.button_pressed = false
		await _shot(out, "_", 30)
		# recarga de emergencia (cargador vacío): se tiene que ver el cargador salir y el nuevo entrar
		var w = p.weapon()
		w.mag = 0
		w.start_reload()
		for i in 7:
			await _shot(out, "%s_recarga_%d" % [id, i], 8)
		await get_tree().create_timer(2.5).timeout
	Opt.vista = 0
	Opt.save()
	get_tree().quit()

## Toma de control desde afuera (costado y un poco adelante) con la misma pose: para ver brazos y arma respecto de la cámara.
func _lado(out: String, name: String, p) -> void:
	var main := get_viewport().get_camera_3d()
	var c := Camera3D.new()
	add_child(c)
	var eye: Vector3 = main.global_position
	var f: Vector3 = -main.global_basis.z
	var r: Vector3 = main.global_basis.x
	c.global_position = eye + r * 0.9 + f * 0.35 + Vector3.UP * 0.1
	c.look_at(eye + f * 0.3 + Vector3.DOWN * 0.15, Vector3.UP)
	c.fov = 50.0
	c.near = 0.02
	c.current = true
	p.vista_1p = true
	await _shot(out, name, 2)
	main.current = true
	c.queue_free()
