extends SceneTree
## Saca la geometría de un mapa prerenderizado TAL COMO LA ARMA EL JUEGO, para tools/mapas/ver_rapidas.py: triángulos de cada malla (en el mundo) y formas de choque.
##   godot --headless --path . -s tools/mapas/geometria.gd -- <id|lab> <variante|-> <tamaño|-> <salida sin extensión> [entero]
## «entero»: el paisaje del tren sin partir en trozos (para recortar: los triángulos en el orden del archivo)
## Y rehace los .bin dejando sólo los triángulos marcados:  … -- recortar <carpeta h/> <archivo.json {malla: "0110…"}> <salida.json con lo que cambia en el índice>
func _init() -> void:
	_ir.call_deferred(OS.get_cmdline_user_args())

func _ir(a: PackedStringArray) -> void:
	if a[0] == "recortar":
		_recortar(a[1], JSON.parse_string(FileAccess.get_file_as_string(a[2])), a[3])
		quit()
		return
	var m = load("res://systems/map/laboratorio_map.gd" if a[0] == "lab" else "res://systems/map/mapa_horneado.gd").new()
	m.estilo = "laboratorio" if a[0] == "lab" else "mapa"
	if a[0] != "lab":
		m.id_mapa = a[0]
		m.variante = "" if a[1] == "-" else a[1]
		m.tam = "" if a[2] == "-" else a[2]
		m.trozos = a.size() < 5
	root.add_child(m)
	await m.build()
	var f := FileAccess.open(a[3] + ".bin", FileAccess.WRITE)
	var ind := []
	var pend := [m]
	while not pend.is_empty():
		var n = pend.pop_front()
		pend.append_array(n.get_children())
		if n is MeshInstance3D and n.mesh:
			for s in n.mesh.get_surface_count():
				var arr: Array = n.mesh.surface_get_arrays(s)
				var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var ix = arr[Mesh.ARRAY_INDEX]
				var o := PackedVector3Array()
				if ix != null and ix.size() > 0:
					for i in ix:
						o.append(n.global_transform * v[i])
				else:
					for q in v:
						o.append(n.global_transform * q)
				f.store_buffer(o.to_byte_array())
				ind.append({"t": "malla", "v": o.size(), "padre": str(n.get_parent().name), "nom": str(n.name), "trans": n.material_override is StandardMaterial3D and n.material_override.transparency != 0})
		elif n is CollisionShape3D:
			var g: PrimitiveMesh
			if n.shape is BoxShape3D:
				g = BoxMesh.new()
				g.size = n.shape.size
			else:
				g = CylinderMesh.new()
				g.top_radius = n.shape.radius
				g.bottom_radius = n.shape.radius
				g.height = n.shape.height
				g.radial_segments = 16
				g.rings = 0
			var o := PackedVector3Array()
			for q in g.get_faces():
				o.append(n.global_transform * q)
			f.store_buffer(o.to_byte_array())
			ind.append({"t": "choque", "capa": n.get_parent().collision_layer, "v": o.size()})
	f.close()
	var h := FileAccess.open(a[3] + ".json", FileAccess.WRITE)
	h.store_string(JSON.stringify(ind))
	h.close()
	print("LISTO ", a, " ", ind.size())
	quit()

func _recortar(dir: String, marcas: Dictionary, salida: String) -> void:
	var cambia := {}
	var idx: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "indice.json"))
	var pre := "lab_" if "laboratorio" in dir else ""
	for id in marcas:
		var cab: Dictionary = idx[id]
		var raw := FileAccess.get_file_as_bytes(dir + pre + id + ".bin")
		var antes := raw.size()
		raw = raw.decompress(int(cab.bytes), FileAccess.COMPRESSION_GZIP)
		var cortes = cab.get("cortes")
		if cortes == null:                                          # LAB-02: vértices y UV seguidos, sin tabla
			var n := raw.decode_u32(4)
			cortes = [8 + n * 12, raw.size() - 8 - n * 12]
		var partes := []
		var o := 0
		for n in cortes:
			partes.append(bytes_to_var(raw.slice(o, o + int(n))))
			o += int(n)
		# superficies: [vértices, UV] y después, por cada textura de detalle, [vértices, UV, UV2]
		var sup := [[0, 1]]
		for k in range(2, partes.size(), 3):
			sup.append([k, k + 1, k + 2])
		var m: String = marcas[id]
		var t := 0
		for s in sup:
			var nt: int = partes[s[0]].size() / 3
			for c in s:
				var va = partes[c]
				var nu = va.duplicate()
				nu.clear()
				for i in nt:
					if m[t + i] == "1":
						for j in 3:
							nu.append(va[i * 3 + j])
				partes[c] = nu
			t += nt
		assert(t == m.length())
		var out := PackedByteArray()
		var co := []
		for p in partes:
			var b := var_to_bytes(p)
			co.append(b.size())
			out.append_array(b)
		cambia[id] = {"bytes": out.size(), "cortes": co, "tri": m.count("1")}
		var fa := FileAccess.open(dir + pre + id + ".bin", FileAccess.WRITE)
		fa.store_buffer(out.compress(FileAccess.COMPRESSION_GZIP))
		fa.close()
		print("%s: %d → %d triángulos, %d → %d bytes" % [id, m.length(), m.count("1"), antes, FileAccess.get_file_as_bytes(dir + pre + id + ".bin").size()])
	var h := FileAccess.open(salida, FileAccess.WRITE)
	h.store_string(JSON.stringify(cambia))
	h.close()
