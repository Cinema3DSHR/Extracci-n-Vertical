extends Node
## Vista «mapa lineal» de C90 (colores sólidos tenues + aristas, sin texturas) desde varios ángulos de cámara, para decidir si conviene inclinar la cámara.
##   xvfb-run -a -s "-screen 0 1600x720x24" godot --path . --rendering-driver opengl3 tests/c90_lineal.tscn -- <carpeta>
const COL := {"patio": Color(0.80, 0.80, 0.76), "pared": Color(0.95, 0.94, 0.91), "pared_ext": Color(0.93, 0.89, 0.82), "madera_calida": Color(0.86, 0.74, 0.62),
	"madera_laminada": Color(0.9, 0.8, 0.66), "parquet": Color(0.88, 0.76, 0.60), "terrazo": Color(0.92, 0.9, 0.86), "baldosa": Color(0.9, 0.86, 0.8), "baldosa_gris": Color(0.82, 0.88, 0.93),
	"vidrio": Color(0.82, 0.92, 0.98), "puerta": Color(0.8, 0.66, 0.5), "seto": Color(0.72, 0.85, 0.7), "hoja": Color(0.72, 0.85, 0.7), "maceta": Color(0.8, 0.6, 0.5)}
var PAL := {}
func _ready() -> void:
	PAL = JSON.parse_string(FileAccess.get_file_as_string("res://tests/c90_paleta.json"))
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var g = load("res://systems/core/c90_game.gd").new()
	add_child(g)
	await _w(30)
	g.map.radius = -100.0
	g.controller.set_physics_process(false)
	g.camera.set_process(false)
	g.player.global_position = Vector3(10.0, 0, 11.0)
	g.player.aim_dir = Vector2(0, 1)
	_build(g.map.d)
	await _w(20)
	var sh := load("res://systems/render/tech_color.gdshader")
	for ang in [90.0, 75.0, 65.0, 55.0]:
		var th := deg_to_rad(90.0 - ang)
		var h := 13.0
		var tgt := Vector3(10, 0, 11)
		g.camera.global_position = tgt + Vector3(0, h * cos(th), h * sin(th))
		g.camera.look_at(tgt, Vector3.UP if ang < 89.0 else Vector3(0, 0, -1))
		await _w(8)
		get_viewport().get_texture().get_image().save_png(out.path_join("lineal_%d.png" % int(ang)))
	get_tree().quit()

func _build(d: Dictionary) -> void:
	var root := Node3D.new()
	add_child(root)
	var sh := load("res://systems/render/tech_color.gdshader")
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	var items: Array = []
	for f in d.pisos:
		items.append([Vector3(float(f.x) + float(f.w) * 0.5, -0.05 - (0.02 if str(f.m) == "patio" else 0.0), float(f.z) + float(f.d) * 0.5), Vector3(float(f.w), 0.1, float(f.d)), 0.0, str(f.m), true])
	for p in d.partes:
		if str(p.s) != "box":
			continue
		var t: Array = p.t
		var c: Array = p.c
		items.append([Vector3(float(c[0]), float(p.y0) + float(t[1]) * 0.5, float(c[1])), Vector3(float(t[0]), float(t[1]), float(t[2])), float(p.rot), str(p.m), false])
	for it in items:
		var pos: Vector3 = it[0]
		var size: Vector3 = it[1]
		var rot: float = it[2]
		var pc = PAL.get(it[3], [0.8, 0.8, 0.8])
		var col := Color(pc[0], pc[1], pc[2])
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("base", col)
		mi.material_override = m
		mi.transform = Transform3D(Basis(Vector3.UP, -deg_to_rad(rot)), pos)
		mi.set_meta("no_tech", true)
		root.add_child(mi)
		if size.y < 0.15 and it[4]:
			continue
		var b := Basis(Vector3.UP, -deg_to_rad(rot))
		var hs := size * 0.5
		var cs: Array = []
		for sx in [-1, 1]:
			for sy in [-1, 1]:
				for sz in [-1, 1]:
					cs.append(pos + b * Vector3(hs.x * sx, hs.y * sy, hs.z * sz))
		for i in 8:
			for j in range(i + 1, 8):
				if (i ^ j) in [1, 2, 4]:
					im.surface_add_vertex(cs[i])
					im.surface_add_vertex(cs[j])
	im.surface_end()
	var ln := MeshInstance3D.new()
	ln.mesh = im
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.albedo_color = Color(0.14, 0.14, 0.15)
	ln.material_override = lm
	ln.set_meta("no_tech", true)
	root.add_child(ln)
func _w(n: int) -> void:
	for i in n:
		await get_tree().process_frame
