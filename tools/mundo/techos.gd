extends Node
## Foto desde arriba del techo del shopping (la terraza y la azotea ya horneadas): la ve quien mira para abajo desde una ventana de la torre (mundo_map.gd, `_hacer_ciudad`).
##   xvfb-run -a -s "-screen 0 640x360x24" godot --path . --rendering-driver opengl3 tools/mundo/techos.tscn -- <carpeta>   →  terraza.png y azotea.png (10 px/m)
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(a[0])
	var t = load("res://tests/corte_map.gd").new()
	t.variante = "29:5"
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	vp.transparent_bg = true
	add_child(vp)
	vp.add_child(t)
	t.build()
	t.set_process(false)
	if t.ciudad != null:
		t.ciudad.queue_free()
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	cam.make_current()
	for id in ["terraza", "azotea"]:
		var s = t._por[id]
		t.armar([s])
		var r: Rect2 = s.rect
		vp.size = Vector2i(r.size * 40.0)
		cam.size = r.size.y                                 # el alto de la foto, en metros
		cam.near = 0.5
		cam.far = 40.0
		var c := r.get_center()
		cam.global_transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(c.x, s.piso * t.ALTO + 20.0, c.y))
		for i in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image()
		im.resize(int(r.size.x * 10), int(r.size.y * 10), Image.INTERPOLATE_LANCZOS)
		im.save_png("%s/%s.png" % [a[0], id])
		print("TECHO ", id, " ", im.get_size(), " ", r)
	get_tree().quit()
