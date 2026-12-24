extends Node
## MANOS EN LOS DOS HOMBROS (3.ª persona, de cerca): qué mano tiene la empuñadura y cuál la de apoyo, a la derecha, en el medio del cambio y a la izquierda.
##   godot … tests/manos_lado.tscn -- <carpeta> <arma,arma>
const GameS := preload("res://systems/core/c90_game.gd")
const LabMap := preload("res://systems/map/laboratorio_map.gd")
const Opt := preload("res://systems/map/c90_options.gd")
var g
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(a[0])
	Opt.load_opts()
	Opt.vista = 3
	g = GameS.new()
	g.map_script = LabMap
	g.map_estilo = "laboratorio"
	add_child(g)
	await get_tree().create_timer(0.6).timeout
	g.controller.set_physics_process(false)
	g.hud.oculto = true
	g.hud._layout()
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	g.npcs.clear()
	var p = g.player
	var cam := Camera3D.new()
	cam.fov = 40
	add_child(cam)
	p.global_position = Vector3(41, 0, 15)
	p.aim_dir = Vector2(-1, 0)
	p.skel.skeleton_updated.connect(_mide.bind(p))
	for id in a[1].split(","):
		p.equip_now("fists")
		p.give_weapon("primary", id)
		p.equip_now("primary")
		var w: Firearm = p.weapon()
		for izq in [false, true]:
			var l := "izq" if izq else "der"
			p.shoulder_left = izq
			for j in 70: await get_tree().process_frame
			await _fotos(p, cam, a[0], "%s_%s_quieto" % [id, l])
			for m in [["camina", 0.5, false], ["corre", 1.0, false], ["agachado", 0.0, true]]:
				p.global_position = Vector3(41, 0, 15)
				p.inp.crouch = m[2]
				for j in 50:
					p.inp.move = Vector2(0, 1) * m[1]
					await get_tree().physics_frame
				await _fotos(p, cam, a[0], "%s_%s_%s" % [id, l, m[0]])
				p.inp.move = Vector2.ZERO
			p.inp.crouch = false
			for j in 40: await get_tree().physics_frame
			w.mag = 1
			w.reserve = 90
			w.start_reload()
			var tot := maxf(w.reload_t, 0.1)
			for k in [0.02, 0.15, 0.4, 0.62, 0.85, 0.99]:
				while w.reloading and 1.0 - w.reload_t / tot < k: await get_tree().physics_frame
				await _fotos(p, cam, a[0], "%s_%s_recarga%d" % [id, l, k * 100])
			while w.reloading: await get_tree().physics_frame
			for j in 30: await get_tree().physics_frame
	get_tree().quit()
var _d := {}
func _mide(p) -> void:
	var sk: Skeleton3D = p.skel
	var w: Transform3D = p.xik.last_weapon_skel
	for h in ["Right", "Left"]:
		var o: Vector3 = sk.get_bone_global_pose(sk.find_bone("mixamorig_" + h + "Hand")).origin
		_d[h] = [o.distance_to(w * p.xik.weapon_grip_local) * 100.0, o.distance_to(w * p.xik.weapon_support) * 100.0]
	_d.w = sk.global_transform * w
func _fotos(p, cam: Camera3D, d: String, n: String) -> void:
	var f: Vector3 = p.aim_world()
	var de := f.cross(Vector3.UP)
	print("MANOS %-26s derecha: empuñadura %2.0f cm, apoyo %2.0f | izquierda: empuñadura %2.0f, apoyo %2.0f | arma a la %s | sh %.1f esp %.1f títere %s" % [n, _d.Right[0], _d.Right[1], _d.Left[0], _d.Left[1],
		"derecha" if (_d.w.origin - p.global_position).dot(de) > 0.0 else "izquierda", p._sh, p._esp, p.xik.puppet])
	var alto := 1.0 if p.inp.crouch else 1.35
	var c: Vector3 = p.global_position + Vector3.UP * alto + f * 0.25
	for v in [["frente", f * 1.6 + Vector3.UP * 0.1], ["izq", -de * 1.6 + f * 0.3], ["der", de * 1.6 + f * 0.3]]:
		cam.global_position = c + v[1]
		cam.look_at(c)
		cam.current = true
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [d, n, v[0]])
