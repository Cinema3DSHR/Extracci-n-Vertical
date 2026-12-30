extends Node
## TU OPERADOR: fotos de las tres hojas y control de que cada especialidad y habilidad tiene su foto.
##   xvfb-run -a -s "-screen 0 1600x720x24" godot --path . --rendering-driver opengl3 --resolution 1600x720 --fixed-fps 30 tests/operador_ui_shots.tscn -- <carpeta>
const OP := preload("res://systems/ui/operador_ui.gd")
const HAB := preload("res://systems/actor/habilidades.gd")
const ESP := preload("res://systems/actor/especialidades.gd")
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var mal := 0
	for id in ESP.ORDEN + HAB.H.keys().map(func(q): return "h_" + q):
		if OP.foto(id) == null:
			mal += 1
			print("  FALTA la foto de ", id)
	print("== OPERADOR: %d fallas ==" % mal)
	if a.is_empty():
		get_tree().quit(int(mal > 0))
		return
	DirAccess.make_dir_recursive_absolute(a[0])
	Profile.reset()
	Profile.xp = 60000
	for h in ["esp", "hab", "dat"]:
		OP.hoja = h
		var o = OP.new()
		add_child(o)
		for i in 12: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/op_%s.png" % [a[0], h])
		if h == "esp":
			for q in ["carga", "tirador"]:
				o._ver = q
				o.armar()
				for i in 6: await get_tree().process_frame
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/op_esp_%s.png" % [a[0], q])
		o.queue_free()
	get_tree().quit()
