extends Node
## ¿CUÁNTO CUESTA UN PASTIZAL? El avión publicado contra el terreno baldío de prueba (tools/pasto/baldio.gd), con los mismos operadores a las mismas distancias.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 tests/pasto_prueba.tscn -- <carpeta> <avion|hojas|tarjetas>
const GameS := preload("res://systems/core/c90_game.gd")
const BALDIO := preload("res://tools/pasto/baldio.gd")
var g
var out := ""
var cual := ""
var b
func _w(n: int) -> void:
	for i in n: await get_tree().process_frame
func _foto(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [out, cual, n], 0.92)

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]; cual = a[1]
	DirAccess.make_dir_recursive_absolute(out)
	seed(4)
	g = GameS.new()
	g.map_script = preload("res://systems/map/cual.gd").de("avion")
	g.map_estilo = "mapa"
	g.map_id = "avion"
	g.modo = "toma"
	g.modo_n = 5
	g.reglas = {"bando": "ataque"}
	add_child(g)
	if not g.armada: await g.lista
	g.partida.sin_premio = true
	await _w(15)
	g.partida.set_process(false); g.partida.set_physics_process(false); g.controller.set_physics_process(false)
	var otros := []
	for x in g.partida.gente:
		if x != g.partida.yo:
			x.a.process_mode = Node.PROCESS_MODE_DISABLED
			x.a.visible = false
			otros.append(x.a)
	if cual != "avion":
		g.map.visible = false
		for m in g.map.find_children("*", "CollisionObject3D", true, false): m.collision_layer = 0
		b = BALDIO.new()
		b.tarjetas = cual == "tarjetas"
		add_child(b)
		var e := WorldEnvironment.new()
		for m in g.find_children("*", "WorldEnvironment", true, false): m.environment = null
		e.environment = Environment.new()
		e.environment.background_mode = Environment.BG_COLOR
		e.environment.background_color = Color(0.62, 0.72, 0.80)
		add_child(e)
	var vistas := [["salida", Vector3(-15, 0, -5.5), 90.0], ["medio", Vector3(-6, 0, 0), 90.0], ["esquina", Vector3(18, 0, 6), 250.0]] if cual == "avion" else \
		[["salida", Vector3(0.6, 0, -16.8), 0.0], ["medio", Vector3(-3.5, 0, -4.5), 10.0], ["esquina", Vector3(-10.8, 0, -16.5), 33.0]]
	g.hud_layer.visible = false
	if a.size() > 2:
		await _clip(otros)
		get_tree().quit()
		return
	for v in vistas:
		g.player.global_position = v[1]
		var d := Vector3(sin(deg_to_rad(v[2])), 0, cos(deg_to_rad(v[2])))
		g.player.aim_dir = Vector2(d.x, -d.z)
		await _w(12)
		var f: Vector3 = -g.camera.global_basis.z
		f = Vector3(f.x, 0, f.z).normalized()
		var l := [[g.player.global_position, 1.0]]
		for i in otros.size():                                     # cuatro a la vista, siempre a las mismas distancias
			otros[i].visible = i < 4
			if i < 4:
				otros[i].global_position = v[1] + f * [5.0, 8.5, 12.0, 16.0][i] + f.cross(Vector3.UP) * [1.0, -1.6, 2.0, -0.6][i]
				l.append([otros[i].global_position, 1.0])
		if b: b.pisar(l, 0.0)
		await _w(6)
		await _foto(v[0])
		var tri := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		var dib := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var t0 := Time.get_ticks_usec()
		await _w(24)
		var con := (Time.get_ticks_usec() - t0) / 24000.0
		for o in otros: o.visible = false
		await _w(4)
		print("MIDE ", cual, " ", v[0], " · dibujos ", dib, " · triángulos ", tri, " · sin gente ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " / ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " · ms acá %.1f" % con, " · texturas MB ", int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0))
	get_tree().quit()

## Cómo se abre y se endereza al pasar alguien (con --write-movie): 1.ª persona avanzando y después desde arriba, uno parado y uno agachado.
var _rastro: Array = []                  ## [lugar, cuándo]
func _paso(l: Array, t: float) -> void:
	for a in l:
		if a.velocity.length() > 0.3 and (_rastro.is_empty() or not _rastro.any(func(q): return q[0].distance_to(a.global_position) < 0.45 and t - q[1] < 0.6)):
			_rastro.append([a.global_position, t])
	_rastro = _rastro.filter(func(q): return t - q[1] < 2.6)
	var r := l.map(func(a): return [a.global_position, 0.85])
	for i in range(_rastro.size() - 1, -1, -1):
		var e: float = t - _rastro[i][1]
		if not l.any(func(a): return a.global_position.distance_to(_rastro[i][0]) < 0.5):
			r.append([_rastro[i][0], 0.65 * exp(-e * 1.5) * (0.75 + 0.25 * cos(e * 7.0))])        # vuelve de a poco, hamacándose
	b.pisar(r, t)

func _clip(otros: Array) -> void:
	for o in otros.slice(0, 3):
		o.visible = true
		o.process_mode = Node.PROCESS_MODE_INHERIT
		o.cam_yaw = 0.0
	g.player.cam_yaw = 0.0
	g.player.vista_persona = false
	g.player.global_position = Vector3(-1.5, 0.05, 13.0)
	otros[0].global_position = Vector3(3.5, 0.05, 6.5)
	otros[1].global_position = Vector3(-1.5, 0.05, 1.8)
	otros[2].global_position = Vector3(-7.0, 0.05, 4.4)
	for x in [[g.player, Vector2(0, 1)], [otros[0], Vector2(-1, 0)], [otros[1], Vector2(1, 0)], [otros[2], Vector2(1, 0)]]:
		x[0].aim_dir = x[1]
	otros[1].inp.crouch = true
	await _w(20)
	var t := 0.0
	var otra := false
	var to := 0.0
	while t < 11.0:
		t += 1.0 / 30.0
		var l: Array = [g.player] + otros.slice(0, 3)
		if t > 4.5 and not otra:
			otra = true
			g.brazos.visible = false
			g.player.visible = false
			var c := Camera3D.new()
			c.fov = 50.0
			add_child(c)
			c.global_position = Vector3(0, 5.2, 10.5)
			c.look_at(Vector3(0, 0.7, 2.5))
			c.make_current()
			otros[0].global_position = Vector3(5.0, 0.05, 3.2)
			otros[1].global_position = Vector3(-4.5, 0.05, 4.6)
		var fp := t < 4.5
		g.player.inp.move = Vector2(0, 0.55) if fp else Vector2.ZERO
		otros[0].inp.move = Vector2(-0.6, 0)
		otros[1].inp.move = Vector2(0.6, 0)
		otros[1].inp.crouch = true
		otros[2].inp.move = Vector2(0.6, 0) if fp else Vector2.ZERO
		_paso(l.slice(0, 4) if fp else l.slice(1, 3), t)
		await get_tree().process_frame
		if absf(t - 2.5) < 0.017 or absf(t - 7.5) < 0.017:
			print("CLIP ", l.map(func(a): return a.global_position))
			await _foto("clip_%d" % int(t))
