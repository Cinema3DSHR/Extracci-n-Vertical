extends Node
## A CUBIERTO en 3.ª persona: fotos con la cámara del juego y desde afuera, contra una pared de un sector.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --fixed-fps 60 --rendering-driver opengl3 --resolution 1280x590 tests/cubierta_shots.tscn -- <carpeta> <sector> [semilla]
const GameS := preload("res://systems/core/c90_game.gd")
const Opt := preload("res://systems/map/c90_options.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
var g
var cam: Camera3D
var out := ""
func _foto(n: String, afuera := Vector3.ZERO) -> void:
	var p = g.player
	if afuera != Vector3.ZERO:
		cam.global_position = p.global_position + Vector3.UP * 1.1 + afuera
		cam.look_at(p.global_position + Vector3.UP * 0.8)
		cam.make_current()
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [out, n], 0.9)
	g.camera.make_current()
	print("%s on=%s k=%.2f lado=%.0f va=%.0f d=%.2f anim=%s cam=%.2f sh=%.2f" % [n, p.cub.on, p.cub.k, p.cub.lado, p.cub.va, p.cub.d, p._anim, g.camera._tp_d, p._sh])
func _espera(n: int) -> void:
	for _i in n:
		await get_tree().physics_frame
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	seed(int(a[2]) if a.size() > 2 else 3)
	Opt.load_opts()
	g = GameS.new()
	g.map_script = load("res://systems/torre/mundo_map.gd")
	g.map_estilo = "mapa"
	g.map_id = "nightfall"
	g.map_variante = "29:5"
	g.modo = "incursion"
	g.modo_n = 0
	add_child(g)
	g.partida.sin_premio = true
	while g.camera == null or g.player == null or g.controller == null:
		await get_tree().process_frame
	Opt.vista = 3
	g.controller.set_physics_process(false)
	g.partida.set_process(false)
	g.partida.set_physics_process(false)
	g.hud_layer.visible = false
	cam = Camera3D.new()
	cam.near = 0.05
	cam.fov = 55
	add_child(cam)
	var p = g.player
	for b in g.partida.gente:
		if b != g.partida.yo:
			b.a.visible = false
			b.a.global_position.y -= 300
	EQUIPO.vestir(p, EQUIPO.de_piezas([Gear.piece("pack_2"), Gear.piece("belt_2"), Gear.piece("helmet_3"), Gear.piece("vest_3")]))
	if p.weapon() == null or p.weapon().is_pistol:
		p.give_weapon("primary", "m4a1")
		p.equip_now("primary")
	var s = g.map._por[a[1]]
	var pts: PackedVector3Array = s.mod.nav.p
	var e: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	p.global_position = s.xf * pts[0] + Vector3.UP * 0.05
	g.map.set_focus(s.xf * pts[0])
	g.map.enfocar(g.map.piso_de((s.xf * pts[0]).y), true)
	for ii in s.on.size():
		s.on[ii] = 1
		s.luz[ii] = Vector4(1, 1, 1, 1)
	g.map._repintar(s)
	await _espera(60)
	# una pared larga con lugar adelante
	var pie := Vector3.ZERO
	var n := Vector3.ZERO
	for _k in 3000:
		var q: Vector3 = s.xf * pts[randi() % pts.size()]
		var d := Vector3.FORWARD.rotated(Vector3.UP, (randi() % 4) * PI / 2)
		var o := q + Vector3.UP * 1.3
		var h := e.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + d * 1.2, 1))
		if h.is_empty():
			continue
		var t := d.cross(Vector3.UP)
		var ok := true
		for w in [t * 1.2, -t * 1.2]:
			ok = ok and not e.intersect_ray(PhysicsRayQueryParameters3D.create(o + w, o + w + d * 1.3, 1)).is_empty()
		for w in [t * 4.0, -t * 2.5, -d * 2.2]:
			ok = ok and e.intersect_ray(PhysicsRayQueryParameters3D.create(o - d * 0.2, o - d * 0.2 + w, 1)).is_empty()
			ok = ok and e.intersect_ray(PhysicsRayQueryParameters3D.create(o - d * 0.2 + Vector3.DOWN * 0.9, o - d * 0.2 + Vector3.DOWN * 0.9 + w, 1)).is_empty()
		if ok:
			n = h.normal
			pie = (h.position as Vector3) + n * 0.42
			pie.y = q.y + 0.05
			break
	if n == Vector3.ZERO:
		print("sin pared")
		get_tree().quit()
		return
	var t := n.cross(Vector3.UP)
	p.aim_dir = Vector2(t.x, -t.z).normalized() * Vector2(1, 1)
	p.global_position = pie
	g.map.set_focus(pie)
	if p.aim_world().dot(t) < 0.0:
		t = -t
	for w in [["libre", n * 1.3, false, 0.0], ["pie", Vector3.ZERO, false, 0.0], ["agachado", Vector3.ZERO, true, 0.0], ["agachado_anda", Vector3.ZERO, true, 0.5], ["afuera", Vector3.ZERO, true, 0.0], ["tira", Vector3.ZERO, true, 0.0]]:
		p.global_position = pie + w[1]
		p.velocity = Vector3.ZERO
		p.inp.move = Vector2.ZERO
		p.inp.crouch = w[2]
		g.hud.crouch_toggle = w[2]
		var mira: Vector3 = t if w[0] != "afuera" else n
		p.aim_dir = Vector2(mira.x, -mira.z).normalized()
		if p.aim_world().dot(mira) < 0.0:
			p.aim_dir = -p.aim_dir
		p._sin_tiro = 9.0
		await _espera(50)
		g._ads = w[0] == "tira"
		p.inp.move = Vector2(0, w[3])
		await _espera(80 if w[3] == 0.0 else 34)
		await _foto(w[0])
		if w[0] != "libre":
			await _foto(w[0] + "_ext", n * 2.0 + t * 1.3)
	g._ads = false
	get_tree().quit()
