extends Node
## Qué triángulos de cada arma son la CORREDERA (pistolas) o el BOMBEO (escopetas): el arma es una sola malla, pero esas piezas son islas sueltas.
##   godot --headless --path . tools/brazos_1p/partes_moviles.tscn      → data/partes_1p.json {arma: {tipo, viaje (m), tramos: [desde, cuántos, …] (índices de la malla)}}
## El juego (brazos_1p.gd) arma con eso dos mallas (quieta y móvil) la primera vez que se usa el arma en 1.ª persona.
const BOMBEO := ["flat_shotgun_p", "shotgun_1", "shotgun_3", "shotgun_short"]
func _ready() -> void:
	var out := {}
	var todas: Dictionary = Firearm.all_stats()
	for id in todas:
		var pistola: bool = str(todas[id].get("class", "")) == "pistol" and not str(id).begins_with("revolver")
		if not pistola and not BOMBEO.has(id):
			continue
		var f := Firearm.create(id)
		var mallas := f.model.find_children("*", "MeshInstance3D", true, false)
		assert(mallas.size() == 1)
		var mesh: Mesh = (mallas[0] as MeshInstance3D).mesh
		var r := _islas(mesh)
		var isl: Array = r[1]
		var base := -1
		for i in isl.size():
			var a: AABB = isl[i][0]
			if pistola and a.position.y > 0.018 and a.size.z > 0.15 and (base < 0 or a.end.y > (isl[base][0] as AABB).end.y):
				base = i
			if not pistola and a.size.z > 0.13 and a.size.z < 0.24 and a.end.y < 0.06 and a.end.z < -0.04 and a.position.z < -0.2:
				base = i
		if base < 0:
			print("SIN PIEZA ", id)
			continue
		var b: AABB = isl[base][0]
		var va := {}
		for i in isl.size():
			var a: AABB = isl[i][0]
			if i == base or (a.position.y > b.position.y - 0.002 and a.end.z < b.end.z + (0.001 if pistola else 0.09) and a.position.z > b.position.z - 0.001 and (pistola or a.end.y < b.end.y)):
				va[i] = true
		var tr: Array = r[0]
		var tramos := []
		var n := 0
		for s in tr.size():                                  # por superficie
			var l := []
			for t in tr[s].size():
				if va.has(tr[s][t]):
					n += 1
					if not l.is_empty() and l[-2] + l[-1] == t * 3:
						l[-1] += 3
					else:
						l.append_array([t * 3, 3])
			tramos.append(l)
		out[id] = {"tipo": "corredera" if pistola else "bombeo", "viaje": snappedf(clampf(b.size.z * 0.2, 0.024, 0.036), 0.001) if pistola else 0.075, "tramos": tramos}
		print("%-16s %s islas %d de %d, triángulos %d, superficies %d, y %.3f..%.3f z %.3f..%.3f" % [id, out[id].tipo, va.size(), isl.size(), n, tr.size(), b.position.y, b.end.y, b.position.z, b.end.z])
		f.free()
	var fa := FileAccess.open("res://data/partes_1p.json", FileAccess.WRITE)
	fa.store_string(JSON.stringify(out))
	fa.close()
	get_tree().quit()

## [por superficie: isla de cada triángulo, [[AABB] por isla]]
func _islas(m: Mesh) -> Array:
	var id := {}
	var p := PackedInt32Array()
	var sup := []                                                    # por superficie: [posiciones, índices, vértice → punto]
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var de := PackedInt32Array()
		de.resize(v.size())
		for i in v.size():
			var k := Vector3i((v[i] * 20000.0).round())
			if not id.has(k):
				id[k] = p.size()
				p.append(p.size())
			de[i] = id[k]
		for t in range(0, ix.size(), 3):
			for e in 2:
				var a := _raiz(p, de[ix[t + e]])
				var b := _raiz(p, de[ix[t + e + 1]])
				if a != b:
					p[a] = b
		sup.append([v, ix, de])
	var n := {}
	var isl := []
	var tr := []
	for q in sup:
		var l := []
		for t in range(0, q[1].size(), 3):
			var r := _raiz(p, q[2][q[1][t]])
			if not n.has(r):
				n[r] = isl.size()
				isl.append([AABB(q[0][q[1][t]], Vector3.ZERO)])
			for e in 3:
				isl[n[r]][0] = (isl[n[r]][0] as AABB).expand(q[0][q[1][t + e]])
			l.append(n[r])
		tr.append(l)
	return [tr, isl]

func _raiz(p: PackedInt32Array, i: int) -> int:
	while p[i] != i:
		i = p[i]
	return i
