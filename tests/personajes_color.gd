extends Node3D
## Los 6 personajes con sus colores reales (tech_color_vc sin aplanar). Con un shader viejo como 2.º argumento, arriba se ven con ese.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 tests/personajes_color.tscn -- <png> [shader_viejo]
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.56, 0.58)
	add_child(env)
	var filas := 2 if args.size() > 1 else 1
	var ids := ["alfa", "doc", "fantasma", "mortero", "vigia", "zapador"]
	for f in filas:
		for k in ids.size():
			var n := CharacterModel.instantiate(ids[k])
			add_child(n)
			n.position = Vector3(k * 0.9 - 2.25, -f * 2.0, 0)
			n.rotation_degrees.y = 20
			if f == 0 and filas == 2:
				for mi in n.find_children("*", "MeshInstance3D", true, false):
					var sm := ShaderMaterial.new()
					sm.shader = load(args[1])
					sm.next_pass = (mi.material_override as ShaderMaterial).next_pass
					mi.material_override = sm
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.1 * filas
	cam.position = Vector3(0, 0.9 - (filas - 1) * 1.0, 5)
	add_child(cam)
	cam.make_current()
	for k in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(args[0])
	get_tree().quit()
