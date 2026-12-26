extends Node
## Las fotos de los guilli puestos (assets/equipo/ic_guilli_N.webp) y, con una carpeta, una lámina para mirar.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --resolution 1600x900 tools/oliver/guilli_foto.tscn -- [lámina.png]
const EQ := preload("res://systems/actor/equipo.gd")
const ActorS := preload("res://systems/actor/c90_actor.gd")

func _ready() -> void:
	var ar := OS.get_cmdline_user_args()
	var v := SubViewport.new()
	v.size = Vector2i(1500, 620)
	v.transparent_bg = true
	v.own_world_3d = true
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(v)
	var st := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = WorldBoundaryShape3D.new()
	st.add_child(c)
	v.add_child(st)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.05
	v.add_child(cam)
	cam.position = Vector3(0, 0.95, -float(ar[1]) if ar.size() > 1 else -4.0)
	cam.look_at(Vector3(0, 0.95, 0))
	var l := []
	for i in 6:
		var a = ActorS.new()
		a.team = 9
		a.character_id = "oliver"
		v.add_child(a)
		a.global_position = Vector3(2.05 - i * 0.82, 0.02, 0)
		a.give_weapon("primary", "m4a1")
		a.equip_now("primary")
		var p := [Gear.piece("guilli_%d" % (i + 1)), Gear.piece("helmet_3"), Gear.piece("vest_3")]
		EQ.vestir(a, EQ.de_piezas(p, ["oliva", "", "oliva", "oliva", "coyote", ""][i]), ["oliva", "grafito", "oliva", "oliva", "coyote", "grafito"][i])
		l.append(a)
	for k in 90:
		for a in l:
			a.aim_dir = Vector2(-0.55, 1).normalized()
		await get_tree().physics_frame
	await RenderingServer.frame_post_draw
	var im := v.get_texture().get_image()

	if ar.size() > 0:
		im.save_png(ar[0])
	for i in 6:
		var x: float = cam.unproject_position(l[i].global_position).x
		var q := im.get_region(Rect2i(int(x) - 130, 0, 260, 620))
		q = q.get_region(q.get_used_rect())
		q.resize(int(208.0 * q.get_width() / q.get_height()), 208, Image.INTERPOLATE_LANCZOS)
		q.save_webp("res://assets/equipo/ic_guilli_%d.webp" % (i + 1), true, 0.9)
	get_tree().quit()
