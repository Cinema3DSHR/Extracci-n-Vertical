extends Node
## Capturas del laboratorio: procedurales del operador a mitad de la acción (para revisar agarres, hombros y que el arma no atraviese el cuerpo).
## Uso: xvfb-run -a godot --path . --rendering-driver opengl3 tests/anim_lab_shot.tscn -- <carpeta> [lista,separada,por,comas]
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	var g = load("res://systems/core/anim_lab.gd").new()
	add_child(g)
	await _w(40)
	g._layer.visible = false
	# [demo, segundos de espera, yaw de cámara (180 = de frente al operador, que mira al norte), pitch]
	var plan := [["proc:hombro_izq", 0.8, 200.0, 15.0], ["proc:hombro_izq", 0.8, 0.0, 60.0], ["proc:asomarse_izq", 1.5, 160.0, 15.0],
		["proc:recarga_vacio", 0.5, 215.0, 15.0], ["proc:recarga_vacio", 1.1, 215.0, 15.0], ["proc:recarga_vacio", 1.6, 215.0, 15.0],
		["proc:recarga_pistola", 1.75, 215.0, 15.0], ["proc:recarga_escopeta", 1.0, 215.0, 15.0], ["proc:recarga_cerrojo", 3.0, 215.0, 15.0],
		["proc:guardar_fusil", 0.15, 215.0, 15.0], ["proc:guardar_fusil", 0.3, 130.0, 15.0], ["proc:guardar_fusil", 1.2, 0.0, 15.0],
		["proc:puerta_mano", 0.35, 230.0, 25.0], ["proc:patada", 0.55, 90.0, 10.0], ["proc:mochila", 1.0, 215.0, 25.0],
		["proc:mochila", 2.5, 215.0, 25.0], ["proc:tendido", 2.0, 215.0, 25.0], ["proc:ventana", 0.45, 260.0, 10.0],
		["proc:muerte_izq", 2.5, 215.0, 25.0], ["proc:arrastre", 1.6, 215.0, 30.0], ["proc:culatazo", 0.85, 250.0, 15.0], ["proc:impacto_izq", 0.3, 215.0, 15.0]]
	if args.size() > 1:
		var only: Array = Array(args[1].split(","))
		plan = plan.filter(func(p): return only.has(str(p[0]).substr(5)))
	var i := 0
	for p in plan:
		g._select(p[0])
		g.yaw = p[2]; g.pitch = p[3]; g.dist = 2.6
		var t_end: float = Time.get_ticks_msec() + float(p[1]) * 1000.0
		while Time.get_ticks_msec() < t_end:
			if is_instance_valid(g.actor):
				g.target = g.actor.global_position + Vector3(0, 0.75 if g.actor.posture == "stand" else 0.45, 0)
			await get_tree().process_frame
		i += 1
		var fn := "%02d_%s_%.2f.png" % [i, str(p[0]).substr(5), p[1]]
		get_viewport().get_texture().get_image().save_png(out.path_join(fn))
		var a = g.actor
		print("LAB ", fn, " anim=", a._anim, " proc=", a._proc.get("id", ""), " sh=", snappedf(a._sh, 0.01), " posture=", a.posture,
			" reachR=", snappedf(a.ik.reach_err_r, 0.001), " reachL=", snappedf(a.ik.reach_err_l, 0.001), " twist=", snappedf(rad_to_deg(a.xik.twist_now), 0.1))
	get_tree().quit()
func _w(n: int) -> void:
	for i in n:
		await get_tree().process_frame
