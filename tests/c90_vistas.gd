extends Node
## Maqueta (SIN Blender) para comparar ángulos de cámara del mapa C90: cajas con luz simple, sólo para elegir la vista.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 tests/c90_vistas.tscn -- <carpeta>
const MapS := preload("res://systems/map/c90_map.gd")
func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var d: Dictionary = MapS.data()
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.7, 0.72, 0.72)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.78, 0.85)
	e.ambient_light_energy = 0.9
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	sun.light_energy = 1.1
	add_child(sun)
	for f in d.pisos:
		_box(Vector3(float(f.x) + float(f.w) / 2, -0.05, float(f.z) + float(f.d) / 2), Vector3(float(f.w), 0.1, float(f.d)), 0.0, str(f.m))
	for p in d.partes:
		if str(p.s) != "box" and str(p.s) != "cyl":
			continue
		var t: Array = p.t
		var c: Array = p.c
		_box(Vector3(float(c[0]), float(p.y0) + float(t[1]) / 2, float(c[1])), Vector3(float(t[0]), float(t[1]), float(t[2])), float(p.rot), str(p.m))
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	# cada vista: [nombre, posición, punto al que mira, fov]
	var vistas := [
		["1_inclinada_80", Vector3(10, 15.0, 11.5), Vector3(10, 0, 6.5), 45.0],
		["2_inclinada_70", Vector3(10, 13.0, 15.0), Vector3(10, 0, 6.0), 45.0],
		["3_perspectiva_casa", Vector3(10, 24, 7), Vector3(10, 0, 7), 75.0],
		["4_dentro_salon", Vector3(10, 9.5, 4), Vector3(10, 0, 4), 62.0],
		["5_dentro_cocina", Vector3(16.5, 9.5, 11), Vector3(16.5, 0, 11), 62.0],
		["6_dentro_living", Vector3(3.5, 9.5, 11.5), Vector3(3.5, 0, 11.5), 62.0],
	]
	for v in vistas:
		cam.fov = v[3]
		cam.global_position = v[1]
		var up := Vector3(0, 0, -1) if absf((v[2] - v[1]).normalized().y) > 0.99 else Vector3.UP
		cam.look_at(v[2], up)
		for i in 3:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out.path_join(str(v[0]) + ".png"))
	get_tree().quit()

func _box(pos: Vector3, size: Vector3, rot: float, mat: String) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = MapS.FLAT.get(mat, Color(0.55 + 0.05 * float(mat.hash() % 5), 0.5, 0.45))
	if mat == "vidrio":
		m.albedo_color = Color(0.7, 0.85, 1.0)
	m.roughness = 0.9
	mi.material_override = m
	mi.transform = Transform3D(Basis(Vector3.UP, -deg_to_rad(rot)), pos)
	add_child(mi)
