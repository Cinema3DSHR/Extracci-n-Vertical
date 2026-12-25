extends Node
## Versiones con menos triángulos (LOD) de los operadores, los brazos de 1.ª persona y el equipo que se cuelga. No toca los modelos: escribe sólo los índices
## de triángulos en data/detalle.json (viaja en el paquete de código); systems/render/detalle.gd los agrega al cargar.
##   godot --headless --path . tools/detalle/detalle.tscn
const DET := preload("res://systems/render/detalle.gd")

func _ready() -> void:
	var out := {}
	var pref := "res://assets/lined/characters/"
	for f in ResourceLoader.list_directory(pref):
		if f.get_basename() == "zapador":
			continue
		var n: Node = (load(pref + f) as PackedScene).instantiate()
		for m in n.find_children("*", "MeshInstance3D", true, false):
			_mallar(out, "%s/%s" % [f.get_basename(), m.name], m.mesh, 3)
		n.free()
	var b: Node = (load("res://assets/brazos/brazo.glb") as PackedScene).instantiate()
	for m in b.find_children("*", "MeshInstance3D", true, false):
		_mallar(out, "brazo/" + str(m.name), m.mesh, 3)
	b.free()
	for d in ["res://assets/equipo/", "res://assets/piezas/"]:
		for f in ResourceLoader.list_directory(d):
			if f.ends_with(".glb"):
				var e: Node = (load(d + f) as PackedScene).instantiate()
				for m in e.find_children("*", "MeshInstance3D", true, false):
					_mallar(out, "%s/%s" % [f.get_basename(), m.name], m.mesh, 3)
				e.free()
	var fo := FileAccess.open("res://data/detalle.json", FileAccess.WRITE)
	fo.store_string(JSON.stringify(out))
	fo.close()
	print("LISTO ", out.size(), " mallas · ", FileAccess.get_file_as_string("res://data/detalle.json").length() / 1024, " KB")
	get_tree().quit()

func _mallar(out: Dictionary, k: String, m: Mesh, cuantos: int) -> void:
	if not m is ArrayMesh:
		return
	var im := ImporterMesh.new()
	for s in m.get_surface_count():
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(s), [], {}, null, "", m.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	im.generate_lods(60.0, 25.0, [])
	var sup := []
	var info := []
	for s in m.get_surface_count():
		var t0 := (m.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
		var ls := []
		if t0 >= 900:                                              # menos de 300 triángulos no vale la pena
			for i in mini(im.get_surface_lod_count(s), cuantos):
				var ix := im.get_surface_lod_indices(s, i)
				ls.append([snappedf(im.get_surface_lod_size(s, i), 0.000001), DET.guarda(ix)])
				info.append("%d→%d (%.4f)" % [t0 / 3, ix.size() / 3, im.get_surface_lod_size(s, i)])
		sup.append(ls)
	if sup.any(func(l): return not l.is_empty()):
		out[k] = {"v": m.surface_get_array_len(0), "s": sup}
	print(k, " aabb ", m.get_aabb().size, " ", info)
