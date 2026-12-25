extends RefCounted
## DETALLE de personajes y equipo: agrega a una malla sus versiones con menos triángulos (data/detalle.json, las hace tools/detalle/detalle.tscn). El motor elige
## cuál dibujar según el tamaño que tiene en la pantalla; AJUSTES › IMAGEN › Detalle dice desde qué tamaño (mesh_lod_threshold, c90_options.imagen()).
## Las mallas del juego sólo mueven vértices (pistolera, cabeza bajo el casco) y no cambian los triángulos: sirven los mismos índices. Sin class_name.

static var _d := {}
static var _leidos := {}

static func guarda(ix: PackedInt32Array) -> String:
	var b := ix.to_byte_array()
	return Marshalls.raw_to_base64(b.compress(FileAccess.COMPRESSION_DEFLATE)) + ":" + str(b.size())

static func _lee(t: String) -> PackedInt32Array:
	var q := t.split(":")
	return Marshalls.base64_to_raw(q[0]).decompress(int(q[1]), FileAccess.COMPRESSION_DEFLATE).to_int32_array()

## [[error en metros, índices], …] por superficie; [] si esa malla no tiene o cambió la cantidad de vértices.
static func de(clave: String, m: Mesh) -> Array:
	if _d.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/detalle.json"))
		_d = j if j is Dictionary else {"-": {}}
	if not _d.has(clave) or not m is ArrayMesh or m.surface_get_array_len(0) != int(_d[clave].v):
		return []
	if not _leidos.has(clave):
		var o := []
		for s in _d[clave].s:
			o.append(s.map(func(l): return [float(l[0]), _lee(str(l[1]))]))
		_leidos[clave] = o
	return _leidos[clave]

static func lods(clave: String, m: Mesh, s: int) -> Dictionary:
	var l := de(clave, m)
	var o := {}
	if s < l.size():
		for q in l[s]:
			o[q[0]] = q[1]
	return o

## Copia de `m` con sus versiones livianas.
static func con(m: Mesh, clave: String) -> Mesh:
	if de(clave, m).is_empty():
		return m
	var o := ArrayMesh.new()
	for s in m.get_surface_count():
		o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(s), [], lods(clave, m, s), m.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		o.surface_set_material(s, m.surface_get_material(s))
	o.custom_aabb = m.get_aabb()
	return o

## Copia de `m` que usa siempre la versión `n` (1 = la mitad de los triángulos, 2 = un cuarto…): lo que está pegado a la cámara no cambia de tamaño.
static func fija(m: Mesh, clave: String, n: int) -> Mesh:
	var l := de(clave, m)
	if l.is_empty() or n <= 0:
		return m
	var o := ArrayMesh.new()
	for s in m.get_surface_count():
		var ar := m.surface_get_arrays(s)
		if not l[s].is_empty():
			ar[Mesh.ARRAY_INDEX] = l[s][mini(n, l[s].size()) - 1][1]
		o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar, [], {}, m.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		o.surface_set_material(s, m.surface_get_material(s))
	o.custom_aabb = m.get_aabb()
	return o
