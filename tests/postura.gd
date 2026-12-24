extends Node
## AUDITORÍA DE POSTURA con el arma al hombro: cuánto giran la CADERA, el PECHO y los PIES respecto de donde se apunta (grados; + = hacia la
## derecha del operador, 0 = de frente), en cada animación y al inclinarse; más la foto de cada una. Sin carpeta: sólo números (sirve headless).
##   godot --headless --path . tests/postura.tscn   ·   xvfb-run … tests/postura.tscn -- <carpeta> [clips separados por coma]
const GameS := preload("res://systems/core/c90_game.gd")
const LabMap := preload("res://systems/map/laboratorio_map.gd")
const Opt := preload("res://systems/map/c90_options.gd")
const CLIPS := ["idle_aim", "crouch_aim", "walk_f", "walk_fr", "walk_r", "walk_br", "walk_b", "walk_bl", "walk_l", "walk_fl", "run_f", "run_r", "run_b", "run_l", "cwalk_f", "cwalk_r", "cwalk_b", "cwalk_l", "TACT_f", "TACT_r", "TACT_l", "TACT_b"]
var g
var cam: Camera3D
var p
func _yaw_de(a: Vector3) -> float:                        # ángulo de una dirección respecto de la mira, en el plano (+ = derecha)
	var f: Vector3 = p.aim_world()
	var r := f.cross(Vector3.UP).normalized()
	return rad_to_deg(atan2(a.dot(r), a.dot(f)))
var ult := {}                                              # pose FINAL del cuadro (después de todos los ajustes: IK, inclinación…)
func medir() -> Dictionary:
	return ult
func _medir() -> void:
	var sk: Skeleton3D = p.ik.get_skeleton()
	var pos := func(n: String) -> Vector3:
		for pre in ["mixamorig_", "mixamorig:", ""]:
			var i := sk.find_bone(pre + n)
			if i >= 0:
				return sk.global_transform * sk.get_bone_global_pose(i).origin
		return Vector3.ZERO
	var cad: Vector3 = (pos.call("LeftUpLeg") - pos.call("RightUpLeg"))
	var hom: Vector3 = (pos.call("LeftArm") - pos.call("RightArm"))
	var pi_: Vector3 = pos.call("LeftToeBase") - pos.call("LeftFoot")
	var pd: Vector3 = pos.call("RightToeBase") - pos.call("RightFoot")
	var h: Vector3 = pos.call("Hips")
	var c: Vector3 = pos.call("Head")
	var f: Vector3 = p.aim_world()
	var r := f.cross(Vector3.UP).normalized()
	var pies: Vector3 = (pos.call("LeftFoot") + pos.call("RightFoot")) * 0.5
	cad.y = 0.0; hom.y = 0.0
	ult = {"cadera": _yaw_de(cad.cross(Vector3.UP)), "pecho": _yaw_de(hom.cross(Vector3.UP)), "pie_i": _yaw_de(pi_), "pie_d": _yaw_de(pd),
		"tronco": rad_to_deg(atan2((c - h).dot(r), (c - h).y)), "cabeza_x": (c - pies).dot(r), "cadera_x": (h - pies).dot(r), "cabeza_y": c.y - p.global_position.y, "adel": rad_to_deg(atan2((c - h).dot(f), (c - h).y))}
func _cam(lado: Vector3, dist: float, alto := 1.0, fov := 40.0) -> void:
	var f: Vector3 = p.aim_world()
	var r := f.cross(Vector3.UP).normalized()
	var at: Vector3 = p.global_position + Vector3(0, alto, 0)
	cam.global_position = at + (r * lado.x + Vector3.UP * lado.y + f * lado.z).normalized() * dist
	cam.look_at(at, Vector3.UP)
	cam.fov = fov
	cam.current = true
func _foto(out: String, n: String) -> void:
	for v in [["frente", Vector3(0.0, 0.08, 1)], ["atras", Vector3(0.0, 0.18, -1)]]:
		_cam(v[1], 3.0, 0.95)
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.get_region(Rect2i(im.get_width() / 2 - 300, 0, 600, im.get_height())).save_png("%s/%s_%s.png" % [out, n, v[0]])
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else ""
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
	Opt.load_opts()
	g = GameS.new()
	g.map_script = LabMap
	g.map_estilo = "laboratorio"
	add_child(g)
	await get_tree().create_timer(1.0).timeout
	g.controller.set_physics_process(false)
	cam = Camera3D.new()
	cam.near = 0.02
	add_child(cam)
	p = g.player
	p.global_position = Vector3(37, 0, 15)
	p.aim_dir = Vector2(-1, 0)
	p.ik.get_skeleton().skeleton_updated.connect(_medir)
	await get_tree().create_timer(0.3).timeout
	var clips: Array = args[1].split(",") if args.size() > 1 else CLIPS
	print("%-22s %7s %7s %7s %7s %7s %7s" % ["clip", "cadera", "pecho", "pie izq", "pie der", "tronco", "adelante"])
	for n in clips:
		var c: String = n
		var rol := {"TACT_f": "tactico_lento_adelante", "TACT_r": "tactico_lento_derecha", "TACT_l": "tactico_lento_izquierda", "TACT_b": "tactico_lento_atras"}
		if rol.has(n):
			c = str(p.SET.ROLES[rol[n]].clip)
		p.lab_anim = c
		p.lab_speed = 1.0
		p.inp.crouch = c.begins_with("c")
		await get_tree().create_timer(0.45).timeout
		var s := {}
		for k in 16:
			await get_tree().create_timer(0.05).timeout
			var m := medir()
			for q in m:
				s[q] = float(s.get(q, 0.0)) + float(m[q]) / 16.0
		print("%-22s %7.0f %7.0f %7.0f %7.0f %7.1f %7.1f" % [n, s.cadera, s.pecho, s.pie_i, s.pie_d, s.tronco, s.adel])
		if out != "":
			await _foto(out, n)
	p.lab_anim = ""
	if args.size() > 2:                                    # tercer dato: armas → recto, inclinado a cada lado y a mitad de la recarga
		for id in args[2].split(","):
			p.give_weapon("secondary" if id in ["g17", "deagle", "m9"] else "primary", id)
			p.equip_now("secondary" if id in ["g17", "deagle", "m9"] else "primary")
			for ln in [0.0, -1.0, 1.0]:
				g._lean_val = ln
				await get_tree().create_timer(1.0).timeout
				await _foto(out, "%s_%s" % [id, {-1.0: "izq", 0.0: "recto", 1.0: "der"}[ln]])
			g._lean_val = 0.0
			await get_tree().create_timer(0.6).timeout
			p.weapon().mag = 1
			p.inp.reload = true
			await get_tree().create_timer(0.1).timeout
			p.inp.reload = false
			await get_tree().create_timer(0.8).timeout
			await _foto(out, "%s_recarga" % id)
		get_tree().quit()
		return
	print("INCLINARSE               cadera   pecho  tronco  cabeza_x cadera_x cabeza_y")
	for mov in [["quieto", false], ["agachado", true]]:
		p.inp.crouch = mov[1]
		for ln in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			g._lean_val = ln
			await get_tree().create_timer(1.1).timeout
			var m := medir()
			print("%-9s %5.1f %12.0f %7.0f %7.1f %8.2f %8.2f %8.2f" % [mov[0], ln, m.cadera, m.pecho, m.tronco, m.cabeza_x, m.cadera_x, m.cabeza_y])
			if out != "":
				await _foto(out, "%s_%s" % [mov[0], {-1.0: "izq", -0.5: "izq_medio", 0.0: "recto", 0.5: "der_medio", 1.0: "der"}[ln]])
	get_tree().quit()
