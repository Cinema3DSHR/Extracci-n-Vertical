extends Node
## La azotea: el helicóptero viaja sin el pedazo de pista donde se horneó, en el ascensor la cámara nunca queda en el camino, y arriba el piso está siempre dibujado.
## Correrla a 47 cuadros (no múltiplo de la física, como en el teléfono): godot --headless --path . --fixed-fps 47 tests/azotea.tscn -- <vista 1|3>
const GameS := preload("res://systems/core/c90_game.gd")
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var vista := int(a[0]) if a.size() > 0 else 1
	var fallas := 0
	var opt = preload("res://systems/map/c90_options.gd")
	opt.load_opts(); opt.vista = vista
	seed(5)
	var g = GameS.new()
	g.map_script = load("res://systems/torre/mundo_map.gd")
	g.map_estilo = "mapa"; g.map_id = "nightfall"; g.map_variante = "29:5"; g.modo = "incursion"; g.modo_n = 0
	add_child(g)
	g.partida.sin_premio = true
	g.controller.set_physics_process(false)
	var m = g.map; var p = g.player
	p.max_health = 9999.0; p.health = 9999.0
	var losa := 0
	var caras := 0
	for c in g.partida.heli.get_children():
		if c is MeshInstance3D and c.mesh is ArrayMesh:
			for v in c.mesh.get_faces():
				losa += int(absf(v.y) < 0.02 and absf(v.x) > 2.0)
			caras += c.mesh.get_faces().size() / 3
	print("HELI caras ", caras, " puntos de losa ", losa)
	fallas += int(losa > 0) + int(caras < 1300)
	for q in m.ascensores:
		var k := 6
		while m.nucleo(k) == null: k += 1
		q.piso = k; q.abierto = 0.0; q.estado = "quieto"; q.clausurado = 0.0
		p.global_position = q.cabina_en(k) + Vector3.UP * 0.05
		p.reset_physics_interpolation()
		m.set_focus(p.global_position)
		for i in 30: await get_tree().process_frame
		q.pedir(m.plantas + 1)
		var lejos := []
		var n := 0
		var fin := 0
		while fin < 60 and n < 6000:
			n += 1
			q.clausurado = 0.0
			await get_tree().process_frame
			var cam: Camera3D = get_viewport().get_camera_3d()
			var alto: float = cam.get_global_transform_interpolated().origin.y - p.global_position.y
			var cu: float = p.get_global_transform_interpolated().origin.y - p.global_position.y
			if alto < 0.2 or alto > 3.0: lejos.append([n, snappedf(alto, 0.1), snappedf(cu, 0.1), q.estado, m.piso])
			if q.piso == m.plantas + 1: fin += 1
		print("SALTO vista ", vista, " lado ", q.lado, " cuadros ", n, " cámara fuera de lugar ", lejos.size(), ": ", lejos.slice(0, 8))
		fallas += lejos.size()
		var faltan := 0
		for r in 24:
			p.aim_dir = Vector2.from_angle(r * TAU / 24)
			for i in 2: await get_tree().process_frame
			for s in m._montados:
				if s.mod.id == "azotea":
					faltan += s.mallas.filter(func(x): return not x[0].visible).size()
		print("PISO piezas de la azotea sin dibujar girando ", faltan)
		fallas += faltan
	print("AZOTEA: %d FALLAS" % fallas)
	get_tree().quit(int(fallas > 0))
