extends SceneTree
## Rehace la «piel» de cada arma (assets/lined/weapons_skin/<id>.scn) con MEJOR FORMA y sus COLORES REALES, sin sumar triángulos:
##  * Forma: parte de la malla completa (assets/lined/weapons/<id>.scn, misma geometría que el original) y la simplifica con el
##    simplificador de Godot (meshoptimizer, el de los LOD), que cuida bordes y siluetas, hasta la MISMA cantidad de triángulos que
##    tenía la piel anterior (la del decimado externo, que dejaba picos y piezas deformadas). Conserva las normales del original.
##  * Color: cada pieza toma el color del material del modelo original (en el historial de git, commit anterior a 4f3fc99: se extrae
##    a _orig/, que no se sube, y Godot lo importa). El metal se oscurece según su «metallic» (sin reflejos se veía plateado), el negro
##    puro pasa a gris carbón para que se vea el volumen, y se agrega un desgaste leve en los colores de vértice: aristas vivas más
##    claras (metal gastado) y algo de mugre desparejo.
##  * Todo en UNA superficie (el color va en el vértice) con su contorno; sin la malla de aristas negras («Lineas»): menos dibujos.
## Uso: godot --headless --path . --script tools/weapon_skin/color_real.gd -- [id ...]   (sin ids: todas las pieles)
const ORIG := "res://_orig/assets/weapons/%s.glb"
const PIEZA_CHICA := 120
const LOD_ERROR := 0.004          ## «error» del LOD lejano (m): con mesh_lod_threshold = 1 px el motor lo usa cuando ese error mide < 1 px

func _init() -> void:
	## Uso: ... -- export|build [id ...]   (export: escribe /tmp/sw/<id>_real.obj + _real.json para tools/weapon_skin/decimar_real.py;
	## build: lee /tmp/sw/<id>_real_skin.obj y guarda la piel con colores)
	var args := Array(OS.get_cmdline_user_args())
	var mode: String = args.pop_front() if not args.is_empty() else "build"
	var ids := args
	if ids.is_empty():
		for f in DirAccess.get_files_at("res://assets/lined/weapons_skin"):
			if f.ends_with(".scn"):
				ids.append(f.get_basename())
	DirAccess.make_dir_recursive_absolute("/tmp/sw")
	for id in ids:
		if mode == "export":
			_exportar(str(id))
		else:
			_hacer(str(id))
	quit()

## Superficies de la malla completa, en orden (con la transformación de su nodo).
func _superficies(src: Node) -> Array:
	var out := []
	for mi in src.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m == null or mi.name == "Lineas":
			continue
		var xf := Transform3D.IDENTITY
		var c: Node = mi
		while c != null and c != src:
			xf = (c as Node3D).transform * xf
			c = c.get_parent()
		for s in m.get_surface_count():
			var a := m.surface_get_arrays(s)
			if a[Mesh.ARRAY_INDEX] == null:
				continue
			out.append({"key": "%s/%d" % [mi.name, s], "v": xf * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array), "i": a[Mesh.ARRAY_INDEX]})
	return out

func _exportar(id: String) -> void:
	var sp := "res://assets/lined/weapons_skin/%s.scn" % id
	var lp := "res://assets/lined/weapons/%s.scn" % id
	if not ResourceLoader.exists(sp) or not ResourceLoader.exists(lp):
		return
	var old := (load(sp) as PackedScene).instantiate()
	var budget := tris_de(old)
	if old.has_meta("tris_piel"):
		budget = int(old.get_meta("tris_piel"))          # el presupuesto original (la piel de antes), aunque ya se haya rehecho
	old.free()
	var src := (load(lp) as PackedScene).instantiate()
	var f := FileAccess.open("/tmp/sw/%s_real.obj" % id, FileAccess.WRITE)
	var off := 1
	var sizes := []
	var k := 0
	for sf in _superficies(src):
		var vv: PackedVector3Array = sf.v
		var ii: PackedInt32Array = sf.i
		f.store_line("o s%d" % k)
		for v in vv:
			f.store_line("v %f %f %f" % [v.x, v.y, v.z])
		for t in range(0, ii.size(), 3):
			f.store_line("f %d %d %d" % [ii[t] + off, ii[t + 1] + off, ii[t + 2] + off])
		off += vv.size()
		sizes.append(ii.size() / 3)
		k += 1
	f.close()
	src.free()
	var j := FileAccess.open("/tmp/sw/%s_real.json" % id, FileAccess.WRITE)
	j.store_string(JSON.stringify({"budget": budget, "sizes": sizes, "pieza_chica": PIEZA_CHICA}))
	j.close()
	print("EXPORT ", id, " presupuesto=", budget)

static func tris_de(root: Node) -> int:
	var n := 0
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		if mi.name == "Lineas" or (mi as MeshInstance3D).mesh == null:
			continue
		var m: Mesh = (mi as MeshInstance3D).mesh
		for s in m.get_surface_count():
			var il: int = m.surface_get_array_index_len(s)
			n += (il if il > 0 else m.surface_get_array_len(s)) / 3
	return n

func _colores(id: String) -> Dictionary:
	var orig := (load(ORIG % id) as PackedScene).instantiate()
	var cols := {}
	for mi in orig.find_children("*", "MeshInstance3D", true, false):
		for s in (mi as MeshInstance3D).mesh.get_surface_count():
			var mat = (mi as MeshInstance3D).get_active_material(s)
			var c := Color(0.2, 0.2, 0.21)
			if mat is StandardMaterial3D:
				var sm := mat as StandardMaterial3D
				c = sm.albedo_color
				if sm.albedo_texture:
					var img := sm.albedo_texture.get_image()
					if img:
						if img.is_compressed():
							img.decompress()
						img.resize(1, 1, Image.INTERPOLATE_BILINEAR)
						c = c * img.get_pixel(0, 0)
				c = c.darkened(0.55 * sm.metallic)
			var l0 := c.get_luminance()
			if l0 < 0.24:
				c = Color(c.r + (0.24 - l0) * 0.55, c.g + (0.24 - l0) * 0.55, c.b + (0.24 - l0) * 0.58)
			cols["%s/%d" % [mi.name, s]] = Color(c.r, c.g, c.b)
	orig.free()
	return cols

func _hacer(id: String) -> void:
	var sp := "res://assets/lined/weapons_skin/%s.scn" % id
	var lp := "res://assets/lined/weapons/%s.scn" % id
	if not ResourceLoader.exists(ORIG % id) or not ResourceLoader.exists(sp) or not ResourceLoader.exists(lp):
		print("SALTEO ", id)
		return
	var old := (load(sp) as PackedScene).instantiate()
	var budget := tris_de(old)
	if old.has_meta("tris_piel"):
		budget = int(old.get_meta("tris_piel"))
	old.free()
	var cols := _colores(id)
	var skin_obj := "/tmp/sw/%s_real_skin.obj" % id
	if not FileAccess.file_exists(skin_obj):
		print("FALTA ", skin_obj)
		return
	var src := (load(lp) as PackedScene).instantiate()
	var scol := []
	for sf in _superficies(src):
		scol.append(cols.get(sf.key, Color(0.2, 0.2, 0.21)))
	var markers := []
	for ch in src.get_children():
		if not (ch is MeshInstance3D):
			markers.append(ch.duplicate())
	var root_name := src.name
	src.free()
	# cerca: la forma COMPLETA del original sin pérdida (decimar_real.py sólo une vértices y saca caras coplanares: un fusil queda en
	# 1–12 mil triángulos, por debajo de un fusil de Black Veil, 15–17 mil); lejos: la piel simplificada al presupuesto de antes, como LOD
	# que el motor elige solo según el tamaño en pantalla
	var near_obj := "/tmp/sw/%s_real_near.obj" % id
	if not FileAccess.file_exists(near_obj):
		print("FALTA ", near_obj)
		return
	var full_g := []
	var full_c := []
	var gn := _leer_obj(near_obj)
	for g in gn.keys():
		full_g.append(gn[g])
		var k := int(str(g).trim_prefix("s").get_slice("_", 0))
		full_c.append(scol[k] if k < scol.size() else Color(0.2, 0.2, 0.21))
	var grupos := _leer_obj(skin_obj)
	var lod_g := []
	var lod_c := []
	for g in grupos.keys():
		lod_g.append(grupos[g])
		var k := int(str(g).trim_prefix("s").get_slice("_", 0))
		lod_c.append(scol[k] if k < scol.size() else Color(0.2, 0.2, 0.21))
	var pv := PackedVector3Array()
	var pn := PackedVector3Array()
	var pc := PackedColorArray()
	var ind := _esquinas(full_g, full_c, pv, pn, pc)
	var ind_lod := _esquinas(lod_g, lod_c, pv, pn, pc)
	var full_tris := ind.size() / 3
	# unir vértices iguales (posición, normal y color) entre las caras y entre las dos versiones: el archivo pesa como la piel anterior
	var umap := {}
	var uv := PackedVector3Array()
	var un := PackedVector3Array()
	var uc := PackedColorArray()
	var remap := PackedInt32Array()
	remap.resize(pv.size())
	for i in pv.size():
		var key := [Vector3i((pv[i] * 20000.0).round()), Vector3i((pn[i] * 500.0).round()), Vector3i((Vector3(pc[i].r, pc[i].g, pc[i].b) * 255.0).round())]
		if not umap.has(key):
			umap[key] = uv.size()
			uv.append(pv[i])
			un.append(pn[i])
			uc.append(pc[i])
		remap[i] = umap[key]
	for k in ind.size():
		ind[k] = remap[ind[k]]
	for k in ind_lod.size():
		ind_lod[k] = remap[ind_lod[k]]
	pv = uv
	pn = un
	pc = uc
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pv
	arr[Mesh.ARRAY_NORMAL] = pn
	arr[Mesh.ARRAY_COLOR] = pc
	arr[Mesh.ARRAY_INDEX] = ind
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {LOD_ERROR: ind_lod} if ind_lod.size() < ind.size() else {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)   # posiciones en 16 bits, normales octaédricas
	var mat := ShaderMaterial.new()
	mat.shader = load("res://systems/render/arma_color.gdshader")
	var om := ShaderMaterial.new()
	om.shader = load("res://systems/render/tech_outline.gdshader")
	mat.next_pass = om
	mesh.surface_set_material(0, mat)
	var root := Node3D.new()
	root.name = root_name
	for d in markers:
		root.add_child(d)
		d.owner = root
	var mi := MeshInstance3D.new()
	mi.name = "Barrel"
	mi.mesh = mesh
	mi.set_meta("no_tech", true)
	root.add_child(mi)
	mi.owner = root
	root.set_meta("no_tech", true)
	root.set_meta("lined", true)
	root.set_meta("color_real", true)
	root.set_meta("tris_piel", budget)
	var ps := PackedScene.new()
	ps.pack(root)
	ResourceSaver.save(ps, sp)
	root.free()
	print("ARMA ok ", id, " cerca=", full_tris, " lejos=", ind_lod.size() / 3, " (piel anterior ", budget, ")")

## OBJ con grupos «o sN»: por grupo [vértices unidos por posición, índices].
func _leer_obj(path: String) -> Dictionary:
	var vs := PackedVector3Array()
	var cur := ""
	var out := {}
	var maps := {}
	for line in FileAccess.get_file_as_string(path).split("\n"):
		var q := line.split(" ", false)
		if q.is_empty():
			continue
		if q[0] == "v":
			vs.append(Vector3(float(q[1]), float(q[2]), float(q[3])))
		elif q[0] == "o" or q[0] == "g":
			cur = q[1]
		elif q[0] == "f":
			if not out.has(cur):
				out[cur] = [PackedVector3Array(), PackedInt32Array()]
				maps[cur] = {}
			var ids := []
			for k in range(1, q.size()):
				ids.append(int(q[k].split("/")[0]) - 1)
			for k in range(1, ids.size() - 1):
				for vi in [ids[0], ids[k], ids[k + 1]]:
					var p: Vector3 = vs[vi]
					var key := Vector3i((p * 10000.0).round())
					var m: Dictionary = maps[cur]
					if not m.has(key):
						m[key] = (out[cur][0] as PackedVector3Array).size()
						out[cur][0].append(p)
					out[cur][1].append(m[key])
	return out

## Un vértice por esquina de triángulo (para las aristas vivas): normales que promedian sólo las caras vecinas a menos de 40°, color de
## la pieza con desgaste (aristas vivas más claras: metal gastado; algo de mugre desparejo). Agrega a pv/pn/pc y devuelve los índices.
func _esquinas(grupos: Array, colores: Array, pv: PackedVector3Array, pn: PackedVector3Array, pc: PackedColorArray) -> PackedInt32Array:
	var ind := PackedInt32Array()
	var cos_lim := cos(deg_to_rad(40.0))
	var base := pv.size()
	for s in grupos.size():
		var vv: PackedVector3Array = grupos[s][0]
		var li: PackedInt32Array = grupos[s][1]
		var fnorm := []
		var vfaces := {}
		for t in range(0, li.size(), 3):
			fnorm.append((vv[li[t + 1]] - vv[li[t]]).cross(vv[li[t + 2]] - vv[li[t]]))
			for j in 3:
				if not vfaces.has(li[t + j]):
					vfaces[li[t + j]] = []
				vfaces[li[t + j]].append(t / 3)
		var c: Color = colores[s]
		for t in range(0, li.size(), 3):
			var fv: Vector3 = fnorm[t / 3]
			if fv.length_squared() < 1e-16:
				continue
			var fnn := fv.normalized()
			for j in 3:
				var acc := Vector3.ZERO
				var dev := 0.0
				for g in vfaces[li[t + j]]:
					var gn: Vector3 = fnorm[g]
					if gn.length_squared() < 1e-16:
						continue
					var d := gn.normalized().dot(fnn)
					if d > cos_lim:
						acc += gn
					dev = maxf(dev, 1.0 - d)
				var p := vv[li[t + j]]
				ind.append(pv.size())
				pv.append(p)
				pn.append(acc.normalized() if acc.length_squared() > 0.0 else fnn)
				var e := clampf(dev * 1.2, 0.0, 1.0)                            # arista viva: hay una cara vecina muy girada
				var gasto := e * (0.45 if c.get_luminance() < 0.45 else 0.2)
				var cc := c.lerp(Color(minf(c.r * 1.5 + 0.10, 1.0), minf(c.g * 1.5 + 0.10, 1.0), minf(c.b * 1.45 + 0.10, 1.0)), gasto)
				var h := fposmod(sin(p.dot(Vector3(127.1, 311.7, 74.7))) * 43758.5453, 1.0)
				cc = cc * (0.86 + 0.14 * h)
				pc.append(Color(cc.r, cc.g, cc.b))       # el renderizador Compatibility muestra el color de vértice tal cual
	return ind
