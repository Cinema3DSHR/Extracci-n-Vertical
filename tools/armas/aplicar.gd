extends Node
## RETOPOLOGÍA DE LAS ARMAS, paso 3 (tools/armas/README.md): guarda las mallas nuevas en assets/lined/weapons_skin con sus versiones para lejos y
## la meta «partes» (piezas.gd): de qué grupo es cada triángulo. Los objetos y las piezas sueltas (o_*) no se tocan: sus triángulos nuevos van a data/detalle.json (detalle.gd).
##   godot --headless --path . tools/armas/aplicar.tscn -- <carpeta>
const DET := preload("res://systems/render/detalle.gd")
const BANDERAS := Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES

func _ready() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var ind = JSON.parse_string(FileAccess.get_file_as_string(dir + "/armas.json"))
	var det = JSON.parse_string(FileAccess.get_file_as_string("res://data/detalle.json"))
	var antes := 0
	var ahora := 0
	for id in ind:
		var d = JSON.parse_string(FileAccess.get_file_as_string("%s/%s.json" % [dir, id]))
		if ind[id].has("pieza"):
			var sup := []
			for s in d.sup.size():
				antes += int(ind[id].sup[s].i) / 3
				ahora += d.sup[s].ix.size() / 3
				var l := [[0.0, DET.guarda(PackedInt32Array(d.sup[s].ix))]]
				var ult: int = d.sup[s].ix.size()
				for j in d.lejos.size():
					if d.sup[s].lods[j].size() >= 12 and (d.sup[s].lods[j].size() < ult * 0.85 or j < 2):       # las dos primeras son las de la 1.ª persona: siempre están
						l.append([d.lejos[j], DET.guarda(PackedInt32Array(d.sup[s].lods[j]))])
						ult = d.sup[s].lods[j].size()
				sup.append(l)
			det[ind[id].pieza] = {"v": ind[id].sup[0].v, "s": sup}
			continue
		var ruta := "res://assets/lined/weapons_skin/%s.scn" % ind[id].modelo
		var n := (load(ruta) as PackedScene).instantiate()
		var mi: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
		var m := mi.mesh
		var o := ArrayMesh.new()
		var partes := []
		for s in m.get_surface_count():
			var q: Dictionary = d.sup[s]
			var a := m.surface_get_arrays(s)
			antes += a[Mesh.ARRAY_INDEX].size() / 3
			var nv: int = a[Mesh.ARRAY_VERTEX].size()
			var ix := PackedInt32Array(q.ix)
			var de := {}                                         # punto viejo → nuevo, en el orden en que se usan
			var viejos := PackedInt32Array()
			for i in ix.size():
				if not de.has(ix[i]):
					de[ix[i]] = viejos.size()
					viejos.append(ix[i])
				ix[i] = de[ix[i]]
			for k in a.size():
				if a[k] == null or k == Mesh.ARRAY_INDEX:
					continue
				var v = a[k]
				var por: int = v.size() / nv
				var w = v.duplicate()
				w.resize(viejos.size() * por)
				for i in viejos.size():
					for j in por:
						w[i * por + j] = v[viejos[i] * por + j]
				a[k] = w
			if ix.is_empty():                                    # una superficie que no se veía: queda, con un triángulo de un punto, para no correr los números
				for k in a.size():
					if a[k] != null and k != Mesh.ARRAY_INDEX:
						a[k] = m.surface_get_arrays(s)[k].slice(0, a[k].size() + 3 * (m.surface_get_arrays(s)[k].size() / m.surface_get_array_len(s)))
				ix = PackedInt32Array([0, 0, 0])
			a[Mesh.ARRAY_INDEX] = ix
			var lods := {}
			var ult := ix.size()
			var gr := func(l: Array) -> PackedInt32Array:
				var r := PackedInt32Array()
				for g in l:
					if int(g[2]) > 0:
						r.append_array([int(g[0]), int(g[1]), int(g[2])])
				return r
			var parte := {"g": gr.call(q.grupos), "l": []}
			for j in q.lods.size():
				var l := PackedInt32Array(q.lods[j])
				for i in l.size():
					l[i] = de[l[i]]
				parte.l.append([float(d.lejos[j]), l, gr.call(q.gl[j])])
				if l.size() >= 12 and l.size() < ult * 0.85:
					ult = l.size()
					lods[float(d.lejos[j])] = l
			partes.append(parte)
			o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lods, BANDERAS)
			o.surface_set_material(s, m.surface_get_material(s))
			ahora += ix.size() / 3
		for k in m.get_meta_list():
			o.set_meta(k, m.get_meta(k))
		o.set_meta("partes", partes)
		mi.mesh = o
		var p := PackedScene.new()
		p.pack(n)
		var e := ResourceSaver.save(p, ruta, ResourceSaver.FLAG_COMPRESS)
		if e != OK:
			print("FALLA al guardar ", ruta, " ", e)
		n.free()
	var f := FileAccess.open("res://data/detalle.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(det))
	f.close()
	print("LISTO %d → %d triángulos" % [antes, ahora])
	get_tree().quit()
