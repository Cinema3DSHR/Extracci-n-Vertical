extends "res://tests/campania.gd"
## Fotos de la campaña con la pantalla puesta.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 tests/campania_shots.tscn -- <carpeta> [parte 1|2]
var out := ""
func _foto(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [out, n], 0.92)

func _q(n: int, cada := Callable()) -> void:
	for i in n:
		if cada.is_valid(): cada.call()
		await get_tree().process_frame

func _mira(d: Vector3) -> void:
	p.yo.a.aim_dir = Vector2(d.x, -d.z).normalized()
	p.yo.a.pitch = atan2(d.y, Vector2(d.x, d.z).length())

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	seed(9)
	MIS.anotar_en({"paso": 0 if a.size() < 2 or a[1] == "1" else 2})
	PR.fijo = MIS.KIT
	PR.poner()
	g = GameS.new()
	g.map_script = load("res://systems/campania/mapa_mision.gd")
	g.map_estilo = "mapa"
	g.map_id = "nightfall"
	g.map_variante = "29:7:4:c1"
	g.modo = "campania"
	add_child(g)
	if not g.armada:
		await g.lista
	p = g.partida
	g.controller.set_physics_process(false)
	g.map.radius = 60.0
	var y = p.yo
	if a.size() < 2 or a[1] == "1":
		await _q(30)
		p.alex.a.global_position = p._piso(y.pos() + Vector3(2.4, 0, -1.2))
		_mira(p.alex.pos() + Vector3(0, 1.3, 0) - y.ojo())
		await _q(10)
		await _foto("1_estacion_alex")
		g.hud_layer.visible = false
		g.brazos.visible = false
		p.alex.a.global_position = p._piso(Vector3(-28.0, 0, 27.0))
		p.alex.ancla = p.alex.pos()
		p.alex.lleva = p.alex.pos()
		y.a.global_position = p._piso(Vector3(-31.0, 0, 29.5))
		_mira(Vector3(1, 0, -0.25))
		await _q(40)
		await _foto("0_menu")
		if a.size() > 2:
			get_tree().quit()
			return
		p.alex.lleva = Vector3.INF
		g.hud_layer.visible = true
		g.brazos.visible = true
		_mira(Vector3(1, 0, 0))
		await _q(12)
		await _foto("2_estacion")
		var c = _grupo("columna")[0]
		c.ronda = [c.ronda[0]]
		c.ri_r = 0
		p.voces.calla()
		y.a.inp.crouch = true
		y.a.global_position = _desde([c], 9.0)
		g._ads = true
		await _q(70, func(): _apuntar(c))
		await _foto("3_columna")
		p._terminar_intento()
		await _q(50)
		await _foto("4_reintentar")
	else:
		p.voces.calla()
		p.torre.cortar_luz(9999.0)
		y.a.global_position = p._piso(Vector3(-32.5, 7.2, 4.0))
		p.alex.a.global_position = p._piso(Vector3(-31.2, 7.2, 4.6))
		p.alex.ancla = p.alex.pos()
		p.alex.lleva = p.alex.pos()
		_mira(Vector3(0, 0, -1))
		await _q(20)
		await _foto("5_oscuras")
		y.a.set_meta("visor", true)
		g._ads = false
		var m = p._mercs[0]
		p._levantar_a(m)
		m.puesto([[p._piso(Vector3(-32.5, 7.2, -6.0)), p.yo.pos()]])
		p._poner(m, p._piso(Vector3(-32.5, 7.2, -6.0)))
		p.intocable = true
		await _q(30)
		await _foto("6_visor")
		g._ads = true                                               # la térmica del fusil: el cuerpo brilla a oscuras, adentro de la lente
		await _q(45, func(): _apuntar(m))
		await _foto("7_termica")
		y.a.set_meta("visor", false)
		await _q(20, func(): _apuntar(m))
		await _foto("8_termica_sin_visor")
	PR.sacar()
	MIS.anotar_en({})
	print("FOTOS listas")
	get_tree().quit()
