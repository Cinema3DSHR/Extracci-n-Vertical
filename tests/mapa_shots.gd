extends Node
## Fotos de un mapa nuevo jugado de verdad (cámara táctica): pone al operador en los puntos del mapa y saca una foto de cada uno.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 tests/mapa_shots.tscn -- <id> <carpeta> [tamaño] [variante]
const GameS := preload("res://systems/core/c90_game.gd")
const MapaS := preload("res://systems/map/mapa_horneado.gd")

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var id := a[0]
	var out := a[1]
	DirAccess.make_dir_recursive_absolute(out)
	var g = GameS.new()
	g.map_script = MapaS
	g.map_id = id
	g.map_tam = a[2] if a.size() > 2 and a[2] != "-" else ""
	g.map_variante = a[3] if a.size() > 3 else ""
	g.map_estilo = "mapa"
	add_child(g)
	await get_tree().create_timer(1.5).timeout
	g.controller.set_physics_process(false)
	var pts: Array = []
	for t in ["A", "B"]:
		var e: Dictionary = g.map.d.equipos[t]
		pts.append(["base_" + t, Vector3(e.puntos[0][0], e.y, e.puntos[0][1]), float(e.yaw)])
	for q in g.map.d.captura:
		var c := Vector3((q.rect[0] + q.rect[2]) * 0.5, q.y, (q.rect[1] + q.rect[3]) * 0.5)
		pts.append(["zona_%s_o" % q.id, Vector3(q.rect[0] + 0.6, q.y, c.z), 90.0])
		pts.append(["zona_%s_n" % q.id, Vector3(c.x, q.y, q.rect[1] + 0.6), 180.0])
	if OS.has_environment("AMBIENTES"):          # recorrido completo: cada ambiente (uno de cada par simétrico), mirando a lo largo y a la espalda
		pts = _ambientes(g)
	if OS.has_environment("PUNTOS"):             # lugares a mano: "x,y,z,rumbo;x,y,z,rumbo"
		pts = []
		for q in OS.get_environment("PUNTOS").split(";"):
			var n := q.split_floats(",")
			pts.append(["p%d" % pts.size(), Vector3(n[0], n[1], n[2]), n[3]])
	for p in pts:
		g.player.global_position = p[1]
		var y := deg_to_rad(p[2])
		g.player.aim_dir = Vector2(sin(y), cos(y))
		for k in 10:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, id, p[0]])
	print("FOTOS ", pts.size(), " · piezas en alta ", g.map.cargadas, "/", g.map.piezas.size(), " · dibujos ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " · triángulos ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()

func _ambientes(g) -> Array:
	var id: String = g.map_id
	var nav: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/mapas/%s/nav.json" % id))
	var cc := Vector2.ZERO                    # los mapas son simétricos girando 180° alrededor de (0, 0)
	var hechos: Array = []
	var pts: Array = []
	var esp: PhysicsDirectSpaceState3D = g.player.get_world_3d().direct_space_state
	for a in g.map.d.ambientes:
		var c := Vector2((a.rect[0] + a.rect[2]) * 0.5, (a.rect[1] + a.rect[3]) * 0.5)
		var par := false
		for q in hechos:
			if absf(q.z - float(a.y)) < 0.3 and Vector2(q.x, q.y).distance_to(cc * 2.0 - c) < 0.6 and c.distance_to(cc) > 1.0:
				par = true
		if par:
			continue
		hechos.append(Vector3(c.x, c.y, float(a.y)))
		var mejor := Vector3.INF
		var md := 1e9
		for k in range(0, nav.p.size(), 3):
			var v := Vector3(nav.p[k], nav.p[k + 1], nav.p[k + 2])
			if absf(v.y - float(a.y)) < 0.4:
				var dd := Vector2(v.x, v.z).distance_to(c)
				if dd < md:
					md = dd
					mejor = v
		if mejor == Vector3.INF:
			continue
		var by := 0.0
		var bl := -1.0
		for k in 12:
			var y := deg_to_rad(k * 30.0)
			var o := mejor + Vector3.UP * 1.4
			var h := esp.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + Vector3(sin(y), 0, -cos(y)) * 14.0, 1))
			var l := 14.0 if h.is_empty() else o.distance_to(h.position)
			if l > bl:
				bl = l
				by = k * 30.0
		var n: String = str(a.n).to_lower().replace(" ", "_").replace("/", "_")
		pts.append([n + "_1", mejor, by])
		pts.append([n + "_2", mejor, by + 180.0])
	return pts
