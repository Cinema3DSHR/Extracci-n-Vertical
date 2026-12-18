extends Node3D
## Revisión del LAB-02 HORNEADO (Release lab02-horneado-v1 de Cinema3DSHR): arma cada zona (triángulos + atlas WebP) SIN luces del motor
## (material sin sombreado: toda la luz es la de Cycles) y los vidrios grandes aparte (transparencia simple). Saca las mismas tomas de la vista previa.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --resolution 1600x900 tools/laboratorio/horneado.tscn -- <carpeta_horneado> <salida> [toma ...]
var cam: Camera3D

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var dir: String = a[0]
	var out: String = a[1]
	var solo: Array = a.slice(2)
	DirAccess.make_dir_recursive_absolute(out)
	var tris := 0
	for f in DirAccess.get_files_at(dir):
		if not (f.begins_with("lab_z") and f.ends_with(".json.gz")):
			continue
		var raw := FileAccess.get_file_as_bytes(dir.path_join(f))
		var txt := raw.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).get_string_from_utf8()
		var d: Dictionary = JSON.parse_string(txt)
		var m: Dictionary = d.malla
		var v: Array = m.v
		var uv: Array = m.uv
		var pv := PackedVector3Array()
		var pu := PackedVector2Array()
		pv.resize(v.size() / 3)
		pu.resize(uv.size() / 2)
		for i in pv.size():
			pv[i] = Vector3(v[i * 3], v[i * 3 + 1], v[i * 3 + 2])
			pu[i] = Vector2(uv[i * 2], uv[i * 2 + 1])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = pv
		arr[Mesh.ARRAY_TEX_UV] = pu
		var me := ArrayMesh.new()
		me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var im := Image.load_from_file(dir.path_join(f.replace(".json.gz", ".webp")))
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.albedo_texture = ImageTexture.create_from_image(im)
		sm.cull_mode = BaseMaterial3D.CULL_DISABLED
		var mi := MeshInstance3D.new()
		mi.mesh = me
		mi.material_override = sm
		add_child(mi)
		tris += int(m.n)
	# vidrios (no se hornean): de la descripción del mapa
	var L: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/laboratorio.json"))
	var vm := StandardMaterial3D.new()
	vm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	vm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vm.albedo_color = Color(0.55, 0.7, 0.78, 0.16)
	for p in L.partes:
		if str(p.m) != "vidrio_lab" and str(p.m) != "vidrio_ext":
			continue
		var bm := BoxMesh.new()
		bm.size = Vector3(float(p.t[0]), float(p.t[1]), float(p.t[2]))
		var g := MeshInstance3D.new()
		g.mesh = bm
		g.material_override = vm
		g.position = Vector3(float(p.c[0]), float(p.y0) + float(p.t[1]) * 0.5, float(p.c[1]))
		g.rotation.y = -deg_to_rad(float(p.rot))
		add_child(g)
	print("triángulos horneados ", tris)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.01, 0.012, 0.02)
	add_child(env)
	cam = Camera3D.new()
	cam.fov = 70.0
	cam.far = 200.0
	add_child(cam)
	cam.make_current()
	var Y := 4.6
	var tomas := {
		"vestibulo_A": [Vector3(5.0, 1.7, 29.3), Vector3(6.0, 1.0, 19.0)],
		"analisis_A": [Vector3(21.6, 1.7, 29.2), Vector3(12.0, 0.8, 19.5)],
		"distribuidor_A": [Vector3(7.0, 1.7, 17.0), Vector3(15.5, 1.2, 11.0)],
		"servidores_A": [Vector3(8.0, 1.7, 9.0), Vector3(1.5, 1.0, 1.0)],
		"esclusa_A": [Vector3(17.0, 1.7, 0.8), Vector3(23.5, 1.0, 15.0)],
		"galeria_nucleo": [Vector3(25.2, 1.7, 15.0), Vector3(45.0, 1.4, 15.0)],
		"genetica_A": [Vector3(21.6, Y + 1.7, 29.2), Vector3(12.0, Y + 0.8, 19.5)],
		"control_A": [Vector3(9.3, Y + 1.7, 9.4), Vector3(3.5, Y + 0.8, 0.5)],
		"vestuario_A": [Vector3(9.4, Y + 1.7, 18.6), Vector3(2.0, Y + 1.0, 28.0)],
		"puente": [Vector3(24.6, Y + 1.7, 5.5), Vector3(49.0, Y + 1.4, 5.5)],
		"tunel": [Vector3(24.8, -Y + 1.7, 24.75), Vector3(49.0, -Y + 1.2, 24.75)],
		"maquinas_A": [Vector3(23.4, -Y + 1.9, 9.4), Vector3(11.0, -Y + 0.8, 1.0)],
		"anden_A": [Vector3(10.6, -Y + 1.7, 29.4), Vector3(23.5, -Y + 1.0, 23.0)],
		"escalera_A": [Vector3(5.6, 1.9, 17.7), Vector3(1.6, -0.6, 12.2)],
		"galeria_oeste": [Vector3(24.4, 1.7, 15.0), Vector3(31.0, 1.2, 15.0)],
		"puente_costado": [Vector3(26.0, Y + 1.7, 5.5), Vector3(40.0, Y + 1.0, 4.0)],
		"tunel_costado": [Vector3(26.0, -Y + 1.7, 24.75), Vector3(38.0, -Y + 0.8, 26.5)],
		"distribuidor_P1": [Vector3(7.0, Y + 1.7, 14.0), Vector3(15.0, Y + 1.0, 14.0)],
		"criogenia_B": [Vector3(59.0, Y + 1.7, 9.4), Vector3(63.0, Y + 0.8, 0.8)],
		"deposito_B": [Vector3(65.0, -Y + 1.7, 18.6), Vector3(72.0, -Y + 0.8, 29.0)],
	}
	for k in tomas:
		if not solo.is_empty() and not solo.has(k):
			continue
		cam.global_position = tomas[k][0]
		cam.look_at(tomas[k][1], Vector3.UP)
		for _i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join("h_%s.png" % k))
		print("toma ", k)
	get_tree().quit()
