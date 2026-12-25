extends Node
## Íconos de casco y mochila (assets/equipo/ic_<id>.webp, 320²) con los modelos y la tela nuevos.
## xvfb-run -a godot --path . --rendering-driver opengl3 tools/equipo/iconos.tscn -- [tela]
const EQUIPO := preload("res://systems/actor/equipo.gd")
func _ready() -> void:
	var t: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else "coyote"
	for id in ["pack_1", "pack_2", "pack_3", "pack_4", "helmet_1", "helmet_2", "helmet_3", "helmet_4"]:
		var vp := SubViewport.new()
		vp.size = Vector2i(640, 640)
		vp.transparent_bg = true
		vp.own_world_3d = true
		vp.msaa_3d = Viewport.MSAA_4X
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(vp)
		var n := EQUIPO.pieza(id, t)
		vp.add_child(n)
		var bb := n.get_aabb()
		var c := Camera3D.new()
		c.projection = Camera3D.PROJECTION_ORTHOGONAL
		vp.add_child(c)
		var d := (Vector3(-0.55, 0.32, -0.8) if id.begins_with("pack") else Vector3(0.75, 0.28, 0.8)).normalized()
		var m := bb.get_center()
		c.look_at_from_position(m + d * 3.0, m)
		var r := Rect2()
		for i in 8:
			var q := c.global_transform.affine_inverse() * bb.get_endpoint(i)
			r = Rect2(q.x, q.y, 0, 0) if i == 0 else r.expand(Vector2(q.x, q.y))
		c.size = maxf(r.size.x, r.size.y) * 0.98
		c.translate_object_local(Vector3(r.get_center().x, r.get_center().y, 0))
		for _i in 4:
			await get_tree().process_frame
		var im := vp.get_texture().get_image()
		im.resize(320, 320, Image.INTERPOLATE_LANCZOS)
		im.save_webp("res://assets/equipo/ic_%s.webp" % id, true, 0.92)
		vp.queue_free()
	get_tree().quit()
