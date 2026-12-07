extends Node
## Vista completa del edificio Aurora en Godot (cámara ortográfica de costado): tools/aurora/vista.tscn -- <carpeta>
func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	get_window().size = Vector2i(2400, 600)
	var tb := TowerBuilder.new()
	add_child(tb)
	tb.build(Aurora.data())
	for e in tb.enemies:
		e.queue_free()
	for c in tb.get_children():
		if c is Node3D and not (str(c.name).begins_with("Piso") or str(c.name).begins_with("Azotea")):
			c.visible = false
	for c in tb.covers.values():
		c.visible = false
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	add_child(cam)
	cam.current = true
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.size = 88.0
	cam.global_position = Vector3(42.0, 4.5, 60.0)
	cam.look_at(Vector3(42.0, 4.5, 0.0))
	for k in 8:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out.path_join("edificio.png"))
	get_tree().quit()
