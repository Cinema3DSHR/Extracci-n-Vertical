extends Node
## Capturas del agarre de las armas: tests/grip_shots.tscn -- <carpeta> id1 id2 ... (con el escenario de la pantalla de equipo; la Armería muestra el arma sola desde la 0.99.16)
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	if OS.get_environment("CHAR") != "":
		Settings.character_id = OS.get_environment("CHAR")
	var e := OperatorStage.new()
	e.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(e)
	e.focus(1.32, 1.9)
	for id in a.slice(1):
		e.hold(id)
		await _w(30)
		for yaw in [0.0, 50.0, -50.0, 180.0]:
			e._yaw = yaw
			e._update_cam()
			await _w(6)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out.path_join("%s_%d.png" % [id, int(yaw)]))
	get_tree().quit()
func _w(n: int) -> void:
	for i in n:
		await get_tree().process_frame
