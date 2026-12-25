extends Node
## Capturas de la armería (operador con su arma y el arma de cerca) para revisar colores, sin pasar por el menú.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 tests/armeria_shots.tscn -- <carpeta> [arma ...]
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	preload("res://tests/alijo.gd").perfil()
	var ui := CanvasLayer.new()
	add_child(ui)
	var ar := Armory.new()
	ui.add_child(ar)
	await _w(30)
	get_viewport().get_texture().get_image().save_png(out + "/armeria.png")
	var ids: Array = args.slice(1) if args.size() > 1 else ["m4a1", "ak47"]
	for id in ids:
		if not Firearm.all_stats().has(id):
			continue
		ar._select(id)
		ar._focus_weapon()
		await _w(30)
		get_viewport().get_texture().get_image().save_png("%s/armeria_%s.png" % [out, id])
	get_tree().quit()
func _w(n: int) -> void:
	for k in n:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
