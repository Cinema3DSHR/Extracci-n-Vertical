extends Node
## Láser pegado al cañón y vista corrida en el paso lateral (1.ª y 3.ª persona). Fotos + números:
##   · distancia en pantalla entre el arranque del haz y la boca del arma DIBUJADA (debe ser ~0 cuando el haz se ve)
##   · corrimiento lateral de la cámara al caminar de costado despacio (no al correr)
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 tests/laser_shots.tscn -- <carpeta> [arma]
const GameS := preload("res://systems/core/c90_game.gd")
const LabMap := preload("res://systems/map/laboratorio_map.gd")
const Opt := preload("res://systems/map/c90_options.gd")
var g
var p
var peor := 0.0
func _shot(out: String, name: String, frames := 20, giro := 0.0) -> void:
	for k in frames:
		if giro != 0.0:
			p.aim_dir = (p.aim_dir as Vector2).rotated(giro)
		await RenderingServer.frame_post_draw
		_medir()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("FOTO %s  láser=%s  desfase_px=%.1f  cam_lado=%.3f  gait=%s" % [name, p.laser.visible, _desfase(), _cam_lado(), p.gait])

func _desfase() -> float:
	var cam := get_viewport().get_camera_3d()
	var w = p.weapon()
	if w == null or not p.laser.visible:
		return -1.0
	var lx: Transform3D = p.laser.global_transform
	var inicio: Vector3 = lx.origin - lx.basis.z * 0.5          # el haz es una caja de 1 m escalada en z: su punta trasera
	var wx: Transform3D = w.get_global_transform_interpolated()
	var boca: Vector3 = wx * w.muzzle
	# el haz puede arrancar adelante de la boca: se mide la distancia de la boca a la RECTA del haz, en pantalla
	var dir := (-lx.basis.z).normalized()
	var mas_cerca := inicio + dir * dir.dot(boca - inicio)
	return cam.unproject_position(boca).distance_to(cam.unproject_position(mas_cerca))

func _medir() -> void:
	var d := _desfase()
	if d > peor:
		peor = d

func _cam_lado() -> float:
	var cam := get_viewport().get_camera_3d()
	var r: Vector3 = cam.global_basis.x
	r.y = 0.0
	var base: Vector3 = p.get_global_transform_interpolated().origin
	return (cam.global_position - base).dot(r.normalized())

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var id: String = args[1] if args.size() > 1 else "m4a1"
	DirAccess.make_dir_recursive_absolute(out)
	Opt.load_opts()
	g = GameS.new()
	g.map_script = LabMap
	g.map_estilo = "laboratorio"
	add_child(g)
	await get_tree().create_timer(1.0).timeout
	g.controller.set_physics_process(false)
	p = g.player
	p.give_weapon("primary", id)
	p.equip_now("primary")
	for vista in [2, 1]:
		g._aplicar_vista(vista)
		var v := "1p" if vista == 2 else "3p"
		p.global_position = Vector3(37, 0, 15)
		p.aim_dir = Vector2(-1, 0)
		p.pitch = 0.0
		p.inp.move = Vector2.ZERO
		g._btn_ads.button_pressed = vista == 1
		await _shot(out, "%s_quieto" % v, 40)
		peor = 0.0
		await _shot(out, "%s_gira" % v, 25, 0.06)
		print("%s girando: peor desfase %.1f px" % [v, peor])
		p.aim_dir = Vector2(-1, 0)
		for lado in [["der", Vector2(0.55, 0)], ["izq", Vector2(-0.55, 0)]]:
			p.global_position = Vector3(37, 0, 15)
			p.inp.move = lado[1]
			peor = 0.0
			await _shot(out, "%s_costado_%s" % [v, lado[0]], 45)
			print("%s costado %s: peor desfase %.1f px  vel=%s" % [v, lado[0], peor, p.velocity])
			p.inp.move = Vector2.ZERO
			await _shot(out, "_", 40)
		p.global_position = Vector3(37, 0, 15)
		p.inp.move = Vector2(1, 0)
		peor = 0.0
		await _shot(out, "%s_corre_costado" % v, 30)
		print("%s corre de costado: peor desfase %.1f px" % [v, peor])
		p.inp.move = Vector2(0, 1)
		await _shot(out, "%s_corre" % v, 30)
		p.inp.move = Vector2(0, 0.6)
		peor = 0.0
		await _shot(out, "%s_camina_gira" % v, 30, -0.04)
		print("%s camina girando: peor desfase %.1f px" % [v, peor])
		p.inp.move = Vector2.ZERO
		await _shot(out, "_", 30)
	Opt.vista = 0
	Opt.save()
	get_tree().quit()
