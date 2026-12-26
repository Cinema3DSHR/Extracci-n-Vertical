extends Node
## LÁMINA DEL CORTE: MERIDIANO abierto al medio, con las imágenes del juego. Cada sector se fotografía de frente con la cámara recortando todo lo que queda delante de un
## plano (justo en el plano, todos encajan a escala); tools/mundo/corte.py los junta con los nombres.
##   xvfb-run -a -s "-screen 0 640x360x24" godot --path . --rendering-driver opengl3 tests/corte.tscn -- <carpeta> <px por metro> <parte> <de cuántas> [sector,…]
const D := 24.0                 ## m de la cámara al plano de corte: más cerca, más se ven los pisos y los techos
const PLANO := {"subte": 29.4, "terraza": 33.0}
const JUNTOS := {"galeria_o": "galeria_e", "cochera_o": "cochera_e"}        ## un solo ambiente en dos sectores: una sola foto
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(a[0])
	var ppm := float(a[1])
	var t = load("res://tests/corte_map.gd").new()
	t.variante = "29:5"
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)
	vp.transparent_bg = true
	vp.add_child(t)
	t.build()
	t.set_process(false)
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.make_current()
	var ids: Array = t._por.keys()
	if a.size() > 4:
		ids = Array(a[4].split(","))
	for i in ids.size():
		if i % int(a[3]) != int(a[2]):
			continue
		var id: String = ids[i]
		var s = t._por.get(id)
		if s == null:
			print("no está ", id)
			continue
		if id in JUNTOS.values():
			continue
		t.armar([s] + ([t._por[JUNTOS[id]]] if JUNTOS.has(id) else []))
		var q: Dictionary = t._sect[s]
		var r: Rect2 = Rect2(q.rect[0], q.rect[1], q.rect[2], q.rect[3])
		if JUNTOS.has(id):
			r.size.x *= 2.0
		var alto: float = float(q.pisos) * t.ALTO + (3.0 if id in ["terraza", "azotea"] else 0.0)
		vp.size = Vector2i(roundi(r.size.x * ppm), roundi(alto * ppm))
		var z: float = float(PLANO.get(id, 8.0 if r.position.y < 0.0 else 32.5))
		cam.position = Vector3(r.get_center().x, s.piso * t.ALTO - 0.3 + alto * 0.5, z + D)
		cam.near = D
		cam.far = D + 60.0
		cam.keep_aspect = Camera3D.KEEP_HEIGHT
		cam.fov = rad_to_deg(2.0 * atan(alto * 0.5 / D))
		for _k in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image()
		im.save_png("%s/%s.png" % [a[0], id])
	print("CORTE listo ", a[2])
	get_tree().quit()
