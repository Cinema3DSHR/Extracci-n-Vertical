extends Node
func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var g = load("res://systems/core/anim_lab.gd").new()
	add_child(g)
	await _w(40)
	for c in ["lab_step_left", "lab_crawl_low", "lab_d_knocked_down", "lab_inj_arm_walk"]:
		g._select(c)
		g.yaw = 35.0; g.pitch = 28.0
		await _w(25)
		get_viewport().get_texture().get_image().save_png(out.path_join(c + ".png"))
		print("LAB ", c, " anim=", g.actor._anim, " lbl=", g._lbl.text)
	g.pitch = 89.0
	g._select("walk_l")
	await _w(25)
	get_viewport().get_texture().get_image().save_png(out.path_join("arriba.png"))
	get_tree().quit()
func _w(n: int) -> void:
	for i in n:
		await get_tree().process_frame
