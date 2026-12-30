extends Node
## ESPECIALIDADES en el edificio de verdad: el radar en el mapa chico, la trampa cruzada en una puerta y el anillo de correr a fondo. Fotos.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --fixed-fps 60 --rendering-driver opengl3 --resolution 1280x590 tests/especial_shots.tscn -- <carpeta> <incursion|rapida>
const GameS := preload("res://systems/core/c90_game.gd")
const ESP := preload("res://systems/actor/especialidades.gd")
const TRAMPA := preload("res://systems/weapons/trampa.gd")
var g
var out := ""
func _f(n: int) -> void:
	for _i in n:
		await get_tree().physics_frame
func _foto(n: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [out, n], 0.92)
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	seed(4)
	g = GameS.new()
	var inc := a[1] == "incursion"
	var OPS = load("res://systems/ui/opciones_partida.gd")
	g.map_script = load("res://systems/torre/%s.gd" % ("mundo_map" if inc else "arena_map"))
	g.map_estilo = "mapa"
	g.map_id = "nightfall" if inc else "mer_super"
	if not inc and a.size() > 2: g.map_id = a[2]
	if inc: g.map_variante = "29:5"
	g.modo = "incursion" if inc else "duelo"
	g.modo_n = 0 if inc else 4
	add_child(g)
	while g.camera == null or g.player == null or g.hud == null: await get_tree().process_frame
	await _f(60)
	var p = g.player
	g.hud.touch_mode = true
	g.hud._layout()
	p.mej = ESP.efecto({}, "radar", 3)
	p.protegido = 999.0
	var otros: Array = g.partida.gente.filter(func(b): return b != g.partida.yo and b.eq != 1)
	var n := 0
	for i in range(0, 60):
		var u: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, i * 1.9) * (4.0 + i * 0.14) + p.global_position
		if n < 4 and n < otros.size() and g.map.nombre_amb(u + Vector3.UP * 0.2) != "":
			otros[n].a.global_position = u
			otros[n].a.process_mode = Node.PROCESS_MODE_DISABLED
			n += 1
	print("puestos ", n, " → ", p.use_specialty(), " ecos ", p.mej.ecos.size())
	await _f(20)
	await _foto("radar_" + a[1])
	for b in otros: b.a.global_position.y -= 300.0
	var j = g.hud.left_stick
	var c: Vector2 = j.global_position + j._rest
	j.touch_event(7, c, true, false)
	for i in 40:
		j.touch_event(7, c + Vector2(0, -j.radius() * 1.45), true, true)
		await get_tree().physics_frame
	print("pique ", p.mej.pique, " aire ", p.aire, " vel ", p.velocity.length())
	await _foto("pique_" + a[1])
	j.touch_event(7, c, false, false)
	# la puerta más cercana del piso
	p.mej = ESP.efecto({}, "trampero", 3)
	p.spec_cd = 0.0
	var v = null
	for s in g.map.planta(g.map.piso_en(p.global_position)):
		for q in s.vivas:
			if not q.has("llave") and (v == null or q.p.distance_to(p.global_position) < v.p.distance_to(p.global_position)): v = q
	var nn := Vector3.BACK if str(v.ori) == "h" else Vector3.RIGHT
	for lado in [1.0, -1.0]:
		p.global_position = v.p + nn * 1.5 * lado + Vector3.UP * 0.1
		p.velocity = Vector3.ZERO
		p.aim_dir = Vector2(-nn.x * lado, nn.z * lado)
		p.pitch = -0.5
		p.spec_cd = 0.0
		await _f(40)
		print("trampa: ", p.use_specialty(), " a ", TRAMPA.puestas[-1].global_position.distance_to(v.p) if not TRAMPA.puestas.is_empty() else -1.0, " cable ", [TRAMPA.puestas[-1]._izq, TRAMPA.puestas[-1]._der] if not TRAMPA.puestas.is_empty() else [])
		await _f(8)
		await _foto("trampa_%s_%d" % [a[1], int(lado)])
	get_tree().quit()
