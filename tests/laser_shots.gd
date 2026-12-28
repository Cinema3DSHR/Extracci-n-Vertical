extends Node
## El haz del láser nace en el vidrio del aparato que se ve (3.ª y 1.ª persona) y vista corrida en el paso lateral. Fotos + números:
##   · distancia en pantalla entre el arranque del haz y el aparato DIBUJADO (falla si pasa de 6 px con el haz a la vista)
##   · corrimiento lateral de la cámara al caminar de costado despacio (no al correr)
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 tests/laser_shots.tscn -- <carpeta> [arma]
const GameS := preload("res://systems/core/c90_game.gd")
const LabMap := preload("res://systems/map/laboratorio_map.gd")
const Opt := preload("res://systems/map/c90_options.gd")
const PZ := preload("res://systems/actor/piezas.gd")
var g
var p
var peor := 0.0
var fallas := 0
var vistos := 0                  # cuadros medidos con el haz a la vista
const TOPE := 6.0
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
	var inicio: Vector3 = lx.origin + lx.basis.z * 0.5          # el haz es una caja de 1 m escalada en z, que mira hacia -z: arranca en +z
	var vidrio: Vector3 = p.brazos.sale_laser() if p.brazos != null and p.brazos.activo else w.get_global_transform_interpolated() * (w.get_meta("laser") as Vector3)
	return cam.unproject_position(vidrio).distance_to(cam.unproject_position(inicio))

func _peor(que: String) -> void:
	fallas += int(peor > TOPE)
	print("%s: peor desfase %.1f px en %d cuadros%s" % [que, peor, vistos, "   FALLA" if peor > TOPE else ""])
	vistos = 0

## En las 71 armas: el punto de donde sale el haz (los dos lados) tiene que estar sobre el vidrio del aparato que se dibuja, a menos de 1,2 cm de su malla.
func _vidrios() -> void:
	var n := 0
	var lejos := 0.0
	for id in Firearm.all_stats():
		var clase := str(Firearm.all_stats()[id].get("class", ""))
		var pz: Dictionary = PZ.limpias(id, {"laser": PZ.LASER.get(clase, "")})
		if not pz.has("laser"):
			continue
		for esp in [false, true]:
			var a: Dictionary = PZ.armar(id, pz, true)
			if esp:                                                       # en el hombro izquierdo las piezas de costado van al otro lado
				for c in a.costado:
					(c[0] as Node3D).transform = c[2]
			var punto = a.laser_i if esp and a.laser_i != null else a.laser
			var d := INF
			for mi in (a.n as Node3D).find_children("*", "MeshInstance3D", true, false):
				var x: Transform3D = mi.transform
				var q: Node = mi.get_parent()
				while q != a.n and q is Node3D:
					x = q.transform * x
					q = q.get_parent()
				for s in mi.mesh.get_surface_count():
					for v in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
						d = minf(d, (x * v).distance_to(punto))
			n += 1
			lejos = maxf(lejos, d)
			if d > 0.012:
				fallas += 1
				print("%s%s: el haz nace a %.1f mm del aparato   FALLA" % [id, " espejado" if esp else "", d * 1000.0])
			(a.n as Node).free()
	print("VIDRIO DEL LÁSER: %d aparatos, el peor a %.1f mm de su malla" % [n, lejos * 1000.0])
	if n < 40:
		fallas += 1

func _medir() -> void:
	var d := _desfase()
	vistos += int(d >= 0.0)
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
	p.dar_arma("primary", id, PZ.limpias(id, {"laser": PZ.LASER.get(str(Firearm.all_stats()[id].get("class", "")), "")}))
	p.equip_now("primary")
	_vidrios()
	for vista in [3, 1]:
		var v := "%dp" % vista
		Opt.vista = vista
		g._vista()
		p.global_position = Vector3(37, 0, 15)
		p.aim_dir = Vector2(-1, 0)
		p.pitch = 0.0
		p.inp.move = Vector2.ZERO
		await _shot(out, "%s_quieto" % v, 40)
		peor = 0.0
		await _shot(out, "%s_gira" % v, 25, 0.06)
		_peor("%s girando" % v)
		p.aim_dir = Vector2(-1, 0)
		for lado in [["der", Vector2(0.55, 0)], ["izq", Vector2(-0.55, 0)]]:
			p.global_position = Vector3(37, 0, 15)
			p.inp.move = lado[1]
			peor = 0.0
			await _shot(out, "%s_costado_%s" % [v, lado[0]], 45)
			_peor("%s costado %s" % [v, lado[0]])
			p.inp.move = Vector2.ZERO
			await _shot(out, "_", 40)
		p.global_position = Vector3(37, 0, 15)
		p.inp.move = Vector2(1, 0)
		peor = 0.0
		await _shot(out, "%s_corre_costado" % v, 30)
		_peor("%s corre de costado" % v)
		p.inp.move = Vector2(0, 1)
		await _shot(out, "%s_corre" % v, 30)
		p.inp.move = Vector2(0, 0.6)
		peor = 0.0
		await _shot(out, "%s_camina_gira" % v, 30, -0.04)
		_peor("%s camina girando" % v)
		p.inp.move = Vector2.ZERO
		await _shot(out, "_", 30)
	print("LÁSER: %d FALLAS" % fallas)
	get_tree().quit(1 if fallas > 0 else 0)
