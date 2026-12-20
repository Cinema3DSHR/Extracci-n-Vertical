extends SceneTree
## Personaje RETOPOLOGIZADO y TEXTURIZADO (Cinema3DSHR: rehacer_personaje.py + hornear_personaje.py → Release personajes-tex-vN):
## reemplaza assets/lined/characters/<id>.scn (la ÚNICA copia de cada personaje: las pieles viejas se borraron). Conserva el esqueleto
## y la piel (Skin) que ya tiene ese archivo y cambia sólo la malla, así las animaciones, el ajuste de huesos de CharacterModel y el
## desmembramiento no cambian. Se puede volver a correr con un horneado nuevo.
## El GLB del horneado viene a altura 1: se lleva a la escala original (cociente de la cadera) y los índices de hueso se pasan por
## nombre. Dos superficies (cuerpo y guante, cada una con su textura) con el material EN LA SUPERFICIE (no material_override):
## Dismember copia el material de cada superficie a los miembros cortados. Shader personaje_textura + contorno de personaje.
## Versiones livianas para la distancia (LOD de Godot, mismas UV) que el motor elige solo según el tamaño en pantalla.
## Uso: godot --headless --path . --script tools/character_skin/textura_real.gd -- <id> <id_real.glb>
const P := "mixamorig_"

func _init() -> void:
	var a := Array(OS.get_cmdline_user_args())
	if a.size() < 2:
		print("uso: -- <id> <id_real.glb>")
		quit(1)
		return
	_hacer(str(a[0]), str(a[1]))
	quit()

func _hacer(id: String, glb: String) -> void:
	var destino := "res://assets/lined/characters/%s.scn" % id
	var base := (ResourceLoader.load(destino, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene).instantiate()
	var sk_old := base.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var mi_old: MeshInstance3D = null
	for m in sk_old.find_children("*", "MeshInstance3D", true, false):
		if (m as MeshInstance3D).skin != null:
			mi_old = m
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(glb, st) != OK:
		print("no se pudo leer ", glb)
		return
	var nuevo := doc.generate_scene(st)
	var sk_new := nuevo.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var mi_new := sk_new.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var k := sk_old.get_bone_global_rest(sk_old.find_bone(P + "Hips")).origin.y / sk_new.get_bone_global_rest(sk_new.find_bone(P + "Hips")).origin.y
	# índice de hueso nuevo (orden del Skin nuevo) → índice en el Skin original, por nombre
	var skin_old: Skin = mi_old.skin
	var por_nombre := {}
	for i in skin_old.get_bind_count():
		var on := str(skin_old.get_bind_name(i))
		if on == "":
			on = sk_old.get_bone_name(skin_old.get_bind_bone(i))
		por_nombre[on] = i
	var mapa := PackedInt32Array()
	for i in mi_new.skin.get_bind_count():
		var nm := str(mi_new.skin.get_bind_name(i))
		if nm == "":
			nm = sk_new.get_bone_name(mi_new.skin.get_bind_bone(i))
		if not por_nombre.has(nm):
			print("FALTA hueso ", nm)
			return
		mapa.append(por_nombre[nm])
	var osh := load("res://systems/render/tech_outline_char.gdshader") as Shader
	var psh := load("res://assets/lined/s/personaje_textura.gdshader") as Shader
	var imesh := ImporterMesh.new()
	var tris := 0
	var m: Mesh = mi_new.mesh
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		var nombre := ""
		if m.surface_get_material(s) != null:
			nombre = m.surface_get_material(s).resource_name
		var guante := nombre.findn("guante") >= 0
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in v.size():
			v[i] *= k
		arr[Mesh.ARRAY_VERTEX] = v
		var b: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		for i in b.size():
			b[i] = mapa[b[i]]
		arr[Mesh.ARRAY_BONES] = b
		# color de vértice = color de la textura en su UV (achicada): lo usan los shaders que no leen la textura (rayos X de la
		# cámara de muerte de AnatomyBody, que espera colores de vértice como la piel anterior)
		var img := Image.load_from_file(glb.get_base_dir().path_join("%s_%scolor.png" % [id, "guante_" if guante else ""]))
		img.resize(128, 128, Image.INTERPOLATE_BILINEAR)
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var cc := PackedColorArray()
		cc.resize(v.size())
		for i in v.size():
			cc[i] = img.get_pixel(clampi(int(uv[i].x * 128.0), 0, 127), clampi(int(uv[i].y * 128.0), 0, 127))
		arr[Mesh.ARRAY_COLOR] = cc
		if arr[Mesh.ARRAY_TANGENT] == null:
			var t := SurfaceTool.new()
			t.create_from_arrays(arr)
			t.generate_tangents()
			var a2 := t.commit_to_arrays()
			arr[Mesh.ARRAY_TANGENT] = a2[Mesh.ARRAY_TANGENT]
		var mat := ShaderMaterial.new()
		mat.resource_name = "guante" if guante else "cuerpo"
		mat.shader = psh
		var pre := "guante_" if guante else ""
		mat.set_shader_parameter("tex_color", load("res://assets/characters_tex/%s_%scolor.webp" % [id, pre]))
		mat.set_shader_parameter("tex_normal", load("res://assets/characters_tex/%s_%snormal.webp" % [id, pre]))
		mat.set_shader_parameter("brillo", 0.10 if guante else 0.04)
		mat.set_shader_parameter("dureza", 14.0 if guante else 8.0)
		var om := ShaderMaterial.new()
		om.shader = osh
		mat.next_pass = om
		imesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, mat, mat.resource_name)
		tris += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	nuevo.free()
	imesh.generate_lods(60.0, 25.0, [])
	var lods := []
	for si in imesh.get_surface_count():
		var l := []
		for li in imesh.get_surface_lod_count(si):
			l.append((imesh.get_surface_lod_indices(si, li) as PackedInt32Array).size() / 3)
		lods.append(l)
	mi_old.mesh = imesh.get_mesh()
	mi_old.material_override = null
	for si in mi_old.get_surface_override_material_count():
		mi_old.set_surface_override_material(si, null)      # la escena base trae el material viejo como reemplazo de superficie
	mi_old.name = id + "_cuerpo"
	mi_old.set_meta("no_tech", true)
	mi_old.set_meta("textura_real", true)
	for o in sk_old.find_children("*", "MeshInstance3D", true, false):
		if o != mi_old:
			o.get_parent().remove_child(o)
			o.free()
	base.set_meta("no_tech", true)
	base.set_meta("lined", true)
	base.set_meta("textura_real", true)
	_own(base, base)
	var ps := PackedScene.new()
	ps.pack(base)
	ResourceSaver.save(ps, destino)
	base.free()
	print("PERSONAJE ok ", id, " escala=", k, " triángulos=", tris, " LOD=", lods)

func _own(n: Node, owner_node: Node) -> void:
	for c in n.get_children():
		c.owner = owner_node
		_own(c, owner_node)
