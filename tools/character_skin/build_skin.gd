extends SceneTree
## «Piel» de personajes: baja la malla a ~25 % de los triángulos conservando el esqueleto y los pesos (LOD de Godot), pinta con
## color sólido tenue desde los colores de los vértices y agrega el contorno. Escribe assets/lined/characters_skin/<id>.scn.
## Uso: godot --headless --path . --script tools/character_skin/build_skin.gd -- [id ...]   (sin ids: todos)

const LOD := 0                      # 0 = 50 % (se conserva mejor la forma al animar) · 1 = 25 % · 2 = 12 %

func _init() -> void:
	var ids := OS.get_cmdline_user_args()
	if ids.is_empty():
		for c in CharacterModel.all():
			ids.append(str(c.id))
	var shader := load("res://systems/render/tech_color_vc.gdshader") as Shader
	var osh := load("res://systems/render/tech_outline_char.gdshader") as Shader
	for id in ids:
		var path := "res://assets/lined/characters/%s.scn" % id
		if not ResourceLoader.exists(path):
			continue
		var root := (load(path) as PackedScene).instantiate()
		var before := 0
		var after := 0
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			var m: Mesh = (mi as MeshInstance3D).mesh
			if m == null:
				continue
			var im := ImporterMesh.new()
			for s in m.get_surface_count():
				var a := m.surface_get_arrays(s)
				before += (a[Mesh.ARRAY_INDEX].size() / 3)
				im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
			im.generate_lods(25.0, 60.0, [])
			var nm := ArrayMesh.new()
			var skin_mat: Material
			for s in im.get_surface_count():
				var arr: Array = im.get_surface_arrays(s).duplicate()
				var n := im.get_surface_lod_count(s)
				if n > 0:
					arr[Mesh.ARRAY_INDEX] = im.get_surface_lod_indices(s, mini(LOD, n - 1))
				after += (arr[Mesh.ARRAY_INDEX].size() / 3)
				nm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
				var mat := ShaderMaterial.new()
				mat.shader = shader
				var om := ShaderMaterial.new()
				om.shader = osh
				mat.next_pass = om
				if s == 0:
					skin_mat = mat
			(mi as MeshInstance3D).mesh = nm
			(mi as MeshInstance3D).material_override = skin_mat      # como material de la instancia (más fiable con esqueleto que el de la superficie)
			mi.set_meta("no_tech", true)
		root.set_meta("no_tech", true)
		root.set_meta("lined", true)
		_own(root, root)
		var ps := PackedScene.new()
		ps.pack(root)
		ResourceSaver.save(ps, "res://assets/lined/characters_skin/%s.scn" % id)
		print("CSKIN ", id, " ", before, " -> ", after)
	quit()

func _own(n: Node, owner_node: Node) -> void:
	for c in n.get_children():
		c.owner = owner_node
		_own(c, owner_node)
