extends Node
## CAMBIO DE LADO: tira de fotos (de frente, de costado) del cambio de pies al inclinarse a la izquierda y al desplazarse, y control de que los pies no patinan
## ni quedan en el aire. godot … tests/espejo.tscn -- <carpeta> [arma]
const GameS := preload("res://systems/core/c90_game.gd")
const LabMap := preload("res://systems/map/laboratorio_map.gd")
const Opt := preload("res://systems/map/c90_options.gd")
var g
var out := ""
var cam: Camera3D
func _foto(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
func _ver(lado: String) -> void:
	var p: Vector3 = g.player.global_position
	var f: Vector3 = g.player.aim_world()
	var r := f.cross(Vector3.UP)
	var d: Vector3 = {"f": f * 2.6, "c": -r * 2.6, "a": -f * 2.6 }[lado]
	cam.global_position = p + d + Vector3.UP * 1.15
	cam.look_at(p + Vector3.UP * 0.92)
	cam.current = true
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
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
	cam = Camera3D.new()
	cam.fov = 48
	add_child(cam)
	p.give_weapon("primary", a[1] if a.size() > 1 else "m4a1")
	p.equip_now("primary")
	p.global_position = Vector3(41, 0, 15)
	p.aim_dir = Vector2(-1, 0)
	if a.has("agachado"):
		p.inp.crouch = true
		g.hud.crouch_toggle = true
	for j in 60:
		await get_tree().physics_frame
	var bajo := func() -> Array:
		var sk: Skeleton3D = p.skel
		var r := []
		for n in ["mixamorig_RightFoot", "mixamorig_LeftFoot"]:
			r.append(sk.global_transform * sk.get_bone_global_pose(sk.find_bone(n)).origin - p.global_position)
		return r
	for v in ([] if a.has("anda") else ["f", "c"]):
		_ver(v)
		g._lean_val = 1.0
		for j in 40: await get_tree().physics_frame
		_ver(v)
		await _foto("1_%s_derecha" % v)
		g._lean_val = 0.0
		for j in 40: await get_tree().physics_frame
		_ver(v)
		await _foto("2_%s_recto" % v)
		g._lean_val = -1.0
		var t := 0
		for m in [6, 12, 18, 24, 45]:
			while t < m:
				await get_tree().physics_frame
				t += 1
			_ver(v)
			await _foto("3_%s_izquierda_%02d" % [v, m])
		g._lean_val = 0.0
		for j in 50: await get_tree().physics_frame
	for d in ([] if a.has("inclina") else [[-1, "izq"], [1, "der"]]):
		for v in ["f"]:
			p.global_position = Vector3(41, 0, 15)
			var t := 0
			for m in [28, 34, 40, 54, 78]:
				while t < m:
					p.inp.move = Vector2(d[0], 0) * 0.6
					await get_tree().physics_frame
					t += 1
				_ver(v)
				print("ANDA %s %d v=%s sec=%d costado=%.2f izq=%s esp=%.2f sh=%.2f gait=%s clip=%s" % [d[1], m, p.velocity, p._sector(), p._costado_t, p._izq, p._esp, p._sh, p.gait, p._anim])
				await _foto("4_%s_anda_%s_%02d" % [v, d[1], m])
			p.inp.move = Vector2.ZERO
			for j in 30: await get_tree().physics_frame
			_ver(v)
			await _foto("5_%s_parado_tras_%s" % [v, d[1]])
	get_tree().quit()
