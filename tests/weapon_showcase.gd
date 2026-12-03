extends Node3D
## Exhibición de armas en el estilo del juego (líneas + superficies lisas con un color por pieza), de costado sobre fondo liso.
## Uso: xvfb-run -a godot --path . --rendering-driver opengl3 tests/weapon_showcase.tscn -- <carpeta> [arma ...]
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[0]
	DirAccess.make_dir_recursive_absolute(out)
	var ids: Array = a.slice(1) if a.size() > 1 else ["m4a1", "ak47", "awp_1", "shotgun_1", "m1911"]
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.93, 0.94, 0.96)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var shown := 0
	for id in ids:
		if Firearm.all_stats().has(str(id)):
			shown += 1
	var i := 0
	for id in ids:
		if not Firearm.all_stats().has(str(id)):
			continue
		var f := Firearm.create(str(id))
		add_child(f)
		var cols := 1 if shown == 1 else 2
		var rows := int(ceil(float(shown) / float(cols)))
		f.position = Vector3(1.05 * (float(i % cols) - float(cols - 1) * 0.5), 0.5 * (float(rows - 1) * 0.5 - float(i / cols)), 0)
		f.rotation = Vector3(0, -PI * 0.5, 0)       # de costado, el caño a la derecha
		i += 1
	var cam := Camera3D.new()
	cam.fov = 30.0
	add_child(cam)
	cam.position = Vector3(0.0, 0.0, 2.6 if shown > 1 else 1.5)
	cam.look_at(Vector3.ZERO, Vector3.UP)
	cam.current = true
	for k in 30:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out.path_join("armas_%d.png" % shown))
	get_tree().quit()
