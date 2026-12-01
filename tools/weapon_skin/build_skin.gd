extends SceneTree
## Construye la «piel» de un arma: cáscara simplificada (35 % de los polígonos) con un color tenue por pieza + contorno + aristas.
## Uso: godot --headless --path . --script tools/weapon_skin/build_skin.gd -- m4a1
## Requiere /tmp/sw/<arma>_full.obj (lo escribe la función export_full) y /tmp/sw/<arma>_skin.obj (decimar.py).
const DEFAULT_PALS := [
	[Color(0.40, 0.42, 0.47), Color(0.66, 0.67, 0.70), Color(0.22, 0.22, 0.25), Color(0.55, 0.50, 0.42)],      # gris acero
	[Color(0.38, 0.43, 0.33), Color(0.60, 0.62, 0.52), Color(0.25, 0.27, 0.22), Color(0.62, 0.56, 0.40)],      # verde oliva
	[Color(0.64, 0.57, 0.43), Color(0.42, 0.40, 0.36), Color(0.28, 0.27, 0.26), Color(0.74, 0.68, 0.52)],      # arena
	[Color(0.33, 0.34, 0.38), Color(0.70, 0.47, 0.28), Color(0.55, 0.37, 0.23), Color(0.22, 0.22, 0.24)],      # acero y madera
]
const PAL := {
	"m4a1": [Color(0.40, 0.42, 0.47), Color(0.66, 0.67, 0.70), Color(0.22, 0.22, 0.25), Color(0.55, 0.50, 0.42)],
	"ak47": [Color(0.34, 0.35, 0.39), Color(0.72, 0.48, 0.28), Color(0.56, 0.38, 0.23)],
	"m1911": [Color(0.56, 0.58, 0.63), Color(0.27, 0.28, 0.31), Color(0.50, 0.34, 0.22)],
}

func _init() -> void:
	## Uso: ... -- export|build id [id ...]   (los ids con piel propia en PAL usan su paleta; el resto, una por defecto según el nombre)
	var args := OS.get_cmdline_user_args()
	var mode: String = args[0]
	for k in range(1, args.size()):
		var id: String = args[k]
		if not ResourceLoader.exists("res://assets/lined/weapons/%s.scn" % id):
			continue
		var src := (load("res://assets/lined/weapons/%s.scn" % id) as PackedScene).instantiate()
		if mode == "export":
			_export_full(id, src)
		else:
			_build(id, src)
		src.free()
	quit()

func _export_full(id: String, src: Node) -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/sw")
	var f := FileAccess.open("/tmp/sw/%s_full.obj" % id, FileAccess.WRITE)
	var off := 1
	var idx := 0
	for mi in src.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		for s in m.get_surface_count():
			var a := m.surface_get_arrays(s)
			var vv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var ii = a[Mesh.ARRAY_INDEX]
			if ii == null:
				continue
			f.store_line("o s%d" % idx)
			for v in vv:
				f.store_line("v %f %f %f" % [v.x, v.y, v.z])
			for t in range(0, ii.size(), 3):
				f.store_line("f %d %d %d" % [ii[t] + off, ii[t + 1] + off, ii[t + 2] + off])
			off += vv.size()
			idx += 1
	f.close()

func _groups(path: String) -> Dictionary:
	var vs := PackedVector3Array()
	var cur := ""
	var tr := {}
	for line in FileAccess.get_file_as_string(path).split("\n"):
		var q := line.split(" ")
		if q[0] == "v":
			vs.append(Vector3(float(q[1]), float(q[2]), float(q[3])))
		elif q[0] == "g" or q[0] == "o":
			cur = q[1]
		elif q[0] == "f":
			var ids := []
			for k in range(1, q.size()):
				if q[k] != "":
					ids.append(int(q[k].split("/")[0]) - 1)
			if not tr.has(cur):
				tr[cur] = []
			for k in range(1, ids.size() - 1):
				tr[cur].append([vs[ids[0]], vs[ids[k]], vs[ids[k + 1]]])
	return tr

func _lines(tr: Array, dot_thr: float, min_len: float) -> ArrayMesh:
	var edges := {}
	for p in tr:
		var n: Vector3 = ((p[1] - p[0]) as Vector3).cross(p[2] - p[0])
		if n.length_squared() < 1e-14:
			continue
		n = n.normalized()
		for e in 3:
			var a: Vector3 = p[e]
			var b: Vector3 = p[(e + 1) % 3]
			var ka := Vector3i((a * 2000.0).round())
			var kb := Vector3i((b * 2000.0).round())
			var ks := str([ka, kb]) if str(ka) < str(kb) else str([kb, ka])
			if edges.has(ks):
				var ed: Array = edges[ks]
				ed[3] += 1
				if (ed[2] as Vector3).dot(n) < dot_thr:
					ed[4] = true
			else:
				edges[ks] = [a, b, n, 1, false]
	var verts := PackedVector3Array()
	var custom := PackedFloat32Array()
	var ind := PackedInt32Array()
	for ks in edges:
		var ed: Array = edges[ks]
		if int(ed[3]) >= 2 and not ed[4]:
			continue
		if (ed[0] as Vector3).distance_to(ed[1]) < min_len:
			continue
		var a: Vector3 = ed[0]
		var b: Vector3 = ed[1]
		var base := verts.size()
		for c in [[a, b, -1.0], [a, b, 1.0], [b, a, 1.0], [b, a, -1.0]]:
			verts.append(c[0])
			var o: Vector3 = c[1]
			custom.append_array([o.x, o.y, o.z, float(c[2])])
		ind.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	var la := []
	la.resize(Mesh.ARRAY_MAX)
	la[Mesh.ARRAY_VERTEX] = verts
	la[Mesh.ARRAY_CUSTOM0] = custom
	la[Mesh.ARRAY_INDEX] = ind
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, la, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return am

func _build(id: String, src: Node) -> void:
	var groups := _groups("/tmp/sw/%s_skin.obj" % id)
	var shader := load("res://systems/render/tech_color.gdshader") as Shader
	var osh := load("res://systems/render/tech_outline.gdshader") as Shader
	var lines_shader := load("res://systems/render/tech_lines.gdshader") as Shader
	var root := Node3D.new()
	root.name = src.name
	# marcadores (Grip, Support, Muzzle…) tal cual del modelo original
	for c in src.get_children():
		if not (c is MeshInstance3D):
			var d := c.duplicate()
			root.add_child(d)
			d.owner = root
	var mi := MeshInstance3D.new()
	mi.name = "Barrel"
	var mesh := ArrayMesh.new()
	var alltr := []
	var pal: Array = PAL.get(id, DEFAULT_PALS[absi(hash(id)) % DEFAULT_PALS.size()])
	var keys := groups.keys()
	keys.sort()
	for g in keys:
		var k := int(str(g).trim_prefix("s").get_slice("_", 0))
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for t in groups[g]:
			st.add_vertex(t[0])
			st.add_vertex(t[1])
			st.add_vertex(t[2])
			alltr.append([t[0], t[1], t[2]])
		st.generate_normals()
		var sm := st.commit()
		var arr := sm.surface_get_arrays(0)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var m := ShaderMaterial.new()
		m.shader = shader
		m.set_shader_parameter("base", pal[k % pal.size()])
		var om := ShaderMaterial.new()
		om.shader = osh
		m.next_pass = om
		mesh.surface_set_material(mesh.get_surface_count() - 1, m)
	mi.mesh = mesh
	mi.set_meta("no_tech", true)
	root.add_child(mi)
	mi.owner = root
	var lm := MeshInstance3D.new()
	lm.name = "Lineas"
	lm.mesh = _lines(alltr, 0.5, 0.012)
	var lmat := ShaderMaterial.new()
	lmat.shader = lines_shader
	lm.material_override = lmat
	lm.set_meta("no_tech", true)
	root.add_child(lm)
	lm.owner = root
	root.set_meta("no_tech", true)
	root.set_meta("lined", true)
	var ps := PackedScene.new()
	ps.pack(root)
	ResourceSaver.save(ps, "res://assets/lined/weapons_skin/%s.scn" % id)
	print("SKIN ok ", id, " tris=", alltr.size())
