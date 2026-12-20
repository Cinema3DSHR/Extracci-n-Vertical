extends SceneTree
## Arma con TEXTURAS PROPIAS (horneadas en Cinema3DSHR, flujo texturizar_armas.yml → Release armas-texturas-vN): reemplaza la piel
## assets/lined/weapons_skin/<id>.scn por la malla del GLB texturizado (misma forma y mismo marco que el original: Blender sólo unió
## vértices y alisó normales) con el shader arma_textura (color + normales + ORM, sin luces del motor) y el contorno de siempre.
## Conserva los marcadores (Grip, Support, Muzzle, Sight) de la piel anterior; firearm.gd no cambia.
## Texturas: assets/weapons_tex/<id>_color.webp, _normal.webp, _orm.webp (importadas en VRAM: ETC2 en Android).
## Uso: godot --headless --path . --script tools/weapon_skin/textura_real.gd -- <id> <arma_real.glb>
func _init() -> void:
	var a := Array(OS.get_cmdline_user_args())
	if a.size() < 2:
		print("uso: -- <id> <arma_real.glb>")
		quit(1)
		return
	_hacer(str(a[0]), str(a[1]))
	quit()

func _hacer(id: String, glb: String) -> void:
	var sp := "res://assets/lined/weapons_skin/%s.scn" % id
	var old := (load(sp) as PackedScene).instantiate() as Node3D
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(glb, st) != OK:
		print("no se pudo leer ", glb)
		return
	var scene := doc.generate_scene(st)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/lined/s/arma_textura.gdshader")
	mat.set_shader_parameter("tex_color", load("res://assets/weapons_tex/%s_color.webp" % id))
	mat.set_shader_parameter("tex_normal", load("res://assets/weapons_tex/%s_normal.webp" % id))
	mat.set_shader_parameter("tex_orm", load("res://assets/weapons_tex/%s_orm.webp" % id))
	var om := ShaderMaterial.new()
	om.shader = load("res://systems/render/tech_outline.gdshader")
	mat.next_pass = om
	var punto := ShaderMaterial.new()
	punto.shader = load("res://assets/lined/s/arma_color.gdshader")
	var imesh := ImporterMesh.new()          # (las versiones livianas para la distancia se generan al final)
	var tris := 0
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		var xf := (mi as Node3D).global_transform if (mi as Node3D).is_inside_tree() else _xf(mi, scene)
		for s in m.get_surface_count():
			var arr := m.surface_get_arrays(s)
			var mname := ""
			var sm := m.surface_get_material(s)
			if sm != null:
				mname = sm.resource_name
			var es_punto := mname.findn("punto") >= 0 or mname.findn("emis") >= 0
			var t := SurfaceTool.new()
			t.create_from_arrays(arr)
			var a2 := t.commit_to_arrays()
			var v: PackedVector3Array = a2[Mesh.ARRAY_VERTEX]
			var nn: PackedVector3Array = a2[Mesh.ARRAY_NORMAL]
			for i in v.size():
				v[i] = xf * v[i]
				nn[i] = (xf.basis * nn[i]).normalized()
			a2[Mesh.ARRAY_VERTEX] = v
			a2[Mesh.ARRAY_NORMAL] = nn
			if es_punto:
				var cc := PackedColorArray()
				cc.resize(v.size())
				cc.fill(Color(1.0, 0.16, 0.08))
				a2[Mesh.ARRAY_COLOR] = cc
				a2[Mesh.ARRAY_TANGENT] = null
				a2[Mesh.ARRAY_TEX_UV] = null
			else:
				if a2[Mesh.ARRAY_TANGENT] == null:
					var t2 := SurfaceTool.new()
					t2.create_from_arrays(a2)
					t2.generate_tangents()
					a2 = t2.commit_to_arrays()
			imesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, a2, [], {}, punto if es_punto else mat, "", Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
			tris += (a2[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			print("  superficie ", mname, " punto=", es_punto, " vert=", v.size())
	scene.free()
	# VERSIÓN LIVIANA PARA LA DISTANCIA (pedido del dueño: «no cargar todos los polígonos»): el simplificador de Godot (meshoptimizer)
	# arma varias versiones con menos triángulos sobre los mismos vértices (mismas UV: la textura sirve igual) y el motor elige sola
	# según el tamaño del arma en pantalla (mesh_lod_threshold). En 1.ª persona se ve la completa.
	imesh.generate_lods(60.0, 25.0, [])
	var mesh := imesh.get_mesh()
	var lods := []
	for si in imesh.get_surface_count():
		var l := []
		for li in imesh.get_surface_lod_count(si):
			l.append((imesh.get_surface_lod_indices(si, li) as PackedInt32Array).size() / 3)
		lods.append(l)
	print("  versiones livianas (triángulos por superficie): ", lods)
	var root := Node3D.new()
	root.name = old.name
	var old_aabb := AABB()
	var first := true
	for ch in old.get_children():
		if ch is MeshInstance3D:
			var bb := (ch as MeshInstance3D).transform * (ch as MeshInstance3D).get_aabb()
			old_aabb = bb if first else old_aabb.merge(bb)
			first = false
			continue
		var d := ch.duplicate()
		root.add_child(d)
		d.owner = root
	for k in old.get_meta_list():
		root.set_meta(k, old.get_meta(k))
	old.free()
	var mi := MeshInstance3D.new()
	mi.name = "Barrel"
	mi.mesh = mesh
	mi.set_meta("no_tech", true)
	root.add_child(mi)
	mi.owner = root
	root.set_meta("textura_real", true)
	print("AABB anterior ", old_aabb, "\nAABB nueva    ", mesh.get_aabb())
	var ps := PackedScene.new()
	ps.pack(root)
	ResourceSaver.save(ps, sp)
	root.free()
	print("ARMA ok ", id, " triángulos=", tris)

func _xf(n: Node, top: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var c := n
	while c != null and c != top:
		xf = (c as Node3D).transform * xf
		c = c.get_parent()
	return xf
