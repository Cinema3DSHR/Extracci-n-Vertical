extends Node
## Control de las cajas de cargador (data/agarres.json → mag): cada arma de costado, arriba sin el cargador y abajo SÓLO el cargador.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 tests/cargadores_shots.tscn -- <carpeta> [arma ...]
const ACT := preload("res://systems/actor/c90_actor.gd")
const CLIP_SH := {"arma_textura": preload("res://systems/render/c90_arma_textura_clip.gdshader"), "arma_color": preload("res://systems/render/c90_arma_color_clip.gdshader")}
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	var ids: Array = args.slice(1)
	if ids.is_empty():
		for k in Firearm.all_stats():
			if ACT.agarre_de(k).has("mag"):
				ids.append(k)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.6, 0.65)
	add_child(env)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	add_child(cam)
	for id in ids:
		var tops := []
		for modo in [1.0, -1.0]:
			var f := Firearm.create(id)
			ACT.ajustar_arma(f)
			add_child(f)
			var a := ACT.agarre_de(id)
			var b: Dictionary = a.mag
			for mi in f.model.find_children("*", "MeshInstance3D", true, false):
				var m := mi as MeshInstance3D
				for si in m.mesh.get_surface_count():
					var orig := m.get_active_material(si) as ShaderMaterial
					if orig == null:
						continue
					var kind := orig.shader.resource_path.get_file().get_basename()
					if not CLIP_SH.has(kind):
						continue
					var nm := ShaderMaterial.new()
					nm.shader = CLIP_SH[kind]
					for u in orig.shader.get_shader_uniform_list():
						nm.set_shader_parameter(u.name, orig.get_shader_parameter(u.name))
					nm.set_shader_parameter("clip_c", Vector3(b.c[0], b.c[1], b.c[2]))
					nm.set_shader_parameter("clip_h", Vector3(b.h[0], b.h[1], b.h[2]))
					nm.set_shader_parameter("clip_modo", modo)
					m.set_surface_override_material(si, nm)
			var L := float(f.length)
			cam.size = L * 1.15
			cam.global_position = Vector3(3.0, 0.0, 0.0)
			cam.look_at(Vector3(0, 0, 0), Vector3.UP)
			for i in 4:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			tops.append(get_viewport().get_texture().get_image())
			f.queue_free()
			await get_tree().process_frame
		var img := Image.create(1280, 1440, false, Image.FORMAT_RGBA8)
		img.blit_rect(tops[0], Rect2i(0, 0, 1280, 720), Vector2i(0, 0))
		img.blit_rect(tops[1], Rect2i(0, 0, 1280, 720), Vector2i(0, 720))
		img.save_png(out.path_join("%s.png" % id))
	get_tree().quit()
