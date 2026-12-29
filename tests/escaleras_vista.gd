extends Node
## Subiendo y bajando cada escalera, lo que se dibuja no puede desaparecer un instante (dueño, 29/12/2026: el tráiler mostró el piso del shopping apagado 5 cuadros al bajar).
## xvfb-run -a godot --rendering-driver opengl3 --resolution 800x360 --path . tests/escaleras_vista.tscn -- [mer_galeria …]   (GUARDAR=<carpeta>: las fotos)
const GameS := preload("res://systems/core/c90_game.gd")
func _ready() -> void:
	var ids := OS.get_cmdline_user_args()
	if ids.is_empty(): ids = ["mer_galeria"]
	preload("res://systems/map/c90_options.gd").load_opts()
	preload("res://systems/map/c90_options.gd").vista = 1
	var fallas := 0
	seed(3)
	for id in ids:
		var g = GameS.new()
		g.map_script = preload("res://systems/map/cual.gd").de(id) if id != "nightfall" else load("res://systems/torre/mundo_map.gd")
		g.map_estilo = "mapa"; g.map_id = id; g.modo = "duelo" if id != "nightfall" else "incursion"; g.modo_n = 1 if id != "nightfall" else 0
		if id == "nightfall": g.map_variante = "29:5"
		g.medir = true
		add_child(g)
		if not g.armada: await g.lista
		g.partida.sin_premio = true
		g.partida.set_physics_process(false); g.partida.set_process(false)
		g.controller.set_physics_process(false)
		g.set_process(false); g.set_physics_process(false)
		var m = g.map
		for i in 60: await get_tree().process_frame
		var cam := Camera3D.new(); g.add_child(cam); cam.fov = 60.0; cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		m.set_process(false)
		cam.make_current()
		var puntos := 0
		var malos := {}
		var rayos := 0
		for k in range(m._k0, m._k1 + 1):
			m.enfocar(k, true)
			for i in 90: await get_tree().process_frame
			for s in m.planta(k):
				var r: Rect2 = s.rect
				var x := r.position.x + 0.4
				while x < r.end.x:
					var z := r.position.y + 0.4
					while z < r.end.y:
						var y0: float = k * m.ALTO
						var h := -1e9
						for e in [0.5, 1.3, 2.1, 2.9, 3.5]:
							h = maxf(h, m.altura(x, z, y0 + e) if m.escalera(x, z, m.altura(x, z, y0 + e), 0, 1) != 0 or m.escalera(x, z, m.altura(x, z, y0 + e), 1, 0) != 0 else -1e9)
						if h > y0 + 0.02:
							puntos += 1
							for a in 24:                                     # al azar: dónde pisa, para dónde mira y con qué abertura
								var q := Vector2(x + randf_range(-0.2, 0.2), z + randf_range(-0.9, 0.9))
								var hq: float = m.altura(q.x, q.y, h + 0.4)      # sólo donde se puede estar parado: en la escalera misma
								if absf(hq - h) > 0.5 or (m.escalera(q.x, q.y, hq, 0, 1) == 0 and m.escalera(q.x, q.y, hq, 1, 0) == 0):
									continue
								cam.fov = randf_range(45, 80)
								cam.global_position = Vector3(q.x, hq + 1.62, q.y)
								cam.rotation = Vector3(randf_range(-0.8, 0.3), randf() * TAU, 0)
								m.piso = m.piso_de(hq)
								m._rehacer = true
								m._recortar()
								for t in 12:                                 # adonde llega la mirada tiene que estar dibujado
									var d := cam.project_ray_normal(get_viewport().get_visible_rect().size * Vector2(randf(), randf()))
									var c := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + d * 40.0, 1)
									var hit := cam.get_world_3d().direct_space_state.intersect_ray(c)
									if hit.is_empty() or hit.normal.y < 0.9:
										continue
									rayos += 1
									if not m.puede_verse(hit.position + Vector3.UP * 0.2):
										malos["%s k%d y%.2f giro %.2f %.2f fov %.0f → %s" % [s.mod.id, k, h, cam.rotation.x, cam.rotation.y, cam.fov, hit.position]] = [q, cam.global_transform, cam.fov]
						z += 0.2
					x += 0.4
		var reales := 0                                                          # con pantalla (xvfb): la misma foto con todo dibujado; una rendija entre dos paredes no cuenta
		if DisplayServer.get_name() != "headless":
			g.hud_layer.visible = false; g.player.visible = false; g.brazos.visible = false
			Engine.time_scale = 0.0
			for q in malos.keys().slice(0, 40):
				cam.global_transform = malos[q][1]; cam.fov = malos[q][2]
				m.piso = m.piso_de(cam.global_position.y - 1.62)
				var im := []
				for v in [true, false]:
					m.por_puertas = v; m._rehacer = true; m._recortar()
					for e in 2: await get_tree().process_frame
					await RenderingServer.frame_post_draw
					var f := get_viewport().get_texture().get_image(); f.convert(Image.FORMAT_RGB8); im.append(f)
				var n := preload("res://tests/visibles_rapidas.gd").distintos(im[0], im[1], 30)
				if n > 200:
					reales += 1
					print("   ", n, " píxeles distintos: ", q)
					if OS.has_environment("GUARDAR"):
						for v in 2: im[v].save_png(OS.get_environment("GUARDAR") + "/%s_%02d_%d.png" % [id, reales, v])
			m.por_puertas = true
			Engine.time_scale = 1.0
		else:
			reales = malos.size()
		print("ESCALERAS ", id, " puntos ", puntos, " rayos ", rayos, " sin dibujar ", malos.size(), " de verdad ", reales)
		fallas += reales + int(puntos == 0)
		g.queue_free()
		await get_tree().process_frame
	print("ESCALERAS_VISTA fallas ", fallas)
	get_tree().quit(1 if fallas else 0)
