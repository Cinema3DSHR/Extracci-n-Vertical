extends Node
## GRANADA: que salga de la mano. Mide el recorrido de la mano derecha en el lanzamiento (dónde va más rápido hacia adelante) y a qué distancia de la palma
## aparece la granada cuando se suelta; con carpeta, además fotos de costado cada pocos cuadros.
##   godot --headless --fixed-fps 60 --path . tests/granada.tscn   ·   xvfb-run … godot --fixed-fps 60 … tests/granada.tscn -- <carpeta> [frag|smoke|stun|incendiary] [1p]
const GameS := preload("res://systems/core/c90_game.gd")
const LabMap := preload("res://systems/map/laboratorio_map.gd")
const Opt := preload("res://systems/map/c90_options.gd")
var g
var p
var cam: Camera3D

func palma() -> Vector3:
	var sk: Skeleton3D = p.skel
	var m: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_RightHand")).origin
	var d: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_RightHandMiddle1")).origin
	return m.lerp(d, 0.9)

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else ""
	Opt.load_opts()
	var ojos := "1p" in args
	Opt.vista = 1 if ojos else 0
	g = GameS.new()
	g.map_script = LabMap
	g.map_estilo = "laboratorio"
	add_child(g)
	await get_tree().create_timer(0.6).timeout
	g.controller.set_physics_process(false)
	p = g.player
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	g.npcs.clear()
	p.global_position = Vector3(37, 0, 15)
	p.aim_dir = Vector2(-1, 0)
	p.grenade_kind = args[1] if args.size() > 1 else "frag"
	p.grenades[p.grenade_kind] = 3
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
		g.hud_layer.visible = false
		if not ojos:
			cam = Camera3D.new()
			add_child(cam)
			cam.fov = 38
	var peor := 0.0
	for postura in (["stand"] if ojos else ["stand", "crouch"]):
		p.posture = postura
		for k in 40:
			await get_tree().physics_frame
		if cam:
			cam.global_position = p.global_position + Vector3(-0.35, 1.35, 3.1)
			cam.look_at(p.global_position + Vector3(-0.35, 1.15, 0))
			cam.current = true
		p._throw_grenade()
		var ant := palma()
		var mejor := [0.0, 0.0]
		var n := 0
		var suelta := -1.0
		while p._action_anim == "throw_grenade" and n < 400:
			await get_tree().physics_frame
			await get_tree().process_frame
			n += 1
			var q := palma()
			var v: float = (q - ant).dot(p.aim_world()) * 60.0
			ant = q
			var t: float = p.ap.current_animation_position / p.ap.current_animation_length
			if v > mejor[0]:
				mejor = [v, t]
			if out == "" and n % 2 == 0 and postura == "stand":
				print("t %.2f  mano %s  hacia adelante %.1f m/s" % [t, (p.global_transform.affine_inverse() * q).snapped(Vector3.ONE * 0.01), v])
			var gr: Array = get_tree().get_nodes_in_group("granadas")
			if suelta < 0.0 and not gr.is_empty():
				suelta = t
				var d: float = (gr[0].global_position as Vector3).distance_to(q)
				peor = maxf(peor, d)
				print("%s: se suelta en t %.2f a %.0f cm de la palma, a %.1f m/s" % [postura, t, d * 100.0, gr[0].linear_velocity.length()])
			if out != "" and n % 3 == 0 and p._stow_hold <= 0.0:
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/%s_%03d.png" % [out, postura, n])
		print("%s: la mano va más rápido en t %.2f (%.1f m/s); dura %.2f s" % [postura, mejor[1], mejor[0], n / 60.0])
		for k in 200:
			await get_tree().physics_frame
	if ojos:
		get_tree().quit()
		return
	print("RESULTADO: %s" % ("0 FALLAS" if peor > 0.0 and peor < 0.12 else "1 FALLA: no sale de la mano (%.0f cm)" % (peor * 100.0)))
	get_tree().quit()
