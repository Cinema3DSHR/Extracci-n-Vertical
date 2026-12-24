extends Node
## Fotos de costado de las armas para la Armería, el Depósito y la Tienda → systems/ui/armas/<id>.webp (360×140, fondo transparente).
## Así el teléfono no carga 14 modelos para mostrar una lista. Repetir si se agrega o cambia un arma:
##   xvfb-run -a -s "-screen 0 640x360x24" godot --path . --rendering-driver opengl3 tools/ui/iconos_armas.tscn
const T := Vector2i(1080, 420)
func _ready() -> void:
	var vp := SubViewport.new()
	vp.size = T
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 0.05
	cam.far = 20.0
	vp.add_child(cam)
	var n := 0
	for id in Firearm.all_stats():
		var w = Firearm.create(str(id))
		vp.add_child(w)
		w.rotation = Vector3(0, PI * 0.5, 0)
		for i in 3: await get_tree().process_frame
		var box := AABB()
		var uno := true
		for mi in w.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null or not mi.is_visible_in_tree() or mi.name == "Lineas":
				continue
			var bb: AABB = mi.global_transform * mi.get_aabb()
			box = bb if uno else box.merge(bb)
			uno = false
		var c := box.get_center()
		cam.size = maxf(box.size.y * 1.12, box.size.x * 1.06 * T.y / T.x)
		cam.look_at_from_position(Vector3(c.x, c.y, 3.0), c, Vector3.UP)
		for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8)
		im.fix_alpha_edges()
		im.resize(360, 140, Image.INTERPOLATE_LANCZOS)
		var lum := 0.0                             # las armas negras se levantan hasta que se lean sobre el fondo oscuro del menú
		var peso := 0.0
		for y in range(0, 140, 2):
			for x in range(0, 360, 2):
				var c2 := im.get_pixel(x, y)
				lum += c2.get_luminance() * c2.a
				peso += c2.a
		im.adjust_bcs(clampf(0.34 / maxf(lum / maxf(peso, 1.0), 0.05), 1.0, 2.6), 1.0, 1.0)
		im.save_webp("res://systems/ui/armas/%s.webp" % id, true, 0.86)
		w.queue_free()
		n += 1
	print("ARMAS ", n)
	get_tree().quit()
