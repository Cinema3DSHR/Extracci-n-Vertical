extends Node
## La carga de la nocturna y la térmica: en una partida rápida se gasta, queda como mira común y vuelve; en la campaña y la extracción no se gasta.
##   godot --headless --path . --fixed-fps 60 tests/pila.tscn      (con «-- <carpeta>» y pantalla, saca fotos)
const PZ := preload("res://systems/actor/piezas.gd")
const Opt := preload("res://systems/map/c90_options.gd")
var malas := 0
var out := ""
func ok(b: bool, t: String) -> void:
	malas += int(not b)
	print("  %s %s" % ["ok   " if b else "FALLA", t])
func _q(n: int) -> void:
	for i in n: await get_tree().process_frame
func _foto(n: String) -> void:
	if out == "": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [out, n], 0.92)
func _ready() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		out = OS.get_cmdline_user_args()[0]
		DirAccess.make_dir_recursive_absolute(out)
	Opt.vista = 1
	var g = load("res://systems/core/c90_game.gd").new()
	g.map_script = load("res://systems/map/laboratorio_map.gd")
	g.map_estilo = "laboratorio"
	add_child(g)
	await get_tree().create_timer(0.6).timeout
	g.controller.set_physics_process(false)
	for e in get_tree().get_nodes_in_group("enemies"):
		e.global_position = Vector3(30, 0, 15)
		e.process_mode = Node.PROCESS_MODE_DISABLED
		break
	var p = g.player
	p.global_position = Vector3(37, 0, 15)
	p.aim_dir = Vector2(-1, 0)
	PZ.poner(p.weapon(), {"mira": "mira_term"})
	var v = g.get_children().filter(func(n): return n.has_method("_con_carga"))[0]
	var dt := 1.0 / 60.0
	v.set_process(false)
	ok(v._con_carga(p, 2, dt) == 2 and v.carga < 1.0, "se gasta mirando")
	var s := dt
	while not v.vacia and s < 60.0:
		v._con_carga(p, 2, dt)
		s += dt
	ok(absf(s - v.USO) < 0.2 and v._con_carga(p, 2, dt) == 0, "dura %.1f s y queda como mira común" % s)
	s = 0.0
	while v.vacia and s < 90.0:
		if v._con_carga(p, 2, dt) != 0 and v.vacia: ok(false, "anduvo sin carga")
		s += dt
	ok(absf(s - v.CARGA) < 0.3 and v._con_carga(p, 2, dt) == 2, "vuelve cuando se llena (%.1f s)" % s)
	for m in ["campania", "incursion"]:
		g.modo = m
		v.carga = 1.0
		for i in 60 * 40: v._con_carga(p, 2, dt)
		ok(v.carga == 1.0 and v._con_carga(p, 2, dt) == 2, "en «%s» no se gasta" % m)
	g.modo = ""
	if out != "":
		v.set_process(true)
		g.set("_ads", true)
		await _q(60)
		v.carga = 0.62
		await _q(10)
		await _foto("con_carga")
		v.carga = 0.0
		v._vaciar(true)
		v.carga = 0.5
		await _q(20)
		await _foto("sin_carga")
	print("PILA %d fallas" % malas)
	get_tree().quit()
