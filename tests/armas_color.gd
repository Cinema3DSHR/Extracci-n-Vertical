extends Node3D
## Hoja de contacto de las armas (piel con colores reales): una cuadrícula con todas, fondo gris medio, para revisar colores.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 tests/armas_color.tscn -- <png> [id ...]
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var ids := []
	for k in range(1, args.size()):
		ids.append(args[k])
	if ids.is_empty():
		for f in DirAccess.get_files_at("res://assets/lined/weapons_skin"):
			if f.ends_with(".scn"):
				ids.append(f.get_basename())
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.56, 0.58)
	add_child(env)
	var cols := 6 if ids.size() > 8 else mini(ids.size(), 3)
	var rows := int(ceil(ids.size() / float(cols)))
	for i in ids.size():
		var n := (load("res://assets/lined/weapons_skin/%s.scn" % ids[i]) as PackedScene).instantiate() as Node3D
		var w := Node3D.new()
		add_child(w)
		w.add_child(n)
		var ab := AABB()
		var first := true
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = (mi as MeshInstance3D).get_aabb()
			ab = b if first else ab.merge(b)
			first = false
		n.position = -ab.get_center()
		if OS.has_environment("SIN_CONTORNO"):
			for mi in n.find_children("*", "MeshInstance3D", true, false):
				var mm = (mi as MeshInstance3D).mesh.surface_get_material(0)
				if mm is ShaderMaterial: mm.next_pass = null
		w.scale = Vector3.ONE * (0.9 / maxf(ab.get_longest_axis_size(), 0.01))
		w.rotation_degrees = Vector3(0, -90 if ab.size.z > ab.size.x else 0, 0)
		w.position = Vector3((i % cols) * 1.0, -(i / cols) * 0.55, 0)
		var l := Label3D.new()
		l.text = str(ids[i])
		l.font_size = 24
		l.pixel_size = 0.002
		l.position = Vector3((i % cols) * 1.0, -(i / cols) * 0.55 - 0.2, 0.1)
		add_child(l)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(rows * 0.55 + 0.15, cols * 1.0 / 1.78 + 0.1)
	cam.position = Vector3((cols - 1) * 0.5, -(rows - 1) * 0.55 * 0.5, 5)
	add_child(cam)
	cam.make_current()
	for k in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()
