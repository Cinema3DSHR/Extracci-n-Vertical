extends Node3D
## Visor de un mapa SIN hornear: la geometría exacta que se va a hornear (hornear.py … malla), con luces de prueba por sala. Sirve para revisar muebles y composición; la luz buena la hace Cycles.
##   python3 tools/mapas/visor.py <id> <carpeta>      (arma la malla y saca las fotos)
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var base := a[0]
	var out := a[1]
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
	var f := FileAccess.open(base + ".bin", FileAccess.READ).get_buffer(1 << 30).to_float32_array()
	var amb: Array = d.ambientes
	var sala := func(x: float, y: float, z: float) -> int:
		for i in amb.size():
			var r: Array = amb[i].rect
			if x >= r[0] and x <= r[2] and z >= r[1] and z <= r[3] and absf(y - float(amb[i].y) - 1.5) < 1.75:
				return i
		return amb.size()
	var o := 0
	for m in d.mats:
		var gr := {}
		for t in int(m.tri):
			var p: Array[Vector3] = []
			var u: Array[Vector2] = []
			for k in 3:
				p.append(Vector3(f[o], f[o + 1], f[o + 2])); u.append(Vector2(f[o + 3], f[o + 4])); o += 5
			var n := (p[1] - p[0]).cross(p[2] - p[0]).normalized()
			var c := (p[0] + p[1] + p[2]) / 3.0 + n * 0.06
			var g: int = sala.call(c.x, c.y, c.z)
			if not gr.has(g): gr[g] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array()]
			for k in [0, 2, 1]:
				gr[g][0].append(p[k]); gr[g][1].append(n); gr[g][2].append(u[k] if m.tex != "" else Vector2(p[k].x if absf(n.x) < 0.7 else p[k].z, p[k].z if absf(n.y) > 0.7 else p[k].y))
		var mat := StandardMaterial3D.new()
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.roughness = 0.85
		if m.tex != "" and FileAccess.file_exists(m.tex):
			var im := Image.load_from_file(m.tex); im.generate_mipmaps(); mat.albedo_texture = ImageTexture.create_from_image(im)
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			if float(m.em) > 0.0: mat.emission_enabled = true; mat.emission_texture = mat.albedo_texture; mat.emission_energy_multiplier = 0.75
		else:
			mat.albedo_color = Color(m.c[0], m.c[1], m.c[2]).linear_to_srgb()
			if float(m.em) > 0.0: mat.emission_enabled = true; mat.emission = mat.albedo_color; mat.emission_energy_multiplier = 0.9
			if float(m.grilla) > 0.0:
				var g2 := float(m.grilla); var im2 := Image.create(128, 128, false, Image.FORMAT_RGB8); im2.fill(Color.WHITE)
				for q in 128: for w in 4: im2.set_pixel(q, w, Color(0.6, 0.6, 0.6)); im2.set_pixel(w, q, Color(0.6, 0.6, 0.6))
				im2.generate_mipmaps(); mat.albedo_texture = ImageTexture.create_from_image(im2); mat.uv1_scale = Vector3.ONE / g2
		for g in gr:
			var ar := []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = gr[g][0]; ar[Mesh.ARRAY_NORMAL] = gr[g][1]; ar[Mesh.ARRAY_TEX_UV] = gr[g][2]
			var ms := ArrayMesh.new(); ms.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar); ms.surface_set_material(0, mat)
			var mi := MeshInstance3D.new(); mi.mesh = ms; mi.layers = 1 << (int(g) % 20); add_child(mi)
	for l in d.luces:
		var c := Color(l.color[0], l.color[1], l.color[2]); var e := float(l.e); var p := Vector3(l.c[0], l.y, l.c[1]); var i: int = sala.call(p.x, p.y - 0.1, p.z)
		var o2 := OmniLight3D.new(); o2.light_color = c; o2.light_energy = clampf(e / 34.0, 0.14, 1.5); o2.omni_range = clampf(2.0 + sqrt(e) * 0.9, 2.5, 8.0); o2.omni_attenuation = 1.1; o2.light_cull_mask = 1 << (i % 20); o2.light_specular = 0.0
		add_child(o2); o2.position = p - Vector3(0, 0.12, 0) if l.tipo != "foco" else p
	var we := WorldEnvironment.new(); var en := Environment.new(); en.background_mode = Environment.BG_COLOR; en.background_color = Color(0.03, 0.05, 0.10); en.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; en.ambient_light_color = Color(0.62, 0.66, 0.78); en.ambient_light_energy = 0.34; en.tonemap_mode = Environment.TONE_MAPPER_FILMIC; we.environment = en; add_child(we)
	var cam := Camera3D.new(); cam.fov = 72.0; cam.near = 0.05; add_child(cam); cam.make_current()
	var fo: Array = d.fotos
	for s in range(2, a.size()):
		var q := a[s].split_floats(","); fo.append({"n": "x%d" % (s - 1), "cam": [q[0], q[1], q[2]], "mira": [q[3], q[4], q[5]]})
	for q in fo:
		if a.size() > 2 and not str(q.n).begins_with("x"): continue
		cam.global_position = Vector3(q.cam[0], q.cam[1], q.cam[2]); cam.look_at(Vector3(q.mira[0], q.mira[1], q.mira[2]))
		for k in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [out, base.get_file(), q.n], 0.88)
	print("fotos ", fo.size(), " · triángulos ", d.tri)
	get_tree().quit()
